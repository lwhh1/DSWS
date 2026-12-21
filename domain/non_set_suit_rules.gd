class_name NonSetSuitRules
extends RefCounted
## 非套装防具补齐：把现有金色(q4)/红色(q7)非套装防具按“同职业 + 同佩戴等级 + 4部位(胸/肩/腰/鞋)”编组，
## 每组各补 1 个金色套与 1 个红色套；新套 2/3/4 件组复用现有同职业、相近等级档绿色/红色源套装的表5效果链接，
## 直接复用原 effect id，不新造数值，不改动源套装/表5行。
## 所有新增行一律追加到表尾：既有表2行ID、既有表13套装ID/名称/成员/组链接均不偏移、不改写。
## 入口幂等：重复调用不重复追加（哨兵字段 non_set_suit 标记新增表13行）。

const ROLE_NAMES := [ "神将" , "灵猴" , "妖狐" , "骨魅" ]
## 档位索引：0=5/10级，1=15/20级，2=25/30级，3=35/40级，4=45/50级，5=55/60/65级
## 每档对应一个同职业绿色源套装（表13原44套内）；红色源套 = 绿色源套 + 88。
const GREEN_SOURCES := {
	0 : [ 18 , 0 , 1 , 3 , 5 , 7 ] ,
	1 : [ 19 , 9 , 10 , 12 , 14 , 16 ] ,
	2 : [ 31 , 22 , 23 , 25 , 27 , 29 ] ,
	3 : [ 42 , 33 , 34 , 36 , 38 , 40 ] ,
}
const SLOT_SUFFIXES := [ "法衣" , "法袍" , "胫甲" , "肩甲" , "护肩" , "束腰" , "护腰" , "腰带" , "项圈" ,
	"盔" , "纱" , "靴" , "屐" , "履" , "鞋" , "甲" , "铠" , "袍" , "衣" , "服" , "裳" , "裘" , "肩" , "足" , "带" ]
const QUALITY_PREFIXES := [ "金·" , "红·" , "粉·" , "绿·" ]
const SENTINEL := "non_set_suit"

static func extend_tables ( tables : Array ) -> void :
	## 幂等：任一新增表13行带哨兵即视为已构建，直接返回。
	for set_row in tables [ 13 ] . rows :
		if bool ( set_row . get ( SENTINEL , false ) ) : return
	_build ( tables )

static func _tier_for_level ( level : int ) -> int :
	if level <= 10 : return 0
	if level <= 20 : return 1
	if level <= 30 : return 2
	if level <= 40 : return 3
	if level <= 50 : return 4
	return 5

static func _strip_theme ( raw_name : String ) -> String :
	var theme := raw_name
	for prefix in QUALITY_PREFIXES :
		if theme . begins_with ( prefix ) : theme = theme . substr ( prefix . length ( ) )
	var changed := true
	while changed :
		changed = false
		for suffix in SLOT_SUFFIXES :
			if theme . length ( ) > suffix . length ( ) and theme . ends_with ( suffix ) :
				theme = theme . substr ( 0 , theme . length ( ) - suffix . length ( ) )
				changed = true
	return theme if not theme . is_empty ( ) else raw_name

static func _key_cmp ( a : String , b : String ) -> bool :
	var pa := a . split ( "|" )
	var pb := b . split ( "|" )
	var ra := int ( pa [ 0 ] ) ; var rb := int ( pb [ 0 ] )
	if ra != rb : return ra < rb
	return int ( pa [ 1 ] ) < int ( pb [ 1 ] )

static func _unique_name ( name : String , used : Dictionary ) -> String :
	if not used . has ( name ) :
		used [ name ] = true
		return name
	var index := 2
	while used . has ( "%s·%d" % [ name , index ] ) : index += 1
	var candidate := "%s·%d" % [ name , index ]
	used [ candidate ] = true
	return candidate

static func _append_group_copy ( tables : Array , source_set_id : int , tier_slot : int ) -> Array :
	## 复制源套装某一档位的表21组行（深拷贝 links，effect id 原样保留），返回新组链接 [21, new_group_id]。
	var source_set : Dictionary = tables [ 13 ] . rows [ source_set_id ]
	var source_link : Array = source_set . values [ tier_slot ]
	if int ( source_link [ 0 ] ) != 21 or int ( source_link [ 1 ] ) < 0 :
		return [ - 1 , - 1 ]
	var source_group : Dictionary = tables [ 21 ] . rows [ int ( source_link [ 1 ] ) ]
	var new_group : Dictionary = {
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
		member_ids : Array , quality : int , green_source_id : int ) -> Dictionary :
	var values : Array = [ name ]
	for tier_slot in range ( 1 , 4 ) :
		values . append ( _append_group_copy ( tables , source_set_id , tier_slot ) )
	for member_id in member_ids :
		values . append ( [ 2 , int ( member_id ) ] )
	return {
		"id" : set_id ,
		"source_offset" : 0 ,
		"values" : values ,
		"links" : [ ] ,
		SENTINEL : true ,
		"source_set" : source_set_id ,
		"green_source" : green_source_id ,
		"quality" : quality ,
	}

static func _build ( tables : Array ) -> void :
	var items : Array = tables [ 2 ] . rows
	var sets : Array = tables [ 13 ] . rows
	var groups : Dictionary = { }
	for row in items :
		var v : Array = row . values
		var slot := int ( v [ 11 ] )
		if slot == 0 : continue
		var q := int ( v [ 2 ] )
		var linked := int ( v [ 30 ] [ 0 ] ) == 13 and int ( v [ 30 ] [ 1 ] ) >= 0
		# q5/q6 绿粉套装件与已有 q7 红套装件均已带链接；此处只收拢未入套的 q4 金防具。
		if q != 4 or linked : continue
		var key := "%d|%d" % [ int ( v [ 8 ] ) , int ( v [ 5 ] ) ]
		if not groups . has ( key ) : groups [ key ] = { 1 : [ ] , 2 : [ ] , 3 : [ ] , 4 : [ ] }
		groups [ key ] [ slot ] . append ( int ( row . id ) )

	## 红色非套装防具经 gold_source 反查对应金色件。
	var red_by_gold : Dictionary = { }
	for row in items :
		if int ( row . values [ 2 ] ) != 7 : continue
		if int ( row . values [ 11 ] ) == 0 : continue
		if int ( row . values [ 30 ] [ 1 ] ) >= 0 : continue
		red_by_gold [ int ( row . get ( "gold_source" , - 1 ) ) ] = int ( row . id )

	var used_names : Dictionary = { }
	for existing in sets : used_names [ str ( existing . values [ 0 ] ) ] = true

	var keys := groups . keys ( )
	keys . sort_custom ( _key_cmp )
	for key in keys :
		var g = groups [ key ]
		var parts: Array = str ( key ) . split ( "|" )
		var role := int ( parts [ 0 ] )
		var level := int ( parts [ 1 ] )
		var gold_members : Array = [ ]
		var slots_ok := true
		for slot in [ 1 , 2 , 3 , 4 ] :
			if g [ slot ] . size ( ) != 1 :
				slots_ok = false
			else :
				gold_members . append ( int ( g [ slot ] [ 0 ] ) )
		if not slots_ok :
			continue
		var tier := _tier_for_level ( level )
		var green_src := int ( GREEN_SOURCES [ role ] [ tier ] )
		var red_src := green_src + 88
		var theme := _strip_theme ( str ( items [ gold_members [ 0 ] ] . values [ 0 ] ) )
		var gold_name := _unique_name ( "%s%d级·%s套装" % [ ROLE_NAMES [ role ] , level , theme ] , used_names )
		var red_name := _unique_name ( "红·" + gold_name , used_names )

		var gold_set_id := sets . size ( )
		var gold_set := _make_set ( tables , gold_set_id , gold_name , green_src , gold_members , 4 , green_src )
		sets . append ( gold_set )
		for member_id in gold_members :
			items [ member_id ] . values [ 30 ] = [ 13 , gold_set_id ]

		var red_members : Array = [ ]
		for member_id in gold_members :
			red_members . append ( int ( red_by_gold . get ( member_id , - 1 ) ) )
		var red_set_id := sets . size ( )
		var red_set := _make_set ( tables , red_set_id , red_name , red_src , red_members , 7 , green_src )
		sets . append ( red_set )
		for member_id in red_members :
			if member_id >= 0 :
				items [ member_id ] . values [ 30 ] = [ 13 , red_set_id ]

static func new_set_rows ( tables : Array ) -> Array :
	## 供测试/报告读取：返回所有新增套装行（带哨兵）。
	var result : Array = [ ]
	for set_row in tables [ 13 ] . rows :
		if bool ( set_row . get ( SENTINEL , false ) ) : result . append ( set_row )
	return result
