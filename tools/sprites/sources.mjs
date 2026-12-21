// What a model's exported sprites are made from: its file, every local module it imports (followed
// through their imports), and the renderer itself. stale.mjs compares their hash with the one recorded
// in exports.lock.json when the sprites were last exported, so a change anywhere in that set marks
// the export stale.
import { createHash } from "node:crypto";
import { readdirSync, readFileSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

export const HERE = dirname(fileURLToPath(import.meta.url));
// The renderer, which every export passes through.
const RENDERER = ["render.js", "render.mjs", "blender.js", "blender.py"];
const IMPORT = /(?:^|\n)\s*import\s+(?:[^"'`]*?\s+from\s+)?["'](\.{1,2}\/[^"']+)["']/g;
// A module that fetches files at run time names their folder, relative to the repository, on a line
// `// @sources <folder>`, so every .png there counts as a source too (the glyph icons, lib/sgn-track.js).
const FETCHED = /\/\/\s*@sources\s+(\S+)/g;
const REPO = resolve(dirname(fileURLToPath(import.meta.url)), "../..");

/** The local files a module imports, itself included, in a stable order. */
export function closure(file, seen = new Set()) {
  const path = resolve(file);
  if (seen.has(path)) return seen;
  seen.add(path);
  const text = readFileSync(path, "utf8");
  for (const [, spec] of text.matchAll(IMPORT)) closure(join(dirname(path), spec), seen);
  for (const [, folder] of text.matchAll(FETCHED)) {
    for (const file of readdirSync(join(REPO, folder)).filter((f) => f.endsWith(".png")).sort()) seen.add(join(REPO, folder, file));
  }
  return seen;
}

/** The files `model` (a name in models/) is rendered from, relative to tools/sprites. */
export function sources(model) {
  const files = [...closure(join(HERE, "models", `${model}.js`))].map((f) => relative(HERE, f));
  return [...new Set([...files, ...RENDERER])].sort();
}

/** One hash of every source of `model`, its file names included. */
export function sourceHash(model) {
  const hash = createHash("sha256");
  for (const file of sources(model)) {
    hash.update(file).update("\0").update(readFileSync(join(HERE, file))).update("\0");
  }
  return hash.digest("hex").slice(0, 16);
}
