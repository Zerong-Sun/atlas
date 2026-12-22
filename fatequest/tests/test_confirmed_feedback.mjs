#!/usr/bin/env node
/** Regression gate for the effects-backed transaction prose queue. */
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = fileURLToPath(new URL("..", import.meta.url));
const csvPath = join(ROOT, "docs/library_audit/text_confirmed_rewrite_items.csv");

function parseCsv(text) {
  const rows = [];
  let row = [], cell = "", quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c === '"' && text[i + 1] === '"') { cell += '"'; i++; }
      else if (c === '"') quoted = false;
      else cell += c;
    } else if (c === '"') quoted = true;
    else if (c === ',') { row.push(cell); cell = ""; }
    else if (c === "\n") { row.push(cell); rows.push(row); row = []; cell = ""; }
    else if (c !== "\r") cell += c;
  }
  if (cell || row.length) { row.push(cell); rows.push(row); }
  const headers = rows.shift();
  return rows.filter((r) => r.length === headers.length)
    .map((r) => Object.fromEntries(headers.map((h, i) => [h, r[i]])));
}

const rows = parseCsv(readFileSync(csvPath, "utf8"));
const zh = JSON.parse(readFileSync(join(ROOT, "content/i18n/zh.json"), "utf8"));
const en = JSON.parse(readFileSync(join(ROOT, "content/i18n/en.json"), "utf8"));
const seen = new Set();
const forbidden = [
  "银钱易手", "一注钱款进出", "囊中为之或增或减", "货物易手", "货舱又添了几分",
  "Coin changes hands", "Money moves — a little the better or the worse for you",
  "Goods change hands", "The trade fills your hold a little",
];
const errors = [];
// The October CSV indexes the original choices. Prices and even the rewards
// have changed since then. The receipt uses the actual purse delta and is
// rendered separately from the prose (tested by test_story_continuity.gd).
const tables = new Map();
let paid = 0, received = 0, noncash = 0;
for (const row of rows) {
  if (seen.has(row.key)) errors.push(`duplicate key ${row.key}`);
  seen.add(row.key);
  const [path, event, index] = JSON.parse(row.event_evidence)[0];
  if (!tables.has(path)) tables.set(path, JSON.parse(readFileSync(join(ROOT, path), "utf8")).records);
  const choice = tables.get(path).find(r => r.id === event)?.choices[index];
  if (!choice || choice.resultText !== row.key) { errors.push("stale choice " + row.key); continue; }
  const delta = choice.effects.filter(e => e.op === "coins").reduce((sum, e) => sum + e.value, 0);
  if (!Number.isSafeInteger(delta) || delta % 50 !== 0) errors.push("invalid silver " + row.key);
  if (choice.purchase || delta < 0) paid++;
  else if (delta > 0) received++;
  else {
    noncash++;
    if (!choice.effects.some(e => ["fate","reputation"].includes(e.op) && e.value > 0))
      errors.push("missing reward " + row.key);
  }
  for (const [lang, dict] of [["zh", zh], ["en", en]]) {
    const value = dict[row.key];
    if (typeof value !== "string") { errors.push(`missing ${lang} ${row.key}`); continue; }
    if (choice.purchase && /\d+\s*(银|silver)/i.test(value))
      errors.push("fixed price on variable purchase " + row.key);
    if (delta) {
      const receipt = dict[delta < 0 ? "ui.notebook.paid" : "ui.notebook.received"];
      const amount = Math.abs(delta) / 100;
      const direction = delta < 0 ? (lang === "zh" ? "付出" : "paid") : (lang === "zh" ? "收到" : "received");
      if (!receipt?.includes(direction + " %s")) errors.push("payment format " + lang + " " + row.key);
      for (const match of value.matchAll(/(\d+(?:\.\d+)?)\s*(?:银(?!币)|silver\b)/gi)) {
        if (Number(match[1]) !== amount) errors.push("stale price " + lang + " " + row.key);
      }
    }
    for (const phrase of forbidden) if (value.includes(phrase)) errors.push(`ambiguous phrase ${lang} ${row.key}: ${phrase}`);
  }
}
if (rows.length !== 92) errors.push(`expected 92 queue rows, got ${rows.length}`);
if (paid !== 71 || received !== 14 || noncash !== 7) errors.push(`unexpected payments ${paid}/${received}/${noncash}`);
if (errors.length) { console.error(errors.join("\n")); process.exit(1); }
console.log(`CONFIRMED_FEEDBACK: PASS (${rows.length} rows, effects and bilingual prose aligned)`);
