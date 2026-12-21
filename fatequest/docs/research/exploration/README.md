# 远行之书 · 取材库与双语试读

[原清单](../EXPLORATION_SOURCES.md) · [来源](sources.psv) · [外部篇章](remote.psv) · [证据](evidence.psv) · [三港时间线](timelines.psv) · [卡片](cards.psv) · [分层判断](judgments.psv) · [中文](zh.psv) · [English](en.psv)

[P1 五港时间线与瓷货调查](P1_PORT_TIMELINES.md)整理了史料出处、年代争议、虚构边界和游戏内查证方式。

## 从哪里读

在 `fatequest/` 运行。默认离线构建，Python 3.9 以上，使用标准库。生成文件放在 Git 忽略的 `build/exploration/`。本目录的 `reader.html` 是模板。

```sh
python3 tools/lore/exploration.py
node tests/test_exploration_research.cjs
open build/exploration/index.html
```

试读页的“史料检索”可按编号、作者、地名、行号或判读关键字组合筛选。逐段检索查的是研究摘要，原文由卷号、起讫行和链接回看。英文切换适用于可玩稿，编辑笔记用中文。浏览器允许本地存储时自动保存到 `fatequest.research.1`，更换浏览器或文件位置可能读不到旧记录。“重试本卡”只清掉当前卡的读法。

产物包括 `exploration.sqlite`、`index.html`、`cards.json`、`dossier.tsv`（每行一条卡与来源的关联）、`evidence.tsv`、`unlinked.tsv`、`anthology.tsv`、`yingya.tsv` 和 `manifest.json`。最后一项保存输入、输出 SHA-256 和审阅范围。源表以竖线分列，保留首行列序。修改篇章后重建，文件哈希、行号或事件对应错误会中止构建。

## 范围与读法

- 32 份来源，60 条选段或条目摘记，14 张原创双语卡，67 条取材关联。每条证据保留原记、转述或旁证类型和限制。卡片按 `id` 合并两种语言与判断表。角色、线索为研究原型新编号。事件来自当前项目，作为已有交接点，正式游戏需尊重原有前置条件和分支。试读不触发游戏事件、领取奖励或修改线路。
- 五卷 16,664 块逐段回算哈希，3,148 段候选正文与 656 组核读逐条比对。另收 899 条章节、地点、故事反查与 21 条人工补定位说明。卷 04 的 212 节按章首定位，前两部分用删去脚注号与方括号补字后的开头匹配，另有五个短句或重复起句手工定位。第三部分 43 篇按题署分作者，题年可能是事件年。第 34 篇归编年史传统。章作者不等同于文内说话人，例如 3210 行为欧麦里篇内的另一位消息人。
- 旧事件命中 438 段、补编命中 237 段。两列都空的 2,473 段逐条保留。前后段按同卷候选正文取，另列同判读组命中、文案相似处和新卡证据范围交集。相似检索先按中文三字片段筛选，再取连续重合字串，至多列五个候选。只提示人名、地名和场景复查，可能误报、漏报。同组判断不能替代逐句阅读，出现新卡编号也不改旧命中。文案键在 `existing_text` 查中英文。
- 第 07 份中文是张升改本。18 个篇题按原行号与现有地点、英文章节编号对齐，保留 29 个问号待校。无由补字的地方不猜填。中文、英文、马欢网页录文不能按相同段序互换。
- 日期按清单查阅日 2026-12-21 记录。`year` 是原型背景年，`observed` 是观察或所涉时期，`written` 是成书或编纂信息。`visible` 是原作材料可作时代参考的保守下界，空值只供编辑。它不证明书已传到现场。所有卡的玩家正文只呈现当场行动，后出材料放在编辑栏。三港分别记下原纪年、公元对照、消息传递与缺口，未用游戏天数补足史料。
- 外部六份文本按取回的 HTML 或 TXT 源文件从 1 数行，含空行及标签，保留 123 个章节或结构标题和 12 个选段的哈希。篇章包含目录、自序和部分选本，不能当作 123 段亲历。哈希按解码后行间 LF、末行不加换行计算。其余来源按书目、页码、馆藏编号或网页小节定位，未存整书。带现代译注的本地材料、网页、目录或图片均未取得新的发行许可。卷 04、05 限既有判读与定位。没有导入图像或音乐。

## 关键复核

| 事件 | 可回查的证据与取舍 |
|---|---|
| 通译与礼物 | [鲁布鲁克](https://depts.washington.edu/silkroad/texts/rubruck.html#resume_travels)自辩身份、向导期待礼物与接待者接受解释分开读。译者疲倦出自另一场合。进献误会是创作。 |
| 刺桐货物 | 02 行 13071–13083、13103–13108 与注 5、卷末增补分开。地名音近、器数和制法有异说。地方窑址能支持制作，不给一篓货强定产地。 |
| 家书与转运 | [PGP 5270](https://geniza.princeton.edu/en/documents/5270/) 推定 1176 年，[PGP 22552](https://geniza.princeton.edu/en/documents/22552/) 未定年，不能拼信。[Varisco 第 19 页](https://www.persee.fr/doc/remmm_0997-1327_1993_num_67_1_1584)补同时期港务背景。卷 02 第 24136–24144 行与第 24169–24179 行异文分开读。 |
| 撒马尔罕 | [克拉维约选段](https://civilizationsincontact.org/1_cities/samarkand/clavsamarkand.html#merchandise)的迁入织工、当地生产、进口商品分开。[遗产说明](https://whc.unesco.org/en/list/603/)只能旁证城市时代，缺该织工的自述。 |
| 古里 | [马欢自序](https://toyoshi.lit.nagoya-u.ac.jp/maruha/siryo/yingyashenglan1.html)写 1413 年受命，1416 年署序。[古里篇](https://toyoshi.lit.nagoya-u.ac.jp/maruha/siryo/yingyashenglan2.html)和[巩珍](https://zh.wikisource.org/wiki/西洋番國志#古里國)叙事近似，不能算两次独立目击。巩珍随末航，1434 年署序。[费信](https://www.gutenberg.org/cache/epub/24143/pg24143.txt)自记 1409–1433 年间多次出行，古里章未标单次航程。研究标 1433，另存[正统元年序](https://zh.wikisource.org/wiki/星槎勝覽/星槎勝覽序)的 1436 年，取后者作下界。 |

## 可复查的查询

```sh
sqlite3 -header -column build/exploration/exploration.sqlite <<'SQL'
SELECT card,source,first,last,voice,finding,caveat FROM dossier WHERE card='transfer';
SELECT file,first,previous,following,draft_cards,similar_text FROM review WHERE topic='六城之说';
SELECT section_author,period,topic FROM catalogue WHERE file='04' AND first=3210;
SELECT source,year,visible,period_possible FROM dated_sources WHERE card='bargain';
SELECT city,record,transmission,connection FROM timelines;
SQL
```

联网复核可运行 `python3 tools/lore/exploration_sources.py`。需要 curl，下载到本地构建缓存，不覆盖已核的源表。网页变化时运行 `python3 tools/lore/exploration_sources.py --cached --candidate`，再用 `diff -u docs/research/exploration/remote.psv build/exploration/remote.psv` 查看差异。核对源网页结构、首末行、摘记及篇题后再更新。离线重建不下载原书。

## 复核记录

2026-12-21 · Codex 按[文本生产规范](../../library_audit/STYLE_BIBLE_2026-10-20.md#文本-prompt)及[对白要求](../../TEXT_REQUIREMENTS.md)整理选段和双语原创试稿。状态测试覆盖两种取证顺序、提前到达、序列化读回、重复操作、改判、署名及延时。Chrome 本地文件检查覆盖快船以外的福州支线、刷新、补查、切换语言、画像保密、来源检索和窄屏横向溢出。三项机制的真人理解度、史实审校、译审与权利签署未验收。

真人复述时按卡号记录语言、存档时点、先后动作、原话、误认的证据和复测结果。逐卡问题在判断表的 test 列。绕路后能否回到原约定、改判有没有新依据、回访时能否认出先前署名的影响，需要分别观察。
