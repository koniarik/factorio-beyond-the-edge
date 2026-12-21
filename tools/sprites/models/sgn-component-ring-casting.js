// Draft item icon for Stargate Network: the ring casting (lib/sgn-component-icons.js). A prototype for the
// user to judge, with no export path yet.
//   node render.mjs sgn-component-ring-casting
import { componentIcon } from "../lib/sgn-component-icons.js";

export default componentIcon({
  name: "ring-casting",
  view: { elevation: 22, yaw: -32 },
  references: [
    "base/graphics/icons/low-density-structure.png",
    "space-age/graphics/icons/tungsten-plate.png",
    "base/graphics/icons/steel-plate.png"
  ]
});
