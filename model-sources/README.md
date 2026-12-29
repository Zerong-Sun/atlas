# 《远行之书》模型源文件

## 小游戏对手与导师

[`tables/`](tables/) 保存 13 份可编辑的 Blender 工程。每个 `.blend` 对应[游戏资源目录](../fatequest/assets/minigames/players/)中的同名 `.glb`。运行游戏无需重建模型。重建会覆盖工程和导出文件，手工修改前请另存副本。生成脚本、依赖与检查步骤见[模型、动作与复现](../fatequest/docs/MINIGAME_REVIEW.md#模型动作与复现)。

## 杭州与刺桐

在仓库根目录执行 `FQ_3D=1 godot --path fatequest` 可启用杭州步行和刺桐南市演出。两地默认使用二维画面，两种模式共用旅程与存档。[旧版恢复说明](../fatequest/docs/REPOSITORY_2026-12-20.md)列出了合并前的原型提交。

- [`kinsay/`](kinsay/) 保存两份杭州 Blender 工程、`District.meshdata` 和 `Canal.png`。[杭州说明](../fatequest/docs/KINSAY_WALK.md)介绍角色、街区、相机和重建步骤。
- [`zayton/`](zayton/) 保存刺桐试制版。正式工程在 [`fatequest/tools/art/zayton/source/`](../fatequest/tools/art/zayton/source/)，素材出处与制作步骤见[刺桐说明](../fatequest/tools/art/zayton/README.md)。

## 古里港

[melibar](melibar/) 保存可编辑的 Blender 母版、扫描素材、导出中间数据和 15 张高清静帧。[游戏接入及验证](../fatequest/docs/MELIBAR.md)。
