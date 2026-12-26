# 第三城画面调查与回归记录

[需求和审阅总表](../STORY_REVIEW.md) · [中英文稿](../../content/story/third-stops/) · [场景底图](../../assets/scene-work/third-stops.png) · [透明物件](../../assets/scene-work/third-items.png) · [操作](../../game/ui/evidence_plate.gd) · [规则](../../core/narrative/scene_work.gd) · [窗口测试](../../tests/smoke_evidence_plate.gd)

### 从哪儿进去

选择首发任一旅人，办完第一、二城的远行，进入第三城的对应故事。在宽窗口里看左侧画面，窄窗口向下滚动。按住沿画面查两处或把物件移到另一处，分开点也可以。键盘用 Tab 聚焦画面，左右键查看。完成后再查看原处能重读细节。旁白和正式选择保留，1、2 键仍提交原剧情。第四城只有实际查过两处才额外回应。

| 首城所选 | 第三城 | 查证 | 第四城 |
|---|---|---|---|
| 瓜州报信 / 追船 | 苏州 | 送货簿与回执 / 墨纸与家谱 | 常州 |
| 威尼斯夹信 / 系绳 | 热那亚 | 木扣与丝线 / 玻璃珠与薄绸 | 比萨 |
| 果阿拓纸 / 刻痕 | 芒格洛尔 | 两根纸指的水迹 / 钉碗与铺位 | 坎努尔 |
| 马林迪船头 / 舵边 | 桑给巴尔 | 海草与绿影 / 茶碗与航图 | 基尔瓦 |

### 美术交接

这批采用二维分层。底图为 4 列 2 行，按上表顺序排列。上排保留完整场景供放大，下排从原画中提取并重绘物件，再补画遮挡处。物件图集为 2 列 2 行，依次是墨纸、玻璃珠、钉碗、倒扣的茶碗。透明边沿开启 mipmap，接触阴影随提起与放下变化。原图裁掉的碗沿由生成模型补全。物件是相同画风的重绘件，不能当作逐像素原图裁切。未改造杭州或刺桐的三维场景。

位置、宽度、初始可拖物件和查完落点分别由 `POINTS`、`WIDTHS`、`MOVABLE`、`REST` 控制。茶圈按杯子原位画在航线上，查完移开的杯子不再遮线。调整构图后，同时看松手前后和另一种字号的截图。改图时保留两组分支各自的道具，勿把原珠画回拿炭画的路线。

### 复测

Godot 4.7.1，使用独立 user 目录。窗口脚本取真实角色，脚本推进前两幕并设置目的城市，检查第三幕鼠标和键盘操作、部分观察读档、结果页、第四幕回应。覆盖八条分支各中英文一次，额外查看大字、高对比、窄版和减弱动态。测试不模拟所有航程与季节。原有行程与分支规则用独立回放检查。

- 1,918 个事件、3,567 个选项、552 次入队操作，结构和剧情回归通过。
- 36 条远行、144 个公共收束和 20 位旅人的 320 种走法通过。个人路线校验包括两种语言、120 段后记。
- 61 组城镇后续共 183 项检查通过。四条首城操作、68 条街巷路径、128 条交会路径和笔记回归通过。
- 内容门禁通过。保留的五条提示涉及两个兼容事件、两条覆盖率统计和草原路遇比例。内核套件报告 SUITE: PASS，包含主动验证无效存档和非法条件的负例。
- 离线页用本地 Chrome 检查中英切换、个人分支、交会故事、画面调查、条件回应、全文查询及继续显示。CSV 检查各行列数及总数。

在 fatequest 目录执行以下命令可复现。脚本将截图写到 /tmp/fq-work-detail-*、/tmp/fq-work-move-* 与 /tmp/fq-work-found-*。仅窗口模式保存截图。

```sh
python3 tools/lore/continuity.py --reader build/story-reader.html --inventory build/story-inventory.csv --csv build/story-paths.csv --people build/story-people.csv
python3 tools/lore/campaign.py --check
node tools/lore/story.mjs check
node tools/validate/validate.mjs
node tools/test/run_isolated_godot.mjs --gui tests/smoke_evidence_plate.gd
for test in run_tests test_first_four test_voyages test_notebook test_story_continuity smoke_town_station_followups smoke_scene_work test_story_visit test_story_links; do
  node tools/test/run_isolated_godot.mjs tests/$test.gd || exit 1
done
```

### 生成提示词存档

使用内置 imagegen。第二、三条均以上述第一条生成的完整场景图为输入，分别制作透明物件和清理后的背景。以下是原始提示词。

#### 场景原画

```text
A SINGLE game asset, wide landscape sprite atlas 2:1 aspect ratio, 4 columns by 2 rows of EIGHT EQUAL SQUARE ILLUSTRATIONS. Every cell full bleed. Hard cuts EXACTLY at 25%,50%,75% horizontally and 50% vertically. No frames, margins, dividers, lettering or UI. Each square is a different playable close-up still life in a richly illustrated medieval journey adventure, painted in luminous mineral gouache with fine dark ink outlines and beautifully crafted textures, dramatic slanting sunlight, clear forms and strong separation of key interactive objects. 14th century. No people. Fill each cell with two focal objects far enough apart for a player to select either.
TOP ROW, left to right:
1. Suzhou silk shop, overhead wooden desk. Left open tan accounting book with narrow vertical columns of tiny brush marks. Right a separate folded ivory delivery slip with a square vermilion stamp, on teal brocade.
2. Genoa tailor's workbench. Close-up of one LARGE smooth oval carved wooden toggle button with a hole on left and fraying white silk thread through it trailing off to right over crimson cloth. No blue bead.
3. Indian ship hold, damp planked floor with two dark seams running vertically. An ivory paper sheet on the boards with a large worn faded RED handprint fingers pointing upwards. One water drop near leftmost fingertip.
4. East African coast, view down into turquoise water off a wooden boat. Green loose long ribbons of seagrass on left, submerged rounded dark green reef under glints of water on right.
BOTTOM ROW left to right:
1. Suzhou wooden threshold, a single loose worn ivory paper with a large black ink blot to left, a closed dark indigo stitched Chinese family book with a blank ivory title strip to right.
2. Genoa tailor table, a single gleaming cobalt blue flat glass bead attached to an old ochre wool coat cuff left, delicate gauzy ivory silk on the right. Needle and thread.
3. Inside old Indian sailing cargo vessel. Wide close view, brown bowl of broken rusty nails in foreground left, a sleeping berth occupied by coils of thick old rope in sunlit background right.
4. Zanzibar port, close overhead view of old parchment mariner's coastal chart on a table. Small ink drawings of two palm trees and ivory house beside the coast on the left. A small upside down blue ceramic teacup on the right sitting on a straight red route line. No readable text anywhere.
```

#### 透明物件

```text
Extract the four objects from the lower row of this game atlas for a separate layer. Deliver ONE TRANSPARENT square PNG sprite sheet 2 columns x 2 rows with four isolated, complete objects, same perspective, angle, lighting, textures and rich gouache finish as the exact reference. Each fully inside its own quadrant, centered and as large as possible, padding 8%, no overlap. Top left: only the loose worn cream sheet with black ink splatter from bottom left, matching tilt, torn deckle edges. Top right: only the round flattened shiny cobalt glass bead with central hole from lower second scene, no thread or needle. Lower left: the whole brown wooden bowl full of broken rusty iron nails from lower third scene, reconstruct cropped portion so entire bowl is visible. Lower right: inverted blue and white floral porcelain teacup from lower right scene, upside down, foot ring upward. Transparent negative space, no backgrounds, no shadows cast onto ground, no outline, no labels, no other items.
```

#### 补画底图

```text
Edit this texture atlas in place for use as the clean background layer of a game. Preserve the exact 2:1 aspect, 4 columns x 2 rows of equal squares and their exact hard cuts. Entire upper row unchanged. Remove just FOUR items in the LOWER row, fill their old footprints seamlessly. Lower left square: remove ONLY the loose ivory paper with the black inkblot to reveal uninterrupted wood grain and light. Keep closed dark blue book on right. Lower second square: remove cobalt button and attached short thread, retain ochre coat cuff in same place, needle below and silk on right. Lower third square: remove entire bowl of rusty nails and its shadow, show bare wooden bench in foreground. KEEP the berth with coiled rope on right. Lower right square: remove upside down porcelain cup and its shadow only, extend red nautical route underneath it. Keep two palm trees and house, coastline. No new objects no text no borders, same rich gouache lighting. Exact cell boundaries at 25, 50 and 75 percent horizontal and 50 percent vertical.
```
