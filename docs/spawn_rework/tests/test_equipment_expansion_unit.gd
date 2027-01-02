extends SceneTree
const PoolRef = preload ( "res://docs/spawn_rework/tests/boss_rush_pool_reference.gd" )
const StatRules = preload ( "res://domain/equipment_stat_system_rules.gd" )

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var tables: Array = lib.tables
	var items: Array = tables[2].rows
	var sets: Array = tables[13].rows

	print("== table row baselines ==")
	# v2 基线 2634；v3 追加 110 条 q5/q6 武器行 → 2744；v4 神将变体武器 18 把 ×4 档 +72 → 2816（追加在表尾，旧行 id/内容不变）。
	check("static/pink/red row ids keep append-only baseline", items.size() == 2816, "size=%d" % items.size())
	check("first pink item id1523 keeps old row", int(items[1523].values[2]) == 6 and str(items[1523].values[0]).begins_with("粉·"))
	check("last old pink item id1706 keeps old row", int(items[1706].values[2]) == 6 and str(items[1706].values[0]).begins_with("粉·"))
	check("first red set copy id1707", int(items[1707].values[2]) == 7 and str(items[1707].values[0]).begins_with("红·"))
	check("last old pink set red copy id1890", int(items[1890].values[2]) == 7 and str(items[1890].values[0]).begins_with("红·"))
	check("first red non-set copy starts at1891", int(items[1891].values[2]) == 7 and int(items[1891].values[11]) == 0, str(items[1891].values[0]))
	check("352 sets (144 old + 52 gold/red + 52 green/red companions)", sets.size() == 352, "sets=%d" % sets.size())
	var quality_counts := { 0 : 0 , 1 : 0 , 2 : 0 , 3 : 0 , 4 : 0 , 5 : 0 , 6 : 0 , 7 : 0 }
	for row in items: quality_counts[int(row.values[2])] += 1
	# v3 新增 55 条 q5 绿武 + 55 条 q6 粉武；v4 变体武器 18 把 ×4 档 → q4/q5/q6/q7 各 +18：q5=489、q6=489、q7=489。
	check("green/pink/red counts after v3 weapon quality expansion", int(quality_counts[5]) == 489 and int(quality_counts[6]) == 489 and int(quality_counts[7]) == 489, str(quality_counts))
	check("gold non-set items 281 all have red copies", int(quality_counts[4]) == 281)

	print("== red weapons and non-set gear ==")
	var gold_weapons := 0
	var red_weapons := 0
	var red_weapon_map := { }
	for row in items:
		if int(row.values[11]) != 0: continue
		if int(row.values[2]) == 4:
			gold_weapons += 1
			red_weapon_map[int(row.id)] = true
		elif int(row.values[2]) == 7:
			red_weapons += 1
	check("73 gold weapons -> 73 red weapons", gold_weapons == 73 and red_weapons == 73, "gold=%d red=%d" % [gold_weapons, red_weapons])
	var weapon_ok := true
	var weapon_roles := { 0 : 0 , 1 : 0 , 2 : 0 , 3 : 0 }
	for id in red_weapon_map:
		var gold: Dictionary = items[int(id)]
		var red_id := RedEquipmentRules.red_id_by_gold(lib, int(id))
		if red_id < 0:
			weapon_ok = false
			break
		var red: Dictionary = items[red_id]
		weapon_roles[int(red.values[8])] += 1
		if int(red.values[8]) != int(gold.values[8]) or int(red.values[5]) != int(gold.values[5]):
			weapon_ok = false
		if int(red.values[30][1]) >= 0:
			weapon_ok = false
		for col in range(12, 30):
			var base = int(gold.values[col])
			var expected = base
			if base > 0:
				if int(gold.values[5]) <= 60:
					var anchor := StatRules.anchor_for(lib, int(gold.values[8]), 0)
					var si := (col - 12) / 2
					var pair := StatRules.level_stats_for(int(anchor.lowers[si]), int(anchor.uppers[si]), int(gold.values[5]), 7)
					expected = pair.x if (col - 12) % 2 == 0 else pair.y
				else:
					for _step in 3:
						expected = RedEquipmentRules.boost(expected) if expected > 0 else expected
			if int(red.values[col]) != expected:
				weapon_ok = false
				break
		if int(red.get("pink_source", -1)) < 0 or int(red.get("green_source", -1)) < 0:
			weapon_ok = false
	check("every gold weapon has red copy with role/level/stat unified formula (q4<q5<q6<q7) and no set link", weapon_ok)
	check("red weapons cover all 4 roles", weapon_roles[0] > 0 and weapon_roles[1] > 0 and weapon_roles[2] > 0 and weapon_roles[3] > 0, str(weapon_roles))
	var red_nonset_armor := 0
	for row in items:
		if int(row.values[2]) == 7 and int(row.values[11]) != 0 and int(row.values[30][1]) < 0:
			red_nonset_armor += 1
	check("red non-set armor = 0 (all 208 red armors covered by new suits)", red_nonset_armor == 0, str(red_nonset_armor))

	print("== set families and 60 level roster ==")
	var set_quality_counts := { 5 : 0 , 6 : 0 , 7 : 0 }
	var missing_control := 0
	var control_tier_bad := 0
	for row in sets:
		var q = int(items[int(row.values[4][1])].values[2])
		set_quality_counts[q] = int(set_quality_counts.get(q, 0)) + 1
		var group: Dictionary = tables[21].rows[int(row.values[1][1])]
		var controls: Array = [ ]
		for link in group.links:
			if int(link[0]) == 5 and int(link[1]) >= 332 and int(link[1]) <= 376:
				controls.append(int(link[1]))
		if controls.size() != 1:
			missing_control += 1
		else:
			var cid = int(controls[0])
			var ok_tier = (q == 4 and cid >= 332 and cid <= 340) or (q == 5 and cid >= 332 and cid <= 340) or (q == 6 and cid >= 350 and cid <= 358) or (q == 7 and cid >= 368 and cid <= 376)
			if not ok_tier: control_tier_bad += 1
	check("set families = 52 gold / 100 green / 100 pink / 100 red", int(set_quality_counts[4]) == 52 and int(set_quality_counts[5]) == 100 and int(set_quality_counts[6]) == 100 and int(set_quality_counts[7]) == 100, str(set_quality_counts))
	check("every green/pink/red set 2pc group has exactly one control special skill", missing_control == 0, str(missing_control))
	check("control tiers gold/green1 / pink3 / red5", control_tier_bad == 0, str(control_tier_bad))
	var expected_60 = { 0 : [ 6 , 7 , 8 , 132 ] , 1 : [ 15 , 16 , 17 , 133 ] , 2 : [ 28 , 29 , 30 , 134 ] , 3 : [ 39 , 40 , 41 , 135 ] }
	var new_names = [ "太初镇岳套装" , "混元伏魔套装" , "九尾焚天套装" , "白骨罗刹套装" ]
	var roster_ok := true
	for role in 4:
		var green_count = 0
		for set_id in sets.size():
			var row = sets[set_id]
			var first = items[int(row.values[4][1])]
			if int(first.values[2]) == 5 and int(first.values[8]) == role:
				green_count += 1
		if green_count != 25: roster_ok = false
		for index in 4:
			var set_id = int(expected_60[role][index])
			var row = sets[set_id]
			var first = items[int(row.values[4][1])]
			if int(first.values[2]) != 5 or int(first.values[8]) != role: roster_ok = false
			if index == 3 and str(row.values[0]) != new_names[role]: roster_ok = false
	check("each role has 25 green sets; 60-level has 4 sets with new 4th names", roster_ok)
	var stat_copy_ok := true
	for profile in EquipmentExpansionRules.NEW_SET_SPECS:
		var source_id = int(profile.source_set)
		var new_id = int(expected_60[int(profile.role)][3])
		var source_members: Array = sets[source_id].values.slice(4)
		var new_members: Array = sets[new_id].values.slice(4)
		if source_members.size() != 4 or new_members.size() != 4:
			stat_copy_ok = false
			continue
		for i in 4:
			var source_item = items[int(source_members[i][1])]
			var new_item = items[int(new_members[i][1])]
			if int(new_item.values[5]) != int(source_item.values[5]): stat_copy_ok = false
			if int(new_item.values[8]) != int(source_item.values[8]): stat_copy_ok = false
			for col in range(12, 30):
				if int(new_item.values[col]) != int(source_item.values[col]): stat_copy_ok = false
	check("new 60-level green sets copy template 60-level stats/required levels", stat_copy_ok)
	var red_stats_ok := true
	for sample_green in [ 650 , 1133 , 1513 , 682 , 718 , 1120 , 1500 , 1139 , 1519 ]:
		var pink_id := PinkEquipmentRules.pink_id(lib, int(sample_green))
		if pink_id < 0:
			red_stats_ok = false
			continue
		var red_id := RedEquipmentRules.red_id_by_pink(lib, pink_id)
		if red_id < 0:
			red_stats_ok = false
			continue
		var green = items[int(sample_green)]
		var pink = items[pink_id]
		var red = items[red_id]
		var anchor := StatRules.anchor_for(lib, int(green.values[8]), int(green.values[11]))
		for col in range(12, 30):
			var gv = int(green.values[1])
			var si := (col - 12) / 2
			var odd := (col - 12) % 2 == 1
			for pair_item in [[green, 5], [pink, 6], [red, 7]]:
				var row_i: Dictionary = pair_item[0]
				var q_i: int = pair_item[1]
				var expected := 0
				if int(green.values[col]) > 0:
					var p := StatRules.level_stats_for(int(anchor.lowers[si]), int(anchor.uppers[si]), int(green.values[5]), q_i)
					expected = p.y if odd else p.x
				if int(row_i.values[col]) != expected:
					red_stats_ok = false
	check("green/pink/red set item stats follow unified formula q5<q6<q7", red_stats_ok)
	var new_family_ok := true
	for role in 4:
		var new_set_id = int(expected_60[role][3])
		for member in sets[new_set_id].values.slice(4):
			var green_id = int(member[1])
			var pink_id = PinkEquipmentRules.pink_id(lib, green_id)
			if pink_id < 0:
				new_family_ok = false
				continue
			var red_id = RedEquipmentRules.red_id_by_pink(lib, pink_id)
			if red_id < 0 or int(items[pink_id].get("green_source", -1)) != green_id or int(items[red_id].get("pink_source", -1)) != pink_id:
				new_family_ok = false
	check("new 60-level sets have linked green_source/pink_source lookup chain", new_family_ok)

	print("== extra 20-level high group pieces ==")
	var extra_ok := true
	for source_id in EquipmentExpansionRules.EXTRA_HIGH_ITEMS:
		var green = items[int(source_id)]
		if int(green.values[2]) != 5: extra_ok = false
		var pink_id = -1
		var red_id = -1
		for row in items:
			if int(row.get("green_source", -1)) == int(source_id):
				if int(row.values[2]) == 6: pink_id = int(row.id)
				elif int(row.values[2]) == 7: red_id = int(row.id)
		if pink_id < 0 or red_id < 0: extra_ok = false
		elif int(green.values[30][1]) < 0 or int(items[pink_id].values[30][1]) != int(green.values[30][1]) + 44 or int(items[red_id].values[30][1]) != int(green.values[30][1]) + 88: extra_ok = false
	check("set32/43 q3 high pieces became green and gained pink+red copies", extra_ok)
	for base_id in [ 20 , 21 , 32 , 43 ]:
		for offset in [ 0 , 44 , 88 ]:
			var set_id = int(base_id) + offset
			var row = sets[set_id]
			var members = row.values.slice(4)
			check("旧集合同 set_id 含两组共%d条成员条目（高低两组各4件，四件即可触发2/3/4累加）" % set_id, members.size() == 8, str(members.size()))

	print("== active suit effects wiring ==")
	var green_effects = EquipmentRules.active_suit_effects(lib, [ { "id" : 650 } , { "id" : 651 } ])
	check("green 2pc set0 activates control effect 332", green_effects.has(332), str(green_effects))
	var pink_members = sets[44].values.slice(4)
	var pink_pair: Array = [ { "id" : int(pink_members[0][1]) } , { "id" : int(pink_members[1][1]) } ]
	var pink_effects = EquipmentRules.active_suit_effects(lib, pink_pair)
	check("pink 2pc set44 activates control effect 350", pink_effects.has(350), str(pink_effects))
	var red_members = sets[88].values.slice(4)
	var red_pair: Array = [ { "id" : int(red_members[0][1]) } , { "id" : int(red_members[1][1]) } ]
	var red_effects = EquipmentRules.active_suit_effects(lib, red_pair)
	check("red 2pc set88 activates control effect 368", red_effects.has(368), str(red_effects))

	print("== boss rush pool/rules ==")
	check("drop categories keep green/pink/frag/gold/red, orange q3 removed", BossRushRules.DROP_CATEGORIES == [ 5 , 6 , 14 , 4 , 7 ])
	check("drop weights sum 400 both modes", BossRushRules.DROP_WEIGHTS.reduce(func(a, b): return a + b) == 400 and BossRushRules.SINGLE_DROP_WEIGHTS.reduce(func(a, b): return a + b) == 400)
	check("drop percentages sum 100 both modes", absf(BossRushRules.DROP_PERCENTAGES.reduce(func(a, b): return a + b) - 100.0) < 0.001 and absf(BossRushRules.SINGLE_DROP_PERCENTAGES.reduce(func(a, b): return a + b) - 100.0) < 0.001)
	check("multi gold20 red10", BossRushRules.DROP_PERCENTAGES[3] == 20 and BossRushRules.DROP_PERCENTAGES[4] == 10)
	check("single gold20.25 red10.25", absf(BossRushRules.SINGLE_DROP_PERCENTAGES[3] - 20.25) < 0.001 and absf(BossRushRules.SINGLE_DROP_PERCENTAGES[4] - 10.25) < 0.001)
	check("normal category boundaries", BossRushRules.category(0, 1) == 5 and BossRushRules.category(80, 1) == 6 and BossRushRules.category(140, 1) == 14 and BossRushRules.category(280, 1) == 4 and BossRushRules.category(360, 1) == 7)
	check("single category boundaries", BossRushRules.category(0, 0) == 5 and BossRushRules.category(81, 0) == 6 and BossRushRules.category(134, 0) == 14 and BossRushRules.category(278, 0) == 4 and BossRushRules.category(359, 0) == 7)
	check("category never returns orange q3", BossRushRules.category(199, 1) != 3 and BossRushRules.category(199, 0) != 3)
	var stage := { "attributes" : { "level" : 60 } , "mode" : 1 }
	var pool: Dictionary = BossRushRules.loot_pool(lib, stage, 413, -1, 0)
	# v7：L60 池 = 本阶段(静态 band5 req60) ∪ 下一阶段(探针70 band0 cycle1 生成 61/65/70)；套装按所属阶段校验。
	var band_tgt := int(LootPoolRules.monster_drop_target(60).band)
	for role in 4:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9917 + role
		var owned: Dictionary = { }
		var own_count := 0
		var other_count := 0
		var seen := { 5 : { } , 6 : { } , 7 : { } }
		var own_order := { 5 : [ ] , 6 : [ ] , 7 : [ ] }
		for draw in 10000:
			var item: Dictionary = BossRushRules.select_good(lib, stage, pool, role, false, rng, owned)
			if item.is_empty() or int(item.table) != 2: continue
			var row: Dictionary = items[int(item.item)]
			var q = int(row.values[2])
			if q in [ 5 , 6 , 7 ]:
				if int(row.values[8]) == role:
					own_count += 1
					own_order[q].append(int(row.id))
				else:
					other_count += 1
				seen[q][int(row.id)] = true
				owned[int(row.id)] = true
		var _q_total := own_count + other_count
		var _own_share := float(own_count) / float(_q_total) if _q_total > 0 else 0.0
		check("boss rush role %d own-role share ~1/2 under 1/2+1/6 weighted rule" % role, _q_total > 100 and _own_share >= 0.35 and _own_share <= 0.65, "own=%.2f n=%d" % [_own_share, _q_total])
		# 等级60 池只含 band5 套装；抽样套装件必须同档；本职业未拥有优先阶段开出的本职业件不得重复。
		var band_bad := 0
		var pool_by_q: Dictionary = { 5: 0, 6: 0, 7: 0 }
		for link in pool.links:
			if int(link[0]) != 2: continue
			var prow = items[int(link[1])]
			if int(prow.values[8]) == role and pool_by_q.has(int(prow.values[2])):
				pool_by_q[int(prow.values[2])] += 1
		var distinct_ok := true
		for q in [ 5 , 6 , 7 ]:
			for id in seen[q]:
				var srow: Dictionary = items[id]
				if int(srow.values[30][0]) == 13 and int(srow.values[30][1]) >= 0:
					if PoolRef.row_stage(lib, srow, 60) == 0:
						band_bad += 1
			# 未集齐前本职业件不得重复；集齐后回退重复属预期，只比对前 N（池内本职业该品质件数）件。
			var first_part: Array = own_order[q].slice(0, mini(pool_by_q[q], own_order[q].size()))
			var first_set := { }
			for id in first_part:
				if first_set.has(id): distinct_ok = false
				first_set[id] = true
		check("boss rush role %d sampled set pieces all in own stage band (v7 union)" % role, band_bad == 0, str(band_bad))
		check("boss rush role %d own-role drops distinct before completion" % role, distinct_ok)
	# 池内结构：红装/绿粉套装件各 >0，无橙装(q3)，套装件均属 band5。
	var pool_red_count := 0
	var pool_green_pink_sets := 0
	var pool_q3 := 0
	var pool_band_bad := 0
	for link in pool.links:
		if int(link[0]) != 2: continue
		var prow = items[int(link[1])]
		var pq = int(prow.values[2])
		if pq == 3:
			pool_q3 += 1
		elif pq == 7:
			pool_red_count += 1
		elif pq in [ 5 , 6 ] and int(prow.values[30][0]) == 13 and int(prow.values[30][1]) >= 0:
			pool_green_pink_sets += 1
			if PoolRef.row_stage(lib, prow, 60) == 0:
				pool_band_bad += 1
	check("boss rush pool keeps red items (count>0)", pool_red_count > 0, str(pool_red_count))
	check("boss rush pool keeps green/pink set items (count>0)", pool_green_pink_sets > 0, str(pool_green_pink_sets))
	check("boss rush pool has no orange q3 link", pool_q3 == 0, str(pool_q3))
	check("boss rush pool set pieces all in own stage band (v7 union)", pool_band_bad == 0, str(pool_band_bad))
	var pool_union_bad := 0
	for link in pool.links:
		if int(link[0]) == 2 and PoolRef.row_stage(lib, items[int(link[1])], 60) == 0:
			pool_union_bad += 1
	check("boss rush pool all equipment in two-stage union", pool_union_bad == 0, str(pool_union_bad))
	var has_red_weapon := false
	for link in pool.links:
		if int(link[0]) == 2 and int(items[int(link[1])].values[2]) == 7 and int(items[int(link[1])].values[11]) == 0:
			has_red_weapon = true
	check("red weapons enter boss rush pool", has_red_weapon)
	var synthetic_profile := { "equipment" : [ { "id" : 650 , "uid" : 1 } ] , "storage_equipment" : [ { "id" : 651 , "uid" : 2 } ] , "pouch_equipment" : [ ] }
	var owned_sample = BossRushRules.owned_item_ids(synthetic_profile)
	check("owned_item_ids includes bag and storage equipment", owned_sample.has(650) and owned_sample.has(651))

	print("== enemy drops and exp (v5: 只保留经验字段归一) ==")
	var exp_field_bad := 0
	for row in tables[4].rows:
		var v: Array = row.values
		if int(v[22]) != int(v[2]) * 20: exp_field_bad += 1
	check("all enemy exp fields normalized to 20*level", exp_field_bad == 0, str(exp_field_bad))
	# v5：不再要求/允许 EnemyDropRules 修池、补 8% 掉率；这些保持原版表数据。
	var ed_src := FileAccess.get_file_as_string("res://domain/enemy_drop_rules.gd")
	check("v5 EnemyDropRules only keeps exp logic", not ed_src.contains("EMPTY_POOL_TEMPLATE") and not ed_src.contains("DEFAULT_ITEM_DROP_CHANCE") and not ed_src.contains("SPECIAL_NO_POOL_FALLBACK "))
	var t20: Array = []
	t20.resize(23)
	t20[2] = 20
	t20[22] = 400
	check("exp base 20 level = 400", EnemyDropRules.experience_base(20) == 400)
	check("exp formula level20 gives 400 regardless hero level", GroundLootRules.experience(t20, 20, 0) == 400 and GroundLootRules.experience(t20, 60, 0) == 400 and GroundLootRules.experience(t20, 1, 0) == 400)
	check("exp bonus added after level base", GroundLootRules.experience(t20, 20, 25) == 425)
	check("exp level1 = 20", EnemyDropRules.experience_base(1) == 20)
	check("exp level100 = 2000", EnemyDropRules.experience_base(100) == 2000)
	check("exp level0 = 0", EnemyDropRules.experience_base(0) == 0)

	print("== idempotence ==")
	var size_before = items.size()
	var set_size_before = sets.size()
	PinkEquipmentRules.extend_tables(tables)
	RedEquipmentRules.extend_tables(tables)
	EquipmentExpansionRules.extend_tables(tables)
	EnemyDropRules.extend_tables(tables)
	check("extensions are idempotent", items.size() == size_before and sets.size() == set_size_before, "%d/%d" % [items.size(), sets.size()])

	print("EQUIPMENT_EXPANSION_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)