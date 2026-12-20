#!/usr/bin/env node
/** Check bilingual prose and follow the actual destination flags in all five-city stories. */
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";

const base = new URL("../content/", import.meta.url);
const read = file => readFileSync(new URL(file, base), "utf8");
const json = file => JSON.parse(read(file));
const languages = ["zh", "en"].map(lang => [lang, json("i18n/" + lang + ".json")]);
const parameters = text => (text.match(/\{[\w.-]+\}|%(?:\d+\$)?[sdfi]/g) ?? []).sort();
const pairs = ["“”", "「」", "《》", "（）", "{}", "[]"];
const units = new Map();
const counts = {};
for (const dir of readdirSync(new URL("story/", base), {withFileTypes: true})) {
  if (!dir.isDirectory()) continue;
  const path = "story/" + dir.name + "/";
  if (!readdirSync(new URL(path, base)).includes("zh.md")) continue;
  const source = read(path + "zh.md");
  const status = source.match(/^status: (\w+)$/m)?.[1];
  for (const [, key] of source.matchAll(/^##\s+(\S+)\s*$/gm)) {
    assert(!units.has(key), "Two units own " + key);
    units.set(key, dir.name);
    counts[status] = (counts[status] ?? 0) + 1;
    const [zh, en] = languages.map(([lang, dict]) => {
      const line = dict[key];
      const where = dir.name + "/" + lang + " " + key;
      assert(line?.trim(), where);
      assert.doesNotMatch(line, /\b(?:TODO|TBD|FIXME)\b|待填|待补|占位|待写|\uFFFD/, where);
      for (const [open, close] of pairs) {
        assert.equal(line.split(open).length, line.split(close).length, where + " " + open + close);
      }
      return line;
    });
    assert.deepEqual(parameters(zh), parameters(en), key + " substitutions");
  }
}
console.log("Bilingual story keys", units.size, counts);

const cities = new Map();
for (const file of readdirSync(new URL("tables/cities/", base))) {
  if (!file.endsWith(".json")) continue;
  for (const city of json("tables/cities/" + file).records) cities.set(city.id, city.name);
}
const events = ["ports", "voyages"].flatMap(file => json("tables/events/" + file + ".json").records);
const scenes = new Map(events.filter(e => e.id.startsWith("ev-voyage-")).map(e => [e.id, e]));
for (const [lang, dict] of languages) {
  const beats = new Set(), labels = new Set(), responses = new Set();
  const actions = new Set();
  const bodies = new Set();
  for (const [id, ev] of scenes) {
    const opening = scenes.get(id.replace(/-[1-5][abcd]*$/, "-1"));
    const title = dict[opening.title].split(" · ").slice(1).join(" · ");
    assert(title, id);
    for (const choice of ev.choices) {
      const where = lang + " " + id + " " + choice.label;
      const label = dict[choice.label];
      const [reaction, hint] = dict[choice.resultText].split("\n\n");
      assert(label && !labels.has(label), where + " missing or repeated action");
      assert(reaction && !responses.has(reaction), where + " missing or repeated response");
      labels.add(label);
      responses.add(reaction);
      if (/-5[ab][abcd]$/.test(id)) {
        assert.equal(ev.choices.length, 1, where);
        assert(!bodies.has(dict[ev.body]) && !actions.has(dict[choice.label]), where);
        bodies.add(dict[ev.body]);
        actions.add(dict[choice.label]);
        continue;
      }
      const flag = choice.effects.find(e => e.op === "flag" && e.value.startsWith("fl-voyage-"));
      const next = scenes.get(flag?.value.replace(/^fl-/, "ev-"));
      const destination = choice.effects.find(e => e.op === "reveal_city")?.value;
      assert(next?.when.cities.includes(destination), where);

      beats.add(reaction);
      assert(hint?.endsWith(dict[next.title]), where + " next scene");
      assert(hint?.includes(dict[cities.get(destination)]) && (!id.startsWith("ev-voyage-coast") || hint.includes(title)), where + " directions");
    }
  }
  assert.equal(labels.size, 504);
  assert.equal(actions.size, 144);
  assert.equal(beats.size, 360);
  console.log(lang, beats.size, "transitions,", actions.size, "finales");
}
