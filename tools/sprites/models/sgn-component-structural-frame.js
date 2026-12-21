// Draft item icon for Stargate Network: the structural frame (lib/sgn-component-icons.js). A prototype for the
// user to judge, with no export path yet.
//   node render.mjs sgn-component-structural-frame
import { componentIcon } from "../lib/sgn-component-icons.js";

export default componentIcon({
  name: "structural-frame",
  view: { elevation: 32, yaw: 32 },
  references: [
    "base/graphics/icons/steel-plate.png",
    "base/graphics/icons/low-density-structure.png",
    "base/graphics/icons/flying-robot-frame.png"
  ]
});
