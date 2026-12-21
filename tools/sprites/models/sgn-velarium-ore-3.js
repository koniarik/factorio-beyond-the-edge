// Stargate Network's item icon for velarium ore, picture 3 for the ground and belts (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-ore-3 --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/velarium-ore-3.png",
  name: "ore",
  variant: 3,
  references: [
    "base/graphics/icons/iron-ore-3.png",
    "space-age/graphics/icons/tungsten-ore-3.png",
    "space-age/graphics/icons/holmium-ore.png"
  ]
});
