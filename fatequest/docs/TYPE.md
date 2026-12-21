# 远行字样册 · Far Roads 1.0

[中英实机字样](../build/type/type/specimen.png) · [离线试字](../build/type/Try-Far-Roads.html) · [中文开卷](../build/type/folio/cover.png) · [英文开卷](../build/type/type/english-cover.png)

## 两支笔

**卷首 Quill** 用在书名、城市、人物姓名、事件题目和货名。中文以行楷的提按代替强调横细竖粗的宋体结构。英文保留宽笔尖的起收和衬线。大字里让手势更明显，小标题里保留笔画间的空隙。书名按主语言排在第一行，另一种文字缩小放在下一行。

**行记 Journal** 用在对白、旅记、书摘、地图、菜单、按钮和交易数字。中文取疏朗的手写楷体，英文选人文衬线字。普通界面 16、正文 17、剧情正文 19、标题 30，继续响应游戏三档字号。数字 0–9 的字宽统一为 450/1000 em，便于核对货价。两套字体都把中文、英文和常用标点放进同一个字库，共用基线与行高。超出收字范围的内容允许系统字体补位。

## 手绘与改编

- 「远行之书」四字单独勾画轮廓。「远」的捺有短尾和长尾两种写法，只有后接「行」才启用长尾。停笔、挑锋与左右重心的差别来自字形自身，同一句话每次排版都保持稳定。
- 英文题字重画大写 F 和 R。R 的斜腿低过基线。为 Book 的两个 o 加了相接的双圈，右圈略收小。保留原拉丁字体的 Th、st、ct、fi 等组合，正文使用更克制的连字。试字页可切换 OpenType liga 比较两种状态。
- 补绘沙漏、下三角和菱形标记。题字还调整了汉字字面和倾斜角度。行记使用 Alegreya 495 字重的静态实例，配等宽齐线数字。
- 这两套是项目定制的开放字体衍生版。新绘部分与字库合成工具分别见 [far_roads_lettering.py](../tools/ui/far_roads_lettering.py) 和 [build_far_roads_fonts.py](../tools/ui/build_far_roads_fonts.py)。

## 来源与授权

| 使用位置 | 上游文件 | 主要用途 |
|---|---|---|
| 卷首 | [MaShanZheng-Regular.ttf](https://github.com/google/fonts/tree/main/ofl/mashanzheng) 2.003 | 行楷底字 |
| 卷首 | [Almendra-Regular.ttf](https://github.com/google/fonts/tree/main/ofl/almendra) 1.004 | 英文题字与原有连字 |
| 行记、卷首补字 | [LXGWWenKai-Regular.ttf](https://github.com/lxgw/LxgwWenKai/releases/tag/v1.530) 1.530 | 中文正文与补充字符 |
| 行记 | [Alegreya[wght].ttf](https://github.com/google/fonts/tree/main/ofl/alegreya) 2.009 | 拉丁字母、数字与字距 |

两款字体采用新的家族名称 Far Roads Quill、Far Roads Journal，按 [SIL Open Font License 1.1](https://openfontlicense.org/open-font-license-official-text/) 发布。保留四份原始授权及署名。分发时请将 assets/fonts 下四份 *-OFL.txt 与字体一起保留。游戏资源包通过 export_presets.cfg 收录这些文件。试字页的飞鸟出自克利夫兰艺术博物馆[《动物之益》1945.382.a](https://www.clevelandart.org/art/1945.382.a)。

## 增补与复验

现有字库覆盖 GB 2312 的 6,763 个汉字、基础拉丁文、Latin-1 可印字符、拉丁扩展 A、① 到 ⑳，以及构建时两份本地化表和游戏脚本中额外出现的字符。没有收录所有繁体与扩展区汉字。新增内容时先运行字样测试。需要补字时准备上表中的四个原始文件，按构建脚本中的 SHA-256 校验版本。日常运行游戏直接加载 TTF，无需安装到系统。

在 fatequest 目录执行以下命令。字体构建只在修改轮廓或增加收字时需要。

```sh
python3 -m pip install fonttools==4.60.2
python3 -B tools/ui/build_far_roads_fonts.py /path/to/upstream
godot --headless --import
export FATEQUEST_AUDIT_OUTPUT="$PWD/build/type"
node tools/test/run_isolated_godot.mjs --gui tests/audit_type.gd
node tools/test/run_isolated_godot.mjs --gui tests/smoke_folio.gd
FATEQUEST_AUDIT_PHASE=after node tools/test/run_isolated_godot.mjs --gui tests/audit_ui_screens.gd
node tools/test/run_isolated_godot.mjs --gui tests/audit_illuminations.gd
```

Godot 4.7.1 / macOS 实测。两套字库逐字检查中英文文本，检查数字宽度、封面行数及实际剧情字体。四组实机检查共 95 张，包含 960×640 紧凑布局、英文大字号、六地城市、封面和正文。macOS 资源包已验证收录两款字体与四份授权。70 个冒烟脚本均有通过记录。地图过场在并发运行时有一次超时，随后单独连续三次通过。未在 Windows、Linux 设备上实测字形渲染。
