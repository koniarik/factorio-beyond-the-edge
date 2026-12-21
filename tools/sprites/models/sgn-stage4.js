// Stargate Network's gate under assembly, stage 5 of 6: Stargate's (models/stargate-stage4.js), built
// with the pit bare dirt where the finished deck will lie (lib/stargate-parts.js, PIT; its sides
// covered in stages 3 and 4), and Stargate Network's frost in its frozen picture (lib/sgn-frost.js), so a frozen gate
// under assembly matches the finished frozen gate.
import { build } from "../lib/stargate-parts.js";
import { SGN_FROZEN_LAYER, sgnStage, sgnStageVariant } from "../lib/sgn-frost.js";
import { sgnStageOptions } from "../lib/sgn-track.js";
import stage4 from "./stargate-stage4.js";

// The arcs of the ring that stand in this stage (lib/stargate-parts.js, STATES), for the icicles.
const RING_ARCS = [[115, 425]];

export default {
  ...stage4,
  layers: [SGN_FROZEN_LAYER],
  setVariant: sgnStageVariant,
  export: "stargate-network/graphics/entity/assembling/assembling-4",
  async build() {
    return sgnStage(await build({ state: "stage4", pit: "sides", ...(await sgnStageOptions()) }), RING_ARCS);
  }
};
