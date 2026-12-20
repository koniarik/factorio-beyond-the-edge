// Stargate Network's heat port boxes: where heat pipes meet the gate at its heat ports
// (stargate-network/prototypes/entities.lua, PORTS of bte-sgn-heat-store). The engine draws the
// nuclear reactor's own connection patch at each side and front port (a stub of heat pipe when one is
// joined, its capped end when not); these plain iron boxes, built into the gate's model so they lean
// and frost with it, give that patch something to run into, as the reactor's junction boxes do.
// Passed to lib/stargate-parts.js build() as `extras` by models/sgn-gate.js, so every planet's gate
// has them.
import * as THREE from "three";
import { part } from "./geometry.js";

// The ports that get a box, in tiles from the building's centre (PORTS less the gate's origin, which
// is one tile north-west of its centre), and the way each faces (radians about the vertical: 0 faces
// south, out of the front). Keep in step with PORTS. Three of the four ports along each side, which
// sit a tile further back than an even spread; the third (z 0.5) is inside the side fan housing, which
// the patch runs into instead. The front-left port; the front-right one's patch runs into the raised
// base of the capacitor bank there. The back ports have none: they draw no patch.
export const PORT_BOXES = [
  ...[-5.5, -2.5, 3.5].flatMap((z) => [{ x: -6.5, z, turn: -Math.PI / 2 }, { x: 6.5, z, turn: Math.PI / 2 }]),
  { x: -5.5, z: 6.5, turn: 0 },
];
// The box, in tiles: its width across the port, how far it reaches in from the port tile's middle,
// its face (just past the middle, where the reactor's patch ends), and its height. On the front the
// patch's stub is shorter and the machinery stands back from it, and a full box covered the console's
// vent grille (seen in graphics screenshots), so the front box is a low plinth reaching out to the
// stub's end.
const BOX = { width: 0.8, back: -0.5, face: 0.06, height: 0.75 };
const FRONT = { width: 0.7, back: 0.0, face: 0.36, height: 0.34 };

export function heatPortBoxes() {
  return (root, m, { GROUND }) => {
    for (const box of PORT_BOXES) {
      const size = box.turn === 0 ? FRONT : BOX;
      const depth = size.face - size.back;
      const mid = (size.face + size.back) / 2;
      const g = new THREE.Group();
      g.position.set(box.x, GROUND, box.z);
      g.rotation.y = box.turn;
      root.add(g);
      part(g, new THREE.BoxGeometry(size.width, size.height, depth), m.castDark, [0, size.height / 2, mid]);
      part(g, new THREE.BoxGeometry(size.width + 0.06, 0.06, depth + 0.06), m.steel, [0, size.height, mid]);
    }
  };
}
