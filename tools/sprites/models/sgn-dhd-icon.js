// Stargate Network's dialing console item icon (bte-sgn-dhd): the drum itself (lib/sgn-dhd.js), seen as
// the building is, with its centre lens and seven rim lenses lit. At inventory size the 32 keys blur
// into one ring, so the lit lenses are what tell the console from any other drum, as the open veil
// tells the gate's icon (models/stargate-icon.js) from a ring.
//   node render.mjs sgn-dhd-icon
import * as THREE from "three";
import { dhdModel } from "../lib/sgn-dhd.js";

const CYAN = 0x6fe4ff, AMBER = 0xffa647;

export default {
  type: "icon",
  // The placed console's view from the south, looking down onto its dial.
  elevation: 50,
  tileProjection: true,
  export: "stargate-network/graphics/icons/dialing-console.png",
  references: [
    "base/graphics/icons/accumulator.png",
    "base/graphics/icons/programmable-speaker.png",
    "space-age/graphics/icons/electromagnetic-plant.png"
  ],

  async build() {
    const root = await dhdModel(null).build();
    const lit = (color) => new THREE.MeshBasicMaterial({ color, toneMapped: false });
    const materials = { dome: lit(CYAN), chevrons: lit(AMBER), lights: lit(CYAN) };
    const count = { dome: 0, chevrons: 0, lights: 0 };
    root.traverse((mesh) => {
      if (!mesh.isMesh) return;
      // The frozen picture's snow and the like are hidden already (sgnStageVariant).
      const layer = mesh.material.userData?.glow?.layer;
      if (!materials[layer]) return;
      mesh.material = materials[layer];
      count[layer]++;
    });
    // A loud failure if lib/sgn-dhd.js renames its glow layers, rather than an icon with dark lenses.
    if (count.dome !== 1 || count.chevrons !== 7 || count.lights < 1) {
      throw new Error(`sgn-dhd-icon: expected 1 centre lens, 7 rim lenses, and a lamp lit, got ${JSON.stringify(count)}`);
    }
    return root;
  }
};
