// Stargate Network's iris: a shutter of overlapping tungsten blades that closes over the ring's
// opening, just in front of the veil. Not a building: one sheet of FRAMES frames, from fully open
// (frame 0, only the bezel) to fully closed (the last frame), drawn by script over the gate
// (stargate-network/scripts/gate.lua picks the frame from the iris's progress), and nothing in the
// main or shadow layers.
//
// The mechanism is a camera's iris diaphragm, worked out from its geometry:
// - BLADES crescent blades sit in a housing inside the ring, each on a pivot on a circle of radius
//   PIVOT around the opening. Radii are in units of the opening's radius.
// - A blade's working edge is an arc of radius RHO. Open, every edge lies on one circle around the
//   opening's centre, hidden under the bezel. Swinging a blade about its pivot by an angle `a`
//   moves the centre of its edge 2 * PIVOT * sin(a / 2) from the opening's centre.
// - The hole left is what lies inside every edge circle: a polygon of BLADES arcs, whose sides are
//   RHO less that distance from the centre. When that distance is RHO, every edge passes through
//   the centre and the iris is shut. The seams of the closed iris are those arcs, from the centre
//   to the rim.
// - Each blade lies on its neighbour, so each is tilted a little. That tilt, a bevelled edge, and
//   the shadow each blade casts on the next are what the picture is shaded from.
//
// The picture is not a mesh. paintIris() works out, for every pixel, which blade is on top and how
// it is lit, on the CPU, and the model shows that picture on a ground plane, which the renderer
// maps to the sheet one to one (docs/dev/generated-assets.md, "CPU-Painted Effect Sheets"). The
// painter needs no browser, so Node can run it too, for stills without Chrome. paintIrisDisc()
// paints the same iris face on, for the icons (models/sgn-iris-icon.js, sgn-iris-technology.js).
import * as THREE from "three";
import { part } from "../lib/geometry.js";

export const FRAMES = 24;
// One closing in game ticks (scripts/gate.lua IRIS_TICKS); only the preview's speed depends on it.
export const TICKS = 90;
// The gate's camera (models/stargate.js `elevation`); the painter shades for it.
const ELEVATION = 50;

// The opening as the game draws it, in pixels at 64 per tile from the building's centre. All of
// it was measured on Stargate's shipped sheets (stargate-main, -top, and the veil's covers), which
// keep an older model's registration, so the numbers do not follow from lib/stargate-parts.js.
// Stargate drew its veil 6 px lower than its sheets say. The game draws this sheet that much lower
// (IRIS_DY in stargate-network/prototypes/entities.lua), so every height here is 6 px less than on
// screen. Stargate Network's re-rendered gate (models/sgn-gate.js) kept the lamp circle where it was,
// so the fit still holds; its veil is drawn where its sheets say (VEIL_DY 0).
// - The iris's rim is the inner edge of the ring's lamp circle. That edge is not one ellipse: the
//   ring's lip bounds it above and its inner wall below. Two half ellipses of one width, meeting
//   on their widest row, follow it within 0.7 px.
// - The iris's centre is the veil's, 8.6 px above that row. The veil's own outline is an ellipse
//   to within 3 px; its axes set the directions across the face.
const TILE = 64;
const RIM = { a: 291.1, top: 256.2, bottom: 238.8, y: 11.8 };
const CENTRE_Y = 3.2;
// Where the veil's straight lower edge lies, in tiles below the building's centre on this sheet: the
// veil's light (the ring's plane, z 2.35, plus 0.02) at the deck's height (-0.6), seen from 50°, at
// z - h / tan 50° (lib/stargate-parts.js, SUNK; 2.873 measured on the exported veil sheet), one pixel
// lower so no light shows under a closed iris, and six pixels higher than on screen: the game draws
// this sheet six pixels lower (IRIS_DY in stargate-network/prototypes/entities.lua) and the veil not
// at all lower.
const DECK_LINE = 2.37 + 0.6 / Math.tan(ELEVATION * Math.PI / 180) + 1 / TILE - 6 / TILE;
const VEIL = { rx: 291.5, ry: 247.2 };
// The painted picture: model x and screen y in tiles, on whole pixels of the sheet.
export const BOUNDS = { x0: -294 / TILE, x1: 294 / TILE, y0: -247 / TILE, y1: 253 / TILE };
// Painted at twice the sheet's detail: the renderer draws at 128 px per tile and halves it, so
// each pixel of the sheet is the mean of four painted ones, each of SAMPLES * SAMPLES samples.
const PIXELS = 128;
const SAMPLES = 2;

// The mechanism, in units of the opening's radius.
const BLADES = 20;
const RHO = 1; // radius of a blade's working edge
const PIVOT = 1.07; // radius of the pivot circle, inside the ring's body
const BEZEL = 0.03; // width of the fixed lip the blades slide out from under
// A blade is the crescent between its working edge and a second circle of the same radius, LUNE
// further out in the direction LUNE_AT (radians from its pivot, seen from the opening's centre).
// A real blade runs on to a point about 100° round from its pivot, under the blades that follow
// it. The painter leaves that hidden end out: it cuts each blade off square just past where the
// next blade's edge crosses its own (mechanism() `end`), which is a corner of the hole. Everything
// beyond is under the next blade, and at the centre of a shut iris the stack of ends has no single
// order to sort them by. Shut, the cut is just past the point of the edge that reaches the centre,
// where each blade then covers about a quarter turn.
// Shut, neighbouring seams are 0.27 apart at the rim (a turn over BLADES, times sin 60°, the angle
// at which a seam meets the rim), so the crescent must be wider than that at its pivot end or the
// veil shows between the blades. Open, the crescents therefore reach 1.3 radii, a little past the
// ring's body (1.2); nothing of that shows.
const LUNE = 0.3;
const LUNE_AT = 104 * Math.PI / 180 - Math.acos(LUNE / (2 * RHO));
// How far past the hole's corner a blade is cut off, in radians along its edge.
const PAST = 2.5 * Math.PI / 180;
// The pivot end is cut square, outside the opening.
const HEEL = -14 * Math.PI / 180;

// The look, in the same units.
const TILT = 0.27; // slope of a blade's face, falling away from its working edge
const CHAMFER = 0.011; // width of the bevel along the working edge
const SHADOW = 0.034; // reach of the shadow a blade casts on the one under it

const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const smoothstep = (a, b, x) => {
  const t = clamp((x - a) / (b - a));
  return t * t * (3 - 2 * t);
};

// A hashed number in 0 to 1, so every run paints the same picture.
function hash(n) {
  let h = Math.imul(n + 0x9e3779b9, 0x85ebca6b);
  h ^= h >>> 13;
  h = Math.imul(h, 0xc2b2ae35);
  h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
}
// Smooth noise along one axis, in 0 to 1.
function noise1(x, seed) {
  const i = Math.floor(x), f = x - i, t = f * f * (3 - 2 * f);
  return hash(i * 7919 + seed) * (1 - t) + hash((i + 1) * 7919 + seed) * t;
}

// The key light, from above and the west as the game's sun, and in front of the gate, so the
// face is lit. In the iris's own space: x east, y up, z out of its face (south).
const unit = (v) => {
  const n = Math.hypot(...v);
  return v.map((c) => c / n);
};
const LIGHT = unit([-0.46, 0.6, 0.65]);
// The same light's direction across the face, for where shadows fall.
const LIGHT_ACROSS = unit([LIGHT[0], LIGHT[1]]);

// Colours as shown, 0 to 1: tungsten's cool dark grey, and the rose of holmium in its sheen.
const TUNGSTEN = [0.335, 0.34, 0.405];
const SHEEN = [1, 0.74, 0.7];
const EDGE = [0.84, 0.86, 0.9];
const STEEL = [0.46, 0.48, 0.53];

/**
 * The iris `progress` (0 open to 1 closed) into its closing, seen from `elevation` degrees above
 * the ground: the blades' swing, and what the shading needs. `blades`, `bezel`, `detail` (a factor
 * on the bevel's and the shadows' widths), `bolts` (a number of bolt heads round the bezel), and
 * `gain` (a factor on the brightness) let the icons draw a coarser, lighter iris in a heavier housing.
 */
function mechanism(progress, { elevation = ELEVATION, blades = BLADES, bezel = BEZEL, detail = 1, bolts = 0, gain = 1 } = {}) {
  // The hole's radius shrinks almost evenly, easing a little into each end.
  const p = clamp(progress);
  const eased = p + 0.35 * (p * p * (3 - 2 * p) - p);
  const hole = (1 - bezel) * (1 - eased);
  const swing = 2 * Math.asin((RHO - hole) / (2 * PIVOT));
  // A point of the picture q is, in blade k's own frame (the blade open, its pivot on the x axis),
  // q0 = rot(-(swing + turn k)) q + shift, where shift = pivot - rot(-swing) pivot.
  const cos = new Float64Array(blades), sin = new Float64Array(blades);
  for (let k = 0; k < blades; k++) {
    cos[k] = Math.cos(swing + k * 2 * Math.PI / blades);
    sin[k] = Math.sin(swing + k * 2 * Math.PI / blades);
  }
  // Where the next blade's edge crosses this one's: both edges are circles of radius RHO whose
  // centres lie `reach` from the opening's centre, a blade's turn apart. They cross on the line
  // through the opening's centre that passes midway between those centres (half a blade's turn,
  // `turn`, from each), on the far side of the opening's centre: `corner` along it, a negative number.
  const reach = RHO - hole, turn = Math.PI / blades;
  const corner = reach * Math.cos(turn) - Math.sqrt(RHO * RHO - (reach * Math.sin(turn)) ** 2);
  // Blade 0's edge centre is at the angle (swing - pi) / 2 in the picture. `end` is the corner's
  // angle in blade 0's own frame, and so in every blade's own frame, plus PAST.
  const at = (swing - Math.PI) / 2 + turn;
  const cornerX = corner * Math.cos(at), cornerY = corner * Math.sin(at);
  const shiftX = PIVOT * (1 - Math.cos(swing)), shiftY = PIVOT * Math.sin(swing);
  const end = Math.atan2(cos[0] * cornerY - sin[0] * cornerX + shiftY, cos[0] * cornerX + sin[0] * cornerY + shiftX) + PAST;
  const e = elevation * Math.PI / 180;
  const half = unit([LIGHT[0], LIGHT[1] + Math.sin(e), LIGHT[2] + Math.cos(e)]);
  return {
    blades, bezel, bolts, gain, cos, sin, half,
    shiftX, shiftY, endX: Math.cos(end), endY: Math.sin(end),
    chamfer: CHAMFER * detail, shadow: SHADOW * detail,
    // Scratch space for one sample: each blade's own-frame position, its distance outside the
    // blade's two arcs (negative inside), and whether the blade as cut is there.
    x: new Float64Array(blades), y: new Float64Array(blades), outside: new Float64Array(blades), here: new Uint8Array(blades)
  };
}

const LUNE_X = LUNE * Math.cos(LUNE_AT), LUNE_Y = LUNE * Math.sin(LUNE_AT);
const HEEL_X = Math.cos(HEEL), HEEL_Y = Math.sin(HEEL);

/**
 * Shades the iris at (u, v) of its face: the unit disc, u east and v up. Writes the colour to
 * `out` (three numbers, 0 to 1) and returns whether anything is there (false in the hole and
 * outside the bezel).
 */
function shade(m, u, v, out) {
  const r = Math.hypot(u, v);
  if (r >= 1) return false;
  const { blades, half } = m;
  const rimX = u / (r || 1), rimY = v / (r || 1);
  // How much the ring's own lip, above and in front, keeps the sky off the top of the face.
  const lip = 1 - 0.3 * smoothstep(0.82, 1, r) * smoothstep(-0.2, 0.9, rimY);
  const inner = 1 - m.bezel;
  if (r > inner) {
    // The bezel: a lip of lighter steel, rounded over towards the blades and towards the ring.
    const s = (r - inner) / m.bezel;
    const slope = s < 0.45 ? -1.1 * (1 - s / 0.45) : s > 0.7 ? 1.3 * (s - 0.7) / 0.3 : 0;
    const n = unit([slope * rimX, slope * rimY, 1]);
    const lit = Math.max(0, n[0] * LIGHT[0] + n[1] * LIGHT[1] + n[2] * LIGHT[2]);
    const glint = Math.max(0, n[0] * half[0] + n[1] * half[1] + n[2] * half[2]) ** 30;
    const tone = (0.2 + 0.62 * lit) * lip;
    for (let c = 0; c < 3; c++) out[c] = STEEL[c] * tone + 0.5 * glint;
    if (m.bolts) {
      // Bolt heads round the middle of the bezel: low domes, darker than the lip.
      const step = 2 * Math.PI / m.bolts, angle = Math.atan2(v, u);
      const off = angle - Math.round(angle / step) * step, size = 0.27 * m.bezel;
      const bx = r * Math.cos(off) - (1 - 0.5 * m.bezel), by = r * Math.sin(off), d = Math.hypot(bx, by) / size;
      if (d < 1) {
        // `bx` runs along the radius here and `by` round the bezel; turn them back into the picture.
        const dome = unit([0.8 * (bx * rimX - by * rimY) / size, 0.8 * (bx * rimY + by * rimX) / size, 1]);
        const shine = Math.max(0, dome[0] * LIGHT[0] + dome[1] * LIGHT[1] + dome[2] * LIGHT[2]);
        const mix = 1 - smoothstep(0.8, 1, d);
        for (let c = 0; c < 3; c++) out[c] += (TUNGSTEN[c] * (0.15 + 1.1 * shine ** 2) - out[c]) * mix;
      }
    }
    for (let c = 0; c < 3; c++) out[c] *= m.gain;
    return true;
  }
  // Every blade's own-frame position, how far outside its two arcs that is, and whether the blade
  // is there once its two ends are cut off.
  for (let k = 0; k < blades; k++) {
    const x = m.cos[k] * u + m.sin[k] * v + m.shiftX, y = m.cos[k] * v - m.sin[k] * u + m.shiftY;
    m.x[k] = x;
    m.y[k] = y;
    m.outside[k] = Math.max(RHO - Math.hypot(x, y), Math.hypot(x - LUNE_X, y - LUNE_Y) - RHO);
    m.here[k] = m.outside[k] <= 0 && HEEL_Y * x - HEEL_X * y <= 0 && m.endX * y - m.endY * x <= 0;
  }
  // Each blade lies on the one before it, so the top blade here is the one whose follower is absent.
  let top = -1;
  for (let k = 0; k < blades; k++) {
    if (m.here[k] && !m.here[(k + 1) % blades]) {
      top = k;
      break;
    }
  }
  if (top < 0) return false;
  const x = m.x[top], y = m.y[top], r0 = Math.hypot(x, y);
  const edge = r0 - RHO; // distance from the working edge
  // The direction across the blade, away from its working edge, turned back into the picture.
  const acrossX = (m.cos[top] * x - m.sin[top] * y) / r0, acrossY = (m.sin[top] * x + m.cos[top] * y) / r0;
  // The face falls away from the edge, and is turned on a lathe: fine grooves along the edge.
  const along = Math.atan2(y, x);
  const groove = noise1(edge * 420, top * 131) - 0.5 + 0.6 * (noise1(edge * 170 + along * 3, top * 57 + 9) - 0.5);
  const slope = TILT * (1 + 0.5 * groove);
  const n = unit([slope * acrossX, slope * acrossY, 1]);
  const lit = Math.max(0, n[0] * LIGHT[0] + n[1] * LIGHT[1] + n[2] * LIGHT[2]);
  const facing = Math.max(0, n[0] * half[0] + n[1] * half[1] + n[2] * half[2]);
  // Grooves throw the light across themselves: a streak where they run square to it.
  const grain = -acrossY * half[0] + acrossX * half[1];
  const streak = Math.sqrt(Math.max(0, 1 - grain * grain)) ** 20 * facing * facing;
  const plate = 0.92 + 0.16 * hash(top * 613 + 5);
  const tone = (0.1 + 0.78 * lit) * (1 + 0.1 * groove) * plate;
  for (let c = 0; c < 3; c++) out[c] = TUNGSTEN[c] * tone + SHEEN[c] * 0.52 * streak + 0.1 * facing ** 40;
  // The bevel along the working edge, facing the hole.
  // It narrows towards the blade's end, or the ends would meet in a bright star at the centre.
  const chamfer = Math.min(m.chamfer, 0.12 * (m.endY * x - m.endX * y));
  if (edge < chamfer) {
    const b = unit([-1.1 * acrossX, -1.1 * acrossY, 1]);
    const bevel = 0.22 + 0.95 * Math.max(0, b[0] * LIGHT[0] + b[1] * LIGHT[1] + b[2] * LIGHT[2]) ** 2;
    const mix = 1 - smoothstep(0.55 * chamfer, chamfer, edge);
    for (let c = 0; c < 3; c++) out[c] += (EDGE[c] * bevel - out[c]) * mix;
  }
  // The shadow of the blades lying on this one, deepest where their edge faces away from the light.
  let shadow = 0;
  for (let j = 1; j <= 3; j++) {
    const k = (top + j) % blades, d = m.outside[k];
    if (d <= 0 || d >= m.shadow) continue;
    // That blade's edge here is its working edge or its outer one; the shadow falls along its normal.
    const kx = m.x[k], ky = m.y[k], kr = Math.hypot(kx, ky);
    let gx, gy;
    if (RHO - kr >= d - 1e-9) {
      gx = -kx / kr;
      gy = -ky / kr;
    } else {
      const o = Math.hypot(kx - LUNE_X, ky - LUNE_Y);
      gx = (kx - LUNE_X) / o;
      gy = (ky - LUNE_Y) / o;
    }
    const away = -((m.cos[k] * gx - m.sin[k] * gy) * LIGHT_ACROSS[0] + (m.sin[k] * gx + m.cos[k] * gy) * LIGHT_ACROSS[1]);
    shadow = Math.max(shadow, (0.3 + 0.7 * clamp(0.5 + away)) * (1 - d / m.shadow) ** 1.6);
  }
  // The bezel's shadow on the blades, on the side the light comes from.
  const under = inner - r;
  if (under < 1.4 * m.shadow) {
    const away = rimX * LIGHT_ACROSS[0] + rimY * LIGHT_ACROSS[1];
    shadow = Math.max(shadow, (0.3 + 0.7 * clamp(0.5 + away)) * (1 - under / (1.4 * m.shadow)) ** 1.6);
  }
  const dim = (1 - 0.72 * shadow) * lip * m.gain;
  for (let c = 0; c < 3; c++) out[c] *= dim;
  return true;
}

/**
 * The point of the iris's face (the unit disc, u east and v up) that the game shows at (x, y)
 * pixels of the screen, y down from CENTRE_Y: writes [u, v] to `out`. The rim there maps to the
 * unit circle, along straight lines from the centre.
 */
function face(x, y, out) {
  const n = Math.hypot(x / VEIL.rx, y / VEIL.ry);
  if (n === 0) {
    out[0] = out[1] = 0;
    return;
  }
  // Where the line from the centre through (x, y) crosses the rim, as a multiple `t` of (x, y):
  // (t x / a)^2 + ((t y - down) / b)^2 = 1, with the upper half's `b` if that crossing is in it.
  const down = RIM.y - CENTRE_Y;
  let t = 0;
  for (const b of [RIM.top, RIM.bottom]) {
    const A = (x / RIM.a) ** 2 + (y / b) ** 2, B = -2 * y * down / (b * b), C = (down / b) ** 2 - 1;
    t = (-B + Math.sqrt(B * B - 4 * A * C)) / (2 * A);
    if ((t * y < down) === (b === RIM.top)) break;
  }
  out[0] = x / VEIL.rx / (n * t);
  out[1] = -y / VEIL.ry / (n * t);
}

/**
 * Paints a picture of `width` by `height` pixels (RGBA bytes, straight alpha) by
 * `sample(x, y, out)`, which gets a point of the picture in pixels and returns whether `out` holds
 * a colour there. Each pixel is the mean of `samples` * `samples` samples, and its alpha the share
 * of them that hit.
 */
function paint(width, height, samples, sample) {
  const data = new Uint8ClampedArray(width * height * 4);
  const colour = [0, 0, 0];
  for (let py = 0; py < height; py++) {
    for (let px = 0; px < width; px++) {
      let red = 0, green = 0, blue = 0, hits = 0;
      for (let sy = 0; sy < samples; sy++) {
        for (let sx = 0; sx < samples; sx++) {
          if (!sample(px + (sx + 0.5) / samples, py + (sy + 0.5) / samples, colour)) continue;
          red += colour[0];
          green += colour[1];
          blue += colour[2];
          hits++;
        }
      }
      if (!hits) continue;
      const i = (py * width + px) * 4;
      data[i] = 255 * red / hits;
      data[i + 1] = 255 * green / hits;
      data[i + 2] = 255 * blue / hits;
      data[i + 3] = 255 * hits / (samples * samples);
    }
  }
  return { width, height, data };
}

/**
 * Paints the iris `progress` (0 open to 1 closed) into its closing as the game's camera sees it
 * in the gate: RGBA bytes (straight alpha), `pixels` per tile, over BOUNDS. Row 0 is the north edge.
 */
export function paintIris(progress, pixels = PIXELS, samples = SAMPLES) {
  const m = mechanism(progress);
  const width = Math.round((BOUNDS.x1 - BOUNDS.x0) * pixels), height = Math.round((BOUNDS.y1 - BOUNDS.y0) * pixels);
  const at = [0, 0];
  return paint(width, height, samples, (x, y, out) => {
    // Below the deck, which the sunk ring's opening meets on a straight line, nothing shows.
    if (BOUNDS.y0 + y / pixels > DECK_LINE) return false;
    face((BOUNDS.x0 + x / pixels) * TILE, (BOUNDS.y0 + y / pixels) * TILE - CENTRE_Y, at);
    return shade(m, at[0], at[1], out);
  });
}

/**
 * Paints the iris face on, as a square of `size` pixels with the bezel's rim `fill` of the way
 * to its edges: RGBA bytes (straight alpha). `options` are mechanism()'s, plus `progress`.
 */
export function paintIrisDisc(size, { progress = 1, fill = 1, samples = SAMPLES, ...options } = {}) {
  const m = mechanism(progress, options);
  return paint(size, size, samples, (x, y, out) => shade(m, (2 * x / size - 1) / fill, (1 - 2 * y / size) / fill, out));
}

export default {
  // The opening is 9.2 tiles wide and 7.8 tall on screen.
  tiles: [10, 8],
  height: 0.1,
  elevation: ELEVATION,
  frames: 1,
  loop: FRAMES,
  fps: FRAMES * 60 / TICKS,
  export: "stargate-network/graphics/entity/iris/iris",
  variants: ["iris"],
  labels: { variant: "Effect", idle: "Nothing (main and shadow are empty)" },
  layers: [
    // Full resolution: the blades' edges are crisp, and the ring around them is too.
    { name: "blades", tag: "iris", variant: "iris", frames: FRAMES, webgl: true, preview: { variant: "iris" } }
  ],
  ground: { file: "factorio:base/graphics/terrain/grass-1.png", y: 320, size: 256, count: 16 },

  build() {
    const root = new THREE.Group();
    const canvas = document.createElement("canvas");
    canvas.width = Math.round((BOUNDS.x1 - BOUNDS.x0) * PIXELS);
    canvas.height = Math.round((BOUNDS.y1 - BOUNDS.y0) * PIXELS);
    const texture = new THREE.CanvasTexture(canvas);
    // Painted values are display colours, and each texel is one pixel of the renderer's canvas.
    texture.colorSpace = THREE.SRGBColorSpace;
    texture.generateMipmaps = false;
    texture.minFilter = THREE.LinearFilter;
    const material = new THREE.MeshBasicMaterial({ map: texture, transparent: true, depthWrite: false, toneMapped: false });
    material.userData.tag = "iris";
    // lib/geometry.js part() gives a material with a `map` UVs of two tiles per repeat, which drew
    // the whole picture squeezed into a 2 by 2 tile corner of the plane. The picture is the plane's own.
    material.userData.keepUV = true;
    // On the ground, where a tile of the plane is a tile of the sheet both ways.
    const plane = part(root, new THREE.PlaneGeometry(BOUNDS.x1 - BOUNDS.x0, BOUNDS.y1 - BOUNDS.y0), material,
      [(BOUNDS.x0 + BOUNDS.x1) / 2, 0, (BOUNDS.y0 + BOUNDS.y1) / 2], [-Math.PI / 2, 0, 0]);
    plane.userData.noCastShadow = true;
    plane.visible = false;
    root.userData = { canvas, texture, plane };
    return root;
  },

  setVariant(root, name) {
    root.userData.plane.visible = name === "iris";
  },

  // `t` runs 0 to 1 over the sheet's frames; the last frame is the closed iris.
  animate(root, t) {
    const { canvas, texture, plane } = root.userData;
    if (!plane.visible) return;
    const { width, height, data } = paintIris(Math.min(1, t * FRAMES / (FRAMES - 1)));
    canvas.getContext("2d").putImageData(new ImageData(data, width, height), 0, 0);
    texture.needsUpdate = true;
  }
};
