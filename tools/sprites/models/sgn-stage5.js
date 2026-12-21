// Stargate Network's gate under assembly, its last stage: Stargate's (models/stargate-stage5.js), the
// first stage with the hoses, with the finished gate's parts as every stage has them (lib/sgn-track.js
// sgnStageOptions: its hoses plugged into the ring's edge, the turning track at rest, the heat port
// boxes, and the circuit units). Its deck is laid over the pit and its ring sunk into it
// (lib/stargate-parts.js, sunk), as the finished gate's, so the last step adds only the finishing
// details; the earlier stages show the pit as bare dirt, its sides covered in stages 3 and 4 (PIT). Its
// frozen picture has Stargate Network's frost (lib/sgn-frost.js), as the earlier stages' have.
import { build } from "../lib/stargate-parts.js";
import { SGN_FROZEN_LAYER, sgnStage, sgnStageVariant } from "../lib/sgn-frost.js";
import { sgnStageOptions } from "../lib/sgn-track.js";
import stage5 from "./stargate-stage5.js";

export default {
  ...stage5,
  layers: [SGN_FROZEN_LAYER],
  setVariant: sgnStageVariant,
  export: "stargate-network/graphics/entity/assembling/assembling-5",
  // The whole ring stands, so every icicle of the finished gate's arch hangs.
  async build() {
    return sgnStage(await build({ state: "stage5", sunk: true, ...(await sgnStageOptions()) }), [[0, 360]]);
  }
};
