# 远行之书 · 商店美术

两张底图由内置 imagegen 生成。港湾、帆船与手记取自游戏意象，人物为原创旅人。横幅和竖幅使用同一张[背景画](river.png)重新构图，图标为[书页上的帆船](../../../assets/art/fatequest.png)。标题由本机字体渲染，未将字体文件加入发行包。游戏内图标已设置，安装程序和正式签名另验。

在 macOS 的 fatequest 目录运行下列命令，生成本地商店候选图与实机截图。标题排版使用宋体和 Georgia。主视觉为插画，截图全部来自游戏窗口。输出放在 `build/p2-20261220/`。

```sh
swift tools/steam/store_art.swift
node tools/steam/check_assets.mjs
node tools/test/run_isolated_godot.mjs --gui tests/capture_steam.gd
```

按 [Steamworks 图形资产清单](https://partner.steamgames.com/doc/store/assets)准备横幅、主胶囊、小胶囊、竖胶囊、库封面、库背景、透明标识、页面背景、快捷图标与社区头像。库横幅沿用 header.png。主视觉为 1672 像素宽，库背景由它裁切放大，正式上架前应复看高分屏清晰度。十张 1920×1080 实机画面中，优先使用 01、02、03、05、06，保留其余画面供内部比对。

## 素材复核范围

- 逐张校验 78 张塔罗源文件与 78 张运行图的清单指纹、来源链接及证据字段。[来源清单](../../../assets/decks/tarot/DECK_MANIFEST.json)保留逐张说明。
- 试玩构建排除原书、创作稿、雷诺曼扫描图、星骰图标、旧牌组与塔罗扫描源图。保留现有替代显示。保留 [Godot 声明生成器](../../../tools/steam/notices.gd)、[音乐来源](../../../assets/audio/THIRD_PARTY_CREDITS.md)与塔罗来源说明。
- [书籍记录](../../../assets/books/SOURCE_NOTES.md)仍有译本证据待核实。五张阅读卡片的程序检查覆盖已记录的引用锚点。另须编辑核对改编和引用范围，复审生成内容说明、字体与音乐使用依据。文件指纹只能确认来源记录和内容一致性。商用权利与平台审核仍待确认。

## 底图生成指令

Create a finished wide landscape 16:9 full bleed artwork for an original historical narrative video game cover. A striking 2D brush and gouache painting, Chinese illustrated travel journal around 1300, warm pearly paper, dark indigo, peacock teal, brilliant apricot light, fine broken gold accents and delicate ink linework. Bold iconic silhouette. On the RIGHT third a young adult Chinese woman traveler wearing an indigo cloak and a flowing red scarf, dark hair in tied topknot, seen from behind in three-quarter profile, holds an open ivory travel notebook and looks out to the left over a magnificent winding waterway. Directly in front of her, a Chinese sailing junk with weathered flame-orange batten sails moves toward a luminous, hazy port town of golden rooflines, mountains and small flying swallows. A red silk bookmark trails from her book curling like the great river. The LEFT 45 percent is mostly calm cool DARK TEAL negative space made of layered silhouettes of misty rocky mountains above tranquil dark sea, for a title we will overlay later. Every important subject on the right stays within middle 60% vertically. No text no symbols no lettering no stamps, no borders, no modern objects, no watermark. Painterly fine crafted premium editorial cover, no 3D.

An original beautiful high contrast graphic app icon design for a historical Chinese narrative game. Square edge-to-edge solid inky deep teal background with extremely subtle grain. One simple bold centered cream and gold icon of an open travel book where the pages flow into stylized waves, one bright orange batten junk sail rising out of the center of the book and a small golden sun disk to the upper left of the sail. Warm red ribbon bookmark. Strong clean silhouette at very small sizes. Flat woodblock print with restrained gouache texture and harmonious elegant proportions. Icon fills 83 percent of square. No rounded corners or border or surrounding shadows, no words no letters or numbers, no characters, no tiny details.
