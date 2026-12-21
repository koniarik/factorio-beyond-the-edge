// Draft item icons for Stargate Network's six gate components (stargate-network/PLAN.md, "Gate
// components"): the structural frame, ring casting, glyph tile, chevron, capacitor cell, and control
// module. Prototypes, 2026-12-21, for the user to judge.
//
// Each component is cut out of the finished gate's own model (lib/stargate-parts.js build(), with
// Stargate Network's turning track and its glyphs, lib/sgn-track.js), so it matches the part in the
// gate's sprites. The gate has no exposed steel framework, so the structural frame alone is built
// here, from the gate's own materials and the towers' battered profile.
//
// The pieces are drawn with WebGL into a picture of their own, then given the dark contour and the
// soft shadow down and to the right that vanilla icons have (as the ray-traced velarium icons,
// lib/sgn-velarium-tracer.js paint(), are), and shown on a plane that faces a level camera, so the
// icon renderer only frames and scales the picture.
import * as THREE from "three";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";
import { batteredBox, build, LEAN, materials, RING, RING_DEPTH, RING_Z, sector } from "./stargate-parts.js";
import { glyphMaps, TRACK, TRACK_AT_REST, trackGlyphs } from "./sgn-track.js";
import { beam, part } from "./geometry.js";
import { blur, clamp } from "./sgn-velarium-tracer.js";

const DEG = Math.PI / 180;
// The gate's ground level (lib/stargate-parts.js GROUND), where its banks and console stand.
const GROUND = 0.08;

// ---------------------------------------------------------------------------------------------
// The finished gate, built once a page.
// `fixed`: the ring without its turning track, the channel's core cast in place (Stargate's ring,
// lib/stargate-parts.js ring()), for the ring casting: the gate's casting alone is a rim and a collar
// with the track's channel empty between them, which read as two loose bars (seen in a draft).
const gates = {};
function finishedGate(fixed = false) {
  gates[fixed] ??= (async () => {
    if (fixed) return build({ state: "complete", sunk: true });
    const glyphs = trackGlyphs(await glyphMaps());
    return build({ state: "complete", sunk: true, track: TRACK_AT_REST, extras: (root) => glyphs(root) });
  })();
  return gates[fixed];
}

/**
 * A mesh's geometry in the gate's own space, without the lean (lib/stargate-parts.js lean()), which
 * moved every vertex towards x = 0 by LEAN per tile of height and baked the mesh's place into it.
 */
function unleaned(mesh) {
  const geometry = mesh.geometry.clone();
  const position = geometry.attributes.position;
  for (let i = 0; i < position.count; i++) {
    const y = position.getY(i);
    if (y > 0) position.setX(i, position.getX(i) / (1 - LEAN * y));
  }
  geometry.computeBoundingBox();
  return geometry;
}

/**
 * The gate's meshes for which `test(info)` holds, unleaned. `info`: the mesh, its unleaned geometry,
 * the centre and size of its bounds, its angle (degrees, anticlockwise from east, 0 to 360) and
 * distance from the ring's axis, and whether it belongs to the turning track.
 */
async function pick(test, fixed = false) {
  const root = await finishedGate(fixed);
  const track = new Set(root.userData.trackMeshes ?? []);
  const out = [];
  for (const mesh of root.children) {
    if (!mesh.isMesh) continue;
    const geometry = unleaned(mesh);
    const box = geometry.boundingBox;
    const center = box.getCenter(new THREE.Vector3()), size = box.getSize(new THREE.Vector3());
    const dx = center.x, dy = center.y - RING.cy;
    const info = { mesh, geometry, center, size, radius: Math.hypot(dx, dy), angle: ((Math.atan2(dy, dx) / DEG) % 360 + 360) % 360,
      inTrack: track.has(mesh), tube: mesh.geometry.type === "TubeGeometry" || geometry.type === "TubeGeometry" };
    if (test(info)) out.push(info);
  }
  if (!out.length) throw new Error("sgn-component-icons: nothing picked from the gate");
  return out;
}

/** A group of the picked meshes, each moved by `matrix` (gate space to the icon's space). */
function assemble(picked, matrix) {
  const group = new THREE.Group();
  for (const { mesh, geometry } of picked) {
    const g = geometry.clone().applyMatrix4(matrix);
    g.computeBoundingBox();
    const copy = new THREE.Mesh(g, mesh.material);
    copy.userData = { ...mesh.userData };
    group.add(copy);
  }
  return group;
}

/** The matrix that turns a piece of the ring at `angle` degrees to the top and puts it at the origin. */
function fromRing(angle, radius) {
  return new THREE.Matrix4().makeTranslation(0, -radius, 0)
    .multiply(new THREE.Matrix4().makeRotationZ((90 - angle) * DEG))
    .multiply(new THREE.Matrix4().makeTranslation(0, -RING.cy, -RING_Z));
}

const within = (angle, from, to) => ((angle - from) % 360 + 360) % 360 <= ((to - from) % 360 + 360) % 360;

// ---------------------------------------------------------------------------------------------
// The six components.

/** One of the ring's 36 castings of 10° (its steel rim and inner collar), from `a0` degrees. */
const castingAt = (a0, fixed = false) => pick((p) => !p.inTrack && !p.tube && p.radius > 4.4 && p.radius < 5.7
  && Math.abs(p.center.z - RING_Z) < 0.7 && Math.max(p.size.x, p.size.y) < 1.6 && within(p.angle, a0, a0 + 10), fixed);

/**
 * A ring casting: the one from 20° to 30°, between two chevrons (10° and 50°) and clear of the hose at
 * 35°, with its share of the cyan lamp circle along its inner edge. The gate draws that circle as one
 * piece round the whole ring (lib/stargate-parts.js ring(), `whole`), so it is laid again here over
 * the casting's arc alone, in the gate's own lamp material. Without it, the grey casting read as a
 * block of refined concrete beside the vanilla icon (seen in a draft).
 */
async function ringCasting() {
  const a0 = 20, a1 = 30;
  const group = assemble(await castingAt(a0, true), fromRing((a0 + a1) / 2, RING.mid));
  const lamp = (await finishedGate(true)).userData.lights;
  const inner = RING.inner + 0.02, width = 0.07;
  for (const face of [-1, 1]) {
    const lens = sector(inner, inner + width, (a0 + 0.4) * DEG, (a1 - 0.4) * DEG, 0.03, 8);
    const { position, uv } = lens.attributes;
    for (let i = 0; i < position.count; i++) uv.setXY(i, 0.5, (Math.hypot(position.getX(i), position.getY(i)) - inner) / width);
    lens.translate(0, RING.cy, RING_Z + face * (RING_DEPTH * 0.47 + 0.015));
    lens.applyMatrix4(fromRing((a0 + a1) / 2, RING.mid));
    group.add(new THREE.Mesh(lens, lamp));
  }
  return group;
}

/** A glyph icon's whole shape, outline and fill (stargate-network/graphics/glyphs/<name>.png), as an alpha map. */
async function shapeMap(name) {
  const image = await createImageBitmap(await (await fetch(`/stargate-network/graphics/glyphs/${name}.png`)).blob());
  const canvas = new OffscreenCanvas(image.width, image.height);
  const g = canvas.getContext("2d");
  g.drawImage(image, 0, 0);
  const pixels = g.getImageData(0, 0, image.width, image.height), d = pixels.data;
  for (let i = 0; i < d.length; i += 4) { d[i] = d[i + 1] = d[i + 2] = d[i + 3]; d[i + 3] = 255; }
  g.putImageData(pixels, 0, 0);
  return new THREE.CanvasTexture(canvas);
}

/** A glyph tile: one tile of the turning track, with the glyph engraved on its front plate. */
export const GLYPH_TILE = 3; // glyph-04
const GLYPH_HOT = 0xf1b797, GLYPH_SCALE = 1.45;
async function glyphTile() {
  const tile = 360 / TRACK.tiles;
  const rest = TRACK_AT_REST.angle / DEG;
  const start = rest + GLYPH_TILE * tile;
  // Its own rib stands at its start; the next tile's at its end.
  const picked = await pick((p) => p.inTrack && within(p.angle, start - 0.5, start + tile - 0.5));
  const group = assemble(picked, fromRing(start + tile / 2, (TRACK.r0 + TRACK.r1) / 2));
  // The glyph lit as on the hot gate (models/sgn-gate.js GLYPH_HOT): engraved dark, as on the cold
  // gate, it was lost on the tile's dark steel at 32 px (seen in a draft).
  // Larger than on the gate, and with its strokes widened (a lower alpha test), so it reads at 32 px,
  // inside the dark outline its signal icon has (the icon's whole shape, engraved as on the cold gate).
  const outline = await shapeMap(`glyph-${String(GLYPH_TILE + 1).padStart(2, "0")}`);
  for (const mesh of [...group.children]) {
    if (!mesh.userData.glyph) continue;
    const source = mesh.material;
    mesh.material = new THREE.MeshBasicMaterial({ color: GLYPH_HOT, alphaMap: source.alphaMap, alphaTest: 0.25, toneMapped: false });
    const c = mesh.geometry.boundingBox.getCenter(new THREE.Vector3());
    mesh.geometry.translate(-c.x, -c.y, -c.z).scale(GLYPH_SCALE, GLYPH_SCALE, 1).translate(c.x, c.y, c.z);
    const engraved = new THREE.Mesh(mesh.geometry.clone().translate(0, 0, -0.003),
      new THREE.MeshStandardMaterial({ color: 0x15130f, roughness: 0.9, alphaMap: outline, alphaTest: 0.5 }));
    group.add(engraved);
  }
  return group;
}

const LENS_GAIN = 2.2;
/** A chevron: the field lock at 130°, with its amber lens, turned upright. */
async function chevron() {
  const at = 130;
  // Not the ring's own castings under it: their materials are the ring's steel and core.
  const ring = new Set((await castingAt(20)).map((p) => p.mesh.material));
  const picked = await pick((p) => !p.inTrack && !p.tube && !ring.has(p.mesh.material) && p.radius > 4.2 && p.radius < 6.4
    && Math.abs(p.center.z - RING_Z) < 1 && Math.max(p.size.x, p.size.y) < 1.4 && within(p.angle, at - 4, at + 4));
  const group = assemble(picked, fromRing(at, RING.mid));
  // The lenses lit as when the chevron locks, brighter than the gate draws them: at 32 px the
  // gate's own glow read as a dull brown (seen in a draft).
  const lit = new Map();
  for (const mesh of group.children) {
    const m = mesh.material;
    if (!m.emissiveMap) continue;
    if (!lit.has(m)) lit.set(m, Object.assign(m.clone(), { emissiveIntensity: m.emissiveIntensity * LENS_GAIN }));
    mesh.material = lit.get(m);
  }
  return group;
}

/**
 * A capacitor cell: one can of the front east rack, its cyan band lit. The banks' taller cans (1.18
 * tiles against the rack's 0.88) read as a bottle at 32 px (seen in a draft).
 */
async function capacitorCell() {
  const x = 5.4 - 0.38, z = 5.0;
  const picked = await pick((p) => !p.tube && Math.hypot(p.center.x - x, p.center.z - z) < 0.2 && p.center.y > GROUND + 0.15
    && Math.max(p.size.x, p.size.z) < 0.8);
  const base = Math.min(...picked.map((p) => p.geometry.boundingBox.min.y));
  const top = Math.max(...picked.map((p) => p.geometry.boundingBox.max.y));
  return assemble(picked, new THREE.Matrix4().makeTranslation(-x, -(base + top) / 2, -z));
}

/** A control module: the gate's dialing computer, the desk with its two screens at the deck's front west corner. */
async function controlModule() {
  const x = -5.4, z = 5.95;
  const picked = await pick((p) => !p.tube && Math.abs(p.center.x - x) < 0.8 && Math.abs(p.center.z - z) < 0.7 && p.center.y > GROUND - 0.2
    && Math.max(p.size.x, p.size.z) < 1.8);
  const base = Math.min(...picked.map((p) => p.geometry.boundingBox.min.y));
  return assemble(picked, new THREE.Matrix4().makeTranslation(-x, -base - 0.9, -z));
}

/**
 * A structural frame: a section of steel framework, in the towers' battered shape (lib/stargate-parts.js
 * flanks(), batteredBox()), of the gate's riveted steel with dark cast iron gussets at its corners.
 */
async function structuralFrame() {
  const m = await materials();
  const group = new THREE.Group();
  const w0 = 1.0, w1 = 0.82, h = 1.1, t = 0.14;
  const corner = (sx, sz, top) => new THREE.Vector3(sx * (top ? w1 : w0) / 2, top ? h / 2 : -h / 2, sz * (top ? w1 : w0) / 2);
  const square = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
  for (const [sx, sz] of square) beam(group, corner(sx, sz, false), corner(sx, sz, true), t * 0.62, m.steel, 4);
  for (const top of [false, true]) {
    for (let k = 0; k < 4; k++) {
      const [ax, az] = square[k], [bx, bz] = square[(k + 1) % 4];
      beam(group, corner(ax, az, top), corner(bx, bz, top), t * 0.62, m.steel, 4);
    }
  }
  // One diagonal brace on each side face.
  for (let k = 0; k < 4; k++) {
    const [ax, az] = square[k], [bx, bz] = square[(k + 1) % 4];
    beam(group, corner(ax, az, false), corner(bx, bz, true), t * 0.42, m.plate, 4);
  }
  // Gusset plates at the corners.
  for (const [sx, sz] of square) for (const top of [false, true]) {
    const c = corner(sx, sz, top);
    part(group, batteredBox(0.24, 0.24, 0.22, 0.22, 0.1), m.castDark, [c.x, c.y + (top ? -0.02 : 0.02), c.z]);
  }
  return group;
}

const PIECES = { "structural-frame": structuralFrame, "ring-casting": ringCasting, "glyph-tile": glyphTile, chevron,
  "capacitor-cell": capacitorCell, "control-module": controlModule };

// ---------------------------------------------------------------------------------------------
// The picture.

/**
 * Draws `group` as an RGBA picture of `size` pixels (straight alpha, display values 0 to 1): seen
 * from `elevation` degrees after a turn of `yaw` degrees and a tilt of `tilt` degrees towards the
 * camera, under a key light from the upper left and towards the viewer, as vanilla icons are lit.
 */
function draw(group, { size = 512, elevation = 35, yaw = 0, tilt = 0, roll = 0, exposure = 1.3, key = 3.6, fill = 1.0, envLight = 1.1,
  fit = 0.94 } = {}) {
  const holder = new THREE.Group();
  holder.add(group);
  group.rotation.set(tilt * DEG, yaw * DEG, roll * DEG, "YXZ");
  const scene = new THREE.Scene();
  scene.add(holder);
  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setPixelRatio(1);
  renderer.setSize(size, size, false);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = exposure;
  scene.environment = new THREE.PMREMGenerator(renderer).fromScene(new RoomEnvironment(), 0.04).texture;
  scene.environmentIntensity = envLight;
  scene.add(new THREE.HemisphereLight(0xdfe8ff, 0x3a3630, 0.9));
  // The tracer's key (lib/sgn-velarium-tracer.js KEY), with the camera looking along -z.
  const sun = new THREE.DirectionalLight(0xfff0d8, key);
  sun.position.set(-0.5, 0.74, 0.46).multiplyScalar(20);
  sun.castShadow = true;
  Object.assign(sun.shadow.camera, { left: -3, right: 3, top: 3, bottom: -3, near: 1, far: 60 });
  sun.shadow.mapSize.set(2048, 2048);
  sun.shadow.bias = -0.0004;
  sun.shadow.normalBias = 0.01;
  const rim = new THREE.DirectionalLight(0xcfe6ff, fill);
  rim.position.set(0.8, 0.3, -0.5).multiplyScalar(20);
  scene.add(sun, rim);
  holder.traverse((o) => { if (o.isMesh) { o.castShadow = !o.material.transparent; o.receiveShadow = true; } });

  // Fit a square frustum round the piece's vertices, with room below and to the right for its shadow.
  const e = elevation * DEG;
  const camera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0.1, 100);
  camera.position.set(0, 30 * Math.sin(e), 30 * Math.cos(e));
  camera.lookAt(0, 0, 0);
  camera.updateMatrixWorld();
  holder.updateMatrixWorld(true);
  let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
  const p = new THREE.Vector3();
  holder.traverse((o) => {
    if (!o.isMesh) return;
    const position = o.geometry.attributes.position;
    for (let i = 0; i < position.count; i++) {
      p.fromBufferAttribute(position, i).applyMatrix4(o.matrixWorld).applyMatrix4(camera.matrixWorldInverse);
      x0 = Math.min(x0, p.x); x1 = Math.max(x1, p.x); y0 = Math.min(y0, p.y); y1 = Math.max(y1, p.y);
    }
  });
  const half = Math.max(x1 - x0, y1 - y0) / 2 / fit;
  const cx = (x0 + x1) / 2 + half * 0.03, cy = (y0 + y1) / 2 - half * 0.06;
  Object.assign(camera, { left: cx - half, right: cx + half, top: cy + half, bottom: cy - half });
  camera.updateProjectionMatrix();

  const read = (color) => {
    renderer.setClearColor(color, 1);
    renderer.render(scene, camera);
    const c = document.createElement("canvas");
    c.width = c.height = size;
    const ctx = c.getContext("2d", { willReadFrequently: true });
    ctx.drawImage(renderer.domElement, 0, 0);
    return ctx.getImageData(0, 0, size, size).data;
  };
  const black = read(0x000000), white = read(0xffffff);
  renderer.dispose();
  const color = new Float32Array(size * size * 3), alpha = new Float32Array(size * size);
  for (let i = 0; i < size * size; i++) {
    const d = white[i * 4] - black[i * 4] + white[i * 4 + 1] - black[i * 4 + 1] + white[i * 4 + 2] - black[i * 4 + 2];
    const a = clamp(1 - d / 765);
    alpha[i] = a < 1 / 255 ? 0 : a;
    if (!alpha[i]) continue;
    for (let k = 0; k < 3; k++) color[i * 3 + k] = clamp(black[i * 4 + k] / 255 / a);
  }
  return { color, alpha };
}

/**
 * The vanilla finish (as lib/sgn-velarium-tracer.js paint() gives it): the piece's edge darkened
 * inside its outline, a thin dark line round it, and a soft shadow down and to the right.
 */
function finish({ color, alpha }, size, { contour = 0.55, saturation = 1.15, contrast = 1.14 } = {}) {
  const px64 = size / 64;
  const inner = blur(alpha, size, 0.75 * px64), outer = blur(alpha, size, 0.45 * px64), soft = blur(alpha, size, 1.9 * px64);
  const dx = Math.round(1.1 * px64), dy = Math.round(2.6 * px64);
  const data = new Uint8ClampedArray(size * size * 4);
  for (let py = 0; py < size; py++) for (let px = 0; px < size; px++) {
    const i = py * size + px, a = alpha[i];
    const edge = a > 0 ? clamp((1 - inner[i]) * 1.7 - 0.12) : 0;
    let rgb = [0, 1, 2].map((c) => color[i * 3 + c]);
    const grey = 0.3 * rgb[0] + 0.59 * rgb[1] + 0.11 * rgb[2];
    rgb = rgb.map((c) => clamp((grey + saturation * (c - grey) - 0.5) * contrast + 0.5) * (1 - contour * edge));
    const sx = px - dx, sy = py - dy;
    const shadow = sx >= 0 && sy >= 0 ? 0.62 * soft[sy * size + sx] : 0;
    const under = Math.max(shadow, clamp(outer[i] * 2.4) * 0.62);
    const outA = a + under * (1 - a);
    if (outA <= 0) continue;
    for (let c = 0; c < 3; c++) data[i * 4 + c] = 255 * rgb[c] * a / outA;
    data[i * 4 + 3] = 255 * outA;
  }
  return data;
}

/** A painted picture (RGBA bytes, `size` square) as the icon model's root: a plane facing a level camera. */
export function picturePlane(data, size) {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = size;
  canvas.getContext("2d").putImageData(new ImageData(data, size, size), 0, 0);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  const root = new THREE.Group();
  root.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.MeshBasicMaterial({ map: texture, transparent: true, toneMapped: false })));
  return root;
}

/** The icon model for component `name` (one of PIECES), drawn with `view` (see draw()). */
export function componentIcon({ name, references, view = {}, look = {}, exportPath = null }) {
  // Eight drawn pixels per pixel of the 64 px icon, as the icon renderer supersamples.
  const SIZE = 512;
  return {
    type: "icon",
    elevation: 0,
    tileProjection: false,
    export: exportPath,
    references,
    async build() {
      const group = await PIECES[name]();
      return picturePlane(finish(draw(group, { size: SIZE, ...view }), SIZE, look), SIZE);
    }
  };
}
