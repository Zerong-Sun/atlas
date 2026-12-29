# 古里港模型源文件

Calicut_1498.blend 依赖同级 textures。renders 存放 15 张高清 PNG。refs 保存材质出处、人体与骨骼数据，src 为 Blender 侧原始制作脚本。见[原制作记录与历史依据](HISTORICAL_NOTES.md)，其中网页、云端队列等路径属于原制作环境。游戏使用[独立的运行资源](../../fatequest/assets/melibar/)。

使用 shasum -a 256 -c master.sha256 可核对母版及原始素材。explore/export.py 是 Blender 导出脚本，输出在 explore/assets。pipeline 保存实时资源生成流程。在本目录使用 Python、numpy、Pillow、scipy、embreex，按 port_pack、port_relief、port_bake、smooth、routes、market、spice、pools 顺序运行相应 py 文件，sky.py 用 Blender 运行。输出进入本目录下的 godot/data 暂存区，先核对，再同步到游戏。无需同步名称含 _Rough、_nor_gl 的中间贴图。当前游戏已包含运行资源，无需重建。
