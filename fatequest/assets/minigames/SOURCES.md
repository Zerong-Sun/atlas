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

[配乐生成脚本](../../tools/score_minigames.py)按音高、时值、包络和泛音合成 34 首循环曲及 6 个动作声。曲调是为角色和玩法编写的现代创作，未使用外部采样。
