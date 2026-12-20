// Stargate Network's circuit units (stargate-network/scripts/radio.lua, prototypes/radio.lua): one on
// each side's edge column of the gate, drawn in the gate's own picture. The west unit is the gate's own
// (its red post the control input, its green post the status output), the east one its radio (its red
// post Transmit, its green post Receive). The engine's selectable ends stand at the two posts. Passed
// to lib/stargate-parts.js build() as part of `extras` by models/sgn-gate.js.
//
// A battered cast iron console on a plinth, 1 by 2 tiles along the side, in the gate's own iron, with a
// steel lid and a vent, and a conduit back into the machinery. Two posts stand on top, one behind the
// other, like the game's combinator terminals (base/graphics/entity/combinator/): a red-capped post at
// the back and a green-capped one at the front. Each takes both wire colours.
import * as THREE from "three";
import { part } from "./geometry.js";
import { batteredBox } from "./stargate-parts.js";

// In tiles from the gate's centre (x east, z south). Kept in step with scripts/radio.lua: SIDE_X, and
// its ends at CENTER_Z - END and CENTER_Z + END.
// Half a tile further forward than first drawn: its back end met the connection stub of the side's
// front heat port (prototypes/entities.lua, at 3.5 south of the centre) on a heated gate (marked on
// game screenshots), and the console's hoses pass behind it (lib/stargate-parts.js).
export const SIDE_X = 6.5, CENTER_Z = 5.4, END = 0.68;
const RED = 0xc8281e, GREEN = 0x2fa83a;

function insulator(colour) {
  return new THREE.MeshStandardMaterial({ color: colour, roughness: 0.45, metalness: 0.1 });
}

export function radioUnits() {
  return (root, m, { GROUND }) => {
    const red = insulator(RED), green = insulator(GREEN);
    // Greyer and more worn than white: the game's insulator discs read as weathered metal.
    const porcelain = new THREE.MeshStandardMaterial({ color: 0x9d9b94, roughness: 0.55, metalness: 0.45 });
    for (const side of [-1, 1]) {
      const g = new THREE.Group();
      g.position.set(side * SIDE_X, GROUND, CENTER_Z);
      root.add(g);
      part(g, new THREE.BoxGeometry(0.9, 0.12, 1.86), m.castDark, [0, 0.06, 0]);
      part(g, batteredBox(0.78, 1.7, 0.66, 1.56, 0.5), m.castDark, [0, 0.12, 0]);
      part(g, new THREE.BoxGeometry(0.7, 0.05, 1.6), m.steel, [0, 0.64, 0]);
      for (const dz of [-0.25, -0.1, 0.05, 0.2]) part(g, new THREE.BoxGeometry(0.4, 0.02, 0.06), m.castDark, [0, 0.675, dz]);
      // The conduit into the machinery, on the inner side.
      part(g, new THREE.BoxGeometry(0.3, 0.22, 0.5), m.steel, [-side * 0.5, 0.25, 0]);
      // Two posts on top, one behind the other, built as the game's combinator terminals are: a
      // stack of ribbed insulator discs on a steel foot, a coloured collar near the top, and a silver
      // rounded knob. Red at the back, green at the front.
      for (const [dz, mat] of [[-END, red], [END, green]]) {
        part(g, new THREE.CylinderGeometry(0.075, 0.09, 0.06, 12), m.steel, [0, 0.695, dz]);
        for (let k = 0; k < 4; k++) {
          part(g, new THREE.CylinderGeometry(0.062, 0.062, 0.035, 14), porcelain, [0, 0.75 + k * 0.05, dz]);
          part(g, new THREE.CylinderGeometry(0.044, 0.044, 0.02, 10), m.silver, [0, 0.775 + k * 0.05, dz]);
        }
        part(g, new THREE.CylinderGeometry(0.085, 0.085, 0.035, 16), mat, [0, 0.95, dz]);
        part(g, new THREE.SphereGeometry(0.06, 14, 10, 0, Math.PI * 2, 0, Math.PI / 2), m.silver, [0, 0.968, dz]);
      }
    }
  };
}
