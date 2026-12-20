# 远行插图与声音

## 画面出场顺序

[插图绑定](../game/map/map_art.gd)只按事件编号取方形区域。无图时保留文字和城景。三个线索格各有独立的显示时机。

| 线路 | 人物 | 物件出现时机 |
|---|---|---|
| east6 | 阿萝、水手 | 桐庐画完后，刺桐 3a 才能对照两幅画 |
| inner6 | 阿山、女孩 | 甘州从鼓里取出木片之后，亦集乃 4a 展示竹哨与花押 |
| coast8 | 阿莎、学徒 | 学徒在基尔瓦辨明珊瑚后，索法拉 5aa、5ab 才能对比海草与珊瑚 |

## 结局插图与配乐

[结局图集](../assets/art/voyage-endings.png)使用内置 imagegen 参考已有的九格人物图生成。按四列三行切分，绘制的是游戏中的虚构场景。仅在选择落定的第五幕结果页与对应的已完成手记里显示。[每格情节](VOYAGE_TRIO.md)按下表从左到右排列。

| 主题曲 | 时长 | 主要动机 | 结局图与乐句顺序 |
|---|---|---|---|
| [水上的九句话](../assets/audio/voyage/scores/east6.wav) | 48.00 秒 | 拨弦起句，空一拍让远处的高音接唱 | 5ac 烤蔗、5ad 窗台、5bc 栈桥、5bd 缆结 |
| [沙里喊你的人](../assets/audio/voyage/scores/inner6.wav) | 52.48 秒 | 竹哨下行，低鼓伴随点人，末尾留出等待 | 5ac 举槌、5ad 咳声、5bc 透光、5bd 鞋路 |
| [潮水里的脚印](../assets/audio/voyage/scores/coast8.wav) | 40.96 秒 | 木质击音和错开的低鼓模拟两人交替掌舵 | 5aa 补网、5ab 归途、5ba 改图、5bb 新沙洲 |

运行 `python3 tools/audio/compose_voyage_scores.py` 可从[乐谱与合成代码](../tools/audio/compose_voyage_scores.py)重建 15 个立体声 WAV。需 NumPy。三首主题各 16 小节，衰减尾音绕回第一小节。每支尾奏只响一次，4.16 至 5.33 秒。[播放器](../game/audio/voyage_score.gd)接入 Music 总线，打开故事时暂停地区音乐，结果页沿用当前主题并在结尾乐句期间减弱 10 dB。关闭弹窗后，若南市仍在演奏则维持地区音乐暂停。短音效走 SFX 总线。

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

### 结局图集生成提示

Use this image as a style and character reference. Make a NEW landscape game sprite sheet, aspect 4:3, FOUR columns by THREE rows of exactly 12 equally-sized square full-bleed painted storybook scenes edge to edge. Precise hard cuts at x=25%,50%,75% and y=33.33%,66.67%. No text, no numbers, no lines, no gutters, no frames. ALL twelve panels each an independent richly detailed miniature telling a distinct ending, fresh staging and varied closeups. Keep focal subjects centered, room around edges for trimming. Same textured gouache, ink, parchment and realistic faces as reference. 13th century.
Top row, Cham fishing village, warm reds and sunset river blues. Left to right:
1 Older Southeast Asian mother in dark brown sharing roasted sugarcane in three pieces with her kneeling adult son (red headcloth), tender reunion by a fire.
2 A woman at a wooden window warmly welcoming young woman Luo wearing teal jacket and gold drop earring up from a river boat, an unfolded joined paper sketch of two houses pinned at the window.
3 The male sailor with red headcloth leans down over a wooden pier to see his older mother mending a fishing net under the pier, sun glinting on water.
4 A close still life of a thick hemp stern rope securely tied in a knot to a dock post with a woven basket beside it, red headcloth draped on the basket, distant sail.
Middle row, Mongolian caravan camp, amber sand with blue sky, left to right:
1 Triumphant little girl with black braids, brick red coat, beating her hand drum and singing outdoors in front of a smiling crowd.
2 Caravan guide Ashan tan turban and ochre coat laughs alongside a coughing grinning teenage boy in blue, a small bamboo whistle on a camel bridle.
3 Two siblings in tent, braided girl in red and her teenage brother in blue, holding up thin translucent paper to light, only a faint ink sketch of a tree and city gate on the paper.
4 Still life close-up of tiny worn pairs of leather shoes lined up in a path across the dusty ground leading toward a glowing yurt doorway at dusk.
Bottom row, Swahili coast, lush turquoise and warm umber. Left to right:
1 Young adult Black apprentice in cream shirt leaning off a wooden boat to ask an older Black fisherman mending nets on shore for directions, muddy river and palms.
2 Two parallel trails of human barefoot footprints in wet golden sand heading away toward a wooden dhow, foamy sea at dusk, no people.
3 Black woman navigator Asha with indigo head wrap and rust robe bends over paper chart at a wooden table, drawing a new curve with quill.
4 Overhead still life of hand drawn antique ink sailing chart with sinuous estuary and tiny sandbar in center, two different simple marks at foot of chart, cowrie and a few coins on deck, sea behind.
Ensure exactly four columns per row of three rows. Bright sun, striking depth. No typography.
