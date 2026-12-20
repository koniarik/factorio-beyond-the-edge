// Which exported sprites are out of date with their sources, and re-renders them.
//
//   node stale.mjs            list stale exports; exit 1 if any (tests/run-prototype-tests.sh runs it)
//   node stale.mjs --render   re-render the stale ones (render.mjs --export with their group's
//                             arguments, exports.json), then record their hashes
//   node stale.mjs --stamp NAME...  record NAME's current hash without rendering, for an export
//                             known to be current (such as after a change that leaves its output alone)
//   --frozen                  include Stargate's models, frozen on its 0.1 line
//
// A model is stale when the hash of its sources (sources.mjs: the model, every local module it
// imports, and the renderer) differs from the one exports.lock.json recorded at its last export.
import { spawnSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { HERE, sourceHash } from "./sources.mjs";

const LOCK = join(HERE, "exports.lock.json");
const args = process.argv.slice(2);
const frozen = args.includes("--frozen");
const { groups } = JSON.parse(readFileSync(join(HERE, "exports.json"), "utf8"));
const lock = (() => {
  try {
    return JSON.parse(readFileSync(LOCK, "utf8"));
  } catch {
    return {};
  }
})();
const save = () => writeFileSync(LOCK, JSON.stringify(Object.fromEntries(Object.entries(lock).sort()), null, 2) + "\n");

if (args[0] === "--stamp") {
  for (const name of args.slice(1).filter((a) => !a.startsWith("--"))) lock[name] = sourceHash(name);
  save();
  process.exit(0);
}

const stale = [];
for (const group of groups) {
  for (const name of group.models) {
    if (lock[name] !== sourceHash(name)) stale.push({ name, group });
  }
}
const wanted = stale.filter(({ group }) => frozen || !group.frozen);
for (const { name, group } of stale) {
  console.log(`stale: ${name}${group.frozen ? " (frozen: Stargate's, skipped without --frozen)" : ""}`);
}

if (args.includes("--render")) {
  for (const group of groups) {
    const names = wanted.filter((s) => s.group === group).map((s) => s.name);
    if (!names.length) continue;
    console.log(`rendering ${names.join(" ")} ${group.args.join(" ")}`);
    const run = spawnSync("node", ["render.mjs", ...names, ...group.args, "--export"], { cwd: HERE, stdio: "inherit" });
    if (run.status !== 0) process.exit(run.status ?? 1);
    for (const name of names) lock[name] = sourceHash(name);
    save();
  }
  process.exit(0);
}
process.exit(wanted.length ? 1 : 0);
