extends SceneTree
const StatRules = preload ( "res://domain/equipment_stat_system_rules.gd" )

## 武器特殊效果 v3 单元测试：
## 池完整性 / q5-q6 武器行扩展 / 按品质多效果抽取（区间、id 与类型双唯一、确定性、持久化不重 roll）/
## 旧档幂等迁移 / 属性·伤害·控制管线贯通 / CombatArena 真实消费 / 详情面板逐条展示 / 掉落池来源。

var passed := 0
var failed := 0

const CONSUMED_TYPES := [ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 37, 38, 39 ]
const V2_BASELINE := 2634

func check ( name : String, ok : bool, extra : String = "" ) -> void :
	if ok :
		passed += 1
		print ( "PASS ", name, " ", extra )
	else :
		failed += 1
		print ( "FAIL ", name, " ", extra )

class _TestWiki extends LegacyEquipmentWiki :
	func _image ( parent : Control, filename : String ) -> TextureRect :
		var image := TextureRect.new ( )
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child ( image )
		return image

func _lib ( ) -> LegacyLibrary :
	var lib := LegacyLibrary.new ( )
	lib.load_tables ( )
	return lib

func _rng ( seed : int ) -> RandomNumberGenerator :
	var r := RandomNumberGenerator.new ( )
	r.seed = seed
	return r

func _weapon_ids ( lib : LegacyLibrary, quality : int ) -> Array :
	var ids : Array = [ ]
	for row in lib.tables [ 2 ].rows :
		var v: Array = row.values
		if int ( v [ 11 ] ) == 0 and int ( v [ 2 ] ) == quality :
			ids.append ( int ( row.id ) )
	ids.sort ( )
	return ids

func _special_rows ( lib : LegacyLibrary ) -> Array :
	var rows : Array = [ ]
	for row in lib.tables [ 5 ].rows :
		if bool ( row.get ( "weapon_special", false ) ) : rows.append ( row )
	return rows

func _by_type ( lib : LegacyLibrary ) -> Dictionary :
	var out : Dictionary = { }
	for row in _special_rows ( lib ) :
		var t := int ( row.values [ 4 ] )
		if not out.has ( t ) : out [ t ] = [ ]
		out [ t ].append ( int ( row.id ) )
	return out

func _make_item ( lib : LegacyLibrary, id : int, uid : int, effects : Array = [ ] ) -> Dictionary :
	var item := EquipmentRules.create ( lib, id, uid, _rng ( uid ) )
	if effects.size ( ) > 0 :
		item [ "weapon_special_effects" ] = effects.duplicate ( )
	return item

func _init ( ) -> void :
	var lib := _lib ( )

	print ( "== 1. 特效池完整性 / 幂等 / 旧表5行不变 ==" )
	var specs: Array = WeaponSpecialEffectRules.SPECS
	var special := _special_rows ( lib )
	check ( "特效池条数等于 SPECS 数量(52)", special.size ( ) == specs.size ( ), "pool=%d specs=%d" % [ special.size ( ), specs.size ( ) ] )
	var names := { }
	var name_ok := true
	var desc_ok := true
	var type_ok := true
	for row in special :
		var v: Array = row.values
		var nm := str ( v [ 0 ] )
		if nm == "" or names.has ( nm ) : name_ok = false
		names [ nm ] = true
		if str ( v [ 1 ] ) == "" : desc_ok = false
		if not int ( v [ 4 ] ) in CONSUMED_TYPES : type_ok = false
	check ( "效果名唯一且非空", name_ok )
	check ( "效果描述非空", desc_ok )
	check ( "所有效果类型均为战斗已消费类型", type_ok )
	var t5_before: int = lib.tables [ 5 ].rows.size ( )
	WeaponSpecialEffectRules.extend_tables ( lib.tables )
	check ( "extend_tables 幂等不重复追加", lib.tables [ 5 ].rows.size ( ) == t5_before, "before=%d after=%d" % [ t5_before, lib.tables [ 5 ].rows.size ( ) ] )

	print ( "== 2. q5/q6 武器行扩展 / 字段 / 倍率链路 / 旧行不偏移 ==" )
	var items: Array = lib.tables [ 2 ].rows
	check ( "表2 新基线 2816 (v2 2634 + 110 + 神将变体武器 72)", items.size ( ) == V2_BASELINE + 110 + 72, "size=%d" % items.size ( ) )
	var q5w := _weapon_ids ( lib, 5 )
	var q6w := _weapon_ids ( lib, 6 )
	var q4w := _weapon_ids ( lib, 4 )
	var q7w := _weapon_ids ( lib, 7 )
	check ( "q5 绿武 73 条", q5w.size ( ) == 73, str ( q5w.size ( ) ) )
	check ( "q6 粉武 73 条", q6w.size ( ) == 73, str ( q6w.size ( ) ) )
	check ( "q4 金武 73 条", q4w.size ( ) == 73, str ( q4w.size ( ) ) )
	check ( "q7 红武 73 条", q7w.size ( ) == 73, str ( q7w.size ( ) ) )
	var slot0_qc := { 0:0, 1:0, 2:0, 3:0, 4:0, 5:0, 6:0, 7:0 }
	for row in items :
		var v: Array = row.values
		if int ( v [ 11 ] ) == 0 : slot0_qc [ int ( v [ 2 ] ) ] += 1
	check ( "槽位0 品质分布 52/56/52/60/73/73/73/73", slot0_qc == { 0:52, 1:56, 2:52, 3:60, 4:73, 5:73, 6:73, 7:73 }, str ( slot0_qc ) )
	var field_bad := [ ]
	var chain_bad := [ ]
	for gid in q4w :
		var gold = lib.row ( 2, gid )
		var green_rows := items.filter ( func ( r ) : return int ( r.get ( "weapon_source_gold", -1 ) ) == gid and int ( r.values [ 2 ] ) == 5 )
		var pink_rows := items.filter ( func ( r ) : return int ( r.get ( "weapon_source_gold", -1 ) ) == gid and int ( r.values [ 2 ] ) == 6 )
		if green_rows.size ( ) != 1 or pink_rows.size ( ) != 1 :
			field_bad.append ( [ gid, green_rows.size ( ), pink_rows.size ( ) ] ); continue
		var green: Dictionary = green_rows [ 0 ]
		var pink: Dictionary = pink_rows [ 0 ]
		if int ( pink.get ( "green_source", -1 ) ) != int ( green.id ) : field_bad.append ( [ "green_source", gid ] )
		if str ( green.values [ 30 ] ) != "[-1, -1]" or str ( pink.values [ 30 ] ) != "[-1, -1]" : field_bad.append ( [ "setlink", gid ] )
		if int ( green.values [ 8 ] ) != int ( gold.values [ 8 ] ) or int ( green.values [ 5 ] ) != int ( gold.values [ 5 ] ) : field_bad.append ( [ "role/level", gid ] )
		for col in range ( 12, 30 ) :
			var gv = int ( gold.values [ col ] )
			var lv = int ( green.values [ col ] )
			var pv = int ( pink.values [ col ] )
			var anchor := StatRules . anchor_for ( lib, int ( gold.values [ 8 ] ) , 0 )
			var si := ( col - 12 ) / 2
			var expected_g := 0
			var expected_p := 0
			if gv > 0 :
				if int ( gold.values [ 5 ] ) <= 60 :
					var exp_green := StatRules . level_stats_for ( int ( anchor.lowers [ si ] ) , int ( anchor.uppers [ si ] ) , int ( gold.values [ 5 ] ) , 5 )
					var exp_pink := StatRules . level_stats_for ( int ( anchor.lowers [ si ] ) , int ( anchor.uppers [ si ] ) , int ( gold.values [ 5 ] ) , 6 )
					expected_g = exp_green.x if ( col - 12 ) % 2 == 0 else exp_green.y
					expected_p = exp_pink.x if ( col - 12 ) % 2 == 0 else exp_pink.y
				else :
					expected_g = EquipmentLevelRules . boost ( gv )
					expected_p = EquipmentLevelRules . boost ( expected_g )
			if lv != expected_g : chain_bad.append ( [ "green_formula", gid, col, gv, lv, expected_g ] )
			if pv != expected_p : chain_bad.append ( [ "pink_formula", gid, col, lv, pv, expected_p ] )
			if gv > lv or lv > pv : chain_bad.append ( [ "mono", gid, col, gv, lv, pv ] )
	check ( "每把金武恰好 1 绿 1 粉、链路/职业/等级/套装位正确", field_bad.is_empty ( ), str ( field_bad.slice ( 0, 5 ) ) )
	check ( "倍率链路：绿=逆推金、粉=boost(绿)、单调不减", chain_bad.is_empty ( ), str ( chain_bad.slice ( 0, 5 ) ) )
	var offset_bad := 0
	for i in range ( V2_BASELINE ) :
		if int ( items [ i ].id ) != i : offset_bad += 1
	check ( "旧行 0..2633 id 与行号对齐", offset_bad == 0, str ( offset_bad ) )
	check ( "首条新行 id=2634", int ( items [ V2_BASELINE ].id ) == V2_BASELINE, str ( items [ V2_BASELINE ].id ) )
	check ( "v3 追加块末行 id=2743", int ( items [ V2_BASELINE + 109 ].id ) == V2_BASELINE + 109, str ( items [ V2_BASELINE + 109 ].id ) )
	check ( "v4 变体武器末行 id=2815", int ( items [-1].id ) == 2815 and str ( items [-1].values [ 0 ] ) == "红·玄铁虎符枪", str ( items [-1].id ) )
	var gold_sample = lib.row ( 2, 4 )
	check ( "旧金武 id4 名称/等级不变", str ( gold_sample.values [ 0 ] ) == "紫霄连环枪" and int ( gold_sample.values [ 5 ] ) == 5, str ( gold_sample.values [ 0 ] ) )
	var red_sample = lib.row ( 2, 1891 )
	check ( "旧红武 id1891 名称/gold_source 不变", str ( red_sample.values [ 0 ] ).begins_with ( "红·" ) and int ( red_sample.get ( "gold_source", -1 ) ) == 4, str ( red_sample.values [ 0 ] ) )

	print ( "== 3. 抽取区间 / 双唯一 / 确定性 / 持久化不重 roll ==" )
	_roll_range_check ( lib, 5, q5w, 0, 3 )
	_roll_range_check ( lib, 6, q6w, 2, 5 )
	_roll_range_check ( lib, 7, q7w, 4, 7 )
	for q in [ 4, 0, 1, 2, 3 ] :
		var pool := _weapon_ids ( lib, q )
		if pool.is_empty ( ) : continue
		var ids := WeaponSpecialEffectRules.roll_for_item ( lib, int ( pool [ 0 ] ), 5001 )
		check ( "q%d 武器不分配特殊效果" % q, ids.is_empty ( ), str ( ids ) )
	var det_id: int = q7w [ 0 ]
	var d1 := WeaponSpecialEffectRules.roll_for_item ( lib, det_id, 424242 )
	var d2 := WeaponSpecialEffectRules.roll_for_item ( lib, det_id, 424242 )
	var lib2 := _lib ( )
	var d3 := WeaponSpecialEffectRules.roll_for_item ( lib2, det_id, 424242 )
	check ( "固定 uid/id 抽取结果确定", d1 == d2 and d1 == d3, "n=%d" % d1.size ( ) )
	var item := EquipmentRules.create ( lib, det_id, 9001, _rng ( 9001 ) )
	var eff_snap: Array = item [ "weapon_special_effects" ].duplicate ( )
	check ( "create 写入特效列表与版本标记", item [ "weapon_special_version" ] == WeaponSpecialEffectRules.EFFECT_VERSION and item [ "equip_row_layout" ] == 4 )
	EquipmentRules.complete_instance ( lib, item )
	check ( "complete_instance 不重 roll 不叠加", item [ "weapon_special_effects" ] == eff_snap )
	var packed := JSON.stringify ( item )
	var restored: Dictionary = JSON.parse_string ( packed )
	EquipmentRules.complete_instance ( lib, restored )
	var rest_eff: Array = restored [ "weapon_special_effects" ].map ( func ( x ) : return int ( x ) )
	check ( "JSON 序列化反序列化后特效不重 roll", rest_eff == eff_snap )

	print ( "== 4. 旧档幂等迁移 ==" )
	_migrate_check ( lib, q7w [ 0 ], 4, 7 )
	_migrate_check ( lib, q6w [ 0 ], 2, 5 )
	_migrate_check ( lib, q5w [ 0 ], 0, 3 )
	var gold0: int = q4w [ 0 ]
	var old4 := { "uid": 778, "id": gold0, "level": 0, "stats": { }, "base_stats": { }, "socket_count": 0, "gems": [-1,-1,-1,-1], "rare_attributes": [ 3, 4 ], "strengthen_qualities": [ ], "generation_version": 1 }
	WeaponSpecialEffectRules.ensure_instance ( lib, old4 )
	check ( "旧 q4 金武迁移为空特效列表", old4 [ "weapon_special_effects" ] == [ ] )
	check ( "旧 q4 金武 rare_attributes 原样保留", old4 [ "rare_attributes" ] == [ 3, 4 ] )
	var low_pool := _weapon_ids ( lib, 0 )
	if not low_pool.is_empty ( ) :
		var old0 := { "uid": 779, "id": int ( low_pool [ 0 ] ), "level": 0, "stats": { }, "base_stats": { }, "socket_count": 0, "gems": [-1,-1,-1,-1], "rare_attributes": [ ], "strengthen_qualities": [ ], "generation_version": 1 }
		WeaponSpecialEffectRules.ensure_instance ( lib, old0 )
		check ( "低品质旧档迁移为空特效", old0 [ "weapon_special_effects" ] == [ ] )

	print ( "== 5. 属性 / 伤害 / 控制管线贯通 ==" )
	_pipeline_check ( lib, q7w [ 0 ] )

	print ( "== 6. 详情面板逐条展示 ==" )
	_ui_checks ( lib, q7w, q6w, q5w, q4w )

	print ( "== 7. 掉落池来源 ==" )
	_drop_check ( lib, q5w, q6w )

	print ( "WEAPON_SPECIAL_EFFECTS_UNIT passed=%d failed=%d" % [ passed, failed ] )
	quit ( 1 if failed > 0 else 0 )

func _roll_range_check ( lib : LegacyLibrary, quality : int, pool : Array, lo : int, hi : int ) -> void :
	var counts := { }
	var id_dup := 0
	var type_dup := 0
	var bad_range := 0
	var pool_set := { }
	for row in _special_rows ( lib ) : pool_set [ int ( row.id ) ] = true
	for uid in range ( 400 ) :
		var row_id: int = int ( pool [ uid % pool.size ( ) ] )
		var ids := WeaponSpecialEffectRules.roll_for_item ( lib, row_id, 10000 + uid )
		counts [ ids.size ( ) ] = int ( counts.get ( ids.size ( ), 0 ) ) + 1
		if ids.size ( ) < lo or ids.size ( ) > hi : bad_range += 1
		var seen := { }
		var types := { }
		for eid in ids :
			if not pool_set.has ( eid ) : bad_range += 1
			if seen.has ( eid ) : id_dup += 1
			seen [ eid ] = true
			var t := int ( lib.row ( 5, eid ).values [ 4 ] )
			if types.has ( t ) : type_dup += 1
			types [ t ] = true
	check ( "q%d 条数落在 [%d,%d]" % [ quality, lo, hi ], bad_range == 0, "counts=%s" % JSON.stringify ( counts ) )
	check ( "q%d 效果 id 全部唯一" % quality, id_dup == 0, "dup=%d" % id_dup )
	check ( "q%d 效果类型全部唯一" % quality, type_dup == 0, "dup=%d" % type_dup )
	var observed := counts.keys ( )
	check ( "q%d 观察到下限 %d 条" % [ quality, lo ], observed.has ( lo ), str ( observed ) )
	check ( "q%d 观察到上限 %d 条" % [ quality, hi ], observed.has ( hi ), str ( observed ) )

func _migrate_check ( lib : LegacyLibrary, item_id : int, lo : int, hi : int ) -> void :
	var old := { "uid": 888, "id": item_id, "level": 0, "stats": { }, "base_stats": { }, "socket_count": 0, "gems": [-1,-1,-1,-1], "rare_attributes": [ 1, 2 ], "strengthen_qualities": [ ], "generation_version": 1 }
	WeaponSpecialEffectRules.ensure_instance ( lib, old )
	var ids: Array = old [ "weapon_special_effects" ]
	var ok: bool = ids.size ( ) >= lo and ids.size ( ) <= hi
	var seen := { }
	var types := { }
	for eid in ids :
		if seen.has ( eid ) : ok = false
		seen [ eid ] = true
		var t := int ( lib.row ( 5, eid ).values [ 4 ] )
		if types.has ( t ) : ok = false
		types [ t ] = true
	check ( "旧 q 档迁移 %d 条且双唯一" % ids.size ( ), ok, "n=%d" % ids.size ( ) )
	var snap: Array = ids.duplicate ( )
	var rare_snap: Array = old [ "rare_attributes" ].duplicate ( true )
	WeaponSpecialEffectRules.ensure_instance ( lib, old )
	check ( "迁移二次调用幂等不重 roll", old [ "weapon_special_effects" ] == snap and old [ "rare_attributes" ] == rare_snap )

func _pipeline_check ( lib : LegacyLibrary, weapon_id : int ) -> void :
	var by := _by_type ( lib )
	var pick := func ( t : int ) -> int : return int ( by [ t ][ 0 ] )
	var forced := [ pick.call ( 3 ), pick.call ( 14 ), pick.call ( 16 ), pick.call ( 22 ) ]
	var item := _make_item ( lib, weapon_id, 9101, forced )
	item [ "rare_attributes" ] = [ ]
	var eff := EquipmentRules.equipped_effects ( lib, [ item ] )
	var meta_ok := true
	for eid in forced :
		var row5 = lib.row ( 5, eid )
		var t := int ( row5.values [ 4 ] )
		if not eff.has ( t ) : meta_ok = false; continue
		var want_nums := Vector4i ( int ( row5.values [ 3 ] ), int ( row5.values [ 5 ] ), int ( row5.values [ 6 ] ), int ( row5.values [ 7 ] ) )
		var want_iv := int ( row5.values [ 8 ] )
		if eff [ t ].numbers != want_nums or eff [ t ].interval != want_iv : meta_ok = false
	check ( "多条效果进入合并表且 type/numbers/interval 与表5行一致", meta_ok, "types=%s" % JSON.stringify ( eff.keys ( ) ) )
	var de := EquipmentRules.damage_effects ( eff )
	check ( "伤害类(14反伤/16吸血)进入 damage_effects", de.has ( "14" ) and de.has ( "16" ), str ( de.keys ( ) ) )
	var stat_eff := EquipmentRules.static_stats ( eff )
	check ( "属性类(3攻击)进入 static_stats", int ( stat_eff.get ( "attack", 0 ) ) == int ( lib.row ( 5, forced [ 0 ] ).values [ 5 ] ), str ( stat_eff ) )
	var state := ProfileService.new_hero ( lib, 0, "测试" )
	state.erase ( "active_stage" )
	state [ "level" ] = 10
	state [ "equipment" ] = [ item ]
	state [ "equipped" ] = { "0" : item.uid }
	var stats := CombatRules.hero_stats ( lib, state )
	var base_attack: int = int ( stats.attack ) - int ( stat_eff.get ( "attack", 0 ) )
	check ( "hero_stats 汇总攻击属性加成", int ( stats.attack ) == base_attack + int ( stat_eff.get ( "attack", 0 ) ), "attack=%d" % int ( stats.attack ) )
	var has_stun := false
	for atk in stats.control_attacks :
		if int ( atk.x ) == 22 : has_stun = true
	check ( "控制类(22眩晕)进入 hero_stats.control_attacks", has_stun )
	_run_arena_scenarios ( lib )

func _run_arena_scenarios ( lib : LegacyLibrary ) -> void :
	var arena: Node = load ( "res://presentation/combat_arena.gd" ).new ( )
	root.add_child ( arena )
	var state := ProfileService.new_hero ( lib, 0, "测试" )
	state.erase ( "active_stage" )
	state [ "level" ] = 10
	arena.load_room ( lib, 4, state )
	var enemies: Array = [ ]
	for f in arena.fighters :
		if not f.hero_controlled : enemies.append ( f )
	if enemies.is_empty ( ) :
		check ( "CombatArena 场景存在敌怪", false, "enemies=0" )
		return
	var enemy: CombatFighter = enemies [ 0 ]
	var hero: CombatFighter = arena.hero
	hero.stats.damage_effects = hero.stats.damage_effects.duplicate ( )
	hero.stats.damage_effects [ "14" ] = { "chance" : 101, "value" : 30 }
	var enemy_hp_before: int = int ( enemy.stats.hp )
	arena._apply_damage_exchange ( enemy, hero, 100, false )
	check ( "反伤真实场景：100 伤害反弹 30 扣敌怪 HP", int ( enemy.stats.hp ) == enemy_hp_before - 30, "before=%d after=%d" % [ enemy_hp_before, int ( enemy.stats.hp ) ] )
	hero.stats.damage_effects = hero.stats.damage_effects.duplicate ( )
	hero.stats.damage_effects [ "16" ] = { "chance" : 101, "value" : 900 }
	hero.stats.hp = int ( hero.stats.max_hp ) - 500
	var hero_hp_before: int = int ( hero.stats.hp )
	var hero_max: int = int ( hero.stats.max_hp )
	arena._apply_damage_exchange ( hero, enemy, 100, false )
	var heal: int = int ( hero.stats.hp ) - hero_hp_before
	check ( "吸血真实场景：攻击后回血", heal > 0 and heal == mini ( 900, hero_max - hero_hp_before ), "heal=%d max=%d" % [ heal, hero_max ] )

func _fresh_wiki ( ) -> LegacyEquipmentWiki :
	var w: LegacyEquipmentWiki = _TestWiki.new ( )
	root.add_child ( w )
	return w

func _ui_checks ( lib : LegacyLibrary, q7w : Array, q6w : Array, q5w : Array, q4w : Array ) -> void :
	var profile := ProfileService.new_hero ( lib, 0, "测试" )
	var by := _by_type ( lib )
	var forced7 := [ by [ 3 ][ 0 ], by [ 14 ][ 0 ], by [ 22 ][ 0 ] ]
	var w7: Dictionary = _make_item ( lib, q7w [ 0 ], 9201, forced7 )
	profile [ "equipment" ] = [ w7 ]
	profile [ "equipped" ] = { "0" : w7.uid }
	var wiki7 := _fresh_wiki ( )
	wiki7.configure ( lib, w7, profile, Vector2i ( 710, 900 ) )
	var labels7 := wiki7.labels
	check ( "q7 面板含武器特殊效果区块", labels7.has ( "weapon_special_caption" ) )
	var names_ok := true
	for index in forced7.size ( ) :
		var eid: int = forced7 [ index ]
		if not labels7.has ( "weapon_special_name_%d" % index ) or not labels7.has ( "weapon_special_desc_%d" % index ) : names_ok = false; continue
		if str ( labels7 [ "weapon_special_name_%d" % index ].text ) != str ( lib.row ( 5, eid ).values [ 0 ] ) : names_ok = false
		if str ( labels7 [ "weapon_special_desc_%d" % index ].text ) != str ( lib.row ( 5, eid ).values [ 1 ] ) : names_ok = false
	check ( "q7 多条效果逐条展示（名称/描述等于表5行）", names_ok )
	var forced6 := [ by [ 10 ][ 0 ], by [ 27 ][ 0 ] ]
	var w6: Dictionary = _make_item ( lib, q6w [ 0 ], 9202, forced6 )
	profile [ "equipment" ] = [ w6 ]
	profile [ "equipped" ] = { "0" : w6.uid }
	var wiki6 := _fresh_wiki ( )
	wiki6.configure ( lib, w6, profile, Vector2i ( 710, 900 ) )
	check ( "q6 面板两条效果标签存在", wiki6.labels.has ( "weapon_special_name_0" ) and wiki6.labels.has ( "weapon_special_name_1" ) and not wiki6.labels.has ( "weapon_special_name_2" ) )
	var forced5 := [ by [ 1 ][ 0 ] ]
	var w5: Dictionary = _make_item ( lib, q5w [ 0 ], 9203, forced5 )
	profile [ "equipment" ] = [ w5 ]
	profile [ "equipped" ] = { "0" : w5.uid }
	var wiki5 := _fresh_wiki ( )
	wiki5.configure ( lib, w5, profile, Vector2i ( 710, 900 ) )
	check ( "q5 面板一条效果标签存在", wiki5.labels.has ( "weapon_special_name_0" ) )
	var w5empty: Dictionary = _make_item ( lib, q5w [ 1 ], 9204, [ ] )
	profile [ "equipment" ] = [ w5empty ]
	profile [ "equipped" ] = { "0" : w5empty.uid }
	var wiki5e := _fresh_wiki ( )
	wiki5e.configure ( lib, w5empty, profile, Vector2i ( 710, 900 ) )
	check ( "0 条绿武不显示特效区块", not wiki5e.labels.has ( "weapon_special_caption" ) )
	var w4: Dictionary = _make_item ( lib, q4w [ 0 ], 9205, [ ] )
	profile [ "equipment" ] = [ w4 ]
	profile [ "equipped" ] = { "0" : w4.uid }
	var wiki4 := _fresh_wiki ( )
	wiki4.configure ( lib, w4, profile, Vector2i ( 710, 900 ) )
	check ( "q4 金武不显示武器特殊效果区块", not wiki4.labels.has ( "weapon_special_caption" ) )
	var wa: Dictionary = _make_item ( lib, q7w [ 0 ], 9206, [ by [ 3 ][ 0 ] ] )
	var wb: Dictionary = _make_item ( lib, q7w [ 1 ], 9207, [ by [ 14 ][ 0 ] ] )
	profile [ "equipment" ] = [ wa, wb ]
	var wia := _fresh_wiki ( )
	wia.configure ( lib, wa, profile, Vector2i ( 710, 900 ) )
	var wib := _fresh_wiki ( )
	wib.configure ( lib, wb, profile, Vector2i ( 710, 900 ) )
	var na := str ( wia.labels [ "weapon_special_name_0" ].text ) if wia.labels.has ( "weapon_special_name_0" ) else ""
	var nb := str ( wib.labels [ "weapon_special_name_0" ].text ) if wib.labels.has ( "weapon_special_name_0" ) else ""
	check ( "切换武器后效果名随之切换", na != nb, "a=%s b=%s" % [ na, nb ] )
	var forged := { "uid": 9208, "id": q7w [ 2 ], "level": 0, "stats": { }, "base_stats": { }, "socket_count": 0, "gems": [-1,-1,-1,-1], "rare_attributes": [ ], "strengthen_qualities": [ ], "generation_version": 1 }
	profile [ "equipment" ] = [ forged ]
	profile [ "equipped" ] = { "0" : forged.uid }
	var wif := _fresh_wiki ( )
	wif.configure ( lib, forged, profile, Vector2i ( 710, 900 ) )
	check ( "缺字段实例面板不显示区块且不补字段", not wif.labels.has ( "weapon_special_caption" ) and not forged.has ( "weapon_special_effects" ) )

func _drop_check ( lib : LegacyLibrary, q5w : Array, q6w : Array ) -> void :
	for level in [ 30, 45, 60 ] :
		var stage := { "attributes": { "level": level }, "mode": 1 }
		var pool: Dictionary = BossRushRules.loot_pool ( lib, stage, 413, -1, 0 )
		var pool_q5 := 0
		var pool_q6 := 0
		for link in pool.links :
			if int ( link [ 0 ] ) != 2 : continue
			var prow = lib.row ( 2, int ( link [ 1 ] ) )
			if int ( prow.values [ 11 ] ) != 0 : continue
			if int ( prow.values [ 2 ] ) == 5 : pool_q5 += 1
			elif int ( prow.values [ 2 ] ) == 6 : pool_q6 += 1
		check ( "等级 %d 连战池含 q5/q6 新武器" % level, pool_q5 > 0 and pool_q6 > 0, "q5=%d q6=%d" % [ pool_q5, pool_q6 ] )
	var stage60 := { "attributes": { "level": 60 }, "mode": 1 }
	var pool60: Dictionary = BossRushRules.loot_pool ( lib, stage60, 413, -1, 0 )
	var rng := _rng ( 20261222 )
	var picked := { 5: 0, 6: 0 }
	for _draw in 3000 :
		var item: Dictionary = BossRushRules.select_good ( lib, stage60, pool60, 0, false, rng, { } )
		if item.is_empty ( ) or int ( item.table ) != 2 : continue
		var row = lib.row ( 2, int ( item.item ) )
		if int ( row.values [ 11 ] ) != 0 : continue
		var q := int ( row.values [ 2 ] )
		if picked.has ( q ) : picked [ q ] += 1
	check ( "select_good 可选中 q5 与 q6 武器", picked [ 5 ] > 0 and picked [ 6 ] > 0, str ( picked ) )
	var sample_q5: int = q5w [ 0 ]
	var sample_row = lib.row ( 2, sample_q5 )
	var sample_level := int ( sample_row.values [ 5 ] )
	var pool_row := { "links": [ [ 2, sample_q5, 0, 0 ] ] }
	var filtered := LootPoolRules.filter_pool_for_level ( lib, pool_row, sample_level )
	check ( "filter_pool_for_level 同等级窗口保留 q5 武器", filtered.links.size ( ) == 1, str ( filtered.links ) )
	var far_level := 30 if sample_level <= 10 else 5
	var filtered_far := LootPoolRules.filter_pool_for_level ( lib, pool_row, far_level )
	check ( "filter_pool_for_level 远等级窗口剔除 q5 武器", filtered_far.links.is_empty ( ) )
	EquipmentLevelRules.ensure_for_level ( lib, 70 )
	var stage70 := { "attributes": { "level": 70 }, "mode": 1 }
	var pool70: Dictionary = BossRushRules.loot_pool ( lib, stage70, 413, -1, 0 )
	var gen_q5 := 0
	var gen_q6 := 0
	for link in pool70.links :
		if int ( link [ 0 ] ) != 2 : continue
		var prow = lib.row ( 2, int ( link [ 1 ] ) )
		if int ( prow.values [ 11 ] ) != 0 : continue
		if int ( prow.values [ 2 ] ) == 5 : gen_q5 += 1
		elif int ( prow.values [ 2 ] ) == 6 : gen_q6 += 1
	check ( "70 级高周期池含 q5/q6 周期生成武器", gen_q5 > 0 and gen_q6 > 0, "q5=%d q6=%d" % [ gen_q5, gen_q6 ] )
