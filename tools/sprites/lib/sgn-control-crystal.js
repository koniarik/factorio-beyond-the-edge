// Stargate Network's Control Crystal item icon (bte-sgn-control-crystal): an etched cyan crystal blade
// in a velarium ferrule with gold contacts, a part that plugs into the dialing console. Picked on
// 2026-12-21 from three drafts, as fitting both the shows and Factorio. It is an original design in
// the manner of the crystals the shows' dialing devices and consoles hold. Nothing is traced from the
// shows.
//
// The first drafts were flat-shaded WebGL prisms and read as plain. This one is painted on the CPU by
// a small ray tracer, because the look of a cut crystal (back facets seen through the front ones,
// colour that deepens with thickness, light etched inside it) needs refraction, and the icon
// renderer's WebGL scene has none. The picture goes on a square plane that faces a level camera,
// as the iris icon's does (models/sgn-iris-icon.js), so the icon renderer only frames and scales it.
//
// The painter uses no browser API: `paintCrystal(256)` runs in Node for quick stills.
import * as THREE from "three";

const TAU = Math.PI * 2, RAD = Math.PI / 180;

// ---------------------------------------------------------------------------------------------
// Vectors (arrays of three), rotations (three column vectors), and noise.
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s];
const mulv = (a, b) => [a[0] * b[0], a[1] * b[1], a[2] * b[2]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const norm = (a) => mul(a, 1 / Math.hypot(a[0], a[1], a[2]));
const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
const madd = (a, b, s) => [a[0] + b[0] * s, a[1] + b[1] * s, a[2] + b[2] * s];
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const hex = (h) => [(h >> 16 & 255) / 255, (h >> 8 & 255) / 255, (h & 255) / 255].map((c) => c ** 2.2);

const rot = (R, v) => [R[0][0] * v[0] + R[1][0] * v[1] + R[2][0] * v[2], R[0][1] * v[0] + R[1][1] * v[1] + R[2][1] * v[2],
  R[0][2] * v[0] + R[1][2] * v[1] + R[2][2] * v[2]];
const unrot = (R, v) => [dot(R[0], v), dot(R[1], v), dot(R[2], v)];
const IDENTITY = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
/** A rotation that takes local y to `axis` and local z to `face` (made square to the axis). */
function basis(axis, face) {
  const a = norm(axis), w = norm(cross(a, face));
  return [w, a, cross(w, a)];
}
/** A turn by `angle` about the world's vertical, then `R`. */

function hash(x, y, z) {
  const h = Math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453;
  return h - Math.floor(h);
}
function noise(p) {
  const x = Math.floor(p[0]), y = Math.floor(p[1]), z = Math.floor(p[2]);
  const f = [p[0] - x, p[1] - y, p[2] - z].map((t) => t * t * (3 - 2 * t));
  let sum = 0;
  for (let k = 0; k < 8; k++) {
    const i = k & 1, j = k >> 1 & 1, l = k >> 2;
    sum += hash(x + i, y + j, z + l) * (i ? f[0] : 1 - f[0]) * (j ? f[1] : 1 - f[1]) * (l ? f[2] : 1 - f[2]);
  }
  return sum;
}
const fbm = (p) => 0.57 * noise(p) + 0.29 * noise(mul(p, 2.3)) + 0.14 * noise(mul(p, 5.1));

// ---------------------------------------------------------------------------------------------
// Shapes. Every part is a convex solid: the space inside a set of planes [nx, ny, nz, d, round],
// where a point p is inside when n.p <= d. `round` marks the sides of a prism that stands for a
// cylinder; they are shaded with the cylinder's own normal.
function planeThrough(a, b, c, inside, round = 0) {
  let n = norm(cross(sub(b, a), sub(c, a)));
  if (dot(n, sub(inside, a)) > 0) n = mul(n, -1);
  return [n[0], n[1], n[2], dot(n, a), round];
}

/**
 * A prism along local y over the outline `poly` ([x, z] points) from `y0` to `y1`. `taper` scales
 * the outline at the top. `tip` adds a point of that height at the top, to the apex `apex` ([x, z]);
 * `cut` slices the point off at that share of its height.
 */
function prism(poly, y0, y1, { taper = 1, tip = 0, apex = [0, 0], cut = 1, round = false } = {}) {
  const inside = [0, (y0 + y1) / 2, 0], planes = [];
  const top = poly.map(([x, z]) => [x * taper, z * taper]);
  poly.forEach((a, k) => {
    const b = poly[(k + 1) % poly.length], a1 = top[k], b1 = top[(k + 1) % poly.length];
    planes.push(planeThrough([a[0], y0, a[1]], [b[0], y0, b[1]], [a1[0], y1, a1[1]], inside, round ? 1 : 0));
    if (tip) planes.push(planeThrough([a1[0], y1, a1[1]], [b1[0], y1, b1[1]], [apex[0], y1 + tip, apex[1]], inside));
  });
  if (!tip || cut < 1) planes.push([0, 1, 0, y1 + tip * cut, 0]);
  planes.push([0, -1, 0, -y0, 0]);
  return planes;
}
const ngon = (n, rx, rz = rx, phase = 0) => Array.from({ length: n }, (_, k) => [rx * Math.cos(phase + k * TAU / n), rz * Math.sin(phase + k * TAU / n)]);
/** A flat bar's outline, `w` by `t` (half sizes), its four long edges chamfered by `c`. */
const bar = (w, t, c) => [[w, t - c], [w - c, t], [-w + c, t], [-w, t - c], [-w, -t + c], [-w + c, -t], [w - c, -t], [w, -t + c]];
const box = (hx, hy, hz) => prism([[hx, hz], [-hx, hz], [-hx, -hz], [hx, -hz]], -hy, hy);
const cylinder = (r, y0, y1, taper = 1, sides = 28) => prism(ngon(sides, r), y0, y1, { taper, round: true });

/** The corners of a convex solid: every point where three planes meet inside all the others. */
function corners(planes) {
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

/** Places a solid in the scene: `planes` in its own frame, turned by `R` and moved to `at`. */
function part(planes, material, { R = IDENTITY, at = [0, 0, 0], bevel = 0.02 } = {}) {
  const world = planes.map((p) => { const n = rot(R, p); return [n[0], n[1], n[2], p[3] + dot(n, at), p[4]]; });
  const points = corners(world);
  const c = mul(points.reduce(add, [0, 0, 0]), 1 / points.length);
  const r = Math.max(...points.map((p) => Math.hypot(...sub(p, c))));
  return { planes: world, points, c, r2: r * r * 1.0001, R, at, material, bevel };
}

// ---------------------------------------------------------------------------------------------
// Materials.
const metal = (color, rough, extra = {}) => ({ kind: "metal", color: hex(color), rough, metalness: 0.85, grain: 9, ...extra });
const CAST_IRON = () => metal(0x3b4046, 0.62, { metalness: 0.6, grain: 16, pit: 0.5 });
const STEEL = () => metal(0x8f9aa3, 0.38);
const VELARIUM = () => metal(0x5d6f80, 0.3, { grain: 7 });
const GOLD = () => metal(0xd0912c, 0.3, { grain: 5 });
const lamp = (color, gain = 2.2) => ({ kind: "lamp", color: mul(hex(color), gain) });
/**
 * A crystal: `tint` is the colour of light after one unit of travel inside it, `glow(q)` the
 * light a point `q` of its own frame gives off, and `etch(x, y)` the light of a pattern etched on
 * its middle plane (local z = 0).
 */
const crystal = (tint, extra = {}) => ({ kind: "crystal", tint: hex(tint), ior: 1.52, haze: 0.2, density: 1, ...extra });

// ---------------------------------------------------------------------------------------------
// Light. The key comes from the upper left and a little towards the viewer, as in vanilla icons.
const KEY = norm([-0.5, 0.74, 0.46]), KEY_COLOR = [3.0, 2.82, 2.55];
const RIM = norm([0.78, 0.3, -0.55]), TOP = norm([0.1, 0.9, 0.45]);

/** The studio round the item, seen in direction `d`: `blur` widens its lights for rough metal. */
function studio(d, blur = 0) {
  const up = smooth(-0.25, 0.75, d[1]);
  const c = mix([0.09, 0.095, 0.11], [0.46, 0.55, 0.7], up);
  const soft = 0.035 + blur * 0.5;
  const key = smooth(0.9 - soft * 1.6, 0.9 + soft, dot(d, KEY)) / (1 + blur * 3);
  const top = smooth(0.955 - soft, 0.955 + soft, dot(d, TOP)) / (1 + blur * 3);
  const rim = smooth(0.86 - soft, 0.86 + soft, dot(d, RIM)) / (1 + blur * 2);
  return [c[0] + 4.2 * key + 2.2 * top + 0.75 * rim, c[1] + 4.0 * key + 2.3 * top + 1.15 * rim, c[2] + 3.6 * key + 2.5 * top + 1.6 * rim];
}
/** What shows through a crystal that nothing stands behind: a pale table, so its colour stays bright. */
function table(d) {
  const s = studio(d, 0.25), floor = smooth(0.35, -0.5, d[1]);
  // Brighter on the side away from the key, where light that crossed the crystal lands, so the
  // facets that look that way glow and the others stay deep.
  const far = smooth(-0.7, 0.7, -(d[0] * KEY[0] + d[2] * KEY[2]) / Math.hypot(d[0], d[2], 1e-6));
  return mix(s, mul([0.5, 0.52, 0.56], 0.35 + 1.25 * far), floor);
}
const ambient = (n) => mix([0.1, 0.1, 0.12], [0.42, 0.5, 0.64], n[1] * 0.5 + 0.5);

// ---------------------------------------------------------------------------------------------
// The tracer.
/** Where the ray from `o` along `d` enters and leaves a solid: [t0, plane0, t1, plane1], or null. */
function span(obj, o, d) {
  const cx = obj.c[0] - o[0], cy = obj.c[1] - o[1], cz = obj.c[2] - o[2];
  const along = cx * d[0] + cy * d[1] + cz * d[2];
  if (cx * cx + cy * cy + cz * cz - along * along > obj.r2) return null;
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

function nearest(scene, o, d) {
  let best = null, bestT = Infinity;
  for (const obj of scene.parts) {
    const s = span(obj, o, d);
    if (s && s[0] > 1e-5 && s[0] < bestT) { bestT = s[0]; best = { obj, t: s[0], plane: s[1] }; }
  }
  return best;
}

/** A solid's normal at `p` on plane `i`, leaning into each neighbouring face near their shared edge. */
function normalAt(obj, i, p) {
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

/** How near `p` on plane `i` is to an edge of its solid: 1 on the edge, 0 a bevel's width away. */
function edgeAt(obj, i, p) {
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
// An orthographic camera sees one direction of the studio in all of a flat face, which leaves each
// facet a single flat tone. Leaning the mirrored ray outwards from the item's middle stands in for
// lights that are near, so a highlight runs across a face and ends on it.
const nearField = (scene, r, p) => norm(madd(r, sub(p, scene.middle), 0.45));
/** Refraction of `d` at a surface whose normal `n` faces the ray, `eta` being n1 / n2. */
function refract(d, n, eta) {
  const c = -dot(d, n), k = 1 - eta * eta * (1 - c * c);
  return k < 0 ? null : norm(madd(mul(d, eta), n, eta * c - Math.sqrt(k)));
}
const fresnel = (c, f0) => f0 + (1 - f0) * (1 - clamp(c)) ** 5;

/** Light from the scene's lamps (the crystals' own glow) on a surface at `p`. */
function lamps(scene, p, n) {
  let sum = [0, 0, 0];
  for (const l of scene.lamps) {
    const v = sub(l.at, p), dist = Math.hypot(v[0], v[1], v[2]);
    const facing = clamp(dot(n, v) / dist * 0.8 + 0.2);
    sum = madd(sum, l.color, facing * l.power / (1 + (dist / l.reach) ** 2));
  }
  return sum;
}

function shadeMetal(scene, obj, p, n, d, depth, seed) {
  const m = obj.material;
  const q = unrot(obj.R, sub(p, obj.at));
  const g = fbm(mul(q, m.grain)), g2 = fbm(add(mul(q, m.grain * 2.7), [7.3, 1.1, 4.2]));
  const albedo = mul(m.color, 0.72 + 0.56 * g - (m.pit ? m.pit * smooth(0.62, 0.8, g2) * 0.5 : 0));
  const rough = clamp(m.rough * (0.75 + 0.5 * g2), 0.05, 1);
  const open = openness(scene, p, n, seed), key = keyLight(scene, madd(p, n, 2e-3));
  const facing = clamp(dot(n, KEY));
  let light = add(mul(ambient(n), open), mulv(mul(KEY_COLOR, facing), key));
  light = add(light, lamps(scene, p, n));
  const r = nearField(scene, reflect(d, n), p), cosv = clamp(-dot(d, n));
  const f0 = mix([0.04, 0.04, 0.04], albedo, m.metalness);
  const f = f0.map((c) => fresnel(cosv, c));
  let mirror = studio(r, rough);
  if (depth < 2 && rough < 0.5) {
    const h = nearest(scene, madd(p, n, 2e-3), r);
    if (h) mirror = mix(mirror, shade(scene, madd(p, n, 2e-3), r, h, depth + 1, seed), 1 - rough);
  }
  const half = norm(sub(KEY, d)), shine = 2 / (rough * rough + 1e-3);
  const spark = Math.pow(clamp(dot(n, half)), shine) * (shine + 8) / 25;
  const body = mulv(albedo, mul(light, 1 - m.metalness * 0.55));
  return add(body, mulv(f, add(mul(mirror, open), mulv(mul(KEY_COLOR, spark), key))));
}

/** The light gathered and the share let through along a path inside a crystal from `a` to `b`. */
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
  if (m.etch && (la[2] > 0) !== (lb[2] > 0)) {
    const s = la[2] / (la[2] - lb[2]), q = mix(la, lb, s);
    light = add(light, mulv(m.etch(q[0], q[1]), through(s)));
  }
  return { light, through: through(1) };
}

function shadeCrystal(scene, obj, p, n, d, depth, seed, plane) {
  const m = obj.material;
  const sigma = m.tint.map((c) => -Math.log(Math.max(c, 1e-3)) * m.density);
  // A cut edge is ground a little rough and mirrors more than the polished face beside it.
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
  // A little milkiness: the crystal's own colour, lit like a solid, so it does not read as glass.
  const q = unrot(obj.R, sub(p, obj.at));
  const veil = 0.75 + 0.5 * fbm([q[0] * 9, q[1] * 2.2, q[2] * 9]);
  const lit = add(mul(ambient(n), 0.9), mulv(mul(KEY_COLOR, clamp(dot(n, KEY) * 0.7 + 0.3) * 0.55), key));
  const solid = mulv(mix(m.tint, [1, 1, 1], 0.12), mul(lit, veil));
  return add(mul(mirror, f), mul(mix(seen, solid, m.haze), 1 - f));
}

function shade(scene, o, d, h, depth, seed) {
  const p = madd(o, d, h.t), obj = h.obj;
  if (obj.material.kind === "lamp") return obj.material.color;
  const n = normalAt(obj, h.plane, p);
  return (obj.material.kind === "crystal" ? shadeCrystal : shadeMetal)(scene, obj, p, n, d, depth, seed, h.plane);
}

// ---------------------------------------------------------------------------------------------
// The picture.
function blur(src, size, radius, passes = 3) {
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
 * square but for room below and to the east for its shadow, as under vanilla icons.
 */
function paint(scene, size, samples = 2) {
  const e = (scene.elevation ?? 40) * RAD;
  const toEye = [0, Math.sin(e), Math.cos(e)], right = [1, 0, 0], up = [0, Math.cos(e), -Math.sin(e)];
  const view = mul(toEye, -1);
  // Frame the item's corners as the camera sees them.
  let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
  for (const obj of scene.parts) for (const p of obj.points) {
    const x = dot(p, right), y = dot(p, up);
    x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y);
  }
  scene.middle = mul(scene.parts.reduce((sum, obj) => add(sum, obj.c), [0, 0, 0]), 1 / scene.parts.length);
  const span2 = Math.max(x1 - x0, y1 - y0) / 0.92;
  const cx = (x0 + x1) / 2 + span2 * 0.015, cy = (y0 + y1) / 2 - span2 * 0.03;

  const color = new Float32Array(size * size * 3), alpha = new Float32Array(size * size), bright = new Float32Array(size * size * 3);
  for (let py = 0; py < size; py++) for (let px = 0; px < size; px++) {
    const i = py * size + px;
    let r = 0, g = 0, b = 0, a = 0;
    for (let sy = 0; sy < samples; sy++) for (let sx = 0; sx < samples; sx++) {
      const u = cx + ((px + (sx + 0.5) / samples) / size - 0.5) * span2;
      const v = cy + (0.5 - (py + (sy + 0.5) / samples) / size) * span2;
      const o = add(add(mul(right, u), mul(up, v)), mul(toEye, 30));
      const h = nearest(scene, o, view);
      if (!h) continue;
      const c = shade(scene, o, view, h, 0, hash(px, py, sx + 2 * sy) * 5);
      const k = 0.62;
      r += film(c[0] * k); g += film(c[1] * k); b += film(c[2] * k); a++;
    }
    if (!a) continue;
    alpha[i] = a / (samples * samples);
    // Stronger colour than the light alone gives, as vanilla icons are drawn.
    const out = [r / a, g / a, b / a].map((c) => c ** (1 / 2.2));
    const grey = 0.3 * out[0] + 0.59 * out[1] + 0.11 * out[2];
    for (let c = 0; c < 3; c++) {
      color[i * 3 + c] = clamp(grey + 1.22 * (out[c] - grey));
      bright[i * 3 + c] = alpha[i] * Math.max(0, color[i * 3 + c] - 0.72) / 0.28;
    }
  }

  // The contour: the picture darkens just inside its outline, and a thin dark line runs outside it.
  const px64 = size / 64;
  const inner = blur(alpha, size, 0.75 * px64), outer = blur(alpha, size, 0.45 * px64);
  // The shadow: the outline again, soft, lower and to the east.
  const soft = blur(alpha, size, 1.9 * px64);
  const dx = Math.round(1.1 * px64), dy = Math.round(2.6 * px64);
  // The glow of what is lit, spread a little past the item's edge.
  const halo = [0, 1, 2].map((c) => blur(Float32Array.from(alpha, (_, i) => bright[i * 3 + c]), size, 1.6 * px64));

  const data = new Uint8ClampedArray(size * size * 4);
  for (let py = 0; py < size; py++) for (let px = 0; px < size; px++) {
    const i = py * size + px, a = alpha[i];
    const edge = a > 0 ? clamp((1 - inner[i]) * 1.7 - 0.12) : 0;
    const rgb = [0, 1, 2].map((c) => color[i * 3 + c] * (1 - 0.6 * edge));
    const sx = px - dx, sy = py - dy;
    const shadow = sx >= 0 && sy >= 0 ? 0.62 * soft[sy * size + sx] : 0;
    const line = clamp(outer[i] * 2.4) * 0.62;
    const under = Math.max(shadow, line);
    const glow = [0, 1, 2].map((c) => halo[c][i] * 0.4);
    const glowA = clamp(Math.max(...glow) * 1.2);
    // Item over glow over shadow.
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

// ---------------------------------------------------------------------------------------------
// Etched patterns: light along line segments and round pads on a crystal's middle plane.
function etching(lines, pads, width, color, spread) {
  return (x, y) => {
    let near = Infinity;
    for (const [ax, ay, bx, by] of lines) {
      const vx = bx - ax, vy = by - ay;
      const t = clamp(((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy));
      near = Math.min(near, Math.hypot(x - ax - vx * t, y - ay - vy * t));
    }
    for (const [cx, cy, r] of pads) near = Math.min(near, Math.hypot(x - cx, y - cy) - r + width);
    return mul(color, smooth(width, width * 0.45, near) + spread * smooth(width * 3.2, width, near));
  };
}
/** Joins points into line segments. */
const path = (...points) => points.slice(1).map((p, k) => [...points[k], ...p]);

// ---------------------------------------------------------------------------------------------
// The crystal.
const CYAN = 0x2fd2ff, AMBER = 0xff9238;

/**
 * One flat blade of cyan crystal, lying on a diagonal, its end in a velarium ferrule with gold
 * contacts and an amber lens. Circuit lines are etched inside it and lit.
 */
function blade() {
  const R = basis([Math.cos(56 * RAD), 0.1, -Math.sin(56 * RAD)], [-0.12, 1, 0.42]);
  const at = (x, y, z) => rot(R, [x, y, z]);
  const lines = [
    ...path([-0.24, 0.14], [-0.24, 0.42], [-0.12, 0.54], [-0.12, 0.82]),
    ...path([0.0, 0.14], [0.0, 0.34], [0.07, 0.41], [0.07, 1.26]),
    ...path([0.24, 0.14], [0.24, 0.62]),
    ...path([0.07, 0.92], [-0.1, 1.09], [-0.1, 1.24]),
    ...path([0.07, 0.72], [0.22, 0.87], [0.22, 1.06])
  ];
  const pads = [[-0.12, 0.85, 0.06], [0.07, 1.31, 0.065], [0.24, 0.65, 0.06], [-0.1, 1.27, 0.055], [0.22, 1.09, 0.055]];
  const body = crystal(0x35c8f4, {
    density: 5, haze: 0.14,
    etch: etching(lines, pads, 0.033, mul(hex(0xdffaff), 4.6), 0.06),
    glow: (q) => mul(hex(0x6fe4ff), 1.3 * Math.exp(-Math.max(0, q[1]) * 3))
  });
  const blade = prism(bar(0.41, 0.095, 0.055), 0.02, 1.34, { taper: 0.94, tip: 0.44, apex: [0.1, 0], cut: 0.9 });
  const up = basis(rot(R, [0, 0, 1]), rot(R, [0, 1, 0]));
  const parts = [
    part(blade, body, { R, bevel: 0.024 }),
    part(box(0.48, 0.23, 0.16), VELARIUM(), { R, at: at(0, -0.19, 0), bevel: 0.04 }),
    part(box(0.51, 0.05, 0.19), CAST_IRON(), { R, at: at(0, 0.0, 0), bevel: 0.025 }),
    part(box(0.51, 0.04, 0.19), CAST_IRON(), { R, at: at(0, -0.38, 0), bevel: 0.025 }),
    part(cylinder(0.085, -0.02, 0.035, 1, 14), lamp(AMBER), { R: up, at: at(0.25, -0.19, 0.16), bevel: 0 }),
    part(cylinder(0.05, -0.02, 0.03, 1, 12), STEEL(), { R: up, at: at(-0.27, -0.19, 0.16), bevel: 0.012 }),
    part(cylinder(0.05, -0.02, 0.03, 1, 12), STEEL(), { R: up, at: at(-0.05, -0.19, 0.16), bevel: 0.012 })
  ];
  for (let k = 0; k < 4; k++) parts.push(part(box(0.065, 0.09, 0.05), GOLD(), { R, at: at(-0.3 + k * 0.2, -0.5, 0), bevel: 0.018 }));
  return {
    parts, elevation: 42,
    lamps: [{ at: at(0, 0.25, 0.1), color: hex(CYAN), power: 1.6, reach: 0.3 }, { at: at(0.2, -0.2, 0.3), color: hex(AMBER), power: 1.2, reach: 0.12 }]
  };
}

/** Paints the icon as a square of `size` pixels: RGBA bytes (straight alpha). */
export function paintCrystal(size = 512, samples = 2) {
  return paint(blade(), size, samples);
}

/** The icon model: the painted picture on a plane that faces a level camera. */
export function crystalIcon({ references, exportPath }) {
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
      const { data } = paintCrystal(SIZE);
      canvas.getContext("2d").putImageData(new ImageData(data, SIZE, SIZE), 0, 0);
      const texture = new THREE.CanvasTexture(canvas);
      // Painted values are display colours.
      texture.colorSpace = THREE.SRGBColorSpace;
      root.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2),
        new THREE.MeshBasicMaterial({ map: texture, transparent: true, toneMapped: false })));
      return root;
    }
  };
}
