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
    const [, , line, step] = id.split("-");
    if (dict["first." + line + ".intro"]) {
      const note = "ui.notebook.brief." + id;
      const variants = ["1", "4a", "4b"].includes(step) ? ["", ".0", ".1"] :
        /^[23]/.test(step) ? ["", ".1"] : [""];
      const headings = variants.map(suffix => {
        const key = note + suffix;
        const text = dict[key];
        assert.equal(units.get(key), "voyage-notes", key);
        assert(text?.trim() && !/[\n《》]/.test(text), key);
        if (lang === "zh") assert([...text].length <= 10, key);
        return text;
      });
      assert.equal(new Set(headings).size, headings.length, lang + " indistinct notes " + id);
    }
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
      const [, , route, step] = next.id.split("-");
      const personal = `first.${route}.${step}.todo`;
      const task = personal in dict ? personal : `ui.track.task.${route}.${step}`;
      assert(dict[task]?.trim() && hint?.includes(dict[task]), where + " missing next task " + task);
      assert(hint?.endsWith(dict[next.title]), where + " next scene");
      assert(hint?.includes(dict[cities.get(destination)]) && (!id.startsWith("ev-voyage-coast") || hint.includes(title)), where + " directions");
    }
  }
  assert.equal(labels.size, 504);
  assert.equal(actions.size, 144);
  assert.equal(beats.size, 360);
  console.log(lang, beats.size, "transitions,", actions.size, "finales");
}

// Editorial checks for clues that used to vanish on alternate paths.
// Check the scene itself, excluding the next-city instruction.
const zh = languages.find(([lang]) => lang === "zh")[1];
function outcome(suffix, index = 0) {
  const scene = scenes.get("ev-voyage-" + suffix);
  return zh[scene.choices[index].resultText].split("\n\n")[0];
}
assert.match(zh[scenes.get("ev-voyage-coast9-1").body], /阿南.*莉拉.*小指.*左.*三掌/s);
assert.match(outcome("east5-2a"), /底稿.*抄.*页.*初九/);
assert.match(zh[scenes.get("ev-voyage-east5-3a").title], /工钱/);
assert.match(outcome("east5-3b"), /初八.*天亮.*初九/);
assert.doesNotMatch(outcome("east5-5bc"), /旧页还给/);
assert.match(zh["ui.notebook.brief.ev-voyage-inner7-1.0"], /白马/);
assert.match(zh["ui.notebook.brief.ev-voyage-inner7-1.1"], /歌/);
assert.doesNotMatch(zh["ui.notebook.brief.ev-voyage-inner7-1"], /白马|新马/);
assert.match(zh["ui.notebook.brief.ev-voyage-coast8-3b"], /直.*沉船/);
assert.match(zh["ui.handoff.coast9.5ab"], /小手印下/);
assert.match(zh[scenes.get("ev-voyage-east6-1").body], /花脚鸭.*理毛.*孵蛋.*接船.*第九/s);
assert.match(outcome("east3-3b"), /八.*七.*算上我/);
assert.match(outcome("inner7-2a"), /沙州.*画马/);
assert.match(outcome("inner7-2b"), /第三句.*沙州.*耳环/);
assert.match(outcome("coast7-4b", 1), /旧水囊.*针线/);
assert.match(zh[scenes.get("ev-voyage-coast9-3a").body], /拓纸.*小指.*无名指.*先湿/s);
assert.match(zh["first.east1.2a.end"], /梅花/);
assert.match(zh["first.east1.3a.end"], /新线.*拉了一下/);
assert.doesNotMatch(zh["first.east1.3a.end"], /梅花/);
for (const end of ["aa", "ab", "ba", "bb"]) {
  assert.match(outcome("coast11-5" + end), /娘.*种子/s);
}
for (const reply of ["answer", "late"]) {
  assert.match(zh["ui.field.port." + reply + ".body"], /右肩低.*短/);
}
assert.doesNotMatch(Object.values(zh).join("\n"), /只记下|墨还没干|水上的九句话/);
