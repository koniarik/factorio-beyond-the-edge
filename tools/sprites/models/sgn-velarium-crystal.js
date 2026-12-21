// Stargate Network's item icon for the velarium crystal (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-crystal --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/velarium-crystal.png",
  name: "crystal",
  references: [
    "space-age/graphics/icons/tungsten-carbide.png",
    "space-age/graphics/icons/holmium-plate.png",
    "base/graphics/icons/uranium-238.png"
  ]
});
