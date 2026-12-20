// Stargate Network's gate: Stargate's model (models/stargate.js) with the ring sunk into the deck
// (lib/stargate-parts.js, SUNK), so its opening meets the deck on one straight line for belts,
// with heat port boxes (lib/sgn-port-boxes.js) on every planet, and with its own frost in
// the frozen pictures (lib/sgn-frost.js), exported into stargate-network/.
import { sgnFrost } from "../lib/sgn-frost.js";
import { heatPortBoxes } from "../lib/sgn-port-boxes.js";
import stargate, { buildGate } from "./stargate.js";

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
  // The construction stages keep Stargate's open pit (stargate-network/PLAN.md), so the preview
  // shows only the vanilla reference.
  references: stargate.references.filter((ref) => !ref.model),
  build: () => buildGate({ sunk: true, frost: sgnFrost, extras: heatPortBoxes() })
};
