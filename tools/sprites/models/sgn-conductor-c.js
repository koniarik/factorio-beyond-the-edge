// Draft item icon for Stargate Network's velarium conductor, draft C: the cable section
// (lib/sgn-conductor-icons.js). A prototype for the user to judge, with no export path yet.
//   node render.mjs sgn-conductor-c
import { conductorIcon } from "../lib/sgn-conductor-icons.js";

export default conductorIcon({
  draft: "c",
  references: [
    "space-age/graphics/icons/superconductor.png",
    "base/graphics/icons/copper-cable.png",
    "base/graphics/icons/battery.png"
  ]
});
