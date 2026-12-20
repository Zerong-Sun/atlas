/** 给 78 张牌各配一个生活场景，帮助读者把图像和自己的问题联系起来。 */
const MAJOR: Record<string, string> = {
  fool: "旅人背起轻行囊走到陌生路口，先看看脚下再迈第一步",
  magician: "手艺人把桌上的几样工具摆好，选一件今天就能完成的事",
  "high-priestess": "守门人听见门后有声音，没有急着推门，先留意遗漏的线索",
  empress: "园丁每天浇一点水，让花圃有时间长出自己的模样",
  emperor: "建屋者先画梁柱和边界，才请大家一起动工",
  hierophant: "学徒照着旧书学会一套手法，再问它为何这样做",
  lovers: "两人站在分岔路口，先说清彼此真正重视什么",
  chariot: "车夫握住两条缰绳，把奔向不同方向的力量拉回同一条路",
  strength: "驯兽者放轻声音，耐心比一时用力更能让伙伴安定",
  hermit: "夜路上的人举起小灯，退后一步才看清地图",
  wheel: "转轮来到新的刻度，摊主调整货架迎接不同的人流",
  justice: "仲裁者把两边的记录摊开，先核事实再下判断",
  "hanged-man": "修桥人暂停敲打，从桥下换个角度发现松动的木楔",
  death: "园丁拔去枯枝，腾出的土地终于能播下新种",
  temperance: "调茶人一滴一滴加水，试出两种味道合适的比例",
  devil: "旅人发现绳结只是松松地绕着手，先承认自己为何一直没解开",
  tower: "旧墙倒下后，屋主先保护人和物，再找出地基的裂缝",
  star: "雨后有人在院里接水，慢慢恢复修补家园的信心",
  moon: "夜行人看见远处模糊的影子，等天亮再决定该不该走近",
  sun: "晨光照进工坊，成品的优点与瑕疵都清楚可见",
  judgement: "钟声响起，旅人翻看旧日笔记，决定这次如何回应邀请",
  world: "长途归来的织工缝好最后一针，把整幅布展开",
};

const MINOR: Record<string, Record<string, string>> = {
  wands: {
    ace: "木匠捡起一段新木料，在上面画出第一条线",
    two: "她站在工坊门口，手里是两份邀请，桌上摊着两张行程表",
    three: "第一批陶器烧成了，师傅请邻居来看看能不能用",
    four: "修屋的人放下梯子，和帮忙的朋友在院里吃了顿饭",
    five: "五个人抢着说方案，最安静的学徒把不同意见记在板上",
    six: "年轻画师抱着作品回来，街坊在门口为她鼓掌",
    seven: "摊主守着最后一张空桌，向后来的人说明自己留它做什么",
    eight: "驿站一早收到好几封信，跑腿的人排好顺序逐封送出",
    nine: "守夜人换过一次灯芯，天快亮时仍坐在门边留意动静",
    ten: "木柴堆得比肩还高，搬运的人喊来同伴，一人抱走一半",
    page: "学徒第一次点炉火，拿着笔记向师傅问火候",
    knight: "骑手听见开市的钟声，系紧行囊便向城门出发",
    queen: "工坊主人把炉火调稳，腾出一张桌子让新人试手",
    king: "老匠人定下交货日，把每个人要做的工序写在墙上",
  },
  cups: {
    ace: "茶壶刚沏好，主人给来访的朋友倒了第一杯",
    two: "两位多年未见的朋友举杯，问起彼此这些年的生活",
    three: "三个人在厨房挤着洗菜，边做饭边商量周末的聚会",
    four: "她坐在河边喝茶，听到邀请时先让自己安静一会儿",
    five: "宴席散后，主人看着打翻的杯子，也看见桌上还留着两杯茶",
    six: "老友从箱底翻出一只小杯，想起小时候一起过的节日",
    seven: "菜单上有七种甜点，她想了半天，最后问自己今天想吃什么",
    eight: "夜里收拾行李的人留下一张字条，把未说完的话写给家人",
    nine: "一桌饭终于上齐，做菜的人也坐下来尝了一口",
    ten: "雨停后全家在院里摆桌，孩子挨个给长辈添水",
    page: "年轻人捧着一封道歉信，在门口练习第一句话",
    knight: "送信人骑过桥，怀里那封邀请被他护得平平整整",
    queen: "她听朋友讲完难处，给两人续了茶，也说出自己的感受",
    king: "父亲在争执后叫大家坐下，每个人都把话说完",
  },
  swords: {
    ace: "书记员把一张含糊的告示重写一遍，关键日期终于清楚了",
    two: "两份意见放在桌上，她合起眼休息片刻，回来继续读",
    three: "收到拒信的人坐了很久，后来把想说的话写进日记",
    four: "连夜工作的翻译关上书本，留到清晨再校最后一页",
    five: "争论赢了的人走出会议室，才发现同伴已经先走了",
    six: "一家人坐船过河，旧屋渐渐远去，箱子里装着要带走的书",
    seven: "有人把没说出口的计划写在纸上，琢磨什么时候该开诚布公",
    eight: "她把待办事项贴满墙，朋友帮她先取下今天能办的三张",
    nine: "半夜醒来的人点灯写下烦恼，天亮时知道该找谁谈谈",
    ten: "争执拖得太久，大家把会议停下，约好明天重新开谈",
    page: "实习记者带着本子去采访，第一题问的是事情发生的时间",
    knight: "信使一路赶到城门，喘着气把消息交到该听见的人手里",
    queen: "编辑划去多余的句子，把作者最想说的话留在纸上",
    king: "仲裁者听完双方陈述，照记录逐项说明自己的决定",
  },
  pentacles: {
    ace: "园丁从袋里倒出一把种子，挑了一小畦土开始试种",
    two: "店主一手记账、一手接货，在忙乱中重新排好当天的顺序",
    three: "泥瓦匠、木匠和屋主站在新墙前，商量窗该开在哪里",
    four: "攒钱买书的人把零钱数好，给自己留出下周的饭钱",
    five: "风雪里的两人走进邻里开的热食铺，终于吃上一碗汤",
    six: "收成好的农户分出几筐菜，也问邻居明年想种什么",
    seven: "果树长到人高，园丁扶着枝条，估算还要等几个季节",
    eight: "学徒一遍遍磨同一把刀，直到刃口能平稳地切纸",
    nine: "她巡视自己种的菜园，摘下第一颗成熟的番茄",
    ten: "祖孙一起翻家里的旧账本，讲起第一间铺子怎样开起来",
    page: "年轻人领到第一笔工钱，在小本子上写下要存的数目",
    knight: "送货人按时走同一条路，记得每户院门该往哪边推",
    queen: "她把花盆移到有光的窗边，顺手替家人备好晚饭",
    king: "老店主把钥匙交给接班人，陪他逐项清点货架",
  },
};

function cardScene(id: string): string {
  return MAJOR[id] ?? (() => {
    const [suit, rank] = id.split("-");
    return suit && rank && MINOR[suit]?.[rank] ? MINOR[suit][rank] : "有人停下来，仔细看看眼前发生的事";
  })();
}

export function getTarotCardStory(id: string, name: string, reversed = false): string {
  return `${cardScene(id)}。抽到${name}${reversed ? "逆位，可以想想故事里的哪一步卡住了，或走得太急了。" : "，看看故事里的哪个动作，与你眼前的事最贴近。"}`;
}

export function buildTarotSpreadStory(cards: Array<{ id: string; name: string; position: string; reversed: boolean }>): string {
  if (!cards.length) return "";
  const first = cards[0]!;
  const middle = cards[Math.floor(cards.length / 2)]!;
  const last = cards[cards.length - 1]!;
  if (cards.length === 1) return `「${first.position}」翻开的是${first.name}。${getTarotCardStory(first.id, first.name, first.reversed)}今天可以从哪一步开始？`;
  if (cards.length === 2) return `「${first.position}」翻开${first.name}：${cardScene(first.id)}。「${last.position}」接着出现${last.name}：${cardScene(last.id)}。两幅画面之间，事情发生了什么变化？`;
  return `从「${first.position}」的${first.name}说起：${cardScene(first.id)}。故事走到「${middle.position}」，${middle.name}带来另一幅画面：${cardScene(middle.id)}。末尾的「${last.position}」是${last.name}：${cardScene(last.id)}。把三处画面连起来，哪一处最像你现在的处境？`;
}
