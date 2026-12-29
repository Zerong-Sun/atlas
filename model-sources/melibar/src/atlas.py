from pathlib import Path
import json,base64
d=Path(__file__).resolve().parents[1]
places=[
['Harbour','古里港全景','Kozhikode','海在西，河在南。点按图中编号进入各处，或用左右方向键切换。图中左侧为北，城市尺寸经过压缩。','Harbour_h','Harbour_a'],
['Shore','海滩与外海锚地','Arabian Sea','近处是搁滩的小艇、缆桩和用绳索捆扎的货包，远处的帆船停在开放锚地。船型、数量和离岸距离为推定。','Shore_o','Shore_l'],
['Bazaar','大集市与货栈','Valiyangadi','沿街木柱廊遮蔽布卷、陶罐和香料篮。叶编屋面参照本地建筑史，货摊排列、雨篷和色彩为场景设计。','Bazaar_n','Bazaar_a'],
['Mishkal','米什卡尔清真寺','Kuttichira  /  Mishkal','水池倒映火灾前的五层木构。当地文献记载原有五层，1510 年遭火灾。各层收分、檐口尺寸与外观属推定。','Chira_n','Chira_f'],
['Jama','贾玛清真寺','Jama Palli','大礼拜空间和上部木构取自地方文献。当前先表现临池界面，平面轮廓和细部雕刻经过简化。','Jama_g1'],
['Muchundi','穆春迪清真寺','Muchundi Palli','这处地标采用双层屋顶、三角形装饰山墙和约 1.5 米高的台基。门扇和木雕为概念表达。','Muchundi_f'],
['Tali','塔利湿婆神庙','Tali Mahadeva','双层圣殿以阶状外凸的石台、方柱和彩绘墙板表现车形轮廓。门上黄铜纹样为推定设计，没有复刻现存壁画。','Tali_n'],
['Palace','扎莫林王宫','Royal audience hall','朝见厅、门廊和内院位于塔利西北一带。建筑位置参考史籍的方向关系，殿堂外观缺少同年代测绘依据。','Palace_e','Palace_c'],
['Mananchira','王室水池','Mananchira','王室供水池与库蒂奇拉的公共水池分开呈现。池岸保留树木和低层房屋，未加入现代公园设施。','Mananchira_g1'],
['River','卡拉伊河口','Kallayi','浅滩连接海岸和河道，独木舟往来于河口聚落。对照初稿可见原来断开的岸线已修补。','River_i','River_f'],
['Shoulder','市集行走','35 mm  /  frame 11','35 毫米越肩镜头随人物向海面移动。播放两秒动作测试，或切换到第 33 帧查看肩巾穿透修正。','Shoulder_n','Shoulder_w1','Shoulder_before33','Shoulder_check33'],
['Stride','步态复核','Foot IK  /  frame 11','侧机位用于检查衣摆和落脚。重新设定手臂方向、膝盖目标和裹裙长度。对照帧为同一时刻的动作调整前后。','Stride_f','Stride_e'],
['Arcade','清真寺拱廊','Mishkal  /  lower gallery','石灰抹面的红土石砌体承担下层围护。三处门洞通往带木柱的内廊。对照图可见减少墙面黑斑和打开门洞后的变化。','Arcade_n','Arcade_j'],
['TaliDoor','圣殿门廊','Tali  /  threshold','抬高檐下的环境反射光，补齐灯架的连续支杆。立面以石柱、木门和黄铜装饰区分材质。','TaliDoor_l','TaliDoor_k']]
photos={n:'data:image/png;base64,'+base64.b64encode((d/'frames'/(n+'.png')).read_bytes()).decode() for item in places for n in item[4:]}
html="""<!DOCTYPE html><html lang="zh-Hans"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>古里港 · 1498</title>
<style>
*{box-sizing:border-box}body{background:#111e1d;color:#f3ebda;margin:0;font:15px/1.72 system-ui,"PingFang SC",sans-serif}
main{width:min(1260px,95%);margin:auto;padding:22px 0 44px}header,footer,.bar{display:flex;gap:14px;justify-content:space-between;align-items:center;flex-wrap:wrap}
header{border-bottom:1px solid #53605b;margin-bottom:23px;padding-bottom:17px}h1,h2{font-family:"Songti SC",serif;letter-spacing:.08em;margin:0;font-weight:500}h1{font-size:32px}h2{font-size:26px}small,.meta,b{color:#d6b782;font:12px/1.5 ui-monospace,monospace;letter-spacing:.1em}article{display:grid;grid-template-columns:minmax(0,3fr) minmax(245px,1fr);gap:28px}.picture{position:relative;aspect-ratio:16/9;background:#263c39}img{display:block;width:100%;height:100%;object-fit:contain;position:absolute}button{font:inherit;color:inherit;background:none;cursor:pointer;border:1px solid #63746e;padding:6px 13px;border-radius:3px}button:hover,button:focus-visible,.active{background:#e4c18c!important;color:#142421!important}nav{display:grid;grid-template-columns:1fr 1fr;align-content:start;gap:5px}nav button{border:0;border-bottom:1px solid #384746;text-align:left;padding:9px 4px;font-size:13px}nav button:first-child{grid-column:span 2}b{margin:0 6px 0 2px}.active b,button:hover b{color:inherit}.pin{position:absolute;background:#102926de;border:1px solid #f7d995;border-radius:100%;transform:translate(-50%,-50%);width:26px;height:26px;padding:0;font:13px monospace;color:#ffdea4;box-shadow:0 1px 6px #0008}#controls{display:flex;gap:7px;flex-wrap:wrap;font-size:13px}.bar{margin:14px 0}aside p,footer{color:#bdc9c2;font-size:13px}footer{border-top:1px solid #425854;margin-top:19px;padding-top:12px}a{color:#eed7ad;text-underline-offset:4px}p{margin:.65em 0}aside h2{margin-top:18px}
@media(max-width:880px){article{display:block}nav{grid-template-columns:repeat(3,1fr);margin-top:15px}nav button:first-child{grid-column:auto}.pin{width:20px;height:20px;font-size:11px}}@media(max-width:570px){nav{grid-template-columns:1fr 1fr}.pin{width:16px;height:16px;font-size:10px}main{width:94%}h1{font-size:26px}.bar{gap:8px}}
</style><main><header><h1>古里港　<span style="color:#d6b782">1498</span></h1><small>CALICUT　/　马拉巴尔海岸　 ·　雨季</small></header>
<article><section><div class="picture"><img id="still"><video id="walk" playsinline loop muted controls hidden style="width:100%;position:absolute;height:100%" src="data:video/mp4;base64,CLIP"></video><div id="pins"></div></div><div class="bar"><small id="caption"></small><div id="controls"></div></div><h2 id="name"></h2><p id="note"></p></section>
<aside><nav></nav><h2>复原依据</h2><p><a href="https://www.gsd.harvard.edu/exhibition/the-vernacular-architecture-of-kerala-a-case-study-of-mishkal-mosque-of-calicut-india/">哈佛设计研究生院实测研究</a>　<a href="https://www.keralatourism.org/temples/kozhikode/tali">塔利神庙</a></p><p>以 15 世纪末为时间切片。文献可支持地标类型、部分层数及相对方位。街巷、密度、船只和装饰均含推定。</p>
<p><a href="https://www.keralatourism.org/malabar/mishkal-mosque/79">库蒂奇拉三寺</a>　<a href="https://www.sahapedia.org/architectural-overview-kozhikode">本地建筑史</a>　<a href="https://kozhikodecorporation.lsgkerala.gov.in/system/files/2019-06/master-plan-kozhikode-corp-report_0.pdf#page=223">市政遗产资料</a></p></aside></article>
<footer><span>Blender 4.3.2　·　Cycles 低采样实渲　·　OIDN　·　AgX</span><span>图册含历次试帧　·　云端工程已设为 256 采样</span></footer></main>
<script>
const places=PLACES, coords=POINTS, images=PHOTOS;
const el=x=>document.getElementById(x),nav=document.querySelector('nav');
function add(p,label,fn){const b=document.createElement('button');b.innerHTML=label;b.onclick=fn;p.append(b);return b}
let index=0;
places.forEach((d,i)=>add(nav,'<b>'+String(i).padStart(2,'0')+'</b>'+d[1],()=>show(i)));
function show(i,k=4){
index=i;el('walk').pause();el('walk').hidden=true;el('still').hidden=false;const d=places[i];el('still').src=images[d[k]];el('still').alt=d[1];el('name').textContent=d[1];el('note').textContent=d[3];
el('caption').textContent=d[2].toUpperCase().split(' /  FRAME')[0]+'　·　'+d[k]+'.png';
el('controls').replaceChildren();el('pins').replaceChildren();
[...nav.children].forEach((x,j)=>x.classList.toggle('active',i===j));
if(i===0&&k===4)places.forEach((v,j)=>{if(!coords[v[0]])return;const [x,y]=coords[v[0]],b=add(el('pins'),j,()=>show(j));b.className='pin';b.title=v[1];b.setAttribute('aria-label',v[1]);b.style.left=x+'%';b.style.top=y+'%'});
if(i===10)add(el('controls'),'▶ 动作测试',()=>{el('walk').hidden=false;el('still').hidden=true;el('caption').textContent='35 MM　·　12 FPS　·　3 SPP';el('walk').play()});
if(i)add(el('controls'),'全城',()=>show(0));
if(d.length>5)d.slice(4).forEach((_,n)=>add(el('controls'),[(i===10?'第 11 帧':'复渲'),'早期试帧','第 33 帧修正前','第 33 帧修正后'][n],()=>show(i,n+4)).classList.toggle('active',k===n+4));
}
document.onkeydown=e=>{if(e.key==='ArrowRight'||e.key==='ArrowLeft')show((index+(e.key==='ArrowRight'?1:-1)+places.length)%places.length)};
show(0)</script></html>"""
(d/'古里港图册.html').write_text(html.replace('CLIP',base64.b64encode((d/'Calicut_Walk_Test.mp4').read_bytes()).decode()).replace('PLACES',json.dumps(places,ensure_ascii=False)).replace('POINTS',(d/'refs/map.json').read_text()).replace('PHOTOS',json.dumps(photos)))
