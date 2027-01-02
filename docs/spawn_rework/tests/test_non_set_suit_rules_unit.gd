extends SceneTree

## 非套装防具补齐（NonSetSuitRules）单元 + 真实战斗生效验收。
## 覆盖：旧144套逐项不变、新104套结构/回链/效果引用、2/3/4件档位累加生效、
## 混穿/单件不触发、武器不计入、装备效果与 hero_stats 真实消费、幂等。

var failed := 0
var passed := 0

var lib: LegacyLibrary
var tables: Array
var items: Array
var sets: Array

func check ( name : String , ok : bool , extra : String = "" ) -> void :
	if ok :
		passed += 1
	else :
		failed += 1
		print ( "FAIL " , name , " " , extra )

func _tier_effects ( set_row : Dictionary , tier : int ) -> Array :
	var link: Array = set_row . values [ tier ]
	var out: Array = [ ]
	if int ( link [ 0 ] ) == 21 and int ( link [ 1 ] ) >= 0 :
		for l in tables [ 21 ] . rows [ int ( link [ 1 ] ) ] . links :
			if int ( l [ 0 ] ) == 5 : out . append ( int ( l [ 1 ] ) )
	return out

func _member_ids ( set_row : Dictionary ) -> Array :
	var out: Array = [ ]
	for m in set_row . values . slice ( 4 ) : out . append ( int ( m [ 1 ] ) )
	return out

func _state_with ( item_ids : Array ) -> Dictionary :
	var state: Dictionary = { "hero" : 0 , "level" : 30 , "equipped" : { } , "equipment" : [ ] , "active_soul" : - 1 }
	for i in item_ids . size ( ) :
		var uid := i + 1
		state . equipment . append ( { "uid" : uid , "id" : item_ids [ i ] , "stats" : { } , "gems" : [ - 1 , - 1 , - 1 , - 1 ] , "rare_attributes" : [ ] } )
		state . equipped [ str ( uid ) ] = uid
	return state

func _ids_eq ( a : Array , b : Array ) -> bool :
	if a . size ( ) != b . size ( ) : return false
	var sa := a . duplicate ( ) ; sa . sort ( )
	var sb := b . duplicate ( ) ; sb . sort ( )
	return sa == sb

func _init ( ) -> void :
	lib = LegacyLibrary . new ( )
	lib . load_tables ( )
	tables = lib . tables
	items = tables [ 2 ] . rows
	sets = tables [ 13 ] . rows

	_section_baseline_invariance ( )
	_section_new_structure ( )
	_section_effect_wiring ( )
	_section_combat_stats ( )
	_section_idempotence ( )

	print ( "NON_SET_SUIT_RULES_UNIT passed=%d failed=%d" % [ passed , failed ] )
	quit ( 1 if failed > 0 else 0 )

# ---------- 1. 旧144套逐项不变（调用 NonSetSuitRules 前后快照比对） ----------
func _section_baseline_invariance ( ) -> void :
	print ( "== baseline invariance ==" )
	var raw_lib := LegacyLibrary . new ( )
	var raw: Array = raw_lib . read_json ( "tables.json" )
	GemRules . extend_table ( raw [ 1 ] )
	PinkEquipmentRules . extend_tables ( raw )
	RedEquipmentRules . extend_tables ( raw )
	EquipmentExpansionRules . extend_tables ( raw )
	var snap_sets: Array = [ ]
	for s in raw [ 13 ] . rows : snap_sets . append ( s . duplicate ( true ) )
	var snap_links: Dictionary = { }
	for row in raw [ 2 ] . rows :
		snap_links [ int ( row . id ) ] = ( row . values [ 30 ] as Array ) . duplicate ( true )
	NonSetSuitRules . extend_tables ( raw )
	SuitRedistributionRules . extend_tables ( raw )
	WeaponQualityRules . extend_tables ( raw )
	ShenjiangWeaponVariants . extend_tables ( raw )

	check ( "pipeline final set count matches load_tables" , raw [ 13 ] . rows . size ( ) == sets . size ( ) , str ( sets . size ( ) ) )
	check ( "pipeline final item count matches load_tables" , raw [ 2 ] . rows . size ( ) == items . size ( ) , str ( items . size ( ) ) )
	var old_count := snap_sets . size ( )
	check ( "old set count baseline 144" , old_count == 144 , str ( old_count ) )
	var old_set_bad := 0
	for i in old_count :
		if raw [ 13 ] . rows [ i ] . values != snap_sets [ i ] . values : old_set_bad += 1
	check ( "old 144 sets id/name/members/group links unchanged" , old_set_bad == 0 , str ( old_set_bad ) )
	var old_member_bad := 0
	for s in snap_sets :
		for m in s . values . slice ( 4 ) :
			var mid := int ( m [ 1 ] )
			if raw [ 2 ] . rows [ mid ] . values [ 30 ] != snap_links [ mid ] : old_member_bad += 1
	check ( "old set members' set links unchanged" , old_member_bad == 0 , str ( old_member_bad ) )
	# 旧表2行ID不偏移：新增件全部追加在尾部
	check ( "no old table2 row removed" , raw [ 2 ] . rows . size ( ) >= 1891 )

# ---------- 2. 新套装结构校验 ----------
func _section_new_structure ( ) -> void :
	print ( "== new set structure ==" )
	var news := NonSetSuitRules . new_set_rows ( tables )
	check ( "new sets total 104" , news . size ( ) == 104 , str ( news . size ( ) ) )
	var gold := 0 ; var red := 0
	for s in news :
		if int ( s . quality ) == 4 : gold += 1
		elif int ( s . quality ) == 7 : red += 1
	check ( "new gold sets 52" , gold == 52 , str ( gold ) )
	check ( "new red sets 52" , red == 52 , str ( red ) )

	var old_names: Dictionary = { }
	for i in range ( 144 ) : old_names [ str ( sets [ i ] . values [ 0 ] ) ] = true
	var used: Dictionary = { }
	for s in news :
		var q = int ( s . quality )
		var name := str ( s . values [ 0 ] )
		check ( "new set name non-empty" , not name . is_empty ( ) )
		check ( "new set name not colliding with old 144" , not old_names . has ( name ) , name )
		check ( "new set name unique" , not used . has ( name ) , name )
		used [ name ] = true
		var mids := _member_ids ( s )
		check ( "new set %s has exactly 4 members" % name , mids . size ( ) == 4 , str ( mids . size ( ) ) )
		var slots: Dictionary = { }
		var role := -1 ; var level := -1 ; var role_bad := false ; var level_bad := false
		for mid in mids :
			var row: Dictionary = items [ mid ]
			var v: Array = row . values
			if int ( v [ 2 ] ) != q : structure_loop_check ( "member quality matches set", name, mid, "q=%d" % int(v[2]) )
			var slot := int ( v [ 11 ] )
			slots [ slot ] = int ( slots . get ( slot , 0 ) ) + 1
			if int ( v [ 30 ] [ 1 ] ) != int ( s . id ) : structure_loop_check ( "member回链 set id", name, mid, str(v[30]) )
			if role < 0 : role = int ( v [ 8 ] )
			elif int ( v [ 8 ] ) != role : role_bad = true
			if level < 0 : level = int ( v [ 5 ] )
			elif int ( v [ 5 ] ) != level : level_bad = true
		check ( "new set %s same role" % name , not role_bad )
		check ( "new set %s same level" % name , not level_bad )
		var slot_ok := slots . has ( 1 ) and slots . has ( 2 ) and slots . has ( 3 ) and slots . has ( 4 ) \
			and int ( slots [ 1 ] ) == 1 and int ( slots [ 2 ] ) == 1 and int ( slots [ 3 ] ) == 1 and int ( slots [ 4 ] ) == 1
		check ( "new set %s slots 1/2/3/4 each one" % name , slot_ok , str ( slots ) )
		# 2/3/4 组结构有效且 effect id 合法
		for tier in range ( 1 , 4 ) :
			var link: Array = s . values [ tier ]
			var gid := int ( link [ 1 ] )
			check ( "new set %s tier%d links to table21" % [ name , tier ] , int ( link [ 0 ] ) == 21 and gid >= 0 and gid < tables [ 21 ] . rows . size ( ) )
			if gid < 0 or gid >= tables [ 21 ] . rows . size ( ) : continue
			var group: Dictionary = tables [ 21 ] . rows [ gid ]
			var eff := _tier_effects ( s , tier )
			check ( "new set %s tier%d group non-empty" % [ name , tier ] , not eff . is_empty ( ) , str ( eff ) )
			for eid in eff :
				check ( "effect %d valid table5 row" % eid , eid >= 0 and eid < tables [ 5 ] . rows . size ( ) )

	# 武器：全部仍无套链接，且不出现在任何套装成员中
	var member_ids: Dictionary = { }
	for s in sets :
		for m in s . values . slice ( 4 ) : member_ids [ int ( m [ 1 ] ) ] = true
	var weapon_bad := 0
	for row in items :
		if int ( row . values [ 11 ] ) != 0 : continue
		if int ( row . values [ 30 ] [ 1 ] ) >= 0 : weapon_bad += 1
		if member_ids . has ( int ( row . id ) ) : weapon_bad += 1
	check ( "all weapons remain non-set and are not set members" , weapon_bad == 0 , str ( weapon_bad ) )

	# q5/q6 原套装件链接不变（计数 + 抽样）
	var q5_linked := 0 ; var q6_linked := 0
	for row in items :
		var q = int ( row . values [ 2 ] )
		if int ( row . values [ 30 ] [ 1 ] ) < 0 : continue
		if q == 5 : q5_linked += 1
		elif q == 6 : q6_linked += 1
	check ( "q5 set pieces 416 (208 old + 208 companion)" , q5_linked == 416 , str ( q5_linked ) )
	check ( "q6 set pieces 416 (208 old + 208 companion)" , q6_linked == 416 , str ( q6_linked ) )

	# q4 非套防具全部归入新金套；q7 原始非套防具（带 gold_source）全部归入新红套，旧红套装件不动
	var new_member_ids: Dictionary = { }
	for s in news :
		for m in s . values . slice ( 4 ) : new_member_ids [ int ( m [ 1 ] ) ] = true
	var gold_in_new := 0 ; var gold_unlinked := 0
	var red_src_in_new := 0 ; var red_src_missing := 0
	for row in items :
		var q = int ( row . values [ 2 ] )
		if int ( row . values [ 11 ] ) == 0 : continue
		var linked = int ( row . values [ 30 ] [ 1 ] ) >= 0
		if q == 4 :
			if linked : gold_in_new += 1
			else : gold_unlinked += 1
		elif q == 7 and int ( row . get ( "gold_source" , - 1 ) ) >= 0 :
			if new_member_ids . has ( int ( row . id ) ) : red_src_in_new += 1
			else : red_src_missing += 1
	check ( "208 gold armor all linked to new gold sets" , gold_in_new == 208 and gold_unlinked == 0 , "%d/%d" % [ gold_in_new , gold_unlinked ] )
	check ( "208 red source armor all linked to new red sets" , red_src_in_new == 208 and red_src_missing == 0 , "%d/%d" % [ red_src_in_new , red_src_missing ] )

func structure_loop_check ( label : String , name : String , mid : int , extra : String ) -> void :
	check ( "%s %s member=%d" % [ label , name , mid ] , false , extra )

# ---------- 3. 套装效果接线：2/3/4 档累加、混穿/单件不触发 ----------
func _section_effect_wiring ( ) -> void :
	print ( "== effect wiring ==" )
	var news := NonSetSuitRules . new_set_rows ( tables )
	var by_source: Dictionary = { }
	for s in news :
		by_source [ int ( s . source_set ) ] = s
	# 属性类样本：源绿套0（2pc 211/332, 3pc 213, 4pc 214）
	var attr_gold: Dictionary = by_source . get ( 0 , { } )
	check ( "attr gold sample exists" , not attr_gold . is_empty ( ) )
	# 反伤样本：源绿套7（4pc 250 type14）
	var reflect_gold: Dictionary = by_source . get ( 7 , { } )
	check ( "reflect gold sample exists" , not reflect_gold . is_empty ( ) )
	# 回血样本：源绿套23（4pc 419 type18）
	var heal_gold: Dictionary = by_source . get ( 23 , { } )
	check ( "heal gold sample exists" , not heal_gold . is_empty ( ) )
	# 红色样本：源红套88
	var red_by_source: Dictionary = { }
	for s in news :
		if int ( s . quality ) == 7 : red_by_source [ int ( s . source_set ) ] = s
	var attr_red: Dictionary = red_by_source . get ( 88 , { } )
	check ( "attr red sample exists" , not attr_red . is_empty ( ) )

	_wire_one_set ( attr_gold , "attr gold" )
	_wire_one_set ( reflect_gold , "reflect gold" )
	_wire_one_set ( heal_gold , "heal gold" )
	_wire_one_set ( attr_red , "attr red" )

	# 混穿：两套各1件 → 无套装效果
	if not attr_gold . is_empty ( ) and not reflect_gold . is_empty ( ) :
		var a: int = _member_ids ( attr_gold ) [ 0 ]
		var b: int = _member_ids ( reflect_gold ) [ 0 ]
		var mixed := EquipmentRules . active_suit_effects ( lib , [ { "id" : a } , { "id" : b } ] )
		check ( "mixed 1+1 different sets no suit effect" , mixed . is_empty ( ) , str ( mixed ) )

func _wire_one_set ( set_row : Dictionary , label : String ) -> void :
	if set_row . is_empty ( ) : return
	var mids := _member_ids ( set_row )
	var e2 := _tier_effects ( set_row , 1 )
	var e3 := _tier_effects ( set_row , 2 )
	var e4 := _tier_effects ( set_row , 3 )
	check ( "%s tier2 non-empty" % label , not e2 . is_empty ( ) )
	check ( "%s tier3 non-empty" % label , not e3 . is_empty ( ) )
	check ( "%s tier4 non-empty" % label , not e4 . is_empty ( ) )
	check ( "%s tiers distinct" % label , not _ids_eq ( e2 , e3 ) and not _ids_eq ( e3 , e4 ) and not _ids_eq ( e2 , e4 ) )

	var one := EquipmentRules . active_suit_effects ( lib , [ { "id" : mids [ 0 ] } ] )
	check ( "%s 1 piece no effect" % label , one . is_empty ( ) , str ( one ) )

	var two := EquipmentRules . active_suit_effects ( lib , [ { "id" : mids [ 0 ] } , { "id" : mids [ 1 ] } ] )
	check ( "%s 2 pieces = tier2 only" % label , _ids_eq ( two , e2 ) , str ( two ) )

	var three := EquipmentRules . active_suit_effects ( lib , [ { "id" : mids [ 0 ] } , { "id" : mids [ 1 ] } , { "id" : mids [ 2 ] } ] )
	var expect23 := e2 . duplicate ( ) ; expect23 . append_array ( e3 )
	check ( "%s 3 pieces = tier2+tier3 (no tier4)" % label , _ids_eq ( three , expect23 ) and not three . has ( e4 [ 0 ] ) , str ( three ) )

	var four := EquipmentRules . active_suit_effects ( lib , [ { "id" : mids [ 0 ] } , { "id" : mids [ 1 ] } , { "id" : mids [ 2 ] } , { "id" : mids [ 3 ] } ] )
	var expect234 := expect23 . duplicate ( ) ; expect234 . append_array ( e4 )
	check ( "%s 4 pieces = tier2+tier3+tier4" % label , _ids_eq ( four , expect234 ) , str ( four ) )

# ---------- 4. 真实消费：equipped_effects / hero_stats / 战斗结算 ----------
func _section_combat_stats ( ) -> void :
	print ( "== combat stats ==" )
	var news := NonSetSuitRules . new_set_rows ( tables )
	var by_source: Dictionary = { }
	for s in news : by_source [ int ( s . source_set ) ] = s
	var attr_gold: Dictionary = by_source . get ( 0 , { } )
	var reflect_gold: Dictionary = by_source . get ( 7 , { } )
	var heal_gold: Dictionary = by_source . get ( 23 , { } )

	var base_stats := CombatRules . hero_stats ( lib , _state_with ( [ ] ) )

	if not attr_gold . is_empty ( ) :
		var mids := _member_ids ( attr_gold )
		var effects := EquipmentRules . equipped_effects ( lib , _state_with ( mids ) . equipment )
		var stat_types := { 1 : "max_hp" , 4 : "defense" , 5 : "hit" }
		var stats4 := CombatRules . hero_stats ( lib , _state_with ( mids ) )
		for type in stat_types :
			check ( "attr gold 4pc effect type%d merged" % type , effects . has ( type ) )
		check ( "attr gold 4pc max_hp > base" , int ( stats4 . max_hp ) > int ( base_stats . max_hp ) , "%d>%d" % [ stats4 . max_hp , base_stats . max_hp ] )
		check ( "attr gold 4pc defense > base" , int ( stats4 . defense ) > int ( base_stats . defense ) )
		check ( "attr gold 4pc hit > base" , int ( stats4 . hit ) > int ( base_stats . hit ) )
		# 2pc 控制效果进入 control_attacks
		var stats2 := CombatRules . hero_stats ( lib , _state_with ( mids . slice ( 0 , 2 ) ) )
		check ( "attr gold 2pc control_attacks non-empty" , not ( stats2 . get ( "control_attacks" , [ ] ) as Array ) . is_empty ( ) , str ( stats2 . get ( "control_attacks" , [ ] ) ) )

	if not reflect_gold . is_empty ( ) :
		var mids := _member_ids ( reflect_gold )
		var effects := EquipmentRules . equipped_effects ( lib , _state_with ( mids ) . equipment )
		check ( "reflect gold 4pc type14 in merged effects" , effects . has ( 14 ) , str ( effects . keys ( ) ) )
		var stats4 := CombatRules . hero_stats ( lib , _state_with ( mids ) )
		check ( "reflect gold 4pc damage_effects has 14" , stats4 . get ( "damage_effects" , { } ) . has ( "14" ) , str ( stats4 . get ( "damage_effects" , { } ) ) )
		var refl: Dictionary = stats4 . damage_effects [ "14" ]
		check ( "reflect chance/value real numbers" , int ( refl . chance ) > 0 and int ( refl . value ) > 0 , str ( refl ) )
		# 真实 proc 辅助函数（combat_arena.gd:1306 同款调用）
		var rng := RandomNumberGenerator . new ( ) ; rng . seed = 424242
		var proc := CombatRules . proc_value ( effects , 14 , rng )
		check ( "reflect proc_value returns 0 or reflected value" , proc >= 0 , str ( proc ) )

	if not heal_gold . is_empty ( ) :
		var mids := _member_ids ( heal_gold )
		var stats4 := CombatRules . hero_stats ( lib , _state_with ( mids ) )
		check ( "heal gold 4pc damage_effects has 18 (kill-heal)" , stats4 . get ( "damage_effects" , { } ) . has ( "18" ) , str ( stats4 . get ( "damage_effects" , { } ) ) )

	# 真实伤害结算：构造带减伤(type13)的防守方，走 CombatRules.damage 结算，验证 damage_effects 被真实消费
	var attacker: Dictionary = { "level" : 30 , "attack" : 1000 , "defense" : 0 , "critical" : 0 , "attack_percent" : 0 }
	var defender: Dictionary = { "level" : 30 , "attack" : 0 , "defense" : 0 , "critical" : 0 , "attack_percent" : 0 ,
		"damage_effects" : { "13" : { "chance" : 100 , "value" : 50 } } }
	var rng2 := RandomNumberGenerator . new ( ) ; rng2 . seed = 7
	var roll_damage := CombatRules . roll_damage ( attacker , defender , 100 , rng2 , 0 , 0 , false , 0 , Vector2i . ZERO , 0 )
	check ( "CombatRules.damage reduction triggers type13" , roll_damage . triggered_effects . has ( 13 ) , str ( roll_damage . triggered_effects ) )

# ---------- 5. 幂等 ----------
func _section_idempotence ( ) -> void :
	print ( "== idempotence ==" )
	var item_before: int = items . size ( )
	var set_before: int = sets . size ( )
	var group_before: int = tables [ 21 ] . rows . size ( )
	var link_before: Dictionary = { }
	for row in items : link_before [ int ( row . id ) ] = ( row . values [ 30 ] as Array ) . duplicate ( true )
	NonSetSuitRules . extend_tables ( tables )
	NonSetSuitRules . extend_tables ( tables )
	check ( "idempotent item rows" , items . size ( ) == item_before , str ( items . size ( ) ) )
	check ( "idempotent set rows" , sets . size ( ) == set_before , str ( sets . size ( ) ) )
	check ( "idempotent group rows" , tables [ 21 ] . rows . size ( ) == group_before )
	var link_bad := 0
	for row in items :
		if row . values [ 30 ] != link_before [ int ( row . id ) ] : link_bad += 1
	check ( "idempotent set links unchanged" , link_bad == 0 , str ( link_bad ) )
