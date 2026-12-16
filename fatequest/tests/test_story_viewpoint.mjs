#!/usr/bin/env node
/** Revised scenes use second person. Keep the original convention within unedited scenes. */
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));
const story = join(root, "content/story");
const cities = join(root, "content/tables/cities");

function outsideDialogue(value) {
  // Dialogue between characters may naturally contain “你”.
  return value.replace(/“[^”]*”|「[^」]*」/gs, "");
}

if (outsideDialogue("女孩问：“你去哪儿？”") !== "女孩问：") {
  throw new Error("Dialogue exclusion failed");
}
if (!outsideDialogue("你问这条渠通到哪里").includes("你")) {
  throw new Error("Narrator detection failed");
}

const units = new Set();
for (const filename of readdirSync(cities).filter((name) => name.endsWith(".json"))) {
  const table = JSON.parse(readFileSync(join(cities, filename), "utf8"));
  for (const record of table.records) units.add(record.id);
}
for (const unit of readdirSync(story)) {
  if (unit.startsWith("unique-site-") || unit.endsWith("-road") || unit === "battuta") {
    units.add(unit);
  }
}
for (const unit of ["return_visits", "t2-div-wire", "alexandria_welcome", "alexandria_market", "zayton-bowl", "endings", "character_opening", "threads", "voyages", "supplement", "codex_legends"]) {
  units.add(unit);
}

const failures = [];
// Match story keys, not whole files. Several authors share battuta and t2-div-wire.
const revised = /^ev\./;
function checkVoice(unit, key, value) {
  const narration = outsideDialogue(value);
  const mismatch = revised.test(key) ? /(?:同行的旅人|来客|旅人)(?:问|说|跟着|把|拿|走|记下|接过)/ : /你/;
  const found = narration.match(mismatch);
  if (found) failures.push(`${unit}/${key}: ${found[0]}`);
}

// Some older journey events and endings live only in the runtime dictionary.
// Include them so a source-only check cannot miss player-facing narration.
const runtime = JSON.parse(readFileSync(join(root, "content/i18n/zh.json"), "utf8"));
for (const [key, value] of Object.entries(runtime)) {
  const isNarrative = key.startsWith("ev.") || key.startsWith("end.")
    || key.startsWith("ending.") || /^arch\.[^.]+\.description$/.test(key);
  if (!isNarrative || typeof value !== "string") continue;
  checkVoice('runtime', key, value);
}

for (const unit of [...units].sort()) {
  const path = join(story, unit, "zh.md");
  if (!existsSync(path)) {
    failures.push(`${unit}: missing Chinese story source`);
    continue;
  }
  const source = readFileSync(path, "utf8");
  for (const section of source.split(/^##\s+/m).slice(1)) {
    const newline = section.indexOf("\n");
    const key = section.slice(0, newline).trim();
    const value = section.slice(newline + 1);
    if (key.startsWith("ev.")) checkVoice(unit, key, value);
  }
}

if (failures.length) {
  throw new Error(`Inconsistent narrative viewpoint in ${failures.length} story entries:\n${failures.join("\n")}`);
}
console.log(`STORY_VIEWPOINT: PASS (${units.size} units)`);
