// Draft item icon for Stargate Network: the control module (lib/sgn-component-icons.js). A prototype for the
// user to judge, with no export path yet.
//   node render.mjs sgn-component-control-module
import { componentIcon } from "../lib/sgn-component-icons.js";

export default componentIcon({
  name: "control-module",
  view: { elevation: 40, yaw: 30 },
  references: [
    "base/graphics/icons/processing-unit.png",
    "base/graphics/icons/speed-module.png",
    "base/graphics/icons/radar.png"
  ]
});
