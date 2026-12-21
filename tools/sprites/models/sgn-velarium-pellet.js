// Stargate Network's item icon for the velarium pellet (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-pellet --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/velarium-pellet.png",
  name: "pellet",
  references: [
    "base/graphics/icons/uranium-fuel-cell.png",
    "base/graphics/icons/uranium-235.png",
    "space-age/graphics/icons/supercapacitor.png"
  ]
});
