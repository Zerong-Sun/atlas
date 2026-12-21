// Pack four transparent, hand-painted 4x4 plates into the game's 8x8 atlas.
// Run from fatequest with pngjs 7: node tools/art/market_wares.cjs <plate-dir>
// Inputs 0.png … 3.png follow the IDs in wares.json. The final three studies
// are alternates, not goods. Keep the explicit slot map stable across DB edits.
const { PNG } = require('pngjs');
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');

const src = process.argv[2];
assert(src, 'Provide the directory containing the four original plates.');
const folder = 'assets/market';
const slots = JSON.parse(fs.readFileSync(path.join(folder, 'wares.json')));
const goods = JSON.parse(fs.readFileSync('content/tables/goods.json')).records;
assert.deepEqual(Object.keys(slots).sort(), goods.map(g => g.id).sort());
assert.deepEqual(Object.values(slots).sort((a, b) => a - b), goods.map((_, i) => i));

// Hand-checked gutters, since a painted fan can span a few pixels past
// the nominal grid line. Only copy source pixels, preserving original alpha.
const gutters = [
  [[311, 627, 940], [315, 618, 936]],
  [[309, 629, 937], [315, 625, 934]],
  [[312, 625, 938], [312, 625, 942]],
  [[313, 623, 935], [315, 629, 936]],
];
const cell = 336;
const atlas = new PNG({width: cell * 8, height: cell * 8});
atlas.data.fill(0);
for (const [k, [cols, rows]] of gutters.entries()) {
  const plate = PNG.sync.read(fs.readFileSync(path.join(src, k + '.png')));
  assert(plate.width === 1254 && plate.height === 1254, 'Check plate dimensions and gutters');
  const ys = [0, ...rows, plate.height];
  for (let i = 0; i < 16; ++i) {
    const slot = k * 16 + i;
    if (slot >= goods.length) break;
    const row = Math.floor(i / 4), col = i % 4;
    let cuts = cols;
    if (k === 0 && row === 1) cuts = [311, 610, 940];
    if (k === 2 && row === 2) cuts = [306, 633, 938];
    const xs = [0, ...cuts, plate.width];
    let left = plate.width, right = 0, top = plate.height, bottom = 0;
    for (let y = ys[row]; y < ys[row + 1]; ++y) {
      for (let x = xs[col]; x < xs[col + 1]; ++x) {
        const alpha = plate.data[(y * plate.width + x) * 4 + 3];
        if (alpha < 90) continue;
        left = Math.min(left, x);
        top = Math.min(top, y);
        right = Math.max(right, x);
        bottom = Math.max(bottom, y);
      }
    }
    const w = right - left + 1, h = bottom - top + 1;
    assert(w > 150 && h > 150 && Math.max(w, h) <= cell - 16, 'Check art in slot ' + slot);
    assert(left > xs[col] && right < xs[col + 1] - 1 && top > ys[row] && bottom < ys[row + 1] - 1,
      'A gutter touches artwork in slot ' + slot);
    // Include the anti-aliased fringe, reserve transparent space for mipmaps.
    const x = Math.max(left - 3, xs[col]), y = Math.max(top - 3, ys[row]);
    const width = Math.min(right + 4, xs[col + 1]) - x;
    const height = Math.min(bottom + 4, ys[row + 1]) - y;
    PNG.bitblt(plate, atlas, x, y, width, height,
      slot % 8 * cell + Math.floor((cell - w) / 2) + x - left,
      Math.floor(slot / 8) * cell + Math.floor((cell - h) / 2) + y - top);
  }
}
fs.writeFileSync(path.join(folder, 'wares.png'), PNG.sync.write(atlas));
