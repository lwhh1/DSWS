extends RefCounted
## 统一 1–60 级装备属性/战力系统（2026-12-23 v6 修订，equipment_stat_system_version=7）。
## v6 口径：品质基准改为 q2 紫=1.00（每档 ×1.15），anchor 仍用原 q4/Lv5 基准数值作为 S=1、Q(q2)=1 的基础值。
##
## 公式（所有 Lv1–60 静态装备行的 values[12..29]，按 role×slot 的 q4/Lv5 anchor 统一重算）：
##   S(L) = 1.08 ^ ((L - 5) / 5)
##   Q(q) = 1.15 ^ (q - 2)   （q0..q7；q2 紫=1.00，q4 金=1.3225）
##   lower = round(anchor.lower * S(L) * Q(q))（>0 保底 1）
##   fixed anchor pair (anchor.lower == anchor.upper): upper = lower
##   variable anchor pair: upper = floor(lower * 1.05)
## 原行该列对为 0 的仍保持 0；其余字段（id/名称/品质/等级/职业/槽位/词条/套装链接/售价/描述）不改。
## 统一迁移：旧档所有 Lv1–60 静态装、q5/q6/q7 武器、>60 动态装按新表行确定性重掷 base_stats，
## 保留强化差值/精炼/宝石/稀有词条/武器特效/uid/等级；标记 equipment_stat_system_version=7，幂等；兼容 version=6(v5)→7 一次性迁移。

const STAT_VERSION := 7
const VERSION_KEY := "equipment_stat_system_version"
const ANCHOR_META := "equip_stat_system_anchors"
const BASE_LEVEL := 5
const LEVEL_GROWTH := 1.08
const QUALITY_STEP := 1.15
const UPPER_WIDTH := 1.05
const STAT_PAIR_COUNT := 9

static func level_scale ( level : int ) -> float :
	return pow ( LEVEL_GROWTH , float ( level - BASE_LEVEL ) / 5.0 )

static func quality_factor ( quality : int ) -> float :
	return pow ( QUALITY_STEP , float ( quality - 2 ) )

static func level_stats_for ( anchor_lower : int , anchor_upper : int , level : int , quality : int ) -> Vector2i :
	if anchor_lower <= 0 and anchor_upper <= 0 :
		return Vector2i ( 0 , 0 )
	var scaled := float ( anchor_lower ) * level_scale ( level ) * quality_factor ( quality )
	var lower := int ( floor ( scaled + 0.5 ) )
	lower = maxi ( 1 , lower )
	if anchor_lower == anchor_upper :
		return Vector2i ( lower , lower )
	var upper := int ( floor ( float ( lower ) * UPPER_WIDTH ) )
	return Vector2i ( lower , maxi ( lower , upper ) )

## 20 个 role×slot anchor（原表2 q4 金、Lv5 行）。首次调用在重算前抓取原始区间并缓存。
static func anchors ( library : LegacyLibrary ) -> Dictionary :
	if library . has_meta ( ANCHOR_META ) :
		return library . get_meta ( ANCHOR_META )
	var result : Dictionary = { }
	for row in library . tables [ 2 ] . rows :
		var v : Array = row . values
		if int ( v [ 2 ] ) != 4 or int ( v [ 5 ] ) != 5 :
			continue
		var role := int ( v [ 8 ] )
		var slot := int ( v [ 11 ] )
		if role < 0 or role > 3 or slot < 0 or slot > 4 :
			continue
		var key := role * 10 + slot
		if result . has ( key ) :
			continue
		var lowers : Array = [ ]
		var uppers : Array = [ ]
		var fixed : Array = [ ]
		for si in STAT_PAIR_COUNT :
			var lo := int ( v [ 12 + si * 2 ] )
			var hi := int ( v [ 13 + si * 2 ] )
			lowers . append ( lo )
			uppers . append ( hi )
			fixed . append ( lo == hi )
		result [ key ] = { "id" : int ( row . id ) , "lowers" : lowers , "uppers" : uppers , "fixed" : fixed }
	library . set_meta ( ANCHOR_META , result )
	return result

static func anchor_for ( library : LegacyLibrary , role : int , slot : int ) -> Dictionary :
	return anchors ( library ) . get ( role * 10 + slot , { } )

static func pair_for_row ( library : LegacyLibrary , row : Dictionary , stat_index : int ) -> Vector2i :
	var v : Array = row . values
	var anchor := anchor_for ( library , int ( v [ 8 ] ) , int ( v [ 11 ] ) )
	if anchor . is_empty ( ) :
		return Vector2i ( 0 , 0 )
	return level_stats_for ( int ( anchor . lowers [ stat_index ] ) , int ( anchor . uppers [ stat_index ] ) ,
		int ( v [ 5 ] ) , int ( v [ 2 ] ) )

static func rebuild_tables ( library : LegacyLibrary ) -> void :
	var anchor_map := anchors ( library )
	for row in library . tables [ 2 ] . rows :
		var v : Array = row . values
		var level := int ( v [ 5 ] )
		if level < 1 or level > 60 :
			continue
		var role := int ( v [ 8 ] )
		var slot := int ( v [ 11 ] )
		if role < 0 or role > 3 or slot < 0 or slot > 4 :
			continue
		var key := role * 10 + slot
		if not anchor_map . has ( key ) :
			continue
		var anchor : Dictionary = anchor_map [ key ]
		var quality := int ( v [ 2 ] )
		for si in STAT_PAIR_COUNT :
			var lo_col := 12 + si * 2
			var hi_col := lo_col + 1
			var row_active := int ( v [ lo_col ] ) > 0 or int ( v [ hi_col ] ) > 0
			var anchor_lo := int ( anchor . lowers [ si ] )
			var anchor_hi := int ( anchor . uppers [ si ] )
			if not row_active or ( anchor_lo <= 0 and anchor_hi <= 0 ) :
				v [ lo_col ] = 0
				v [ hi_col ] = 0
				continue
			var pair := level_stats_for ( anchor_lo , anchor_hi , level , quality )
			v [ lo_col ] = pair . x
			v [ hi_col ] = pair . y
	library . tables [ 2 ] [ VERSION_KEY ] = STAT_VERSION

## 旧档迁移目标：Lv1–60 静态行、q5/q6/q7 武器（含 Lv65）、>60 动态生成行。
static func needs_migration ( library : LegacyLibrary , row_id : int ) -> bool :
	if library == null or row_id < 0 or row_id >= library . tables [ 2 ] . rows . size ( ) :
		return false
	var row : Dictionary = library . row ( 2 , row_id )
	if row . is_empty ( ) :
		return false
	if EquipmentLevelRules . row_cycle ( library , row_id ) > 0 :
		return true
	var v : Array = row . values
	var level := int ( v [ 5 ] )
	if level >= 1 and level <= 60 and int ( v [ 11 ] ) >= 0 and int ( v [ 11 ] ) <= 4 :
		return true
	if int ( v [ 11 ] ) == 0 and int ( v [ 2 ] ) in [ 5 , 6 , 7 ] :
		return true
	return false

static func migrate_instance ( library : LegacyLibrary , item : Dictionary ) -> bool :
	if library == null or not item is Dictionary :
		return false
	if int ( item . get ( VERSION_KEY , 0 ) ) >= STAT_VERSION :
		return false
	if not item . has ( "id" ) or not item . has ( "uid" ) :
		return false
	var row_id := int ( item . id )
	if not needs_migration ( library , row_id ) :
		return false
	if not item . has ( "stats" ) or not item . has ( "base_stats" ) \
			or not ( item . get ( "stats" ) is Dictionary ) or not ( item . get ( "base_stats" ) is Dictionary ) :
		EquipmentRules . complete_instance ( library , item )
	var row : Dictionary = library . row ( 2 , row_id )
	var old_base : Dictionary = item . get ( "base_stats" , { } )
	var old_stats : Dictionary = item . get ( "stats" , { } )
	var random := RandomNumberGenerator . new ( )
	random . seed = int ( item . uid ) * 7919 + row_id
	var new_base : Dictionary = EquipmentRules . roll_base ( row . values , random )
	var new_stats : Dictionary = { }
	for key in EquipmentRules . STAT_KEYS :
		var old_b := int ( old_base . get ( key , 0 ) )
		var old_s := int ( old_stats . get ( key , 0 ) )
		new_stats [ key ] = int ( new_base . get ( key , 0 ) ) + ( old_s - old_b )
	item . base_stats = new_base
	item . stats = new_stats
	item [ VERSION_KEY ] = STAT_VERSION
	return true