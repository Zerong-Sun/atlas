# 小游戏中的馆藏图像

五张图取自 [克利夫兰艺术博物馆开放馆藏](https://www.clevelandart.org/open-access)。下载时逐件核对馆方的 `share_license_status` 均为 CC0。文件名使用馆藏号，保存馆方 web 版 JPEG。故事画页、桌布与牌背由游戏在绘制时取局部，运行时无需联网。

| 游戏中的位置 | 藏品与馆方年代 | 馆方图像 |
|---|---|---|
| 忽鲁谟斯，珠商女儿的双鸟图样 | [《动物之益》波斯文抄本插图，伊儿汗时期，马拉盖，约 1300 年](https://www.clevelandart.org/art/1945.382.a) | [1945.382.a](https://openaccess-cdn.clevelandart.org/1945.382.a/1945.382.a_web.jpg) |
| 威尼斯，船夫母亲织的绸 | [Silk and Gold Textile，意大利，1360–1400 年](https://www.clevelandart.org/art/1942.1078) | [1942.1078](https://openaccess-cdn.clevelandart.org/1942.1078/1942.1078_web.jpg) |
| 刺桐，船工指向的帆影 | [方从义，Landscape Ink-Play，元代，14 世纪](https://www.clevelandart.org/art/1982.34) | [1982.34](https://openaccess-cdn.clevelandart.org/1982.34/1982.34_web.jpg) |
| 杭州，搬仓开场与交工 | [赵雍，Fishermen-Hermits in Stream and Mountain，元代，14 世纪](https://www.clevelandart.org/art/1997.93) | [1997.93](https://openaccess-cdn.clevelandart.org/1997.93/1997.93_web.jpg) |
| 研习馆，塔罗牌背 | [Silk with Dogs and Birds amid Vines，意大利，1350–1400 年](https://www.clevelandart.org/art/1977.14) | [1977.14](https://openaccess-cdn.clevelandart.org/1977.14/1977.14_web.jpg) |

图像用于呈现地域风格，部分器物晚于旅程开局。港口故事、委托和人物为虚构，不能据此推断藏品的流传地点或画中地点。研习馆的[牌面另见牌库记录](../decks/tarot/SOURCES.md)。

## 手稿桌面

[atelier](atelier) 中的 16 张透明 SVG 是为本作绘制的器物与边饰。釉砖、秤、玉石和茶箱按交互需要分件，形制和纹样均为游戏创作。城市底图沿用本作各地城景。运河水面叠加上表的赵雍画页和地图水纹。题花、纸张、墨色参见[界面修订指南](../../docs/UI_REVISION_2026-12-21.md)。

研习沿用 [unified](../art/lessons/unified) 的六处场景、九位导师和三组器具图集，按图集坐标取出符号。人物纸底与城景边缘由[着色器](../../game/shaders/miniature.gdshader)在绘制时淡出，未覆盖原画。物件的遮挡、投影与旋转使用二维分层。骨骰掷出时按立方体各面投影，塔罗翻出时按牌面两边的远近计算透视。

## 桌边人物

九位导师使用游戏内 [unified 原画](../art/lessons/unified/)作为各自半身模型的色彩来源。四位对手从原有角色插画选取衣着、姿势和笔触参考，造型记录存于 [sitters.py](../../tools/art/tables/sitters.py)。下表仅用于小游戏，保留原有剧情人物映射。

| 对手 | 游戏内造型参考 | 桌边细节 |
|---|---|---|
| 里亚尔托船夫 | [海港工人](../art/npc-dock-chr.webp) | 缆绳与货钩 |
| 刺桐船工 | [港口船工](../art/npc-dock-mazu.webp) | 竹杠与绳圈 |
| 忽鲁谟斯珠商 | [书吏](../art/npc-scribe-isl.webp) | 依婚冠情节给瓷罐加一串渐变大小的珍珠 |
| 大不里士绸市经纪 | [通译](../art/npc-job-translator-isl.webp) | 卷面展示以本页馆藏 1942.1078 为材质的绸样 |

## 小游戏配乐

32 项小游戏用 17 份公开授权的录音剪成 34 段。三船骨骰在三个港口各有一段。每段取自一份连续录音，按乐句做淡入、淡出和留白。人声和桑图尔扬琴另加了少量空间回响。录音保留原速和原有的强弱变化。6 种动作音继续使用[原脚本](../../tools/score_minigames.py)生成的音效。

《酒狂》用 Charlie Huang 按 1425 年《神奇秘谱》演奏的版本，《平沙落雁》采用 1868 年《蕉庵琴谱》版本。还有后世欧洲乐谱、现代演奏与 Frank Schröter 的现代作品。曲目按情境选用，年代跨度大，不代表旅程开局时的当地实况。

- [逐曲署名、原始页面与各版 CC BY 许可](../audio/THIRD_PARTY_CREDITS.md#minigame-performances)随发行包的 Attribution.txt 一起提供。
- [选段清单](../../tools/audio/recitals.json)记录各曲起止秒数、来源和输入文件的 SHA-256。已有素材的音频提取说明在 tools/audio/samples 各乐器目录的 PERFORMANCES.json。
- 将选用的原始音频按清单命名并放到 build/recitals，在 fatequest 目录执行 `python3 tools/audio/render_recitals.py`。需要 NumPy 和带 libvorbis 的 FFmpeg 7，可用 FFMPEG 环境变量指定程序。脚本校验输入文件并测量每个成品的响度、真峰值及响度范围。
