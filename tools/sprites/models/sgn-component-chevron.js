// Draft item icon for Stargate Network: the chevron (lib/sgn-component-icons.js). A prototype for the
// user to judge, with no export path yet.
//   node render.mjs sgn-component-chevron
import { componentIcon } from "../lib/sgn-component-icons.js";

export default componentIcon({
  name: "chevron",
  view: { elevation: 10, yaw: 18 },
  references: [
    "base/graphics/icons/small-lamp.png",
    "base/graphics/icons/electric-engine-unit.png",
    "base/graphics/icons/processing-unit.png"
  ]
});
