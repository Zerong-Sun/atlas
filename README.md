# 仓库入口

本仓库包含两个独立维护的产品：Godot 游戏《远行之书》与跨文化占卜应用《诸象 Atlas》。
两个项目独立构建和发布，旧实现保留在归档目录。

| 目录 | 角色 |
|------|------|
| [`fatequest/`](fatequest/) | **现行主项目** — 远行之书 The Book of Far Roads（**Godot 4** 游戏） |
| [`model-sources/`](model-sources/) | 远行之书的 Blender 工程与源素材，含杭州街区、刺桐试制版和 13 份人物模型 |
| [`fatequest/archive/`](fatequest/archive/) | 旧版本归档索引与初代网页快照（已冻结、不进 CI） |
| [`atlas/`](atlas/) | 诸象 Atlas — Web / Expo 移动端 / Electron 桌面版，共享占卜引擎与文化内容 |

下载与发布说明：[FateQuest v4.1.0 · 二十位旅人](https://github.com/Zerong-Sun/atlas/releases/tag/v4.1.0) · [诸象 Atlas 桌面 v0.2.2](https://github.com/Zerong-Sun/atlas/releases/tag/atlas-v0.2.2) · [诸象 Atlas Android v0.1.1](https://github.com/Zerong-Sun/atlas/releases/tag/atlas-mobile-v0.1.1)。请下载发布页的运行包；Source code 是源码归档。

## 远行之书 · The Book of Far Roads（FateQuest · Godot）

**正式历史定位**　13至15世纪的亚非欧世界（1253—1453）

**英文**　Afro-Eurasia, 1253–1453

**游戏时代名称**　大旅行时代 · The Age of Great Journeys

《远行之书》是一款以13至15世纪亚非欧世界为背景的开放世界旅行叙事 RPG。

从江南的运河到撒马尔罕的集市，从波斯湾的商港到东非的珊瑚海岸，沿着商队、使节、朝圣者与水手走过的道路，探索不同的文明，结识陌生的人，书写属于自己的旅行史。

### 历史与叙事

**整个游戏在历史观上可以采用全球史的视角，在叙事上采用旅行者的视角，在时间上尊重各个文明自身的历史分期。**

1253—1453 这两百年是游戏的历史取材范围。“大旅行时代”是本作的文学称呼。各地有自己的历史时间线、纪年方式、政治变化和文化记忆。一地发生的大事，传到远方需要时间，对不同地方的人也有不同的意义。

<details>
<summary>游戏开场白</summary>

> **公元1253年至1453年。**
>
> 草原上的驿马日夜兼程，印度洋上的船只等待季风。
>
> 泉州的商人听说过遥远的非洲，开罗的学者读过来自东方的书，撒马尔罕的集市上回荡着十几种语言。
>
> 有人为黄金远行，有人为信仰远行，有人奉命出使，有人只想看看故乡之外的世界。
>
> 这是一个风帆与驼铃的时代。
>
> 而你的故事，即将开始。

</details>

[游戏定位与设计](fatequest/docs/GDD.md) · [下一阶段探索计划](fatequest/docs/EXPLORATION_PLAN.md) · [36 条远行交接表](fatequest/docs/VOYAGE_HANDOFFS.md)

**当前开发方向是二维剧情。** 从林安、马泰奥、扎西和法蒂玛中选一位，完成任一人的五城故事即可开放其余 16 人与地区出发。二十位旅人都有各自的五城故事、职业行动与个人后记。详见[新版说明](fatequest/docs/RELEASE_NOTES_v4.1.0.md)。当前有 155 个地点、301 条路线和 36 条五城故事。杭州步行与刺桐演出可[开启 3D 原型](fatequest/docs/KINSAY_WALK.md#可选的-3d-原型)。

[制作清单](fatequest/docs/STORY_PRODUCTION.md) · [末幕改稿表](fatequest/docs/STORY_ROUTES.md) · [地点图乐对照](fatequest/docs/STORY_CITY_ASSETS.md) · [小游戏与人物动画](fatequest/docs/MINIGAME_REVIEW.md) · [主线合并与旧版恢复](fatequest/docs/REPOSITORY_2026-12-20.md)

用 **Godot 4.7.1** 打开 [`fatequest/`](fatequest/)（存在 `project.godot`），F5 运行。
无头测试与门禁：

```bash
cd fatequest
godot --headless --path . --script tests/run_tests.gd   # 内核单测
node tools/validate/validate.mjs                        # 内容门禁
```

说明、GDD 与结构见 [`fatequest/README.md`](fatequest/README.md)；当前内容规模、玩法覆盖与限制见
[`fatequest/docs/STATUS.md`](fatequest/docs/STATUS.md)。

## 诸象 Atlas

Windows x64 与 macOS 13+（Intel / Apple Silicon）桌面体验版可独立运行，离线打开方法页面与文化小课；AI 功能需要联网与用户自己的 API Key。安装和构建见 [`atlas/desktop/README.md`](atlas/desktop/README.md)，项目结构与手机开发见 [`atlas/README.md`](atlas/README.md)。

Android 手机版体验包已发布；iOS TestFlight 尚未发布。原 Vercel 站点仍待登录后恢复，远程数据库未随桌面包迁移。

## 归档

- **FateQuest 旧版**：分支级提交索引、恢复命令和初代网页快照见
  [`fatequest/archive/README.md`](fatequest/archive/README.md)。
