# 远行之书 · The Book of Far Roads · v4.1.0 二十位旅人

[下载 Windows 与 macOS 体验版](https://github.com/Zerong-Sun/atlas/releases/tag/v4.1.0) · [更新说明与存档兼容性](docs/RELEASE_NOTES_v4.1.0.md) · [旅途玩法](docs/V4_JOURNEY_PROGRESS.md)

开发版已合入[61 处城镇与驿站探索](docs/61_CITY_DEEPENING_MATRIX.md)。每处可直接结束，也可继续一轮对话，购买货物时按当前价格与货舱余量结算。

## 游戏定位

**正式历史定位**　13至15世纪的亚非欧世界（1253—1453）

**英文**　Afro-Eurasia, 1253–1453

**游戏时代名称**　大旅行时代 · The Age of Great Journeys

### 游戏简介

《远行之书》是一款以13至15世纪亚非欧世界为背景的开放世界旅行叙事 RPG。

从江南的运河到撒马尔罕的集市，从波斯湾的商港到东非的珊瑚海岸，沿着商队、使节、朝圣者与水手走过的道路，探索不同的文明，结识陌生的人，书写属于自己的旅行史。

### 历史与叙事

**整个游戏在历史观上可以采用全球史的视角，在叙事上采用旅行者的视角，在时间上尊重各个文明自身的历史分期。**

1253—1453 这两百年是游戏的历史取材范围。“大旅行时代”是本作的文学称呼。各地有自己的历史时间线、纪年方式、政治变化和文化记忆。一地发生的大事，传到远方需要时间，对不同地方的人也有不同的意义。

### 游戏开场白

> **公元1253年至1453年。**
>
> 草原上的驿马日夜兼程，印度洋上的船只等待季风。
>
> 泉州的商人听说过遥远的非洲，开罗的学者读过来自东方的书，撒马尔罕的集市上回荡着十几种语言。
>
> 有人为黄金远行，有人为信仰远行，有人奉命出使，有人只想看看故乡之外的世界。
>
> 这是一个风帆与驼铃的时代。
>
> 而你的故事，即将开始。

[设计总纲](docs/GDD.md) · [四阶段执行计划](docs/EXPLORATION_PLAN.md) · [远行交接与补写](docs/VOYAGE_HANDOFFS.md) · [史料与玩法参考](docs/research/EXPLORATION_SOURCES.md)

**[V4.1 · 二十位旅人](docs/TRAVELLERS.md)**　完成首期任一人的五城故事后，可从书案选择其余 16 人。第二、三城的职业行动会改变下一城的对话和结尾的个人后记。打开笔记本可按实际选择回顾旅程。

**[V4.0 · 探索 P1](docs/V4_P1_ACCEPTANCE.md)**　进城选「调查」。在杭州和阿萝学船歌，在刺桐叠图或分辨三船的应声。也可独自查一篓瓷碗、替陈满捎信，或在 36 条远行收尾后查证、回访。出城时展开「其他安排」可按日做工、随队理货或等候。

**[V4.0 · 探索 P0](docs/V4_P0_ACCEPTANCE.md)**　城内打开笔记本，按日期、地点或标题查阅故事、线索和选择。新故事自动记录，想改道时再切换追踪。线路不明可问路，偏航后会重新计算返程。

以下为当前 Godot 开发版说明。开场白为文案定稿，运行时接入另行验证。计划上架 Steam 与 App Store。

> **本目录是 Godot 版——现行且唯一在维护的实现。** 初代网页版（静态 HTML/JS/PWA）
> 已归档在 [`archive/web-version/`](archive/web-version/)，所有旧分支版本与恢复方式见
> [`archive/README.md`](archive/README.md)；它们冻结留档、不进 CI。

---

## 技术栈

- **Godot 4.7.1**，纯 GDScript，无 C#
- **四层架构**：`content/`（数据）→ `core/`（内核）→ `game/`（表现）→ 平台
- 内核铁律：不 `extends Node`、不用 `randi/randf/randomize`、不读 `Time.get_*`，
  世界状态只由 `EffectExecutor` 写。这几条由 CI 门禁 G9/G11 强制，不靠自觉。

## 运行

**本机 macOS**：Godot 已安装到 `/Applications/Godot.app`；双击
[`Play FateQuest.command`](<Play FateQuest.command>) 可运行游戏。
若本机音频设备初始化卡住，可双击无声备用入口
[`Play FateQuest (Silent).command`](<Play FateQuest (Silent).command>)。
2026-10-20 的问题清单、目标体验、首批修复与试玩路径见
[`docs/PLAYABILITY_REBUILD_2026-10-20.md`](docs/PLAYABILITY_REBUILD_2026-10-20.md)。
随后完成的界面、交互动效与人物图整改见
[`docs/UI_POLISH_2026-10-20.md`](docs/UI_POLISH_2026-10-20.md)。
六个方面的复核、追加修复与验证证据见
[`docs/SIX_DIMENSION_REVIEW_2026-10-20.md`](docs/SIX_DIMENSION_REVIEW_2026-10-20.md)。

资料库库存、缺失/占位、确定需改写及未审阅项目见
[资料库整改总表](docs/library_audit/README.md)。当前素材接线与译文检查存在已记录缺口，机器门禁通过不代表全库质量审阅通过。

**编辑器**：用 Godot 4.7.1 打开本目录（存在 `project.godot`），F5 运行。

### 从杭州出发 · 1292

完成[首期任一旅人的五城故事](docs/FIRST_FOUR.md)后，回到书案点「选择出发地」，再点「杭州出发」，选一份空存档，以行路绘图者启程。手动保存和自动保存都记在这一档。进城后直接选「远行 · 阿萝教唱船歌」，在行囊查下一站。也可打开「行在手记」，点篇名或金色菱形追查本地线索。详见[三条支线与存档说明](docs/KINSAY_WALK.md)。

[P2 系统与试玩包验收](docs/P2_ACCEPTANCE.md)记录职业心愿、短工、存档升级和发布准备。

[P1 验收与复跑](docs/VOYAGE_P1.md)覆盖全部 36 条远行。[144 个结局对照表](docs/STORY_ROUTES.md)含剧透。[三条样板](docs/VOYAGE_TRIO.md)记录最初的人物与分支设计。[当前制作清单](docs/STORY_PRODUCTION.md)汇总双语文本、音乐、美术与试玩需求。默认采用二维画面，杭州和刺桐可[开启 3D 原型](docs/KINSAY_WALK.md#可选的-3d-原型)。

**无头测试**（不需要图形界面）：

```bash
node tools/test/run_isolated_godot.mjs tests/run_tests.gd       # 独立 user://，26 个内核测试模块
node tools/test/run_smokes_isolated.mjs                         # 每个冒烟测试独立 user://
node tools/test/run_isolated_godot.mjs tests/benchmark_systems.gd  # 系统性能门禁
node tools/test/run_isolated_godot.mjs tests/benchmark_map.gd      # 地图 CPU 帧耗门禁
node tools/test/run_isolated_godot.mjs --gui tests/benchmark_map_fps.gd  # 窗口 GPU 帧耗
node tools/validate/verify_pck.mjs build/audit/FateQuest.pck   # PCK 导出结构门禁
node tools/validate/validate.mjs                         # 内容门禁
node tools/lore/story.mjs check                          # 译文时效
node tests/test_story_copy.mjs                          # 双语稿与沿海故事指路
node tools/test/run_isolated_godot.mjs tests/test_voyages.gd   # 144 条分支与读档
node tools/test/run_isolated_godot.mjs tests/smoke_voyage_finales.gd  # 48 场中英文末幕与行囊
```

## 结构

```text
fatequest/
├── project.godot            # Godot 工程入口
├── content/                 # 唯一数据真相源
│   ├── tables/              #   玩法与占法支持表：cities/routes/events/goods/
│   │                        #   retainers/divinations/lessons/transports 等
│   ├── i18n/                #   编译产物 en.json / zh.json（勿手改，见 story/）
│   ├── story/<unit>/<lang>.md  # 叙事文本的 authoring 源，带 stamps 时效戳
│   └── world/               #   地图投影与山脉（从 worldmap/ 同步而来）
├── core/                    # 内核：零 Node 依赖，可 headless 全跑
│   ├── rng/                 #   确定性 RNG（对拍 Atlas seed.ts 逐位一致）
│   ├── world/ time/ econ/   #   世界状态 · 儒略日历法 · 市场经济
│   ├── narrative/           #   effect 执行器 · 条件求值器 · 事件机 · 结局判定
│   ├── divination/          #   开放式占法注册表 + 引擎（加一法只动 6 处）
│   ├── retainer/ save/      #   随从花名册 · 快照存档 + 单向迁移链
│   └── i18n/                #   回退链 zh → en → key
├── game/                    # 表现层：地图、城市、市集、图鉴、同行、结局界面
├── tools/                   # Node/Python 管线：建表、语料匹配、译文编译、门禁
├── tests/                   # 26 内核模块 + 56 界面 smoke + 审计／基准
├── export_presets.cfg       # Linux / macOS / Windows 桌面导出
├── assets/                  # 共享素材（art/books/data/audio/ephemeris）
├── worldmap/                # 地图源数据（.gdignore，同步进 content/world/）
├── docs/                    # 见下
└── archive/                 # 旧版本索引 + 初代网页版快照
```

## 文档地图

| 文档 | 讲什么 |
|---|---|
| [`docs/STATUS.md`](docs/STATUS.md) | **现在到哪一步**——唯一权威现状页 |
| [`docs/RELEASE_CANDIDATE.md`](docs/RELEASE_CANDIDATE.md) | **R1 发布候选签署清单**（自动门禁全绿；人工项待签） |
| [`docs/R1_READTHROUGH.md`](docs/R1_READTHROUGH.md) | 全分支人工通读可勾选清单（中英各一遍） |
| [`docs/PLAYTEST_README.md`](docs/PLAYTEST_README.md) · [`PLAYTEST_FEEDBACK.md`](docs/PLAYTEST_FEEDBACK.md) | 外部试玩交接包：运行/构建说明 + 反馈表单 |
| [`docs/AI_USAGE.md`](docs/AI_USAGE.md) | 生成式工具记录：工具/用途/对话归档/人工审阅链/签署区 |
| [`docs/REQUIREMENTS_INDEX.md`](docs/REQUIREMENTS_INDEX.md) | 需求、验收与交付索引；区分当前文档和历史记录 |
| [`docs/12_CITY_CLOSURE_MATRIX.md`](docs/12_CITY_CLOSURE_MATRIX.md) | 十二主城选择、后果链和即时反馈接线矩阵 |
| [`docs/PLAN.md`](docs/PLAN.md) | 下一步具体怎么做、做到什么算完、怎么验 |
| [`docs/FATEQUEST_ENGINE_REQUIREMENTS.md`](docs/FATEQUEST_ENGINE_REQUIREMENTS.md) | **引擎、数据、七系统、文本、美术、排期、风险与发布验收总需求** |
| [`docs/FATEQUEST_ENGINE_AUDIT_2026-07-31.md`](docs/FATEQUEST_ENGINE_AUDIT_2026-07-31.md) | 本轮剧情接线、文本、资源与测试结果 |
| [`docs/ROADMAP.md`](docs/ROADMAP.md) | 探索阶段顺序与历史交付记录 |
| [`docs/GDD.md`](docs/GDD.md) | 游戏设计文档 |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) · [`CODE_PLAN.md`](docs/CODE_PLAN.md) · [`DATA_MODEL.md`](docs/DATA_MODEL.md) | 架构 · 内核规格 · 数据模型 |
| [`docs/archive/AUDIT_2026-07.md`](docs/archive/AUDIT_2026-07.md) | 六方面验证报告与修复清单 |
| [`docs/archive/PLAN-2026-07-T1-T6.md`](docs/archive/PLAN-2026-07-T1-T6.md) · [`archive/ATLAS_PORT.md`](docs/archive/ATLAS_PORT.md) | T1–T6 执行记录 + Atlas 移植对照 |
| [`docs/LORE_PIPELINE.md`](docs/LORE_PIPELINE.md) · [`L10N_PLAN.md`](docs/L10N_PLAN.md) | 语料接入 · 多语言 |
| [`docs/ASSETS_REQUIREMENTS.md`](docs/ASSETS_REQUIREMENTS.md) | **素材总索引**（美术+音频+文本） |
| [`docs/ART_REQUIREMENTS.md`](docs/ART_REQUIREMENTS.md) · [`assets/art/ART_TODO.md`](assets/art/ART_TODO.md) | 美术需求与缺口 |
| [`docs/TEXT_REQUIREMENTS.md`](docs/TEXT_REQUIREMENTS.md) · [`VOYAGE_HANDOFFS.md`](docs/VOYAGE_HANDOFFS.md) | 文本库存、剧情交接与下一轮补写 |
| [`docs/AUDIO_PLAN.md`](docs/AUDIO_PLAN.md) · [`assets/audio/MANIFEST.md`](assets/audio/MANIFEST.md) | 配乐规划与清单 |
| [`archive/README.md`](archive/README.md) | 旧分支版本、最终提交与恢复方式 |

## 现状一览

[小游戏库与制作准则](docs/MINIGAMES.md)现收录 **32 项、19 类机制**。24 项研习共 57 小关。8 项城市游戏包括三港骨骰、杭州搬仓、可失合儿追驼、大不里士竞价、刺桐应歌、马尔代夫引航、撒马尔罕转砖与于阗称玉。

旅行、探索、交易、同行及存档已有可运行流程；剧情、美术和拆书仍有待办。
155 个旅行地点 · 301 条路线 · 1,796 条静态事件 · 12 种旅记尾声。
[首期四位旅人](docs/FIRST_FOUR.md)可直接启程。完成任一人的五城故事后，可选[另外十六位旅人](docs/TRAVELLERS.md)或指定出发地。每位旅人都有五城故事、职业行动和个人后记。见[欧洲、印度洋、东非与北非试玩记录](docs/playtest/coasts/README.md)。
联网地图测试需要图形模式；故意损坏存档的测试需要区分预期错误诊断。
本轮实测范围和结果详见六维验收记录，不沿用历史版本的“全部全绿”结论。更多状态见
[`docs/STATUS.md`](docs/STATUS.md)。本轮剧情更新与实际运行结果见
[`docs/QA_REPAIR_2026-10-31.md`](docs/QA_REPAIR_2026-10-31.md)。

## 红线

仅供娱乐与文明探索，不构成任何现实建议。宗教意象遵循 GDD 红线：不拟人化神明、
圣所场景保持敬畏、不合成可辨识语义的礼拜声响。史料中的时代性宗教贬语一律改写
而非引用——由门禁 G24 强制。

研习馆保留同批风格的生成插画，覆盖全部 48 个器具与符号、9 位导师、6 张背景及桌布与花框。见[替换与验收清单](docs/LESSON_ART_REPLACEMENT_CHECKLIST.md)和[场景与人物实现记录](docs/LESSON_PRESENTATION_2026-10-25.md)。

### 古里港步行

到达古里后从城内页选择「漫步古里港」。[剧情点、操作与独立试玩说明](docs/MELIBAR.md)。
