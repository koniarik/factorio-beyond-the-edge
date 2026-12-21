// Paints the maps of Stargate Network's velarium asteroid chunk (`bte-sgn-velarium-asteroid-chunk`):
// for each of its 8 variations a colour map, a normal map, and a roughness map, 50 by 50 px, as
// Space Age's chunks have (space-age/graphics/entity/asteroid/<kind>/chunk/). The game lights a
// chunk from those maps (docs/dev/generated-assets.md, "Asteroid Chunk Maps").
//
//   node velarium-chunk-maps.mjs                 write the maps into the mod
//   node velarium-chunk-maps.mjs --preview FILE  also write a sheet of the chunk as the game's
//                                                asteroid shader lights it, beside Space Age's
//                                                chunks (needs FACTORIO_DATA for those)
//   node velarium-chunk-maps.mjs --lua           print the graphics_set
//
// Of three drafts (2026-12-21) the user picked A, as the icon. B (mostly stone with veins of metal,
// a warm back light) and C (mostly metal, darker stone, a grey back light and a stronger shine) were
// dropped. prototypes/velarium.lua sets A's back light.
//
// The rock is the approved chunk icon's (lib/sgn-velarium-icons.js `chunk()`): faceted lumps cut by
// random planes, tan stone with patches and veins of blue velarium. It is seen from straight above,
// since a chunk turns in the plane of the screen. No browser is needed, so it runs in the sandbox.
import { crc32, deflateSync, inflateSync } from "node:zlib";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
  TAU, add, mul, madd, dot, norm, mix, clamp, smooth, fbm, veins, random, rock, part, yaw, pitch, nearest, normalAt
} from "./lib/sgn-velarium-tracer.js";

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(HERE, "../..");
const FOLDER = "graphics/entity/velarium-asteroid-chunk";
const OUT = join(REPO, "stargate-network", FOLDER);
const SIZE = 50, SAMPLES = 6, VARIATIONS = 8;
const rgb = (r, g, b) => [r / 255, g / 255, b / 255];

// Colours are display values: the game's shader multiplies the colour map by the light as stored,
// without decoding it first. They are the approved icon's: its lit metal runs from about
// (40, 95, 135) to (62, 153, 195), and its stone is about (155, 132, 108) (read off the icon's pixels).
const TAN = rgb(174, 151, 122), TAN_DARK = rgb(114, 99, 82);
const BLUE = rgb(38, 84, 120), BLUE_LIGHT = rgb(70, 146, 188);

// Space Age's metallic chunk is lit by a white key light from the upper left, a coloured light from
// the south (its back light), and a faint fill. Each option keeps the key and the fill.
const KEY = { color: [0.96, 1, 0.99], direction: [0.7, 0.6, -1] }, FILL = { color: [0.1, 0.1, 0.1], direction: [-0.4, -0.25, -0.5] };
const shading = (back, extra = {}) => ({
  normal_strength: 1.2, light_width: 0, brightness: 0.9, specular_strength: 2, specular_power: 2, specular_purity: 0,
  sss_contrast: 1, sss_amount: 0, lights: [KEY, { color: back, direction: [-1, -45, 0.1] }, FILL], ambient_light: [0.01, 0.01, 0.01], ...extra
});

/**
 * `share` is the range of the share of the rock's face that is velarium (each variation takes its
 * own value in it), `veins` the width of the thin veins, and the colours are the stone's and the
 * metal's two tones each.
 */
const OPTIONS = {
  a: {
    title: "A: as the icon, half stone and half metal, cyan back light",
    share: [0.4, 0.58], veins: 0.035, stone: [TAN, TAN_DARK], velarium: [BLUE, BLUE_LIGHT],
    graphics: shading([0.1, 0.42, 0.6])
  }
};

// ---------------------------------------------------------------------------------------------
// The rock.
/** Variation `n`'s rock: one faceted body with one or two lumps grown into it, and its frame on the map. */
function shape(n) {
  const rand = random(5000 + n * 97);
  const parts = [];
  const long = 0.54 + 0.14 * rand(), wide = 0.4 + 0.12 * rand();
  const body = rock(rand, { rx: long, ry: 0.4, rz: wide, count: 18, jitter: 0.3, floor: 0 });
  parts.push(part(body, null, { R: pitch((rand() - 0.5) * 0.5, yaw(rand() * TAU)), bevel: 0.035 }));
  const lumps = 1 + (n % 2);
  let a = rand() * TAU;
  for (let k = 0; k < lumps; k++) {
    const s = 0.28 + 0.14 * rand(), out = 0.6 + 0.25 * rand();
    const lump = rock(rand, { rx: s, ry: s * 0.8, rz: s * 0.9, count: 11, jitter: 0.3, floor: 0 });
    parts.push(part(lump, null, { R: yaw(rand() * TAU), at: [long * 0.8 * out * Math.cos(a), 0.1 * (rand() - 0.5), wide * 0.8 * out * Math.sin(a)], bevel: 0.03 }));
    a += TAU * (0.3 + 0.3 * rand());
  }
  let x0 = Infinity, x1 = -Infinity, z0 = Infinity, z1 = -Infinity, top = -Infinity, low = Infinity;
  for (const obj of parts) for (const p of obj.points) {
    x0 = Math.min(x0, p[0]); x1 = Math.max(x1, p[0]); z0 = Math.min(z0, p[2]); z1 = Math.max(z1, p[2]);
    top = Math.max(top, p[1]); low = Math.min(low, p[1]);
  }
  // The rock's longer side takes 38 to 44 of the map's 50 px. Space Age's take 37 to 50, but theirs are
  // jagged or thin; at 35 to 42 px this rounder rock looked smaller than they do in the game.
  const span = Math.max(x1 - x0, z1 - z0) * SIZE / (38 + 6 * rand());
  return { parts, cx: (x0 + x1) / 2, cz: (z0 + z1) / 2, span, top, low, shift: [rand() * 9, rand() * 9, rand() * 9], pick: rand() };
}

/** The noise field whose high ground is velarium. */
const ore = (scene, p) => fbm(mul(add(p, scene.shift), 2.4));

/**
 * The level of `ore()` above which variation `scene` is velarium, so that the metal takes its share
 * of the face seen from above. Without it one rock in eight came out all metal or all stone.
 */
function level(option, scene) {
  const seen = [], down = [0, -1, 0], N = 24;
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
    const o = [scene.cx + ((i + 0.5) / N - 0.5) * scene.span, 30, scene.cz + ((j + 0.5) / N - 0.5) * scene.span];
    const h = nearest(scene, o, down);
    if (h) seen.push(ore(scene, madd(o, down, h.t)));
  }
  seen.sort((a, b) => a - b);
  const share = option.share[0] + (option.share[1] - option.share[0]) * scene.pick;
  return seen[Math.min(seen.length - 1, Math.floor(seen.length * (1 - share)))];
}

/** How deep `p` on part `own` lies in the crease where another part meets it: 0 in the open, 1 at the seam. */
function crease(scene, own, p) {
  let deep = 0;
  for (const obj of scene.parts) {
    if (obj === own) continue;
    let out = -Infinity;
    for (const q of obj.planes) out = Math.max(out, dot(q, p) - q[3]);
    deep = Math.max(deep, smooth(0.1, 0, out));
  }
  return deep;
}

/** The surface at `p` on part `own`: colour, roughness, and how far the stone's grain leans its normal. */
function surface(option, scene, own, p) {
  const q = add(p, scene.shift);
  const patch = smooth(scene.level - 0.02, scene.level + 0.02, ore(scene, p));
  const v = Math.max(patch, veins(mul(q, 3.1), option.veins));
  const stone = mix(option.stone[0], option.stone[1], smooth(0.35, 0.65, fbm(mul(q, 1.6))));
  const metal = mix(option.velarium[0], option.velarium[1], smooth(0.3, 0.7, fbm(add(mul(q, 4.3), [3.1, 0.7, 5.9]))));
  const grain = fbm(mul(q, 7)), pits = smooth(0.58, 0.78, fbm(add(mul(q, 19), [7.3, 1.1, 4.2])));
  // Lower faces and the creases between the lumps are darker, as if less of the sky reached them.
  const shade = (0.8 + 0.2 * smooth(scene.low, scene.top, p[1])) * (1 - 0.6 * crease(scene, own, p));
  const color = mul(mix(stone, metal, v), (0.78 + 0.44 * grain - 0.34 * pits * (1 - v)) * shade);
  // Numbers, not vectors: the tracer's mix() is vector-only, and on numbers it gave NaN, which left the
  // roughness maps blank (a review found it, 2026-12-21).
  return { color, rough: clamp((0.62 + (0.14 - 0.62) * v) * (0.85 + 0.3 * grain)), v };
}

/** The normal `n` leaned by the slope of a noise field at `p`. */
function bumped(n, p, amount, scale) {
  const e = 0.35 / scale, f = (v) => fbm(mul(v, scale));
  const g0 = f(p), g = [(f([p[0] + e, p[1], p[2]]) - g0) / e, (f([p[0], p[1] + e, p[2]]) - g0) / e, (f([p[0], p[1], p[2] + e]) - g0) / e];
  return norm(madd(n, madd(g, n, -dot(g, n)), -amount / scale));
}

/**
 * Variation `n` of `option` as three RGBA pictures. The normal is in screen space as the game's
 * shader reads it: red is x (east), green is y (south), both 0.5 for a face that looks at the camera.
 * Blue is the height, as in Space Age's maps, though the shader works it out from the other two.
 */
function paintMaps(option, n) {
  const scene = shape(n);
  scene.level = level(option, scene);
  const colour = new Uint8Array(SIZE * SIZE * 4), normal = new Uint8Array(SIZE * SIZE * 4), roughness = new Uint8Array(SIZE * SIZE * 4);
  const flat = new Float32Array(SIZE * SIZE * 2);
  const down = [0, -1, 0];
  for (let py = 0; py < SIZE; py++) for (let px = 0; px < SIZE; px++) {
    let hits = 0, c = [0, 0, 0], nn = [0, 0, 0], rough = 0;
    for (let sy = 0; sy < SAMPLES; sy++) for (let sx = 0; sx < SAMPLES; sx++) {
      const x = scene.cx + ((px + (sx + 0.5) / SAMPLES) / SIZE - 0.5) * scene.span;
      const z = scene.cz + ((py + (sy + 0.5) / SAMPLES) / SIZE - 0.5) * scene.span;
      const o = [x, 30, z], h = nearest(scene, o, down);
      if (!h) continue;
      const p = madd(o, down, h.t), s = surface(option, scene, h.obj, p), q = add(p, scene.shift);
      // The stone is rough at two sizes, lumps and grit; the metal is nearly smooth.
      const m = bumped(bumped(normalAt(h.obj, h.plane, p), q, 1.0 * (1 - s.v) + 0.2, 5.5), q, 0.6 * (1 - s.v) + 0.1, 17);
      hits++; c = add(c, s.color); nn = add(nn, m); rough += s.rough;
    }
    if (!hits) continue;
    const i = (py * SIZE + px) * 4, m = norm(nn);
    for (let k = 0; k < 3; k++) colour[i + k] = Math.round(255 * clamp(c[k] / hits));
    colour[i + 3] = Math.round(255 * hits / (SAMPLES * SAMPLES));
    normal[i] = Math.round(255 * (m[0] * 0.5 + 0.5)); normal[i + 1] = Math.round(255 * (m[2] * 0.5 + 0.5));
    normal[i + 2] = Math.round(255 * clamp(m[1])); normal[i + 3] = 255;
    flat[(py * SIZE + px) * 2] = m[0]; flat[(py * SIZE + px) * 2 + 1] = m[2];
    roughness[i + 3] = Math.round(255 * rough / hits);
  }
  // One more pixel of normals round the rock, facing outwards, as Space Age's normal maps have:
  // the game's sampling blends a rim pixel with its neighbour outside, and that map is not
  // multiplied by its alpha.
  for (let py = 0; py < SIZE; py++) for (let px = 0; px < SIZE; px++) {
    const i = (py * SIZE + px) * 4;
    if (colour[i + 3]) continue;
    let x = 0, y = 0, near = 0;
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
      const qx = px + dx, qy = py + dy;
      if (qx < 0 || qy < 0 || qx >= SIZE || qy >= SIZE || !colour[(qy * SIZE + qx) * 4 + 3]) continue;
      x += flat[(qy * SIZE + qx) * 2] - dx * 0.5; y += flat[(qy * SIZE + qx) * 2 + 1] - dy * 0.5; near++;
    }
    if (!near) continue;
    const l = Math.hypot(x, y) || 1;
    normal[i] = Math.round(255 * (x / l * 0.5 + 0.5)); normal[i + 1] = Math.round(255 * (y / l * 0.5 + 0.5)); normal[i + 3] = 255;
  }
  return { colour, normal, roughness };
}

// ---------------------------------------------------------------------------------------------
// PNG files.
function encodePng(width, height, rgba) {
  const raw = Buffer.alloc((width * 4 + 1) * height);
  for (let y = 0; y < height; y++) Buffer.from(rgba.buffer, rgba.byteOffset + y * width * 4, width * 4).copy(raw, y * (width * 4 + 1) + 1);
  const chunk = (kind, body) => {
    const out = Buffer.alloc(body.length + 12);
    out.writeUInt32BE(body.length, 0); out.write(kind, 4, "latin1"); body.copy(out, 8);
    out.writeUInt32BE(crc32(out.subarray(4, body.length + 8)), body.length + 8);
    return out;
  };
  const head = Buffer.alloc(13);
  head.writeUInt32BE(width, 0); head.writeUInt32BE(height, 4); head.set([8, 6, 0, 0, 0], 8);
  return Buffer.concat([Buffer.from("\x89PNG\r\n\x1a\n", "latin1"), chunk("IHDR", head), chunk("IDAT", deflateSync(raw, { level: 9 })), chunk("IEND", Buffer.alloc(0))]);
}

/** Reads an 8-bit RGBA or grey and alpha PNG (the game's chunk maps), for the preview. */
function decodePng(file) {
  const data = readFileSync(file), idat = [];
  let width, height, type;
  for (let pos = 8; pos < data.length;) {
    const length = data.readUInt32BE(pos), kind = data.toString("latin1", pos + 4, pos + 8), body = data.subarray(pos + 8, pos + 8 + length);
    if (kind === "IHDR") { width = body.readUInt32BE(0); height = body.readUInt32BE(4); type = body[9]; }
    if (kind === "IDAT") idat.push(body);
    pos += length + 12;
  }
  const n = { 4: 2, 6: 4 }[type];
  if (!n) throw new Error(`${file}: PNG colour type ${type} is not read`);
  const raw = inflateSync(Buffer.concat(idat)), stride = width * n, rgba = new Uint8Array(width * height * 4);
  let last = new Uint8Array(stride);
  for (let y = 0; y < height; y++) {
    const filter = raw[y * (stride + 1)], line = Uint8Array.from(raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1)));
    for (let i = 0; i < stride; i++) {
      const a = i >= n ? line[i - n] : 0, b = last[i], c = i >= n ? last[i - n] : 0, p = a + b - c;
      const paeth = Math.abs(p - a) <= Math.abs(p - b) && Math.abs(p - a) <= Math.abs(p - c) ? a : Math.abs(p - b) <= Math.abs(p - c) ? b : c;
      line[i] += [0, a, b, a + b >> 1, paeth][filter];
    }
    for (let x = 0; x < width; x++) {
      const px = n === 4 ? line.subarray(x * 4, x * 4 + 4) : [line[x * 2], line[x * 2], line[x * 2], line[x * 2 + 1]];
      rgba.set(px, (y * width + x) * 4);
    }
    last = line;
  }
  return rgba;
}

// ---------------------------------------------------------------------------------------------
// The preview: the game's asteroid shader (core/graphics/shaders/asteroid.frag) by hand.
/** One pixel of a chunk turned by `angle`, as [r, g, b, a] with the colour multiplied by alpha. */
function lit(maps, i, g, angle) {
  const a = maps.colour[i + 3] / 255;
  // The game multiplies a sprite's colour by its alpha when it loads it.
  const color = [0, 1, 2].map((k) => maps.colour[i + k] / 255 * a);
  let n = [maps.normal[i] / 255 * 2 - 1, maps.normal[i + 1] / 255 * 2 - 1, 0];
  n[2] = Math.sqrt(clamp(1 - n[0] * n[0] - n[1] * n[1]));
  n = norm([n[0] * g.normal_strength, n[1] * g.normal_strength, 1 + (n[2] - 1) * g.normal_strength]);
  const cos = Math.cos(-angle), sin = Math.sin(-angle);
  n = [n[0] * cos + n[1] * sin, -n[0] * sin + n[1] * cos, n[2]];
  const rough = maps.roughness[i + 3] / 255, sssColor = [0, 1, 2].map((k) => maps.roughness[i + k] / 255);
  let light = [...g.ambient_light], shine = [0, 0, 0], all = [0, 0, 0];
  for (const l of g.lights) {
    const to = mul(norm(l.direction), -1), facing = dot(n, to) + g.light_width;
    light = madd(light, l.color, Math.max(0, facing) * g.brightness);
    // reflect(n, to), then against the view direction (0, 0, -1).
    const mirrored = 2 * dot(n, to) * to[2] - n[2];
    const spec = Math.pow(Math.max(0, mirrored + g.light_width) * (1 - rough), g.specular_power) * g.specular_strength;
    shine = add(shine, [0, 1, 2].map((k) => (color[k] + (1 - color[k]) * g.specular_purity) * spec * l.color[k]));
    all = madd(all, l.color, Math.max(-1, facing));
  }
  const cut = clamp((a - 0.9) * 10);
  return [0, 1, 2].map((k) => {
    const sss = clamp(2 - all[k] - g.sss_contrast) * g.sss_amount;
    return ((shine[k] + light[k]) * color[k] + clamp(sssColor[k] * sss)) * cut;
  }).concat(a * cut);
}

// Space Age's chunks as data.raw has them, with the back lights its asteroid.lua sets at its end.
const VANILLA = {
  metallic: { count: [1, 2, 3, 4, 5, 6, 7, 8], graphics: shading([0.85, 0.5, 0.4]) },
  carbonic: { count: [1, 2, 3, 4, 5, 6, 9], graphics: shading(null, { normal_strength: 1, specular_strength: 2.5, specular_power: 0.8,
    lights: [{ color: [1, 1, 1], direction: [0.7, 0.6, -1] }, { color: [0.16, 0.14, 0.22], direction: [-1, -1, 1] }] }) },
  oxide: { count: [1, 2, 3, 4, 5, 6], graphics: shading(null, { normal_strength: 1, brightness: 0.5, specular_strength: 3.5, specular_purity: 0.6,
    sss_amount: 0.25, ambient_light: [0.01, 0.02, 0.027],
    lights: [{ color: [1, 1, 1], direction: [0.7, 0.4, -1] }, { color: [0, 0.55, 0.65], direction: [-1, -1, 0.1] }, { color: [0.05, 0.2, 0.25], direction: [-0.4, -0.1, -1] }] }) }
};

function preview(file, rows) {
  const ZOOM = 4, CELL = SIZE * ZOOM + 8, columns = Math.max(...rows.map((r) => r.maps.length));
  const width = columns * CELL + 8, height = rows.length * CELL + 8, out = new Uint8Array(width * height * 4);
  for (let i = 0; i < width * height; i++) out.set([9, 10, 16, 255], i * 4);
  rows.forEach((row, r) => row.maps.forEach((maps, c) => {
    for (let y = 0; y < SIZE * ZOOM; y++) for (let x = 0; x < SIZE * ZOOM; x++) {
      const p = lit(maps, ((y / ZOOM | 0) * SIZE + (x / ZOOM | 0)) * 4, row.graphics, 0);
      const o = ((8 + r * CELL + y) * width + 8 + c * CELL + x) * 4;
      for (let k = 0; k < 3; k++) out[o + k] = Math.round(255 * clamp(p[k] + out[o + k] / 255 * (1 - p[3])));
    }
  }));
  writeFileSync(file, encodePng(width, height, out));
}

// ---------------------------------------------------------------------------------------------
const number = (n) => String(n).padStart(2, "0");
const luaList = (v) => `{${v.join(", ")}}`;
function lua(key, option) {
  const g = option.graphics, path = `__bte-stargate-network__/${FOLDER}/velarium-chunk`;
  const lights = g.lights.map((l) => `    {color = ${luaList(l.color)}, direction = ${luaList(l.direction)}}`).join(",\n");
  const sprite = (map, n, extra = "") => `{filename = "${path}-${map}-${number(n)}.png", ${extra}size = ${SIZE}, scale = 0.5}`;
  const variations = Array.from({ length: VARIATIONS }, (_, k) => `    {
      color_texture = ${sprite("colour", k + 1)},
      shadow_shift = {0.25, 0.25},
      normal_map = ${sprite("normal", k + 1, "premul_alpha = false, ")},
      roughness_map = ${sprite("roughness", k + 1, "premul_alpha = false, ")}
    }`).join(",\n");
  const plain = ["normal_strength", "light_width", "brightness", "specular_strength", "specular_power", "specular_purity", "sss_contrast", "sss_amount"];
  return `-- ${option.title}
graphics_set =
{
  rotation_speed = 0.0015,
${plain.map((k) => `  ${k} = ${g[k]},`).join("\n")}
  lights =
  {
${lights}
  },
  ambient_light = ${luaList(g.ambient_light)},
  variations =
  {
${variations}
  }
}`;
}

const args = process.argv.slice(2);
if (args.includes("--lua")) {
  for (const [key, option] of Object.entries(OPTIONS)) console.log(lua(key, option) + "\n");
  process.exit(0);
}
const rows = [];
for (const [key, option] of Object.entries(OPTIONS)) {
  const folder = OUT, all = [];
  mkdirSync(folder, { recursive: true });
  for (let n = 1; n <= VARIATIONS; n++) {
    const maps = paintMaps(option, n);
    for (const [map, data] of Object.entries(maps)) writeFileSync(join(folder, `velarium-chunk-${map}-${number(n)}.png`), encodePng(SIZE, SIZE, data));
    all.push(maps);
  }
  rows.push({ maps: all, graphics: option.graphics });
  console.log(`wrote stargate-network/${FOLDER}/ (${option.title})`);
}
const at = args.indexOf("--preview");
if (at >= 0) {
  const data = process.env.FACTORIO_DATA ?? "/Applications/factorio.app/Contents/data";
  for (const [kind, { count, graphics }] of Object.entries(VANILLA)) {
    const read = (map, n) => decodePng(join(data, `space-age/graphics/entity/asteroid/${kind}/chunk/asteroid-${kind}-chunk-${map}-${number(n)}.png`));
    rows.push({ maps: count.map((n) => ({ colour: read("colour", n), normal: read("normal", n), roughness: read("roughness", n) })), graphics });
  }
  preview(resolve(args[at + 1]), rows);
  console.log(`wrote ${args[at + 1]}: ${Object.keys(OPTIONS).join(", ")}, then Space Age's ${Object.keys(VANILLA).join(", ")}`);
}
