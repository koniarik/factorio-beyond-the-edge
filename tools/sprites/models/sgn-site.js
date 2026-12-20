// Stargate Network's construction site, the first of six stages: Stargate's (models/stargate-site.js),
// built the same, with Stargate Network's frost in its frozen picture (lib/sgn-frost.js), so a frozen
// site matches the finished frozen gate. The main and shadow pictures are Stargate's.
import { build } from "../lib/stargate-parts.js";
import { SGN_FROZEN_LAYER, sgnStage, sgnStageVariant } from "../lib/sgn-frost.js";
import site from "./stargate-site.js";

// The arc of the ring that stands on the site (lib/stargate-parts.js, STATES), for the icicles.
const RING_ARCS = [[225, 315]];

export default {
  ...site,
  layers: [SGN_FROZEN_LAYER],
  setVariant: sgnStageVariant,
  export: "stargate-network/graphics/entity/construction-site/construction-site",
  async build() {
    return sgnStage(await build({ state: "site" }), RING_ARCS);
  }
};
