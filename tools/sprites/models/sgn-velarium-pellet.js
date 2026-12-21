// Draft item icon for Stargate Network: the velarium pellet (lib/sgn-velarium-icons.js). A prototype for the user
// to judge, with no export path yet.
//   node render.mjs sgn-velarium-pellet
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  name: "pellet",
  references: [
    "base/graphics/icons/uranium-fuel-cell.png",
    "base/graphics/icons/uranium-235.png",
    "space-age/graphics/icons/supercapacitor.png"
  ]
});
