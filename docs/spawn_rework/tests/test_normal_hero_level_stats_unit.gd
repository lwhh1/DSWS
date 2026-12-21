extends SceneTree

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _f32(value: float) -> float:
	return PackedFloat32Array([value])[0]

func _expected_base_power(row: Array, level: int) -> float:
	var attack = _f32(float(CombatRules.hero_base_attack(row, level)))
	var defense = _f32(float(CombatRules.hero_base_defense(row, level)))
	var power = _f32(_f32(attack / _f32(1.2)) + _f32(defense * 0.5))
	for column in [0, 4]:
		power = _f32(power + _f32(_f32(int(row[column]) + int(row[column + 1]) * level) * _f32(0.15)))
	for pair in [[8, 33], [10, 34], [12, 35]]:
		var attribute = _f32(int(row[pair[0]]) + int(row[pair[0] + 1]) * level)
		var extra = _f32(attribute - _f32(int(row[pair[1]])))
		power = _f32(power + _f32(extra * _f32(0.1 if pair[0] == 12 else 0.05)))
	return _f32(power + _f32(_f32(float(int(row[2]) + int(row[3]) * level)) / 25.0))

func _soul_stat(properties: Dictionary, key: String) -> int:
	var total := 0
	for property in properties:
		var index := int(property) - 13
		if index >= 0 and index < EquipmentRules.STAT_KEYS.size() and str(EquipmentRules.STAT_KEYS[index]) == key:
			total += int(properties[property])
	return total

func _state_at(lib: LegacyLibrary, hero: int, level: int) -> Dictionary:
	var state := ProfileService.new_hero(lib, hero, "测试")
	state.erase("active_stage")
	state["level"] = level
	state["xp"] = 0
	return state

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()

	print("== normal branch constants and table audit ==")
	check("normal hero attack growth constant is +10/level", CombatRules.HERO_LEVEL_ATTACK_GAIN == 10, str(CombatRules.HERO_LEVEL_ATTACK_GAIN))
	check("normal hero defense growth constant is +5/level", CombatRules.HERO_LEVEL_DEFENSE_GAIN == 5, str(CombatRules.HERO_LEVEL_DEFENSE_GAIN))
	for hero in range(0, 4):
		var row: Array = lib.row(3, hero).values
		check("normal hero %d base attack/defense and growth columns are all 0" % hero,
			int(row[29]) == 0 and int(row[30]) == 0 and int(row[31]) == 0 and int(row[32]) == 0,
			"atk_base=%d atk_growth=%d def_base=%d def_growth=%d" % [int(row[29]), int(row[30]), int(row[31]), int(row[32])])

	print("== normal per-hero level growth: attack +10 / defense +5 ==")
	for hero in range(0, 4):
		var row: Array = lib.row(3, hero).values
		check("normal hero %d level 0 keeps base attack/defense" % hero,
			CombatRules.hero_base_attack(row, 0) == int(row[29]) and CombatRules.hero_base_defense(row, 0) == int(row[31]))
		check("normal hero %d level 1 adds +10 attack / +5 defense" % hero,
			CombatRules.hero_base_attack(row, 1) == int(row[29]) + 10 and CombatRules.hero_base_defense(row, 1) == int(row[31]) + 5)
		check("normal hero %d level 2 adds +20 attack / +10 defense" % hero,
			CombatRules.hero_base_attack(row, 2) == int(row[29]) + 20 and CombatRules.hero_base_defense(row, 2) == int(row[31]) + 10)
		for level in [10, 20, 60, 88, 89, 100, 1000000]:
			check("normal hero %d level %d attack/defense grow linearly +10/+5 per level" % [hero, level],
				CombatRules.hero_base_attack(row, level) == int(row[29]) + 10 * level and CombatRules.hero_base_defense(row, level) == int(row[31]) + 5 * level,
				"atk=%d def=%d" % [CombatRules.hero_base_attack(row, level), CombatRules.hero_base_defense(row, level)])
		var multi_ok := true
		for level in range(1, 51):
			if CombatRules.hero_base_attack(row, level) - CombatRules.hero_base_attack(row, level - 1) != 10:
				multi_ok = false
			if CombatRules.hero_base_defense(row, level) - CombatRules.hero_base_defense(row, level - 1) != 5:
				multi_ok = false
		check("normal hero %d continuous levels 1..50 each step is exactly +10 attack / +5 defense" % hero, multi_ok)
		check("normal hero %d negative level does not subtract stats" % hero,
			CombatRules.hero_base_attack(row, -3) == int(row[29]) and CombatRules.hero_base_defense(row, -3) == int(row[31]))
		var modified: Array = row.duplicate()
		modified[30] = 123
		modified[32] = 77
		check("normal hero %d replaces original growth columns instead of stacking them" % hero,
			CombatRules.hero_base_attack(modified, 2) == int(row[29]) + 20 and CombatRules.hero_base_defense(modified, 2) == int(row[31]) + 10)

	print("== CombatRules.hero_stats matches new normal formula for all heroes ==")
	for hero in range(0, 4):
		var row: Array = lib.row(3, hero).values
		for level in [1, 2, 10, 60, 88, 89, 1000000]:
			var state := _state_at(lib, hero, level)
			var stats := CombatRules.hero_stats(lib, state)
			var def_pct: int = int(row[4]) + int(row[5]) * level
			var raw_hp: int = int(row[2]) + int(row[3]) * level
			var expected_hp: int = CombatRules.health_limit(raw_hp, def_pct)
			check("normal hero %d level %d hero_stats attack/defense match +10/+5" % [hero, level],
				int(stats.attack) == int(row[29]) + 10 * level and int(stats.defense) == int(row[31]) + 5 * level,
				"atk=%d def=%d" % [int(stats.attack), int(stats.defense)])
			check("normal hero %d level %d hero_stats max_hp keeps original linear HP formula then health_limit" % [hero, level],
				int(stats.max_hp) == expected_hp, "hp=%d expected=%d raw=%d" % [int(stats.max_hp), expected_hp, raw_hp])
			check("normal hero %d level %d defense_percent and max_resource formulas unchanged" % [hero, level],
				int(stats.defense_percent) == def_pct and int(stats.max_resource) == int(row[6]) + int(row[7]) * level)
			check("normal hero %d level %d hp snapshots max_hp" % [hero, level], int(stats.hp) == int(stats.max_hp))
			check("normal hero %d level %d LegacyHeroPower.base_value uses new formula" % [hero, level],
				absf(LegacyHeroPower.base_value(row, level) - _expected_base_power(row, level)) < 0.001,
				"actual=%s expected=%s" % [str(LegacyHeroPower.base_value(row, level)), str(_expected_base_power(row, level))])
			check("normal hero %d level %d LegacyHeroPower.value matches base_value on clean state" % [hero, level],
				LegacyHeroPower.value(lib, state) == int(LegacyHeroPower.base_value(row, level)))

	print("== actual level-up via Progression.settle changes stats by +10 attack / +5 defense ==")
	for hero in range(0, 4):
		var before := _state_at(lib, hero, 1)
		var before_stats := CombatRules.hero_stats(lib, before)
		var leveled := before.duplicate(true)
		Progression.add_xp(leveled, Progression.threshold(lib, hero, 1))
		var gained := Progression.settle(lib, leveled)
		var after_stats := CombatRules.hero_stats(lib, leveled)
		check("normal hero %d real level-up 1->2 gains at least one level" % hero, gained >= 1 and int(leveled.level) >= 2, "level=%d" % int(leveled.level))
		check("normal hero %d level-up stats difference matches +10 attack/+5 defense per level" % hero,
			int(after_stats.attack) - int(before_stats.attack) == 10 * int(leveled.level) - 10 and int(after_stats.defense) - int(before_stats.defense) == 5 * int(leveled.level) - 5,
			"atk=%d->%d def=%d->%d" % [int(before_stats.attack), int(after_stats.attack), int(before_stats.defense), int(after_stats.defense)])

	print("== equipment and soul bonuses stack once without duplicating normal hero level stats ==")
	var hero0_row: Array = lib.row(3, 0).values
	var item_id := 0
	for candidate in range(0, lib.tables[2].rows.size()):
		var link: Array = lib.row(2, candidate).values[30]
		if int(link[0]) != 13:
			item_id = candidate
			break
	var clean := _state_at(lib, 0, 10)
	var combo := clean.duplicate(true)
	combo["equipment"] = [{"uid": 9001, "id": item_id, "quantity": 1, "stats": {"attack": 7, "defense": 3, "max_hp": 100}, "gems": [], "rare_attributes": []}]
	combo["equipped"] = {"0": 9001}
	combo["souls"] = {"0": 50}
	combo["active_soul"] = 0
	var clean_stats := CombatRules.hero_stats(lib, clean)
	var combo_stats := CombatRules.hero_stats(lib, combo)
	var soul_row := SoulService.linked_row(lib, 0)
	var soul_props := SoulService.properties(soul_row, 50)
	var soul_atk := _soul_stat(soul_props, "attack")
	var soul_def := _soul_stat(soul_props, "defense")
	var soul_hp := _soul_stat(soul_props, "max_hp")
	var soul_def_pct := _soul_stat(soul_props, "defense_percent")
	var combo_def_pct: int = int(hero0_row[4]) + int(hero0_row[5]) * 10 + soul_def_pct
	var combo_expected_hp: int = CombatRules.health_limit(int(hero0_row[2]) + int(hero0_row[3]) * 10 + 100 + soul_hp, combo_def_pct)
	check("normal level 10 combo attack equals hero base(10) + gear + soul exactly once",
		int(combo_stats.attack) == CombatRules.hero_base_attack(hero0_row, 10) + 7 + soul_atk and int(combo_stats.attack) > int(clean_stats.attack),
		"combo=%d clean=%d base=%d gear=7 soul=%d" % [int(combo_stats.attack), int(clean_stats.attack), CombatRules.hero_base_attack(hero0_row, 10), soul_atk])
	check("normal level 10 combo defense equals hero base(10) + gear + soul exactly once",
		int(combo_stats.defense) == CombatRules.hero_base_defense(hero0_row, 10) + 3 + soul_def and int(combo_stats.defense) > int(clean_stats.defense),
		"combo=%d clean=%d base=%d gear=3 soul=%d" % [int(combo_stats.defense), int(clean_stats.defense), CombatRules.hero_base_defense(hero0_row, 10), soul_def])
	check("normal level 10 combo raw HP equals original base HP + gear HP + soul HP, then health_limit",
		int(combo_stats.max_hp) == combo_expected_hp, "combo=%d expected=%d" % [int(combo_stats.max_hp), combo_expected_hp])
	var combo_next := combo.duplicate(true)
	combo_next["level"] = 11
	var combo_next_stats := CombatRules.hero_stats(lib, combo_next)
	check("normal with gear/soul equipped, level 10->11 still adds exactly +10 attack / +5 defense",
		int(combo_next_stats.attack) - int(combo_stats.attack) == 10 and int(combo_next_stats.defense) - int(combo_stats.defense) == 5)
	check("normal with gear/soul equipped, clean level 1->2 growth still +10 attack / +5 defense",
		int(CombatRules.hero_stats(lib, _state_at(lib, 0, 2)).attack) - int(CombatRules.hero_stats(lib, _state_at(lib, 0, 1)).attack) == 10 and
		int(CombatRules.hero_stats(lib, _state_at(lib, 0, 2)).defense) - int(CombatRules.hero_stats(lib, _state_at(lib, 0, 1)).defense) == 5)

	print("== enemy stats remain independent from hero growth ==")
	var enemy_values: Array = []
	for index in range(18):
		enemy_values.append(0)
	enemy_values[12] = 1234
	enemy_values[13] = 55
	enemy_values[14] = 22
	var enemy := CombatRules.enemy_stats(enemy_values)
	check("normal enemy_stats still reads raw enemy table HP/attack/defense",
		int(enemy.hp) == 1234 and int(enemy.max_hp) == 1234 and int(enemy.attack) == 55 and int(enemy.defense) == 22)

	print("== hero_stats field completeness and row formulas for all heroes ==")
	for hero in range(0, 4):
		var row: Array = lib.row(3, hero).values
		for level in [1, 10, 88, 100]:
			var st := _state_at(lib, hero, level)
			var st_stats := CombatRules.hero_stats(lib, st)
			var keys := ["max_hp", "hp", "attack", "defense", "hit", "dodge", "critical", "level",
				"attack_percent", "defense_percent", "max_resource", "resource", "speed_percent"]
			var missing := ""
			for k in keys:
				if not st_stats.has(k): missing += k + " "
			check("normal hero %d level %d hero_stats exposes every required field" % [hero, level], missing == "", "missing=" + missing)
			var def_pct: int = int(row[4]) + int(row[5]) * level
			var raw_hp: int = int(row[2]) + int(row[3]) * level
			var exp_hp: int = CombatRules.health_limit(raw_hp, def_pct)
			check("normal hero %d level %d completeness: attack/defense/hp/defense_percent/max_resource match formulas" % [hero, level],
				int(st_stats.attack) == int(row[29]) + 10 * level and int(st_stats.defense) == int(row[31]) + 5 * level and
				int(st_stats.max_hp) == exp_hp and int(st_stats.hp) == exp_hp and
				int(st_stats.defense_percent) == def_pct and int(st_stats.max_resource) == int(row[6]) + int(row[7]) * level and
				int(st_stats.resource) == int(st_stats.max_resource),
				"atk=%d def=%d hp=%d defpct=%d res=%d" % [int(st_stats.attack), int(st_stats.defense), int(st_stats.max_hp), int(st_stats.defense_percent), int(st_stats.max_resource)])
			check("normal hero %d level %d completeness: hit/dodge/critical/attack_percent/speed_percent match row" % [hero, level],
				int(st_stats.hit) == int(row[8]) + int(row[9]) * level and int(st_stats.dodge) == int(row[10]) + int(row[11]) * level and
				int(st_stats.critical) == int(row[12]) + int(row[13]) * level and int(st_stats.attack_percent) == int(row[0]) + int(row[1]) * level and
				int(st_stats.speed_percent) == int(row[28]))

	print("== old save recomputes live from level, no persisted combat stats, validator accepts ==")
	for hero in range(0, 4):
		for level in [1, 88, 100]:
			var old := _state_at(lib, hero, level)
			var leaked := ""
			for persisted in ["attack", "defense", "hp", "max_hp", "resource", "max_resource"]:
				if old.has(persisted): leaked += persisted + " "
			check("normal hero %d level %d old-style save stores no attack/defense/hp/resource field" % [hero, level], leaked == "", "leaked=" + leaked)
			# 本快照缺少 assets/compiled/scenes/config.bin，完整 SaveValidator.validate 的场景/位置校验无法在此运行；
			# 这里直接核对本次升级改动触及的 schema 字段与等级区间谓词，确认旧存档不因新公式缺字段而误报。
			check("normal hero %d level %d old-style save keeps every required schema field" % [hero, level],
				old.has_all(SaveStore.fresh_state().keys()))
			check("normal hero %d level %d level passes SaveValidator range check 1..MAX_LEVEL" % [hero, level],
				SaveValidator.integer(old.level, 1, Progression.MAX_LEVEL))
			var live_a := CombatRules.hero_stats(lib, old)
			var live_b := CombatRules.hero_stats(lib, old)
			check("normal hero %d level %d stats recompute identically and stay level-derived" % [hero, level],
				int(live_a.attack) == int(live_b.attack) and int(live_a.defense) == int(live_b.defense) and
				int(live_a.attack) == int(lib.row(3, hero).values[29]) + 10 * level and
				int(live_a.defense) == int(lib.row(3, hero).values[31]) + 5 * level)

	print("== panel LegacyHeroPower.value matches battle stats plus gear/soul/set exactly once ==")
	for hero in range(0, 4):
		var prow: Array = lib.row(3, hero).values
		for level in [1, 10, 88]:
			var pstate := _state_at(lib, hero, level)
			var pclean := LegacyHeroPower.value(lib, pstate)
			check("normal hero %d level %d clean panel equals base_value" % [hero, level],
				pclean == int(LegacyHeroPower.base_value(prow, level)))
			var pcombo := pstate.duplicate(true)
			pcombo["equipment"] = [{"uid": 9001, "id": item_id, "quantity": 1, "stats": {"attack": 7, "defense": 3, "max_hp": 100}, "gems": [], "rare_attributes": []}]
			pcombo["equipped"] = {"0": 9001}
			pcombo["souls"] = {"0": 50}
			pcombo["active_soul"] = 0
			var base_power := LegacyHeroPower.base_value(prow, level)
			var gear_power := 0
			for item in pcombo["equipment"]:
				gear_power += EquipmentRules.instance_power(lib, item)
			var srow := SoulService.linked_row(lib, 0)
			var sprops := SoulService.properties(srow, 50)
			var sstats := {}
			for prop in sprops:
				sstats[EquipmentRules.STAT_KEYS[int(prop) - 13]] = sprops[prop]
			var soul_power := EquipmentRules.fight_power(sstats)
			var set_counts := {}
			for item in pcombo["equipment"]:
				var link: Array = lib.row(2, int(item.id)).values[30]
				if int(link[0]) == 13 and int(link[1]) >= 0:
					var sid := int(link[1])
					set_counts[sid] = int(set_counts.get(sid, 0)) + 1
			var set_power := 0
			for sid in set_counts:
				for tier in range(1, mini(4, int(set_counts[sid]))):
					for effect in EquipmentRules.suit_effects(lib, int(sid), tier + 1):
						set_power += int(lib.row(5, int(effect)).values[14]) * 10
			var expected_panel := int(base_power + gear_power + soul_power + set_power)
			check("normal hero %d level %d panel value equals battle stats + gear + soul + set once" % [hero, level],
				LegacyHeroPower.value(lib, pcombo) == expected_panel and LegacyHeroPower.value(lib, pcombo) > int(base_power),
				"panel=%d expected=%d base=%d gear=%d soul=%d set=%d" % [LegacyHeroPower.value(lib, pcombo), expected_panel, int(base_power), gear_power, soul_power, set_power])

	print("NORMAL_HERO_LEVEL_STATS_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)