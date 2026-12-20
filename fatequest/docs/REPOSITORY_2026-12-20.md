# 版本与分支整理 · 2026-12-20

**日常开发用 main。** 本地快照 `snapshot/fatequest-2d-20261220`。游戏入口在 [fatequest](../README.md)，下一步看[二维剧情制作清单](STORY_PRODUCTION.md)。本次保留原有提交历史与发行标签，未变更远程分支、发布版本号或商店状态。

## 合并与保留

| 原位置或提交 | 处理 | 内容 |
|---|---|---|
| 本地 main `f26128c` → origin/main `fdf5bd9` | 快进包含 15 个提交 | 资源 LFS、城市与研习美术、配乐、双语稿和 v3.2.0 剧情体验版 |
| origin/main → `6df58c5` | 再纳入 13 个提交，移除已合并的本地 codex/fatequest-playability-audit | 叙事重写、读档、插画尾声、职业委托、52 个新地点与路线经济验证 |
| worktree-p6-town-station-deepening `707e732` | 保留标签 `archive/p6-town-station-20260815`，移除本地分支和迁移后失效的工作树 | 独有两次提交，61 组地点与后续未并入。旧设计以仅有入口的城镇为前提。现在已有新人物线和远行，且旧稿有错句。按城挑选素材 |
| 原 stash `8dccc6c` | 保留标签 `archive/gdlc-stash-20261220`，清除重复暂存 | GDLC 向导文件内容与主线相同，忽略项已覆盖 |
| `1b2f306`、`d65d5ac`、`abf26ed`、`9adc647` | 分开保存工作区改动 | Atlas 交互与文本、项目技能和许可、音源清单、内部试玩工具。原始试听与采样文件、局域网二维码留在本机，未作为发行资产提交 |
| `9cb2d64`、`c0fdbdf` | 二维主线与剧情维护 | 杭州手记、刺桐静帧、双语稿件新增 2,002 键、古里指路用名和四篇中文地区尾声。修正五城稿件生成器对新增城市的处理 |

查看 P6 旧稿可运行 `git show archive/p6-town-station-20260815:fatequest/docs/61_CITY_DEEPENING_MATRIX.md`。查看这批合并记录可运行 `git log --graph --oneline f26128c..snapshot/fatequest-2d-20261220`。

## 3D 原型单独恢复

- 工作分支 `codex/fatequest-3d`，固定标签 `archive/fatequest-3d-20261220`，提交 `dfa69c0`。基于 `6df58c5` 的整套游戏，包含原版杭州步行、刺桐南市表演、制作脚本、贴图与原始素材出处。
- 本机仓库上一级的 `FateQuest-3D-20261220.zip` 是模型和相关工程素材包，已校验压缩包完整性。要运行游戏请用分支。两份杭州 Blender 工程及刺桐试制版在 `model-sources/`，正式刺桐工程在 `fatequest/tools/art/zayton/source/`。
- 在干净工作区切换，先关闭 Godot。两版共享原应用名，手动试玩前备份存档。回到二维版请执行 `git switch main`。仅查看模型可以直接解压素材包。

```sh
git switch codex/fatequest-3d
git lfs checkout
cat model-sources/README.md
```

刺桐两张二维表演人物图沿用原工程 CC0 [汉服女子模型](https://mint.gg/free-3d-models/chinese-woman-in-hanfu)，由原南市着色器在 800 像素正方形透明视口中渲染，舞姿取 4.2 秒、歌姿取 2.4 秒。街景仍用既有离线渲染。原始材质出处与说明在存档的 `fatequest/tools/art/zayton/README.md`。杭州两幅背景取自原二维插图库。

## 本次验证

- Godot 4.7.1 导入、26 个内核模块、63 个隔离冒烟脚本通过。旧目标测试初次失败，改为分开测试旧档职业默认值和新档地区目标后单独复跑通过。杭州 76 项检查覆盖三条线、自动与手动存档、分支结算和返回城市。窗口查看了杭州城内及中英文手记与对话。
- 专项通过，覆盖 155 处地点、396 场远行与 144 个末幕，港口 1,588 项、职业 1,950 项、游记线索 165 项。跨城专项给足路费并跳过随机干扰。未穷举自然经济条件下的真人旅程。
- 双语编译再跑无变化。内容强制门禁、文本视角、稿件归属、翻译版本和反馈页验证通过。提示项见[制作清单](STORY_PRODUCTION.md)。在临时副本重跑原五城生成器后核对事件表、城市表、运行字典和原五城稿件。
- Atlas 101 项测试、移动与 Web 类型检查和 Web 构建通过。Git 连通性和两个分支的 LFS 检查通过。本次未重新导出安装包、做真人长测或逐项签署授权。
