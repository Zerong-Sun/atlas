# 小游戏六维验收与修复清单

2026-12-21 · macOS · Godot 4.7.1 · Radeon Pro 560

验收范围见[小游戏库与制作准则](MINIGAMES.md)。只导出本次提交所需的项目文件，在独立目录重新导入资源，用隔离的存档运行。新增回归用例在修复前复现了 7 个失败，分别是跨存档结算、钱包上限、开局已解、逆向掌纹中途和终点、备选牌组、完成后提示。后续复查还覆盖了奇门岔路、满钱包首通和文案生成。

## 修复清单

| 维度 | 发现与处理 | 复查结果 |
|---|---|---|
| 需求完整性 | [x] 补齐城市小游戏的持续集成入口。逐项记录地点、操作、胜负条件、同系列规则差别、报酬与素材来源，避免把换城市和换注额重复计数。 | 24 项研习共 57 关，8 项城市游戏含 21 关和一种可重复的六轮骰局，合计 32 项、19 类机制。中英文界面脚本通过。 |
| 逻辑正确性 | [x] 印度占星的反向联动可能抵消洗盘。洗盘和玩家操作共用转动规则，抵消时再做一步合法转动。 | 固定 128 个种子，开局已解从 19 次降至 0 次。 |
| 逻辑正确性 | [x] 掌纹提示支持双向描线，描完后求助保留结果。故事牌保留仍有解的选牌，奇门从玩家已走的路径查找可完成的下一步。 | 正反向、备选组合、两条合法进门路线和终点提示通过。 |
| 边界情况 | [x] 同城同日读档后旧棋盘可能结算到另一份旅程。绑定开局时的世界实例，读档成功后清掉旧棋盘、动画和乐声，拒绝终局再认输。 | 真实写盘、载入、认输、再载入自动存档，余额从 20 银变为 17 银，当天实押不可重开。 |
| 边界情况 | [x] 钱包接近上限时按实收金额显示，将首次通关与到账数分开。修正刺桐应歌的入账事由。 | 余额只差 1 分及已满两种情况通过。零到账首通仍记录并触发保存，重玩不重复领钱。 |
| 代码质量 | [x] 统一世界绑定、转环、描线完成和路径合法性判断。内容校验器检查机制与变体是否匹配以及变体有无重复。修正中英文建议中跨条目拆开的引号，重建运行时词表。 | 重建两份词表均为 0 处变化。12,122 条故事记录无缺失或过期。全项目内容校验通过。 |
| 测试覆盖 | [x] 新增规则和界面回归，涵盖资金不足、旅行或事件占用、珠货混合来源扣除、重复结算、旧存档与每日限局。将城市对局和六地委托纳入 CI。 | 全规则套件通过，其中研习 1,860 项检查。故事与词表等 7 项 Node 检查、启动测试、15 项无窗口场景和 4 项窗口脚本通过。 |
| 实际运行结果 | [x] 在真实绘制窗口跑完六地委托、掷骰落船、塔罗换客和搬仓，检查双语界面截图和绘制帧间隔。 | 启动加载 155 城、301 条路线，缺失翻译键为 0。六地委托全部获胜，三项动画采样见下表。 |

## 窗口实测

单次采样，单位为毫秒。P95 为约 95% 的绘制帧间隔不超过的值。

| 场景 | 采样帧数 | 中位数 | P95 | 最长 |
|---|---:|---:|---:|---:|
| 三船骨骰 | 988 | 6.5 | 20.5 | 53.6 |
| 塔罗换客 | 1,046 | 5.2 | 7.4 | 66.3 |
| 运河搬仓 | 288 | 7.6 | 16.1 | 71.0 |

仍有偶发长帧。单机脚本按已知解操作，未做新玩家盲测、多设备帧率或长期经济平衡测试。全项目校验保留 5 条非阻断提示，涉及两条未引用事件、事件与翻译完成度、草原路遇占比。规则套件刻意输入损坏存档、无效条件等数据，预期会输出拒绝原因，最终汇总为 `SUITE: PASS`。

## 复跑

在 `fatequest/` 下执行。首次运行需导入资源，最后一条需要图形桌面。窗口截图位于 `build/playtest/minigames/`。

```sh
godot --headless --import
node tools/lore/story.mjs check
for test in story_cli story_viewpoint story_copy story_generator_ownership i18n_lines
do
  node "tests/test_${test}.mjs" || exit 1
done
node tools/validate/validate.mjs
node tools/test/run_isolated_godot.mjs tests/run_tests.gd
node tools/test/run_isolated_godot.mjs tests/smoke_boot.gd
python3 tools/validate/playtest_local.py --timeout 180 \
  tests/smoke_divination_challenges.gd tests/smoke_city_games.gd tests/smoke_city_jobs.gd \
  tests/smoke_lesson_presentation.gd tests/smoke_lesson_art.gd tests/smoke_divination_annex.gd \
  tests/smoke_divination_decks.gd tests/smoke_city_map_scene.gd tests/smoke_save.gd \
  tests/smoke_audio_runtime.gd tests/smoke_ui_overlay.gd tests/smoke_gameplay_contracts.gd \
  tests/smoke_citynav.gd tests/smoke_city_market_boundaries.gd tests/smoke_review_edges.gd
python3 tools/validate/playtest_local.py --windowed --timeout 180 \
  tests/smoke_city_games.gd tests/smoke_city_jobs.gd tests/audit_city_jobs.gd tests/audit_minigame_motion.gd
```
