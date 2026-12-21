// Stargate Network's item icon for crude velarium (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-crude --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/crude-velarium.png",
  name: "crude",
  references: [
    "base/graphics/icons/iron-plate.png",
    "space-age/graphics/icons/tungsten-plate.png",
    "base/graphics/icons/steel-plate.png"
  ]
});
