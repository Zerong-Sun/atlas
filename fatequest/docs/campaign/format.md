# 五城故事编辑说明

本页脚本仅处理原有 24 条远行。新增 12 条线的事件在 `content/tables/events/ports.json`，中英文稿件在 [coast-voyages](../../content/story/coast-voyages/)。[完整路线索引](../STORY_ROUTES.md)列出全部 36 条。

原有每条线在 routes.txt 中占一行。分组名和组内顺序决定存档编号，发布后仅在各组末尾追加。每一组的同名 psv 为双语源稿。修改源稿后从 fatequest 目录运行下列命令。

```sh
python3 tools/lore/campaign.py
node tools/lore/story.mjs stamp zh
node tools/lore/story.mjs build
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
