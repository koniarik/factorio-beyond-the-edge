// Stargate Network's dialing console (prototype bte-sgn-dhd, once the Dial Home Device), design C, the
// drum. A low round sibling of the gate, with its seven chevrons on the dial's rim (lib/sgn-dhd.js).
//   node render.mjs sgn-dhd-drum --blender --samples=64
import { dhdModel } from "../lib/sgn-dhd.js";

// Exported into stargate-network/ (exports.json), with a frozen picture for Aquilo.
export default dhdModel("stargate-network/graphics/entity/dhd/dhd");
