// Stargate Network's item icon for stable velarium (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-stable --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/stable-velarium.png",
  name: "stable",
  references: [
    "base/graphics/icons/uranium-238.png",
    "base/graphics/icons/uranium-235.png",
    "space-age/graphics/icons/tungsten-plate.png"
  ]
});
