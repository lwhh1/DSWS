class_name ShenjiangWeaponVariants
extends RefCounted
## 神将变体武器：18 把金色武器，与 ShenjiangSuitVariants.VARIANTS 同序（下标 = variant 0..17）。
## 每把在表2 末尾追加 金/绿·/粉·/红· 四档行，旧行 id、顺序、数值不变。
## 只改外观：values[10] 皮肤号 7..24（身上手持武器贴图 5001+vi*5），values[7] 图标 → 动画27 变体武器图标（action 187+vi）；
## 属性由 EquipmentStatSystemRules.rebuild_tables 按同等级同品质原版公式重算；绿/粉/红行带品质链元字段，60 级一轮沿用模板机制。

const TABLE2 = 2
const SENTINEL = "shenjiang_weapon_variant_applied"
const WEAPON_SLOT = 0
const ROLE = 0
const WEAPON_GROUP = 1
const GOLD_QUALITY = 4
const GREEN_QUALITY = 5
const PINK_QUALITY = 6
const RED_QUALITY = 7
const ICON_TABLE = 27
const VARIANT_KEY = "shenjiang_weapon_variant"
const GREEN_PREFIX = "绿·"
const PINK_PREFIX = "粉·"
const RED_PREFIX = "红·"

## 与 ShenjiangSuitVariants.VARIANTS 同序：code 贴图代号；name 武器名；level 基础等级 5..60；desc 描述
const WEAPONS = [
	{ "code" : "1A" , "name" : "紫霄丹凤枪" , "level" : 5 , "desc" : "丹凤啼霄，紫电盘枪。" } ,
	{ "code" : "1B" , "name" : "月魄霜凤枪" , "level" : 10 , "desc" : "月魄凝霜，凤鸣九霄。" } ,
	{ "code" : "1C" , "name" : "瑶池青鸾枪" , "level" : 10 , "desc" : "瑶池青鸾，一羽流光。" } ,
	{ "code" : "2A" , "name" : "玄冥寒骨枪" , "level" : 15 , "desc" : "玄冥寒气，凝骨成锋。" } ,
	{ "code" : "2B" , "name" : "碧霄寒玉枪" , "level" : 20 , "desc" : "碧霄寒玉，清辉映刃。" } ,
	{ "code" : "2C" , "name" : "赤霞熔骨枪" , "level" : 20 , "desc" : "赤霞熔金，骨焰冲霄。" } ,
	{ "code" : "3A" , "name" : "金乌曜骨枪" , "level" : 25 , "desc" : "金乌曜日，焚尽八荒。" } ,
	{ "code" : "3B" , "name" : "昆仑玉骨枪" , "level" : 30 , "desc" : "昆仑玉骨，凛然天威。" } ,
	{ "code" : "3C" , "name" : "幽都玄焰枪" , "level" : 30 , "desc" : "幽都玄焰，照彻黄泉。" } ,
	{ "code" : "4A" , "name" : "景泰蓝釉枪" , "level" : 35 , "desc" : "景泰蓝釉，光华内蕴。" } ,
	{ "code" : "4B" , "name" : "水墨丹青枪" , "level" : 40 , "desc" : "水墨丹青，一笔山河。" } ,
	{ "code" : "4C" , "name" : "紫檀错银枪" , "level" : 40 , "desc" : "紫檀错银，古韵天成。" } ,
	{ "code" : "5A" , "name" : "敦煌藻井枪" , "level" : 45 , "desc" : "敦煌藻井，飞天流彩。" } ,
	{ "code" : "5B" , "name" : "绯樱流羽枪" , "level" : 50 , "desc" : "绯樱流羽，落英缤纷。" } ,
	{ "code" : "5C" , "name" : "紫藤月露枪" , "level" : 50 , "desc" : "紫藤月露，幽香暗渡。" } ,
	{ "code" : "6A" , "name" : "苍松鎏金枪" , "level" : 55 , "desc" : "苍松鎏金，傲雪凌霜。" } ,
	{ "code" : "6B" , "name" : "星渊流银枪" , "level" : 60 , "desc" : "星渊流银，银河落刃。" } ,
	{ "code" : "6C" , "name" : "玄铁虎符枪" , "level" : 60 , "desc" : "玄铁虎符，号令千军。" } ,
]

## 读取第 variant 个变体武器规格 {code,name,level,desc}；越界返回空字典。
static func variant_of ( variant : int ) -> Dictionary :
	if variant < 0 or variant >= WEAPONS . size ( ) : return { }
	return WEAPONS [ variant ]

## 给表2追加 18 把变体武器（每把 金/绿/粉/红 4 行，共 72 行，全部追加在表尾）；返回追加行数（重复调用/缺表返回 0）。
static func extend_tables ( tables : Array ) -> int :
	if tables . size ( ) <= TABLE2 : return 0
	var table : Dictionary = tables [ TABLE2 ]
	if int ( table . get ( SENTINEL , 0 ) ) >= 1 : return 0
	table [ SENTINEL ] = 1
	var rows : Array = table . rows
	var appended := 0
	for variant in WEAPONS . size ( ) :
		var template := _gold_template ( rows , int ( WEAPONS [ variant ] . level ) )
		if template . is_empty ( ) : continue
		appended += _append_variant ( rows , variant , template )
	return appended

## 找首个同等级原版金色武器行（品质4 / 槽位0 / role0 / 无套装链接 / 非变体行）作模板。
static func _gold_template ( rows : Array , level : int ) -> Dictionary :
	for row in rows :
		var values : Array = row . values
		if int ( values [ 2 ] ) != GOLD_QUALITY : continue
		if int ( values [ 11 ] ) != WEAPON_SLOT : continue
		if int ( values [ 8 ] ) != ROLE : continue
		if int ( values [ 5 ] ) != level : continue
		if int ( values [ 30 ] [ 1 ] ) >= 0 : continue
		if row . has ( VARIANT_KEY ) : continue
		return row
	return { }

## 从模板复制出 4 档行追加到表尾：金（本名）/ 绿· / 粉· / 红·，并写品质链元字段。
static func _append_variant ( rows : Array , variant : int , template : Dictionary ) -> int :
	var spec : Dictionary = WEAPONS [ variant ]
	var name_text := str ( spec . name )
	var icon_action : int = ShenjiangSuitVariants . weapon_icon_action ( variant )
	var skin : int = ShenjiangSuitVariants . variant_skin ( variant )

	var gold : Dictionary = template . duplicate ( true )
	gold . id = rows . size ( )
	var gv : Array = gold . values
	gv [ 0 ] = name_text
	gv [ 2 ] = float ( GOLD_QUALITY )
	gv [ 5 ] = float ( spec . level )
	gv [ 6 ] = str ( spec . desc )
	gv [ 7 ] = [ float ( ICON_TABLE ) , float ( icon_action ) ]
	gv [ 8 ] = float ( ROLE )
	gv [ 9 ] = float ( WEAPON_GROUP )
	gv [ 10 ] = float ( skin )
	gv [ 11 ] = float ( WEAPON_SLOT )
	gv [ 30 ] = [ - 1 , - 1 ]
	gold [ VARIANT_KEY ] = variant
	rows . append ( gold )
	var gold_id := int ( gold . id )

	var green : Dictionary = gold . duplicate ( true )
	green . id = rows . size ( )
	green . erase ( VARIANT_KEY )
	green . values [ 0 ] = GREEN_PREFIX + name_text
	green . values [ 2 ] = float ( GREEN_QUALITY )
	green [ "weapon_source_gold" ] = gold_id
	rows . append ( green )
	var green_id := int ( green . id )

	var pink : Dictionary = green . duplicate ( true )
	pink . id = rows . size ( )
	pink . values [ 0 ] = PINK_PREFIX + name_text
	pink . values [ 2 ] = float ( PINK_QUALITY )
	pink [ "green_source" ] = green_id
	pink [ "weapon_source_gold" ] = gold_id
	rows . append ( pink )
	var pink_id := int ( pink . id )

	var red : Dictionary = pink . duplicate ( true )
	red . id = rows . size ( )
	red . values [ 0 ] = RED_PREFIX + name_text
	red . values [ 2 ] = float ( RED_QUALITY )
	red . erase ( "weapon_source_gold" )
	red [ "gold_source" ] = gold_id
	red [ "pink_source" ] = pink_id
	red [ "green_source" ] = green_id
	rows . append ( red )
	return 4
