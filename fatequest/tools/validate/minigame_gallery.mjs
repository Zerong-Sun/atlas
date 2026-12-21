// Produce a local, offline proof from Godot window captures and the shipping audio.
// Run from fatequest after the capture commands in docs/MINIGAMES.md.
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { resolve, relative } from 'node:path';
import assert from 'node:assert/strict';

const root = fileURLToPath(new URL('../../', import.meta.url));
const out = resolve(root, 'build/playtest');
const json = file => JSON.parse(readFileSync(resolve(root, file), 'utf8'));
const zh = json('content/i18n/zh.json');
const lessons = json('content/tables/divination_lessons.json').records;
const pieces = [];
const themes = new Set();
const captures = new Set();

function checkCapture(image) {
  const data = readFileSync(resolve(out, image));
  assert(data.length > 32 && data.toString('hex', 0, 8) === '89504e470d0a1a0a' &&
    data.toString('ascii', 12, 16) === 'IHDR' && data.toString('ascii', data.length - 8, data.length - 4) === 'IEND' &&
    data.readUInt32BE(16) > 0 && data.readUInt32BE(20) > 0, 'Invalid screenshot ' + image);
  const hash = createHash('sha256').update(data).digest('hex');
  assert(!captures.has(hash), 'Duplicate screenshot ' + image);
  captures.add(hash);
}

checkCapture('unified/annex.png');
const escape = s => s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;');

function record(title, detail, image, tracks) {
  assert(title && detail, 'Missing caption for ' + image);
  checkCapture(image);
  const audio = Object.entries(tracks).map(([name, id]) => {
    const file = resolve(root, 'assets/audio/minigames', id + '.wav');
    const data = readFileSync(file);
    assert(data.length > 200000 && data.toString('ascii', 0, 4) === 'RIFF' &&
      data.toString('ascii', 8, 12) === 'WAVE' && data.readUInt32LE(4) === data.length - 8,
      'Invalid audio for ' + id);
    themes.add(createHash('sha256').update(data).digest('hex'));
    return '<label>' + escape(name) + '<audio controls preload="none" loop src="' +
      relative(out,file).replaceAll('\\','/') + '"></audio></label>';
  });
  pieces.push('<article><h2>' + escape(title) + '</h2><p>' + escape(detail) + '</p>' +
    '<a target="_blank" rel="noopener" href="' + image + '"><img loading="lazy" src="' +
    image + '" width="1280" height="720" alt="' + escape(title) + '"></a>' + audio.join('') + '</article>');
}

record(zh['games.dice'],'威尼斯 · 刺桐 · 忽鲁谟斯','minigames/dice-zh.png',
  {'威尼斯':'venice','刺桐':'zayton','忽鲁谟斯':'ormus'});
for (const [id,city] of Object.entries({quay:'kinsay',tile:'samarcanda',reef:'maldive',
  jade:'cotan',echo:'zayton',chase:'cascar',bid:'tauris'})) {
  record(zh[(id==='quay'?'games.':'jobs.')+id],zh['city.'+city+'.name'],
    'minigames/'+id+'-zh.png',{'曲调':id});
}
for (const {method:id,challenge} of lessons) {
  const name = ['iching','jiaobei','liuyao'].includes(id) ? id+'-cast' : id;
  record(zh[challenge.title],zh[challenge.culture],
    id==='tarot'?'minigames/reading-zh.png':'unified/'+name+'.png',{'曲调':id==='tarot'?'reading':id});
}
assert.equal(pieces.length,32);
assert.equal(themes.size,34,'Every score should be different');
const header = `<!doctype html><html lang="zh"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>远行之书 · 画页与曲调</title>
<style>
@font-face{font-family:Quill;src:url('../../assets/fonts/FarRoadsQuill.ttf')}
@font-face{font-family:Journal;src:url('../../assets/fonts/FarRoadsJournal.ttf')}
body{margin:auto;padding:4vw;max-width:1560px;font:17px Journal,serif;background:#f3ebdc;color:#39281c}
h1,h2,h3{font-family:Quill,serif;font-weight:normal;margin:.5em 0}
h1{font-size:clamp(32px,4vw,62px)}h2{font-size:26px;color:#844132}
h3{border-bottom:1px solid #a68750;color:#40536f;padding-top:1em;font-size:30px}
main{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(495px,100%),1fr));gap:32px}
p{margin:.6em 0}img{width:100%;height:auto;display:block}
label{display:flex;align-items:center;gap:12px;font-size:15px;margin:10px 0}
audio{height:36px;min-width:120px;flex:1}a{color:#40536f}
</style><body><h1>远行之书 · 画页与曲调</h1>
<p>32 项实机画面，34 首循环曲。点图查看原尺寸，点播放试听。切换曲目时上一首自动停下。</p>
<a href="unified/annex.png">翻阅占术全书</a><h3>城中八戏</h3><main>`;
writeFileSync(resolve(out,'minigames.html'), header + pieces.slice(0,8).join('') +
  '</main><h3>二十四门研习</h3><main>' + pieces.slice(8).join('') +
  '</main><script>document.addEventListener("play", e => { for (const a of document.querySelectorAll("audio")) if(a!==e.target) a.pause() },true)</script></body></html>');
console.log('32 captures and 34 distinct scores in build/playtest/minigames.html');
