// Stargate Network's pit remnants (bte-sgn-remnants-pit): what a destroyed construction site, or a
// gate in stage 1 or 2 of assembly, leaves. The site's own model (models/sgn-site.js) wrecked
// (lib/sgn-wreck.js): the deck round the open pit, the ring's bottom arc and the racks tipped over or
// blown apart, charred, with soot. Layers: main and shadow.
//   node render.mjs sgn-ruin-pit --blender --samples=64
import base from "./stargate-ruin.js";
import { build } from "../lib/stargate-parts.js";
import { sgnStageOptions } from "../lib/sgn-track.js";
import { wreck } from "../lib/sgn-wreck.js";
export default {
  ...base,
  export: "stargate-network/graphics/entity/remnants/remnants-pit",
  async build() {
    return wreck(await build({ state: "site", pit: "open", ...(await sgnStageOptions()) }), { seed: 31, blown: 0.4 });
  }
};
