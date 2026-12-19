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

func _idiv(a: int, b: int) -> int:
	@warning_ignore("integer_division")
	return a / b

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
	return _f32(power + _f32(_f32(float(CombatRules.hero_base_max_hp(row, level))) / 25.0))

func _soul_stat(properties: Dictionary, key: String) -> int:
	var total := 0
	for property in properties:
		var index := int(property) - 13
		if index >= 0 and index < EquipmentRules.STAT_KEYS.size() and str(EquipmentRules.STAT_KEYS[index]) == key:
			total += int(properties[property])
	return total

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var base_hp_table := [400, 350, 300, 320]
	var hp_growth_table := [350, 300, 270, 290]
	var hp_per_level_table := [7, 6, 5, 5]

	print("== constants and table audit ==")
	check("hero attack growth constant is +20/level", CombatRules.HERO_LEVEL_ATTACK_GAIN == 20)
	check("hero defense growth constant is +5/level", CombatRules.HERO_LEVEL_DEFENSE_GAIN == 5)
	check("hero HP growth divisor is 50", CombatRules.HERO_LEVEL_HP_GROWTH_DIVISOR == 50)
	for hero in range(0, 4):
		var row: Array = lib.row(3, hero).values
		check("hero %d raw base HP is %d and HP growth is %d" % [hero, base_hp_table[hero], hp_growth_table[hero]],
			int(row[2]) == base_hp_table[hero] and int(row[3]) == hp_growth_table[hero],
			"base=%d growth=%d" % [int(row[2]), int(row[3])])
		check("hero %d level 1 HP gain floor(growth/50) is %d" % [hero, hp_per_level_table[hero]],
			CombatRules.hero_level_hp_growth(int(row[3]), 1) == hp_per_level_table[hero],
			"gain=%d" % CombatRules.hero_level_hp_growth(int(row[3]), 1))
		check("hero %d original table attack/defense growth columns are both 0" % hero, int(row[30]) == 0 and int(row[32]) == 0,
			"atk_base=%d atk_growth=%d def_base=%d def_growth=%d" % [int(row[29]), int(row[30]), int(row[31]), int(row[32])])

	print("== per-hero level growth: attack +20 / defense +5 ==")
	for hero in range(0, 4):
		var row: Array = lib.row(3, hero).values
		check("hero %d level 0 keeps base attack/defense" % hero,
			CombatRules.hero_base_attack(row, 0) == int(row[29]) and CombatRules.hero_base_defense(row, 0) == int(row[31]))
		check("hero %d level 1 adds +20 attack / +5 defense" % hero,
			CombatRules.hero_base_attack(row, 1) == int(row[29]) + 20 and CombatRules.hero_base_defense(row, 1) == int(row[31]) + 5)
		check("hero %d level 2 adds +40 attack / +10 defense" % hero,
			CombatRules.hero_base_attack(row, 2) == int(row[29]) + 40 and CombatRules.hero_base_defense(row, 2) == int(row[31]) + 10)
		for level in [88, 89, 100, 1000000]:
			check("hero %d level %d attack/defense grow linearly +20/+5 per level" % [hero, level],
				CombatRules.hero_base_attack(row, level) == int(row[29]) + 20 * level and CombatRules.hero_base_defense(row, level) == int(row[31]) + 5 * level,
				"atk=%d def=%d" % [CombatRules.hero_base_attack(row, level), CombatRules.hero_base_defense(row, level)])
		var multi_ok := true
		for level in range(1, 51):
			if CombatRules.hero_base_attack(row, level) - CombatRules.hero_base_attack(row, level - 1) != 20:
				multi_ok = false
			if CombatRules.hero_base_defense(row, level) - CombatRules.hero_base_defense(row, level - 1) != 5:
				multi_ok = false
		check("hero %d continuous levels 1..50 each step is exactly +20 attack / +5 defense" % hero, multi_ok)
		check("hero %d negative level does not subtract stats" % hero,
			CombatRules.hero_base_attack(row, -3) == int(row[29]) and CombatRules.hero_base_defense(row, -3) == int(row[31]))
		var modified: Array = row.duplicate()
		modified[30] = 123
		modified[32] = 77
		check("hero %d replaces original growth columns instead of stacking them" % hero,
			CombatRules.hero_base_attack(modified, 2) == int(row[29]) + 40 and CombatRules.hero_base_defense(modified, 2) == int(row[31]) + 10)

	print("== per-hero HP growth: original per-level growth / 50, base HP unchanged ==")
	for hero in range(0, 4):
		var row: Array = lib.row(3, hero).values
		check("hero %d level 0 base HP unchanged at %d" % [hero, base_hp_table[hero]], CombatRules.hero_base_max_hp(row, 0) == base_hp_table[hero])
		check("hero %d level 1 HP is base + %d" % [hero, hp_per_level_table[hero]],
			CombatRules.hero_base_max_hp(row, 1) == base_hp_table[hero] + hp_per_level_table[hero],
			"hp=%d" % CombatRules.hero_base_max_hp(row, 1))
		check("hero %d level 2 HP is base + floor(growth*2/50)" % hero,
			CombatRules.hero_base_max_hp(row, 2) == base_hp_table[hero] + _idiv(hp_growth_table[hero] * 2, 50),
			"hp=%d" % CombatRules.hero_base_max_hp(row, 2))
		var hp_steps_ok := true
		for level in range(1, 101):
			var expected_delta := _idiv(hp_growth_table[hero] * level, 50) - _idiv(hp_growth_table[hero] * (level - 1), 50)
			if CombatRules.hero_base_max_hp(row, level) - CombatRules.hero_base_max_hp(row, level - 1) != expected_delta:
				hp_steps_ok = false
		check("hero %d levels 1..100 follow cumulative floor(growth*level/50) increments" % hero, hp_steps_ok)
		for level in [88, 89, 1000000]:
			check("hero %d level %d HP equals base + floor(growth*level/50)" % [hero, level],
				CombatRules.hero_base_max_hp(row, level) == base_hp_table[hero] + _idiv(hp_growth_table[hero] * level, 50),
				"hp=%d" % CombatRules.hero_base_max_hp(row, level))
		check("hero %d level 88 HP increment follows reduced /50 formula" % hero,
			CombatRules.hero_base_max_hp(row, 88) - CombatRules.hero_base_max_hp(row, 87) == _idiv(hp_growth_table[hero] * 88, 50) - _idiv(hp_growth_table[hero] * 87, 50))
	check("non-divisible growth rounds down after multiplying by level (355: level1=7, level2=14, level10=71)",
		CombatRules.hero_level_hp_growth(355, 1) == 7 and CombatRules.hero_level_hp_growth(355, 2) == 14 and CombatRules.hero_level_hp_growth(355, 10) == 71)
	check("divisor denominator boundary: growth 49->0, 50->1, 51->1 at level 1",
		CombatRules.hero_level_hp_growth(49, 1) == 0 and CombatRules.hero_level_hp_growth(50, 1) == 1 and CombatRules.hero_level_hp_growth(51, 1) == 1)
	check("270 growth cumulative floor: L1=5, L2=10, L3=16 (marginal 5,5,6)",
		CombatRules.hero_base_max_hp(lib.row(3, 2).values, 1) == 300 + 5 and CombatRules.hero_base_max_hp(lib.row(3, 2).values, 2) == 300 + 10 and CombatRules.hero_base_max_hp(lib.row(3, 2).values, 3) == 300 + 16)
	check("growth below divisor rounds to 0 and negative values are guarded",
		CombatRules.hero_level_hp_growth(5, 1) == 0 and CombatRules.hero_level_hp_growth(-350, 5) == 0 and CombatRules.hero_level_hp_growth(350, -1) == 0)

	print("== CombatRules.hero_stats matches new formula for all heroes ==")
	for hero in range(0, 4):
		var row: Array = lib.row(3, hero).values
		for level in [1, 2, 88, 89, 1000000]:
			var state := ProfileService.new_hero(lib, hero, "测试")
			state.erase("active_stage")
			state["level"] = level
			state["xp"] = 0
			var stats := CombatRules.hero_stats(lib, state)
			var def_pct: int = int(row[4]) + int(row[5]) * level
			var raw_hp: int = CombatRules.hero_base_max_hp(row, level)
			var expected_hp: int = CombatRules.health_limit(raw_hp, def_pct)
			check("hero %d level %d hero_stats attack/defense match +20/+5" % [hero, level],
				int(stats.attack) == int(row[29]) + 20 * level and int(stats.defense) == int(row[31]) + 5 * level,
				"atk=%d def=%d" % [int(stats.attack), int(stats.defense)])
			check("hero %d level %d hero_stats max_hp matches base + growth/50 then health_limit" % [hero, level],
				int(stats.max_hp) == expected_hp, "hp=%d expected=%d raw=%d" % [int(stats.max_hp), expected_hp, raw_hp])
			check("hero %d level %d defense_percent and max_resource formulas unchanged" % [hero, level],
				int(stats.defense_percent) == def_pct and int(stats.max_resource) == int(row[6]) + int(row[7]) * level)
			check("hero %d level %d hp snapshots max_hp" % [hero, level], int(stats.hp) == int(stats.max_hp))
			check("hero %d level %d LegacyHeroPower.base_value uses new formula" % [hero, level],
				absf(LegacyHeroPower.base_value(row, level) - _expected_base_power(row, level)) < 0.001,
				"actual=%s expected=%s" % [str(LegacyHeroPower.base_value(row, level)), str(_expected_base_power(row, level))])
			check("hero %d level %d LegacyHeroPower.value matches base_value on clean state" % [hero, level],
				LegacyHeroPower.value(lib, state) == int(LegacyHeroPower.base_value(row, level)))

	print("== equipment and soul bonuses stack once without duplicating hero level stats ==")
	var hero0_row: Array = lib.row(3, 0).values
	var item_id := 0
	for candidate in range(0, lib.tables[2].rows.size()):
		var link: Array = lib.row(2, candidate).values[30]
		if int(link[0]) != 13:
			item_id = candidate
			break
	var clean := ProfileService.new_hero(lib, 0, "测试")
	clean.erase("active_stage")
	clean["level"] = 10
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
	var combo_expected_hp: int = CombatRules.health_limit(CombatRules.hero_base_max_hp(hero0_row, 10) + 100 + soul_hp, combo_def_pct)
	check("level 10 combo attack equals hero base(10) + gear + soul exactly once",
		int(combo_stats.attack) == CombatRules.hero_base_attack(hero0_row, 10) + 7 + soul_atk and int(combo_stats.attack) > int(clean_stats.attack),
		"combo=%d clean=%d base=%d gear=7 soul=%d" % [int(combo_stats.attack), int(clean_stats.attack), CombatRules.hero_base_attack(hero0_row, 10), soul_atk])
	check("level 10 combo defense equals hero base(10) + gear + soul exactly once",
		int(combo_stats.defense) == CombatRules.hero_base_defense(hero0_row, 10) + 3 + soul_def and int(combo_stats.defense) > int(clean_stats.defense),
		"combo=%d clean=%d base=%d gear=3 soul=%d" % [int(combo_stats.defense), int(clean_stats.defense), CombatRules.hero_base_defense(hero0_row, 10), soul_def])
	check("level 10 combo raw HP equals reduced base HP + gear HP + soul HP, then health_limit",
		int(combo_stats.max_hp) == combo_expected_hp, "combo=%d expected=%d" % [int(combo_stats.max_hp), combo_expected_hp])
	var combo_next := combo.duplicate(true)
	combo_next["level"] = 11
	var combo_next_stats := CombatRules.hero_stats(lib, combo_next)
	check("with gear/soul equipped, level 10->11 still adds exactly +20 attack / +5 defense",
		int(combo_next_stats.attack) - int(combo_stats.attack) == 20 and int(combo_next_stats.defense) - int(combo_stats.defense) == 5)
	check("with gear/soul equipped, clean level 1->2 growth still +20 attack / +5 defense",
		int(CombatRules.hero_stats(lib, _state_at(lib, 0, 2)).attack) - int(CombatRules.hero_stats(lib, _state_at(lib, 0, 1)).attack) == 20 and
		int(CombatRules.hero_stats(lib, _state_at(lib, 0, 2)).defense) - int(CombatRules.hero_stats(lib, _state_at(lib, 0, 1)).defense) == 5)

	print("== enemy stats remain independent from hero growth ==")
	var enemy_values: Array = []
	for index in range(18):
		enemy_values.append(0)
	enemy_values[12] = 1234
	enemy_values[13] = 55
	enemy_values[14] = 22
	var enemy := CombatRules.enemy_stats(enemy_values)
	check("enemy_stats still reads raw enemy table HP/attack/defense",
		int(enemy.hp) == 1234 and int(enemy.max_hp) == 1234 and int(enemy.attack) == 55 and int(enemy.defense) == 22)

	print("HERO_LEVEL_STATS_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _state_at(lib: LegacyLibrary, hero: int, level: int) -> Dictionary:
	var state := ProfileService.new_hero(lib, hero, "测试")
	state.erase("active_stage")
	state["level"] = level
	return state
