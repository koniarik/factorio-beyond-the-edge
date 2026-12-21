// Draft item icon for Stargate Network: crude velarium (lib/sgn-velarium-icons.js). A prototype for the user
// to judge, with no export path yet.
//   node render.mjs sgn-velarium-crude
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  name: "crude",
  references: [
    "base/graphics/icons/iron-plate.png",
    "space-age/graphics/icons/tungsten-plate.png",
    "base/graphics/icons/steel-plate.png"
  ]
});
