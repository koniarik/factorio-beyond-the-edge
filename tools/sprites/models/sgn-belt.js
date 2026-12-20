// Stargate Network's gate conveyor: the belt a belt slot runs inside the gate (stargate-network/
// scripts/belts.lua), drawn over the gate's floor on each of the slot's tiles in place of the player's
// belt. One design for every belt tier: it moves at the speed of the belt that feeds the slot.
//
// Dark steel slats over a dark bed, with a cyan chevron every tile pointing the way it runs (north),
// 0.82 tiles wide between the studded edge strips (models/sgn-belt-edge.js) the script draws beside it.
// The surface is one painted picture of a tile, scrolled: over the FRAMES frames of one loop it moves
// exactly one tile north, and its pattern (slats every sixth of a tile, alternating shades, so a third;
// one chevron a tile) repeats every tile, so every tile of a slot shows the same frame and the tiles
// join without a seam. The game plays it at belt_speed * FRAMES frames a tick, so the slats move as
// fast as the items on them. A south slot draws it turned half round.
import * as THREE from "three";
import { part } from "../lib/geometry.js";

export const FRAMES = 32;
const WIDTH = 0.82;
const CYAN = 0x7fe6ff;
// The painted tile: PX texels across the surface's width and PX along its tile of length.
const PX = 240;
const SLAT = PX / 6;

function paint(kind) {
  const canvas = new OffscreenCanvas(PX, PX);
  const g = canvas.getContext("2d");
  if (kind === "colour") {
    g.fillStyle = "#0f1113";
    g.fillRect(0, 0, PX, PX);
    for (let k = 0; k < 6; k++) {
      const y = k * SLAT;
      g.fillStyle = k % 2 ? "#2b3035" : "#353b41";
      g.fillRect(6, y + 3, PX - 12, SLAT - 9);
      g.fillStyle = "rgba(255,255,255,0.10)";
      g.fillRect(6, y + 3, PX - 12, 2);
      g.fillStyle = "rgba(0,0,0,0.35)";
      g.fillRect(6, y + SLAT - 8, PX - 12, 2);
      // Bolt heads at both ends of each slat.
      g.fillStyle = "#5b6269";
      for (const x of [16, PX - 16]) {
        g.beginPath(); g.arc(x, y + SLAT / 2 - 2, 3.2, 0, Math.PI * 2); g.fill();
      }
    }
  } else if (kind === "bump") {
    g.fillStyle = "#000";
    g.fillRect(0, 0, PX, PX);
    for (let k = 0; k < 6; k++) {
      g.fillStyle = "#c8c8c8";
      g.fillRect(6, k * SLAT + 3, PX - 12, SLAT - 9);
    }
  }
  if (kind === "colour" || kind === "glow") {
    // The chevron, pointing north (up the picture), in the tile's middle.
    if (kind === "glow") {
      g.fillStyle = "#000";
      g.fillRect(0, 0, PX, PX);
    }
    g.strokeStyle = kind === "glow" ? "#fff" : "#2d6f80";
    g.lineWidth = 14;
    g.lineCap = "round";
    g.lineJoin = "round";
    g.beginPath();
    g.moveTo(PX / 2 - 52, PX / 2 + 34);
    g.lineTo(PX / 2, PX / 2 - 18);
    g.lineTo(PX / 2 + 52, PX / 2 + 34);
    g.stroke();
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.wrapS = THREE.ClampToEdgeWrapping;
  texture.wrapT = THREE.RepeatWrapping;
  if (kind !== "bump") texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 8;
  return texture;
}

export default {
  tiles: [1, 1],
  height: 0.05,
  elevation: 50,
  frames: FRAMES,
  loop: FRAMES,
  // At a fast belt's 0.0625 tiles a tick: a tile every 16 ticks.
  fps: FRAMES * 60 / 16,
  export: "stargate-network/graphics/entity/belt/gate-belt",
  references: [],
  ground: { file: "factorio:base/graphics/terrain/concrete/refined-concrete.png", y: 0, size: 256, count: 1 },

  build() {
    const root = new THREE.Group();
    const maps = { colour: paint("colour"), bump: paint("bump"), glow: paint("glow") };
    const material = new THREE.MeshStandardMaterial({
      map: maps.colour, bumpMap: maps.bump, bumpScale: 2, emissive: CYAN, emissiveMap: maps.glow, emissiveIntensity: 1.4,
      metalness: 0.55, roughness: 0.55
    });
    // The picture is the plane's own: part() would give a mapped material world UVs.
    material.userData.keepUV = true;
    material.userData.glow = { layer: "lights" };
    const plane = part(root, new THREE.PlaneGeometry(WIDTH, 1), material, [0, 0.012, 0], [-Math.PI / 2, 0, 0]);
    plane.userData.noCastShadow = true;
    root.userData = { maps };
    return root;
  },

  // `t` runs 0 to 1 over the loop: the surface moves t tiles north. The plane's v runs north, and a
  // texture shifted by -t in v shows its content t further along it.
  animate(root, t) {
    for (const map of Object.values(root.userData.maps)) map.offset.y = -t;
  }
};
