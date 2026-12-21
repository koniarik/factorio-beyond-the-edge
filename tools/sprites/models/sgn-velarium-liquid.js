// Stargate Network's item icon for liquid velarium (a fluid) (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-liquid --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/liquid-velarium.png",
  name: "liquid",
  references: [
    "base/graphics/icons/fluid/light-oil.png",
    "base/graphics/icons/fluid/lubricant.png",
    "space-age/graphics/icons/fluid/molten-iron.png"
  ]
});
