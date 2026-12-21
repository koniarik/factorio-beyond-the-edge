// A CPU ray tracer for Stargate Network's velarium item icons (lib/sgn-velarium-icons.js). It is a
// copy of the Control Crystal's tracer (lib/sgn-control-crystal.js), which stays as it is, with what
// the velarium chain needs added:
//
// - rocks: convex solids cut from random planes round an ellipsoid (`rock()`);
// - bumps: a metal's normal leaned by the slope of a noise field, so a rough face is not flat;
// - patchy materials: `vary(q)` gives the material's colour, roughness, and metalness at a point of
//   the part's own frame, so a rock can hold veins of metal;
// - glow: `emit(q)` is light a surface gives off (unstable velarium's amber), and the picture's halo
//   is taken from it, so a glow spreads in its own colour;
// - signed distance solids (`sdfPart()`), for round shapes such as the drop of liquid velarium.
//
// The painter uses no browser API, so it runs in Node for quick stills.

export const TAU = Math.PI * 2, RAD = Math.PI / 180;

// ---------------------------------------------------------------------------------------------
// Vectors (arrays of three), rotations (three column vectors), noise, and seeded randomness.
export const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
export const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s];
export const mulv = (a, b) => [a[0] * b[0], a[1] * b[1], a[2] * b[2]];
export const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
export const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
export const norm = (a) => mul(a, 1 / Math.hypot(a[0], a[1], a[2]));
export const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
export const madd = (a, b, s) => [a[0] + b[0] * s, a[1] + b[1] * s, a[2] + b[2] * s];
export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
/** A display colour (0xRRGGBB) in linear light. */
export const hex = (h) => [(h >> 16 & 255) / 255, (h >> 8 & 255) / 255, (h & 255) / 255].map((c) => c ** 2.2);

export const rot = (R, v) => [R[0][0] * v[0] + R[1][0] * v[1] + R[2][0] * v[2], R[0][1] * v[0] + R[1][1] * v[1] + R[2][1] * v[2],
  R[0][2] * v[0] + R[1][2] * v[1] + R[2][2] * v[2]];
export const unrot = (R, v) => [dot(R[0], v), dot(R[1], v), dot(R[2], v)];
export const IDENTITY = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
/** A rotation that takes local y to `axis` and local z to `face` (made square to the axis). */
export function basis(axis, face) {
  const a = norm(axis), w = norm(cross(a, face));
  return [w, a, cross(w, a)];
}
/** A turn by `angle` about the world's vertical, after `R`. */
export const yaw = (angle, R = IDENTITY) => R.map((c) => [c[0] * Math.cos(angle) + c[2] * Math.sin(angle), c[1], -c[0] * Math.sin(angle) + c[2] * Math.cos(angle)]);
/** A turn by `angle` about the world's x axis (east), after `R`. */
export const pitch = (angle, R = IDENTITY) => R.map((c) => [c[0], c[1] * Math.cos(angle) - c[2] * Math.sin(angle), c[1] * Math.sin(angle) + c[2] * Math.cos(angle)]);
/** A turn by `angle` about the world's z axis (towards the viewer), after `R`. */
export const roll = (angle, R = IDENTITY) => R.map((c) => [c[0] * Math.cos(angle) - c[1] * Math.sin(angle), c[0] * Math.sin(angle) + c[1] * Math.cos(angle), c[2]]);

export function hash(x, y, z) {
  const h = Math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453;
  return h - Math.floor(h);
}
export function noise(p) {
  const x = Math.floor(p[0]), y = Math.floor(p[1]), z = Math.floor(p[2]);
  const f = [p[0] - x, p[1] - y, p[2] - z].map((t) => t * t * (3 - 2 * t));
  let sum = 0;
  for (let k = 0; k < 8; k++) {
    const i = k & 1, j = k >> 1 & 1, l = k >> 2;
    sum += hash(x + i, y + j, z + l) * (i ? f[0] : 1 - f[0]) * (j ? f[1] : 1 - f[1]) * (l ? f[2] : 1 - f[2]);
  }
  return sum;
}
export const fbm = (p) => 0.57 * noise(p) + 0.29 * noise(mul(p, 2.3)) + 0.14 * noise(mul(p, 5.1));
/** Thin bright lines where a noise field crosses its middle: 1 on a line, falling to 0 off it. */
export const veins = (p, width = 0.06) => smooth(width, 0, Math.abs(fbm(p) - 0.5));
/** A seeded random number source in [0, 1). */
export function random(seed) {
  let s = seed >>> 0 || 1;
  return () => {
    s = s + 0x6d2b79f5 >>> 0;
    let t = Math.imul(s ^ s >>> 15, 1 | s);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
}

// ---------------------------------------------------------------------------------------------
// Shapes. Every part is a convex solid, the space inside a set of planes [nx, ny, nz, d, round]
// (a point p is inside when n.p <= d; `round` marks the sides of a prism that stands for a
// cylinder), or a signed distance solid (`sdfPart`).
export function planeThrough(a, b, c, inside, round = 0) {
  let n = norm(cross(sub(b, a), sub(c, a)));
  if (dot(n, sub(inside, a)) > 0) n = mul(n, -1);
  return [n[0], n[1], n[2], dot(n, a), round];
}

/**
 * A prism along local y over the outline `poly` ([x, z] points) from `y0` to `y1`. `taper` scales
 * the outline at the top and `tailTaper` at the bottom. `tip` and `tail` add a point of that height at
 * either end; `cut` and `tailCut` slice the point off at that share of its height.
 */
export function prism(poly, y0, y1, { taper = 1, tailTaper = 1, tip = 0, apex = [0, 0], cut = 1, tail = 0, tailApex = [0, 0], tailCut = 1, round = false } = {}) {
  const inside = [0, (y0 + y1) / 2, 0], planes = [];
  const top = poly.map(([x, z]) => [x * taper, z * taper]);
  const low = poly.map(([x, z]) => [x * tailTaper, z * tailTaper]);
  low.forEach((a, k) => {
    const b = low[(k + 1) % low.length], a1 = top[k], b1 = top[(k + 1) % low.length];
    planes.push(planeThrough([a[0], y0, a[1]], [b[0], y0, b[1]], [a1[0], y1, a1[1]], inside, round ? 1 : 0));
    if (tip) planes.push(planeThrough([a1[0], y1, a1[1]], [b1[0], y1, b1[1]], [apex[0], y1 + tip, apex[1]], inside));
    if (tail) planes.push(planeThrough([a[0], y0, a[1]], [b[0], y0, b[1]], [tailApex[0], y0 - tail, tailApex[1]], inside));
  });
  if (!tip || cut < 1) planes.push([0, 1, 0, y1 + tip * cut, 0]);
  if (!tail || tailCut < 1) planes.push([0, -1, 0, -(y0 - tail * tailCut), 0]);
  return planes;
}
export const ngon = (n, rx, rz = rx, phase = 0) => Array.from({ length: n }, (_, k) => [rx * Math.cos(phase + k * TAU / n), rz * Math.sin(phase + k * TAU / n)]);
export const box = (hx, hy, hz) => prism([[hx, hz], [-hx, hz], [-hx, -hz], [hx, -hz]], -hy, hy);
/** A box from corner `a` to corner `b`, both [x, y, z]. */
export const span3 = (a, b) => {
  const [x0, x1] = [Math.min(a[0], b[0]), Math.max(a[0], b[0])], [y0, y1] = [Math.min(a[1], b[1]), Math.max(a[1], b[1])];
  const [z0, z1] = [Math.min(a[2], b[2]), Math.max(a[2], b[2])];
  return [[1, 0, 0, x1, 0], [-1, 0, 0, -x0, 0], [0, 1, 0, y1, 0], [0, -1, 0, -y0, 0], [0, 0, 1, z1, 0], [0, 0, -1, -z0, 0]];
};
export const cylinder = (r, y0, y1, taper = 1, sides = 28) => prism(ngon(sides, r), y0, y1, { taper, round: true });

/**
 * A rock: the planes tangent to an ellipsoid of half sizes `rx`, `ry`, and `rz` in `count` random
 * directions, each pushed in by up to `jitter` of its distance, so the facets differ in size.
 * `floor` cuts a flat underside at that share of `ry` below the middle.
 */
export function rock(rand, { rx = 0.5, ry = 0.35, rz = 0.45, count = 14, jitter = 0.22, floor = 0.55 } = {}) {
  const planes = [];
  const g = Math.PI * (3 - Math.sqrt(5)), turn = rand() * TAU;
  for (let k = 0; k < count; k++) {
    const y = 1 - 2 * (k + 0.5) / count, r = Math.sqrt(1 - y * y), a = turn + k * g;
    let n = norm([r * Math.cos(a) + (rand() - 0.5) * 0.5, y + (rand() - 0.5) * 0.5, r * Math.sin(a) + (rand() - 0.5) * 0.5]);
    const h = Math.hypot(rx * n[0], ry * n[1], rz * n[2]);
    planes.push([n[0], n[1], n[2], h * (1 - jitter * rand()), 0]);
  }
  if (floor) planes.push([0, -1, 0, ry * floor, 0]);
  return planes;
}

/** The corners of a convex solid: every point where three planes meet inside all the others. */
export function corners(planes) {
  const out = [];
  for (let i = 0; i < planes.length; i++) for (let j = i + 1; j < planes.length; j++) for (let k = j + 1; k < planes.length; k++) {
    const a = planes[i], b = planes[j], c = planes[k];
    const bc = cross(b, c), det = dot(a, bc);
    if (Math.abs(det) < 1e-7) continue;
    const p = mul(add(add(mul(bc, a[3]), mul(cross(c, a), b[3])), mul(cross(a, b), c[3])), 1 / det);
    if (planes.every((q) => dot(q, p) <= q[3] + 1e-6)) out.push(p);
  }
  return out;
}

/** Places a convex solid in the scene: `planes` in its own frame, turned by `R` and moved to `at`. */
export function part(planes, material, { R = IDENTITY, at = [0, 0, 0], bevel = 0.02 } = {}) {
  const world = planes.map((p) => { const n = rot(R, p); return [n[0], n[1], n[2], p[3] + dot(n, at), p[4]]; });
  const points = corners(world);
  const c = mul(points.reduce(add, [0, 0, 0]), 1 / points.length);
  const r = Math.max(...points.map((p) => Math.hypot(...sub(p, c))));
  return { planes: world, points, c, r2: r * r * 1.0001, R, at, material, bevel };
}

/**
 * Places a signed distance solid: `sdf(q)` is the distance from `q` (in its own frame) to its
 * surface, negative inside, and `extent` the half sizes [x, y, z] of a box round it, for framing
 * and to bound the search.
 */
export function sdfPart(sdf, extent, material, { R = IDENTITY, at = [0, 0, 0] } = {}) {
  const points = [];
  for (let k = 0; k < 8; k++) points.push(add(at, rot(R, [extent[0] * (k & 1 ? 1 : -1), extent[1] * (k & 2 ? 1 : -1), extent[2] * (k & 4 ? 1 : -1)])));
  const r = Math.hypot(...extent);
  return { sdf, points, c: at, r2: r * r, R, at, material, bevel: 0 };
}

// ---------------------------------------------------------------------------------------------
// Materials.
/**
 * A metal (or, with a low `metalness`, a stone). Optional: `grain` and `pit` vary the colour by noise,
 * `bump` [amount, scale] leans the normal by a noise field, `sheen` is a colour seen at grazing angles,
 * `mirrorTint` colours what the metal mirrors, `diffuse` sets the share of light it scatters, `vary(q)` overrides colour, roughness, metalness, and
 * sheen at a point, `emit(q)` is light it gives off, and `aniso(q)` brushes the grain (see shadeMetal).
 */
export const metal = (color, rough, extra = {}) => ({ kind: "metal", color: hex(color), rough, metalness: 0.85, grain: 9, ...extra });
export const lamp = (color, gain = 2.2) => ({ kind: "lamp", color: mul(hex(color), gain) });
/** A crystal: `tint` is the colour of light after one unit of travel inside it (see shadeCrystal). */
export const crystal = (tint, extra = {}) => ({ kind: "crystal", tint: hex(tint), ior: 1.52, haze: 0.2, density: 1, ...extra });

// ---------------------------------------------------------------------------------------------
// Light. The key comes from the upper left and a little towards the viewer, as in vanilla icons.
export const KEY = norm([-0.5, 0.74, 0.46]), KEY_COLOR = [3.0, 2.82, 2.55];
const RIM = norm([0.78, 0.3, -0.55]), TOP = norm([0.1, 0.9, 0.45]);

/** The studio round the item, seen in direction `d`: `blur` widens its lights for rough metal. */
export function studio(d, blur = 0) {
  const up = smooth(-0.25, 0.75, d[1]);
  const c = mix([0.09, 0.095, 0.11], [0.46, 0.55, 0.7], up);
  const soft = 0.035 + blur * 0.5;
  const key = smooth(0.9 - soft * 1.6, 0.9 + soft, dot(d, KEY)) / (1 + blur * 3);
  const top = smooth(0.955 - soft, 0.955 + soft, dot(d, TOP)) / (1 + blur * 3);
  const rim = smooth(0.86 - soft, 0.86 + soft, dot(d, RIM)) / (1 + blur * 2);
  return [c[0] + 4.2 * key + 2.2 * top + 0.75 * rim, c[1] + 4.0 * key + 2.3 * top + 1.15 * rim, c[2] + 3.6 * key + 2.5 * top + 1.6 * rim];
}
function table(d) {
  const s = studio(d, 0.25), floor = smooth(0.35, -0.5, d[1]);
  const far = smooth(-0.7, 0.7, -(d[0] * KEY[0] + d[2] * KEY[2]) / Math.hypot(d[0], d[2], 1e-6));
  return mix(s, mul([0.5, 0.52, 0.56], 0.35 + 1.25 * far), floor);
}
const ambient = (n, scene) => mix(scene?.ambient?.[0] ?? [0.1, 0.1, 0.12], scene?.ambient?.[1] ?? [0.42, 0.5, 0.64], n[1] * 0.5 + 0.5);

// ---------------------------------------------------------------------------------------------
// The tracer.
/** How far a signed distance solid's surface is from the world point `p`. */
const sdfAt = (obj, p) => obj.sdf(unrot(obj.R, sub(p, obj.at)));

/** Where the ray from `o` along `d` enters and leaves a solid: [t0, plane0, t1, plane1], or null. */
function span(obj, o, d) {
  const cx = obj.c[0] - o[0], cy = obj.c[1] - o[1], cz = obj.c[2] - o[2];
  const along = cx * d[0] + cy * d[1] + cz * d[2];
  const miss = cx * cx + cy * cy + cz * cz - along * along;
  if (miss > obj.r2) return null;
  if (obj.sdf) {
    // March from where the ray meets the bounding sphere. The exit is not needed: signed distance
    // solids are opaque, so only the entry matters.
    const half = Math.sqrt(obj.r2 - miss);
    let t = Math.max(along - half, 0), end = along + half;
    for (let k = 0; k < 160 && t < end; k++) {
      const dist = sdfAt(obj, madd(o, d, t));
      if (dist < 2e-4) return [t, -1, t + 1, -1];
      t += Math.max(dist * 0.9, 2e-4);
    }
    return null;
  }
  let t0 = -Infinity, t1 = Infinity, i0 = -1, i1 = -1;
  const planes = obj.planes;
  for (let i = 0; i < planes.length; i++) {
    const p = planes[i];
    const dn = p[0] * d[0] + p[1] * d[1] + p[2] * d[2];
    const gap = p[3] - (p[0] * o[0] + p[1] * o[1] + p[2] * o[2]);
    if (dn > -1e-9 && dn < 1e-9) { if (gap < 0) return null; continue; }
    const t = gap / dn;
    if (dn < 0) { if (t > t0) { t0 = t; i0 = i; } } else if (t < t1) { t1 = t; i1 = i; }
    if (t0 > t1) return null;
  }
  return [t0, i0, t1, i1];
}

export function nearest(scene, o, d) {
  let best = null, bestT = Infinity;
  for (const obj of scene.parts) {
    const s = span(obj, o, d);
    if (s && s[0] > 1e-5 && s[0] < bestT) { bestT = s[0]; best = { obj, t: s[0], plane: s[1] }; }
  }
  return best;
}

/** A solid's normal at `p` on plane `i`, leaning into each neighbouring face near their shared edge. */
export function normalAt(obj, i, p) {
  if (obj.sdf) {
    const e = 1e-3, g = [0, 1, 2].map((k) => { const a = [...p], b = [...p]; a[k] += e; b[k] -= e; return sdfAt(obj, a) - sdfAt(obj, b); });
    return norm(g);
  }
  const planes = obj.planes, own = planes[i];
  const radial = () => { const q = unrot(obj.R, sub(p, obj.at)); return rot(obj.R, norm([q[0], 0, q[2]])); };
  let n = own[4] ? radial() : [own[0], own[1], own[2]];
  if (obj.bevel > 0) {
    for (let j = 0; j < planes.length; j++) {
      const q = planes[j];
      if (j === i || (own[4] && q[4])) continue;
      const gap = q[3] - dot(q, p);
      if (gap < obj.bevel) { const w = (1 - gap / obj.bevel) ** 2 * 0.85; n = madd(n, q[4] ? radial() : q, w); }
    }
    n = norm(n);
  }
  return n;
}

function edgeAt(obj, i, p) {
  if (obj.sdf) return 0;
  let edge = 0;
  for (let j = 0; j < obj.planes.length; j++) {
    const q = obj.planes[j];
    if (j === i || (obj.planes[i][4] && q[4])) continue;
    edge = Math.max(edge, 1 - (q[3] - dot(q, p)) / obj.bevel);
  }
  return clamp(edge);
}

/** The share of the key light that reaches `p`: crystals let some through, in their colour. */
function keyLight(scene, p) {
  let light = [1, 1, 1];
  for (const obj of scene.parts) {
    const s = span(obj, p, KEY);
    if (!s || s[2] < 1e-4 || s[0] < 1e-4 && s[2] < 2e-3) continue;
    if (obj.material.kind !== "crystal") return [0, 0, 0];
    light = mulv(light, mix([0.3, 0.3, 0.3], obj.material.tint, 0.6));
  }
  return light;
}

/** How open the space over `p` is, from six short rays round the normal. */
function openness(scene, p, n, seed) {
  const t = norm(cross(n, Math.abs(n[1]) < 0.9 ? [0, 1, 0] : [1, 0, 0])), b = cross(n, t);
  let shut = 0;
  for (let k = 0; k < 6; k++) {
    const a = (k + seed) * TAU / 5;
    const d = k === 5 ? n : norm(add(n, add(mul(t, Math.cos(a) * 1.1), mul(b, Math.sin(a) * 1.1))));
    const h = nearest(scene, madd(p, n, 2e-3), d);
    if (h && h.t < 0.4) shut += 1 - h.t / 0.4;
  }
  return 1 - 0.85 * shut / 6;
}

const reflect = (d, n) => madd(d, n, -2 * dot(d, n));
// An orthographic camera sees one direction of the studio in all of a flat face. Leaning the
// mirrored ray outwards from the item's middle stands in for lights that are near, so a highlight
// runs across a face (see the Control Crystal in docs/dev/generated-assets.md).
const nearField = (scene, r, p) => norm(madd(r, sub(p, scene.middle), scene.near ?? 0.45));
function refract(d, n, eta) {
  const c = -dot(d, n), k = 1 - eta * eta * (1 - c * c);
  return k < 0 ? null : norm(madd(mul(d, eta), n, eta * c - Math.sqrt(k)));
}
const fresnel = (c, f0) => f0 + (1 - f0) * (1 - clamp(c)) ** 5;

function lamps(scene, p, n) {
  let sum = [0, 0, 0];
  for (const l of scene.lamps ?? []) {
    const v = sub(l.at, p), dist = Math.hypot(v[0], v[1], v[2]);
    const facing = clamp(dot(n, v) / dist * 0.8 + 0.2);
    sum = madd(sum, l.color, facing * l.power / (1 + (dist / l.reach) ** 2));
  }
  return sum;
}

/** The normal `n` leaned by the slope of a noise field at `q` (the part's own frame). */
function bumped(obj, n, q, [amount, scale]) {
  const e = 0.35 / scale, f = (v) => fbm(mul(v, scale));
  const g0 = f(q);
  const g = rot(obj.R, [(f([q[0] + e, q[1], q[2]]) - g0) / e, (f([q[0], q[1] + e, q[2]]) - g0) / e, (f([q[0], q[1], q[2] + e]) - g0) / e]);
  return norm(madd(n, madd(g, n, -dot(g, n)), -amount / scale));
}

function shadeMetal(scene, obj, p, n0, d, depth, seed) {
  const base = obj.material;
  const q = unrot(obj.R, sub(p, obj.at));
  const m = base.vary ? { ...base, ...base.vary(q) } : base;
  const n = m.bump ? bumped(obj, n0, q, m.bump) : n0;
  const gq = m.aniso ? m.aniso(q) : q;
  const g = fbm(mul(gq, m.grain)), g2 = fbm(add(mul(gq, m.grain * 2.7), [7.3, 1.1, 4.2]));
  const albedo = mul(m.color, 0.72 + 0.56 * g - (m.pit ? m.pit * smooth(0.62, 0.8, g2) * 0.5 : 0));
  const rough = clamp(m.rough * (0.75 + 0.5 * g2), 0.05, 1);
  const open = openness(scene, p, n, seed), key = keyLight(scene, madd(p, n, 2e-3));
  const facing = clamp(dot(n, KEY));
  let light = add(mul(ambient(n, scene), open), mulv(mul(KEY_COLOR, facing), key));
  light = add(light, lamps(scene, p, n));
  const r = nearField(scene, reflect(d, n), p), cosv = clamp(-dot(d, n));
  const f0 = mix([0.04, 0.04, 0.04], albedo, m.metalness);
  const f = f0.map((c) => fresnel(cosv, c));
  let mirror = (scene.env ?? studio)(r, rough);
  if (depth < 2 && rough < 0.5) {
    const h = nearest(scene, madd(p, n, 2e-3), r);
    if (h) mirror = mix(mirror, shade(scene, madd(p, n, 2e-3), r, h, depth + 1, seed), 1 - rough);
  }
  if (m.mirrorTint) mirror = mulv(mirror, m.mirrorTint);
  const half = norm(sub(KEY, d)), shine = 2 / (rough * rough + 1e-3);
  const spark = Math.pow(clamp(dot(n, half)), shine) * (shine + 8) / 25;
  // The share of light a surface scatters, beside what it mirrors. A metal keeps some, which gives
  // dark metal its body; a liquid metal keeps almost none (`diffuse`), or it reads as lacquer.
  const body = mulv(albedo, mul(light, m.diffuse ?? 1 - m.metalness * 0.55));
  let out = add(body, mulv(f, add(mul(mirror, open), mulv(mul(KEY_COLOR, spark), key))));
  // A coloured sheen at grazing angles, as on a dark metal under a tinted light.
  if (m.sheen) out = madd(out, m.sheen, (1 - cosv) ** 2.2 * open * (0.4 + 0.6 * key[0]));
  if (m.emit) {
    const e = m.emit(q, cosv);
    out = add(out, e);
    if (depth === 0) scene.lastEmit = e;
  }
  return out;
}

function inside(obj, a, b, sigma) {
  const m = obj.material, length = Math.hypot(...sub(b, a));
  const la = unrot(obj.R, sub(a, obj.at)), lb = unrot(obj.R, sub(b, obj.at));
  const through = (s) => sigma.map((k) => Math.exp(-k * s * length));
  let light = [0, 0, 0];
  if (m.glow) {
    const steps = 6;
    for (let k = 0; k < steps; k++) {
      const s = (k + 0.5) / steps;
      light = add(light, mulv(mul(m.glow(mix(la, lb, s)), length / steps), through(s)));
    }
  }
  return { light, through: through(1) };
}

function shadeCrystal(scene, obj, p, n, d, depth, seed, plane) {
  const m = obj.material;
  const sigma = m.tint.map((c) => -Math.log(Math.max(c, 1e-3)) * m.density);
  const edge = edgeAt(obj, plane, p) ** 2;
  const cosv = clamp(-dot(d, n)), f = clamp(fresnel(cosv, 0.07) + 0.34 * edge);
  const key = keyLight(scene, madd(p, n, 2e-3));
  const half = norm(sub(KEY, d));
  const spark = Math.pow(clamp(dot(n, half)), 260) * 9;
  const mirror = add(studio(nearField(scene, reflect(d, n), p), 0.01), mulv(mul(KEY_COLOR, spark), key));

  let dir = refract(d, n, 1 / m.ior), from = p, share = [1, 1, 1], weight = 1, seen = [0, 0, 0];
  for (let bounce = 0; bounce < 4 && dir; bounce++) {
    const s = span(obj, madd(from, dir, 1e-4), dir);
    if (!s || s[3] < 0) break;
    const to = madd(from, dir, s[2] + 1e-4);
    const path = inside(obj, from, to, sigma);
    seen = add(seen, mul(mulv(share, path.light), weight));
    share = mulv(share, path.through);
    const out = normalAt(obj, s[3], to), back = mul(out, -1);
    const exit = refract(dir, back, m.ior);
    if (exit) {
      const fo = fresnel(dot(dir, out), 0.07);
      const start = madd(to, out, 2e-3);
      const h = depth < 3 ? nearest(scene, start, exit) : null;
      const beyond = h ? shade(scene, start, exit, h, depth + 1, seed) : table(exit);
      seen = add(seen, mul(mulv(share, beyond), weight * (1 - fo)));
      weight *= fo;
    }
    if (weight < 0.04) break;
    dir = reflect(dir, back);
    from = to;
  }
  seen = add(seen, mul(mulv(share, m.tint), weight * 0.5));
  const q = unrot(obj.R, sub(p, obj.at));
  const veil = 0.75 + 0.5 * fbm([q[0] * 9, q[1] * 2.2, q[2] * 9]);
  const lit = add(mul(ambient(n), 0.9), mulv(mul(KEY_COLOR, clamp(dot(n, KEY) * 0.7 + 0.3) * 0.55), key));
  const solid = mulv(mix(m.tint, [1, 1, 1], 0.12), mul(lit, veil));
  let out = add(mul(mirror, f), mul(mix(seen, solid, m.haze), 1 - f));
  if (m.emit && depth === 0) scene.lastEmit = m.emit;
  return out;
}

function shade(scene, o, d, h, depth, seed) {
  const p = madd(o, d, h.t), obj = h.obj;
  if (obj.material.kind === "lamp") {
    if (depth === 0) scene.lastEmit = mul(obj.material.color, 0.5);
    return obj.material.color;
  }
  const n = normalAt(obj, h.plane, p);
  return (obj.material.kind === "crystal" ? shadeCrystal : shadeMetal)(scene, obj, p, n, d, depth, seed, h.plane);
}

// ---------------------------------------------------------------------------------------------
// The picture.
export function blur(src, size, radius, passes = 3) {
  let a = src, b = new Float32Array(src.length);
  const r = Math.max(1, Math.round(radius));
  for (let pass = 0; pass < passes * 2; pass++) {
    const horizontal = pass % 2 === 0;
    for (let y = 0; y < size; y++) {
      let sum = 0;
      const at = (k) => horizontal ? y * size + clamp(k, 0, size - 1) : clamp(k, 0, size - 1) * size + y;
      for (let k = -r; k <= r; k++) sum += a[at(k)];
      for (let x = 0; x < size; x++) {
        b[at(x)] = sum / (2 * r + 1);
        sum += a[at(x + r + 1)] - a[at(x - r)];
      }
    }
    [a, b] = [b, a];
  }
  return a;
}

const film = (x) => clamp(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14));

/**
 * Paints a scene as a square of `size` pixels: RGBA bytes (straight alpha). The item fills the
 * square but for room below and to the east for its shadow, as under vanilla icons. Scene options:
 * `elevation` (camera degrees), `fill`, `exposure`, `saturation`, `near`, `halo` (the glow of the
 * brightest pixels), `glowHalo` (the glow of emitted light, in its own colour), `ambient` ([below,
 * above], the ambient light's colours), and `env(d, blur)` (what metal mirrors, instead of the studio).
 */
export function paint(scene, size, samples = 2) {
  const e = (scene.elevation ?? 40) * RAD;
  const toEye = [0, Math.sin(e), Math.cos(e)], right = [1, 0, 0], up = [0, Math.cos(e), -Math.sin(e)];
  const view = mul(toEye, -1);
  let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
  for (const obj of scene.parts) for (const p of obj.points) {
    const x = dot(p, right), y = dot(p, up);
    x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y);
  }
  scene.middle = scene.middle ?? mul(scene.parts.reduce((sum, obj) => add(sum, obj.c), [0, 0, 0]), 1 / scene.parts.length);
  const span2 = Math.max(x1 - x0, y1 - y0) / (scene.fill ?? 0.92);
  const cx = (x0 + x1) / 2 + span2 * 0.015, cy = (y0 + y1) / 2 - span2 * 0.03;

  const color = new Float32Array(size * size * 3), alpha = new Float32Array(size * size), bright = new Float32Array(size * size * 3);
  const emitted = new Float32Array(size * size * 3);
  const k = scene.exposure ?? 0.62;
  for (let py = 0; py < size; py++) for (let px = 0; px < size; px++) {
    const i = py * size + px;
    let r = 0, g = 0, b = 0, a = 0, er = 0, eg = 0, eb = 0;
    for (let sy = 0; sy < samples; sy++) for (let sx = 0; sx < samples; sx++) {
      const u = cx + ((px + (sx + 0.5) / samples) / size - 0.5) * span2;
      const v = cy + (0.5 - (py + (sy + 0.5) / samples) / size) * span2;
      const o = add(add(mul(right, u), mul(up, v)), mul(toEye, 30));
      const h = nearest(scene, o, view);
      if (!h) continue;
      scene.lastEmit = null;
      const c = shade(scene, o, view, h, 0, hash(px, py, sx + 2 * sy) * 5);
      if (scene.lastEmit) { er += scene.lastEmit[0]; eg += scene.lastEmit[1]; eb += scene.lastEmit[2]; }
      r += film(c[0] * k); g += film(c[1] * k); b += film(c[2] * k); a++;
    }
    if (!a) continue;
    alpha[i] = a / (samples * samples);
    const n = samples * samples;
    emitted[i * 3] = film(er / n * k); emitted[i * 3 + 1] = film(eg / n * k); emitted[i * 3 + 2] = film(eb / n * k);
    const out = [r / a, g / a, b / a].map((c) => c ** (1 / 2.2));
    const grey = 0.3 * out[0] + 0.59 * out[1] + 0.11 * out[2];
    for (let c = 0; c < 3; c++) {
      color[i * 3 + c] = clamp(grey + (scene.saturation ?? 1.22) * (out[c] - grey));
      bright[i * 3 + c] = alpha[i] * Math.max(0, color[i * 3 + c] - 0.72) / 0.28;
    }
  }

  const px64 = size / 64;
  const inner = blur(alpha, size, 0.75 * px64), outer = blur(alpha, size, 0.45 * px64);
  const soft = blur(alpha, size, 1.9 * px64);
  const dx = Math.round(1.1 * px64), dy = Math.round(2.6 * px64);
  const halo = [0, 1, 2].map((c) => blur(Float32Array.from(alpha, (_, i) => bright[i * 3 + c]), size, 1.6 * px64));
  const glowR = (scene.glowRadius ?? 3) * px64;
  const ghalo = [0, 1, 2].map((c) => blur(Float32Array.from(alpha, (_, i) => emitted[i * 3 + c] ** (1 / 2.2)), size, glowR));

  const data = new Uint8ClampedArray(size * size * 4);
  for (let py = 0; py < size; py++) for (let px = 0; px < size; px++) {
    const i = py * size + px, a = alpha[i];
    const edge = a > 0 ? clamp((1 - inner[i]) * 1.7 - 0.12) : 0;
    const rgb = [0, 1, 2].map((c) => color[i * 3 + c] * (1 - (scene.contour ?? 0.6) * edge));
    const sx = px - dx, sy = py - dy;
    const shadow = sx >= 0 && sy >= 0 ? 0.62 * soft[sy * size + sx] : 0;
    const line = clamp(outer[i] * 2.4) * 0.62;
    const under = Math.max(shadow, line);
    const glow = [0, 1, 2].map((c) => halo[c][i] * (scene.halo ?? 0.4) + ghalo[c][i] * (scene.glowHalo ?? 0));
    const glowA = clamp(Math.max(...glow) * 1.2);
    const lowerA = glowA + under * (1 - glowA);
    const lower = lowerA > 0 ? glow.map((c) => clamp(c / Math.max(glowA, 1e-3)) * glowA / lowerA) : [0, 0, 0];
    const outA = a + lowerA * (1 - a);
    if (outA <= 0) continue;
    for (let c = 0; c < 3; c++) {
      const lit = clamp(rgb[c] + glow[c] * 0.35);
      data[i * 4 + c] = 255 * (lit * a + lower[c] * lowerA * (1 - a)) / outA;
    }
    data[i * 4 + 3] = 255 * outA;
  }
  return { width: size, height: size, data };
}
