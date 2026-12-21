// Stargate Network's item icon for the velarium chunk, second picture (lib/sgn-velarium-icons.js), approved by the user
// on 2026-12-21. Do not change how it looks.
//   node render.mjs sgn-velarium-chunk-2 --export
import { velariumIcon } from "../lib/sgn-velarium-icons.js";

export default velariumIcon({
  exportPath: "stargate-network/graphics/icons/velarium-chunk-2.png",
  name: "chunk",
  variant: 2,
  references: [
    "space-age/graphics/icons/metallic-asteroid-chunk.png",
    "space-age/graphics/icons/carbonic-asteroid-chunk.png",
    "space-age/graphics/icons/oxide-asteroid-chunk.png"
  ]
});
