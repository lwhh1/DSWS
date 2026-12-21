extends SceneTree

## 武器专属特殊效果：表完整性 / 确定性分配 / 真实战斗生效 / 套装累加 / 详情面板 单元测试。

var passed := 0
var failed := 0

const CONSUMED_TYPES := [ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 37, 38, 39 ]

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

func _make_item ( lib : LegacyLibrary, id : int, uid : int ) -> Dictionary :
	var item := EquipmentRules.create ( lib, id, uid, _rng ( uid ) )
	item.rare_attributes = [ ]
	return item

func _id_items ( ids : Array ) -> Array :
	var out : Array = [ ]
	for mid in ids :
		out.append ( { "id" : mid } )
	return out

func _high_weapon_ids ( lib : LegacyLibrary, quality : int ) -> Array :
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

func _find_effect_row ( lib : LegacyLibrary, type : int ) -> Dictionary :
	for row in _special_rows ( lib ) :
		if int ( row.values [ 4 ] ) == type : return row
	return { }

func _weapon_for_effect ( lib : LegacyLibrary, gold : Array, red : Array, eid : int ) -> int :
	for wid in gold + red :
		if WeaponSpecialEffectRules.effect_id_for_item ( lib, wid ) == eid : return wid
	return -1

func _init ( ) -> void :
	var lib := _lib ( )

	print ( "== 1. 效果表完整性 ==" )
	var specs: Array = WeaponSpecialEffectRules.SPECS
	var special: Array = _special_rows ( lib )
	check ( "新增效果条数在 30~60 之间", special.size ( ) >= 30 and special.size ( ) <= 60, "count=%d" % special.size ( ) )
	check ( "新增条数等于 SPECS 数量", special.size ( ) == specs.size ( ), "specs=%d rows=%d" % [ specs.size ( ), special.size ( ) ] )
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

	var gold: Array = _high_weapon_ids ( lib, 4 )
	var red: Array = _high_weapon_ids ( lib, 7 )
	var bound := { }
	var unassigned := 0
	for wid in gold + red :
		var eid: int = WeaponSpecialEffectRules.effect_id_for_item ( lib, wid )
		if eid < 0 : unassigned += 1
		else : bound [ eid ] = int ( bound.get ( eid, 0 ) ) + 1
	check ( "每条新增效果都被至少一把高品武器绑定", bound.size ( ) == special.size ( ), "bound=%d special=%d" % [ bound.size ( ), special.size ( ) ] )
	check ( "所有高品武器均已分配效果", unassigned == 0, "unassigned=%d" % unassigned )

	var set_link_ok := true
	for row in lib.tables [ 2 ].rows :
		var v: Array = row.values
		if int ( v [ 11 ] ) == 0 :
			if int ( v [ 30 ] [ 0 ] ) != -1 or int ( v [ 30 ] [ 1 ] ) != -1 : set_link_ok = false
	check ( "全部武器 values[30] 仍为 [-1,-1]", set_link_ok )

	var before: int = lib.tables [ 5 ].rows.size ( )
	WeaponSpecialEffectRules.extend_tables ( lib.tables )
	var after: int = lib.tables [ 5 ].rows.size ( )
	check ( "extend_tables 幂等不重复追加", before == after, "before=%d after=%d" % [ before, after ] )

	print ( "== 2. 确定性分配 ==" )
	var gold0: int = gold [ 0 ]
	var eid_a: int = WeaponSpecialEffectRules.effect_id_for_item ( lib, gold0 )
	var eid_b: int = WeaponSpecialEffectRules.effect_id_for_item ( lib, gold0 )
	var lib2 := _lib ( )
	var eid_c: int = WeaponSpecialEffectRules.effect_id_for_item ( lib2, gold0 )
	check ( "同一物品多次调用结果一致", eid_a == eid_b and eid_a == eid_c, "eid=%d" % eid_a )
	var red_match := 0
	var red_total := 0
	for row in lib.tables [ 2 ].rows :
		var v: Array = row.values
		if int ( v [ 11 ] ) != 0 or int ( v [ 2 ] ) != 7 : continue
		var gs: int = int ( row.get ( "gold_source", -1 ) )
		if gs < 0 : continue
		red_total += 1
		if WeaponSpecialEffectRules.effect_id_for_item ( lib, int ( row.id ) ) == WeaponSpecialEffectRules.effect_id_for_item ( lib, gs ) : red_match += 1
	check ( "红武器与金源金武效果一致", red_match == red_total, "match=%d/%d" % [ red_match, red_total ] )
	var distinct := { }
	for wid in gold + red :
		distinct [ WeaponSpecialEffectRules.effect_id_for_item ( lib, wid ) ] = true
	check ( "覆盖至少 30 种不同效果", distinct.size ( ) >= 30, "distinct=%d" % distinct.size ( ) )
	var neg_ok := true
	for row in lib.tables [ 2 ].rows :
		var v: Array = row.values
		if int ( v [ 2 ] ) in [ 4, 7 ] : continue
		if WeaponSpecialEffectRules.effect_id_for_item ( lib, int ( row.id ) ) >= 0 : neg_ok = false
		if int ( v [ 11 ] ) != 0 and int ( v [ 2 ] ) in [ 4, 7 ] : neg_ok = false
	check ( "低品质武器与防具均返回 -1", neg_ok )

	print ( "== 3. 真实战斗生效 ==" )
	var stat_item: Dictionary = _make_item ( lib, gold [ 0 ], 1001 )
	var stat_eff: Dictionary = EquipmentRules.equipped_effects ( lib, [ stat_item ] )
	var attack_bonus: int = int ( stat_eff [ 3 ].numbers.y )
	check ( "属性类武器效果进入合并表 type3(attack)", attack_bonus == 120, "attack=%d" % attack_bonus )

	var reflect_row: Dictionary = _find_effect_row ( lib, 14 )
	check ( "存在反伤 type14 效果", not reflect_row.is_empty ( ) )
	var reflect_v: Array = reflect_row.values
	check ( "反伤概率/数值与描述一致", int ( reflect_v [ 3 ] ) == 7 and int ( reflect_v [ 5 ] ) == 30, "chance=%d value=%d" % [ int ( reflect_v [ 3 ] ), int ( reflect_v [ 5 ] ) ] )
	var reflect_wid: int = _weapon_for_effect ( lib, gold, red, int ( reflect_row.id ) )
	var reflect_item: Dictionary = _make_item ( lib, reflect_wid, 1002 )
	var reflect_eff: Dictionary = EquipmentRules.equipped_effects ( lib, [ reflect_item ] )
	var reflect_de: Dictionary = EquipmentRules.damage_effects ( reflect_eff ).get ( "14", { } )
	check ( "反伤进入 damage_effects[14]", int ( reflect_de.get ( "chance", 0 ) ) == 7 and int ( reflect_de.get ( "value", 0 ) ) == 30, str ( reflect_de ) )
	var rng := _rng ( 7 )
	var effects14_always := { "14" : { "chance" : 100, "value" : 30 } }
	var effects14_never := { "14" : { "chance" : 0, "value" : 30 } }
	var pass_val: int = CombatRules.proc_value ( effects14_always, 14, rng )
	var fail_val: int = CombatRules.proc_value ( effects14_never, 14, rng )
	check ( "proc_value 触发返回30", pass_val == 30, "val=%d" % pass_val )
	check ( "proc_value 不触发返回0", fail_val == 0, "val=%d" % fail_val )
	var roll_zero: int = EquipmentRules.scaled_roll ( 0, 100, 0 )
	var roll_max: int = EquipmentRules.scaled_roll ( 0, 100, 2147483647 )
	check ( "阈值边界：低roll命中高roll未中", roll_zero < 7 and roll_max >= 7, "roll0=%d rollmax=%d" % [ roll_zero, roll_max ] )

	var life_row: Dictionary = _find_effect_row ( lib, 16 )
	var life_wid: int = _weapon_for_effect ( lib, gold, red, int ( life_row.id ) )
	var life_item: Dictionary = _make_item ( lib, life_wid, 1003 )
	var life_eff: Dictionary = EquipmentRules.equipped_effects ( lib, [ life_item ] )
	var life_de: Dictionary = EquipmentRules.damage_effects ( life_eff ).get ( "16", { } )
	check ( "吸血进入 damage_effects[16]", not life_de.is_empty ( ), str ( life_de ) )

	var stun_row: Dictionary = _find_effect_row ( lib, 22 )
	var stun_wid: int = _weapon_for_effect ( lib, gold, red, int ( stun_row.id ) )
	var stun_item: Dictionary = _make_item ( lib, stun_wid, 1004 )
	var stun_state := ProfileService.new_hero ( lib, 0, "测试" )
	stun_state.erase ( "active_stage" )
	stun_state [ "level" ] = 10
	stun_state [ "equipment" ] = [ stun_item ]
	stun_state [ "equipped" ] = { "0" : stun_item.uid }
	var stun_stats: Dictionary = CombatRules.hero_stats ( lib, stun_state )
	var has_stun := false
	for atk in stun_stats.control_attacks :
		if int ( atk.x ) == 22 : has_stun = true
	check ( "控制类武器效果进入 control_attacks", has_stun )

	print ( "== 3e. 套装 2/3/4 件累加、混穿、1件、重复件、武器不计入 ==" )
	var suit0: Dictionary = lib.tables [ 13 ].rows [ 0 ]
	var members : Array = [ ]
	for member in suit0.values.slice ( 4 ) :
		members.append ( int ( member [ 1 ] ) )
	var armor_members : Array = [ ]
	for mid in members :
		var mv: Array = lib.row ( 2, mid ).values
		if int ( mv [ 11 ] ) in [ 1, 2, 3, 4 ] : armor_members.append ( mid )
	armor_members.sort ( )
	check ( "套装至少有2件防具可凑", armor_members.size ( ) >= 2, "pieces=%d" % armor_members.size ( ) )
	var items2 := _id_items ( armor_members.slice ( 0, 2 ) )
	var eff2: Array = EquipmentRules.active_suit_effects ( lib, items2 )
	check ( "2件激活2档套装效果", eff2.size ( ) > 0, "tier2 ids=%d" % eff2.size ( ) )
	var eff3: Array = [ ]
	var eff4: Array = [ ]
	if armor_members.size ( ) >= 3 :
		var items3 := _id_items ( armor_members.slice ( 0, 3 ) )
		eff3 = EquipmentRules.active_suit_effects ( lib, items3 )
		check ( "3件累加包含2档+3档", eff3.size ( ) >= eff2.size ( ) and eff3.size ( ) > eff2.size ( ), "2=%d 3=%d" % [ eff2.size ( ), eff3.size ( ) ] )
	if armor_members.size ( ) >= 4 :
		var items4 := _id_items ( armor_members.slice ( 0, 4 ) )
		eff4 = EquipmentRules.active_suit_effects ( lib, items4 )
		var baseline3: int = eff3.size ( ) if armor_members.size ( ) >= 3 else eff2.size ( )
		check ( "4件累加包含2+3+4档", eff4.size ( ) > baseline3, "4=%d" % eff4.size ( ) )
	var eff1: Array = EquipmentRules.active_suit_effects ( lib, [ { "id" : armor_members [ 0 ] } ] )
	check ( "1件无套装效果", eff1.is_empty ( ) )
	var dup := [ { "id" : armor_members [ 0 ] }, { "id" : armor_members [ 0 ] } ]
	var eff_dup: Array = EquipmentRules.active_suit_effects ( lib, dup )
	check ( "重复同一件不计入两件", eff_dup.is_empty ( ) )
	var weapon_item: Dictionary = _make_item ( lib, gold [ 0 ], 1005 )
	var weapon_eff: Array = EquipmentRules.active_suit_effects ( lib, [ { "id" : armor_members [ 0 ] }, weapon_item ] )
	check ( "武器不计入套装件数", weapon_eff.size ( ) == eff1.size ( ) )
	if lib.tables [ 13 ].rows.size ( ) > 1 :
		var second_set: Dictionary = lib.tables [ 13 ].rows [ 1 ]
		var m2: int = int ( second_set.values [ 4 ] [ 1 ] )
		var mixed := [ { "id" : armor_members [ 0 ] }, { "id" : m2 } ]
		var eff_mix: Array = EquipmentRules.active_suit_effects ( lib, mixed )
		check ( "混穿不同套装无套装效果", eff_mix.is_empty ( ) )

	var empty_eff: Dictionary = EquipmentRules.equipped_effects ( lib, [ ] )
	check ( "空装备不产生武器效果", empty_eff.is_empty ( ) )
	var w1: Dictionary = _make_item ( lib, gold [ 0 ], 2001 )
	var w2: Dictionary = _make_item ( lib, gold [ 1 ], 2002 )
	check ( "两把不同武器效果id不同", WeaponSpecialEffectRules.effect_id_for_item ( lib, gold [ 0 ] ) != WeaponSpecialEffectRules.effect_id_for_item ( lib, gold [ 1 ] ) )

	print ( "== 4. 真实 CombatArena 反伤 / 吸血场景 ==" )
	_run_arena_scenarios ( lib )

	print ( "== 5. 详情面板文案与切换 ==" )
	_run_ui_checks ( lib, gold, red, armor_members )

	print ( "WEAPON_SPECIAL_EFFECTS_UNIT passed=%d failed=%d" % [ passed, failed ] )
	quit ( 1 if failed > 0 else 0 )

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
	hero.stats.damage_effects [ "14" ] = { "chance" : 100, "value" : 30 }
	var enemy_hp_before: int = int ( enemy.stats.hp )
	arena._apply_damage_exchange ( enemy, hero, 100, false )
	check ( "反伤真实场景：100伤害反弹30扣敌怪HP", int ( enemy.stats.hp ) == enemy_hp_before - 30, "before=%d after=%d" % [ enemy_hp_before, int ( enemy.stats.hp ) ] )
	hero.stats.damage_effects = hero.stats.damage_effects.duplicate ( )
	hero.stats.damage_effects [ "16" ] = { "chance" : 100, "value" : 900 }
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

func _run_ui_checks ( lib : LegacyLibrary, gold : Array, red : Array, armor_members : Array ) -> void :
	var profile := ProfileService.new_hero ( lib, 0, "测试" )
	# 金武：专属效果区块，无防具套。
	var gold_item: Dictionary = _make_item ( lib, gold [ 0 ], 3001 )
	profile [ "equipment" ] = [ gold_item ]
	profile [ "equipped" ] = { "0" : gold_item.uid }
	var w1: LegacyEquipmentWiki = _fresh_wiki ( )
	w1.configure ( lib, gold_item, profile, Vector2i ( 710, 900 ) )
	var entry: Dictionary = WeaponSpecialEffectRules.effect_entry ( lib, gold [ 0 ] )
	var labels1: Dictionary = w1.labels
	check ( "金武面板含武器特殊效果区块", labels1.has ( "weapon_special_caption" ) and labels1.has ( "weapon_special_name" ) and labels1.has ( "weapon_special_desc" ) )
	if labels1.has ( "weapon_special_name" ) :
		check ( "武器效果名与规则一致", str ( labels1.weapon_special_name.text ) == str ( entry.name ), "got=%s want=%s" % [ str ( labels1.weapon_special_name.text ), str ( entry.name ) ] )
	if labels1.has ( "weapon_special_desc" ) :
		check ( "武器效果描述与规则一致", str ( labels1.weapon_special_desc.text ) == str ( entry.description ) )
	check ( "金武面板不显示防具套装", not labels1.has ( "suit_caption" ) and not labels1.has ( "suit_piece_0" ) and not labels1.has ( "suit_tier_2" ) )
	# 伪造套链接的武器仍不显示防具套。
	var forged: Dictionary = _make_item ( lib, gold [ 1 ], 3002 )
	var forged_row: Dictionary = lib.row ( 2, gold [ 1 ] )
	forged_row.values [ 30 ] = [ 13, 0 ]
	var w2: LegacyEquipmentWiki = _fresh_wiki ( )
	w2.configure ( lib, forged, profile, Vector2i ( 710, 900 ) )
	check ( "伪造套链接的武器仍不显示防具套", not w2.labels.has ( "suit_caption" ) )
	forged_row.values [ 30 ] = [ -1, -1 ]
	# 低品质武器无专属区块，也无防具套。
	var low_q: int = -1
	for row in lib.tables [ 2 ].rows :
		var lv: Array = row.values
		if int ( lv [ 11 ] ) == 0 and int ( lv [ 2 ] ) == 0 :
			low_q = int ( row.id )
			break
	if low_q >= 0 :
		var low_item: Dictionary = _make_item ( lib, low_q, 3003 )
		var w3: LegacyEquipmentWiki = _fresh_wiki ( )
		w3.configure ( lib, low_item, profile, Vector2i ( 710, 900 ) )
		check ( "低品质武器无武器特殊效果区块", not w3.labels.has ( "weapon_special_caption" ) )
		check ( "低品质武器也不显示防具套", not w3.labels.has ( "suit_caption" ) )
	# 防具仍显示原套装，无武器专属区块。
	if armor_members.size ( ) > 0 :
		var armor_item: Dictionary = _make_item ( lib, armor_members [ 0 ], 3004 )
		profile [ "equipment" ] = [ armor_item ]
		profile [ "equipped" ] = { "1" : armor_item.uid }
		var w4: LegacyEquipmentWiki = _fresh_wiki ( )
		w4.configure ( lib, armor_item, profile, Vector2i ( 710, 900 ) )
		check ( "防具面板显示套装", w4.labels.has ( "suit_caption" ) )
		check ( "防具面板无武器特殊效果区块", not w4.labels.has ( "weapon_special_caption" ) )
	# 切换：两把不同武器，文案随之切换。
	var w_a: Dictionary = _make_item ( lib, gold [ 0 ], 3005 )
	var w_b: Dictionary = _make_item ( lib, gold [ 1 ], 3006 )
	var wa: LegacyEquipmentWiki = _fresh_wiki ( )
	wa.configure ( lib, w_a, profile, Vector2i ( 710, 900 ) )
	var name_a: String = str ( wa.labels.weapon_special_name.text ) if wa.labels.has ( "weapon_special_name" ) else ""
	var wb: LegacyEquipmentWiki = _fresh_wiki ( )
	wb.configure ( lib, w_b, profile, Vector2i ( 710, 900 ) )
	var name_b: String = str ( wb.labels.weapon_special_name.text ) if wb.labels.has ( "weapon_special_name" ) else ""
	check ( "切换武器后效果名随之切换", name_a != name_b, "a=%s b=%s" % [ name_a, name_b ] )
