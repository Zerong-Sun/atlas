# 主线合并与旧版恢复

日常开发使用 `main`。见[游戏入口](../README.md)、[剧情制作清单](STORY_PRODUCTION.md)和[模型源文件](../../model-sources/README.md)。

## 主线已包含的工作 · 2026-12-26

| 内容 | 提交 | 主线入口 |
|---|---|---|
| V4 探索与旅人故事 | P0 `489bd95`、P1 `ae1b202` | [v4.1.0 二十位旅人](RELEASE_NOTES_v4.1.0.md) |
| 杭州步行与刺桐演出 | `f522e73` 合入 `dfa69c0` | 在仓库根目录运行 `FQ_3D=1 godot --path fatequest`，详见[操作说明](KINSAY_WALK.md#可选的-3d-原型) |
| P6 城镇与驿站 | `0b62c96` 合入 `707e732` | [61 处探索点与后续事件](61_CITY_DEEPENING_MATRIX.md) |
| 小游戏对手与导师 | `661f98c` | [13 份人物工程、动画与验证步骤](MINIGAME_REVIEW.md#模型动作与复现) |

## 查看合并前的版本

完整克隆可直接使用下列提交号。`archive/*` 和 `snapshot/*` 是本地标签，远端保留发行标签。查看 P6 原稿与主线的差异可运行 `git diff 707e732 main -- fatequest/docs/61_CITY_DEEPENING_MATRIX.md`。

如需运行合并前的 3D 原型，可从仓库根目录另建工作树，保留当前主线和工作区。旧版与主线共用应用名，试玩前请备份存档。

```sh
git worktree add --detach ../fatequest-3d-archive dfa69c0
git -C ../fatequest-3d-archive lfs checkout
cat ../fatequest-3d-archive/model-sources/README.md
```

## 整理记录 · 2026-12-20

以下记录截至本地快照 `snapshot/fatequest-2d-20261220`（`6350fdf`）。查看当时的合并记录可运行 `git log --graph --oneline f26128c..6350fdf`。

| 原位置或提交 | 处理 | 内容 |
|---|---|---|
| 本地 main `f26128c` → origin/main `fdf5bd9` | 快进包含 15 个提交 | 资源 LFS、城市与研习美术、配乐、双语稿和 v3.2.0 剧情体验版 |
| origin/main → `6df58c5` | 再纳入 13 个提交，移除已合并的本地 codex/fatequest-playability-audit | 叙事重写、读档、插画尾声、职业委托、52 个新地点与路线经济验证 |
| worktree-p6-town-station-deepening `707e732` | 保留标签 `archive/p6-town-station-20260815`，移除本地分支和迁移后失效的工作树 | 当时暂存两次提交，后于 12 月 26 日整合到主线 |
| 原 stash `8dccc6c` | 保留标签 `archive/gdlc-stash-20261220`，清除重复暂存 | GDLC 向导文件内容与主线相同，忽略项已覆盖 |
| `1b2f306`、`d65d5ac`、`abf26ed`、`9adc647` | 分开保存工作区改动 | Atlas 交互与文本、项目技能和许可、音源清单、内部试玩工具。原始试听与采样文件、局域网二维码留在本机，未作为发行资产提交 |
| `9cb2d64`、`c0fdbdf` | 二维主线与剧情维护 | 杭州手记、刺桐静帧、双语稿件新增 2,002 键、古里指路用名和四篇中文地区尾声。修正五城稿件生成器对新增城市的处理 |

### 3D 原型归档

原型 `dfa69c0` 基于 `6df58c5`，本地标签为 `archive/fatequest-3d-20261220`。当时在仓库上一级另存并校验了素材包 `FateQuest-3D-20261220.zip`，其中包含模型和工程素材。

刺桐两张二维表演人物图沿用原工程 CC0 [汉服女子模型](https://mint.gg/free-3d-models/chinese-woman-in-hanfu)，由原南市着色器在 800 像素正方形透明视口中渲染，舞姿取 4.2 秒、歌姿取 2.4 秒。街景仍用既有离线渲染。原始材质出处与说明在存档的 `fatequest/tools/art/zayton/README.md`。杭州两幅背景取自原二维插图库。

### 12 月 20 日验证记录

- Godot 4.7.1 导入、26 个内核模块、63 个隔离冒烟脚本通过。旧目标测试初次失败，改为分开测试旧档职业默认值和新档地区目标后单独复跑通过。杭州 76 项检查覆盖三条线、自动与手动存档、分支结算和返回城市。窗口查看了杭州城内及中英文手记与对话。
- 专项通过，覆盖 155 处地点、396 场远行与 144 个末幕，港口 1,588 项、职业 1,950 项、游记线索 165 项。跨城专项给足路费并跳过随机干扰。未穷举自然经济条件下的真人旅程。
- 双语编译再跑无变化。内容强制门禁、文本视角、稿件归属、翻译版本和反馈页验证通过。提示项见[制作清单](STORY_PRODUCTION.md)。在临时副本重跑原五城生成器后核对事件表、城市表、运行字典和原五城稿件。
- Atlas 101 项测试、移动与 Web 类型检查和 Web 构建通过。Git 连通性和两个分支的 LFS 检查通过。本次未重新导出安装包、做真人长测或逐项签署授权。
