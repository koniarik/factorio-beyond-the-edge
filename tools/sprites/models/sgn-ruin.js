// Stargate Network's remnants: Stargate's (models/stargate-ruin.js) with the ring sunk into the deck
// (lib/stargate-parts.js, SUNK), exported into stargate-network/.
import base from "./stargate-ruin.js";
import { build } from "../lib/stargate-parts.js";
export default {
  ...base,
  export: "stargate-network/graphics/entity/remnants/remnants",
  build: () => build({ state: "ruin", sunk: true })
};
