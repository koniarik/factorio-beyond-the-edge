// Stargate Network's dialing console remnants (bte-sgn-dhd-remnants): what a destroyed console leaves.
// The drum (lib/sgn-dhd.js) wrecked as the gate's remnants are (lib/stargate-parts.js ruin()): the drum
// crushed to a stump with the dial askew on top, sixteen keys and a rim lens gone from the dial, a
// buttress knocked flat, key caps and chunks of the body on the ground, soot round it, and every piece
// charred. Nothing lights or glows.
// Layers: main and shadow.
//   node render.mjs sgn-dhd-ruin --blender --samples=64
import * as THREE from "three";
import { part } from "../lib/geometry.js";
import { dhdModel } from "../lib/sgn-dhd.js";
import { random } from "../lib/textures.js";

const TAU = Math.PI * 2, DEG = Math.PI / 180;
const model = dhdModel(null);

// The one part of `parts` that `test` picks, or a loud failure: a silent miss or a second match would
// wreck the wrong part if lib/sgn-dhd.js changes.
function one(parts, test, what) {
  const found = parts.filter(test);
  if (found.length !== 1) throw new Error(`sgn-dhd-ruin: expected one ${what}, found ${found.length}`);
  return found[0];
}

// A burnt copy of each material, darkened and without its glow, so no glow layer can pick it up.
function charred() {
  const done = new Map();
  return (material) => {
    if (!done.has(material)) {
      const burnt = material.clone();
      // The pale glyph inlays and the glass get a soot colour of their own: darkened by the same share,
      // the inlays still read as new on the black wreck (seen in drafts).
      burnt.color?.multiplyScalar(0.42);
      if (material.alphaMap) burnt.color.setHex(0x3a332a);
      if (material.userData?.glow?.layer === "dome") burnt.color?.setHex(0x0d1418);
      if (burnt.roughness !== undefined) burnt.roughness = Math.min(1, burnt.roughness + 0.25);
      const { glow, tag, ...userData } = material.userData ?? {};
      burnt.userData = userData;
      done.set(material, burnt);
    }
    return done.get(material);
  };
}

// A soft dark blotch on the ground, as under the gate's remnants.
function soot(root, radius) {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = 128;
  const ctx = canvas.getContext("2d");
  const gradient = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
  gradient.addColorStop(0, "rgba(0,0,0,0.7)");
  gradient.addColorStop(0.55, "rgba(0,0,0,0.35)");
  gradient.addColorStop(1, "rgba(0,0,0,0)");
  ctx.fillStyle = gradient;
  ctx.fillRect(0, 0, 128, 128);
  const plane = new THREE.Mesh(new THREE.PlaneGeometry(radius * 2, radius * 2),
    new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(canvas), transparent: true, depthWrite: false }));
  plane.rotation.x = -Math.PI / 2;
  plane.position.y = 0.004;
  plane.userData.unshadowed = true;
  root.add(plane);
}

export default {
  ...model,
  // Only main and shadow: no lights, heat, or frozen picture for a wreck. render.js always calls
  // setVariant(null), and the console's own would restore every material and unhide the lost keys and
  // lens, so this one does nothing.
  layers: [],
  variants: [],
  setVariant() {},
  export: "stargate-network/graphics/entity/dhd/dhd-remnants",
  references: [
    { label: "Vanilla accumulator remnants (2x2)", tiles: [2, 2], layers: [
      { file: "factorio:base/graphics/entity/accumulator/remnants/accumulator-remnants.png", width: 172, height: 146, shift: [2.5 / 32, 3.5 / 32], blend: "normal" }
    ] },
    ...model.references
  ],

  async build() {
    const root = await model.build();
    const rnd = random(1717);
    const burn = charred();
    // The keys blown out: hidden on the dial, with a cap and glyph each.
    const lost = new Set();
    while (lost.size < 16) lost.add(Math.floor(rnd() * 32));
    const head = one(root.children, (child) => child.isGroup && Math.abs(child.rotation.x) > 0.1, "tilted dial");
    const buttress = one(root.children, (child) => child.isGroup && child.position.x > 0.5 && child.position.z > 0.5,
      "south-east buttress");
    root.traverse((mesh) => {
      if (!mesh.isMesh) return;
      if (mesh.userData.frozenOnly) { mesh.visible = false; return; }
      if (mesh.userData.key !== undefined && lost.has(mesh.userData.key)) mesh.visible = false;
      // One rim lens gone.
      if (mesh.userData.chevron === 3) mesh.visible = false;
      mesh.material = burn(mesh.material);
    });
    // The drum crushed to a stump: its cast body under the dial, at under half its height.
    const body = one(root.children, (child) => child.isMesh && child.geometry.type === "CylinderGeometry"
      && child.geometry.parameters.height > 0.3, "drum body");
    // Its foot stays where it stood.
    body.scale.y = 0.4;
    body.position.y -= body.geometry.parameters.height * 0.6 / 2;
    // The dial, fallen onto the stump askew and slid off its south-west side. Tipped up as it stood,
    // it read as a damaged console rather than a wreck; laid beside the drum, the drum hid it (both
    // seen in drafts).
    head.rotation.set(-Math.PI / 2 + 24 * DEG, 6 * DEG, 17 * DEG, "XYZ");
    head.position.set(-0.22, 0.47, 0.3);
    // The south-east buttress knocked over, lying out on the ground.
    buttress.rotation.set(0, Math.PI / 4 + 0.5, -78 * DEG, "XYZ");
    buttress.position.set(0.98, 0.12, 0.74);

    // The lost keys and the lens, lying round the footing.
    const cap = burn(new THREE.MeshStandardMaterial({ color: 0x23272b, roughness: 0.8, metalness: 0.3 }));
    const lens = burn(new THREE.MeshStandardMaterial({ color: 0x54200e, roughness: 0.3, metalness: 0 }));
    for (let k = 0; k < 9; k++) {
      const a = rnd() * TAU, r = 1.0 + rnd() * 0.4;
      part(root, new THREE.BoxGeometry(0.16 + rnd() * 0.06, 0.05, 0.12 + rnd() * 0.05), cap,
        [Math.cos(a) * r, 0.02, Math.sin(a) * r * 0.9], [rnd() * 0.5 - 0.25, rnd() * TAU, rnd() * 0.5 - 0.25]);
    }
    part(root, new THREE.BoxGeometry(0.14, 0.03, 0.12), lens, [-0.98, 0.02, 0.55], [0.2, 0.7, 0.1]);
    // Chunks of the cast body.
    const cast = burn(new THREE.MeshStandardMaterial({ color: 0x2a2c2e, roughness: 0.9 }));
    for (let k = 0; k < 6; k++) {
      const a = rnd() * TAU, r = 0.95 + rnd() * 0.35, s = 0.07 + rnd() * 0.06;
      part(root, new THREE.DodecahedronGeometry(s, 0), cast, [Math.cos(a) * r, s * 0.4, Math.sin(a) * r * 0.9],
        [rnd() * TAU, rnd() * TAU, rnd() * TAU]);
    }
    soot(root, 1.45);
    return root;
  }
};
