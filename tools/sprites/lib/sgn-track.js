// Stargate Network's turning inner ring (PLAN.md, "Inner glyph ring"; lib/stargate-parts.js TRACK):
// the ring's recessed channel as a track of 33 tiles, picked from two mockups (design A, marked on
// 2026-12-20). Tile k (anticlockwise from the track's own zero) holds glyph k + 1, engraved dark into
// its front plate, so the glyphs show on a cold gate too (marked on 2026-12-20). The last tile holds
// a point of origin, the same on every planet's gate (ORIGIN_GLYPH; one per planet was more detail
// than wanted, 2026-12-20). The finished gate (models/sgn-gate.js) turns it; the construction stages
// (models/sgn-site.js, sgn-stage1.js to sgn-stage5.js) show it at rest.
// @sources stargate-network/graphics/glyphs
import * as THREE from "three";
import { heatPortBoxes } from "./sgn-port-boxes.js";
import { radioUnits } from "./sgn-radio.js";

export const GLYPHS = 32;
export const TRACK = { r0: 4.78, r1: 5.28, tiles: GLYPHS + 1 };
export const TRACK_ORIGIN = GLYPHS;
// The point of origin engraved on every gate's track: Nauvis's (stargate-network/prototypes/glyphs.lua).
const ORIGIN_GLYPH = "origin-2D36";
// How the track turns in the game: TRACK_FRAMES frames a turn, two a tile, anticlockwise as the frame
// rises. At frame 0 the origin's tile is at the top, under the top chevron: the gate's rest.
export const TRACK_FRAMES = 2 * TRACK.tiles;
const TILE = 2 * Math.PI / TRACK.tiles;
export const trackAngle = (frame) => Math.PI / 2 - (TRACK_ORIGIN + 0.5) * TILE + frame * 2 * Math.PI / TRACK_FRAMES;
// The track at rest, for lib/stargate-parts.js build().
export const TRACK_AT_REST = { ...TRACK, angle: trackAngle(0) };
// The glyphs, 0.44 tiles across (the mockups).
const GLYPH_SIZE = 0.44;

// The address glyphs (stargate-network/graphics/glyphs/glyph-NN.png), each as an alpha map: the
// page serves the repository at its root.
// `names` (default the track's: the 32 glyphs, glyph-NN, then ORIGIN_GLYPH) are icon names in that folder.
export async function glyphMaps(names = [...Array.from({ length: GLYPHS }, (_, i) => `glyph-${String(i + 1).padStart(2, "0")}`), ORIGIN_GLYPH]) {
  const maps = [];
  for (const name of names) {
    const image = await createImageBitmap(await (await fetch(`/stargate-network/graphics/glyphs/${name}.png`)).blob());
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

// For lib/stargate-parts.js build() `extras`, after the ring is built: the engraved glyphs on the
// front plates of the track's tiles that stand (root.userData.trackTiles), upright along the radius
// as on the show's gates; the deck hides those below it.
export function trackGlyphs(maps) {
  return (root) => {
    const track = root.userData.track;
    if (!track) return;
    const face = root.userData.trackFace + 0.006, mid = (TRACK.r0 + TRACK.r1) / 2;
    for (const k of root.userData.trackTiles) {
      if (k >= maps.length) continue;
      const a = (k + 0.5) * TILE;
      // `transparent`, or Blender (blender.py) ignores the alpha map and draws a dark square.
      const glyph = new THREE.Mesh(new THREE.PlaneGeometry(GLYPH_SIZE, GLYPH_SIZE),
        new THREE.MeshStandardMaterial({ color: 0x15130f, roughness: 0.9, alphaMap: maps[k], alphaTest: 0.5, transparent: true }));
      glyph.position.set(mid * Math.cos(a), mid * Math.sin(a), face);
      glyph.rotation.z = a - Math.PI / 2;
      glyph.userData.glyph = true;
      track.add(glyph);
    }
  };
}

// What every Stargate Network construction stage adds to Stargate's (models/sgn-site.js, sgn-stage1.js
// to sgn-stage5.js), so each shows the finished gate's parts as far as it stands (marked on game
// screenshots, 2026-12-20: the stages still showed Stargate's details): its styling (no front
// bollards, its hoses; lib/stargate-parts.js NETWORK), the track at rest with its glyphs, and the
// heat port boxes and circuit units, which stand from the site on, as the heat ports and the front
// banks do.
export async function sgnStageOptions() {
  const boxes = heatPortBoxes(), radio = radioUnits(), glyphs = trackGlyphs(await glyphMaps());
  return { network: true, track: TRACK_AT_REST, extras: (root, m, parts) => {
    boxes(root, m, parts); radio(root, m, parts); glyphs(root);
  } };
}
