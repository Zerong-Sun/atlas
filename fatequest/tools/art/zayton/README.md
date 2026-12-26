# 刺桐港 · 场景制作与核对

以工作区的 [刺桐港修订说明](../../../docs/narrative/zayton.md) 和事件表为准。主菜单快捷开局使用 1292 年商人，到港时进入原有的入城事件。常规旅行到达刺桐也使用这些镜头。港区图与列表按相同的条件生成，演出层不修改奖励、时间或事件队列。

## 场景依据

- [泉州市政府对江口码头的介绍](https://quanzhou.gov.cn/lyb/lytj/rmjdtj/202202/t20220224_2699962.htm)说明内港与古城、出海口的水陆转运关系。石岸、登船踏步、近岸小舟和外侧海舶据此分层。港区图由同一模型的俯瞰相机生成，街巷距离经过压缩，方位和店址不作考古坐标使用。
- [泉州海外交通史博物馆资料](https://www.mnwhstq.com/szzy/qzwszlqwk/201608/t20160816_106956.htm)记载后渚宋船残体及多桅结构。[泉州晚报对复原尺度的介绍](https://www.qzwb.com/gb/content/2024-05/10/content_9051593.htm)提供三桅、长约 34 米的参照。模型表现外壳及帆装，舱内分隔未复原。
- 旅行者记载跨越不同年代。汤铺、画铺、番坊、货栈和庙前摊位为叙事组合。天妃庙沿用剧本称呼，模型未复制现存建筑。人物改用下列 CC0 网格，杭州工程只提供舟、树、灯与篮具。人物衣饰、表演和摊位均为美术推演。其他年代也沿用这套场景。
- 胡椒按 10、44、46 分组，裂碗刻痕、画像断眉和红筊分别对应不同场次。画铺只在玩家选择追查或主动去访时进入。

## 南市与表演

在港区图或地点列表中进入南市，沿街可看袖舞、听哼唱、在胡饼摊买饼和橘子、到绸铺看织纹。街市的绸铺可自由参观，番坊保人的剧情仍从原本的地点进入。食物当场吃完，只扣银钱，不消耗旅途天数，也不增加货舱物品或体力。售价为游戏创作。

默认展示静帧。启用 `FQ_3D=1` 后，舞者、歌者由 Godot 在透明三维视口中绘制。肩肘、衣袖、腰、下摆和头部按局部坐标移动，演员共用一个原始网格，动作和服装配色不同。乐曲《回袖》《候潮》各 24 秒，均由 music.py 生成。后者用共振峰合成无词哼唱。两曲和动作都是新创作，没有古曲或舞谱复原的主张。

## 原始资产及授权

清单及 SHA-256 见 source/cc0/manifest.json。每个 Mint 资产页的许可均涵盖模型及内嵌贴图，按 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) 使用。来源模型为静态网格，未附历史考证。剧中人物均为虚构。

- [汉服女子](https://mint.gg/free-3d-models/chinese-woman-in-hanfu)用于汤铺、街市及表演。阿禾改为青绿色衣裙，调整肩袖和前臂。运行时的 performer.glb 为未修改的副本。
- [男士唐装模型](https://mint.gg/free-3d-models/chinese-man-in-tang-suit)仅保留头颈，删除原服装，另制交领袍、巾帽、腰带和鞋。
- [僧人](https://mint.gg/free-3d-models/buddhist-monk-in-orange-robe)和[外来商旅底模](https://mint.gg/free-3d-models/afghan-man-in-perahan-tunban)用作远景群像。其服饰不能用作元代泉州身份或服制的证据。
- [Poly Haven 许可](https://polyhaven.com/license)下的 CC0 材质使用 1K JPG 色彩、粗糙度和 OpenGL 法线图。来源为 [Rough Wood](https://polyhaven.com/a/rough_wood)、[Rock 04](https://polyhaven.com/a/rock_04)、[Rock Surface](https://polyhaven.com/a/rock_surface)、[Rough Linen](https://polyhaven.com/a/rough_linen) 和 [Quatrefoil Jacquard Fabric](https://polyhaven.com/a/quatrefoil_jacquard_fabric)。石板用岩石纹理，街面石缝、回纹和花绸金线由网格构成。

## 重建

在 fatequest 目录，用 Blender 4.2 LTS 运行以下命令。已有 build/kinsay/Kinsay.blend 时可跳过第一步。

```sh
blender -b -P tools/art/kinsay/build_models.py
blender -b --python-exit-code 1 -P tools/art/zayton/port.py -- all
python3 tools/art/zayton/music.py  # 需 NumPy
godot --headless --import
node tools/test/run_isolated_godot.mjs --gui tests/smoke_zayton_port.gd
node tools/test/run_isolated_godot.mjs --gui tests/smoke_zayton_market.gd
```

生成的 tools/art/zayton/source/Zayton.blend 保留相机、可编辑网格和程序材质。将 all 换成 draft all 可在 build/zayton 下试渲。正式镜头保存在 assets/zayton。Godot 展示 Cycles 静帧，按剧情换景，地图可选点。城市采用点选切换地点，未实现实时自由行走和对白口型捕捉。
