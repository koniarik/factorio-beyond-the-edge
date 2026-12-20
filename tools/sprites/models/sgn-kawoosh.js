// Stargate Network's kawoosh: the unstable vortex that bursts out of the event horizon when a
// connection locks. Not a building: one additive light layer, drawn by script over the gate
// (stargate-network/scripts/gate.lua), and nothing in the main or shadow layers.
//
// The jet is a body of liquid light in the gate model's own space (lib/stargate-parts.js: x east,
// y up, z south, origin at the gate's centre). It leaves the veil's plane as wide as the ring's
// opening, narrows along its length, and ends in a rounded, billowing head. Its axis sinks from
// the ring's centre towards the ground, so on screen its head lands where the kill zone ends:
// KAWOOSH_REACH (12) tiles south of the ring plane (scripts/gate.lua).
//
// One play is FRAMES frames over TICKS game ticks (KAWOOSH_TICKS): the burst (BURST ticks to full
// length), a hold while the surface churns, and the collapse back into the ring.
//
// The picture is not a mesh. paintKawoosh() marches the game camera's line of sight through the
// jet for every pixel of a screen-aligned picture, on the CPU, and the model shows that picture on
// a ground plane, which the renderer maps to the sheet one to one. The painter needs no browser,
// so Node can run it too, for stills without Chrome (docs/dev/generated-assets.md).
import * as THREE from "three";
import { part } from "../lib/geometry.js";
import { DECK_HEIGHT, RING, RING_Z } from "../lib/stargate-parts.js";

export const FRAMES = 36;
export const TICKS = 90;
// The gate's camera (models/stargate.js `elevation`); the painter projects by hand, so it must match.
const ELEVATION = 50;
const SIN = Math.sin(ELEVATION * Math.PI / 180);
const COS = Math.cos(ELEVATION * Math.PI / 180);
// The veil's plane (lib/stargate-parts.js VEIL_Z), where the jet starts.
const VEIL_Z = RING_Z + 0.35;
// The jet's length along its axis at full extension. Chosen so that the head's lowest point on
// screen, while it hangs, is 12 tiles south of the ring plane, less a tenth of a tile: measured on
// the painted frames at 13.8 in the picture's y, and the game draws the sheet 6 px lower with the
// veil (prototypes/entities.lua VEIL_DY). The recoil overshoots by a quarter of a tile.
const LENGTH = 11.75;
// The axis height: the ring's centre at the veil, sinking to HEAD_HEIGHT at full length.
const HEAD_HEIGHT = 1.7;
// Radii: the base fills the ring's opening, and the jet narrows towards TIP_RADIUS behind its head.
const BASE_RADIUS = RING.inner - 0.15;
const TIP_RADIUS = 2.3;
const TAPER = 3.6; // tiles over which the base's extra width falls to a third
const CAP = 3; // length of the rounded head
const SPRAY = 110; // drops thrown off the head
// The painted picture: model x and screen y in tiles (screen y = z - height * cot(elevation)), at
// PIXELS per tile. The sheet is half resolution (32 px per tile), so this is twice its detail.
export const BOUNDS = { x0: -5.75, x1: 5.75, y0: -5, y1: 15.5 };
const PIXELS = 64;
// Timeline in ticks. The burst takes 0.6 s (a faster one, 0.3 s, looked too sudden in game), and
// the collapse ends with the opening sound's slurp back, at 1.5 s.
const BURST = 36, HOLD = 56, END = 90.5;
// The burst's easing, 1 - (1 - x) ** BURST_EASE: out fast, slowing to full length (2.4 was too sudden).
const BURST_EASE = 1.7;

const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const smoothstep = (a, b, x) => {
  const t = clamp((x - a) / (b - a));
  return t * t * (3 - 2 * t);
};

// Value noise on a fixed lattice of hashed numbers, so every run paints the same picture.
const LATTICE = 32, MASK = LATTICE - 1;
const lattice = new Float32Array(LATTICE ** 3);
for (let i = 0; i < lattice.length; i++) {
  let h = Math.imul(i + 0x9e3779b9, 0x85ebca6b);
  h ^= h >>> 13;
  h = Math.imul(h, 0xc2b2ae35);
  h ^= h >>> 16;
  lattice[i] = (h >>> 0) / 4294967296;
}
function noise3(x, y, z) {
  const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z);
  let fx = x - xi, fy = y - yi, fz = z - zi;
  fx = fx * fx * (3 - 2 * fx);
  fy = fy * fy * (3 - 2 * fy);
  fz = fz * fz * (3 - 2 * fz);
  const x0 = xi & MASK, x1 = (xi + 1) & MASK;
  const y0 = (yi & MASK) * LATTICE, y1 = ((yi + 1) & MASK) * LATTICE;
  const z0 = (zi & MASK) * LATTICE * LATTICE, z1 = ((zi + 1) & MASK) * LATTICE * LATTICE;
  const a = lattice[z0 + y0 + x0], b = lattice[z0 + y0 + x1], c = lattice[z0 + y1 + x0], d = lattice[z0 + y1 + x1];
  const e = lattice[z1 + y0 + x0], f = lattice[z1 + y0 + x1], g = lattice[z1 + y1 + x0], h = lattice[z1 + y1 + x1];
  const near = a + (b - a) * fx + (c + (d - c) * fx - a - (b - a) * fx) * fy;
  const far = e + (f - e) * fx + (g + (h - g) * fx - e - (f - e) * fx) * fy;
  return near + (far - near) * fz;
}

const TABLE = 32; // table samples per tile along the axis
const SAMPLES = Math.ceil((LENGTH * 1.1 + 1) * TABLE) + 2;

/**
 * The jet at tick `T`: its length, and per sample along its axis the radius, the axis height and
 * sideways sway, the surface turbulence's strength, and the swirl's turn (as a cosine and sine).
 */
function jetAt(T) {
  let length, girth = 1, gain = 1, rough = 1, drain = 0;
  if (T < BURST) {
    // Out fast, slowing as it reaches full length.
    const x = T / BURST;
    length = LENGTH * (1 - (1 - x) ** BURST_EASE);
    girth = 0.8 + 0.2 * smoothstep(0, 0.6, x);
    gain = 1.25 - 0.25 * x;
  } else if (T < HOLD) {
    // A small recoil as it stops, then it hangs.
    const since = T - BURST;
    length = LENGTH * (1 + 0.035 * Math.exp(-since / 6) * Math.sin(since * 0.55));
  } else {
    // Slow to let go, then sucked back ever faster, thinning as it drains.
    const x = clamp((T - HOLD) / (END - HOLD));
    length = LENGTH * (1 - x ** 2.1);
    girth = 1 - 0.45 * x ** 1.4;
    gain = (1 - 0.3 * x) * (1 - smoothstep(0.74, 1, x));
    rough = 1 + 0.9 * x;
    drain = x;
  }
  const radius = new Float32Array(SAMPLES), axis = new Float32Array(SAMPLES), sway = new Float32Array(SAMPLES);
  const amp = new Float32Array(SAMPLES), cos = new Float32Array(SAMPLES), sin = new Float32Array(SAMPLES);
  // Draining, the head draws out into a longer point.
  const cap = Math.min(CAP * (1 + 1.3 * drain), length);
  // The swirl: the whole surface turns about the axis, further along it the more it is twisted.
  const swirl = 0.07 * T;
  let widest = 0;
  for (let i = 0; i < SAMPLES; i++) {
    const s = i / TABLE;
    const along = s / LENGTH;
    axis[i] = RING.cy - (RING.cy - HEAD_HEIGHT) * Math.min(1.1, along) ** 1.3;
    // The jet whips a little from side to side, more towards its head.
    sway[i] = 0.16 * along * Math.sin(0.55 * s - 0.33 * T);
    cos[i] = Math.cos(swirl + 0.16 * s);
    sin[i] = Math.sin(swirl + 0.16 * s);
    if (s >= length) continue;
    const body = (TIP_RADIUS + (BASE_RADIUS - TIP_RADIUS) * Math.exp(-s / TAPER)) * (girth + (1 - girth) * Math.exp(-s / 1.2));
    // The head billows a little wider than the neck behind it, as the front of a starting jet does.
    const bulge = 0.28 * (1 - drain) * Math.exp(-(((s - (length - 2.3)) / 1.6) ** 2)) * smoothstep(3, 8, length);
    // Swells that travel along the jet, as a stream of liquid beads before it breaks up.
    const beads = 1 + 0.075 * smoothstep(1, 4.5, s) * Math.sin(1.25 * (s - 0.9 * length) - 0.3 * T);
    const x = clamp((s - (length - cap)) / cap);
    radius[i] = (body + bulge) * beads * Math.sqrt(1 - x * x);
    // Calm at the ring, where it must stay inside the opening, rougher along the jet, and
    // roughest at the head once that is clear of the ring.
    amp[i] = 0.03 + (0.12 + 0.2 * smoothstep(length - 5, length, s) * smoothstep(1.5, 6, length)) * smoothstep(0, 3, s) * rough;
    widest = Math.max(widest, radius[i] * (1 + amp[i]) + Math.abs(sway[i]));
  }
  return {
    T, length, radius, axis, sway, amp, cos, sin, widest, gain,
    // Sucked back in, the surface's lumps draw out along the flow.
    stretch: 1 - 0.45 * drain,
    // How hard it is still bursting: 1 as it leaves the ring, 0 once it hangs.
    burst: 1 - smoothstep(0.5 * BURST, 1.4 * BURST, T),
    // Surface features ride out with the jet, and back in as it collapses.
    flow: 0.9 * length + 0.12 * T,
    // A slide through the noise, so the surface also churns where nothing flows.
    slide: 0.09 * T
  };
}

/** The surface turbulence at radial offset (x, dh) from the axis, `s` tiles along it: about -1 to 1. */
function turbulence(jet, x, dh, s) {
  const k = s * TABLE, i = k | 0, f = k - i;
  const c = jet.cos[i] + (jet.cos[i + 1] - jet.cos[i]) * f, sn = jet.sin[i] + (jet.sin[i + 1] - jet.sin[i]) * f;
  const u = x * c - dh * sn, w = x * sn + dh * c;
  const q = s - jet.flow;
  // Lumps stretched along the flow, with two finer octaves.
  const n = noise3(u * 0.4 + jet.slide + 3.1, w * 0.4 - jet.slide + 7.7, q * 0.24 * jet.stretch)
    + 0.5 * noise3(u * 0.9 - jet.slide + 11.3, w * 0.9 + 5.2, q * 0.55 * jet.stretch + 2.4)
    + 0.25 * noise3(u * 2.0 + 1.7, w * 2.0 + jet.slide + 9.1, q * 1.2 + 6.6);
  return clamp((n / 1.75 - 0.5) * 3.4, -1, 1);
}

/** Negative inside the jet, positive outside, about zero on its surface (tiles). */
function field(jet, x, h, z) {
  const s = Math.max(0, z - VEIL_Z);
  if (s >= jet.length) return 1;
  const k = s * TABLE, i = k | 0, f = k - i;
  const R = jet.radius[i] + (jet.radius[i + 1] - jet.radius[i]) * f;
  const dh = h - (jet.axis[i] + (jet.axis[i + 1] - jet.axis[i]) * f);
  const dx = x - jet.sway[i];
  return Math.hypot(dx, dh) - R * (1 + jet.amp[i] * turbulence(jet, dx, dh, s));
}

/** The head's distance along the axis at tick `T` (the burst's part of jetAt), for the spray. */
const burstLength = (T) => LENGTH * (1 - (1 - clamp(T / BURST)) ** BURST_EASE);

// A hashed number in 0 to 1 for drop `k`, property `n`.
const chance = (k, n) => lattice[(k * 131 + n * 17 + 5) % lattice.length];

/**
 * The spray: drops thrown forward and outward off the head while it bursts, slowed by drag and
 * falling. Each is a short streak along its path, added to `values` as light.
 */
function spray(jet, values, width, height, pixels) {
  const T = jet.T;
  const place = (k, age) => {
    const T0 = 1.5 + 15 * chance(k, 1);
    const s0 = Math.max(0.3, burstLength(T0) - CAP * chance(k, 2));
    const i = Math.min(SAMPLES - 1, (s0 * TABLE) | 0);
    const angle = 2 * Math.PI * chance(k, 3);
    const r0 = (TIP_RADIUS + 0.4) * (0.75 + 0.35 * chance(k, 8));
    // Head speed at launch, tiles per tick.
    const speed = LENGTH * BURST_EASE / BURST * (1 - clamp(T0 / BURST)) ** (BURST_EASE - 1);
    const forward = speed * (0.25 + 0.6 * chance(k, 4)), outward = 0.05 + 0.2 * chance(k, 5);
    // Drag: the distance covered tends to velocity * DRAG.
    const DRAG = 6, reach = DRAG * (1 - Math.exp(-age / DRAG));
    const x = Math.cos(angle) * (r0 + outward * reach);
    const h = jet.axis[i] + Math.sin(angle) * (r0 + outward * reach) - 0.004 * age * age;
    const z = VEIL_Z + s0 + forward * reach;
    return [x, z - Math.max(0, h) * COS / SIN];
  };
  for (let k = 0; k < SPRAY; k++) {
    const age = T - (1.5 + 15 * chance(k, 1));
    const life = 9 + 20 * chance(k, 6);
    if (age <= 0 || age >= life) continue;
    const strength = 0.8 * smoothstep(0, 1.5, age) * (1 - smoothstep(0.45 * life, life, age));
    const size = 0.06 + 0.1 * chance(k, 7) ** 2;
    const [x1, y1] = place(k, age), [x0, y0] = place(k, Math.max(0, age - 0.8));
    const reach = size * 2.6;
    const px0 = Math.max(0, Math.floor((Math.min(x0, x1) - reach - BOUNDS.x0) * pixels));
    const px1 = Math.min(width - 1, Math.ceil((Math.max(x0, x1) + reach - BOUNDS.x0) * pixels));
    const py0 = Math.max(0, Math.floor((Math.min(y0, y1) - reach - BOUNDS.y0) * pixels));
    const py1 = Math.min(height - 1, Math.ceil((Math.max(y0, y1) + reach - BOUNDS.y0) * pixels));
    const dx = x1 - x0, dy = y1 - y0, span = dx * dx + dy * dy || 1e-9;
    for (let py = py0; py <= py1; py++) {
      for (let px = px0; px <= px1; px++) {
        const X = BOUNDS.x0 + (px + 0.5) / pixels, Y = BOUNDS.y0 + (py + 0.5) / pixels;
        // Distance to the streak, which is thickest and brightest at its leading end.
        const along = clamp(((X - x0) * dx + (Y - y0) * dy) / span);
        const d = Math.hypot(X - x0 - dx * along, Y - y0 - dy * along) / (size * (0.7 + 0.3 * along));
        values[py * width + px] += strength * (0.5 + 0.5 * along) * Math.exp(-d * d);
      }
    }
  }
}

// Light on the surface: from above and the west, as the game's sun, but only for its glints.
const LIGHT = (() => {
  const l = [-0.55, 0.7, 0.45], n = Math.hypot(...l);
  const hv = [l[0] / n, l[1] / n + SIN, l[2] / n + COS], m = Math.hypot(...hv);
  return { x: l[0] / n, y: l[1] / n, z: l[2] / n, hx: hv[0] / m, hy: hv[1] / m, hz: hv[2] / m };
})();

// Brightness to colour, in the veil's blues (lib/stargate-parts.js drawVeilShape): deep blue,
// electric blue, aqua, white.
const RAMP = [
  [0, 0, 0, 0],
  [0.22, 0.02, 0.13, 0.5],
  [0.45, 0.06, 0.4, 0.92],
  [0.68, 0.18, 0.72, 1],
  [0.88, 0.6, 0.93, 1],
  [1.08, 1, 1, 1]
];
function colour(v, out, o) {
  let k = 1;
  while (k < RAMP.length - 1 && v > RAMP[k][0]) k++;
  const a = RAMP[k - 1], b = RAMP[k];
  const t = clamp((v - a[0]) / (b[0] - a[0]));
  out[o] = 255 * (a[1] + (b[1] - a[1]) * t);
  out[o + 1] = 255 * (a[2] + (b[2] - a[2]) * t);
  out[o + 2] = 255 * (a[3] + (b[3] - a[3]) * t);
  out[o + 3] = 255;
}

/** Blurs `values` in place by three box passes of `radius` pixels each way (close to a Gaussian). */
function blur(values, width, height, radius) {
  const line = new Float32Array(Math.max(width, height));
  const pass = (start, step, count) => {
    for (let i = 0; i < count; i++) line[i] = values[start + i * step];
    let sum = 0;
    for (let i = -radius; i <= radius; i++) sum += line[clamp(i, 0, count - 1)];
    for (let i = 0; i < count; i++) {
      values[start + i * step] = sum / (2 * radius + 1);
      sum += line[Math.min(count - 1, i + radius + 1)] - line[Math.max(0, i - radius)];
    }
  };
  for (let n = 0; n < 3; n++) {
    for (let y = 0; y < height; y++) pass(y * width, 1, width);
    for (let x = 0; x < width; x++) pass(x, width, height);
  }
}

/**
 * Paints the kawoosh `t` (0 to 1) into its play as light on black: RGBA bytes, `pixels` per tile,
 * over BOUNDS. Row 0 is the north edge.
 */
export function paintKawoosh(t, pixels = PIXELS) {
  const width = Math.round((BOUNDS.x1 - BOUNDS.x0) * pixels), height = Math.round((BOUNDS.y1 - BOUNDS.y0) * pixels);
  const jet = jetAt(t * TICKS);
  const values = new Float32Array(width * height);
  const STEP = 0.1, EPS = 0.05;
  // The ring is sunk into the gate's deck (lib/stargate-parts.js, SUNK): nothing of the jet below the
  // deck shows.
  const low = Math.max(HEAD_HEIGHT - 0.4 - jet.widest, DECK_HEIGHT) / SIN, high = (RING.cy + jet.widest) / SIN;
  const inside = (X, l, Y) => field(jet, X, l * SIN, Y + l * COS) < 0;
  // Closes in on the surface between sight line distances `out` (outside) and `within` (inside).
  const surface = (X, Y, out, within) => {
    for (let n = 0; n < 4; n++) {
      const m = (out + within) / 2;
      if (inside(X, m, Y)) within = m; else out = m;
    }
    return (out + within) / 2;
  };
  for (let py = 0; py < height; py++) {
    const Y = BOUNDS.y0 + (py + 0.5) / pixels;
    // A sight line through screen point (X, Y) is (X, l * SIN, Y + l * COS). Keep the part of it
    // over the jet's span along z and within its height.
    const from = Math.min(high, (VEIL_Z + jet.length - Y) / COS), to = Math.max(low, (VEIL_Z - Y) / COS);
    if (from <= to) continue;
    for (let px = 0; px < width; px++) {
      const X = BOUNDS.x0 + (px + 0.5) / pixels;
      if (Math.abs(X) > jet.widest) continue;
      // March from the camera's side: the first sample inside is behind the surface the camera
      // sees, and the last one is before the far side.
      // Every sight line samples the same distances, so neighbouring ones find the same lumps
      // where they graze the surface; samples that start at each line's own end show as bands.
      let first = NaN, last = NaN, before = from + STEP;
      for (let l = Math.floor(from / STEP) * STEP; l > to; l -= STEP) {
        const h = l * SIN, z = Y + l * COS;
        const s = z - VEIL_Z, k = s * TABLE, i = k | 0, f = k - i;
        const R = jet.radius[i] + (jet.radius[i + 1] - jet.radius[i]) * f;
        const dx = X - jet.sway[i], dh = h - (jet.axis[i] + (jet.axis[i + 1] - jet.axis[i]) * f);
        const r = Math.hypot(dx, dh), A = jet.amp[i];
        // Only the shell where the turbulence decides needs the noise.
        if (r < R * (1 - A) || (r < R * (1 + A) && r < R * (1 + A * turbulence(jet, dx, dh, s)))) {
          if (first !== first) {
            first = l;
            before = l + STEP;
          }
          last = l;
        }
      }
      if (first !== first) continue;
      const hit = before > from ? first : surface(X, Y, before, first);
      const exit = last - STEP <= to ? last : surface(X, Y, last - STEP, last);
      // The depth of light along the sight line, which makes the middle bright and the edges dim.
      const depth = hit - exit;
      const h = hit * SIN, z = Y + hit * COS, s = Math.max(0, z - VEIL_Z), i = (s * TABLE) | 0;
      const g = field(jet, X, h, z);
      let nx = field(jet, X + EPS, h, z) - g, ny = field(jet, X, h + EPS, z) - g, nz = field(jet, X, h, z + EPS) - g;
      const n = Math.hypot(nx, ny, nz) || 1;
      nx /= n; ny /= n; nz /= n;
      const facing = Math.max(0, ny * SIN + nz * COS);
      const lit = Math.max(0, nx * LIGHT.x + ny * LIGHT.y + nz * LIGHT.z);
      const glint = Math.max(0, nx * LIGHT.hx + ny * LIGHT.hy + nz * LIGHT.hz) ** 24;
      const body = 1 - Math.exp(-depth / 4.5);
      // The share of the jet's full width the sight line crosses: 1 down its middle, 0 at its edges.
      const core = smoothstep(0.5, 1.05, depth * SIN / (2 * jet.radius[i] + 0.5));
      // Crests of the turbulence are brighter than its troughs.
      const dx = X - jet.sway[i], dh = h - jet.axis[i];
      const crest = turbulence(jet, dx, dh, s);
      // Fine bright veins that ride the flow, like light through moving water.
      const c = jet.cos[i], sn = jet.sin[i], u = dx * c - dh * sn, w = dx * sn + dh * c, q = s - jet.flow;
      const ridge = 1 - Math.abs(2 * noise3(u * 1.25 + 4.4 + jet.slide, w * 1.25 + 8.8, q * 0.42 - jet.slide) - 1);
      const veins = smoothstep(0.8, 0.98, ridge);
      const head = Math.exp(-(jet.length - s) / 2) * (0.25 + 0.75 * jet.burst);
      let v = 0.06 + 0.34 * body + 0.2 * core + 0.1 * crest + 0.2 * lit * facing + 0.55 * glint
        + 0.26 * veins * (0.5 + 0.5 * crest) + 0.3 * head
        // Sight lines over the ring end at the veil, so the jet is shallow there; this keeps its
        // root as bright as the rest.
        + 0.2 * Math.exp(-s / 2.4);
      // Thin edges fade out instead of ending in a step.
      v *= smoothstep(0, 1.1, depth);
      values[py * width + px] = Math.max(0, v) * jet.gain;
    }
  }
  spray(jet, values, width, height, pixels);
  // A soft glow around the whole jet, which adds little where the jet is already bright.
  const halo = Float32Array.from(values);
  blur(halo, width, height, Math.max(1, Math.round(0.2 * pixels)));
  const out = new Uint8ClampedArray(width * height * 4);
  for (let py = 0; py < height; py++) {
    for (let px = 0; px < width; px++) {
      const i = py * width + px;
      // Nothing may reach the picture's edge, or the sheet would show it.
      const edge = Math.min(px, width - 1 - px, py, height - 1 - py) / (0.5 * pixels);
      colour((values[i] + 0.45 * halo[i] * (1 - clamp(values[i]))) * clamp(edge), out, i * 4);
    }
  }
  return { width, height, data: out };
}

export default {
  // The picture reaches 15 tiles south of the gate's centre, so the canvas does too.
  tiles: [12, 28],
  height: 0.1,
  elevation: ELEVATION,
  frames: 1,
  loop: FRAMES,
  fps: FRAMES * 60 / TICKS,
  export: "stargate-network/graphics/entity/kawoosh/kawoosh",
  variants: ["kawoosh"],
  labels: { variant: "Effect", idle: "Nothing (main and shadow are empty)" },
  layers: [
    { name: "glow", tag: "kawoosh", glow: true, unoccluded: true, variant: "kawoosh", frames: FRAMES, halfRes: true, preview: { variant: "kawoosh" } }
  ],
  ground: { file: "factorio:base/graphics/terrain/grass-1.png", y: 320, size: 256, count: 16 },

  build() {
    const root = new THREE.Group();
    const canvas = document.createElement("canvas");
    canvas.width = Math.round((BOUNDS.x1 - BOUNDS.x0) * PIXELS);
    canvas.height = Math.round((BOUNDS.y1 - BOUNDS.y0) * PIXELS);
    const texture = new THREE.CanvasTexture(canvas);
    // Painted values are display colours; without this the sRGB output would lift faint ones.
    texture.colorSpace = THREE.SRGBColorSpace;
    const material = new THREE.MeshStandardMaterial({ color: 0x000000, emissive: 0xffffff, emissiveMap: texture });
    material.userData.tag = "kawoosh";
    // On the ground, where a tile of the plane is a tile of the sheet both ways.
    const plane = part(root, new THREE.PlaneGeometry(BOUNDS.x1 - BOUNDS.x0, BOUNDS.y1 - BOUNDS.y0), material,
      [(BOUNDS.x0 + BOUNDS.x1) / 2, 0, (BOUNDS.y0 + BOUNDS.y1) / 2], [-Math.PI / 2, 0, 0]);
    plane.userData.noCastShadow = true;
    plane.visible = false;
    root.userData = { canvas, texture, plane };
    return root;
  },

  setVariant(root, name) {
    root.userData.plane.visible = name === "kawoosh";
  },

  // `t` runs 0 to 1 over the play; each frame shows the middle of its two ticks.
  animate(root, t) {
    const { canvas, texture, plane } = root.userData;
    if (!plane.visible) return;
    const { width, height, data } = paintKawoosh(t + 0.5 / FRAMES);
    canvas.getContext("2d").putImageData(new ImageData(data, width, height), 0, 0);
    texture.needsUpdate = true;
  }
};
