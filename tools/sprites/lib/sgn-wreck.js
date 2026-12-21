// Wrecks a built Stargate Network gate stage into its remnants (models/sgn-ruin-pit.js and
// sgn-ruin-half.js; picked on 2026-12-21: three wrecks, the pit, the half ring, and the finished gate's
// own, models/sgn-ruin.js). The finished gate's wreck is modelled part by part in lib/stargate-parts.js
// ruin(), which cannot change without making Stargate's frozen sprites stale, so this works on any
// built stage instead.
//
// A built stage is a flat list of meshes in world coordinates (lib/stargate-parts.js lean()), with no
// grouping by part. So the standing parts are grouped by where they stand, in cells about two tiles
// square, and each cell falls as one piece: tipped over about its foot, or blown away, leaving debris.
// What lies on the ground (the floor, the pit, the trench) stays. Every piece is charred, with soot and
// chunks round it, as in the finished gate's wreck.
// Units are tiles; x east, y up, z south.
import * as THREE from "three";
import { random } from "./textures.js";

const TAU = Math.PI * 2;

// A part standing above this height is wrecked; lower ones lie on the ground already.
const STANDING = 0.12;

// `share` of its colour each material keeps: the deck and pit keep less than the parts, so the ground
// is as black as the finished gate's charred slab (seen beside it in the game).
function charred(share) {
  const done = new Map();
  return (material) => {
    if (!done.has(material)) {
      const burnt = material.clone();
      burnt.color?.multiplyScalar(share);
      if (burnt.emissive) burnt.emissive.setHex(0);
      if (burnt.roughness !== undefined) burnt.roughness = Math.min(1, burnt.roughness + 0.25);
      // Without its glow and tag, so no glow or variant layer picks up a wrecked part.
      const { glow, tag, ...userData } = material.userData ?? {};
      burnt.userData = userData;
      done.set(material, burnt);
    }
    return done.get(material);
  };
}

// Soft dark blotches on the ground.
function soot(root, blotches) {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = 128;
  const ctx = canvas.getContext("2d");
  const gradient = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
  // Darker, the soot turned the pit wrecks into black squares beside the finished one (seen in game).
  gradient.addColorStop(0, "rgba(0,0,0,0.72)");
  gradient.addColorStop(0.5, "rgba(0,0,0,0.34)");
  gradient.addColorStop(1, "rgba(0,0,0,0)");
  ctx.fillStyle = gradient;
  ctx.fillRect(0, 0, 128, 128);
  const material = new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(canvas), transparent: true, depthWrite: false });
  for (const [x, z, r, y] of blotches) {
    const plane = new THREE.Mesh(new THREE.PlaneGeometry(r * 2, r * 2), material);
    plane.rotation.x = -Math.PI / 2;
    plane.position.set(x, y, z);
    plane.userData.unshadowed = true;
    plane.renderOrder = 2;
    root.add(plane);
  }
}

/**
 * Wrecks `root` in place. `seed` picks the fall; `blown` is the share of standing cells blown away
 * (the rest tip over); `cell` is the cell size in tiles; `chunks` the debris pieces laid round it.
 */
export function wreck(root, { seed = 1, blown = 0.35, cell = 2.2, chunks = 140 } = {}) {
  const rnd = random(seed);
  const burn = charred(0.4), scorch = charred(0.3);
  root.updateMatrixWorld(true);
  const meshes = [];
  root.traverse((o) => { if (o.isMesh) meshes.push(o); });
  const all = new THREE.Box3();
  const cells = new Map(), long = [];
  for (const mesh of meshes) {
    if (mesh.userData.frozenOnly) mesh.visible = false;
    if (!mesh.visible) continue;
    mesh.geometry.computeBoundingBox();
    const box = mesh.geometry.boundingBox.clone().applyMatrix4(mesh.matrixWorld);
    all.union(box);
    mesh.material = (box.max.y < STANDING ? scorch : burn)(mesh.material);
    if (box.max.y < STANDING) continue;
    const span = Math.max(box.max.x - box.min.x, box.max.z - box.min.z);
    // The hazard tape and other long thin strips: torn away. Felled whole, they flew out past the
    // footprint as rigid sticks (seen in the first draft).
    if (span > 3 && box.max.y - box.min.y < 0.3) { mesh.visible = false; continue; }
    // A part longer than a cell, such as a ring arc, cracks and sags where it stands rather than falls.
    if (span > cell * 1.6) { long.push({ mesh, box }); continue; }
    const c = box.getCenter(new THREE.Vector3());
    const key = `${Math.floor(c.x / cell)},${Math.floor(c.z / cell)}`;
    if (!cells.has(key)) cells.set(key, { meshes: [], box: new THREE.Box3() });
    cells.get(key).meshes.push(mesh);
    cells.get(key).box.union(box);
  }
  const debris = [];
  const centre = all.getCenter(new THREE.Vector3());
  // The long parts: a third blown away, the rest each sagged by 18 to 38 degrees about its own middle
  // and sunk into the pit. Sagged less, the ring's bottom arc still stood whole (seen in a draft).
  for (const { mesh, box } of long) {
    if (rnd() < 0.33) { mesh.visible = false; debris.push(box.getCenter(new THREE.Vector3())); continue; }
    const mid = box.getCenter(new THREE.Vector3());
    const sag = new THREE.Matrix4().makeTranslation(-mid.x, -box.min.y, -mid.z)
      .premultiply(new THREE.Matrix4().makeRotationAxis(new THREE.Vector3(rnd() - 0.5, 0, rnd() - 0.5).normalize(), (18 + rnd() * 20) * Math.PI / 180))
      .premultiply(new THREE.Matrix4().makeTranslation(mid.x, box.min.y - 0.25, mid.z));
    mesh.geometry = mesh.geometry.clone().applyMatrix4(mesh.matrixWorld).applyMatrix4(sag);
    mesh.position.set(0, 0, 0); mesh.rotation.set(0, 0, 0); mesh.scale.set(1, 1, 1);
    mesh.updateMatrix();
  }
  for (const { meshes: group, box } of [...cells.values()].sort((p, q) => p.box.min.x - q.box.min.x || p.box.min.z - q.box.min.z)) {
    const foot = new THREE.Vector3((box.min.x + box.max.x) / 2, Math.max(0, box.min.y), (box.min.z + box.max.z) / 2);
    if (rnd() < blown) {
      for (const mesh of group) mesh.visible = false;
      debris.push(foot);
      continue;
    }
    // Tipped over about its foot by 55 to 85 degrees, and turned a little. It falls inwards, within 70
    // degrees of the footprint's centre, or the towers lay outside the footprint (seen in a draft).
    const inward = Math.atan2(centre.z - foot.z, centre.x - foot.x);
    const fall = inward + (rnd() - 0.5) * 2.4, tip = (55 + rnd() * 30) * Math.PI / 180;
    // Falling towards `fall` turns about the horizontal axis at right angles to it.
    const axis = new THREE.Vector3(Math.sin(fall), 0, -Math.cos(fall));
    const turn = new THREE.Matrix4().makeRotationAxis(axis, tip)
      .premultiply(new THREE.Matrix4().makeRotationY((rnd() - 0.5) * 0.6));
    const move = new THREE.Matrix4().makeTranslation(-foot.x, -foot.y, -foot.z)
      .premultiply(turn).premultiply(new THREE.Matrix4().makeTranslation(foot.x, 0.02, foot.z));
    for (const mesh of group) {
      mesh.geometry = mesh.geometry.clone().applyMatrix4(mesh.matrixWorld).applyMatrix4(move);
      mesh.position.set(0, 0, 0); mesh.rotation.set(0, 0, 0); mesh.scale.set(1, 1, 1);
      mesh.updateMatrix();
      mesh.geometry.computeBoundingBox();
    }
    // Lifted by most of how far it sank below the ground: its lowest 30% stays buried, as a fallen
    // piece digs in.
    let low = Infinity;
    for (const mesh of group) low = Math.min(low, mesh.geometry.boundingBox.min.y);
    const lift = Math.max(0, -low * 0.7);
    // Slid back inside the footprint if it fell past its edge, as a ring section of the half ring
    // did in a draft: remnants are drawn only over the footprint's own ground.
    const fallen = new THREE.Box3();
    for (const mesh of group) fallen.union(mesh.geometry.boundingBox);
    // A piece wider than the footprint (none is today) is centred on it rather than pushed out.
    const inside = (lo, hi, min, max) => hi - lo > max - min ? (min + max - lo - hi) / 2
      : lo < min ? min - lo : hi > max ? max - hi : 0;
    const dx = inside(fallen.min.x, fallen.max.x, all.min.x + 0.3, all.max.x - 0.3);
    const dz = inside(fallen.min.z, fallen.max.z, all.min.z + 0.3, all.max.z - 0.3);
    for (const mesh of group) mesh.geometry.translate(dx, lift, dz);
  }
  // Chunks of the cast body and torn plates, thickest where pieces were blown away.
  const cast = burn(new THREE.MeshStandardMaterial({ color: 0x2b2d30, roughness: 0.9, metalness: 0.2 }));
  // Plates dark as the charred steel round them: lighter, they read as paper (seen in a draft).
  const plate = burn(new THREE.MeshStandardMaterial({ color: 0x55585c, roughness: 0.75, metalness: 0.5 }));
  const size = all.getSize(new THREE.Vector3()), mid = all.getCenter(new THREE.Vector3());
  for (let k = 0; k < chunks; k++) {
    const near = debris.length && rnd() < 0.6 ? debris[Math.floor(rnd() * debris.length)] : null;
    const x = near ? near.x + (rnd() - 0.5) * 2.4 : mid.x + (rnd() - 0.5) * size.x * 1.02;
    const z = near ? near.z + (rnd() - 0.5) * 2.4 : mid.z + (rnd() - 0.5) * size.z * 1.02;
    const mesh = rnd() < 0.55
      ? new THREE.Mesh(new THREE.DodecahedronGeometry(0.08 + rnd() * 0.16, 0), cast)
      : new THREE.Mesh(new THREE.BoxGeometry(0.3 + rnd() * 0.5, 0.04, 0.2 + rnd() * 0.3), plate);
    mesh.position.set(x, 0.06, z);
    mesh.rotation.set((rnd() - 0.5) * 0.8, rnd() * TAU, (rnd() - 0.5) * 0.8);
    root.add(mesh);
  }
  // Soot over the whole deck, darkest where pieces were blown away, as on the finished gate's wreck.
  const blotches = [[mid.x, mid.z, Math.max(size.x, size.z) * 0.36, 0.03]];
  for (let k = 0; k < 12; k++) blotches.push([mid.x + (rnd() - 0.5) * size.x * 0.9, mid.z + (rnd() - 0.5) * size.z * 0.9, 1.8 + rnd() * 1.8, 0.031 + k * 0.0003]);
  for (const p of debris.slice(0, 8)) blotches.push([p.x, p.z, 1.6 + rnd() * 0.8, 0.037]);
  soot(root, blotches);
  return root;
}
