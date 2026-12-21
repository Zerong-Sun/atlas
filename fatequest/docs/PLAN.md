# 执行计划 · PLAN

## 2026-12-21 · 大旅行时代

[V4.0 第一阶段](V4_P0_ACCEPTANCE.md)已实现。追踪、已知路线、偏航恢复、终幕接续和自动笔记本已通过回归。下一轮按[探索计划](EXPLORATION_PLAN.md)先做杭州至占城的五城样板，再接入职业与经营解法，最后按[交接表](VOYAGE_HANDOFFS.md)扩写人物动机。取材可从[史料库](research/exploration/README.md)开始。

## 既有交付基线

**2026-12-20 · 二维剧情主线**　155 个地点、301 条路线、1,796 个静态事件，36 条五城故事。见[当前制作清单](STORY_PRODUCTION.md)、[逐线改稿表](STORY_ROUTES.md)和[地点素材表](STORY_CITY_ASSETS.md)。以下为过往批次的规格和记录，数量与优先级以新清单为准。


## 历史计划 · 2026-10-20

[资料库整改总表](library_audit/README.md)列出LIB-01–20、证据及验收出口。资料核对已完成，素材生产和人工验收仍未完成。

1. 先处理LIB-01–04：易经编号、译文检查器漏检、版本绑定审阅记录、底本使用依据。
2. 再做确定问题：96条效果反馈的人工签署、平托机译/OCR、34易经占位、多人人像和未拆场景；继续保持现有错配人像隔离。
3. 按实际路线推进城市短简介、市集风物与精读卡，同时完成音乐场景接入、循环及调度复核。
4. 最后逐项听审、双语通读、图像/史实签署和真实场景回归。缺文件与无绑定角色不可重复计预算。

每项关闭须关联产物版本和验收证据。既有玩法整改继续见[可玩性清单](PLAYABILITY_REBUILD_2026-10-20.md)，本次资料审计不取代该清单。

## 历史计划与交付快照（八月）

以下旧数量、“全部闭环”及接线勾选保留为历史记录，不再作为当前完成率或当前优先级。

**2026-08-09 · Steam EA 阶段。** 既有 P0–P7 玩法与 T1–T6 密度任务已闭环
（旧稿存 `docs/archive/PLAN-2026-07-T1-T6.md`）。新七系统的引擎与发布安全加固已经完成，
下一步转入 **优化与实机验证 → 正式文本/美术替换 → 人工发布验收**。

**分工**：`STATUS.md` 讲「现在在哪」，`ROADMAP.md` 讲「阶段顺序」，本文讲
「下一步具体怎么做、做到什么算完、怎么验」。三份不重复。

> **2026-07-30 增补**：人物抽取、剧情后果 FIFO、worldmap 矢量地图、城市详情、
> 出行恢复、v3 五槽安全存档与六类占卜学习引擎已经落地。新的内容/美术量产顺序与完整出口
> 标准以 [`FATEQUEST_ENGINE_REQUIREMENTS.md`](FATEQUEST_ENGINE_REQUIREMENTS.md) §12–13
> 为准；本文后半保留此前美术接线阶段记录。

### 八月批次的后续优先级（历史）

1. D1：把 16 个 `SoftDivinationMethod` 通用适配器替换为独立算法与路线问题适配；完成人类专家复核。
2. D2：实现游记“初闻 → 亲见 → 对照 → 修订”，地图情报记录来源、时间与置信度。
3. D3：将人物原型拆成历史可行的文化、信仰、阶层、职业组合，同时保留三人完整候选界面。
4. D4：给四年代补城市、人物、路线和事件 `validYears`，让 1253 与 1405 不只是不同日期。
5. A1：补齐易经 31–64，并逐法替换正式工具图与反馈素材。
6. R1：按 [`CORE_DESIGN_REVIEW.md`](CORE_DESIGN_REVIEW.md) 与发布清单完成人工通读、敏感读者审阅和外部试玩。

---

## 0. 八月批次状态快照（历史）

```bash
node tools/validate/validate.mjs                        # 门禁含 G33
node tools/lore/story.mjs check                         # 译文时效
godot --headless --path . --script tests/run_tests.gd   # 内核测试
```

| 维度 | 数字 |
|---|---|
| 玩法系统 | P0–P7 **全部闭环** |
| 密度任务 | T1–T6 **全部闭环** |
| 世界 | 102 城 · 204 路线 |
| 事件 | 415（含 12 主城后果链、site/mentor 多轮、21 city 深化 24 条） |
| 文本 | en/zh 各 5118 · 0 缺 · 3619 stamps current |
| Godot 美术接线 | **674/674**（S1c ✅） |
| 动画 | N0–N3 ✅ · N4–N6 待做 |
| 测试 | 16 单测 + smoke（含 `smoke_21city_followups`）· 门禁含 G31 全绿 |
| 性能基准 | systems serialize P95 1.24ms · save P95 6.06ms；map mask P95 8.01ms · travel frame P95 7.15ms；窗口 zoom P95 0.03ms · 常驻 6.89ms（≈145 FPS）；`docs/benchmarks.json` 落档 |
| PCK 导出 | ✅ `verify_pck.mjs` 1952 文件 · 20 必需全在 · 0 泄露（409.95 MB） |

**一句话**：系统、12 主城与 21 city 探索多轮、资源接线已完成；当前工作转入正式课程/占法内容、易经缺图、运行时回归和发布验收。

---

## 1. 任务总表

| # | 任务 | 量 | 状态 | 章节 |
|---|---|---|---|---|
| **P1** | Godot 美术接线 | 674 张 | ✅ S1c 2026-07-30 | §2 |
| **P2** | 动画 N2–N3 | 迷雾/路线 + 界面过渡 | ✅ 2026-07-26 | §3 |
| **P3** | chr 底板重绘 | 1 张 | ✅ 2026-07-30 | §4 |
| **P4** | 白图泰六城入城/探索图 | 24 张 | ✅ 2026-07-30 | §5 |
| **P5** | 文本多轮互动与入城长文 | 12 主城 + 21 city 多轮 ✅；5 城入城已加长 | ✅ 2026-08-06 | §6、`TEXT_REQUIREMENTS.md` §4–§10 |

---

## 2. P1 · 美术接线 ✅

全部走 `MapArt`（`game/map/map_art.gd`）+ `art_wire_index.json`（674 stems）。
雇佣签契：`game/ui/hire_contract.gd`。

**验收**：
- [x] `explore-*` + `site-*` 全部接线
- [x] `npc-*` / `retainer-*` 接线（场所 + job + 随从）
- [x] `ic-*` → `GOODS_ART_MAP.json`
- [x] `currency-*` / `sticker-*` / `contract-*` 接线
- [x] audit 674/674 wired

---

## 3. P2 · 动画 N2–N3 ✅

| 项 | 状态 |
|---|---|
| N0 `reduce_motion` | ✅ |
| N1 地图素材静态接线 | ✅（随 S1） |
| N2 迷雾揭开 + 路线描画 | ✅ `fog.gdshader` dissolve · `WorldMap.animate_route` |
| N3 界面过渡 | ✅ `Motion.parchment_expand` / `rise` / `crossfade_in` |

**验收**：
- [x] 走一段路能看见路线被逐段描画
- [x] 探索后迷雾退开（mask 交叉溶解）
- [x] 书案→地图 / 事件弹出 / 面板无生硬跳变
- [x] `reduce_motion` 下位移改为淡入淡出

---

## 4. P3 · chr 底板重绘 ✅

**内容错配**：原图曾使用西亚圆顶、宣礼塔与骆驼，已于 2026-07-30 重绘为拉丁基督教世界。

**画什么 / 规格 / 验收**：完整写入 [`ART_REQUIREMENTS.md`](ART_REQUIREMENTS.md) §1.1 · [`assets/art/ART_TODO.md`](../assets/art/ART_TODO.md)。

---

## 5. P4 · 白图泰六城素材 ✅

| 城 | 入城图 | 探索图 × 3 |
|---|---|---|
| `delli` | 1 | 3 |
| `basora` | 1 | 3 |
| `cabul` | 1 | 3 |
| `java-major` | 1 | 3 |
| `zancibar` | 1 | 3 |
| `maldive` | 1 | 3 |

**规格与逐城氛围**：[`ART_REQUIREMENTS.md`](ART_REQUIREMENTS.md) §2.A。

---

## 6. P5 · 文本多轮互动与可选加深

| 任务 | 状态 |
|---|---|
| 入城正文加长 | ✅ 五城（axuma/merva/ctesiphon/bethleem/ephesus） |
| 图鉴扩展 | 可选续作 |
| 12 主城 site/mentor 第二页 | ✅ 2026-08-02 · 35 site + 12 mentor followup |
| 21 city 探索点深化 | ✅ 2026-08-06 · 24 followup（18 城各 1 点 + 枢纽 chamba/badashan/tanpiju 各 2 点）；矩阵见 [`21_CITY_DEEPENING_MATRIX.md`](21_CITY_DEEPENING_MATRIX.md)；门禁 G31；smoke `smoke_21city_followups.gd` |
| 易经 31–64 | 规格在 ART · 非阻塞，使用卦符回退 |

详见 `TEXT_REQUIREMENTS.md` §4–§10 · `ART_REQUIREMENTS.md`。

---

## 7. 不做什么

| 不做 | 为什么 |
|---|---|
| 新玩法系统 | P0–P7 已闭环 |
| `town` / `station` 级探索点 | 分级投入是设计 |
| 用远游记机译绑城 | 仅书案；见 `SOURCE_NOTES.md` |
| iOS 构建 | 先做桌面端 |
| 美术生成管线修复 | 现有素材够用 |

---

## 8. 素材需求索引

| 需要 | 文档 | 章节 |
|---|---|---|
| 接线完成度 | `ART_REQUIREMENTS.md` | §0 · §4–5 |
| 美术缺口（重绘/新绘） | `ART_REQUIREMENTS.md` | §1–2 |
| 动画六式 | `ANIMATION_PLAN.md` | §2 · §5 |
| 音频现状 | `AUDIO_PLAN.md` | §0 |
| 文本多轮互动与正式文案 | `TEXT_REQUIREMENTS.md` | §4–§10 |
| 素材总索引 | `ASSETS_REQUIREMENTS.md` | — |
