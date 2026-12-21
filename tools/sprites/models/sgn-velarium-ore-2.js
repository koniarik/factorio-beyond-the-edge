// Draft item icon for Stargate Network: velarium ore, picture 2 for the ground and belts (lib/sgn-velarium-icons.js). A prototype for the user
// to judge, with no export path yet.
//   node render.mjs sgn-velarium-ore-2
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  name: "ore",
  variant: 2,
  references: [
    "base/graphics/icons/iron-ore-2.png",
    "space-age/graphics/icons/tungsten-ore-2.png",
    "space-age/graphics/icons/holmium-ore.png"
  ]
});
