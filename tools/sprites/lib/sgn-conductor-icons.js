// Draft item icons for Stargate Network's velarium conductor (stargate-network/PLAN.md, "Gate
// components"), the component that replaces the capacitor cell. Prototypes, 2026-12-21: three drafts
// for the user to pick from.
//
// The gate stores no energy. Its conductors carry the opening's peak, up to 480 MW, from the power
// cells and the grid to the ring, and the racks on the gate's sides stand for them. One is made from
// 2 velarium plates, 10 copper cables, and 1 plastic bar, and each draft shows all three: dark
// velarium with its cyan sheen, a copper winding or copper strands, and pale plastic insulation.
//
// - A, the bus bar: a flat velarium bar with a bolt hole in each lug and a cyan ring round each hole,
//   a copper winding round its middle, and a plastic collar at either end of the winding.
// - B, the clamped coil: a copper coil stood between two square velarium plates, on plastic washers,
//   with a steel bolt head in each corner of the top plate and a cyan ring in its middle. It stands
//   upright, as the cans in the gate's racks do.
// - C, the cable section: a short length of heavy cable cut to show its layers: a velarium sheath
//   under two steel bands, plastic insulation, a ring of copper strands, and a velarium core with a
//   cyan point of light in its cut end.
//
// None may read as a bottle (the capacitor cell's draft did), so none has a neck or a cap, and none
// repeats vanilla's superconductor (three thin blue rods), copper cable (a flat spiral), or battery
// (a can with two terminals).
//
// Each is painted on the CPU by the velarium icons' ray tracer (lib/sgn-velarium-tracer.js) and shown
// on a square plane that faces a level camera, as the other traced drafts are
// (lib/sgn-component-traced.js). `paintConductor(draft, size)` runs in Node for quick stills.
import * as THREE from "three";
import { RAD, TAU, mul, mix, hex, smooth, cylinder, prism, ngon, part, sdfPart, metal, paint, studio, rot, yaw, roll } from "./sgn-velarium-tracer.js";

const CYAN = 0x2fd2ff;
const SHEEN = (s) => mul(hex(CYAN), s);
// What velarium mirrors: the studio a little cooler and towards cyan (lib/sgn-velarium-icons.js).
const COOL = [0.8, 0.95, 1.08];
// The studio with half its blue taken out, for every metal here to mirror, and a near-grey ambient
// light. Under the studio's own sky, velarium came out a saturated blue and the conductor read as
// vanilla's superconductor (seen in the first stills).
const GREY_STUDIO = (d, blur) => { const s = studio(d, blur), g = (s[0] + s[1] + s[2]) / 3; return mix(s, [g, g, g], 0.55); };
const LOOK = { env: GREY_STUDIO, ambient: [[0.1, 0.1, 0.11], [0.46, 0.49, 0.56]], saturation: 1.12 };

// ---------------------------------------------------------------------------------------------
// Materials.
// Velarium: a dark metal that is dark because it mirrors a dark room, not because its colour is dark.
// With a near-black colour it mirrored nothing and read as navy plastic (seen in a still), so the
// colour is a blue grey of middling darkness and it scatters little light (`diffuse`).
const velarium = (extra = {}) => metal(0x444d5c, 0.24, { metalness: 0.9, diffuse: 0.3, grain: 5, sheen: SHEEN(0.26), mirrorTint: COOL, ...extra });
const steel = () => metal(0x8e959d, 0.26, { metalness: 0.9, grain: 10 });
// Plastic, the off-white of vanilla's plastic bar: it scatters nearly all its light.
const plastic = () => metal(0xe8e4d8, 0.42, { metalness: 0.03, grain: 2.5 });
// Copper: an orange brown with light crests, near vanilla's copper cable.
const COPPER = hex(0xcf6f43), COPPER_DARK = hex(0x4a1f15), COPPER_LIGHT = hex(0xffb98c);
/**
 * Copper wire. `crest(q)` is 1 on a wire's crest and 0 in the groove between two wires. The grooves
 * are painted dark and the crests light: a wire is 2 to 3 px wide in the icon, too fine for the
 * tracer's own shading of hollows and highlights, and without them the winding read as orange
 * plastic (seen in a still).
 */
const copper = (crest) => metal(0xcf6f43, 0.3, {
  metalness: 0.92, grain: 12,
  vary(q) {
    const c = crest(q);
    return { color: mix(mix(COPPER_DARK, COPPER, smooth(0.05, 0.8, c)), COPPER_LIGHT, 0.35 * smooth(0.82, 1, c)), rough: 0.42 - 0.24 * c };
  }
});

// ---------------------------------------------------------------------------------------------
// Signed distances.
const sdBox2 = (x, y, hx, hy) => {
  const dx = Math.abs(x) - hx, dy = Math.abs(y) - hy;
  return Math.hypot(Math.max(dx, 0), Math.max(dy, 0)) + Math.min(Math.max(dx, dy), 0);
};
/** A rectangle of half sizes `hx` and `hy` with corners of radius `r`. */
const sdRound2 = (x, y, hx, hy, r) => sdBox2(x, y, hx - r, hy - r) - r;
/** An outline (distance `d`) raised to half height `h` along the third axis (`y`), edges rounded by `r`. */
const raised = (d, y, h, r) => {
  const a = d + r, b = Math.abs(y) - h + r;
  return Math.hypot(Math.max(a, 0), Math.max(b, 0)) + Math.min(Math.max(a, b), 0) - r;
};
/** Where `s` falls across one wire of a winding of pitch `p`: -0.5 to 0.5, 0 on the crest. */
const across = (s, p) => { const u = s / p; return u - Math.floor(u) - 0.5; };
/** A round wire's height over the groove at `u` (from `across`), 0 to 1. */
const wire = (u) => Math.sqrt(Math.max(0, 1 - 4 * u * u));

// ---------------------------------------------------------------------------------------------
// A. The bus bar. Its own frame: x along the bar, y up, z across it.
function busBar() {
  const L = 0.84, W = 0.32, T = 0.085;     // the bar's half length, half width, and half thickness
  const HOLE = [0.63, 0.1];                // each bolt hole: |x| and radius
  const COIL = 0.3, PITCH = 0.12, WIRE = 0.055; // the winding: half length, pitch, and the wire's height
  const COLLAR = 0.13;                     // each plastic collar's length
  const turn = yaw(-52 * RAD), cyan = hex(CYAN);
  const bar = sdfPart((q) => {
    const outline = Math.max(sdRound2(q[0], q[2], L, W, 0.09), HOLE[1] - Math.hypot(Math.abs(q[0]) - HOLE[0], q[2]));
    return raised(outline, q[1], T, 0.03);
  }, [L, T, W], velarium({
    rough: 0.2,
    // Brushed along the bar.
    aniso: (q) => [q[0] * 0.6, q[1] * 3, q[2] * 5],
    // A cyan ring round each bolt hole, on the lug's upper face.
    emit(q, cosv) {
      const ring = smooth(0.022, 0.008, Math.abs(Math.hypot(Math.abs(q[0]) - HOLE[0], q[2]) - HOLE[1] - 0.05));
      return mul(cyan, 1.8 * ring * smooth(T - 0.01, T - 0.002, q[1]) * (0.7 + 0.3 * cosv));
    }
  }), { R: turn });
  // The winding lies on the bar, a rounded rectangle in section, with a slow twist so the turns slant.
  const lead = (q) => q[0] + Math.atan2(q[2], q[1]) / TAU * PITCH;
  const coil = sdfPart((q) => {
    const body = sdRound2(q[1], q[2], T + 0.035, W + 0.035, 0.06) - WIRE * wire(across(lead(q), PITCH));
    return Math.max(body, Math.abs(q[0]) - COIL) * 0.6;
  }, [COIL, T + 0.09, W + 0.09], copper((q) => wire(across(lead(q), PITCH))), { R: turn });
  const collars = sdfPart((q) => {
    const x = Math.abs(q[0]) - COIL - COLLAR / 2;
    return raised(sdRound2(q[1], q[2], T + 0.13, W + 0.11, 0.05), x, COLLAR / 2, 0.025);
  }, [COIL + COLLAR, T + 0.13, W + 0.11], plastic(), { R: turn });
  return { parts: [bar, coil, collars], elevation: 38, exposure: 0.8, fill: 0.94, near: 0.9, glowHalo: 0.35, glowRadius: 2, ...LOOK };
}

// ---------------------------------------------------------------------------------------------
// B. The clamped coil. The coil's axis is y.
function clampedCoil() {
  const P = 0.46, PT = 0.19;               // a plate's half side and thickness
  const WASHER = 0.055, COIL_R = 0.39, COIL_H = 0.46, PITCH = 0.115, WIRE = 0.05;
  const turn = yaw(28 * RAD);
  const y1 = PT, y2 = y1 + WASHER, y3 = y2 + COIL_H, y4 = y3 + WASHER, y5 = y4 + PT;
  const square = [[P, P], [-P, P], [-P, -P], [P, -P]];
  const plateMetal = () => velarium({
    rough: 0.22,
    // Brushed in squares round the middle, as the velarium plate is (lib/sgn-velarium-icons.js).
    aniso: (q) => [Math.max(Math.abs(q[0]), Math.abs(q[2])) * 3, q[1], 0.2 * (q[0] + q[2])]
  });
  const parts = [
    part(prism(square, 0, y1), plateMetal(), { R: turn, bevel: 0.04 }),
    part(prism(square, y4, y5), plateMetal(), { R: turn, bevel: 0.04 }),
    part(cylinder(COIL_R + 0.05, y1, y2), plastic(), { R: turn, bevel: 0.02 }),
    part(cylinder(COIL_R + 0.05, y3, y4), plastic(), { R: turn, bevel: 0.02 })
  ];
  const lead = (q) => q[1] + Math.atan2(q[2], q[0]) / TAU * PITCH;
  const mid = (y2 + y3) / 2;
  parts.push(sdfPart((q) => {
    const body = Math.hypot(q[0], q[2]) - COIL_R + WIRE * (1 - wire(across(lead(q), PITCH)));
    return Math.max(body, Math.abs(q[1]) - COIL_H / 2) * 0.6;
  }, [COIL_R, COIL_H / 2, COIL_R], copper((q) => wire(across(lead(q), PITCH))), { R: turn, at: [0, mid, 0] }));
  // A steel bolt head in each corner of the top plate. Tie rods between the plates crossed the coil
  // and threw thin shadows on it, which read as damage at icon size (seen in a still).
  const boltAt = P - 0.095;
  for (const [sx, sz] of [[1, 1], [-1, 1], [-1, -1], [1, -1]]) {
    const at = rot(turn, [sx * boltAt, 0, sz * boltAt]);
    parts.push(part(prism(ngon(6, 0.075), y5, y5 + 0.05), steel(), { R: turn, at, bevel: 0.02 }));
  }
  // The core's end, flush in the top plate, with the cyan of the power it carries in a ring round it.
  const cyan = hex(CYAN);
  parts.push(part(cylinder(0.18, y5, y5 + 0.035), velarium({
    rough: 0.12,
    emit(q, cosv) {
      const ring = smooth(0.035, 0.012, Math.abs(Math.hypot(q[0], q[2]) - 0.11));
      return mul(cyan, 2.2 * ring * (0.7 + 0.3 * cosv));
    }
  }), { R: turn, bevel: 0.02 }));
  return { parts, elevation: 30, exposure: 0.8, fill: 0.91, near: 0.9, glowHalo: 0.4, glowRadius: 2.2, ...LOOK };
}

// ---------------------------------------------------------------------------------------------
// C. The cable section. The cable's axis is y, its cut end at the top, and it is laid on its side.
function cableSection() {
  const SHEATH = 0.4, BACK = -0.56, CUT = 0.26;       // the sheath: radius, and where it starts and ends
  const INSULATION = [0.335, 0.09];                    // radius, and how far it stands out of the sheath
  const STRANDS = 12, RING = 0.225, STRAND = 0.064, COPPER_OUT = 0.11;
  const CORE = [0.125, 0.12];
  // Laid down with the cut end to the lower right, turned towards the viewer.
  const lay = yaw(-56 * RAD, roll(-90 * RAD));
  const y1 = CUT + INSULATION[1], y2 = y1 + COPPER_OUT, y3 = y2 + CORE[1];
  const cyan = hex(CYAN);
  const parts = [
    part(cylinder(SHEATH, BACK, CUT), velarium({
      rough: 0.3,
      aniso: (q) => [q[0] * 4, q[1] * 0.7, q[2] * 4]
    }), { R: lay, bevel: 0.035 }),
    // Two steel bands clamp the sheath.
    part(cylinder(SHEATH + 0.03, BACK + 0.1, BACK + 0.22), steel(), { R: lay, bevel: 0.025 }),
    part(cylinder(SHEATH + 0.03, CUT - 0.2, CUT - 0.08), steel(), { R: lay, bevel: 0.025 }),
    part(cylinder(INSULATION[0], CUT - 0.05, y1), plastic(), { R: lay, bevel: 0.03 }),
    part(cylinder(CORE[0], y1, y3), velarium({
      rough: 0.1,
      // The cyan of the power it carries, in the middle of the core's cut end.
      emit(q, cosv) {
        const dot = smooth(0.06, 0.03, Math.hypot(q[0], q[2])) * smooth(y3 - 0.004, y3 - 0.001, q[1]);
        return mul(cyan, 1.7 * dot * (0.7 + 0.3 * cosv));
      }
    }), { R: lay, bevel: 0.02 })
  ];
  // The strands: a ring of round wires with a slow twist, and a solid middle so no gap shows.
  const sector = TAU / STRANDS, TWIST = 1.6;
  const strandAngle = (q) => { const a = (Math.atan2(q[2], q[0]) + TWIST * q[1]) / sector; return (a - Math.floor(a) - 0.5) * sector; };
  const mid = (CUT + y2) / 2, half = (y2 - CUT) / 2 + 0.03;
  parts.push(sdfPart((q) => {
    const r = Math.hypot(q[0], q[2]), a = strandAngle(q);
    const strand = Math.hypot(r * Math.cos(a) - RING, r * Math.sin(a)) - STRAND;
    return Math.max(Math.min(strand, r - RING), Math.abs(q[1]) - half) * 0.7;
  }, [RING + STRAND, half, RING + STRAND], copper((q) => {
    const r = Math.hypot(q[0], q[2]), a = strandAngle(q);
    // On the cut end each strand shows as a disc; along the cable, as a crest.
    const d = Math.hypot(r * Math.cos(a) - RING, r * Math.sin(a));
    return q[1] > half - 0.004 ? smooth(STRAND * 1.02, STRAND * 0.72, d) * smooth(RING - STRAND * 1.4, RING - STRAND * 0.6, r) : 1 - Math.abs(a) / (sector / 2) * 0.9;
  }), { R: lay, at: rot(lay, [0, mid, 0]) }));
  return { parts, elevation: 34, exposure: 0.82, fill: 0.91, near: 0.9, glowHalo: 0.45, glowRadius: 2, ...LOOK };
}

// ---------------------------------------------------------------------------------------------
export const SCENES = { a: busBar, b: clampedCoil, c: cableSection };

/** Paints draft `draft` (one of SCENES) as a square of `size` pixels: RGBA bytes (straight alpha). */
export function paintConductor(draft, size = 512, { samples = 2 } = {}) {
  return paint(SCENES[draft](), size, samples);
}

/** The icon model: the painted picture on a plane that faces a level camera. */
export function conductorIcon({ draft, references, exportPath = null }) {
  // Eight painted pixels per pixel of the 64 px icon, as the icon renderer supersamples.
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
      canvas.getContext("2d").putImageData(new ImageData(paintConductor(draft, SIZE).data, SIZE, SIZE), 0, 0);
      const texture = new THREE.CanvasTexture(canvas);
      texture.colorSpace = THREE.SRGBColorSpace;
      const root = new THREE.Group();
      root.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.MeshBasicMaterial({ map: texture, transparent: true, toneMapped: false })));
      return root;
    }
  };
}
