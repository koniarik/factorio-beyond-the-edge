// Stargate Network's half-ring remnants (bte-sgn-remnants-half): what a gate destroyed in stage 3 or 4
// of assembly leaves. Stage 3's own model (models/sgn-stage3.js) wrecked (lib/sgn-wreck.js): its
// towers and the half-built ring fallen round the still open pit, charred, with soot.
// Layers: main and shadow.
//   node render.mjs sgn-ruin-half --blender --samples=64
import base from "./stargate-ruin.js";
import { build } from "../lib/stargate-parts.js";
import { sgnStageOptions } from "../lib/sgn-track.js";
import { wreck } from "../lib/sgn-wreck.js";
export default {
  ...base,
  export: "stargate-network/graphics/entity/remnants/remnants-half",
  async build() {
    return wreck(await build({ state: "stage3", pit: "sides", ...(await sgnStageOptions()) }), { seed: 57, blown: 0.35 });
  }
};
