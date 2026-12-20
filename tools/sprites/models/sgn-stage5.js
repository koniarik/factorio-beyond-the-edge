// Stargate Network's gate under assembly, its last stage: Stargate's (models/stargate-stage5.js), the
// first stage with the hoses, with Stargate Network's hoses plugged into the ring's edge and its heat
// port boxes (lib/sgn-port-boxes.js), as on the finished gate. Its ring is not sunk yet: the stages
// keep Stargate's open pit (stargate-network/PLAN.md). The earlier stages have no hoses or boxes, so
// Stargate Network uses Stargate's for them.
import { build } from "../lib/stargate-parts.js";
import { heatPortBoxes } from "../lib/sgn-port-boxes.js";
import stage5 from "./stargate-stage5.js";

export default {
  ...stage5,
  export: "stargate-network/graphics/entity/assembling/assembling-5",
  build() {
    return build({ state: "stage5", edgeHoses: true, extras: heatPortBoxes() });
  }
};
