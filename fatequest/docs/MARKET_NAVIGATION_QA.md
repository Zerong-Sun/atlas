# 市集与导航验收记录

2026-12-21 · macOS · Godot 4.7.1 · Node 22.16

验收范围覆盖市集的列表与大图、行囊和图鉴共用的商品插画、常用面板与页内切换、开合动效及音效。使用独立导入的项目副本和临时用户目录。以下结果来自本地运行。

## 修复清单

| 维度 | 复现或发现 | 已实施的修复与验证 |
| --- | --- | --- |
| 需求完整性 | 在行囊切换布局，再回到当地货殖，原来浏览的商品会离开视区。 | 两页分别记住可见商品，等目标页完成布局后按商品 ID 恢复。测试也重新构造市集，验证布局偏好能跨实例读取。 |
| 逻辑正确性 | 旧弃货按钮在同一帧收到两次信号会自行确认。旧购买按钮在换市集后也能下单，直接购买没有校验本地货单。 | 三类交易只接受仍可见、启用的按钮。购买另查当前市集的货单。回归验证失效按钮、空货单、确认弃货和正常连续购买。 |
| 逻辑正确性 | 弃货没有银钱往来，却播放钱币声。 | 按实际余额变化选择音效，确认弃货播放布料声。首次点击等待确认时不播放成交声。 |
| 边界情况 | 行囊还没收完就重开，旧动画结束时仍会隐藏面板。 | 统一常用面板的打开入口，取消旧回调，从当前展开位置继续。图形窗口验证快速反向、Esc、静音、减少动态效果。 |
| 代码质量 | 商品操作分散接线。英文占格文案经构建被覆盖，新增切换文案未归入文案源。 | 商品行统一接线并标识操作，补齐双语源文案和翻译校验值，统一英文 Bulk 用词。重新构建与提交的中英文文件逐字节相同。 |
| 测试覆盖 | 原有市场审计能直接操作隐藏页，未检查新图集、跨页切换、重复信号和动画中途重开。 | 审计先切入行囊再操作，新增图集、市集和导航检查并接入持续集成。图形窗口另测真实裁剪动画。 |
| 实际运行结果 | 刺桐港演出暂停测试把渲染帧当成音频时钟。实测暂停后混音线程还会推进约 8 毫秒。 | 测试立即检查暂停标志，按单调时钟限制余量，核对位置保持稳定并验证重新播放。修正后重复三次无窗口测试和一次图形测试均通过。 |

## 验收结果

- 无窗口共 24 项入口通过，含内核测试套件、交易顺序和商品图集审计。市集覆盖 130 座有货单的城市。市场与行囊检查涵盖双语、大字号、空货单、余额不足、满载、焦点、买卖和弃货。
- 图形窗口运行通过市集、导航、货殖图谱和刺桐港演出四项。检查了 1280×720 的四列大图、横排列表和 640×480 英文大字号的双列行囊。常用面板设定为展开 135 毫秒、收起最长 75 毫秒，页内切换 70 毫秒。此为动画参数，未测端到端输入延迟。
- 61 件货物各用独立图块。空图、重复、裁边检查通过。用本次生成的四张原始图版和 pngjs 7 重建图集，用 Python 与 NumPy 重建 14 段导航音效，均与入库资产逐字节一致。游戏运行直接读取成品，原始图版另存于本地构建目录。
- 双语源文案 12,127 条，过期与缺失均为零。内容校验各项通过，另有五条提示，涉及两项未直接引用事件、两项内容完成度及草原道路事件占比。内核负向测试预期输出坏档与无效条件等诊断。
- 未覆盖其他平台的音频设备或正式发布包。音效验证覆盖资源、触发、重叠上限及静音，不评价不同音箱上的主观听感。

## 复验命令

从 fatequest 目录运行，GODOT_BIN 指向本地 Godot 4.7.1。下列命令使用 Bash。

```bash
set -e
"$GODOT_BIN" --headless --import
node tools/lore/story.mjs check
node tools/lore/story.mjs build
git diff --exit-code -- content/i18n
node tools/validate/validate.mjs
for test in run_tests audit_wares audit_market_trades \
  smoke_{boot,market,market_layout,navigation,audio_runtime,ui_overlay} \
  smoke_{city_market_boundaries,city_market_usability,folio,codex,party} \
  smoke_{zayton_market,citynav,button_motion,scene_motion,save,welcome_journey} \
  smoke_{city_card_entry,hire_contract,ending,dialog_usability}; do
  node tools/test/run_isolated_godot.mjs "tests/$test.gd"
done
export FATEQUEST_AUDIT_OUTPUT="$PWD/build/market/acceptance"
mkdir -p "$FATEQUEST_AUDIT_OUTPUT" build/zayton
for test in smoke_market_layout smoke_navigation audit_wares smoke_zayton_market; do
  node tools/test/run_isolated_godot.mjs --gui "tests/$test.gd"
done
```
