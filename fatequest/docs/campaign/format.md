# 五城故事编辑说明

本页脚本仅处理原有 24 条远行。新增 12 条线的事件在 `content/tables/events/ports.json`，中英文稿件在 [coast-voyages](../../content/story/coast-voyages/)。[完整路线索引](../STORY_ROUTES.md)列出全部 36 条。

单幕内用字面量 `\n\n` 分段，生成时展开为段落，避免把八句船歌拆成新场次。原有每条线在 routes.txt 中占一行。分组名和组内顺序决定存档编号，发布后仅在各组末尾追加。每一组的同名 psv 为双语源稿。修改源稿后从 fatequest 目录运行下列命令。

在改稿前运行 `python3 tools/lore/campaign.py --check`，可只读比较双语源稿、游戏词典、事件与索引。如有差异，先核实哪一份是新稿。直接修改 `content/story/voyages` 会在下次编译时被覆盖。

续幕指引在 [voyage-directions](../../content/story/voyage-directions/) 中，首发四人沿用各自的 `first.*.todo`。编辑指引后先编译词典，再生成引用这些句子的正文。沿海故事的结果第二段需同步相应指引。路线回放会比较结果、存档恢复后的追踪目标和实际抵达的场次。

```sh
node tools/lore/story.mjs build
python3 tools/lore/campaign.py
node tools/lore/story.mjs stamp zh
node tools/lore/story.mjs build
python3 tools/lore/campaign.py --check
node tools/validate/validate.mjs
node tools/test/run_isolated_godot.mjs tests/test_voyages.gd
node tools/test/run_isolated_godot.mjs tests/smoke_voyage_log.gd
```

每条故事占九行。每行先放中文，再以相同顺序放英文。用竖线分隔字段，字段内不要用竖线。每个结局保留自己的行动和余波。

|行|位置|单语字段|
|---|---|---|
|1|第一城|标题、情境、甲行动、乙行动、甲结果、乙结果|
|2、3|第二城甲、乙|标题、情境、行动、结果|
|4、5|第三城甲、乙|标题、情境、行动、结果|
|6、7|第四城甲、乙|标题、情境、丙行动、丁行动、丙结果、丁结果|
|8、9|第五城甲、乙|标题、丙情境、丁情境、丙行动、丁行动、丙结局、丁结局|

末两行标题支持用两侧各有一个空格的 ` / ` 分隔丙、丁两版，例如「后排的孩子 / 两行戏单」。两种语言的标题数必须相同。旧稿只填一个标题时两条分支共用。

编译器把每组九行展开为十一场事件，在非终局结果页写入下一城与场景标题，揭示直达路。结局增加当地声望。行囊按分支标记和一次性事件状态区分未完成和已完成的约定。

## 远行收尾后的自选调查

[交接稿](handoff_inquiry.psv)以固定线路 ID 接回[原有的 36 条远行](../VOYAGE_HANDOFFS.md)。它不占用九行主稿和沿海稿中的事件位置。旧档只要有已结算的末幕记录，回到终城就可以开始调查。仅有下一幕旗标、尚未看过末幕的玩家不会提前获知结果。

每条线有英文和中文各一行，每行用半角竖线分隔为 13 栏。

|栏位|编辑说明|
|---|---|
|1–3|语言、线路 ID、短题。中文短题最多七字，给笔记类别留三字。|
|4|四段末幕回声用半角斜线分隔，分别呼应玩家完成的那一幕。沿海线按 5aa、5ab、5ba、5bb，原有线按 5ac、5ad、5bc、5bd。避免假定旧物仍在玩家手里。|
|5|当地人的难处和未解之处。收尾时只作邀请，不自动接受。|
|6–7|问人及查物各一栏。每栏用半角波浪号隔开按钮和查证内容。只选一项也应有依据做决定。|
|8–10|甲行动、外地核实、回原城后的变化。|
|11–13|乙行动、外地核实、回原城后的变化。与甲有明确的取舍。两项行动在按钮上都附查证地点，正文用动词起句。|

[调查内核](../../core/world/handoff_inquiry.gd)的 `STOPS` 依次列原城、甲查证地和可选的乙查证地。两项同地时省略第三项。同城开篇随时可接，外出的旁证是另一件事。完整调查按听闻、取证、择一承诺、异地核实、原城回访推进。回访后能重读，不能再领取。图上只揭示所选地点，实际问路、打工、候船与出发仍按本局情况处理。

本稿中的对话、收条、作坊习惯和局部纠纷均为故事虚构。索法拉署名一案参考[量绳取材卡](../research/exploration/README.md)，与原有量绳调查可分别完成。题材联系见[交接表](../VOYAGE_HANDOFFS.md)。不能据此推断所有港口的收费制度或真实人物经历。

在项目目录执行下列命令。第一条只校验，第二条从双语稿替换 `ui.handoff.` 和 `ui.field.handoff.` 开头的翻译并清理这两个范围内的旧键，同时更新[交接表](../VOYAGE_HANDOFFS.md)末尾标记之间的 72 条选择、核实与回访。改稿后再跑一次校验和隔离测试。

```sh
python3 tools/lore/handoff_inquiry.py
python3 tools/lore/handoff_inquiry.py --write
python3 tools/lore/handoff_inquiry.py
node tools/test/run_isolated_godot.mjs tests/test_handoff_inquiry.gd
```
