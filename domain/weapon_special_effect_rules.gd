class_name WeaponSpecialEffectRules
extends RefCounted
## 高品级武器（金色 q4 / 红色 q7）专属特殊效果规则。
## 所有效果均复用表5既有、且经 CombatRules / CombatControlRules / CombatArena 真实消费的类型：
## 属性 1-9；增伤/减伤/反伤/吸血/经验/击杀回血/金币/掉落 10-20；控制 21-28、39；回复 37/38。
## 效果行只追加到表5末尾，不改动既有表5行内容/ID，也不修改任何套装 id/effect。

const STAT_TYPES := [ 1, 2, 3, 4, 5, 6, 7, 8, 9 ]
const CONTROL_TYPES := [ 21, 22, 23, 24, 25, 26, 27, 28, 39 ]
const RECOVERY_TYPES := [ 37, 38 ]
const HIGH_QUALITIES := [ 4, 7 ]
const WEAPON_SLOT := 0

## 每条：n 效果名 / d 小字描述 / t 类型 / c 概率(0-100) / v 数值 / dur 持续 / str 强度 / iv 间隔。
## 数值与描述一一对应；类型均为战斗代码已消费类型。
const SPECS: Array = [
	# —— 属性强化（1-9）——
	{ "n" : "齐天伏魔", "d" : "攻击永久提升120点。", "t" : 3, "c" : 100, "v" : 120 },
	{ "n" : "金刚不坏", "d" : "防御永久提升120点。", "t" : 4, "c" : 100, "v" : 120 },
	{ "n" : "血海齐天", "d" : "最大气血永久提升1800点。", "t" : 1, "c" : 100, "v" : 1800 },
	{ "n" : "灵犀通灵", "d" : "命中永久提升60点。", "t" : 5, "c" : 100, "v" : 60 },
	{ "n" : "御风追风", "d" : "闪避永久提升60点。", "t" : 6, "c" : 100, "v" : 60 },
	{ "n" : "火眼金睛", "d" : "暴击永久提升60点。", "t" : 7, "c" : 100, "v" : 60 },
	{ "n" : "斗志昂扬", "d" : "斗志（攻击百分比）永久提升120点。", "t" : 8, "c" : 100, "v" : 120 },
	{ "n" : "筋骨强健", "d" : "筋骨（防御百分比）永久提升120点。", "t" : 9, "c" : 100, "v" : 120 },
	{ "n" : "法海归元", "d" : "最大法力永久提升300点。", "t" : 2, "c" : 100, "v" : 300 },
	{ "n" : "战神体魄", "d" : "最大气血永久提升1200点。", "t" : 1, "c" : 100, "v" : 1200 },
	# —— 增伤 / 减伤 / 反伤 / 吸血 / 暴击 / 掉落 ——
	{ "n" : "当头一棒", "d" : "攻击时有7%概率造成300点额外伤害。", "t" : 10, "c" : 7, "v" : 300 },
	{ "n" : "腾空一击", "d" : "攻击时有7%概率对浮空敌人造成360点额外伤害。", "t" : 11, "c" : 7, "v" : 360 },
	{ "n" : "背刺妖邪", "d" : "攻击时有7%概率对背向自己的敌人造成420点额外伤害。", "t" : 12, "c" : 7, "v" : 420 },
	{ "n" : "金刚卸力", "d" : "被攻击时有7%概率减少210点所受伤害。", "t" : 13, "c" : 7, "v" : 210 },
	{ "n" : "紧箍反噬", "d" : "被攻击时有7%概率将所受伤害的30%反弹给敌人。", "t" : 14, "c" : 7, "v" : 30 },
	{ "n" : "会心一击", "d" : "暴击时有7%概率提升15%的暴击伤害。", "t" : 15, "c" : 7, "v" : 15 },
	{ "n" : "嗜血妖刀", "d" : "攻击时有7%概率吸取敌人1200点血量。", "t" : 16, "c" : 7, "v" : 1200 },
	{ "n" : "斩妖回血", "d" : "杀死敌人有30%概率回复180点气血。", "t" : 18, "c" : 30, "v" : 180 },
	{ "n" : "聚宝招财", "d" : "杀死怪物有30%概率使金币掉落概率提升3%。", "t" : 19, "c" : 30, "v" : 3 },
	{ "n" : "藏宝图录", "d" : "杀死怪物有30%概率使物品掉落概率提升3%。", "t" : 20, "c" : 30, "v" : 3 },
	{ "n" : "汲取妖元", "d" : "杀死怪物有30%概率获得30点额外经验。", "t" : 17, "c" : 30, "v" : 30 },
	{ "n" : "九天雷霆", "d" : "攻击时有10%概率造成240点额外伤害。", "t" : 10, "c" : 10, "v" : 240 },
	# —— 控制类（21-28、39）——
	{ "n" : "毒龙吐雾", "d" : "攻击时有7%概率使敌人中毒，持续10秒，每秒造成500点伤害。", "t" : 21, "c" : 7, "dur" : 400, "str" : 500, "iv" : 40 },
	{ "n" : "蝎毒攻心", "d" : "攻击时有5%概率使敌人中毒，持续10秒，每秒造成400点伤害。", "t" : 21, "c" : 5, "dur" : 400, "str" : 400, "iv" : 40 },
	{ "n" : "惊雷定身", "d" : "攻击时有7%概率使敌人眩晕，持续7秒。", "t" : 22, "c" : 7, "dur" : 280 },
	{ "n" : "神雷慑魄", "d" : "攻击时有5%概率使敌人眩晕，持续6秒。", "t" : 22, "c" : 5, "dur" : 240 },
	{ "n" : "冰封千里", "d" : "攻击时有7%概率使敌人进入冰冻状态，持续7秒。", "t" : 23, "c" : 7, "dur" : 280 },
	{ "n" : "寒潭月影", "d" : "攻击时有5%概率使敌人进入冰冻状态，持续6秒。", "t" : 23, "c" : 5, "dur" : 240 },
	{ "n" : "三昧真火", "d" : "攻击时有7%概率使敌人灼烧，持续15秒，每3秒造成1000点伤害。", "t" : 24, "c" : 7, "dur" : 600, "str" : 1000, "iv" : 120 },
	{ "n" : "燎原烈焰", "d" : "攻击时有5%概率使敌人灼烧，持续15秒，每3秒造成800点伤害。", "t" : 24, "c" : 5, "dur" : 600, "str" : 800, "iv" : 120 },
	{ "n" : "卸力软筋", "d" : "攻击时有7%概率使敌人虚弱，防御降低55%，持续20秒。", "t" : 25, "c" : 7, "dur" : 800, "str" : 55 },
	{ "n" : "卸甲破防", "d" : "攻击时有5%概率使敌人虚弱，防御降低50%，持续18秒。", "t" : 25, "c" : 5, "dur" : 720, "str" : 50 },
	{ "n" : "妖灵胆寒", "d" : "攻击时有7%概率使敌人胆怯，攻击降低55%，持续20秒。", "t" : 26, "c" : 7, "dur" : 800, "str" : 55 },
	{ "n" : "妖灵溃散", "d" : "攻击时有5%概率使敌人胆怯，攻击降低50%，持续18秒。", "t" : 26, "c" : 5, "dur" : 720, "str" : 50 },
	{ "n" : "缠足绊马", "d" : "攻击时有7%概率使敌人减速50%，持续16秒。", "t" : 27, "c" : 7, "dur" : 640, "str" : 50 },
	{ "n" : "迷雾缠身", "d" : "攻击时有5%概率使敌人减速40%，持续14秒。", "t" : 27, "c" : 5, "dur" : 560, "str" : 40 },
	{ "n" : "心魔乱悟", "d" : "攻击时有7%概率使敌人混乱，持续10秒。", "t" : 28, "c" : 7, "dur" : 400 },
	{ "n" : "神魂颠倒", "d" : "攻击时有5%概率使敌人混乱，持续8秒。", "t" : 28, "c" : 5, "dur" : 320 },
	{ "n" : "定身符咒", "d" : "攻击时有7%概率使敌人定身，持续10秒。", "t" : 39, "c" : 7, "dur" : 400 },
	{ "n" : "绳索困妖", "d" : "攻击时有5%概率使敌人定身，持续8秒。", "t" : 39, "c" : 5, "dur" : 320 },
	# —— 回复 / 辅助 ——
	{ "n" : "甘露回春", "d" : "每间隔2秒回复100点气血，持续30秒。", "t" : 37, "c" : 100, "dur" : 1200, "str" : 100, "iv" : 80 },
	{ "n" : "菩提愈伤", "d" : "每间隔2秒回复50点气血，持续30秒。", "t" : 37, "c" : 100, "dur" : 1200, "str" : 50, "iv" : 80 },
	{ "n" : "清心聚灵", "d" : "每间隔2秒回复2点法力，持续30秒。", "t" : 38, "c" : 100, "dur" : 1200, "str" : 2, "iv" : 80 },
	{ "n" : "凝神调息", "d" : "每间隔2秒回复1点法力，持续30秒。", "t" : 38, "c" : 100, "dur" : 1200, "str" : 1, "iv" : 80 },
	{ "n" : "金身护体", "d" : "被攻击时有5%概率减少180点所受伤害。", "t" : 13, "c" : 5, "v" : 180 },
	{ "n" : "血盆吞噬", "d" : "攻击时有5%概率吸取敌人900点血量。", "t" : 16, "c" : 5, "v" : 900 },
	{ "n" : "后发制人", "d" : "攻击时有5%概率对浮空敌人造成300点额外伤害。", "t" : 11, "c" : 5, "v" : 300 },
	{ "n" : "迂回背击", "d" : "攻击时有5%概率对背向自己的敌人造成360点额外伤害。", "t" : 12, "c" : 5, "v" : 360 },
	{ "n" : "暴烈重击", "d" : "暴击时有5%概率提升10%的暴击伤害。", "t" : 15, "c" : 5, "v" : 10 },
	{ "n" : "缠毒索命", "d" : "攻击时有4%概率使敌人中毒，持续10秒，每秒造成200点伤害。", "t" : 21, "c" : 4, "dur" : 400, "str" : 200, "iv" : 40 },
	{ "n" : "玄冰冻魄", "d" : "攻击时有4%概率使敌人进入冰冻状态，持续5秒。", "t" : 23, "c" : 4, "dur" : 200 },
	{ "n" : "泰山压顶", "d" : "被攻击时有5%概率将所受伤害的25%反弹给敌人。", "t" : 14, "c" : 5, "v" : 25 },
]

static func extend_tables ( tables : Array ) -> void :
	if tables [ 5 ] . rows . is_empty ( ) : return
	for row in tables [ 5 ] . rows :
		if bool ( row . get ( "weapon_special" , false ) ) : return
	for spec in SPECS :
		var donor = _donor_row ( tables , int ( spec . t ) )
		var copy : Dictionary = donor . duplicate ( true )
		copy . id = tables [ 5 ] . rows . size ( )
		var values : Array = copy . values
		values [ 0 ] = str ( spec . n )
		values [ 1 ] = str ( spec . d )
		values [ 2 ] = 100
		values [ 4 ] = int ( spec . t )
		if int ( spec . t ) in STAT_TYPES :
			values [ 3 ] = 100
			values [ 5 ] = int ( spec . v )
			values [ 6 ] = 0
			values [ 7 ] = 0
			values [ 8 ] = 0
			values [ 9 ] = 1
		elif int ( spec . t ) in RECOVERY_TYPES :
			values [ 3 ] = 100
			values [ 5 ] = 0
			values [ 6 ] = int ( spec . get ( "dur" , 1200 ) )
			values [ 7 ] = int ( spec . get ( "str" , 0 ) )
			values [ 8 ] = int ( spec . get ( "iv" , 80 ) )
			values [ 9 ] = 1
		elif int ( spec . t ) in CONTROL_TYPES :
			values [ 3 ] = int ( spec . c )
			values [ 5 ] = 0
			values [ 6 ] = int ( spec . get ( "dur" , 0 ) )
			values [ 7 ] = int ( spec . get ( "str" , 0 ) )
			values [ 8 ] = int ( spec . get ( "iv" , 0 ) )
			values [ 9 ] = 0
		else :
			values [ 3 ] = int ( spec . c )
			values [ 5 ] = int ( spec . v )
			values [ 6 ] = 0
			values [ 7 ] = 0
			values [ 8 ] = 0
			values [ 9 ] = 0
		copy [ "weapon_special" ] = true
		tables [ 5 ] . rows . append ( copy )

static func _donor_row ( tables : Array , type : int ) -> Dictionary :
	for row in tables [ 5 ] . rows :
		if int ( row . values [ 4 ] ) == type : return row
	return tables [ 5 ] . rows [ 0 ]

static func _base_item_id ( library : LegacyLibrary , item_id : int ) -> int :
	var row = library . row ( 2 , item_id )
	if int ( row . get ( "gold_source" , -1 ) ) >= 0 :
		return int ( row . gold_source )
	return item_id

static func _gold_weapon_ids ( library : LegacyLibrary ) -> Array :
	var ids : Array = [ ]
	for row in library . tables [ 2 ] . rows :
		var v : Array = row . values
		if int ( v [ 11 ] ) == WEAPON_SLOT and int ( v [ 2 ] ) in HIGH_QUALITIES :
			ids . append ( int ( row . id ) )
	ids . sort ( )
	return ids

static func _is_high_weapon ( library : LegacyLibrary , item_id : int ) -> bool :
	if item_id < 0 or item_id >= library . tables [ 2 ] . rows . size ( ) : return false
	var v : Array = library . row ( 2 , item_id ) . values
	return int ( v [ 11 ] ) == WEAPON_SLOT and int ( v [ 2 ] ) in HIGH_QUALITIES

## 仅对槽位0且品质为 4/7 的武器返回其表5效果行 id；其余返回 -1。
static func effect_id_for_item ( library : LegacyLibrary , item_id : int ) -> int :
	if not _is_high_weapon ( library , item_id ) : return -1
	var base = _base_item_id ( library , item_id )
	if not _is_high_weapon ( library , base ) : base = item_id
	var gold_ids = _gold_weapon_ids ( library )
	var pos = gold_ids . find ( base )
	if pos < 0 : pos = gold_ids . find ( item_id )
	if pos < 0 : return -1
	var spec_index = pos % SPECS . size ( )
	# 效果行 id = 原表5行数 + 规格序号（extend_tables 按 SPECS 顺序追加）。
	return _first_special_row ( library ) + spec_index

static func effect_entry ( library : LegacyLibrary , item_id : int ) -> Dictionary :
	var effect_id = effect_id_for_item ( library , item_id )
	if effect_id < 0 : return { }
	var row = library . row ( 5 , effect_id )
	var spec = SPECS [ effect_id - _first_special_row ( library ) ]
	return {
		"id" : effect_id ,
		"name" : str ( row . values [ 0 ] ) ,
		"description" : str ( row . values [ 1 ] ) ,
		"type" : int ( row . values [ 4 ] ) ,
		"spec" : spec ,
	}

static func _first_special_row ( library : LegacyLibrary ) -> int :
	for index in library . tables [ 5 ] . rows . size ( ) :
		if bool ( library . tables [ 5 ] . rows [ index ] . get ( "weapon_special" , false ) ) : return index
	return -1
