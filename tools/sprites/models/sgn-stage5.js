// Stargate Network's gate under assembly, its last stage: Stargate's (models/stargate-stage5.js), the
// first stage with the hoses, with Stargate Network's hoses plugged into the ring's edge and its heat
// port boxes (lib/sgn-port-boxes.js), as on the finished gate. Its ring is not sunk yet: the stages
// keep Stargate's open pit (stargate-network/PLAN.md). Its frozen picture has Stargate Network's
// frost (lib/sgn-frost.js), as the earlier stages' have (models/sgn-site.js, sgn-stage1.js to
// sgn-stage4.js), which are otherwise Stargate's: they have no hoses or boxes.
import { build } from "../lib/stargate-parts.js";
import { SGN_FROZEN_LAYER, sgnStage, sgnStageVariant } from "../lib/sgn-frost.js";
import { heatPortBoxes } from "../lib/sgn-port-boxes.js";
import stage5 from "./stargate-stage5.js";

export default {
  ...stage5,
  layers: [SGN_FROZEN_LAYER],
  setVariant: sgnStageVariant,
  export: "stargate-network/graphics/entity/assembling/assembling-5",
  // The whole ring stands, so every icicle of the finished gate's arch hangs.
  async build() {
    return sgnStage(await build({ state: "stage5", edgeHoses: true, extras: heatPortBoxes() }), [[0, 360]]);
  }
};
