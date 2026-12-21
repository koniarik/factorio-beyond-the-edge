// Draft item icons for two more of Stargate Network's gate parts (stargate-network/PLAN.md, "The gate
// power cell" and the iris): the gate power cell and the iris blade. Prototypes, 2026-12-21, for the
// user to judge.
//
// - The gate power cell: a ball of dark velarium (the user's "balls of metal") in a cage of three iron
//   straps under a steel cap, with the cyan light of its charge in a seam round its middle. Made on
//   Gleba from velarium pellets, bioflux, carbon, and iron plates; one holds a gate opening's energy.
// - The iris blade: one of the iris's ten curved blades (models/sgn-iris.js), a slim sickle in the iris's
//   tungsten with its holmium rose sheen and a bright bevel along its working edge.
//
// Each is painted on the CPU by the velarium icons' ray tracer (lib/sgn-velarium-tracer.js) and shown
// on a square plane that faces a level camera, as the velarium icons are (lib/sgn-velarium-icons.js).
// `paintTraced(name, size)` runs in Node for quick stills.
import * as THREE from "three";
import { RAD, mul, mix, hex, smooth, cylinder, part, sdfPart, metal, paint, rot, yaw, pitch } from "./sgn-velarium-tracer.js";

const CYAN = 0x2fd2ff;
const SHEEN = (s) => mul(hex(CYAN), s);
// What velarium mirrors: the studio a little cooler and towards cyan (lib/sgn-velarium-icons.js).
const COOL = [0.72, 0.93, 1.06];

// ---------------------------------------------------------------------------------------------
// The gate power cell.
function powerCell() {
  const cyan = hex(CYAN);
  const shell = metal(0x313a48, 0.1, {
    metalness: 0.9, grain: 5, bump: [0.08, 4], sheen: SHEEN(0.55), mirrorTint: COOL,
    // The charge's light, in a seam round the ball's middle.
    emit(q, cosv) {
      const seam = smooth(0.032, 0.008, Math.abs(q[1]));
      return mul(cyan, 2.4 * seam * (0.7 + 0.3 * cosv));
    }
  });
  const iron = metal(0x8d949c, 0.3, { metalness: 0.85, grain: 9, pit: 0.5 });
  const steel = metal(0xa9b1b8, 0.2, { metalness: 0.9, grain: 10 });
  const R = 0.5;
  const parts = [sdfPart((q) => Math.hypot(...q) - R, [R, R, R], shell)];
  // Frame the ball by points on it: the corners of its bounding box, which the painter frames by
  // default, left it small in the icon (seen in a draft).
  const onBall = (r) => Array.from({ length: 64 }, (_, k) => {
    const y = 1 - 2 * (k + 0.5) / 64, s = Math.sqrt(1 - y * y), a = k * 2.39996;
    return [r * s * Math.cos(a), r * y, r * s * Math.sin(a)];
  });
  parts[0].points = onBall(R + 0.03);
  // Three straps over the poles, a turn of 60° apart, standing a little proud of the ball.
  for (let k = 0; k < 3; k++) {
    parts.push(sdfPart((q) => Math.max(Math.hypot(...q) - R - 0.03, Math.abs(q[0]) - 0.045), [R + 0.03, R + 0.03, R + 0.03], iron,
      { R: yaw((k * 60 + 15) * RAD) }));
    parts[parts.length - 1].points = onBall(R + 0.03);
  }
  // The steel cap where the straps meet.
  parts.push(part(cylinder(0.15, R - 0.02, R + 0.07, 0.85), steel, { bevel: 0.025 }));
  return { parts, elevation: 30, exposure: 0.8, fill: 0.95, near: 0.8, glowHalo: 0.5, glowRadius: 2.6 };
}

// ---------------------------------------------------------------------------------------------
// The iris blade.
// A blade lies outside its working edge (a circle of radius 1) and inside a second circle of the same
// radius LUNE further out, as in models/sgn-iris.js, so its concave side is the working edge. Here the
// working edge's circle is centred at (LUNE, 0) and the outer one at the origin; the blade runs from its
// heel, cut square at z = HEEL where it is widest, round to its point at the top.
const LUNE = 0.42, HEEL = -0.25;
/** The blade's outline in its own plane (x, z), as a signed distance. */
function blade2(x, z) {
  const outer = Math.hypot(x, z) - 1;
  const edge = 1 - Math.hypot(x - LUNE, z);
  return Math.max(outer, edge, HEEL - z);
}
// Drawn mirrored (z turned over), so the heel lies to the lower left and the point to the top.
const MIRROR = (q) => [q[0] + MIDDLE[0], 0, -(q[2] + MIDDLE[2])];
// The middle of the blade's bounds, which the painter frames.
const MIDDLE = [-0.4, 0, -0.37];
// The sickle: a slim crescent with a rounded heel, running to a long point, in the first draft's
// tungsten without its pin. Picked by the user on 2026-12-21 from three outlines (a leaf pointed at
// both ends, a broader petal, and this), as closest to the iris blades of a fan's 3D-printing model
// of a gate. The first draft's colour was right; its pin and square-cut heel were not.
const SHAPES = {
  sickle: { lune: 0.3, heel: "round", turn: -20 }
};
function outline(shape) {
  const { lune, heel } = SHAPES[shape];
  return (x, z) => {
    const outer = Math.hypot(x, z) - 1;
    const edge = 1 - Math.hypot(x - lune, z);
    let d = Math.max(outer, edge);
    if (heel === "round") {
      // Cut off below z = -0.35, with a round end of the blade's width there.
      const zc = -0.35, w = (1 - Math.sqrt(Math.max(0, 1 - zc * zc))) + (Math.sqrt(Math.max(0, 1 - zc * zc)) - (lune - Math.sqrt(Math.max(0, 1 - zc * zc))));
      const xo = -Math.sqrt(1 - zc * zc), xi = lune - Math.sqrt(1 - zc * zc);
      const cx = (xo + xi) / 2, r = (xi - xo) / 2;
      d = Math.min(Math.max(d, zc - z), Math.hypot(x - cx, z - zc) - r);
    }
    return d;
  };
}
function irisBlade(shape = "sickle") {
  const f = outline(shape), { turn } = SHAPES[shape];
  // The outline's own bounds, for framing.
  let x0 = 9, x1 = -9, z0 = 9, z1 = -9;
  for (let i = 0; i <= 240; i++) for (let j = 0; j <= 240; j++) {
    const x = -1.3 + 2.6 * i / 240, z = -1.3 + 2.6 * j / 240;
    if (f(x, z) < 0) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); z0 = Math.min(z0, z); z1 = Math.max(z1, z); }
  }
  const mx = (x0 + x1) / 2, mz = (z0 + z1) / 2, hx = (x1 - x0) / 2 + 0.05, hz = (z1 - z0) / 2 + 0.05;
  const c = Math.cos(turn * RAD), sn = Math.sin(turn * RAD);
  // The blade's plane turned in itself, so it lies on a diagonal as vanilla items do.
  const local = (q) => [c * q[0] - sn * q[2] + mx, 0, -(sn * q[0] + c * q[2]) + mz];
  // After the iris painter's colours (models/sgn-iris.js TUNGSTEN, SHEEN, EDGE), darker: the painter's
  // tungsten, facing the studio's sky, came out a pale lilac (seen in a draft).
  const body = hex(0x3c3e4f), bevel = hex(0xd6dbe5);
  const lune = SHAPES[shape].lune;
  const tungsten = metal(0x3c3e4f, 0.5, { diffuse: 0.3,
    metalness: 0.72, grain: 7, pit: 0.4, sheen: [0.7, 0.36, 0.33], mirrorTint: [0.5, 0.44, 0.5],
    vary(q) {
      // A bright bevel along the working edge.
      const [x, , z] = local(q);
      const edge = smooth(0.07, 0.0, Math.abs(Math.hypot(x - lune, z) - 1));
      return { color: mix(body, bevel, edge * 0.85), rough: 0.5 - 0.36 * edge };
    }
  });
  const t = 0.04, r = 0.02;
  const sdf = (q) => {
    const [x, , z] = local(q);
    const d = f(x, z) + r, h = Math.abs(q[1]) - t;
    return Math.hypot(Math.max(d, 0), Math.max(h, 0)) + Math.min(Math.max(d, h), 0) - r;
  };
  const tilt = pitch(40 * RAD);
  const half = Math.max(hx, hz);
  return { parts: [sdfPart(sdf, [half, 0.07, half], tungsten, { R: tilt })], elevation: 30, exposure: 0.72, fill: 0.94, near: 0.9 };
}

// ---------------------------------------------------------------------------------------------
export const SCENES = { "power-cell": powerCell, "iris-blade": () => irisBlade("sickle") };

/** Paints icon `name` (one of SCENES) as a square of `size` pixels: RGBA bytes (straight alpha). */
export function paintTraced(name, size = 512, { samples = 2 } = {}) {
  return paint(SCENES[name](), size, samples);
}

/** The icon model: the painted picture on a plane that faces a level camera. */
export function tracedIcon({ name, references, exportPath = null }) {
  const SIZE = 512;
  return {
    type: "icon",
    elevation: 0,
    tileProjection: false,
    export: exportPath,
    references,
    build() {
      const canvas = document.createElement("canvas");
      canvas.width = canvas.height = SIZE;
      canvas.getContext("2d").putImageData(new ImageData(paintTraced(name, SIZE).data, SIZE, SIZE), 0, 0);
      const texture = new THREE.CanvasTexture(canvas);
      texture.colorSpace = THREE.SRGBColorSpace;
      const root = new THREE.Group();
      root.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.MeshBasicMaterial({ map: texture, transparent: true, toneMapped: false })));
      return root;
    }
  };
}
