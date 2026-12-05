extends RefCounted
## name, width, height, interval, value, decay, floor, unlock month, effect
const CROPS := {
	"greens":["青菜",1,1,2,10,1,5,1,""],
	"soy":["大豆",1,1,2,5,1,3,1,"四邻作物每次收获 +5"],
	"wheat":["小麦",1,1,2,9,1,5,1,"干旱 +3，雨与暴雨 −2"],
	"radish":["萝卜",1,1,4,5,2,1,1,"每种在场作物 +5，最多 +25"],
	"potato":["土豆",1,1,2,10,1,7,2,"40% 概率当次翻倍"],
	"corn":["玉米",1,2,2,24,2,8,2,"收获附带秸秆，补充饲料"],
	"carrot":["胡萝卜",1,2,2,8,1,5,2,"每个其他胡萝卜 +5，最多 +20"],
	"cotton":["棉花",1,1,4,12,1,8,2,"收获附带可加工或出售的棉花原料"],
	"rice":["大米",1,1,2,10,1,5,3,"收获附带米糠，补充饲料"],
	"vetch":["紫云英",1,1,2,7,1,2,3,"左右两格的作物免疫递减"],
	"pumpkin":["南瓜",2,2,3,70,6,25,3,"占 4 格，单次收成高"],
	"chili":["辣椒",1,1,5,5,2,1,3,"每个四邻作物 +5，最多 +25"],
	"tea":["茶",2,2,3,50,5,20,4,"全场没有其他种类作物时 +60%"],
}
## name, width, height, interval, payout, unlock month, effect
const ANIMALS := {
	"chicken":["鸡",1,1,10,150,2,"出栏额外获得一枚鸡蛋"],
	"sheep":["羊",2,1,14,260,2,"每生长 4 天产出羊毛"],
	"pig":["猪",1,2,15,300,3,"每种在场作物让出栏 +15，最多 +60"],
	"cow":["牛",2,2,20,600,4,"每 5 天产牛粪，可当肥料"],
}
## name, interval, unlock month, effect
const FACILITIES := {
	"workshop":["加工台",0,1,"四邻棉花、羊毛、棉布售价 +40%"],
	"loom":["纺织机",5,2,"每周期用 2 棉花和 1 羊毛织成售价 150 的棉布"],
	"barn":["谷仓",0,2,"在场至月末，下月市场四选一"],
}
const TOOLS := {
	"fertilizer":["肥料",0,1,"缩短目标作物 1 天，每株有使用上限"],
	"fodder":["草料",5,1,"点击入库：动物饲料 +12，由存栏动物每日取食"],
	"fatten":["育肥散",0,2,"动物推进一半生长，每只限用一次"],
	"pesticide":["杀虫剂",6,2,"免疫接下来 2 次虫灾"],
	"herbicide":["除草剂",10,2,"目标及左右格的作物免疫 3 次递减"],
	"intercrop":["套种图册",10,3,"目标作物收获或动物出栏时，每个相邻作物格 +40，最多 4 个"],
	"abacus":["算盘",12,3,"本月剩余时间所有售价 +8%，效果不叠加"],
	"hoe":["锄头",8,3,"铲除作物并开放原地补种，需有备用作物"],
	"sickle":["镰刀",10,4,"立即按当前进度收一茬，再重新计时"],
}
const STYLES := {
	"crop":["作物种植","反复收获，高专精可延缓递减",["greens","greens","fertilizer"],["industry"]],
	"animal":["畜禽养殖","出栏后轮转空格，扩大养殖协同",["chicken","sheep"],["welfare"]],
	"mixed":["种养结合","种粮供饲料，作物靠近动物增收",["corn","chicken","fertilizer"],["industry","welfare"]],
	"trade":["加工贸易","棉花和羊毛织布，加工台提高售价",["workshop","cotton","cotton","sheep"],["market"]],
}
const LINES := {"infra":"基建","industry":"产业","market":"市场","welfare":"民生"}
const LINE_REWARDS := {
	"infra":"2 张售价 +5% · 3 张 +10%、少用饲料",
	"industry":"2 张作物 +10% · 3 张 +20%",
	"market":"2 张加工产物 +15% · 3 张 +30%",
	"welfare":"2 张出栏 +10% 并领道具 · 3 张 +20%、每月免费选牌 +2",
}
## name, line, rare, effect
const DEVELOPMENTS := {
	"bus_station":["修葺车站","infra",true,"所有售价 +10%"],
	"road":["水泥路","infra",false,"所有售价 +6%"],
	"bus":["通村班车","infra",false,"每天 +2 金币"],
	"lights":["路灯","infra",false,"每天 +3 金币"],
	"rail":["铁路支线","infra",true,"所有售价 +20%，每月免费选牌 −1"],
	"seed_station":["良种站","industry",false,"作物收益基准 +1"],
	"machine_station":["农机站","industry",false,"大于 1 格的作物收益 +15%"],
	"greenhouse":["大棚","industry",true,"1×1 作物收益 +20%"],
	"processing":["加工坊","industry",true,"每次收获 20% 概率产出售价 20 的加工品"],
	"technician":["科技特派员","industry",false,"作物每次递减 −1"],
	"market_hall":["农贸市场","market",true,"市场每轮增加一张候选"],
	"ecommerce":["电商站","market",true,"每日每种已产出的库存产品额外 +1"],
	"cold_chain":["冷链车","market",false,"鸡蛋基准售价提高到 80"],
	"coop":["合作社","market",false,"动物出栏收益 +15%"],
	"stall":["集市摊位","market",false,"所有售价 +8%"],
	"school":["村小学堂","welfare",false,"每 10 天获得 1 个道具"],
	"square":["文化广场","welfare",false,"每月月末 +150 金币"],
	"youth":["青年回村","welfare",true,"动物抽取权重 +10，出栏 +10%"],
	"elder":["乡贤","welfare",false,"立即获得 2 个道具"],
	"clinic":["卫生所","welfare",false,"虫灾概率减半，动物周期 −1 天"],
}
const EVENTS := {
	"drought":["旱季","weather","干旱 30%，作物每次收成额外 −1"],
	"rainy":["雨季","weather","雨 40%、暴雨 10%，每次收成额外 +1"],
	"pest":["虫灾","weather","种植地块每天有 15% 概率受虫灾，影响下一次收成"],
	"cold":["寒潮","weather","1×1 作物收益 −20%"],
	"demand":["市场需求","market","一种作物售价 +30%，另一种 −15%"],
	"tourists":["游客潮","market","每天 +2 金币，动物产品售价 +15%"],
	"shortage":["饲料短缺","market","自动补购饲料的单价为 2 金币"],
	"subsidy":["政策补贴","welfare","月末 +200 金币"],
	"seeds":["良种推广","welfare","本月市场增加一轮免费选牌"],
	"festival":["丰收节","welfare","本月作物收益 +15%"],
}
const WEATHER := ["晴","阴","雨","暴雨","干旱"]
const WEATHER_ODDS := [40,30,20,5,5]
const WEATHER_PAYOUT := [1,0,1,-2,-2]
const TARGETS := [3000,3500,4000,4500]
const PRODUCT_NAMES := {"cotton":"棉花","wool":"羊毛","cloth":"棉布","processed":"加工品"}
const PRODUCT_VALUE := {"cotton":30,"wool":25,"cloth":150,"processed":20}


static func group(id: String) -> String:
	if CROPS.has(id):
		return "crop"
	if ANIMALS.has(id):
		return "animal"
	if FACILITIES.has(id):
		return "facility"
	return "tool"


static func card_name(id: String) -> String:
	match group(id):
		"crop": return CROPS[id][0]
		"animal": return ANIMALS[id][0]
		"facility": return FACILITIES[id][0]
		_: return TOOLS[id][0]


static func dims(id: String, rotated: bool) -> Vector2i:
	var spec: Array = CROPS.get(id, ANIMALS.get(id, ["",1,1]))
	return Vector2i(spec[2], spec[1]) if rotated else Vector2i(spec[1], spec[2])


static func weather_odds(event: String) -> Array:
	match event:
		"drought": return [30,25,10,5,30]
		"rainy": return [25,20,40,10,5]
		_: return WEATHER_ODDS
