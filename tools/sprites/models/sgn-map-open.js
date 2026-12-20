// Stargate Network's open map marker: Stargate's (models/stargate-map-open.js) with the ring sunk into the deck
// (lib/stargate-parts.js, SUNK), exported into stargate-network/.
import base from "./stargate-map-open.js";
import { buildIcon } from "./stargate-icon.js";
export default {
  ...base,
  export: "stargate-network/graphics/map/stargate-map-open.png",
  build: () => buildIcon({ veil: true, sunk: true })
};
