// Stargate Network's iris technology icon: its gate technology icon's building, the ring sunk
// (models/sgn-gate-technology.js), with the iris almost shut over its open veil.
//
// The iris is the picture models/sgn-iris.js paints, face on, laid over a still of the veil and
// shown on the veil's own disc in place of the veil.
import * as THREE from "three";
import { veilValue } from "../lib/stargate-parts.js";
import technology from "./sgn-gate-technology.js";
import { paintIrisDisc } from "./sgn-iris.js";

const SIZE = 1024;
// The icon's camera is lower than the game's. Its ring is a quarter of the size the game shows, so
// the bevels and shadows are drawn broader, and the building around it is lit more strongly.
const LOOK = { progress: 0.8, elevation: technology.elevation, detail: 2.2, gain: 1.15 };

/**
 * Paints the veil's disc with the iris over it as a square of `size` pixels: RGBA bytes
 * (straight alpha). The veil is the still that models/stargate-icon.js veilTexture() draws.
 */
export function paintGateIris(size = SIZE) {
  const { data } = paintIrisDisc(size, LOOK);
  for (let py = 0; py < size; py++) {
    for (let px = 0; px < size; px++) {
      const i = (py * size + px) * 4, a = data[i + 3] / 255;
      if (a === 1) continue;
      const x = (px + 0.5) / size * 2 - 1, y = (py + 0.5) / size * 2 - 1;
      const r = Math.hypot(x, y);
      if (r > 1) continue;
      const value = Math.min(1.3, veilValue(x, y, 0.15));
      const hot = Math.max(0, (value - 0.75) / 0.55), cyan = Math.max(0, (value - 0.3) / 0.7), pool = Math.max(0, 1 - cyan);
      const veil = [9 + 25 * cyan + 108 * hot + 9 * pool, 78 + 182 * cyan + 35 * hot + 15 * pool,
        172 + 85 * Math.min(1, value) + 13 * pool];
      const under = Math.min(1, (1 - r) * 40), out = a + under * (1 - a);
      for (let c = 0; c < 3; c++) data[i + c] = (data[i + c] * a + veil[c] * under * (1 - a)) / out;
      data[i + 3] = 255 * out;
    }
  }
  return { width: size, height: size, data };
}

export default {
  ...technology,
  export: "stargate-network/graphics/technology/iris.png",

  async build() {
    const root = await technology.build();
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = SIZE;
    const { data } = paintGateIris(SIZE);
    canvas.getContext("2d").putImageData(new ImageData(data, SIZE, SIZE), 0, 0);
    const texture = new THREE.CanvasTexture(canvas);
    // Painted values are display colours.
    texture.colorSpace = THREE.SRGBColorSpace;
    // The Stargate icon has already given the veil's disc a self-lit material; it keeps that, with
    // this picture in place of the bare veil.
    root.userData.veil.mesh.material.map = texture;
    // Only a glimpse of the veil is left to light the ring and the floor.
    root.traverse((object) => {
      if (object.isPointLight) object.intensity *= 0.2;
    });
    return root;
  }
};
