# 《远行之书》Steam 首发执行单

内部方案。未开通 Steamworks，未订价、付款、提交审核、开放报名或出售。下列内容按 2026 年 12 月 16 日查阅的页面整理，后台实际条款优先。

## 选择账号和发行方式

建议由实际持有发行权的人或公司直接发行，第一轮用 Steam Playtest，首发先做 Windows 买断版。若个人持有发行权并符合平台要求，按 [Steamworks 入驻说明](https://partner.steamgames.com/doc/gettingstarted/onboarding?l=schinese) 填本人法定姓名和 Sole Proprietorship。若公司持有，则以公司作为签约及收款主体。商店展示名可以单独考虑，别把工作室昵称当法定姓名。请在官方站点亲自核实收款人、税务信息和协议。不要在聊天、版本库或脚本中保存密码、银行信息或密钥。

1. 在 [Steam Direct](https://partner.steamgames.com/steamdirect) 开始入驻。每个产品的应用费为 100 美元或当地等值。按[费用说明](https://partner.steamgames.com/doc/gettingstarted/appfee)，费用不退款，达到 1,000 美元调整后总收入后随付款返还。首款正式发行要考虑缴费后 21 天等待期和至少两周公开即将推出页面，两项分别检查。另留出身份核验和审核周转时间。
2. 建立基础游戏，准备中英文商店页与内容调查。候选截图取自 build/p2-20261220/screens 的 01、02、03、05、06。[标题、胶囊和库图](art/README.md)已产出候选版。提交前复核当前文案、图片和审批状态。原计划参照[图像规格](https://partner.steamgames.com/doc/store/assets/standard)。建议先做 920×430、462×174、1232×706、748×896 像素四个版式，再按后台补齐库图与图标。
3. 建立关联 [Steam Playtest](https://partner.steamgames.com/doc/features/playtest)。仅在批准后将选定试玩版本上传到对应的测试应用。配置 Windows 64 位启动文件 FateQuest.exe，Mac 包仅供内部验证，未签名或公证。先由开发者用 Steam 客户端安装、检查中英文和读档，再启用有限报名。公开商店页与 Playtest 启用时间以审核和后台状态为准。没有现成社群时，放一条中文试玩公告，在公开开发日志附商店链接。Steam 自然流量不保证招满。
4. 单独建立正式版构建，重新核对评级、内容调查、商店图片、安装目录、授权、存档迁移和平台实测。测试构建不能直接当作正式版发行。

## 定价假设

建议首轮测试免费，正式版美元基价 9.99，人民币候选价 48 元，第二个研究价位为 38 元。暂不承诺折扣。参照访问时美区商店所见的 [Roadwarden](https://store.steampowered.com/app/1155970/Roadwarden/) 10.99 美元与 [80 Days](https://store.steampowered.com/app/381780/80_Days/) 12.99 美元。参考点反映叙事旅行游戏的标价，不代表本作的销量或支付意愿。

先收集开放式愿付价格，不给试玩者展示上述锚点。首批验证能否理解路线、觉得选择有效、愿不愿意回来，再讨论定价。若玩家主要因重复或缺钱而退出，优先修复体验。其他区域先在 [Steam 定价工具](https://partner.steamgames.com/doc/store/pricing) 查看建议，逐区核对。只选择有发行权、满足当地发行条件且能提供支持的地区。简体中文支持与中国大陆发行资格分别核查。

## 发布前资产检查

- 游戏内的文字和图像包含开发期 AI 辅助生成内容。按[内容调查](https://partner.steamgames.com/doc/gettingstarted/contentsurvey)如实申报。仓库早期 AI_USAGE.md 的人工检查记录只适用于对应批次。新剧情仍待玩家与编辑验收。
- 试玩构建移除了内部原书与编辑稿、旧塔罗图和扫描源文件，暂不带雷诺曼扫描牌面与星骰图标。相关占问界面走现有符号或人物图替代路径。不要将素材网站收录等同于商业授权。核对 assets/decks/LENORMAND_ATTRIBUTION.md 和 assets/astrodice/ATTRIBUTION.md，取得证明或更换素材后再恢复。
- Godot 与第三方声明随包交付。音频核对 assets/audio/THIRD_PARTY_CREDITS.md，塔罗逐张来源见 assets/decks/tarot/DECK_MANIFEST.json。原书不随包发行仍需核查游戏内译文、插画和相关衍生内容。详细核查依据保留在 assets/books/SOURCE_NOTES.md。没有作出整体权利清理完成的结论。
