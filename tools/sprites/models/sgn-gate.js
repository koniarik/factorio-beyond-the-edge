// Stargate Network's gate: Stargate's model (models/stargate.js) with the ring sunk into the deck
// (lib/stargate-parts.js, SUNK), so its opening meets the deck on one straight line for belts,
// with heat port boxes (lib/sgn-port-boxes.js) and radio units (lib/sgn-radio.js) on every planet, and with its own frost in
// the frozen pictures (lib/sgn-frost.js), exported into stargate-network/.
import { sgnFrost } from "../lib/sgn-frost.js";
import * as THREE from "three";
import { heatPortBoxes } from "../lib/sgn-port-boxes.js";
import { radioUnits } from "../lib/sgn-radio.js";
import { turnTrack } from "../lib/stargate-parts.js";
import { glyphMaps, TRACK_AT_REST, TRACK_FRAMES, trackAngle, trackGlyphs } from "../lib/sgn-track.js";
import stargate, { buildGate, lowClip, tagged, topClip } from "./stargate.js";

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

// The materials that glow, for setVariant ("heat").
function heatParts() {
  return (root, m) => {
    root.userData.heatSources = new Set([m.feedSteel]);
    root.userData.vents = m.grating;
  };
}

// The track's own pictures: "track" and "track-top" draw it below and above the ring's centre line,
// as the gate's body and top companion are split; "track-heat" its glyphs alone, glowing, whole as
// the heat layer is, which the game draws over the heat layer untinted, with a light copy, so their
// thin strokes glow as much as the hoses (seen in game screenshots). Everywhere else the
// track stays out of the gate's pictures (the script draws it over them), except where it stands
// still: the frozen pictures, at rest, and the shadow.
const TRACK_PICTURES = { "track": ["track", lowClip], "track-top": ["track-top", topClip] };
const TRACK_HEAT = { "track-heat": null };
const STILL = new Set(["frost", "top-frozen", "shadow"]);
const hotTrackGlyphs = new Map();
function hotTrackGlyph(source, clip) {
  const key = `${source.uuid}:${clip === topClip}`;
  if (!hotTrackGlyphs.has(key)) {
    hotTrackGlyphs.set(key, new THREE.MeshBasicMaterial({ color: GLYPH_HOT, alphaMap: source.alphaMap, alphaTest: source.alphaTest,
      clippingPlanes: clip, userData: { tag: "heat" } }));
  }
  return hotTrackGlyphs.get(key);
}

// "heat" is every hot part but the glyphs, which turn with the track (track-heat).
function setVariant(root, name) {
  const trackVariant = name in TRACK_PICTURES || name in TRACK_HEAT;
  root.userData.turning = trackVariant;
  stargate.setVariant(root, name === "heat" || trackVariant ? null : name);
  const meshes = root.userData.trackMeshes ?? [];
  for (const mesh of meshes) {
    mesh.visible = trackVariant || STILL.has(name) || !(name === null || name === "top" || /^base-/.test(name ?? ""));
    const source = mesh.userData.original ?? mesh.material;
    if (name in TRACK_PICTURES) mesh.material = tagged(source, ...TRACK_PICTURES[name]);
    else if (name in TRACK_HEAT) mesh.material = mesh.userData.glyph ? hotTrackGlyph(source, TRACK_HEAT[name]) : source;
  }
  if (name !== "heat") return;
  const { heatSources, vents } = root.userData;
  root.traverse((mesh) => {
    if (!mesh.isMesh || !mesh.visible || mesh.material.transparent) return;
    const source = mesh.userData.original ?? mesh.material;
    // The vents on the side machinery stand above the deck; the deck's own gratings stay cold.
    if (mesh.userData.trackBase) return;
    const glows = (mesh.geometry?.type === "TubeGeometry" && !mesh.userData.cold) || heatSources?.has(source)
      || (source === vents && mesh.position.y > 0.8);
    if (glows) mesh.material = hotMaterial(source);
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
    // The track turns a whole turn over its frames (animate); the game steps them by script.
    // Exported in 32-pixel pieces (render.js pieceSheet): the band covers 8 % of each frame. Rendered
    // by WebGL, in seconds: in Blender its 66 frames took most of a 24-minute export.
    ...["track", "track-top"].map((name) => ({ name, tag: name, variant: name, webgl: true, frames: TRACK_FRAMES, pieces: 32, preview: {} })),
    { name: "track-heat", tag: "heat", variant: "track-heat", webgl: true, frames: TRACK_FRAMES, pieces: 32,
      preview: { blend: "additive" } }],
  shadowVariant: "shadow",
  setVariant,
  // `t` runs 0 to 1 over a layer's frames: in the track's own layers the track turns once, from its
  // rest (trackAngle); in every other layer it stays at rest.
  animate(root, t) {
    stargate.animate?.(root, t);
    const frame = root.userData.turning ? t * TRACK_FRAMES : 0;
    if (root.userData.trackFrame === frame) return;
    root.userData.trackFrame = frame;
    turnTrack(root, trackAngle(frame));
  },
  build: async () => {
    const boxes = heatPortBoxes(), radio = radioUnits(), heat = heatParts(), glyphs = trackGlyphs(await glyphMaps());
    return buildGate({ sunk: true, frost: sgnFrost, track: TRACK_AT_REST, extras: (root, m, parts) => {
      boxes(root, m, parts); radio(root, m, parts); heat(root, m, parts); glyphs(root);
    } });
  }
};
