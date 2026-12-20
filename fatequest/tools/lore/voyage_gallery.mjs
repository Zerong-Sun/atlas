#!/usr/bin/env node
/** Run after --gui tests/smoke_voyage_finales.gd. Redirect into build/<edition>/index.html. */
import { existsSync, readFileSync, readdirSync } from "node:fs";
import assert from "node:assert/strict";
const root = new URL("../../", import.meta.url);
const read = path => JSON.parse(readFileSync(new URL("content/" + path, root), "utf8"));
const zh = read("i18n/zh.json");
const city = new Map(readdirSync(new URL("content/tables/cities/", root)).filter(f => f.endsWith(".json"))
  .flatMap(f => read("tables/cities/" + f).records.map(c => [c.id, zh[c.name]])));
const events = new Map(["voyages", "ports"].flatMap(f => read("tables/events/" + f + ".json").records)
  .filter(e => e.id.startsWith("ev-voyage-")).map(e => [e.id.slice(10), e]));
const escape = s => s.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;");
const keys = [...events.keys()].filter(id => id.endsWith("-1")).map(id => id.slice(0, -2));
assert.equal(keys.length, 36);
function song(key) {
  const stem = "assets/audio/voyage/scores/" + key;
  const file = stem + (existsSync(new URL(stem + ".ogg", root)) ? ".ogg" : ".wav");
  assert(existsSync(new URL(file, root)), file);
  return `<audio controls preload="none" src="../../${file}"></audio>`;
}
const options = [], sections = [];
for (const key of keys) {
  const get = step => events.get(key + "-" + step);
  const title = escape(zh[get("1").title].split(" · ")[1]);
  const endings = key.startsWith("coast") ? ["aa","ab","ba","bb"] : ["ac","ad","bc","bd"];
  const stops = ["1","2a","3a","4a","5"+endings[0]].map(step => escape(city.get(get(step).when.cities[0])));
  options.push(`<option value="${key}">${stops[0]} · ${title}</option>`);
  const cards = endings.map(branch => {
    const [a, b] = branch;
    const first = get("1").choices[Number(a === "b")];
    const turn = get("4"+a).choices[Number("bd".includes(b))];
    const last = get("5"+branch);
    const shot = last.id + ".png";
    assert(existsSync(new URL("build/" + shot, root)), shot);
    return `<article><h2>${escape(zh[last.title].replace(/^5\/5 · /, ""))}</h2>
    <p>${escape(zh[first.label])}　→　${escape(zh[turn.label])}</p>
    <a href="../${shot}"><img loading="lazy" width="960" height="640" src="../${shot}" alt="${escape(zh[last.choices[0].resultText])}"></a>
    <footer>尾奏 ${song(key+"-5"+branch)}</footer></article>`;
  });
  sections.push(`<section data-key="${key}" hidden><header><div><h1>${title}</h1><p>${stops.join(" → ")}</p></div>
  <footer>主题 ${song(key)}</footer></header><p class="start">${escape(zh[get("1").body])}</p>
  <div class="grid">${cards.join("")}</div></section>`);
}
console.log(`<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>远行之书 · 三十六条远行</title>
<style>
*{box-sizing:border-box}body{max-width:1250px;margin:auto;padding:3vw;color:#252e2b;background:#f6f1e5;font:17px/1.65 Georgia,"Songti SC",serif}
nav,header,footer{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:12px}
nav{border-bottom:1px solid #ac8457;padding-bottom:1em;color:#824621}select{font:inherit;background:#154f49;color:white;padding:10px;max-width:100%}
header{margin-top:25px}h1,h2,p{margin:0}h1{font-size:clamp(30px,4vw,50px);font-weight:500;color:#154f49}
.start{margin:1.2em 0 2em;max-width:47em;font-size:1.1em}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(440px,100%),1fr));gap:32px}
article{border-top:1px solid #ad916e;padding-top:12px}h2{font-size:22px}article p{color:#744329;margin:.25em 0 .8em;min-height:3.3em}
img{width:100%;height:auto;display:block}footer{flex-wrap:nowrap;color:#154f49;font-weight:600;margin:10px 0}audio{width:min(340px,64vw);height:38px}
</style>
<nav>远行之书　/　36 篇 · 144 幅结局　含剧透<select aria-label="选择故事">${options.join("")}</select></nav>
${sections.join("")}
<script>
const select=document.querySelector('select');
function show(){
  const id=location.hash.slice(1);
  select.value=Array.from(select.options).some(o=>o.value===id)?id:select.options[0].value;
  document.querySelectorAll('audio').forEach(a=>a.pause());
  document.querySelectorAll('section').forEach(s=>{
    s.hidden=s.dataset.key!==select.value;
    if(!s.hidden) s.querySelectorAll('audio').forEach(a=>a.preload='metadata');
  });
  window.scrollTo(0,0);
}
select.onchange=()=>{location.hash=select.value};
window.onhashchange=show;
document.addEventListener('play',e=>document.querySelectorAll('audio').forEach(a=>{if(a!==e.target)a.pause()}),true);
show();
</script></html>`);
