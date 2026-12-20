// Stargate Network's gate: Stargate's model (models/stargate.js) with the ring sunk into the deck
// (lib/stargate-parts.js, SUNK), so its opening meets the deck on one straight line for belts,
// with heat port boxes (lib/sgn-port-boxes.js) and radio units (lib/sgn-radio.js) on every planet, and with its own frost in
// the frozen pictures (lib/sgn-frost.js), exported into stargate-network/.
import { sgnFrost } from "../lib/sgn-frost.js";
import * as THREE from "three";
import { heatPortBoxes } from "../lib/sgn-port-boxes.js";
import { radioUnits } from "../lib/sgn-radio.js";
import { RING, RING_DEPTH, RING_Z } from "../lib/stargate-parts.js";
import stargate, { buildGate } from "./stargate.js";

// The hot gate (stargate-network/scripts/gate.lua draws it by the heat store's temperature and
// through the critical phase): only what carries heat glows, as the game lights only a reactor's
// copper. The hoses and conduits (every tube, lib/geometry.js tube()), the power feed cables, and
// the vents on the ring's side machinery, plus the 32 address glyphs set into the
// ring's recessed band, which are drawn in this layer alone: a cold gate shows a plain ring. The heat
// port boxes and the chevrons stay cold: lit, they read as flat orange blocks (seen in previews).
//
// The colours are the game's heated pipe's (base/graphics/entity/heat-pipe/heated-*.png, sampled
// across the pipe): pale peach where a part faces the camera, tan orange through its body, red brown
// at its edges. A matcap of that falloff gives it, unlit, with each part's normal map for detail. The
// script draws the sheet as the game draws a heated pipe (apply_heat_pipe_glow in
// base/prototypes/entity/entities.lua): tinted {0.5, 0.4, 0.3, 0.5}, with a light layer for night.
function heatMatcap() {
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
let matcap = null;
const hot = new Map();
function hotMaterial(source) {
  matcap ??= heatMatcap();
  if (!hot.has(source)) {
    hot.set(source, new THREE.MeshMatcapMaterial({ matcap, normalMap: source.normalMap ?? null,
      alphaMap: source.alphaMap ?? null, alphaTest: source.alphaTest ?? 0, userData: { tag: "heat" } }));
  }
  return hot.get(source);
}

// The glyphs glow flat in the heated pipe's brightest colour: the ring's face looks away from the
// camera's line of sight, so the matcap gave them its dark edge colours and they glowed too little
// beside the hoses (seen in game screenshots).
const GLYPH_HOT = 0xf1b797;
const hotGlyphs = new Map();
function hotGlyph(source) {
  if (!hotGlyphs.has(source)) {
    hotGlyphs.set(source, new THREE.MeshBasicMaterial({ color: GLYPH_HOT, alphaMap: source.alphaMap, alphaTest: source.alphaTest,
      userData: { tag: "heat" } }));
  }
  return hotGlyphs.get(source);
}

// The address glyphs (stargate-network/graphics/glyphs/glyph-NN.png), each as an alpha map: the
// page serves the repository at its root.
const GLYPHS = 32;
// The ring's tiles (lib/stargate-parts.js ring(): count).
const RING_TILES = 36;
async function glyphMaps() {
  const maps = [];
  for (let n = 1; n <= GLYPHS; n++) {
    const image = await createImageBitmap(await (await fetch(`/stargate-network/graphics/glyphs/glyph-${String(n).padStart(2, "0")}.png`)).blob());
    const canvas = new OffscreenCanvas(image.width, image.height);
    const g = canvas.getContext("2d");
    g.drawImage(image, 0, 0);
    const pixels = g.getImageData(0, 0, image.width, image.height);
    // An alpha map reads green. The icons are a cream fill inside a dark outline; only the fill is
    // the glyph (cut by the whole shape, outline and fill ran together into a blob), so each pixel's
    // alpha counts only where it is bright.
    for (let i = 0; i < pixels.data.length; i += 4) {
      const d = pixels.data, bright = Math.min(1, Math.max(0, ((d[i] + d[i + 1] + d[i + 2]) / 765 - 0.45) / 0.2));
      d[i] = d[i + 1] = d[i + 2] = Math.round(d[i + 3] * bright);
    }
    g.putImageData(pixels, 0, 0);
    maps.push(new THREE.CanvasTexture(canvas));
  }
  return maps;
}

// Added before the lean (lib/stargate-parts.js build() extras): the glyphs on the ring's front face,
// upright along the radius as on the show's gates, evenly round the ring; the deck hides those below it. And the materials that glow.
function heatParts(maps) {
  return (root, m) => {
    root.userData.heatSources = new Set([m.feedSteel]);
    root.userData.vents = m.grating;
    // Across the ring's whole front face, just proud of its rim (lib/stargate-parts.js ring(): the
    // steel rim is RING_DEPTH + 0.04 deep), 0.62 tiles across: on the narrow dial plates alone they
    // were too small to read.
    const face = RING_Z + (RING_DEPTH + 0.04) / 2 + 0.01;
    // One a tile of the ring (36, of 10 degrees; the chevrons stand on the joints), in order
    // clockwise from the top. The four spare tiles are the lowest, under the deck.
    const all = Array.from({ length: RING_TILES }, (_, j) => Math.PI / 2 - (j + 0.5) * 2 * Math.PI / RING_TILES);
    const lowest = new Set([...all].sort((p, q) => Math.sin(p) - Math.sin(q)).slice(0, RING_TILES - maps.length));
    const tiles = all.filter((a) => !lowest.has(a));
    maps.forEach((alphaMap, i) => {
      const a = tiles[i];
      const glyph = new THREE.Mesh(new THREE.PlaneGeometry(0.62, 0.62),
        new THREE.MeshStandardMaterial({ color: 0x000000, alphaMap, alphaTest: 0.5 }));
      glyph.position.set(RING.mid * Math.cos(a), RING.cy + RING.mid * Math.sin(a), face);
      glyph.rotation.z = a - Math.PI / 2;
      glyph.userData.heatOnly = true;
      root.add(glyph);
    });
  };
}

// "heat" is every hot part; "heat-glyphs" the glyphs alone, which the game draws again over the
// heat at a stronger tint so their thin strokes glow as much as the hoses (seen in game screenshots).
function setVariant(root, name) {
  const hotVariant = name === "heat" || name === "heat-glyphs";
  stargate.setVariant(root, hotVariant ? null : name);
  root.traverse((mesh) => {
    if (mesh.userData.heatOnly) mesh.visible = hotVariant;
  });
  if (name === "heat-glyphs") {
    root.traverse((mesh) => {
      if (mesh.userData.heatOnly) mesh.material = hotGlyph(mesh.material);
    });
    return;
  }
  if (name !== "heat") return;
  const { heatSources, vents } = root.userData;
  root.traverse((mesh) => {
    if (!mesh.isMesh || !mesh.visible || mesh.material.transparent) return;
    const source = mesh.userData.original ?? mesh.material;
    // The vents on the side machinery stand above the deck; the deck's own gratings stay cold.
    const glows = mesh.userData.heatOnly || (mesh.geometry?.type === "TubeGeometry" && !mesh.userData.cold) || heatSources?.has(source)
      || (source === vents && mesh.position.y > 0.8);
    if (glows) mesh.material = mesh.userData.heatOnly ? hotGlyph(mesh.material) : hotMaterial(source);
  });
}

const audio = (name) => `repo:stargate-network/resources/audio/stargate-${name}.ogg`;

export default {
  ...stargate,
  export: "stargate-network/graphics/entity/stargate/stargate",
  // Every effect is rendered again, from this model: the sunk veil is cut along the deck.
  reuseEffects: [],
  sounds: {
    states: [{ variants: ["active", "opening", "passage"], enter: audio("open"), leave: audio("close") }],
    cues: [
      { variant: "passage", at: 0, file: audio("depart") },
      { variant: "passage", at: 0.5, file: audio("arrive") }
    ]
  },
  // The construction stages are previewed by their own models (models/sgn-site.js to sgn-stage5.js),
  // so the preview shows only the vanilla reference.
  references: stargate.references.filter((ref) => !ref.model),
  layers: [...stargate.layers, { name: "heat", tag: "heat", variant: "heat", webgl: true, frames: 1, preview: { blend: "additive" } },
    { name: "heat-glyphs", tag: "heat", variant: "heat-glyphs", webgl: true, frames: 1, preview: { blend: "additive" } }],
  setVariant,
  build: async () => {
    const maps = await glyphMaps();
    const boxes = heatPortBoxes(), radio = radioUnits(), heat = heatParts(maps);
    return buildGate({ sunk: true, frost: sgnFrost, extras: (root, m, parts) => {
      boxes(root, m, parts); radio(root, m, parts); heat(root, m, parts);
    } });
  }
};
