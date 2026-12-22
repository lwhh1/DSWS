class_name WeaponQualityRules
extends RefCounted
## 运行时武器品质扩展（v3）。
## 为表2 中每把 q4 金色武器（槽位0）追加 1 条 q5 绿武器行 + 1 条 q6 粉武器行，追加到表2末尾；
## 旧行 id/内容一律不改，既有 q7 红武行不改动、不补 pink_source。
## 倍率口径：
##   q5 绿 = 对 q4 金每个属性列取逆倍率（v>0：max(1, roundi(v/1.15))；0 保持 0）；
##   q6 粉 = boost(q5 绿) 逐列，boost(v)=(v*115+50)/100（v<=0 返回原值）；
##   既有 q7 红 = boost(q4 金) 旧行原样保持；链路关系：q6 ≈ q4 金（取整误差内），q7 = boost(q6) 量级。
## 溯源元信息：q5 行记 weapon_source_gold=q4_id；q6 行记 green_source=q5_id、weapon_source_gold=q4_id。

const WEAPON_SLOT := 0
const GOLD_QUALITY := 4
const GREEN_QUALITY := 5
const PINK_QUALITY := 6
const STAT_COL_START := 12
const STAT_COL_END := 30

static func boost ( value : int ) -> int :
	return ( value * 115 + 50 ) / 100 if value > 0 else value

static func inverse_boost ( value : int ) -> int :
	if value <= 0 : return 0
	return maxi ( 1 , int ( round ( float ( value ) / 1.15 ) ) )

static func extend_tables ( tables : Array ) -> void :
	## 幂等：已存在溯源标记行即说明本规则已追加过，直接返回。
	for row in tables [ 2 ] . rows :
		if int ( row . get ( "weapon_source_gold" , -1 ) ) >= 0 : return
	var sources : Array = [ ]
	for row in tables [ 2 ] . rows :
		var v : Array = row . values
		if int ( v [ 11 ] ) == WEAPON_SLOT and int ( v [ 2 ] ) == GOLD_QUALITY :
			sources . append ( row )
	sources . sort_custom ( func ( a , b ) : return int ( a . id ) < int ( b . id ) )
	for source in sources :
		_append_pair ( tables , source )

static func _append_pair ( tables : Array , source : Dictionary ) -> void :
	var gold_id := int ( source . id )
	var stripped := _strip_prefix ( str ( source . values [ 0 ] ) )
	# q5 绿武器副本
	var green : Dictionary = source . duplicate ( true )
	green . id = tables [ 2 ] . rows . size ( )
	green . values [ 0 ] = "绿·" + stripped
	green . values [ 2 ] = GREEN_QUALITY
	for col in range ( STAT_COL_START , STAT_COL_END ) :
		green . values [ col ] = inverse_boost ( int ( source . values [ col ] ) )
	green . values [ 30 ] = [ -1 , -1 ]
	green [ "weapon_source_gold" ] = gold_id
	tables [ 2 ] . rows . append ( green )
	var green_id := int ( green . id )
	# q6 粉武器副本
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

static func _strip_prefix ( name : String ) -> String :
	for prefix in [ "绿·" , "粉·" , "红·" ] :
		if name . begins_with ( prefix ) : return name . substr ( prefix . length ( ) )
	return name
