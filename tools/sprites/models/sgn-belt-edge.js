// The studded edge strip beside Stargate Network's gate conveyor (models/sgn-belt.js): dark steel, a
// tile long, with a cyan stud every half tile as along the gate's track (lib/stargate-parts.js
// laneTrack()). The script (stargate-network/scripts/belts.lua) draws one on each tile of every edge
// of the slots in use, so two slots side by side share the strip between them.
import * as THREE from "three";
import { part } from "../lib/geometry.js";

const CYAN = 0x7fe6ff;

export default {
  tiles: [1, 1],
  height: 0.06,
  elevation: 50,
  frames: 1,
  export: "stargate-network/graphics/entity/belt/gate-belt-edge",
  references: [],
  ground: { file: "factorio:base/graphics/terrain/concrete/refined-concrete.png", y: 0, size: 256, count: 1 },

  build() {
    const root = new THREE.Group();
    const dark = new THREE.MeshStandardMaterial({ color: 0x16191c, metalness: 0.6, roughness: 0.6 });
    const steel = new THREE.MeshStandardMaterial({ color: 0x3b4046, metalness: 0.65, roughness: 0.45 });
    const lip = new THREE.MeshStandardMaterial({ color: 0x6d757d, metalness: 0.7, roughness: 0.4 });
    part(root, new THREE.BoxGeometry(0.19, 0.03, 1), dark, [0, 0.015, 0]);
    part(root, new THREE.BoxGeometry(0.16, 0.025, 1), steel, [0, 0.04, 0]);
    part(root, new THREE.BoxGeometry(0.012, 0.004, 1), lip, [-0.074, 0.054, 0]);
    const stud = new THREE.MeshStandardMaterial({ color: 0x0c2b33, emissive: CYAN, emissiveIntensity: 1.4, roughness: 0.4 });
    stud.userData.glow = { layer: "lights" };
    for (const z of [-0.25, 0.25]) part(root, new THREE.BoxGeometry(0.055, 0.018, 0.14), stud, [0, 0.06, z]);
    return root;
  }
};
