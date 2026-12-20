// Stargate Network's iris item icon: the iris alone, face on and almost shut, in a heavier housing
// than the gate shows, with fewer and broader blades so they read at inventory size.
//
// The picture is painted on the CPU (models/sgn-iris.js paintIrisDisc) and shown on a square plane
// that faces the camera, so the icon renderer only frames and scales it.
import * as THREE from "three";
import { paintIrisDisc } from "./sgn-iris.js";

// The painted square, in pixels: eight per pixel of the 64 px icon, as the icon renderer supersamples.
const SIZE = 512;
// The housing's rim, as a share of the way from the square's centre to its edges, which leaves
// room for the shadow.
const FILL = 0.93;
const LOOK = { progress: 0.62, blades: 12, bezel: 0.2, detail: 3.2, bolts: 12, gain: 1.55, elevation: 60 };

/**
 * Paints the icon as a square of `size` pixels: RGBA bytes (straight alpha). The hole in the
 * middle stays clear, and a soft shadow falls below and to the east, as under vanilla icons.
 */
export function paintIrisIcon(size = SIZE) {
  const { data } = paintIrisDisc(size, { ...LOOK, fill: FILL, samples: 3 });
  for (let py = 0; py < size; py++) {
    for (let px = 0; px < size; px++) {
      const i = (py * size + px) * 4, a = data[i + 3] / 255;
      // Stronger colour and contrast than the gate's own iris has, as vanilla icons are drawn.
      const grey = 0.3 * data[i] + 0.59 * data[i + 1] + 0.11 * data[i + 2];
      for (let c = 0; c < 3; c++) data[i + c] = 118 + 1.25 * (grey + 1.8 * (data[i + c] - grey) - 118);
      if (a === 1) continue;
      // The housing's own outline, a little lower and to the east.
      const u = (2 * (px + 0.5) / size - 1) / FILL - 0.035, v = (1 - 2 * (py + 0.5) / size) / FILL + 0.05;
      const shadow = 0.5 * Math.min(1, Math.max(0, (1.02 - Math.hypot(u, v)) / 0.06));
      // The same outline with the hole's middle left clear, so the slot shows through it.
      const through = Math.min(1, Math.max(0, (Math.hypot(u, v) - 0.22) / 0.06));
      const s = shadow * through, out = a + s * (1 - a);
      if (out <= 0) continue;
      for (let c = 0; c < 3; c++) data[i + c] = data[i + c] * a / out;
      data[i + 3] = 255 * out;
    }
  }
  return { width: size, height: size, data };
}

export default {
  type: "icon",
  // The plane faces a level camera, so the picture is drawn as painted.
  elevation: 0,
  tileProjection: false,
  export: "stargate-network/graphics/icons/iris.png",
  references: [
    "space-age/graphics/icons/tungsten-plate.png",
    "space-age/graphics/icons/holmium-plate.png",
    "space-age/graphics/icons/foundry.png"
  ],

  build() {
    const root = new THREE.Group();
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = SIZE;
    const { data } = paintIrisIcon(SIZE);
    canvas.getContext("2d").putImageData(new ImageData(data, SIZE, SIZE), 0, 0);
    const texture = new THREE.CanvasTexture(canvas);
    // Painted values are display colours.
    texture.colorSpace = THREE.SRGBColorSpace;
    root.add(new THREE.Mesh(new THREE.PlaneGeometry(2, 2),
      new THREE.MeshBasicMaterial({ map: texture, transparent: true, toneMapped: false })));
    return root;
  }
};
