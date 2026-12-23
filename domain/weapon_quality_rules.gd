class_name WeaponQualityRules
extends RefCounted
## 运行时武器品质扩展（v5/v6：严格递增品质链；最终数值由 EquipmentStatSystemRules 统一公式覆盖）。
## 为表2 中每把 q4 金色武器（槽位0）追加 1 条 q5 绿武器行 + 1 条 q6 粉武器行，追加到表2末尾；
## 既有 q7 红武行保持原 id/顺序，但属性同步到新品质链（不再只对金武 ×1.15）。
## 品质阶梯（逐列 boost(v)=(v*115+50)/100，v<=0 返回原值；0 保持 0，min<=max）：
##   q4 金：表2 原静态行完全不变；
##   q5 绿 = boost(q4 金)；
##   q6 粉 = boost(q5 绿)（相对金 ×1.3225）；
##   q7 红 = boost(q6 粉)（相对金 ×1.5209）。
## 溯源元信息：q5 行记 weapon_source_gold=q4_id；q6 行记 green_source=q5_id、weapon_source_gold=q4_id；
## q7 红武行补 green_source=q5_id、pink_source=q6_id（保留 gold_source=q4_id），供高周期外推沿链计算。
## 旧存档统一迁移见 EquipmentStatSystemRules（equipment_stat_system_version=6）。

const WEAPON_SLOT := 0
const GOLD_QUALITY := 4
const GREEN_QUALITY := 5
const PINK_QUALITY := 6
const RED_QUALITY := 7
const STAT_COL_START := 12
const STAT_COL_END := 30

static func boost ( value : int ) -> int :
	return ( value * 115 + 50 ) / 100 if value > 0 else value

static func extend_tables ( tables : Array ) -> void :
	var has_pairs := false
	for row in tables [ 2 ] . rows :
		if row . has ( "weapon_source_gold" ) :
			has_pairs = true
			break
	if not has_pairs :
		var sources : Array = [ ]
		for row in tables [ 2 ] . rows :
			var v : Array = row . values
			if int ( v [ 11 ] ) == WEAPON_SLOT and int ( v [ 2 ] ) == GOLD_QUALITY :
				sources . append ( row )
		sources . sort_custom ( func ( a , b ) : return int ( a . id ) < int ( b . id ) )
		for source in sources :
			_append_pair ( tables , source )
	_sync_red_weapons ( tables )

static func _append_pair ( tables : Array , source : Dictionary ) -> void :
	var gold_id := int ( source . id )
	var stripped := _strip_prefix ( str ( source . values [ 0 ] ) )
	# q5 绿武器副本：沿金武 ×1.15（严格递增，不再逆推降低）。
	var green : Dictionary = source . duplicate ( true )
	green . id = tables [ 2 ] . rows . size ( )
	green . values [ 0 ] = "绿·" + stripped
	green . values [ 2 ] = GREEN_QUALITY
	for col in range ( STAT_COL_START , STAT_COL_END ) :
		green . values [ col ] = boost ( int ( source . values [ col ] ) )
	green . values [ 30 ] = [ -1 , -1 ]
	green [ "weapon_source_gold" ] = gold_id
	tables [ 2 ] . rows . append ( green )
	var green_id := int ( green . id )
	# q6 粉武器副本：boost(绿)。
	var pink : Dictionary = green . duplicate ( true )
	pink . id = tables [ 2 ] . rows . size ( )
	pink . values [ 0 ] = "粉·" + stripped
	pink . values [ 2 ] = PINK_QUALITY
	for col in range ( STAT_COL_START , STAT_COL_END ) :
		pink . values [ col ] = boost ( int ( green . values [ col ] ) )
	pink . values [ 30 ] = [ -1 , -1 ]
	pink [ "green_source" ] = green_id
	pink [ "weapon_source_gold" ] = gold_id
	tables [ 2 ] . rows . append ( pink )

static func _sync_red_weapons ( tables : Array ) -> void :
	## 红武行由 RedEquipmentRules 在粉色行生成之前追加，id 保持 1891.. 原布局；
	## 此处按同一品质链 boost(q6 粉) 重写属性并补 green_source/pink_source（幂等）。
	var pink_by_gold : Dictionary = { }
	for row in tables [ 2 ] . rows :
		var v : Array = row . values
		if int ( v [ 11 ] ) != WEAPON_SLOT or int ( v [ 2 ] ) != PINK_QUALITY : continue
		if not row . has ( "weapon_source_gold" ) : continue
		pink_by_gold [ int ( row . get ( "weapon_source_gold" , -1 ) ) ] = row
	for row in tables [ 2 ] . rows :
		var v : Array = row . values
		if int ( v [ 11 ] ) != WEAPON_SLOT or int ( v [ 2 ] ) != RED_QUALITY : continue
		var gold_id := int ( row . get ( "gold_source" , -1 ) )
		if not pink_by_gold . has ( gold_id ) : continue
		var pink : Dictionary = pink_by_gold [ gold_id ]
		for col in range ( STAT_COL_START , STAT_COL_END ) :
			row . values [ col ] = boost ( int ( pink . values [ col ] ) )
		row [ "pink_source" ] = int ( pink . id )
		row [ "green_source" ] = int ( pink . get ( "green_source" , -1 ) )
		# 防止极端数值导致上下限反转（boost 单调时不会触发）。
		for stat_index in 9 :
			var lo := STAT_COL_START + stat_index * 2
			var hi := lo + 1
			if int ( row . values [ lo ] ) > int ( row . values [ hi ] ) :
				var swap = row . values [ lo ]
				row . values [ lo ] = row . values [ hi ]
				row . values [ hi ] = swap

static func _strip_prefix ( name : String ) -> String :
	for prefix in [ "绿·" , "粉·" , "红·" ] :
		if name . begins_with ( prefix ) : return name . substr ( prefix . length ( ) )
	return name