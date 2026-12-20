# 《远行之书》3D 原型 · 2026-12-20

本分支从 6df58c5 保留当时的可运行游戏和建模源文件。用 Godot 4.7.1 打开 fatequest，书案选择杭州漫游或刺桐港。与二维版共用应用名，试玩前请备份存档，测试请使用独立存档脚本。

- [杭州说明](../fatequest/docs/KINSAY_WALK.md)介绍角色、街区、相机和重建步骤。本目录 kinsay 保留两个 Blender 工程、采集的 District.meshdata 和 Canal.png。修改前请另存，重建按说明使用 fatequest/build/kinsay 作为工作目录。
- [刺桐说明](../fatequest/tools/art/zayton/README.md)列出原料、出处与步骤。正式源文件在 fatequest/tools/art/zayton/source/Zayton.blend。本目录 zayton 另存了 build 中内容不同的试制版。
- 模型、材质、控制脚本、演出着色器、测试和双语文本均随分支保留。恢复开发时以二维主线为准逐项接回演出层，避免用此快照覆盖后续故事。
