// Stargate Network's item icon for velarium ore, picture 1 for the ground and belts (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-ore-1 --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/velarium-ore-1.png",
  name: "ore",
  variant: 1,
  references: [
    "base/graphics/icons/iron-ore-1.png",
    "space-age/graphics/icons/tungsten-ore-1.png",
    "space-age/graphics/icons/holmium-ore.png"
  ]
});
