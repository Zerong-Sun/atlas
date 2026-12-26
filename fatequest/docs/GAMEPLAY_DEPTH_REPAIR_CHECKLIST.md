# 四阶段玩法复核与修复清单

复核范围为 `0b62c96..9de504c` 的四阶段玩法，依据[计划](GAMEPLAY_DEPTH_PLAN.md)和[首次验收](GAMEPLAY_DEPTH_ACCEPTANCE.md)。本轮在独立工作树内使用 Godot 4.7.1 和隔离存档复验。下列勾选表示已修复并通过本地复测。

## 需求完整性

- [x] 试袖签好后还会看到制作提示，绕行时又看不到较早的专收期限。签约单改为显示已签的净收价，绕行保留专收日期，询价信只对尚可做决定的米兰调查提示试袖。
- [x] 脚夫约见缺少跨页面提醒。见闻簿现在显示日期和可追踪的地点，错过后指向瓜州。出发确认显示迟到天数，街巷和回访中的耗时选择提前提示会错过的约见、货约或街坊承诺。

逐阶段检查了米兰交易与回样、瓜州两种约见和自由探索、浅滩与茶货保护，以及全城问路、留问与传承。四条起始线仍能走通。关于玩家主动改道和无奖励回访的假设，尚无五人盲测数据。

## 逻辑正确性

- [x] 瓜州低水位时，已发现旧坡且带货，按钮和悬浮说明仍写 9.5 银，实际扣 9 银。现在直接显示出发校验的报价。中英文各复现一次，复测时手持 9 银也能买票。
- [x] 空舱买入第一件货时，货约及行情漏算半银优惠。分别计算原本的旅费和装货后的旅费。测试中的顺路余款为 10.5 银，专程余款为 1 银。钱不够同时买货和出发时不报可实现的余款。
- [x] 打工期间水位会变，照今天的票价筹钱可能到时仍差半银。按领薪日复核票价，遍历两种水位、个人和结队打工、0 至 9.5 银的半银档位，逐日核对首次买得起票的日期。

## 边界情况

- [x] 约见标记在、起始日期丢失时，等待会无限重置。缺失或非法日期现在走失约补见流程。合法截止日当天仍能赴约，晚一天才提示迟到。
- [x] 专收条款损坏会牵连普通约。读档先剔除非法专收日期，再校验普通约和货物。另测无日期旧档、满舱、资金不足、货损、过期、重复确认及重复交付。

## 代码质量

- [x] 统一票价、搬运费和约见剩余时间的计算。回访确认从实际行动效果读取耗时，涵盖天数不固定的等待。
- [x] 原中英文文件各有 230 行在重建时移位，导致 CI 差异检查失败。按剧情编译器顺序重建，逐键确认已有译文不变，两种语言各增加 6 条提示。再次编译无差异。
- [x] 文件系统枚举次序不同，导致两次 Linux 探索回归中 34 行结果换序。逐行核对后确认全部 502 条数据一致。内容库改为按文件名、目录名有序加载，保留每份文件内的编写顺序。原始探索表及逐行差异检查保持不变。

## 测试覆盖

- [x] 原人情测试误用陌生人选项核对熟人路线。改为核对实际选择的路和服务。将四组专项及中英文交易流程加入 CI。
- [x] 原界面测试止于签约。现覆盖 960 × 600 窗口滚动、鼠标确认、取消重选、自动读档、骑马出发、途中读档、到站连点交货和结算后重载。米兰调查前置由测试设置，正常故事线另跑。

### 推送后追加复核

- [x] 全剧情测试未给基尔瓦浅滩准备三项可选条件。现在分别从问船工、雇水手、制图者校图取得条件，继续按游戏规则检查选项可用性、实际效果与见闻簿。1,919 个事件的 3,572 个选项和 552 次后续入队通过。
- [x] 航线测试把固定选项当作滚动区子控件。现在分别验证滚动后的可见范围、固定选项是否完整落在正文与页脚之间。中英文 120 次选择、12 个结局通过。
- [x] 61 城连续运行曾超过本机 180 秒进程时限。每次选择恢复初始旅人和时钟，避免累积前序见闻。CI 分四批运行，分别为 16、16、16、13 城，原有 183 项检查全部通过。未指定批次时仍跑全表。
- [x] 占城后续的购买选项附带实时报价，测试用它反查原表会得到无效序号。改为直接按可用选项序号结算，并检查读档后檀香木恰有一件、后续队列已清空。探索回归拆为独立 CI 作业，与主套件各保留 15 分钟上限。
- [x] 巴里黑青金石购买按钮附有动态报价，剧情测试按整段文字查找导致后续三条分支失败。改用按钮的原始选项序号，保留可见、可用和非空检查。补查购买后青金石增加一件且余额减少，四条分支均已跑通。

## 实际运行结果

| 本地复测 | 结果 |
| --- | --- |
| 试袖、约见与渡口、浅滩和货损、155 城问路 | 分别通过 896、1,714、119、5,032 项断言，合计 7,761 项，含循环用例 |
| 中英文交易 | 两次均在第 5 天到热那亚，路费 5 银，交货入账 17 银，扣货本与路费后余 5.5 银。连点只收一笔，重载后无活动货约 |
| 核心及四条开局 | `SUITE: PASS`、`PLAY_ENDINGS OK`。海路进入浅滩并选直行。坏存档等负向用例会主动输出错误 |
| 相邻系统 | 交易价格 20,728 项、行程计划 4,782 项、回访 68 条路径、互证 128 条路径通过。已跑道路、街巷、测深、货约、行情、市场布局、存档与传承回归 |
| 内容与生成物 | 剧情、连续性、双语、数据校验通过，剧情和随机数样例重建均无差异 |

在 `fatequest` 下复跑主要检查。使用独立用户目录，不读取玩家存档。

```sh
set -e
node tools/lore/story.mjs check
node tools/lore/story.mjs build
git diff --exit-code -- content/i18n
node tests/test_i18n_lines.mjs
node tools/validate/validate.mjs --quiet
node tools/parity/gen_rng_fixture.mjs
git diff --exit-code -- tools/parity/rng_fixture.json
for batch in 1 2 3 4
do
  FQ_TOWN_BATCH="$batch" node tools/test/run_isolated_godot.mjs tests/smoke_town_station_followups.gd
done
for test in smoke_balc_followup test_exploration test_story_continuity smoke_voyage_trio test_trial_cuff test_wayside test_crossing test_passage_help smoke_depth \
  run_tests smoke_first_four test_story_visit test_story_links test_soundings \
  test_trade_prices test_passage_plan test_known_routes test_notebook \
  smoke_road_advice smoke_street smoke_story_visit smoke_story_links smoke_freight \
  smoke_market_reports smoke_market_layout smoke_save smoke_mortality_legacy
do
  node tools/test/run_isolated_godot.mjs "tests/$test.gd"
done
FQ_DEPTH_EN=1 node tools/test/run_isolated_godot.mjs tests/smoke_depth.gd
```
