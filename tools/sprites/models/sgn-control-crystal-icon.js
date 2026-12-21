// Stargate Network's Control Crystal item icon (lib/sgn-control-crystal.js).
//   node render.mjs sgn-control-crystal-icon
import { crystalIcon } from "../lib/sgn-control-crystal.js";

export default crystalIcon({
  exportPath: "stargate-network/graphics/icons/control-crystal.png",
  references: [
    "space-age/graphics/icons/supercapacitor.png",
    "space-age/graphics/icons/quantum-processor.png",
    "space-age/graphics/icons/holmium-plate.png"
  ]
});
