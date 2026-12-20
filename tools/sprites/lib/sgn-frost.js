// Frost for Stargate Network's frozen gate (Aquilo, unheated), after vanilla's frozen machines: snow
// lies on what faces the sky, hangs from the upper edges as a crust with icicles, drifts against the
// walls, and leaves the dark machinery showing on the sides. Stargate keeps lib/frost.js; this module
// is used by models/sgn-gate.js, through models/stargate.js buildGate({frost}), and by Stargate
// Network's construction site and assembly stages (models/sgn-site.js, sgn-stage1.js to
// sgn-stage5.js), through sgnStage() at the end of this file.
//
// The snow needs to know where the building is, which a material's shader cannot see. sgnFrost()
// therefore draws the model from straight above into one map (frostMap) before anything is rendered:
// - red and green: the height of the highest surface over each point, 16 bits. A surface at that
//   height is under open sky. A wall reads the height just behind itself, which is its own upper
//   edge, so the crust hangs a measured distance down from that edge.
// - blue: how close a taller part stands, more in its lee, for the drifts.
// The map is drawn on the CPU, so it is the same on every machine, and it goes to Blender as an
// ordinary texture. blender.py rebuilds the shader below node for node from the same numbers
// (PARAMS), which blender.js reads off the shader hook.
import * as THREE from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";
import { random } from "./textures.js";
import { LEAN, RING, RING_DEPTH, RING_Z } from "./stargate-parts.js";

// The map covers SPAN tiles square about the centre, MAP texels a side (128 a tile, the scale the
// sheets are rendered at), and heights from BASE up over RANGE tiles.
const SPAN = 16;
const MAP = 2048;
const BASE = -4;
const RANGE = 16;
// Drifts: worked out on a coarser grid, COARSE texels a cell, against parts within REACH tiles.
const COARSE = 8;
const REACH = 1.0;
// The wind blows along this direction (x, z): from the west and a little north, as the sun shines.
const WIND = [0.94, 0.34];

// Two fixed rotations for the noise, whose lattice is square: turned out of line with the building,
// and each octave differently, it never lines up with the floor's pavers or with itself.
const rotation = (x, y, z, angle) => new THREE.Matrix3().setFromMatrix4(new THREE.Matrix4().makeRotationAxis(new THREE.Vector3(x, y, z).normalize(), angle)).elements;
const FA = rotation(1, 0.6, 0.3, 0.7);
const FB = rotation(-0.4, 1, 0.8, 1.9);

// Every number of the shader, shared with blender.py. `floor` is the deck and what lies flat on it;
// `machine` is everything that stands.
const SHARED = {
  span: SPAN, base: BASE, range: RANGE, wind: WIND, FA, FB,
  // A wall looks this far behind itself for its upper edge.
  inset: 0.03,
  // Snow lies on faces whose normal points this far up.
  up: [0.25, 0.8],
  // The crust reaches `crust` down every wall, and icicles up to `icicle` more.
  crust: 0.05, icicle: 0.5,
  // Albedo: bare parts are greyed by `chill`; thin ice, deep snow, and rime.
  chill: 0.3, ice: [0.28, 0.38, 0.5], snow: [0.52, 0.58, 0.64], rimeColor: [0.42, 0.5, 0.6],
  roughness: 0.75
};
const PARAMS = {
  // level: the noise value snow starts at under open sky (lower is more snow). bare: the same for a
  // face that takes none. drift: what a nearby wall adds. shelter: what a roof takes away.
  // edge: the softness of the snow's edge. rime: a thin frost over the bare parts, everywhere and in
  // patches. thick: the snow's height in tiles, for its shading. cold: the tint of the bare parts.
  // field: the noise's make-up. The machinery's is fine detail and broad shapes. The floor's is two
  // sizes of streak (`streak`, cells a tile) drawn out along the wind (`stretch`: along, across), and
  // the fine detail.
  machine: { ...SHARED, field: [0.35, 0.65], level: 0.35, bare: 0.95, drift: 0.3, shelter: 0.7, edge: 0.03, rime: [0.05, 0.15], thick: 0.06, cold: [0.78, 0.86, 0.98] },
  floor: { ...SHARED, field: [0.6, 0.25, 0.15], streak: [0.8, 1.9], stretch: [0.5, 1.2], level: 0.56, drift: 0.6, shelter: 0.25, edge: 0.04, rime: [0.22, 0.08], thick: 0.07, cold: [0.68, 0.76, 0.88] }
};

const f = (x) => Number(x).toFixed(5);
const vec = (a) => `vec${a.length}(${a.map(f).join(", ")})`;

const COMMON = /* glsl */ `
uniform sampler2D frostMap;
varying vec3 vFrostP;
varying vec3 vFrostN;
float frostCover;
float frostBump;
// Gradient noise, as Blender's Noise Texture is (blender.py uses that node): no lattice of flat
// cells, so an edge cut out of it is never stepped. Spread to about 0 to 1.
vec3 frostGradient(vec3 i) {
  vec3 h = fract(sin(vec3(dot(i, vec3(127.1, 311.7, 74.7)), dot(i, vec3(269.5, 183.3, 246.1)), dot(i, vec3(113.5, 271.9, 124.6)))) * 43758.5453) * 2.0 - 1.0;
  return h * (1.41421 / max(length(h), 1e-4));
}
float frostCorner(vec3 i, vec3 f, vec3 o) { return dot(frostGradient(i + o), f - o); }
float frostNoise(vec3 p) {
  vec3 i = floor(p), f = fract(p);
  vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  float n = mix(
    mix(mix(frostCorner(i, f, vec3(0, 0, 0)), frostCorner(i, f, vec3(1, 0, 0)), u.x), mix(frostCorner(i, f, vec3(0, 1, 0)), frostCorner(i, f, vec3(1, 1, 0)), u.x), u.y),
    mix(mix(frostCorner(i, f, vec3(0, 0, 1)), frostCorner(i, f, vec3(1, 0, 1)), u.x), mix(frostCorner(i, f, vec3(0, 1, 1)), frostCorner(i, f, vec3(1, 1, 1)), u.x), u.y),
    u.z);
  return clamp(0.5 + 0.982 * n, 0.0, 1.0);
}
`;

/** The fragment code that frosts diffuseColor, for `kind` ("floor" or "machine"). */
function frostCode(kind) {
  const c = PARAMS[kind];
  // The snow's depth: positive where it lies. The floor's is drawn out along the wind into streaks;
  // the machinery's is a cap, fuller the more a face looks up.
  const depth = kind === "floor" ? /* glsl */ `
    vec2 w = vec2(dot(p.xz, ${vec(c.wind)}), dot(p.xz, vec2(${f(-c.wind[1])}, ${f(c.wind[0])})));
    w += vec2(1.0, 0.5) * (vec2(frostNoise(pa * 0.6), frostNoise(pb * 0.8)) - 0.5);
    vec3 pw = vec3(w.x * ${f(c.stretch[0])}, p.y, w.y * ${f(c.stretch[1])});
    float field = ${f(c.field[0])} * frostNoise(pw * ${f(c.streak[0])}) + ${f(c.field[1])} * frostNoise(pw * ${f(c.streak[1])} + 7.0) + ${f(c.field[2])} * fine;
    float depth = field + ${f(c.drift)} * m.b - ${f(c.shelter)} * (1.0 - open) - ${f(c.level)};
    float snow = up * smoothstep(0.0, ${f(c.edge)}, depth);` : /* glsl */ `
    float field = ${f(c.field[0])} * fine + ${f(c.field[1])} * broad;
    float lie = clamp(up * (1.0 - ${f(c.shelter)} * (1.0 - open)) + ${f(c.drift)} * m.b * up, 0.0, 1.0);
    float depth = field - mix(${f(c.bare)}, ${f(c.level)}, lie);
    float snow = smoothstep(0.0, ${f(c.edge)}, depth);`;
  return /* glsl */ `
  {
    vec3 n = normalize(vFrostN);
    vec3 p = vFrostP;
    vec3 pa = mat3(${FA.map(f).join(", ")}) * p, pb = mat3(${FB.map(f).join(", ")}) * p;
    float fine = 0.5 * frostNoise(pa * 3.0) + 0.3 * frostNoise(pb * 8.0) + 0.2 * frostNoise(pa * 22.0);
    float broad = 0.6 * frostNoise(pb * 0.9) + 0.4 * frostNoise(pa * 2.6);
    float grain = frostNoise(pb * 40.0);
    // The map, read a little behind a wall and in place on a level face.
    vec2 q = p.xz - n.xz * ${f(c.inset)};
    vec4 m = texture2D(frostMap, vec2(q.x / ${f(c.span)} + 0.5, 0.5 - q.y / ${f(c.span)}));
    float below = ${f(c.base)} + (m.r * 65280.0 + m.g * 255.0) / 65535.0 * ${f(c.range)} - p.y;
    float up = smoothstep(${f(c.up[0])}, ${f(c.up[1])}, n.y);
    float side = 1.0 - smoothstep(0.15, 0.5, abs(n.y));
    float open = 1.0 - smoothstep(0.08, 0.3, below);
    ${depth}
    // The crust: down a wall from its upper edge, as far as a noise that only changes along the
    // wall, so it hangs in icicles.
    vec3 ph = vec3(p.x, 0.0, p.z);
    float s1 = frostNoise(mat3(${FA.map(f).join(", ")}) * ph * 7.0), s2 = frostNoise(mat3(${FB.map(f).join(", ")}) * ph * 19.0);
    float reach = ${f(c.crust)} + ${f(c.icicle)} * s1 * s1 * s1 + 0.08 * s2;
    float drape = side * step(-0.03, below) * clamp((reach - below) / (0.3 * reach), 0.0, 1.0);
    float cover = max(snow, drape);
    float deep = snow * smoothstep(0.0, 0.15, depth);
    float rime = (1.0 - cover) * (${f(c.rime[0])} + ${f(c.rime[1])} * smoothstep(0.45, 0.75, 0.65 * frostNoise(pb * 2.2) + 0.35 * frostNoise(pa * 7.0)));
    float lum = dot(diffuseColor.rgb, vec3(0.3, 0.55, 0.15));
    vec3 cold = mix(diffuseColor.rgb, vec3(lum), ${f(c.chill)}) * ${vec(c.cold)};
    vec3 ice = mix(${vec(c.ice)}, ${vec(c.snow)}, deep) * (0.94 + 0.12 * grain);
    diffuseColor.rgb = mix(mix(cold, ${vec(c.rimeColor)}, rime), ice, cover);
    frostCover = max(cover, rime);
    frostBump = ${f(c.thick)} * cover * (0.55 + 0.45 * deep + 0.04 * grain);
  }`;
}

/** The frosted twin of `source` for `kind`, made once and kept. */
function twin(cache, source, kind, map) {
  let byKind = cache.get(source);
  if (!byKind) cache.set(source, byKind = {});
  if (byKind[kind]) return byKind[kind];
  const material = source.clone();
  material.userData = { ...source.userData };
  if ("emissive" in material) material.emissive = new THREE.Color(0);
  const c = PARAMS[kind];
  const code = frostCode(kind);
  material.onBeforeCompile = (shader) => {
    shader.uniforms.frostMap = { value: map };
    shader.vertexShader = shader.vertexShader
      .replace("#include <common>", "#include <common>\nvarying vec3 vFrostP;\nvarying vec3 vFrostN;")
      .replace("#include <project_vertex>", `#include <project_vertex>
        vFrostP = (modelMatrix * vec4(transformed, 1.0)).xyz;
        vFrostN = normalize(mat3(modelMatrix) * objectNormal);`);
    shader.fragmentShader = shader.fragmentShader
      .replace("#include <common>", "#include <common>\n" + COMMON)
      .replace("#include <color_fragment>", "#include <color_fragment>\n" + code)
      .replace("#include <roughnessmap_fragment>", `#include <roughnessmap_fragment>\nroughnessFactor = mix(roughnessFactor, ${f(c.roughness)}, frostCover);`)
      .replace("#include <metalnessmap_fragment>", "#include <metalnessmap_fragment>\nmetalnessFactor = mix(metalnessFactor, 0.0, frostCover);")
      // The snow's thickness tilts the normal as a bump map would (bumpmap_pars_fragment).
      .replace("#include <normal_fragment_maps>", `#include <normal_fragment_maps>
        {
          vec3 sx = dFdx(-vViewPosition), sy = dFdy(-vViewPosition);
          vec3 r1 = cross(sy, normal), r2 = cross(normal, sx);
          float det = dot(sx, r1) * faceDirection;
          normal = normalize(abs(det) * normal - sign(det) * (dFdx(frostBump) * r1 + dFdy(frostBump) * r2));
        }`)
      .replace("#include <emissivemap_fragment>", "#include <emissivemap_fragment>\ntotalEmissiveRadiance = vec3(0.0);");
  };
  // Read by blender.js. models/stargate.js copies the hook onto the clones it tags, so this goes with it.
  material.onBeforeCompile.sgnFrost = { kind, map, params: c };
  material.customProgramCacheKey = () => `bte-sgn-frost-${kind}`;
  return byKind[kind] = material;
}

// What the bare track's marker studs still show of their light: the frozen gate's lamps are dark, and
// the studs show only a trace of their cyan.
const SCRAPED_LIGHT = 0.3;

/**
 * The twin of `source` for a part of the station track, which takes no frost (sgnFrost()): the bare
 * material, its light turned down. It has no shader hook,
 * so Blender takes it as an ordinary material.
 */
function scrapedTwin(cache, source) {
  let byKind = cache.get(source);
  if (!byKind) cache.set(source, byKind = {});
  if (byKind.scraped) return byKind.scraped;
  const material = source.clone();
  material.userData = { ...source.userData };
  if ("emissiveIntensity" in material) material.emissiveIntensity *= SCRAPED_LIGHT;
  return byKind.scraped = material;
}

// Parts left out of the map: the veil, and the station layouts' track and arrows, which only some
// pictures show.
const mapped = (mesh) => !mesh.material.transparent && mesh.userData.track === undefined && mesh.userData.chevrons === undefined;

/** The height of the highest mapped surface over each texel, row 0 the north edge. */
function heights(root) {
  const height = new Float32Array(MAP * MAP).fill(BASE);
  const v = [new THREE.Vector3(), new THREE.Vector3(), new THREE.Vector3()];
  root.updateMatrixWorld(true);
  root.traverse((mesh) => {
    if (!mesh.isMesh || !mapped(mesh)) return;
    const position = mesh.geometry.attributes.position, index = mesh.geometry.index;
    const count = index ? index.count : position.count;
    for (let i = 0; i < count; i += 3) {
      for (let k = 0; k < 3; k++) v[k].fromBufferAttribute(position, index ? index.getX(i + k) : i + k).applyMatrix4(mesh.matrixWorld);
      // Texel centres as integers: x east along a row, z south down the rows.
      const [ax, az, bx, bz, cx, cz] = v.flatMap((p) => [(p.x / SPAN + 0.5) * MAP - 0.5, (p.z / SPAN + 0.5) * MAP - 0.5]);
      const area = (bx - ax) * (cz - az) - (bz - az) * (cx - ax);
      if (Math.abs(area) < 1e-9) continue;
      const x0 = Math.max(0, Math.ceil(Math.min(ax, bx, cx))), x1 = Math.min(MAP - 1, Math.floor(Math.max(ax, bx, cx)));
      const z0 = Math.max(0, Math.ceil(Math.min(az, bz, cz))), z1 = Math.min(MAP - 1, Math.floor(Math.max(az, bz, cz)));
      for (let z = z0; z <= z1; z++) {
        for (let x = x0; x <= x1; x++) {
          const wa = ((bx - x) * (cz - z) - (bz - z) * (cx - x)) / area;
          const wb = ((cx - x) * (az - z) - (cz - z) * (ax - x)) / area;
          const wc = 1 - wa - wb;
          if (wa < -1e-6 || wb < -1e-6 || wc < -1e-6) continue;
          const y = wa * v[0].y + wb * v[1].y + wc * v[2].y;
          if (y > height[z * MAP + x]) height[z * MAP + x] = y;
        }
      }
    }
  });
  return height;
}

/**
 * How close a taller part stands to each coarse cell, 0 to 1: full against a wall, fading over REACH
 * tiles, and less on the side the wind strikes than in the lee. One light blur rounds the cells off.
 */
function drifts(height) {
  const n = MAP / COARSE;
  const top = new Float32Array(n * n).fill(BASE);
  for (let z = 0; z < MAP; z++) for (let x = 0; x < MAP; x++) {
    const i = Math.floor(z / COARSE) * n + Math.floor(x / COARSE);
    if (height[z * MAP + x] > top[i]) top[i] = height[z * MAP + x];
  }
  const cells = Math.ceil(REACH * MAP / COARSE / SPAN);
  const kernel = [];
  for (let dz = -cells; dz <= cells; dz++) for (let dx = -cells; dx <= cells; dx++) {
    const d = Math.hypot(dx, dz) / cells;
    if (d === 0 || d >= 1) continue;
    // The part lies at (dx, dz) from the cell. Upwind of the cell, the cell is in its lee.
    const lee = -(dx * WIND[0] + dz * WIND[1]) / Math.hypot(dx, dz);
    kernel.push([dx, dz, (1 - d) ** 1.5 * (0.7 + 0.3 * lee)]);
  }
  const near = new Float32Array(n * n);
  for (let z = 0; z < n; z++) for (let x = 0; x < n; x++) {
    let most = 0;
    for (const [dx, dz, weight] of kernel) {
      const u = x + dx, w = z + dz;
      if (weight <= most || u < 0 || w < 0 || u >= n || w >= n) continue;
      // A part counts from 0.15 tiles taller, fully from 0.75.
      const taller = Math.min(1, (top[w * n + u] - top[z * n + x] - 0.15) / 0.6);
      if (taller * weight > most) most = taller * weight;
    }
    near[z * n + x] = most;
  }
  const blurred = new Float32Array(n * n);
  for (let z = 0; z < n; z++) for (let x = 0; x < n; x++) {
    let sum = 0, count = 0;
    for (let dz = -1; dz <= 1; dz++) for (let dx = -1; dx <= 1; dx++) {
      const u = x + dx, w = z + dz;
      if (u < 0 || w < 0 || u >= n || w >= n) continue;
      sum += near[w * n + u];
      count++;
    }
    blurred[z * n + x] = sum / count;
  }
  return blurred;
}

/** The map as a texture: height in red (high byte) and green (low), drift in blue. */
function frostMap(root) {
  const height = heights(root);
  const drift = drifts(height);
  const n = MAP / COARSE;
  const image = new ImageData(MAP, MAP);
  for (let z = 0; z < MAP; z++) for (let x = 0; x < MAP; x++) {
    const i = z * MAP + x;
    const packed = Math.round(Math.min(1, Math.max(0, (height[i] - BASE) / RANGE)) * 65535);
    // The coarse drift, smoothed between its cells' centres.
    const gx = Math.min(n - 1, Math.max(0, (x + 0.5) / COARSE - 0.5)), gz = Math.min(n - 1, Math.max(0, (z + 0.5) / COARSE - 0.5));
    const x0 = Math.floor(gx), z0 = Math.floor(gz), x1 = Math.min(n - 1, x0 + 1), z1 = Math.min(n - 1, z0 + 1);
    const fx = gx - x0, fz = gz - z0;
    const d = (drift[z0 * n + x0] * (1 - fx) + drift[z0 * n + x1] * fx) * (1 - fz) + (drift[z1 * n + x0] * (1 - fx) + drift[z1 * n + x1] * fx) * fz;
    image.data.set([packed >> 8, packed & 255, Math.round(d * 255), 255], i * 4);
  }
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = MAP;
  canvas.getContext("2d").putImageData(image, 0, 0);
  const texture = new THREE.CanvasTexture(canvas);
  // The two height bytes must not be blended, so no filtering: a texel is a pixel of the render.
  texture.magFilter = texture.minFilter = THREE.NearestFilter;
  texture.generateMipmaps = false;
  return texture;
}

/**
 * Icicles under the ring's upper arch, at its front and back edges, where meltwater would run to:
 * real geometry, since they hang in the open. Longest at the crown, none where the arch turns steep.
 * Leaned like the rest of the model (lib/stargate-parts.js lean()). `arcs` lists the parts of the
 * ring that stand, as lib/stargate-parts.js STATES does ([from, to] in degrees, counter-clockwise from
 * east): a gate under assembly hangs only the icicles of the arch it has, and each of those is the
 * finished gate's, since every one is drawn from the same random sequence whether it is kept or not.
 * Null when none is kept.
 */
function icicles(arcs = [[0, 360]]) {
  const stands = (degrees) => arcs.some(([from, to]) => [0, 360].some((turn) => degrees + turn >= from && degrees + turn <= to));
  const rnd = random(4127);
  const cones = [];
  for (const [z, share] of [[RING_Z + RING_DEPTH * 0.42, 1], [RING_Z - RING_DEPTH * 0.42, 0.6], [RING_Z + RING_DEPTH * 0.1, 0.35]]) {
    for (let degrees = 38; degrees <= 142; degrees += 0.9 + rnd() * 1.6) {
      const crown = Math.sin(degrees * Math.PI / 180) ** 3;
      if (rnd() > share * (0.35 + 0.65 * crown)) continue;
      const a = degrees * Math.PI / 180;
      const length = (0.1 + 0.75 * rnd() ** 2.2) * crown;
      const radius = 0.022 + 0.03 * rnd() + 0.03 * length;
      const cone = new THREE.ConeGeometry(radius, length, 6, 1, true);
      // Tip down, its root a little inside the collar.
      cone.rotateX(Math.PI);
      cone.translate(Math.cos(a) * (RING.inner - 0.02), RING.cy + Math.sin(a) * (RING.inner - 0.02) - length / 2 + 0.03, z + (rnd() - 0.5) * 0.08);
      const position = cone.attributes.position;
      for (let i = 0; i < position.count; i++) position.setX(i, position.getX(i) * (1 - LEAN * Math.max(0, position.getY(i))));
      if (stands(degrees)) cones.push(cone);
    }
  }
  if (!cones.length) return null;
  const mesh = new THREE.Mesh(mergeGeometries(cones), new THREE.MeshStandardMaterial({ color: new THREE.Color(...SHARED.ice).multiplyScalar(1.25), roughness: 0.3, metalness: 0 }));
  mesh.userData.frozenOnly = true;
  return mesh;
}

/**
 * Prepares `root` (the finished gate, before any picture is rendered) for its frozen pictures: maps
 * it, hangs the icicles (`userData.frozenOnly`, which models/stargate.js shows in the frozen
 * pictures alone), and returns the function that frosts a mesh's material. `arch` is for a gate
 * under assembly: the arcs of the ring that stand (icicles()).
 *
 * The station track (`userData.track`) takes no frost at all, as vanilla rails never freeze and a
 * frozen gate still receives trains; only its marker studs' light is turned down with the gate's
 * other lamps (the user's choice, after rail heads alone left bare looked odd beside vanilla rails).
 */
export function sgnFrost(root, { arch } = {}) {
  const map = frostMap(root);
  const hanging = icicles(arch);
  if (hanging) root.add(hanging);
  const cache = new Map();
  const bounds = new THREE.Box3();
  return (material, mesh) => {
    if (mesh.userData.frozenOnly) return material;
    if (mesh.userData.track !== undefined) return scrapedTwin(cache, material);
    // The deck, the track, and the plates lying on them take the floor's drifts.
    mesh.userData.frostKind ??= mesh.userData.floor || mesh.userData.track !== undefined || bounds.setFromObject(mesh).max.y < 0.3 ? "floor" : "machine";
    return twin(cache, material, mesh.userData.frostKind, map);
  };
}

// The construction site and the assembly stages (models/sgn-site.js, sgn-stage1.js to sgn-stage5.js)
// have one extra layer, `frozen`: the whole building frosted as the finished gate is, which the game
// shows in place of the main picture while the site is unheated on Aquilo. Every other pass sees it
// as built, without the icicles.
export const SGN_FROZEN_LAYER = { name: "frozen", tag: "frozen", variant: "frozen", frames: 1 };

/** Prepares a built site or stage for its frozen picture; `arch` as for sgnFrost(). Returns `root`. */
export function sgnStage(root, arch) {
  root.userData.frost = sgnFrost(root, { arch });
  sgnStageVariant(root, null);
  return root;
}

/** setVariant for those models: "frozen" frosts every mesh and shows the icicles. */
export function sgnStageVariant(root, name) {
  const frozen = name === "frozen";
  root.traverse((mesh) => {
    if (!mesh.isMesh) return;
    const source = mesh.userData.unfrozen ??= mesh.material;
    if (mesh.userData.frozenOnly) {
      mesh.visible = frozen;
      source.userData.tag = SGN_FROZEN_LAYER.tag;
      return;
    }
    mesh.material = source;
    if (!frozen) return;
    const material = root.userData.frost(source, mesh);
    material.userData.tag = SGN_FROZEN_LAYER.tag;
    mesh.material = material;
  });
}
