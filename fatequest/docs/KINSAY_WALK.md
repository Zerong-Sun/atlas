# 行在 · 杭州漫游

从书案选择「杭州漫游」，以 1292 年的行路绘图者在南埠开局。新旅程会更新自动存档。如果要保留之前的进度，可先在旧旅程中手动存档，或沿原有路线抵达行在。

这里把原作中瓷筐、桥栏、香料和湖上曲子的故事放在同一个可步行的街区里。两岸街道、店铺外观、塔院、河桥和西湖水亭为故事演绎，地理尺度经过压缩。店内交易、同行和远行继续使用原有界面。

## 第一次入城

靠近瓷筐旁的秀娘，按 F 与她交谈。对话中的数字键和屏幕按钮都能选答。屏幕上的实心菱形标出三条支线的当前线索，可以随时换一条探索。

| 手记 | 走法 | 结果 |
| --- | --- | --- |
| 木刺与水线 | 在南埠找明叔，沿南岸向东查缆绳，再回桥头 | 为船家标明水线获得苏州路线，或磨平木刺收下工钱 |
| 席底的水渍 | 过拱桥到北市找乔掌柜，从胡椒铺和茶摊中间绕去后巷，再回来核账 | 分拣与称重的选择影响本地声望或银钱 |
| 迟来的第三声 | 向西到湖的北岸找阿兰，过西桥去南岸水亭听风铃，再找阿兰 | 决定把曲子弹给谁，解锁湖灯和晚曲 |

完成第三条后，在水城图里可以切换日景与掌灯，也能到水亭重听。切换光景不会推进旅途日期。每次做出支线选择时会自动保存。随存档一并保存的还有玩家位置、镜头角度和距离。

| 操作 | 按键 |
| --- | --- |
| 行走、快跑 | WASD、按住 Shift |
| 转向、调整镜头远近 | Q 左转、E 右转，右键拖动或方向键环视，滚轮缩放 |
| 对话、调查、选答 | F、数字键或鼠标 |
| 水城图和手记 | M，点击未完成的标题朝向线索 |
| 关闭面板、返回城中事务 | Esc |

## 美术与渲染

本地输出位于 `build/kinsay/`。游戏直接加载 `assets/kinsay/kinsay.glb`，玩家无需安装 Blender。

- `Kinsay.blend` 保存角色与道具。各身体部件的原点用作动作支点。模型通过 Pigment 顶点色上色。
- `Kinsay-District.blend` 保存按游戏坐标组装的静态街区、角色、四台相机和 Cycles 灯光。主要建筑按岸和构件合并。游戏里的悬浮字、招牌文字、粒子、任务逻辑与动画由 Godot 单独绘制或驱动。修改这份静态文件不会自动回写游戏。
- `Canal.png` 为 Blender 离线渲染。实机截图见 `start.png`、`meet.png` 和 `lake.png`。两种渲染使用不同的天空、材质和光源。

以下命令从 Godot 工程目录运行。重建会覆盖同名输出，手动改过的模型请先另存。Blender 使用 4.2.5 LTS，Godot 使用 4.7.1。采集实例变换和实机截图需要图形窗口。

```sh
blender -b -t 4 --python-exit-code 1 -P tools/art/kinsay/build_models.py
godot --headless --path . --import
godot --path . --script tools/art/kinsay/capture_district.gd
blender -b --python-exit-code 1 -P tools/art/kinsay/build_district.py -- render
```

## 实现和检查

- `game/kinsay/district.gd` 与 `model.gd` 建立街道、建筑、碰撞体和环境。动线和可对话位置在 `street.gd`，角色动作在 `traveller.gd`。
- `game/kinsay/walk.gd` 与 `chart.gd` 负责界面、交互和手记。剧情状态由 `core/city/kinsay_stories.gd` 查询，结算使用原游戏的 EffectExecutor。
- 中英文文本源在 `content/story/kinsay-walk/`。进入行在时可在南埠与秀娘交谈触发原有的入城事件，其他原有事件仍检查各自的触发条件。

```sh
node tools/test/run_isolated_godot.mjs tests/smoke_kinsay_walk.gd
node tools/test/run_isolated_godot.mjs --gui tests/audit_kinsay.gd
node tools/validate/validate.mjs --quiet
node tools/lore/story.mjs check
```

## 1292 年杭州的美术依据

- 人物参考大都会艺术博物馆藏[《吴兴赵氏三世人马图》](https://www.metmuseum.org/art/collection/search/40507)中赵孟頫在 1296 年所绘的部分。游戏中的明叔戴深色软巾，穿便于劳作的短袍。绘图者背竹架和包袱，携卷图。
- 秀娘与阿兰的衣缘和裙装借鉴中国丝绸博物馆[南宋镶边褙子与围裹式两片裙复原](https://www.chinasilkmuseum.com/yg/info_13.aspx?itemid=31106)。参照物早于故事年代。发髻、簪子、眉形和唇色为角色设计，无法据此确定元初杭州市民的统一装束。
- 屋檐、柱间构件与栏杆的处理借鉴故宫博物院藏[夏永《岳阳楼图》](https://www.dpm.org.cn/collection/paint/228736.html)。该画所绘为岳阳楼，画家活动年代也晚于开局。游戏中的行在城门、商铺、塔院与石桥采用虚构尺度和位置。

## 素材与授权

游戏以 [MakeHuman MPFB 核心素材](https://github.com/makehumancommunity/mpfb2/blob/master/LICENSE.md)的基础网格和年龄、性别形态作为头部起点。截取头颈网格，以双眼中心为基准缩放，保留四种形态在 `tools/art/kinsay/heads.json.gz`。原始数据来自版本 `232321450cb8f1090efb30dd70465c6749dc94d6` 中的 `src/mpfb/data/3dobjs/base.obj` 和 `src/mpfb/data/targets/macrodetails/asian-{male,female}-{young,old}.target.gz`。五官着色、须发、妆容、服饰与配件由 Blender 脚本构建。

以下为 [Poly Haven 的 CC0 素材](https://polyhaven.com/license)，原始贴图放在 `assets/kinsay/scans/`。材质纹理提供表面细节，拍摄地点与杭州史实无关。

| 用途 | 资源 | 作者 |
| --- | --- | --- |
| 石板路 | [Monastery Stone Floor](https://polyhaven.com/a/monastery_stone_floor) | Amal Kumar |
| 驳岸和桥身 | [Japanese Stone Wall](https://polyhaven.com/a/japanese_stone_wall) | Charlotte Baglioni、Dario Barresi、Rico Cilliers |
| 木料 | [Rough Wood](https://polyhaven.com/a/rough_wood) | Rob Tuytel |
| 墙灰 | [White Plaster Rough 01](https://polyhaven.com/a/white_plaster_rough_01) | Rob Tuytel |
| 屋瓦 | [Grey Roof Tiles](https://polyhaven.com/a/grey_roof_tiles) | Rob Tuytel |
| 织物 | [Rough Linen](https://polyhaven.com/a/rough_linen) | colormass、Rico Cilliers |
| 日景天空 | [Kloofendal 48d Partly Cloudy](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) | Greg Zaal、Jarod Guest |
| 黄昏天空 | [Qwantani Sunset](https://polyhaven.com/a/qwantani_sunset_puresky) | Greg Zaal、Jarod Guest |
