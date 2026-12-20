# 远行插图与声音

## 画面出场顺序

[插图绑定](../game/map/map_art.gd)只按事件编号取方形区域。无图时保留文字和城景。三个线索格各有独立的显示时机。

| 线路 | 人物 | 物件出现时机 |
|---|---|---|
| east6 | 阿萝、水手 | 桐庐画完后，刺桐 3a 才能对照两幅画 |
| inner6 | 阿山、女孩 | 甘州从鼓里取出木片之后，亦集乃 4a 展示竹哨与花押 |
| coast8 | 阿莎、学徒 | 学徒在基尔瓦辨明珊瑚后，索法拉 5aa、5ab 才能对比海草与珊瑚 |

## 声音出场顺序

从项目目录运行 `python3 tools/audio/compose_voyage_cues.py` 可用 NumPy 重建[八段单声道音频](../assets/audio/voyage/)。短调和音效由振荡器、包络与滤波噪声合成，无外部采样或真人演唱。[播放逻辑](../game/audio/audio_director.gd)使用独立的 SFX 播放器。关闭弹窗、换页或静音时停止。读档回到结果页只恢复该页的声音。

| 场次 | 声音 | 静音时的文字线索 |
|---|---|---|
| east6 1、2b、4b | ninth_line | 阿萝教的第九句，后来水手哼出尾音 |
| east6 3b、5bc 的结果 | across_water | 海船上的应答，最后是桥下的回声 |
| inner6 1 | caravan_tail | 领驼哨响，队尾跟着响了一声 |
| inner6 4a 选吹哨后 | reed | 玩家借竹哨吹尾音 |
| inner6 4a 选唱歌后、5ac | last_verse | 井边唱完、兄妹重唱，尾声留给妹妹 |
| coast8 2a | hull | 船底擦响，海草从船尾浮起 |
| coast8 3a | still_water | 叫停船桨，观察绿影是否随水倒伏 |
| coast8 5ab 的结果 | mooring | 学徒接舵进港再折返 |

首轮试听关注远处回应是否听得清、鼓哨是否盖住翻页、合成音色是否适合长期保留。未做历史乐器复原。

## 插图来源

内置 imagegen 生成 [九格原图](../assets/art/voyage-plates.png)，均为虚构人物与线索示意，不能作为服饰或史实考据。三行依次对应水上的九句话、沙里喊你的人、潮水里的脚印。运行时按格取图。

### 生成提示

Create a single square game art asset: a precise 3 by 3 atlas of NINE separate, full bleed, equal square tiles. Each tile will be used individually in a historical literary adventure game, so the grid boundaries must be exactly at one-third and two-thirds horizontally and vertically, edge to edge, zero margins, NO lines, NO gutters. No typography, writing, captions, frames, borders, logos or UI anywhere. Rich traditional hand-painted gouache and ink, softly weathered parchment tooth, expressive faces, cinematic side light, clear shapes and deep tonal contrast. Realistic anatomy. Consistent medieval travel journal illustration style. Each portrait shows a single fictional individual centered, close half-length, head fully visible, face in upper middle, expressive hands if present. Each tile is an independent picture. Read by rows:
Top left: A Luo, a thoughtful young adult Cham woman interpreter, dark pinned hair, gold drop earring, teal woven wrap jacket, standing on a boat with a distant misty Hangzhou lake behind her, looking right. Top center: her young adult Southeast Asian sailor companion, short wavy black hair, heavy work shirt, red headcloth, one hand on gunwale, holding back tears, blue lake behind, looking left. Top right: closeup still life in warm wood by a ship window with water visible, two overlapping parchment sketches side by side on timber. Each shows the same crooked small house drawn in brown ink; on the left it stands on stilts in water, on right it stands on a boat. No writing.
Middle left: Ashan, wiry adult Central Asian caravan guide in a sand colored head wrap and ochre coat holding a small bamboo whistle on a cord, a distant camel in windy amber dunes. Middle center: fully clothed little Central Asian girl with dark braids and a brick red wool coat holding a weathered hand drum close, a confident grin against a sunlit desert market. Middle right: closeup still life of a single tiny bamboo whistle tied with red cord and a small wood tally branded with a simple angular caravan emblem resting inside the broken hide of a round frame drum, warm sand, no letters.
Bottom left: Asha, older Black Swahili woman navigator in a deep indigo wrapped headscarf and modest long-sleeved cinnamon robe, bright discerning eyes, lateen sail and teal sea behind, looking right. Bottom center: her young adult Black East African male apprentice, short tight curls, offwhite linen tunic, alert and anxious, leaning toward the left from a boat, turquoise water and shore behind. Bottom right: luminous underwater closeup with tall olive green ribbons of seagrass bending in the current on the LEFT contrasting with a rigid pale branching coral head jutting up from the sandy bottom on the RIGHT, rippled sun caustics in clear shallow turquoise water.
