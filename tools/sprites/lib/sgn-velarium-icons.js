// Draft item icons for Stargate Network's velarium chain (stargate-network/PLAN.md, "Velarium"):
// the chunk, ore, crude, stable, and unstable velarium, liquid velarium (a fluid), the velarium
// crystal, the velarium pellet, and the velarium plate. Prototypes, 2026-12-21, for the user to judge.
//
// Velarium is a dense, dark metal with a faint cyan sheen, the colour of the gate's veil. Unstable
// velarium is the same metal with an amber glow under its surface. The crystal is a stepped metallic
// hopper crystal, as bismuth grows, not glass. Nothing is traced from the shows.
//
// Each icon is painted on the CPU by lib/sgn-velarium-tracer.js and shown on a square plane that faces
// a level camera, as the Control Crystal's is, so the icon renderer only frames and scales it.
// `paintVelarium(name, size)` runs in Node for quick stills.
import * as THREE from "three";
import {
  RAD, TAU, add, mul, mix, hex, clamp, smooth, fbm, veins, noise, random, norm,
  rot, yaw, pitch, roll, IDENTITY, prism, ngon, rock, part, sdfPart, metal, paint, studio
} from "./sgn-velarium-tracer.js";

const CYAN = 0x2fd2ff, AMBER = 0xff9238;
const SHEEN = (s) => mul(hex(CYAN), s);
// What velarium mirrors: the studio a little cooler and towards cyan.
const COOL = [0.72, 0.93, 1.06];

// ---------------------------------------------------------------------------------------------
// Signed distances.
const sdBox = (q, b) => {
  const d = [Math.abs(q[0]) - b[0], Math.abs(q[1]) - b[1], Math.abs(q[2]) - b[2]];
  return Math.hypot(Math.max(d[0], 0), Math.max(d[1], 0), Math.max(d[2], 0)) + Math.min(Math.max(d[0], d[1], d[2]), 0);
};
/** A cone with round ends along y: radius `r1` at the bottom (y = 0) and `r2` at `h`. */
function sdRoundCone(q, r1, r2, h) {
  const b = (r1 - r2) / h, a = Math.sqrt(1 - b * b);
  const x = Math.hypot(q[0], q[2]), y = q[1];
  const k = -b * x + a * y;
  if (k < 0) return Math.hypot(x, y) - r1;
  if (k > a * h) return Math.hypot(x, y - h) - r2;
  return a * x + b * y - r1;
}
const sdCapsule = (q, h, r) => Math.hypot(q[0], q[1] - clamp(q[1], -h, h), q[2]) - r;

// ---------------------------------------------------------------------------------------------
// Materials.
/** Velarium as metal: dark, with the veil's cyan at grazing angles. */
const VELARIUM = (extra = {}) => metal(0x3a3d42, 0.26, { metalness: 0.9, grain: 6, sheen: SHEEN(0.3), mirrorTint: COOL, ...extra });

// ---------------------------------------------------------------------------------------------
// 1. The chunk: one asteroid rock, warm tan stone with veins and patches of velarium (picked by the
// user, 2026-12-21, over a duller brown-grey stone).
function chunk(variant = 1) {
  const rand = random(1000 + variant * 77);
  const shift = [rand() * 9, rand() * 9, rand() * 9];
  const stone = hex(0x6a5a46), stone2 = hex(0x4e4236), vel = hex(0x46525e);
  const mat = metal(0x5a524b, 0.85, {
    metalness: 0.05, grain: 7, pit: 0.9, bump: [1.3, 5.5],
    vary(q) {
      const p = add(mul(q, 2.4), shift);
      const patch = smooth(0.53, 0.57, fbm(p));
      const vein = veins(add(mul(q, 3.1), shift), 0.035);
      const v = Math.max(patch, vein);
      const dark = smooth(0.35, 0.65, fbm(add(mul(q, 1.6), shift)));
      return {
        color: mix(mix(stone, stone2, dark), vel, v), metalness: 0.05 + 0.9 * v, rough: 0.85 - 0.68 * v,
        sheen: SHEEN(0.6 * v), mirrorTint: v > 0.5 ? COOL : null, bump: [1.3 * (1 - v) + 0.1, 5.5]
      };
    }
  });
  const R = pitch((rand() - 0.5) * 0.6, yaw(rand() * TAU));
  const main = rock(rand, { rx: 0.62, ry: 0.5, rz: 0.55, count: 22, jitter: 0.2, floor: 0 });
  const parts = [part(main, mat, { R, bevel: 0.07 })];
  // A second lump grown into the first, so the outline is not one convex shape.
  const lump = rock(rand, { rx: 0.38, ry: 0.32, rz: 0.36, count: 14, jitter: 0.22, floor: 0 });
  const a = rand() * TAU;
  parts.push(part(lump, mat, { R: yaw(rand() * TAU), at: [0.42 * Math.cos(a), 0.18 * (rand() - 0.3), 0.3 * Math.sin(a)], bevel: 0.06 }));
  return { parts, elevation: 38, exposure: 0.7, fill: 0.95, ambient: [[0.1, 0.1, 0.1], [0.42, 0.44, 0.48]] };
}

// ---------------------------------------------------------------------------------------------
// 2. The ore: a scatter of angular lumps of dark, glinting velarium ore, as vanilla ores lie.
const ORE_LAYOUTS = [
  [[-0.5, -0.42, 0.42], [0.48, -0.5, 0.36], [-0.45, 0.45, 0.38], [0.45, 0.42, 0.44], [0.02, 0.0, 0.3]],
  [[-0.48, -0.3, 0.46], [0.42, -0.52, 0.34], [0.5, 0.25, 0.4], [-0.38, 0.52, 0.34], [0.05, 0.12, 0.28]],
  [[-0.2, -0.48, 0.44], [0.52, -0.2, 0.36], [-0.55, 0.2, 0.36], [0.3, 0.5, 0.42], [-0.12, 0.32, 0.26]],
  [[-0.46, -0.46, 0.38], [0.3, -0.48, 0.44], [-0.5, 0.36, 0.42], [0.5, 0.4, 0.32], [0.16, 0.0, 0.3]]
];
function ore(variant = 0) {
  const rand = random(2000 + variant * 131);
  const shift = [rand() * 9, rand() * 9, rand() * 9];
  const base = hex(0x3b3f45), crust = hex(0x2e2c2a);
  const mat = VELARIUM({
    rough: 0.32, grain: 8, bump: [0.55, 8], sheen: SHEEN(0.42),
    vary(q) {
      // Dull rock left in the hollows.
      const c = smooth(0.55, 0.68, fbm(add(mul(q, 5), shift)));
      return { color: mix(base, crust, c), metalness: 0.9 - 0.6 * c, rough: 0.3 + 0.45 * c };
    }
  });
  const parts = ORE_LAYOUTS[variant % ORE_LAYOUTS.length].map(([x, z, s]) => {
    const planes = rock(rand, { rx: s * (0.9 + 0.3 * rand()), ry: s * 0.62, rz: s * (0.75 + 0.3 * rand()), count: 10 + Math.floor(rand() * 3), jitter: 0.32, floor: 0.6 });
    return part(planes, mat, { R: yaw(rand() * TAU), at: [x, 0, z], bevel: 0.035 });
  });
  return { parts, elevation: 44, exposure: 0.72, fill: 0.95 };
}

// ---------------------------------------------------------------------------------------------
// 3. Crude velarium: one rough cast ingot, pitted, with slag and brown scale on it.
function crude() {
  const shift = [3.1, 7.7, 1.3];
  const iron = hex(0x4a4a4b), scale = hex(0x5c4637), slag = hex(0x2b2826);
  const mat = metal(0x45474a, 0.55, {
    metalness: 0.6, grain: 7, pit: 1, bump: [1.6, 7],
    vary(q) {
      const s = smooth(0.52, 0.66, fbm(add(mul(q, 3.2), shift)));
      const k = smooth(0.6, 0.72, fbm(add(mul(q, 7), shift)));
      return {
        color: mix(mix(iron, scale, s), slag, k), metalness: 0.65 - 0.5 * s - 0.3 * k, rough: 0.5 + 0.35 * s,
        sheen: SHEEN(0.18 * (1 - s))
      };
    }
  });
  const ingot = prism([[0.72, 0.36], [-0.72, 0.36], [-0.72, -0.36], [0.72, -0.36]], -0.17, 0.2, { taper: 0.76 });
  const R = yaw(-28 * RAD);
  return { parts: [part(ingot, mat, { R, bevel: 0.07 })], elevation: 42, exposure: 0.72, fill: 0.93 };
}

// ---------------------------------------------------------------------------------------------
// 4 and 5. Stable and unstable velarium: polished faceted nuggets, as the uranium pair are drawn.
function nuggets(mat) {
  const rand = random(4242);
  const big = rock(rand, { rx: 0.52, ry: 0.3, rz: 0.46, count: 18, jitter: 0.1, floor: 0.7 });
  const small = rock(rand, { rx: 0.3, ry: 0.2, rz: 0.27, count: 14, jitter: 0.1, floor: 0.7 });
  return [
    part(big, mat, { R: roll(-6 * RAD, yaw(12 * RAD)), at: [-0.12, 0.06, 0.1], bevel: 0.04 }),
    part(small, mat, { R: roll(10 * RAD, yaw(40 * RAD)), at: [0.5, 0.0, -0.44], bevel: 0.035 })
  ];
}
function stable() {
  const mat = VELARIUM({ color: hex(0x323a46), rough: 0.08, grain: 5, bump: [0.1, 4], sheen: SHEEN(0.75) });
  return { parts: nuggets(mat), elevation: 42, exposure: 0.78, fill: 0.94, near: 0.7 };
}
function unstable() {
  const glow = hex(AMBER), deep = hex(0xb8430e);
  const mat = VELARIUM({
    color: hex(0x2c3442), rough: 0.1, grain: 5, bump: [0.1, 4], sheen: SHEEN(0.2),
    // Amber light seeping through fine cracks, and a warm glow from under the surface that shows
    // most where the surface is seen edge on.
    emit(q, cosv) {
      const crack = veins(mul(add(q, [1.7, 0.3, 2.9]), 3.1), 0.03);
      const crack2 = veins(mul(add(q, [5.1, 2.2, 0.4]), 6.3), 0.022);
      const under = 0.25 + 0.75 * fbm(mul(add(q, [9.1, 1.4, 3.3]), 2.4));
      return add(mul(glow, 2.6 * crack + 1.4 * crack2), mul(mix(deep, glow, 0.5), 0.3 * under * (0.1 + 0.9 * (1 - cosv) ** 2)));
    }
  });
  return { parts: nuggets(mat), elevation: 42, exposure: 0.78, fill: 0.92, glowHalo: 0.55, glowRadius: 3.2, near: 0.7 };
}

// ---------------------------------------------------------------------------------------------
// 6. Liquid velarium: a drop of liquid metal, as vanilla draws fluids. It is unstable velarium
// quenched, so it carries the unstable icon's look (the user, 2026-12-21): dark blue metal with amber
// light in fine, flowing streaks and a warm glow from under its surface.
/** A mirror world for liquid metal: a sharp horizon, dark below and pale above, with the studio's lights. */
function chrome(d, blur) {
  const t = smooth(-0.04 - blur, 0.04 + blur, d[1] + 0.08);
  const sky = mix([0.35, 0.5, 0.66], [1.1, 1.2, 1.3], smooth(0, 0.9, d[1]));
  const ground = mix([0.01, 0.02, 0.035], [0.06, 0.1, 0.14], smooth(-1, -0.15, d[1]));
  return add(mix(ground, sky, t), mul(studio(d, blur), 0.45));
}
function liquid() {
  // Mostly the light oil it was quenched in (1 unstable velarium to 20 light oil; the user asked for
  // less of the dark metal, 2026-12-21): the oil's gold, with small dark blue flecks of the metal and
  // the amber streaks of its glow.
  const glow = hex(AMBER), deep = hex(0xb8430e);
  const oil = hex(0xc99a2e), metalBlue = hex(0x2c3442);
  const shift = [2.3, 5.9, 4.1];
  const mat = metal(0xc99a2e, 0.06, { metalness: 0.55, diffuse: 0.35, grain: 3, sheen: SHEEN(0.12), mirrorTint: [1.05, 0.9, 0.62],
    vary(q) {
      // Flecks where the noise is highest, about a sixth of the surface. At a tenth they vanished and
      // the drop read as plain light oil (seen in a draft).
      const fleck = smooth(0.55, 0.61, fbm(add(mul(q, 4.2), shift)));
      return { color: mix(oil, metalBlue, fleck), metalness: 0.55 + 0.4 * fleck, rough: 0.06 };
    },
    // As the unstable nuggets' cracks, but stretched along the drop, as streaks in a flowing liquid.
    emit(q, cosv) {
      const flow = [q[0] * 3.4, q[1] * 1.3, q[2] * 3.4];
      const streak = veins(add(flow, [1.7, 0.3, 2.9]), 0.03);
      const under = 0.25 + 0.75 * fbm(mul(add(q, [9.1, 1.4, 3.3]), 2.4));
      return add(mul(glow, 1.6 * streak), mul(mix(deep, glow, 0.5), 0.25 * under * (0.1 + 0.9 * (1 - cosv) ** 2)));
    } });
  const drop = sdfPart((q) => sdRoundCone(q, 0.44, 0.015, 0.92), [0.46, 0.96, 0.46], mat, { at: [0, -0.44, 0] });
  // The extent is from the drop's foot: move its box up so it frames the drop.
  drop.points = drop.points.map((p) => [p[0], p[1] < -0.44 ? -0.44 - 0.46 : p[1] + 0.02, p[2]]);
  const bead = sdfPart((q) => Math.hypot(...q) - 0.13, [0.13, 0.13, 0.13], mat, { at: [0.5, -0.72, 0.15] });
  return { parts: [drop, bead], elevation: 18, exposure: 0.66, fill: 0.9, middle: [0, -0.1, 0.1], env: chrome,
    glowHalo: 0.55, glowRadius: 3.2 };
}

// ---------------------------------------------------------------------------------------------
// 7. The velarium crystal: a hopper crystal, its faces sunk in square steps and its edges raised,
// as bismuth grows. The steps take a thin film's colours, from the veil's cyan to deep blue.
function hopper(A, steps, w, d) {
  const pockets = [];
  for (let k = 0; k < steps; k++) {
    const lateral = A - (k + 1) * w, top = A - (k + 1) * d;
    // A box from the step's floor to well outside the face, for each of the six faces.
    for (let axis = 0; axis < 3; axis++) for (const sign of [1, -1]) {
      const c = [0, 0, 0], b = [lateral, lateral, lateral];
      c[axis] = sign * (top + 0.5);
      b[axis] = 0.5;
      pockets.push([c, b]);
    }
  }
  return (q) => {
    let pocket = Infinity;
    for (const [c, b] of pockets) pocket = Math.min(pocket, sdBox([q[0] - c[0], q[1] - c[1], q[2] - c[2]], b));
    return Math.max(sdBox(q, [A, A, A]), -pocket);
  };
}
const GUNMETAL = hex(0x3a4048);
const FILM = [0x27b4dc, 0x2a5fc0, 0x4a3fae, 0x2398b0, 0x27c0b0, 0x2a5fc0].map(hex);
function film(t) {
  const x = ((t % 1) + 1) % 1 * FILM.length, k = Math.floor(x), f = smooth(0, 1, x - k);
  return mix(FILM[k], FILM[(k + 1) % FILM.length], f);
}
function crystalScene() {
  const A = 0.5, steps = 3, w = 0.13, d = 0.09;
  const mat = metal(0x2fd2ff, 0.14, {
    metalness: 1, grain: 4, mirrorTint: [1, 1, 1],
    vary(q) {
      const m = Math.max(Math.abs(q[0]), Math.abs(q[1]), Math.abs(q[2]));
      const step = (A - m) / d;
      const rim = smooth(0.25, 0.05, step);
      const c = film(step * 0.21 + 0.12 * noise(mul(q, 5)));
      return { color: mix(mix(c, GUNMETAL, 0.3), GUNMETAL, rim * 0.85), rough: 0.12 + 0.1 * rim, sheen: SHEEN(0.25) };
    }
  });
  const R = pitch(-12 * RAD, yaw(38 * RAD, roll(6 * RAD)));
  const main = sdfPart(hopper(A, steps, w, d), [A, A, A], mat, { R, at: [0.06, 0, 0] });
  const small = sdfPart(hopper(0.26, 3, 0.07, 0.05), [0.26, 0.26, 0.26], mat, { R: pitch(20 * RAD, yaw(-20 * RAD)), at: [-0.5, -0.22, 0.3] });
  return { parts: [main], elevation: 40, exposure: 0.62, fill: 0.92 };
}

// ---------------------------------------------------------------------------------------------
// 8. The velarium pellet: a handful of small capsules, steel ends round a clear band that shows the
// cyan crystal inside.
const PELLETS = [
  [-0.46, 0.095, -0.36, 35, 0], [0.18, 0.095, -0.5, -60, 0], [0.56, 0.095, 0.1, 85, 0], [-0.48, 0.095, 0.34, -15, 0],
  [0.14, 0.095, 0.5, 20, 0], [-0.1, 0.095, 0.0, 105, 0], [0.24, 0.27, -0.04, 40, -14]
];
function pellet() {
  const steel = hex(0x9aa5ae), cyan = hex(CYAN);
  const mat = metal(0x9aa5ae, 0.26, {
    metalness: 0.9, grain: 10,
    vary(q) {
      const band = smooth(0.09, 0.075, Math.abs(q[1]));
      const ring = smooth(0.013, 0, Math.abs(Math.abs(q[1]) - 0.097));
      return {
        color: mix(mix(steel, hex(0x4a525a), ring), mul(cyan, 0.3), band), metalness: 0.9 - 0.8 * band, rough: 0.26 - 0.16 * band,
        sheen: SHEEN(0.25 * band)
      };
    },
    emit(q, cosv) {
      const band = smooth(0.09, 0.075, Math.abs(q[1]));
      const core = 0.6 + 0.4 * cosv;
      return mul(cyan, band * core * 0.9);
    }
  });
  const parts = PELLETS.map(([x, y, z, turn, tilt]) =>
    sdfPart((q) => sdCapsule(q, 0.14, 0.095), [0.1, 0.24, 0.1], mat, { R: yaw(turn * RAD, roll(90 * RAD + tilt * RAD)), at: [x, y, z] }));
  return { parts, elevation: 44, exposure: 0.7, fill: 0.95, glowHalo: 0.35, glowRadius: 2 };
}

// ---------------------------------------------------------------------------------------------
// 9. The velarium plate: a square plate as vanilla plates are drawn, dark with the cyan sheen.
function plate() {
  const mat = VELARIUM({
    color: hex(0x3a4350), rough: 0.22, grain: 5, sheen: SHEEN(0.7),
    // Brushed in squares round the middle, as vanilla plates are.
    aniso: (q) => [Math.max(Math.abs(q[0]), Math.abs(q[2])) * 3, q[1], 0.2 * (q[0] + q[2])]
  });
  const slab = prism([[0.62, 0.62], [-0.62, 0.62], [-0.62, -0.62], [0.62, -0.62]], -0.075, 0.075, { taper: 0.9 });
  return { parts: [part(slab, mat, { R: yaw(45 * RAD), bevel: 0.045 })], elevation: 42, exposure: 0.76, fill: 0.93, near: 1.2 };
}

// ---------------------------------------------------------------------------------------------
export const SCENES = {
  chunk, ore, crude,
  stable, unstable, liquid,
  crystal: crystalScene, pellet, plate
};

/** Paints icon `name` (one of SCENES) as a square of `size` pixels: RGBA bytes (straight alpha). */
export function paintVelarium(name, size = 512, { variant, samples = 2 } = {}) {
  return paint(SCENES[name](variant), size, samples);
}

/** The icon model: the painted picture on a plane that faces a level camera. */
export function velariumIcon({ name, variant, references, exportPath }) {
  // Eight painted pixels per pixel of the 64 px icon, as the icon renderer supersamples.
  const SIZE = 512;
  return {
    type: "icon",
    elevation: 0,
    tileProjection: false,
    export: exportPath,
    references,
    build() {
      const root = new THREE.Group();
      const canvas = document.createElement("canvas");
      canvas.width = canvas.height = SIZE;
      const { data } = paintVelarium(name, SIZE, { variant });
      canvas.getContext("2d").putImageData(new ImageData(data, SIZE, SIZE), 0, 0);
      const texture = new THREE.CanvasTexture(canvas);
      texture.colorSpace = THREE.SRGBColorSpace;
      root.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2),
        new THREE.MeshBasicMaterial({ map: texture, transparent: true, toneMapped: false })));
      return root;
    }
  };
}
