// Art for Stargate Network's dialing console (prototype bte-sgn-dhd, stargate-network/prototypes/dhd.lua,
// a 2 by 2 tile building; it was the Dial Home Device): the drum (models/sgn-dhd-drum.js), design C,
// picked on 2026-12-21 from three drafts. Built from the gate's own materials (lib/stargate-parts.js
// materials()) so it reads as a part of the gate: dark cast iron, riveted steel, the deck's refined
// concrete, cyan lamps, and amber lenses.
//
// Its dial (dial()) is a round, inclined panel with two rings of glyph keys round a centre lens. The
// mod's keypad has 32 glyph keys (the address glyphs, stargate-network/graphics/glyphs/glyph-NN.png):
// 20 in the outer ring and 12 in the inner one, so
// every key cap is about the same size. Each cap is dark tungsten with its glyph inlaid pale, as the
// mod's keypad shows a key (a cream glyph on a dark button).
//
// Lights are dark in the main picture and come as glow layers, as the gate's do:
//   glow-lights    the cyan lamps, lit with a dial's first chevron
//   glow-keys      every key lit (cap amber, glyph pale), for the preview
//   key-1 to key-32  one key lit each, glyph n's key, which the game lights as its chevron encodes
//                  (stargate-network/scripts/console_lights.lua)
//   glow-dome      the centre lens
//   glow-chevrons  the seven rim lenses, for the preview
//   chevron-1 to chevron-7  one rim lens lit each, in the gate's chevron order
//   heat           the hot hose, in the heated pipe's colours; heat-glyphs the glyphs, flat (see hot())
// The frozen picture takes the gate's frost (lib/sgn-frost.js), but for the keys, which stay bare under
// snow of their own, painted so it lies partly across them (keySnow()).
// Units are tiles; x east, y up, z south. The building stands on the ground (y = 0), centred.
// @sources stargate-network/graphics/glyphs
import * as THREE from "three";
import { part } from "./geometry.js";
import { batteredBox, materials, sector } from "./stargate-parts.js";
import { SGN_FROZEN_LAYER, sgnStage, sgnStageVariant } from "./sgn-frost.js";
import { GLYPHS } from "./sgn-track.js";
import { random } from "./textures.js";

const TAU = Math.PI * 2, DEG = Math.PI / 180;
// The gate's lamp cyan and chevron amber (lib/stargate-parts.js CYAN, amberLens()).
const CYAN = 0x2fd2ff, AMBER = 0xff9238;
// A key's glyph, inlaid pale in its dark cap as the mod's keypad shows it (cream on a dark button).
const GLYPH = 0xc2b796;
const OUTER_KEYS = 20, INNER_KEYS = GLYPHS - OUTER_KEYS;
// The rim lenses' places (90 + 40 i degrees, the bottom two left out) in the gate's chevron order,
// as stargate-network/scripts/gate.lua CHEVRON_TIPS lights the gate's own: the top, down the right,
// then up the left.
const CHEVRON_ORDER = [0, 8, 7, 6, 3, 2, 1];

/**
 * The 32 address glyphs as alpha maps: an icon's cream fill, as the gate's track cuts them
 * (lib/sgn-track.js glyphMaps()), widened by a pixel of the icon each way. A key cap is about 11 px
 * across in the sprite: the fill alone gave a stroke under a pixel wide, and the icon's whole shape,
 * dark outline included, closed every glyph up into a blob (both seen in Blender drafts).
 */
async function keyGlyphs() {
  const maps = [];
  for (let k = 1; k <= GLYPHS; k++) {
    const image = await createImageBitmap(await (await fetch(`/stargate-network/graphics/glyphs/glyph-${String(k).padStart(2, "0")}.png`)).blob());
    const w = image.width, h = image.height;
    const canvas = new OffscreenCanvas(w, h);
    const g = canvas.getContext("2d");
    g.drawImage(image, 0, 0);
    const pixels = g.getImageData(0, 0, w, h), d = pixels.data;
    const fill = new Float32Array(w * h);
    for (let i = 0; i < w * h; i++) {
      const bright = Math.min(1, Math.max(0, ((d[i * 4] + d[i * 4 + 1] + d[i * 4 + 2]) / 765 - 0.45) / 0.2));
      fill[i] = d[i * 4 + 3] * bright;
    }
    // An alpha map reads green.
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      let v = 0;
      for (const [dx, dy, weight] of [[0, 0, 1], [1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1], [1, 1, 0.6], [-1, 1, 0.6], [1, -1, 0.6], [-1, -1, 0.6]]) {
        const xx = x + dx, yy = y + dy;
        if (xx >= 0 && xx < w && yy >= 0 && yy < h) v = Math.max(v, fill[yy * w + xx] * weight);
      }
      const i = (y * w + x) * 4;
      d[i] = d[i + 1] = d[i + 2] = Math.round(v);
      d[i + 3] = 255;
    }
    g.putImageData(pixels, 0, 0);
    maps.push(new THREE.CanvasTexture(canvas));
  }
  return maps;
}

/** A round lens's light, brightest a little up and left of its middle, for a glow layer. */
function lensLight(stops) {
  const n = 128, canvas = new OffscreenCanvas(n, n), g = canvas.getContext("2d");
  const ramp = g.createRadialGradient(n * 0.46, n * 0.44, 0, n / 2, n / 2, n / 2);
  for (const [at, colour] of stops) ramp.addColorStop(at, colour);
  g.fillStyle = ramp;
  g.fillRect(0, 0, n, n);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}

// The lamps and lenses. Each is dark or plain glass in the main picture; `userData.glow` gives the
// light render.js draws into its glow layer.
function lights(m) {
  const dark = () => new THREE.MeshStandardMaterial({ color: 0x15191c, roughness: 1, metalness: 0, envMapIntensity: 0 });
  const glass = (color) => new THREE.MeshStandardMaterial({ color, roughness: 0.16, metalness: 0 });
  // Dark tungsten key caps, as the gate ring's core: lit, the amber shows on them, where it washed a
  // pale steel cap out to white (seen in a draft's composite).
  const cap = m.ringCore.clone();
  cap.userData = { ...m.ringCore.userData, tag: "key", glow: { layer: "keys", color: AMBER, scale: 0.45 } };
  return {
    lamp: Object.assign(dark(), { userData: { glow: { layer: "lights", color: CYAN, scale: 1.4 } } }),
    cap,
    // Unlit, the centre lens still shows its colour: dark veil-blue glass.
    cyanDome: Object.assign(glass(0x0a3a52), { userData: { glow: { layer: "dome", color: 0xffffff,
      map: lensLight([[0, "#e6fdff"], [0.35, "#7fe6ff"], [0.8, "#2fd2ff"], [1, "#0b6a94"]]) } } }),
    chevron: Object.assign(glass(0x54200e), { userData: { tag: "chevron", glow: { layer: "chevrons", color: AMBER, scale: 1.1 } } }),
  };
}

const glyphMaterials = new Map();
// `transparent`, or Blender (blender.py) ignores the alpha map and draws a dark square.
function glyphMaterial(map) {
  if (!glyphMaterials.has(map)) {
    glyphMaterials.set(map, new THREE.MeshStandardMaterial({ color: GLYPH, roughness: 0.7, alphaMap: map, alphaTest: 0.35,
      transparent: true, userData: { tag: "key", glow: { layer: "keys", color: 0xffe6c2 } } }));
  }
  return glyphMaterials.get(map);
}

// --- The frozen picture's snow on the keys ---------------------------------------------------------
// The gate's frost (lib/sgn-frost.js) lays snow on whatever faces the sky, and every key cap does: it
// buried all 32 glyphs, and the dial read as a blank white disc. Clearing two keys in three whole left
// each key either bare or buried. The user disliked both (2026-12-21) and asked for snow lying partly
// across the keys, as wind and drifts would leave it. So in the frozen picture every key is bare
// (setVariant()), and the snow on them is one flat ring just over the caps, painted here into its maps.
//
// It is painted, not a shader, because blender.py rebuilds a frost shader only from lib/sgn-frost.js's
// own numbers, and neither file can change without making every gate sprite stale. A colour map, an
// alpha map, and a bump map are what blender.py draws for any material. docs/dev/generated-assets.md
// (Snow Painted on the Keys) lists what was tried first.
const SNOW = {
  seed: 5381,
  // The maps' side in texels: about 2.7 for a pixel of the render.
  size: 512,
  // The wind in the dial's frame (x east, y up the panel): lib/sgn-frost.js WIND, whose z runs south.
  wind: [0.94, -0.34],
  // Snow lies where its depth is over 0: `wall` at a wall the wind crosses squarely, `gust` and
  // `ragged` times two noises (0 to 1), less `level`. With these a wall alone holds snow under an
  // average gust, and the open cap almost never does. `edge` is the softness of the snow's edge.
  wall: 0.5, gust: 0.4, ragged: 0.25, level: 0.62, edge: 0.04,
  // How far a wall's snow reaches, in tiles: the tail in its lee, and the bank on its windward side.
  lee: 0.2, bank: 0.05,
  // The share of a glyph's ink the snow may hide. A key outside it is nudged back in (keySnow()). The
  // ink is in the middle of a cap and the snow at its sides: asked to hide 0.12 of every glyph, the
  // snow filled every cap round its glyph (seen in a draft).
  hidden: [0.05, 0.6],
  // A thin frost over the bare caps, everywhere and in patches, as the gate's bare parts have, and
  // the most a streak of powder blown over them hides. A film of lit snow over a dark cap reads far
  // lighter than its share: a rime of 0.08 to 0.28 turned the caps mid grey, and powder of 0.4 hid
  // the glyphs under it (both seen in Blender drafts).
  rime: [0.02, 0.05], powder: 0.22,
  // The snow's height in tiles for its shading, as the gate's standing parts (lib/sgn-frost.js
  // PARAMS.machine.thick), and how far over the dial's face the ring lies.
  thick: 0.06, lift: 0.078,
  // The gate's snow, copied from lib/sgn-frost.js SHARED (linear albedo), so the two match.
  ice: [0.28, 0.38, 0.5], snow: [0.52, 0.58, 0.64], rimeColor: [0.42, 0.5, 0.6], roughness: 0.75
};

const smooth = (t) => t * t * (3 - 2 * t);
const smoothstep = (a, b, x) => smooth(Math.min(1, Math.max(0, (x - a) / (b - a))));
const mix = (a, b, t) => a + (b - a) * t;
const srgb = (c) => (c <= 0.0031308 ? c * 12.92 : 1.055 * c ** (1 / 2.4) - 0.055);

/**
 * Value noise over the plane, 0 to 1: a lattice of seeded values (lib/textures.js random()), smoothed
 * between. Worked out on the CPU, so the snow is the same on every machine and in every render.
 */
function valueNoise(seed) {
  const n = 64, table = Float32Array.from({ length: n * n }, random(seed));
  const at = (x, y) => table[(y & (n - 1)) * n + (x & (n - 1))];
  return (x, y) => {
    const ix = Math.floor(x), iy = Math.floor(y), fx = smooth(x - ix), fy = smooth(y - iy);
    return mix(mix(at(ix, iy), at(ix + 1, iy), fx), mix(at(ix, iy + 1), at(ix + 1, iy + 1), fx), fy);
  };
}

/**
 * The ring of snow over the keys, in the dial's frame, shown in the frozen picture alone
 * (`userData.frozenOnly`, lib/sgn-frost.js sgnStageVariant()).
 * - `rings`: each ring of keys, {r0, r1, count, first, wall}: `first` is its first key's index, and
 *   `wall` the edge a taller part stands at (1 for the outer edge, -1 for the inner).
 * - `keys`: each key's glyph, {at: [x, y], turn, size, map}, as dial() places its plane.
 * - `saddles`: the angles of the rim lenses, which stand higher than the rim.
 *
 * Wind-blown snow gathers against what stands in its way. A key is a shallow tray between two ribs
 * and the rim (or the centre collar), so the snow lies along the sides of each key the wind crosses,
 * deeper in a wall's lee than on its windward side, and leaves the middle of the cap bare. Which
 * sides those are turns with the key's place on the dial, and two noises drawn out along the wind
 * (gusts, and a ragged edge) make each key's drift its own size, so no two keys are alike.
 */
function keySnow({ rings, keys, saddles }) {
  const [wx, wy] = SNOW.wind;
  const [gusts, wisps, grain, patches] = [0, 1, 2, 3].map((i) => valueNoise(SNOW.seed + i));
  // The maps cover the dial out to the keys' outer edge, as RingGeometry lays its UVs.
  const E = rings[0].r1;

  // A point's ring and its place along it: `u` counts keys clockwise from the top.
  const place = (x, y) => {
    const r = Math.hypot(x, y), ring = rings.find(({ r0, r1 }) => r >= r0 && r <= r1);
    return ring && { ring, r, u: ((Math.PI / 2 - Math.atan2(y, x)) / TAU * ring.count + ring.count) % ring.count };
  };
  // What a wall gathers `d` tiles from it, where the wind crosses it by `c` (the cosine between the
  // wind and the wall's normal into the key). It is the same at the wall from both sides, so the
  // snow does not step across a rib.
  const gathered = (d, c, reach = 1) => Math.abs(c) ** 0.7 * (1 - smoothstep(0, reach * (c > 0 ? SNOW.lee : SNOW.bank), d));
  // The snow's depth, before a key's own offset: positive where it lies.
  const depth = (x, y, { ring, r, u }) => {
    const step = TAU / ring.count, f = u - Math.floor(u);
    // The wind along the radius, and along the ring clockwise.
    const outward = (x * wx + y * wy) / r, around = (y * wx - x * wy) / r;
    // The rim lenses' saddles stand twice as high over the keys as the rim: their snow reaches further.
    const angle = Math.atan2(y, x);
    const saddle = ring.wall > 0 ? Math.max(...saddles.map((a) => 1 - smoothstep(0.08, 0.16, Math.abs(Math.atan2(Math.sin(angle - a), Math.cos(angle - a)))))) : 0;
    const walls = [
      // The two ribs, lower than the rim and the collar.
      gathered(f * step * r, around) * 0.85,
      gathered((1 - f) * step * r, -around) * 0.85,
      gathered(ring.wall > 0 ? ring.r1 - r : r - ring.r0, -ring.wall * outward, 1 + 0.6 * saddle)
    ];
    // Together as overlapping drifts: a corner between two walls holds more than either.
    const wall = 1 - walls.reduce((left, w) => left * (1 - w), 1);
    // Along the wind and across it, the streaks bent a little. A gust is about a key and a half long
    // and a key wide: at twice that size it buried one side of the dial and left the other bare.
    const s = x * wx + y * wy, t = y * wx - x * wy + 0.1 * (patches(x * 3, y * 3) - 0.5);
    const gust = smoothstep(0.2, 0.8, gusts(s * 3, t * 5)), ragged = 0.6 * wisps(s * 5.5, t * 12) + 0.4 * grain(x * 24, y * 24);
    return SNOW.wall * wall + SNOW.gust * gust + SNOW.ragged * ragged - SNOW.level;
  };

  // Each key's own offset to the depth. The field alone leaves a few glyphs whole and buries a few:
  // such a key is moved to just inside SNOW.hidden, measured on its glyph's ink (the alpha map over
  // glyphMaterial()'s alphaTest), so every glyph is partly under snow and partly readable. An offset
  // runs smoothly into the neighbours' between the keys' centres: changed at the joint, even over the
  // rib's width, it cut the snow off along a straight line there.
  const offsets = keys.map(() => 0);
  const offset = ({ ring, u }) => {
    const j = Math.floor(u - 0.5), key = (k) => offsets[ring.first + (k + ring.count) % ring.count];
    return mix(key(j), key(j + 1), smooth(u - 0.5 - j));
  };
  const inks = keys.map(({ at, turn, size, map }) => {
    const { width: w, height: h } = map.image;
    const ink = map.image.getContext("2d").getImageData(0, 0, w, h).data;
    const cos = Math.cos(turn), sin = Math.sin(turn), points = [];
    for (let cy = 0; cy < h; cy++) for (let cx = 0; cx < w; cx++) {
      if (ink[(cy * w + cx) * 4 + 1] < 0.35 * 255) continue;
      const lx = ((cx + 0.5) / w - 0.5) * size, ly = (0.5 - (cy + 0.5) / h) * size;
      const x = at[0] + lx * cos - ly * sin, y = at[1] + lx * sin + ly * cos, where = place(x, y);
      if (where) points.push({ where, depth: depth(x, y, where) });
    }
    return points;
  });
  const hidden = (key) => inks[key].reduce((sum, { where, depth: d }) => sum + smoothstep(0, SNOW.edge, d + offset(where)), 0) / inks[key].length;
  const draw = random(SNOW.seed + 9);
  // A key's offset also moves its neighbours' snow, so a few rounds, each with the others held.
  for (let pass = 0; pass < 4; pass++) {
    keys.forEach((_, key) => {
      const [least, most] = SNOW.hidden, now = hidden(key), chance = draw();
      if (now >= least && now <= most) return;
      const target = now < least ? least + 0.12 * chance : most - 0.15 * chance;
      let low = -1, high = 1;
      for (let i = 0; i < 24; i++) {
        offsets[key] = (low + high) / 2;
        if (hidden(key) < target) low = offsets[key]; else high = offsets[key];
      }
    });
  }

  const N = SNOW.size, texel = 2 * E / N;
  const colour = new ImageData(N, N), relief = new ImageData(N, N);
  for (let row = 0; row < N; row++) for (let col = 0; col < N; col++) {
    const i = (row * N + col) * 4;
    // A canvas texture's first row is the top of the map (flipY).
    const x = (col + 0.5) * texel - E, y = E - (row + 0.5) * texel, where = place(x, y);
    colour.data[i + 3] = relief.data[i + 3] = 255;
    let cover = 0, deep = 0, rime = 1, powder = 0, inside = 0;
    if (where) {
      const d = depth(x, y, where) + offset(where);
      cover = smoothstep(0, SNOW.edge, d);
      deep = cover * smoothstep(0, 0.2, d);
      rime = (1 - cover) * (SNOW.rime[0] + SNOW.rime[1] * smoothstep(0.4, 0.7, patches(x * 7 + 11, y * 7)));
      // Powder in thin streaks along the wind, thicker towards the snow.
      const s = x * wx + y * wy, t = y * wx - x * wy;
      powder = (1 - cover) * SNOW.powder * smoothstep(0.55, 0.85, wisps(s * 4 + 17, t * 15) + 0.3 * smoothstep(-0.25, 0, d));
      // The ring ends at the keys' edges, a texel soft: the plate ring between the two rings of keys
      // and the rim keep the gate's frost.
      inside = Math.min(1, (where.r - where.ring.r0) / texel, (where.ring.r1 - where.r) / texel);
    }
    // Thin ice at the snow's edge, white where it is deep, and the rime's blue-grey on the bare cap,
    // as lib/sgn-frost.js frostCode() colours them. Off the keys the map is the rime's colour, so the
    // ring's edge does not darken where the map is smoothed.
    const speck = 0.94 + 0.12 * grain(x * 40 + 5, y * 40);
    const thin = Math.min(1 - cover, rime + powder);
    for (let k = 0; k < 3; k++) {
      const c = (cover * mix(SNOW.ice[k], SNOW.snow[k], deep) * speck + thin * mix(SNOW.rimeColor[k], SNOW.ice[k], powder / (rime + powder + 1e-6))) / (cover + thin);
      colour.data[i + k] = Math.round(255 * srgb(c));
    }
    // One map for both: a bump map reads red (the snow's height), an alpha map green.
    relief.data[i] = Math.round(255 * cover * (0.55 + 0.45 * deep));
    relief.data[i + 1] = Math.round(255 * (cover + thin) * inside);
  }
  const texture = (image, colorSpace) => {
    const canvas = new OffscreenCanvas(N, N);
    canvas.getContext("2d").putImageData(image, 0, 0);
    const map = new THREE.CanvasTexture(canvas);
    map.colorSpace = colorSpace;
    return map;
  };
  const reliefMap = texture(relief, THREE.NoColorSpace);
  // `transparent`, or Blender ignores the alpha map (glyphMaterial()). A bump of `bumpScale` is that
  // height over a pixel of the render, 128 a tile (blender.py PIXELS_PER_TILE).
  const mesh = new THREE.Mesh(new THREE.RingGeometry(rings.at(-1).r0, E, 96), new THREE.MeshStandardMaterial({
    map: texture(colour, THREE.SRGBColorSpace), alphaMap: reliefMap, bumpMap: reliefMap, bumpScale: SNOW.thick * 128,
    roughness: SNOW.roughness, metalness: 0, transparent: true }));
  // Over the glyphs (0.069) and the ribs (0.07) by more than blender.py lifts a part to part coplanar
  // faces (COPLANAR_LIFT, up to 0.0032 tiles), or a glyph could come out on top of its snow.
  mesh.position.z = SNOW.lift;
  mesh.userData.frozenOnly = true;
  // WebGL draws transparent parts back to front by their centres, which would put the snow under the
  // glyphs of the near half of the dial.
  mesh.renderOrder = 1;
  return mesh;
}

/** A group whose x-y plane is a panel inclined `tilt` radians from level, facing up and south. */
function tilted(parent, centre, tilt) {
  const g = new THREE.Group();
  g.position.set(...centre);
  g.rotation.x = tilt - Math.PI / 2;
  parent.add(g);
  return g;
}

/**
 * The dial, in its own frame: the face in the x-y plane (z = 0 is the top of its body), +z out of
 * the face, +y up the panel. `R` is its radius; the rings keep their proportions. `thick` is the
 * body under the face. Its centre is a low veil-coloured lens in a steel collar, and seven amber
 * lenses sit in saddles on the rim, placed as the gate's chevrons are (nine places 40 degrees apart,
 * the bottom two left out).
 */
function dial(parent, m, L, glyphs, { R, thick }) {
  const k = R / 0.78;
  const rim0 = 0.70 * k, out = [0.505 * k, 0.685 * k], inn = [0.30 * k, 0.48 * k];
  const lens = [0.262 * k, 0.292 * k], bezel0 = 0.20 * k;
  const zAxis = (geometry) => geometry.rotateX(Math.PI / 2);
  // The body: a cast drum, narrower at the back, with a steel band under the face.
  part(parent, zAxis(new THREE.CylinderGeometry(R, R * 0.93, thick, 48)), m.castDark, [0, 0, -thick / 2]);
  part(parent, zAxis(new THREE.CylinderGeometry(R + 0.012, R + 0.012, 0.045, 48)), m.steel, [0, 0, -0.045]);
  // The dark channel the keys stand in, as the gate ring's core.
  part(parent, sector(bezel0, rim0 + 0.01, 0, TAU, 0.02, 64), m.ringCore, [0, 0, 0.01]);
  // The rim: sixteen steel castings with a joint between them, as the gate ring's.
  const rimStep = TAU / 16;
  for (let i = 0; i < 16; i++) {
    part(parent, sector(rim0, R, i * rimStep + 0.012, (i + 1) * rimStep - 0.012, 0.085, 3), m.steel, [0, 0, 0.0425]);
  }
  // A plate ring between the two rings of keys.
  part(parent, sector(inn[1] + 0.004, out[0] - 0.004, 0, TAU, 0.05, 64), m.plate, [0, 0, 0.025]);

  // The keys, clockwise from the top: glyphs 1 to 20 in the outer ring, 21 to 32 in the inner one.
  let index = 0;
  // What the frozen picture's snow is laid out by (keySnow()).
  const snow = { rings: [], keys: [], saddles: [] };
  for (const [count, [r0, r1], segments] of [[OUTER_KEYS, out, 3], [INNER_KEYS, inn, 5]]) {
    const step = TAU / count, mid = (r0 + r1) / 2, gap = 0.011 / mid;
    // The rim stands over the outer ring's outer edge, the centre collar over the inner ring's inner one.
    snow.rings.push({ r0, r1, count, first: index, wall: r0 === out[0] ? 1 : -1 });
    for (let j = 0; j < count; j++, index++) {
      const a = Math.PI / 2 - (j + 0.5) * step;
      // A steel rib at each joint, as between the tiles of the gate's track, so the caps read one by one.
      const rib = part(parent, new THREE.BoxGeometry(0.018, r1 - r0, 0.05), m.silver,
        [mid * Math.cos(a + step / 2), mid * Math.sin(a + step / 2), 0.045], [0, 0, a + step / 2 - Math.PI / 2]);
      rib.userData.noCastShadow = true;
      const cap = part(parent, sector(r0, r1, a - step / 2 + gap, a + step / 2 - gap, 0.045, segments), L.cap, [0, 0, 0.0425]);
      cap.userData.key = index;
      // The icon's ink fills about half its square.
      const size = Math.min(r1 - r0, mid * step - 0.022) * 1.65;
      const glyph = new THREE.Mesh(new THREE.PlaneGeometry(size, size), glyphMaterial(glyphs[index]));
      glyph.position.set(mid * Math.cos(a), mid * Math.sin(a), 0.069);
      // Upright along the radius, as on the gate's track.
      glyph.rotation.z = a - Math.PI / 2;
      glyph.userData.key = index;
      parent.add(glyph);
      snow.keys.push({ at: [glyph.position.x, glyph.position.y], turn: glyph.rotation.z, size, map: glyphs[index] });
    }
  }

  // The centre button in its collar.
  const domeUV = (geometry, a) => {
    const { position, uv } = geometry.attributes;
    for (let i = 0; i < position.count; i++) uv.setXY(i, 0.5 + position.getX(i) / (2 * a), 0.5 + position.getY(i) / (2 * a));
    return geometry;
  };
  const cap = (a, h) => {
    const rs = (a * a + h * h) / (2 * h);
    return domeUV(zAxis(new THREE.SphereGeometry(rs, 28, 12, 0, TAU, 0, Math.asin(Math.min(1, a / rs)))).translate(0, 0, h - rs), a);
  };
  part(parent, sector(lens[0], lens[1] + 0.01, 0, TAU, 0.09, 64), m.steel, [0, 0, 0.045]);
  part(parent, sector(bezel0 - 0.01, lens[0], 0, TAU, 0.07, 64), m.chevronCap, [0, 0, 0.035]);
  part(parent, cap(bezel0 + 0.02, bezel0 * 0.3), L.cyanDome, [0, 0, 0.055]);

  { // The seven rim lenses.
    const rimWidth = R - rim0;
    for (let i = 0; i < 9; i++) {
      if (i === 4 || i === 5) continue;
      const g = new THREE.Group();
      const a = (90 + i * 40) * DEG;
      g.position.set(Math.cos(a) * (rim0 + rimWidth / 2), Math.sin(a) * (rim0 + rimWidth / 2), 0);
      // Local y runs out along the radius.
      g.rotation.z = a - Math.PI / 2;
      parent.add(g);
      snow.saddles.push(a);
      // A dark saddle over the rim and down the body's edge, and a lens that narrows towards the centre.
      part(g, new THREE.BoxGeometry(0.19, rimWidth + 0.075, 0.115), m.castDark, [0, 0.02, 0.05]);
      part(g, new THREE.BoxGeometry(0.21, 0.05, 0.2), m.chevronCap, [0, rimWidth / 2 + 0.045, -0.02]);
      const wedge = new THREE.Shape();
      wedge.moveTo(-0.035, -rimWidth / 2 - 0.005);
      wedge.lineTo(0.035, -rimWidth / 2 - 0.005);
      wedge.lineTo(0.07, rimWidth / 2 + 0.015);
      wedge.lineTo(-0.07, rimWidth / 2 + 0.015);
      wedge.closePath();
      const lens = part(g, new THREE.ExtrudeGeometry(wedge, { depth: 0.03, bevelEnabled: false }), L.chevron, [0, 0.02, 0.105]);
      lens.userData.chevron = CHEVRON_ORDER.indexOf(i) + 1;
    }
  }
  parent.add(keySnow(snow));
}

function roundedRect(w, d, r) {
  const x = w / 2, y = d / 2, shape = new THREE.Shape();
  shape.moveTo(-x + r, -y);
  shape.lineTo(x - r, -y);
  shape.absarc(x - r, -y + r, r, -Math.PI / 2, 0, false);
  shape.lineTo(x, y - r);
  shape.absarc(x - r, y - r, r, 0, Math.PI / 2, false);
  shape.lineTo(-x + r, y);
  shape.absarc(-x + r, y - r, r, Math.PI / 2, Math.PI, false);
  shape.lineTo(-x, -y + r);
  shape.absarc(-x + r, -y + r, r, Math.PI, Math.PI * 1.5, false);
  return shape;
}

const slab = (w, d, r, height) => new THREE.ExtrudeGeometry(roundedRect(w, d, r), { depth: height, bevelEnabled: false, curveSegments: 6 }).rotateX(-Math.PI / 2);

// The footing: a slab of the gate deck's refined concrete in a steel kerb, as the deck's own border.
// Its top is at PLINTH.
const PLINTH = 0.11;
function plinth(root, m) {
  part(root, slab(1.9, 1.9, 0.2, 0.07), m.plate);
  part(root, slab(1.78, 1.78, 0.15, PLINTH), m.concrete);
}

/**
 * A ribbed steel hose through `points`, with a socket at each end: the gate's own (lib/stargate-parts.js
 * flanks(): a steel jacket with a shallow helical groove), at about half its size.
 */
function hose(root, m, points, radius = 0.045) {
  const path = new THREE.CatmullRomCurve3(points.map((p) => new THREE.Vector3(...p)));
  const turns = Math.round(path.getLength() / (radius * 1.5));
  const segments = turns * 8, sides = 12;
  const jacket = new THREE.TubeGeometry(path, segments, radius, sides, false);
  const pos = jacket.attributes.position, normal = jacket.attributes.normal;
  for (let j = 0; j <= segments; j++) for (let s = 0; s <= sides; s++) {
    const i = j * (sides + 1) + s;
    const groove = -radius * 0.14 * (0.5 + 0.5 * Math.cos(TAU * (turns * j / segments - s / sides))) ** 2;
    pos.setXYZ(i, pos.getX(i) + groove * normal.getX(i), pos.getY(i) + groove * normal.getY(i), pos.getZ(i) + groove * normal.getZ(i));
  }
  jacket.computeVertexNormals();
  part(root, jacket, m.feedSteel).userData.hot = true;
  for (const t of [0, 1]) {
    const tangent = path.getTangentAt(t);
    for (const [along, r, length, material] of [[0.02, radius * 2.0, 0.04, m.castDark], [0.06, radius * 1.5, 0.05, m.silver]]) {
      const at = path.getPointAt(t).addScaledVector(tangent, t ? -along : along);
      const fitting = part(root, new THREE.CylinderGeometry(r, r, length, 12), material, at.toArray());
      fitting.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), tangent);
    }
  }
}

// Design C, "drum": a small sibling of the gate, laid nearly flat (14 degrees). A low round cast drum
// between four buttresses carries a dial as wide as the footprint, with the gate's seven chevrons as
// amber lenses on its rim and a cyan, veil-coloured centre.
function drum(root, m, L, glyphs) {
  plinth(root, m);
  const base = PLINTH;
  part(root, new THREE.CylinderGeometry(0.88, 0.9, 0.07, 40), m.steel, [0, base + 0.035, 0]);
  part(root, new THREE.CylinderGeometry(0.80, 0.86, 0.34, 40), m.castDark, [0, base + 0.07 + 0.17, 0]);
  // Four buttresses on the diagonals, where the footing's corners are free.
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
    const g = new THREE.Group();
    g.position.set(sx * 0.66, base, sz * 0.66);
    g.rotation.y = Math.PI / 4;
    root.add(g);
    part(g, batteredBox(0.34, 0.34, 0.24, 0.24, 0.30), m.castDark, [0, 0.15, 0]);
    part(g, new THREE.BoxGeometry(0.26, 0.03, 0.26), m.steel, [0, 0.315, 0]);
  }
  // The drum's front: a vent grille under a lamp strip.
  part(root, new THREE.BoxGeometry(0.34, 0.1, 0.03), m.grating, [0, base + 0.17, 0.845]);
  part(root, new THREE.BoxGeometry(0.34, 0.04, 0.03), L.lamp, [0, base + 0.29, 0.825]);

  const R = 0.84, tilt = 14 * DEG;
  const head = tilted(root, [0, base + 0.41 + R * Math.sin(tilt) + 0.03, 0], tilt);
  dial(head, m, L, glyphs, { R, thick: 0.4 });
  // A ribbed hose from the front left buttress into the dial's body.
  hose(root, m, [[-0.66, base + 0.33, 0.66], [-0.70, base + 0.50, 0.60], [-0.80, base + 0.56, 0.40], [-0.83, base + 0.50, 0.18]], 0.04);
}

/** Builds the drum, with the gate's fill light (lib/stargate-parts.js buildModel()). */
async function buildDhd() {
  const m = await materials();
  const root = new THREE.Group();
  drum(root, m, lights(m), await keyGlyphs());
  const fill = new THREE.DirectionalLight(0xffeedd, 0.7);
  fill.position.set(-4, 6, 10);
  root.add(fill);
  // Frosted for the frozen picture as the gate is (lib/sgn-frost.js), so a frozen DHD on Aquilo
  // matches the frozen gate beside it. No ring arcs: left out, the frost would hang the whole gate
  // ring's icicles over the DHD (seen in the first export).
  return sgnStage(root, []);
}

// A key in the frozen picture: its own material, greyed a little by the cold, with the frozen
// picture's tag (or it would be left out of that sheet) and without its glow (only a tidy copy: glow
// passes render with no variant, so the frozen material is never lit). The gate's frost would
// bury it whole; its snow is the ring over the keys (keySnow()).
const bare = new Map();
function bareMaterial(source) {
  if (!bare.has(source)) {
    const material = source.clone();
    material.color?.multiply(new THREE.Color(0.82, 0.88, 0.96));
    const { glow, ...userData } = source.userData;
    material.userData = { ...userData, tag: SGN_FROZEN_LAYER.tag };
    bare.set(source, material);
  }
  return bare.get(source);
}

// The hot console (stargate-network/scripts/console_lights.lua draws it by its heat store's
// temperature): only what carries heat glows, as on the gate (models/sgn-gate.js, whose helpers are
// private to it; copied here so editing them never makes the gate's sprites stale). The hose takes a
// matcap of the game's heated pipe's falloff (base/graphics/entity/heat-pipe/heated-*.png): pale
// peach facing the camera, tan orange through its body, red brown at its edges. The glyphs glow flat
// in its brightest colour, in a sheet of their own that the game draws untinted, as the gate's
// track-heat, so their thin strokes glow as much as the hose (seen on the gate in game screenshots).
const GLYPH_HOT = 0xf1b797;
let heatMatcap = null;
function hotMatcap() {
  const canvas = new OffscreenCanvas(128, 128);
  const g = canvas.getContext("2d");
  const ramp = g.createRadialGradient(56, 52, 0, 64, 64, 64);
  ramp.addColorStop(0, "#f1b797");
  ramp.addColorStop(0.4, "#d7936c");
  ramp.addColorStop(0.75, "#c15e47");
  ramp.addColorStop(1, "#ad553a");
  g.fillStyle = ramp;
  g.fillRect(0, 0, 128, 128);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}
const hotMaterials = new Map();
function hot(source, glyph) {
  if (!hotMaterials.has(source)) {
    heatMatcap ??= hotMatcap();
    hotMaterials.set(source, glyph
      ? new THREE.MeshBasicMaterial({ color: GLYPH_HOT, alphaMap: source.alphaMap, alphaTest: source.alphaTest, userData: { tag: "heat" } })
      : new THREE.MeshMatcapMaterial({ matcap: heatMatcap, normalMap: source.normalMap ?? null, userData: { tag: "heat" } }));
  }
  return hotMaterials.get(source);
}

// "key-N" shows glyph N's key alone, and "chevron-K" the K-th rim lens alone, for their glow layers;
// every other picture has them all. "frozen" frosts every mesh (lib/sgn-frost.js sgnStageVariant())
// but the keys, and shows the snow that lies on them. "heat" and "heat-glyphs" turn the hose and the
// glyphs hot (hot()); sgnStageVariant() puts every mesh's own material back first, each call.
function setVariant(root, name) {
  sgnStageVariant(root, name);
  if (name === "heat" || name === "heat-glyphs") {
    root.traverse((mesh) => {
      if (!mesh.isMesh) return;
      if (name === "heat" && mesh.userData.hot) mesh.material = hot(mesh.material, false);
      if (name === "heat-glyphs" && mesh.userData.key !== undefined && mesh.material.alphaMap) mesh.material = hot(mesh.material, true);
    });
    return;
  }
  const key = /^key-(\d+)$/.exec(name ?? ""), chevron = /^chevron-(\d+)$/.exec(name ?? "");
  root.traverse((mesh) => {
    if (!mesh.isMesh) return;
    if (mesh.userData.chevron !== undefined) mesh.visible = !chevron || mesh.userData.chevron === Number(chevron[1]);
    if (mesh.userData.key === undefined) return;
    if (name === "frozen") mesh.material = bareMaterial(mesh.userData.unfrozen);
    mesh.visible = !key || mesh.userData.key === Number(key[1]) - 1;
  });
}

// One glow layer a key and a rim lens, which the game draws one by one as the gate dials. Each sheet
// is cropped to its lit part, so the 39 of them stay small.
const LIGHT_LAYERS = [
  ...Array.from({ length: GLYPHS }, (_, i) => ({ name: `key-${i + 1}`, tag: "key", glow: true, variant: `key-${i + 1}`, frames: 1 })),
  ...Array.from({ length: CHEVRON_ORDER.length }, (_, i) => ({ name: `chevron-${i + 1}`, tag: "chevron", glow: true, variant: `chevron-${i + 1}`, frames: 1 }))
];

/** The model description; `exportPath` is where the game's sheets go. */
export function dhdModel(exportPath) {
  return {
    tiles: [2, 2],
    height: 2,
    elevation: 50,
    frames: 1,
    export: exportPath,
    variants: ["frozen"],
    labels: { variant: "State", idle: "Idle" },
    layers: [...LIGHT_LAYERS, SGN_FROZEN_LAYER,
      { name: "heat", tag: "heat", variant: "heat", webgl: true, frames: 1 },
      { name: "heat-glyphs", tag: "heat", variant: "heat-glyphs", webgl: true, frames: 1 }],
    ground: { file: "factorio:base/graphics/terrain/grass-1.png", y: 320, size: 256, count: 16 },
    // The accumulator was the dialing console's placeholder art; both vanilla pieces are for scale.
    references: [
      { label: "Vanilla accumulator (2x2), the old placeholder", tiles: [2, 2], layers: [
        { file: "factorio:base/graphics/entity/accumulator/accumulator-shadow.png", width: 234, height: 106, shift: [29 / 32, 6 / 32], blend: "shadow" },
        { file: "factorio:base/graphics/entity/accumulator/accumulator.png", width: 130, height: 189, shift: [0, -11 / 32], blend: "normal" }
      ] },
      { label: "Vanilla heat pipe (1x1)", tiles: [1, 1], layers: [
        { file: "factorio:base/graphics/entity/heat-pipe/heat-pipe-straight-horizontal-1.png", width: 64, height: 64, shift: [0, 0], blend: "normal" }
      ] }
    ],
    setVariant,
    build: buildDhd
  };
}
