class_name SuitRedistributionRules
extends RefCounted
## 【最终口径】套装档位动态重分配 + 绿/粉配套补齐。
## 前置：NonSetSuitRules.extend_tables 已构建 52 金套(q4) + 52 红套(q7)。
## 约束：
##  - 原始 q4 金套/q4 表2 行值与等级一律不改写、不偏移；金 q4 分布保持 [3,2,2,2,2,2]。
##  - 只调整运行时新增行：被移动的红补套成员、新补绿/粉副本成员。
##  - 旧套 0..143 的 set id/成员/表2 旧行完全不动。
## 档位映射（每角色）：源等级 65 -> 目标 15(band1)；源等级 55 -> 目标 20(band1)；其余等级不变。
## 配套：每个新增族（金套+红套）补 1 绿(q5) + 1 粉(q6) 套；绿件按目标等级同职业同槽位 q4 基准行克隆（不二次放大），
## 粉件克隆绿件 ×1.15；表21 组深拷贝自旧绿/粉源套（绿=1级控制档、粉=3级控制档），表5 效果 id 原样复用。
## 幂等：任一新增套装行带 COMPANION 哨兵即视为已构建，直接返回。

const COMPANION := "redist_companion"
const STAT_COL_START := 12
const STAT_COL_END := 30
## 源成员等级 -> 目标档位基准等级。
## 实际旧套分布为 [2,0,2,2,2,4]（不可移动），为使合计达到 [4,4,4,4,4,5]，
## 新增族需落 [2,4,2,2,2,1]：65(band0)->15(band1)，55(band5)->20(band1)；其余等级不变。
const RELEVEL := { 65 : 15, 55 : 20 }

static func extend_tables ( tables : Array ) -> void :
	for set_row in tables [ 13 ] . rows :
		if bool ( set_row . get ( COMPANION , false ) ) : return
	var families := _collect_families ( tables )
	_move_red_sets ( tables , families )
	_build_companions ( tables , families )

# ---------- 族清单 ----------
static func _collect_families ( tables : Array ) -> Array :
	var sets: Array = tables [ 13 ] . rows
	var items: Array = tables [ 2 ] . rows
	var gold_sets: Array = [ ]
	for set_row in sets :
		if bool ( set_row . get ( NonSetSuitRules . SENTINEL , false ) ) and int ( set_row . quality ) == 4 :
			gold_sets . append ( set_row )
	gold_sets . sort_custom ( func ( a , b ) : return int ( a . id ) < int ( b . id ) )
	var families: Array = [ ]
	for gold_set in gold_sets :
		var gold_member_id := int ( gold_set . values [ 4 ] [ 1 ] )
		var orig_level := int ( items [ gold_member_id ] . values [ 5 ] )
		var target_level := int ( RELEVEL . get ( orig_level , orig_level ) )
		var red_set_id := int ( gold_set . id ) + 1
		var red_set: Dictionary = sets [ red_set_id ] if red_set_id < sets . size ( ) else { }
		families . append ({
			"gold_id" : int ( gold_set . id ) ,
			"red_id" : red_set_id ,
			"role" : int ( items [ gold_member_id ] . values [ 8 ] ) ,
			"orig_level" : orig_level ,
			"target_level" : target_level ,
			"green_src" : int ( gold_set . get ( "green_source" , -1 ) ) ,
			"moved" : target_level != orig_level ,
		})
	return families

# ---------- 目标等级 q4 基准行（原始静态金防具，只读模板） ----------
static func _template_item ( tables : Array , role : int , level : int , slot : int ) -> Dictionary :
	for row in tables [ 2 ] . rows :
		var v: Array = row . values
		if int ( v [ 8 ] ) != role or int ( v [ 5 ] ) != level or int ( v [ 11 ] ) != slot : continue
		if int ( v [ 2 ] ) != 4 : continue
		return row
	return { }

static func _relabel_level_text ( name : String , old_level : int , new_level : int ) -> String :
	if old_level == new_level : return name
	var regex := RegEx . new ( )
	if regex . compile ( "(?<![0-9])%d(?=级)" % old_level ) != OK : return name
	return regex . sub ( name , str ( new_level ) , true )

# ---------- 1. 移动红套（仅运行时新增红行；金套/q4 不动） ----------
static func _move_red_sets ( tables : Array , families : Array ) -> void :
	var items: Array = tables [ 2 ] . rows
	var sets: Array = tables [ 13 ] . rows
	for family in families :
		if not bool ( family . moved ) : continue
		var red_set: Dictionary = sets [ int ( family . red_id ) ]
		var target_level := int ( family . target_level )
		for member in red_set . values . slice ( 4 ) :
			var red_id := int ( member [ 1 ] )
			var red_row: Dictionary = items [ red_id ]
			var slot := int ( red_row . values [ 11 ] )
			var template := _template_item ( tables , int ( family . role ) , target_level , slot )
			if template . is_empty ( ) : continue
			# gold_source 改指目标等级同职业同槽位原始 q4 基准件，保证高周期外推基于正确等级。
			red_row . gold_source = int ( template . id )
			for col in range ( STAT_COL_START , STAT_COL_END ) :
				var base := int ( template . values [ col ] )
				red_row . values [ col ] = EquipmentExpansionRules . boost ( base ) if base > 0 else 0
			red_row . values [ 5 ] = target_level
		red_set . values [ 0 ] = _relabel_level_text ( str ( red_set . values [ 0 ] ) , int ( family . orig_level ) , target_level )

# ---------- 2. 绿/粉配套 ----------
static func _append_group_copy ( tables : Array , source_set_id : int , tier_slot : int ) -> Array :
	var source_set: Dictionary = tables [ 13 ] . rows [ source_set_id ]
	var source_link: Array = source_set . values [ tier_slot ]
	if int ( source_link [ 0 ] ) != 21 or int ( source_link [ 1 ] ) < 0 :
		return [ - 1 , - 1 ]
	var source_group: Dictionary = tables [ 21 ] . rows [ int ( source_link [ 1 ] ) ]
	var new_group: Dictionary = {
		"id" : tables [ 21 ] . rows . size ( ) ,
		"source_offset" : 0 ,
		"values" : source_group . values . duplicate ( true ) ,
		"links" : [ ] ,
	}
	for link in source_group . links :
		new_group . links . append ( ( link as Array ) . duplicate ( true ) )
	tables [ 21 ] . rows . append ( new_group )
	return [ 21 , int ( new_group . id ) ]

static func _make_set ( tables : Array , set_id : int , name : String , source_set_id : int ,
		member_ids : Array , quality : int , gold_set_id : int , green_src : int ) -> Dictionary :
	var values: Array = [ name ]
	for tier_slot in range ( 1 , 4 ) :
		values . append ( _append_group_copy ( tables , source_set_id , tier_slot ) )
	for member_id in member_ids :
		values . append ( [ 2 , int ( member_id ) ] )
	return {
		"id" : set_id ,
		"source_offset" : 0 ,
		"values" : values ,
		"links" : [ ] ,
		COMPANION : true ,
		"source_set" : gold_set_id ,
		"green_source" : green_src ,
		"quality" : quality ,
	}

static func _theme_name ( gold_set : Dictionary , family : Dictionary ) -> String :
	var base := str ( gold_set . values [ 0 ] )
	return _relabel_level_text ( base , int ( family . orig_level ) , int ( family . target_level ) )

static func _member_by_slot ( tables : Array , gold_set : Dictionary , slot : int ) -> Dictionary :
	for m in gold_set . values . slice ( 4 ) :
		if int ( m [ 1 ] ) >= 0 :
			var row: Dictionary = tables [ 2 ] . rows [ int ( m [ 1 ] ) ]
			if int ( row . values [ 11 ] ) == slot : return row
	return { }

static func _build_companions ( tables : Array , families : Array ) -> void :
	var items: Array = tables [ 2 ] . rows
	var sets: Array = tables [ 13 ] . rows
	for family in families :
		var gold_set: Dictionary = sets [ int ( family . gold_id ) ]
		var role := int ( family . role )
		var target_level := int ( family . target_level )
		var green_src := int ( family . green_src )
		var pink_src := green_src + 44 if green_src >= 0 else -1
		var theme := _theme_name ( gold_set , family )

		# 绿套：以金套同槽位成员克隆（保留原家族装备名/描述/theme），基础数值 12..29 覆盖为目标等级
		# q4 模板行数值（不二次放大）；gold_source 指向目标等级模板；组拷贝自旧绿源套（1 级控制档）。
		var green_name := "绿·" + theme
		var green_set_id := sets . size ( )
		var green_member_ids: Array = [ ]
		for slot in [ 1 , 2 , 3 , 4 ] :
			var gold_member := _member_by_slot ( tables , gold_set , slot )
			var template := _template_item ( tables , role , target_level , slot )
			if gold_member . is_empty ( ) or template . is_empty ( ) : continue
			var green_id := EquipmentExpansionRules . _clone_item ( tables , int ( gold_member . id ) , 5 , "绿·" , "" , green_set_id , false )
			var green_row: Dictionary = items [ green_id ]
			for col in range ( STAT_COL_START , STAT_COL_END ) :
				var base := int ( template . values [ col ] )
				green_row . values [ col ] = base
			green_row . values [ 5 ] = target_level
			green_row . gold_source = int ( template . id )
			green_member_ids . append ( green_id )
		var green_source_set := green_src if green_src >= 0 else int ( gold_set . id )
		var green_set := _make_set ( tables , green_set_id , green_name , green_source_set , green_member_ids , 5 , int ( gold_set . id ) , green_src )
		sets . append ( green_set )

		# 粉套：克隆绿件 ×1.15；组拷贝自旧粉源套（3 级控制档）。
		var pink_name := "粉·" + theme
		var pink_set_id := sets . size ( )
		var pink_member_ids: Array = [ ]
		for green_member_id in green_member_ids :
			var pink_id := EquipmentExpansionRules . _clone_item ( tables , green_member_id , 6 , "粉·" , "绿·" , pink_set_id , true )
			var pink_row: Dictionary = items [ pink_id ]
			pink_row . green_source = int ( green_member_id )
			pink_member_ids . append ( pink_id )
		var pink_source_set := pink_src if pink_src >= 0 else green_set_id
		var pink_set := _make_set ( tables , pink_set_id , pink_name , pink_source_set , pink_member_ids , 6 , int ( gold_set . id ) , green_src )
		sets . append ( pink_set )

static func companion_set_rows ( tables : Array ) -> Array :
	var result: Array = [ ]
	for set_row in tables [ 13 ] . rows :
		if bool ( set_row . get ( COMPANION , false ) ) : result . append ( set_row )
	return result
