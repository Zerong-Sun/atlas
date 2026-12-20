/** Print all five-city arcs and flag identical final prompts. No source writes. */
import { readFileSync, readdirSync } from "node:fs";
const read = path => JSON.parse(readFileSync(new URL("../../content/" + path, import.meta.url), "utf8"));
const dictionaries = ["zh", "en"].map(lang => read("i18n/" + lang + ".json"));
const [zh] = dictionaries;
const cities = new Map();
const arcs = new Map();
for (const table of ["cities", "events"]) {
  const dir = "tables/" + table + "/";
  for (const file of readdirSync(new URL("../../content/" + dir, import.meta.url)).sort()) {
    if (!file.endsWith(".json")) continue;
    for (const row of read(dir + file).records) {
      if (table === "cities") {
        cities.set(row.id, zh[row.name]);
        continue;
      }
      const match = /^ev-voyage-(.+)-(\d\w*)$/.exec(row.id);
      if (!match) continue;
      const [, arc, stage] = match;
      if (!arcs.has(arc)) arcs.set(arc, new Map());
      arcs.get(arc).set(stage, row);
    }
  }
}
const lines = [], queue = [];
for (const [id, events] of [...arcs].sort(([a],[b]) => a.localeCompare(b, "en", {numeric:true}))) {
  const stops = Array.from({length:5}, (_,i) => {
    const ids = new Set([...events].filter(([stage]) => stage.startsWith(String(i+1)))
      .flatMap(([,ev]) => ev.when.cities));
    if (ids.size !== 1 || !cities.has([...ids][0])) throw Error(id + " city " + (i+1));
    return cities.get([...ids][0]);
  });
  const ends = [...events].filter(([stage]) => stage.startsWith("5")).map(([,ev]) => ev);
  const counts = dictionaries.map(dict => [e => e.body, e => e.choices[0].label, e => e.choices[0].resultText]
    .map(key => new Set(ends.map(e => {
      if (!dict[key(e)]) throw Error("Missing " + key(e));
      return dict[key(e)];
    })).size));
  const title = zh[events.get("1").title].replace(/^远行 · /,"");
  const shared = counts.some(([body,action,result]) => [body,action,result].some(n => n !== 4));
  lines.push([id,title,stops.join(" → "),...counts.map(c => c.join(" / ")),shared ? "改写末幕" : "通读"]);
  if (id.startsWith("coast")) for (const e of ends) {
    const c = e.choices[0];
    queue.push([e.id,zh[e.body],zh[c.label],zh[c.resultText].replace(/\n+/g," ")]);
  }
}
function table(headers,rows) {
  for (const row of [headers, headers.map(()=>"---"), ...rows]) {
    console.log("|"+row.map(v => v.replaceAll("|","\\|")).join("|")+"|");
  }
}
console.log("# 五城远行逐线复核\n");
console.log("含剧透。每列数字依次为同一条线四个末幕中，正文、行动按钮、结果各有几种不同写法。逐字比较只筛查重复，仍需核对人物与因果。\n");
table(["编号","首幕","路线","中文","英文","下一步"],lines);
console.log("\n## 沿海末幕（"+queue.length+" 场）\n");
console.log("首个字母对应第一城的选择，第二个字母对应第四城的选择，a 为第一项，b 为第二项。对照[中文](../content/story/coast-voyages/zh.md)与[英文](../content/story/coast-voyages/en.md)。\n");
table(["事件","现场","行动","回应"],queue);
