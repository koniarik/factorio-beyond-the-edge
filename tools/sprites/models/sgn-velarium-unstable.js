// Stargate Network's item icon for unstable velarium (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-unstable --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/unstable-velarium.png",
  name: "unstable",
  references: [
    "base/graphics/icons/uranium-235.png",
    "base/graphics/icons/uranium-238.png",
    "space-age/graphics/icons/holmium-plate.png"
  ]
});
