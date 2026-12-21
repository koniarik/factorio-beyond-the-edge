// Stargate Network's construction site, the first of six stages: Stargate's (models/stargate-site.js),
// built with the pit bare dirt where the finished deck will lie (lib/stargate-parts.js, PIT; its sides
// covered in stages 3 and 4), and Stargate Network's frost in its frozen picture (lib/sgn-frost.js), so a frozen
// site matches the finished frozen gate.
import { build } from "../lib/stargate-parts.js";
import { SGN_FROZEN_LAYER, sgnStage, sgnStageVariant } from "../lib/sgn-frost.js";
import { sgnStageOptions } from "../lib/sgn-track.js";
import site from "./stargate-site.js";

// The arc of the ring that stands on the site (lib/stargate-parts.js, STATES), for the icicles.
const RING_ARCS = [[225, 315]];

export default {
  ...site,
  layers: [SGN_FROZEN_LAYER],
  setVariant: sgnStageVariant,
  export: "stargate-network/graphics/entity/construction-site/construction-site",
  async build() {
    return sgnStage(await build({ state: "site", pit: "open", ...(await sgnStageOptions()) }), RING_ARCS);
  }
};
