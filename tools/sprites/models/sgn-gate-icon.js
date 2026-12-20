// Stargate Network's gate icon: Stargate's (models/stargate-icon.js) with the ring sunk into the deck
// (lib/stargate-parts.js, SUNK), exported into stargate-network/.
import base, { buildIcon } from "./stargate-icon.js";
export default {
  ...base,
  export: "stargate-network/graphics/icons/stargate.png",
  build: () => buildIcon({ sunk: true })
};
