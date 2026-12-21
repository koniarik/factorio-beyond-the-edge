// Draft item icon for Stargate Network: the glyph tile (lib/sgn-component-icons.js). A prototype for the
// user to judge, with no export path yet.
//   node render.mjs sgn-component-glyph-tile
import { componentIcon } from "../lib/sgn-component-icons.js";

export default componentIcon({
  name: "glyph-tile",
  view: { elevation: 10, yaw: -20 },
  references: [
    "base/graphics/icons/refined-concrete.png",
    "base/graphics/icons/processing-unit.png",
    "base/graphics/icons/low-density-structure.png"
  ]
});
