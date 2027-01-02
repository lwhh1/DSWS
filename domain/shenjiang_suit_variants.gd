class_name ShenjiangSuitVariants
extends RefCounted
## 神将套装拓展贴图：24 套贴图（6 套原版 + 18 套变体）分配给斗神连战 6 个阶段的 27 个神将套装。
## 只改外观：表2 行的皮肤号 values[10]（决定身上贴图）与图标 values[7]（决定仓库/背包/图鉴/掉落图标）；
## 套装名、属性、效果不动。绿·/粉·/红· 前缀的配套套装与同名套装族共用同一套贴图。
## 变体贴图占虚拟图号：部位组 5001..5090（18 变体 × 5 组），图标 6001..6018（158 图集副本）；
## 贴图文件在 res://assets/sprite_hd/shenjiang/<虚拟图号>.png，元数据与裁切区沿用原版图号。

const ATLAS_ROOT = "res://assets/sprite_hd/shenjiang/"
const PART_GRAPHIC_BASE = 5001
const ICON_GRAPHIC_BASE = 6001
const VARIANT_SKIN_BASE = 6
const HERO_ANIMATION_KEY = "animations/22.json"
const ICON_ANIMATION_KEY = "animations/27.json"
const ICON_ACTION_BASE = 115
## 变体武器图标 action 起点（= ICON_ACTION_BASE + 18 变体 × 4 套装图标 = 187），共 18 帧（187..204）
const WEAPON_ICON_ACTION_BASE = 187
## 原版皮肤号 → 该套原版武器图标 action（anim27 各动作 1 帧 1 部件，部件 module 对应原版武器图标裁切区）
const WEAPON_ICON_SOURCE_ACTIONS = { 1 : 1 , 2 : 2 , 3 : 3 , 4 : 4 , 5 : 75 , 6 : 84 }
const ICON_SOURCE_GRAPHIC = 158
const ICON_GROUPS = [ 2 , 3 , 4 , 5 ]
const SUIT_GROUPS = [ 1 , 2 , 3 , 4 , 5 ]
const TABLE2 = 2
const TABLE13 = 13
const PREFIXES = [ "绿·" , "粉·" , "红·" , "紫·" , "金·" ]
const SENTINEL = "shenjiang_variant_applied"

## code 贴图代号（原版套号 + 变体字母，O=原版）；name 变体名；skin 该变体对应的原版套号 1..6
const VARIANTS = [
	{ "code" : "1A" , "name" : "紫霄丹凤" , "skin" : 1 } ,
	{ "code" : "1B" , "name" : "月魄霜凤" , "skin" : 1 } ,
	{ "code" : "1C" , "name" : "瑶池青鸾" , "skin" : 1 } ,
	{ "code" : "2A" , "name" : "玄冥寒骨" , "skin" : 2 } ,
	{ "code" : "2B" , "name" : "碧霄寒玉" , "skin" : 2 } ,
	{ "code" : "2C" , "name" : "赤霞熔骨" , "skin" : 2 } ,
	{ "code" : "3A" , "name" : "金乌曜骨" , "skin" : 3 } ,
	{ "code" : "3B" , "name" : "昆仑玉骨" , "skin" : 3 } ,
	{ "code" : "3C" , "name" : "幽都玄焰" , "skin" : 3 } ,
	{ "code" : "4A" , "name" : "景泰蓝釉" , "skin" : 4 } ,
	{ "code" : "4B" , "name" : "水墨丹青" , "skin" : 4 } ,
	{ "code" : "4C" , "name" : "紫檀错银" , "skin" : 4 } ,
	{ "code" : "5A" , "name" : "敦煌藻井" , "skin" : 5 } ,
	{ "code" : "5B" , "name" : "绯樱流羽" , "skin" : 5 } ,
	{ "code" : "5C" , "name" : "紫藤月露" , "skin" : 5 } ,
	{ "code" : "6A" , "name" : "苍松鎏金" , "skin" : 6 } ,
	{ "code" : "6B" , "name" : "星渊流银" , "skin" : 6 } ,
	{ "code" : "6C" , "name" : "玄铁虎符" , "skin" : 6 } ,
]

## 套装族名（表13 名去掉品阶前缀）→ 贴图代号
const SUIT_TEXTURES = {
	"神将10级·丹凤朝阳套装" : "1O" ,
	"神将5级·化龙鱼鳞套装" : "1A" ,
	"神将65级·六合八卦战套装" : "5A" ,
	"队长套装" : "6O" ,
	"神将15级·九幽冥域套装" : "2O" ,
	"神将20级·鬼王镇魂套装" : "2B" ,
	"神将20级·逆天明套装" : "5B" ,
	"神将15级·六合八卦战套装" : "5C" ,
	"北冥寒骨套装" : "2A" ,
	"惊涛猎影套装" : "2C" ,
	"神将25级·万象无踪套装" : "6B" ,
	"神将30级·魔影修罗套装" : "3O" ,
	"蜘蛛侠套装" : "1B" ,
	"神将35级·不动明王套装" : "3A" ,
	"越羽勾戈套装" : "3B" ,
	"铁面骷髅套装" : "3C" ,
	"神将40级·九州乾坤套装" : "6A" ,
	"破军瑶光套装" : "4O" ,
	"神将45级·万泽黄邪套装" : "4A" ,
	"神将50级·昆仑无极套装" : "4B" ,
	"阴符帝君套装" : "4C" ,
	"龙战九霄套装" : "5O" ,
	"太极玉虚套装" : "5B" ,
	"紫环苍玄套装" : "5C" ,
	"太初镇岳套装" : "6C" ,
	"神将60级·弑神战套装" : "1C" ,
	"神将55级·逆天明套装" : "3A" ,
}
## 混编两套外观的套装族只换指定原版皮肤号的行：蜘蛛侠套装里 skin=1 的八骑破阵四件换 1B，skin=5 的极光惊鸿四件保持原版
const FAMILY_SKIN_FILTER = { "蜘蛛侠套装" : 1 }

## "皮肤号:部位组" → 原版图标 action 序号（由未改动的 6 个原版贴图套装族读出）
static var _original_icon_actions : Dictionary = { }

static func variant_index ( code : String ) -> int :
	for index in VARIANTS . size ( ) :
		if str ( VARIANTS [ index ] . code ) == code : return index
	return - 1

static func part_graphic ( variant : int , group : int ) -> int :
	return PART_GRAPHIC_BASE + variant * SUIT_GROUPS . size ( ) + group - 1

static func icon_graphic ( variant : int ) -> int :
	return ICON_GRAPHIC_BASE + variant

static func variant_skin ( variant : int ) -> int :
	return VARIANT_SKIN_BASE + variant + 1

## 变体 variant 在部位组 group 上的新图标 action 序号（append 顺序固定：变体为外层、ICON_GROUPS 为内层）
static func icon_action ( variant : int , group : int ) -> int :
	return ICON_ACTION_BASE + variant * ICON_GROUPS . size ( ) + ICON_GROUPS . find ( group )

## 变体 variant 的武器图标 action 序号（187 + variant，紧接 72 个套装图标之后 append）
static func weapon_icon_action ( variant : int ) -> int :
	return WEAPON_ICON_ACTION_BASE + variant

static func family_name ( set_name : String ) -> String :
	var result = set_name . strip_edges ( )
	for prefix in PREFIXES :
		if result . begins_with ( prefix ) : return result . substr ( prefix . length ( ) )
	return result

static func applies ( relative : String ) -> bool :
	return relative == HERO_ANIMATION_KEY or relative == ICON_ANIMATION_KEY

static func apply_record ( library : LegacyLibrary , relative : String , record ) -> void :
	if not record is Dictionary : return
	if relative == HERO_ANIMATION_KEY :
		_extend_hero_skins ( library , record )
	elif relative == ICON_ANIMATION_KEY :
		_append_icon_frames ( library , record , _original_icon_actions )

## 表2 全部规则跑完后调用：给 27 个神将套装族改皮肤号与图标
static func apply ( library : LegacyLibrary ) -> void :
	if int ( library . tables [ TABLE2 ] . get ( SENTINEL , 0 ) ) >= 1 : return
	library . tables [ TABLE2 ] [ SENTINEL ] = 1
	var rows : Array = library . tables [ TABLE2 ] . rows
	var sets : Array = library . tables [ TABLE13 ] . rows
	var families : Dictionary = { }
	for set_id in sets . size ( ) :
		families [ set_id ] = family_name ( str ( sets [ set_id ] . values [ 0 ] ) )
	_original_icon_actions = _collect_original_icon_actions ( rows , families )
	_extend_hero_skins ( library , library . animation ( 22 ) )
	_append_icon_frames ( library , library . animation ( 27 ) , _original_icon_actions )
	for row in rows :
		_apply_row ( row , families )

static func _collect_original_icon_actions ( rows : Array , families : Dictionary ) -> Dictionary :
	var result : Dictionary = { }
	for row in rows :
		var values : Array = row . values
		var link : Array = values [ 30 ]
		if int ( link [ 0 ] ) != 13 : continue
		var family : String = families . get ( int ( link [ 1 ] ) , "" )
		var code : String = SUIT_TEXTURES . get ( family , "" )
		if code . length ( ) != 2 or not code . ends_with ( "O" ) : continue
		var key := "%d:%d" % [ code . substr ( 0 , 1 ) . to_int ( ) , int ( values [ 9 ] ) ]
		if not result . has ( key ) : result [ key ] = int ( values [ 7 ] [ 1 ] )
	return result

static func _apply_row ( row : Dictionary , families : Dictionary ) -> void :
	var values : Array = row . values
	var link : Array = values [ 30 ]
	if int ( link [ 0 ] ) != 13 or int ( link [ 1 ] ) < 0 : return
	var family : String = families . get ( int ( link [ 1 ] ) , "" )
	var code : String = SUIT_TEXTURES . get ( family , "" )
	if code . length ( ) != 2 or code . ends_with ( "O" ) : return
	if FAMILY_SKIN_FILTER . has ( family ) and int ( values [ 10 ] ) != int ( FAMILY_SKIN_FILTER [ family ] ) : return
	var variant := variant_index ( code )
	if variant < 0 : return
	values [ 10 ] = variant_skin ( variant )
	values [ 7 ] = [ float ( 27 ) , float ( icon_action ( variant , int ( values [ 9 ] ) ) ) ]

static func _extend_hero_skins ( library : LegacyLibrary , record : Dictionary ) -> void :
	var maps : Array = record . get ( "skin_maps" , [ ] )
	if maps . size ( ) < SUIT_GROUPS . size ( ) + 1 : return
	for variant in VARIANTS . size ( ) :
		library . variant_graphic_source [ icon_graphic ( variant ) ] = ICON_SOURCE_GRAPHIC
	if maps [ 1 ] . size ( ) >= VARIANT_SKIN_BASE + VARIANTS . size ( ) : return
	if maps [ 1 ] . size ( ) != VARIANT_SKIN_BASE : return
	for variant in VARIANTS . size ( ) :
		var skin := int ( VARIANTS [ variant ] . skin )
		for group in SUIT_GROUPS :
			var source := int ( maps [ group ] [ skin - 1 ] )
			var graphic := part_graphic ( variant , group )
			maps [ group ] . append ( graphic )
			library . variant_graphic_source [ graphic ] = source

static func _append_icon_frames ( library : LegacyLibrary , record : Dictionary , original_actions : Dictionary ) -> void :
	for variant in VARIANTS . size ( ) :
		library . variant_graphic_source [ icon_graphic ( variant ) ] = ICON_SOURCE_GRAPHIC
	if record . action_lengths . size ( ) != ICON_ACTION_BASE : return
	for variant in VARIANTS . size ( ) :
		var skin := int ( VARIANTS [ variant ] . skin )
		for group in ICON_GROUPS :
			if not original_actions . has ( "%d:%d" % [ skin , group ] ) : return
		if not WEAPON_ICON_SOURCE_ACTIONS . has ( skin ) : return
	for variant in VARIANTS . size ( ) :
		var skin := int ( VARIANTS [ variant ] . skin )
		for group in ICON_GROUPS :
			_append_icon_action ( record , int ( original_actions [ "%d:%d" % [ skin , group ] ] ) , icon_graphic ( variant ) )
	for variant in VARIANTS . size ( ) :
		var skin := int ( VARIANTS [ variant ] . skin )
		_append_icon_action ( record , int ( WEAPON_ICON_SOURCE_ACTIONS [ skin ] ) , icon_graphic ( variant ) )

static func _append_icon_action ( record : Dictionary , source_action : int , graphic : int ) -> void :
	var slot := int ( record . action_offsets [ source_action ] ) / 2
	var source_frame := int ( record . timeline [ slot ] [ 1 ] )
	var part : Array = ( record . parts [ int ( record . part_offsets [ source_frame ] ) ] as Array ) . duplicate ( true )
	var packed := int ( part [ 0 ] )
	var handle := int ( record . module_handles [ ( packed >> 18 ) & 1023 ] )
	var handle_index : int = record . module_handles . size ( )
	record . module_handles . append ( ( graphic << 16 ) | ( handle & 65535 ) )
	part [ 0 ] = ( handle_index << 18 ) | ( packed & 0x3FFFF )
	var frame : int = int ( record . frame_count )
	var part_start : int = record . parts . size ( )
	record . part_offsets [ record . part_offsets . size ( ) - 1 ] = part_start
	record . parts . append ( part )
	record . part_offsets . append ( part_start + 1 )
	record . part_counts . append ( 1 )
	record . frame_box_indices . append ( ( record . frame_box_indices [ source_frame ] as Array ) . duplicate ( true ) )
	record . frame_count = float ( frame + 1 )
	var action : int = record . action_lengths . size ( )
	record . action_offsets [ record . action_offsets . size ( ) - 1 ] = action * 2
	record . action_offsets . append ( action * 2 + 2 )
	record . action_lengths . append ( 1 )
	record . action_flags . append ( record . action_flags [ source_action ] )
	record . timeline . append ( [ float ( record . timeline [ slot ] [ 0 ] ) , float ( frame ) ] )
	record . timeline_event_data . append ( ( record . timeline_event_data [ slot ] as Dictionary ) . duplicate ( true ) )
	record . action_atlases . append ( [ graphic ] )
