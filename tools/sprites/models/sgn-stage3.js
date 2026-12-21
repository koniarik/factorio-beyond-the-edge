// Stargate Network's gate under assembly, stage 4 of 6: Stargate's (models/stargate-stage3.js), built
// with the pit bare dirt where the finished deck will lie (lib/stargate-parts.js, PIT; its sides
// covered from this stage on), and Stargate Network's frost in its frozen picture (lib/sgn-frost.js), so a frozen gate
// under assembly matches the finished frozen gate.
import { build } from "../lib/stargate-parts.js";
import { SGN_FROZEN_LAYER, sgnStage, sgnStageVariant } from "../lib/sgn-frost.js";
import { sgnStageOptions } from "../lib/sgn-track.js";
import stage3 from "./stargate-stage3.js";

// The arcs of the ring that stand in this stage (lib/stargate-parts.js, STATES), for the icicles.
const RING_ARCS = [[150, 390]];

export default {
  ...stage3,
  layers: [SGN_FROZEN_LAYER],
  setVariant: sgnStageVariant,
  export: "stargate-network/graphics/entity/assembling/assembling-3",
  async build() {
    return sgnStage(await build({ state: "stage3", pit: "sides", ...(await sgnStageOptions()) }), RING_ARCS);
  }
};
