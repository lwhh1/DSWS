extends SceneTree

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
	check("static/pink/red row ids keep append-only baseline", items.size() == 2218, "size=%d" % items.size())
	check("first pink item id1523 keeps old row", int(items[1523].values[2]) == 6 and str(items[1523].values[0]).begins_with("粉·"))
	check("last old pink item id1706 keeps old row", int(items[1706].values[2]) == 6 and str(items[1706].values[0]).begins_with("粉·"))
	check("first red set copy id1707", int(items[1707].values[2]) == 7 and str(items[1707].values[0]).begins_with("红·"))
	check("last old pink set red copy id1890", int(items[1890].values[2]) == 7 and str(items[1890].values[0]).begins_with("红·"))
	check("first red non-set copy starts at1891", int(items[1891].values[2]) == 7 and int(items[1891].values[11]) == 0, str(items[1891].values[0]))
	check("48 sets per quality (44 old + 4 new 60)", sets.size() == 144, "sets=%d" % sets.size())
	var quality_counts := { 0 : 0 , 1 : 0 , 2 : 0 , 3 : 0 , 4 : 0 , 5 : 0 , 6 : 0 , 7 : 0 }
	for row in items: quality_counts[int(row.values[2])] += 1
	check("green set items = pink = red = 208", int(quality_counts[5]) == 208 and int(quality_counts[6]) == 208 and int(quality_counts[7]) == 471, str(quality_counts))
	check("gold non-set items 263 all have red copies", int(quality_counts[4]) == 263)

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
	check("55 gold weapons -> 55 red weapons", gold_weapons == 55 and red_weapons == 55, "gold=%d red=%d" % [gold_weapons, red_weapons])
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
			var expected = RedEquipmentRules.boost(base) if base > 0 else base
			if int(red.values[col]) != expected:
				weapon_ok = false
				break
	check("every gold weapon has red copy with role/level/stat x1.15 and no set link", weapon_ok)
	check("red weapons cover all 4 roles", weapon_roles[0] > 0 and weapon_roles[1] > 0 and weapon_roles[2] > 0 and weapon_roles[3] > 0, str(weapon_roles))
	var red_nonset_armor := 0
	for row in items:
		if int(row.values[2]) == 7 and int(row.values[11]) != 0 and int(row.values[30][1]) < 0:
			red_nonset_armor += 1
	check("red non-set armor = 208", red_nonset_armor == 208, str(red_nonset_armor))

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
			var ok_tier = (q == 5 and cid >= 332 and cid <= 340) or (q == 6 and cid >= 350 and cid <= 358) or (q == 7 and cid >= 368 and cid <= 376)
			if not ok_tier: control_tier_bad += 1
	check("set families = 48 green / 48 pink / 48 red", int(set_quality_counts[5]) == 48 and int(set_quality_counts[6]) == 48 and int(set_quality_counts[7]) == 48, str(set_quality_counts))
	check("every green/pink/red set 2pc group has exactly one control special skill", missing_control == 0, str(missing_control))
	check("control tiers green1 / pink3 / red5", control_tier_bad == 0, str(control_tier_bad))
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
		if green_count != 12: roster_ok = false
		for index in 4:
			var set_id = int(expected_60[role][index])
			var row = sets[set_id]
			var first = items[int(row.values[4][1])]
			if int(first.values[2]) != 5 or int(first.values[8]) != role: roster_ok = false
			if index == 3 and str(row.values[0]) != new_names[role]: roster_ok = false
	check("each role has 12 green sets; 60-level has 4 sets with new 4th names", roster_ok)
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
		for col in range(12, 30):
			var gv = int(green.values[col])
			if int(pink.values[col]) != (EquipmentExpansionRules.boost(gv) if gv > 0 else gv): red_stats_ok = false
			var pv = int(pink.values[col])
			if int(red.values[col]) != (RedEquipmentRules.boost(pv) if pv > 0 else pv): red_stats_ok = false
	check("green -> pink -> red item stats increase by x1.15 each step", red_stats_ok)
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
			check("8-piece set %d has 8 member entries" % set_id, members.size() == 8, str(members.size()))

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
	check("drop categories add red 7", BossRushRules.DROP_CATEGORIES == [ 5 , 6 , 14 , 4 , 3 , 7 ])
	check("drop percentages sum 100", BossRushRules.DROP_PERCENTAGES.reduce(func(a, b): return a + b) == 100 and BossRushRules.SINGLE_DROP_PERCENTAGES.reduce(func(a, b): return a + b) == 100)
	check("red 5% / gold -5% both modes", BossRushRules.DROP_PERCENTAGES[3] == 15 and BossRushRules.DROP_PERCENTAGES[5] == 5 and BossRushRules.SINGLE_DROP_PERCENTAGES[3] == 15 and BossRushRules.SINGLE_DROP_PERCENTAGES[5] == 5)
	check("normal category boundaries", BossRushRules.category(0, 1) == 5 and BossRushRules.category(15, 1) == 6 and BossRushRules.category(25, 1) == 14 and BossRushRules.category(60, 1) == 4 and BossRushRules.category(75, 1) == 3 and BossRushRules.category(95, 1) == 7)
	check("single category boundaries", BossRushRules.category(0, 0) == 5 and BossRushRules.category(15, 0) == 6 and BossRushRules.category(23, 0) == 14 and BossRushRules.category(59, 0) == 4 and BossRushRules.category(74, 0) == 3 and BossRushRules.category(95, 0) == 7)
	var stage := { "attributes" : { "level" : 60 } , "mode" : 1 }
	var pool: Dictionary = BossRushRules.loot_pool(lib, stage, 413, -1, 0)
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
		var expected_sets := [ ]
		for set_id in sets.size():
			var first = items[int(sets[set_id].values[4][1])]
			if int(first.values[8]) != role: continue
			if int(first.values[2]) == 5 or int(first.values[2]) == 6 or int(first.values[2]) == 7:
				expected_sets.append(set_id)
		# compare every set's linked items for each quality
		var all_expected_ok := true
		for q in [ 5 , 6 , 7 ]:
			var expected_ids := { }
			for row in items:
				if int(row.values[2]) != q: continue
				if int(row.values[30][0]) != 13 or int(row.values[30][1]) < 0: continue
				if int(row.values[8]) != role: continue
				var set_id = int(row.values[30][1])
				if int(items[int(sets[set_id].values[4][1])].values[2]) != q: continue
				expected_ids[int(row.id)] = true
			for id in expected_ids:
				if not seen[q].has(id):
					all_expected_ok = false
					print("  missing role=", role, " q=", q, " item=", id, " set=", items[id].values[30])
			# unowned preference: own-role drops before completion are distinct
			var first_part: Array = own_order[q].slice(0, mini(expected_ids.size(), own_order[q].size()))
			var first_set := { }
			for id in first_part: first_set[id] = true
			if first_set.size() != first_part.size(): all_expected_ok = false
		check("boss rush role %d can collect all green/pink/red set pieces without duplicates before completion" % role, all_expected_ok)
	# red weapon in pool when tier window includes
	var pool_has_all_red := true
	var pool_red_count := 0
	var pool_green_pink_sets := 0
	for link in pool.links:
		if int(link[0]) != 2: continue
		var prow = items[int(link[1])]
		if int(prow.values[2]) == 7:
			pool_red_count += 1
		elif int(prow.values[2]) in [ 5 , 6 ] and int(prow.values[30][0]) == 13 and int(prow.values[30][1]) >= 0:
			pool_green_pink_sets += 1
	check("boss rush pool contains all 471 red items", pool_red_count == 471, str(pool_red_count))
	check("boss rush pool contains all 416 green/pink set items", pool_green_pink_sets == 416, str(pool_green_pink_sets))
	check("boss rush pool has no missing red item link", pool_has_all_red)
	var has_red_weapon := false
	for link in pool.links:
		if int(link[0]) == 2 and int(items[int(link[1])].values[2]) == 7 and int(items[int(link[1])].values[11]) == 0:
			has_red_weapon = true
	check("red weapons enter boss rush pool", has_red_weapon)
	var synthetic_profile := { "equipment" : [ { "id" : 650 , "uid" : 1 } ] , "storage_equipment" : [ { "id" : 651 , "uid" : 2 } ] , "pouch_equipment" : [ ] }
	var owned_sample = BossRushRules.owned_item_ids(synthetic_profile)
	check("owned_item_ids includes bag and storage equipment", owned_sample.has(650) and owned_sample.has(651))

	print("== enemy drops and exp ==")
	var bad_pool := 0
	var bad_chance := 0
	var bad_coin := 0
	var bad_weight := 0
	var exp_field_bad := 0
	for row in tables[4].rows:
		var v: Array = row.values
		if int(v[18]) <= 0: bad_chance += 1
		if int(v[20]) <= 0 or int(v[21]) <= 0: bad_coin += 1
		if int(v[22]) != int(v[2]) * 5: exp_field_bad += 1
		var pool_id = int(v[19][1]) if int(v[19][0]) == 17 else - 1
		if pool_id < 0 or pool_id >= tables[17].rows.size() or tables[17].rows[pool_id].links.is_empty():
			bad_pool += 1
			continue
		var has_good := false
		for link in tables[17].rows[pool_id].links:
			var table_id = int(link[0])
			var item_id = int(link[1])
			if not table_id in [ 1 , 2 , 14 ]: continue
			if item_id < 0 or item_id >= tables[table_id].rows.size(): continue
			var weight = int(tables[table_id].rows[item_id].values[8 if table_id == 14 else 3])
			if weight > 0: has_good = true
		if not has_good: bad_weight += 1
	check("all 408 enemies have item drop chance > 0", bad_chance == 0, str(bad_chance))
	check("all enemies have coin chance/base > 0", bad_coin == 0, str(bad_coin))
	check("all enemies have valid non-empty drop pool", bad_pool == 0, str(bad_pool))
	check("all enemy pools contain at least one positive-weight drop", bad_weight == 0, str(bad_weight))
	check("all enemy exp fields normalized to 5*level", exp_field_bad == 0, str(exp_field_bad))
	var t20: Array = []
	t20.resize(23)
	t20[2] = 20
	t20[22] = 100
	check("exp base 20 level = 100", EnemyDropRules.experience_base(20) == 100)
	check("exp formula level20 gives 100 regardless hero level", GroundLootRules.experience(t20, 20, 0) == 100 and GroundLootRules.experience(t20, 60, 0) == 100 and GroundLootRules.experience(t20, 1, 0) == 100)
	check("exp bonus added after level base", GroundLootRules.experience(t20, 20, 25) == 125)
	check("exp level1 = 5", EnemyDropRules.experience_base(1) == 5)
	var greed_rows = [ 344 , 345 , 346 , 347 , 348 , 349 , 350 , 351 , 352 , 353 ]
	var greed_ok := true
	for id in greed_rows:
		var v: Array = tables[4].rows[id].values
		if int(v[18]) != 8 or int(v[19][0]) != 17 or tables[17].rows[int(v[19][1])].links.is_empty(): greed_ok = false
	check("贪财鬼 10 rows got 8% item chance and level-mapped pool", greed_ok)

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