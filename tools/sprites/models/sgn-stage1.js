// Stargate Network's gate under assembly, stage 2 of 6: Stargate's (models/stargate-stage1.js), built
// the same, with Stargate Network's frost in its frozen picture (lib/sgn-frost.js), so a frozen gate
// under assembly matches the finished frozen gate. The main and shadow pictures are Stargate's.
import { build } from "../lib/stargate-parts.js";
import { SGN_FROZEN_LAYER, sgnStage, sgnStageVariant } from "../lib/sgn-frost.js";
import stage1 from "./stargate-stage1.js";

// The arcs of the ring that stand in this stage (lib/stargate-parts.js, STATES), for the icicles.
const RING_ARCS = [[205, 335]];

export default {
  ...stage1,
  layers: [SGN_FROZEN_LAYER],
  setVariant: sgnStageVariant,
  export: "stargate-network/graphics/entity/assembling/assembling-1",
  async build() {
    return sgnStage(await build({ state: "stage1" }), RING_ARCS);
  }
};
