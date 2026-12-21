// Draft item icon for Stargate Network: the gate power cell (lib/sgn-component-traced.js). A prototype for the
// user to judge, with no export path yet.
//   node render.mjs sgn-component-power-cell
import { tracedIcon } from "../lib/sgn-component-traced.js";

export default tracedIcon({
  name: "power-cell",
  references: [
    "space-age/graphics/icons/fusion-power-cell.png",
    "base/graphics/icons/uranium-fuel-cell.png",
    "base/graphics/icons/grenade.png"
  ]
});
