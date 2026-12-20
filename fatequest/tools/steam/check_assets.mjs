/** Check the internal playtest inventory. Source records do not establish distribution rights. */
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {readFileSync} from "node:fs";

const read = p => readFileSync(new URL("../../" + p, import.meta.url));
const cards = JSON.parse(read("assets/decks/tarot/DECK_MANIFEST.json")).cards;
assert.equal(new Set(cards.map(c => c.id)).size, 78);
assert.equal(new Set(cards.map(c => c.path)).size, 78);
for (const card of cards) {
  assert(card.source_page && card.license_statement && card.license_evidence, card.id);
  for (const [file, hash] of [[card.source_path, card.source_sha256], [card.path, card.output_sha256]]) {
    assert.equal(createHash("sha256").update(read(file)).digest("hex"), hash, file);
  }
}
console.log("Tarot: 78 originals and 78 runtime images match the recorded hashes.");
const art = "build/p2-20261220/store/";
for (const [name, w, h] of [["header",920,430],["small",462,174],["main",1232,706],
  ["vertical",748,896],["library",600,900],["hero",3840,1240],["logo",1280,540],
  ["background",1438,810],["shortcut",256,256]]) {
  const png = read(art + name + ".png");
  assert.equal(png.toString("ascii",1,4), "PNG");
  assert.deepEqual([png.readUInt32BE(16),png.readUInt32BE(20)], [w,h], name);
  if (name === "logo") assert.equal(png[25], 6, "logo needs alpha");
}
const jpg = read(art + "app.jpg");
const frame = jpg.indexOf(Buffer.from([0xff,0xc0]));
assert(frame > 0);
assert.deepEqual([jpg.readUInt16BE(frame+5), jpg.readUInt16BE(frame+7)], [184,184]);
console.log("10 storefront layouts and icons match the intended sizes.");
