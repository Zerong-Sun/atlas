// Produce a local, offline proof from Godot window captures and the shipping audio.
// Run from fatequest after the capture commands in docs/MINIGAMES.md.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { resolve, relative } from 'node:path';
import assert from 'node:assert/strict';

const root = fileURLToPath(new URL('../../', import.meta.url));
const out = resolve(root, 'build/playtest');
const json = file => JSON.parse(readFileSync(resolve(root, file), 'utf8'));
const zh = json('content/i18n/zh.json');
const lessons = json('content/tables/divination_lessons.json').records;
const {sources, clips} = json('tools/audio/recitals.json');
const performances = new Map();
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
    const take = clips[id];
    assert(take && take.end - take.start > 35, 'Missing or short performance ' + id);
    const info = sources[take.recording];
    assert(info?.license.startsWith('https://creativecommons.org/licenses/by/'), 'Uncredited track ' + id);
    const file = resolve(root, 'assets/audio/recitals', id + '.ogg');
    const data = readFileSync(file);
    assert(data.length > 150000 && data.toString('ascii',0,4) === 'OggS' && data.includes('vorbis') &&
      data.includes(info.source) && data.includes(info.license), 'Invalid or uncredited audio ' + id);
    themes.add(createHash('sha256').update(data).digest('hex'));
    const src = relative(out,file).replaceAll('\\','/');
    let formats = '<source src="' + src + '" type="audio/ogg">';
    if (process.env.FFMPEG) {
      // Offline fallback for browsers without Ogg support. The game only uses Vorbis.
      mkdirSync(resolve(out,'recitals'), {recursive:true});
      const mp3 = 'recitals/' + id + '.mp3';
      execFileSync(process.env.FFMPEG, ['-v','error','-i',file,'-c:a','libmp3lame','-q:a','3',
        '-metadata','comment=' + info.source + ' ' + info.license,'-y',resolve(out,mp3)]);
      formats += '<source src="' + mp3 + '" type="audio/mpeg">';
    }
    const caption = name === '曲调' ? title : title + ' · ' + name;
    const player = '<div class="take"><strong>' + escape(info.title) + '</strong>' +
      '<audio aria-label="' + escape(caption) + '" controls preload="none">' + formats + '</audio>' +
      '<small>' + escape(info.artist) + ' · <a href="' + info.source + '">原录音</a> · ' +
      '<a href="' + info.license + '">CC BY ' + info.license.split('/').at(-2) + '</a></small></div>';
    performances.set(id, '<article id="' + id + '"><h2>' + escape(caption) + '</h2>' + player + '</article>');
    return (name === '曲调' ? '' : '<h4>'+escape(name)+'</h4>') + player;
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
assert.equal(performances.size,Object.keys(clips).length);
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
h4{color:#844132;margin:1em 0 0}.take{margin:1em 0}strong{font-weight:400}
small{display:block;color:#72523c;font-family:serif;font-size:14px}
audio{height:38px;width:100%;display:block;margin:.6em 0}a{color:#40536f}
nav{display:flex;flex-wrap:wrap;gap:1.25em;margin-top:1em}
article{min-width:0;border-top:1px solid #c8af84;padding-top:6px}
</style><body>`;
const foot = '<script>document.addEventListener("play",e=>{for(const a of document.querySelectorAll("audio")) if(a!==e.target)a.pause()},true)</script></body></html>';
const note = '<p>17 份录音，34 段选曲。每段保留原演奏的速度和强弱，经过节选、均衡、响度调整和淡入淡出，部分加了空间回响。切换曲目时上一段自动停下。</p>';
writeFileSync(resolve(out,'minigames.html'), header + '<h1>远行之书 · 画页与曲调</h1>' + note +
  '<nav><a href="recitals.html">只听配乐</a><a href="unified/annex.png">翻阅占术全书</a></nav>' +
  '<h3>城中八戏</h3><main>' + pieces.slice(0,8).join('') +
  '</main><h3>二十四门研习</h3><main>' + pieces.slice(8).join('') + '</main>' + foot);
const first = ['ormus','reading','iching','vedic','reef','scrying'];
const order = new Set([...first, ...performances.keys()]);
writeFileSync(resolve(out,'recitals.html'),header.replace('画页与曲调','小游戏曲选') +
  '<h1>远行之书 · 小游戏曲选</h1>' + note +
  '<nav><a href="minigames.html">回到实机画册</a><a href="#ormus">桑图尔扬琴</a><a href="#quay">酒狂</a>' +
  '<a href="#tile">卡农琴</a><a href="#dream">人声</a></nav><h3>城中八戏与二十四门研习</h3><main>' +
  [...order].map(id=>performances.get(id)).join('') + '</main>' + foot);
console.log('32 captures and 34 performances in build/playtest/minigames.html and recitals.html');
