// Draft item icon for Stargate Network: velarium ore, picture 1 for the ground and belts (lib/sgn-velarium-icons.js). A prototype for the user
// to judge, with no export path yet.
//   node render.mjs sgn-velarium-ore-1
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  name: "ore",
  variant: 1,
  references: [
    "base/graphics/icons/iron-ore-1.png",
    "space-age/graphics/icons/tungsten-ore-1.png",
    "space-age/graphics/icons/holmium-ore.png"
  ]
});
