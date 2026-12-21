// Stargate Network's item icon for velarium ore (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-ore --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/velarium-ore.png",
  name: "ore",
  variant: 0,
  references: [
    "base/graphics/icons/iron-ore.png",
    "space-age/graphics/icons/tungsten-ore.png",
    "space-age/graphics/icons/holmium-ore.png"
  ]
});
