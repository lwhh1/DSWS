extends SceneTree

var failed := 0
var passed := 0
var dirs: Array = []

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _cleanup_dir(path: String) -> void:
	var remove_dir := DirAccess.open(path)
	if remove_dir != null:
		for file_name in remove_dir.get_files():
			remove_dir.remove(file_name)

func _idiv(a: int, b: int) -> int:
	@warning_ignore("integer_division")
	return a / b

func _contains_label(node: Node, text: String) -> bool:
	if node is Label and node.text == text:
		return true
	for child in node.get_children():
		if _contains_label(child, text):
			return true
	return false

func _temp_dir(label: String) -> String:
	var dir := "user://hero_stats_%s_%d" % [label, Time.get_ticks_usec()]
	dirs.append(dir)
	return dir

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var validator := SaveValidator.new(lib)
	var base_state := ProfileService.new_hero(lib, 2, "测试")
	base_state.erase("active_stage")
	var row: Array = lib.row(3, 2).values
	var step87 := Progression.threshold(lib, 2, 87)
	var step88 := Progression.threshold(lib, 2, 88)

	print("== HUD refresh uses new hero_stats for level 2 ==")
	var state2 := base_state.duplicate(true)
	state2["level"] = 2
	state2["xp"] = Progression.threshold(lib, 2, 1)
	var stats2 := CombatRules.hero_stats(lib, state2)
	check("level 2 attack is 20 and defense is 10", int(stats2.attack) == 20 and int(stats2.defense) == 10, "atk=%d def=%d" % [int(stats2.attack), int(stats2.defense)])
	var expected_raw2 := int(row[2]) + _idiv(int(row[3]) * 2, 10)
	var expected_hp2 := CombatRules.health_limit(expected_raw2, int(row[4]) + int(row[5]) * 2)
	check("level 2 max_hp uses base 300 + reduced growth 54 = 354 raw then health_limit", int(stats2.max_hp) == expected_hp2 and expected_raw2 == 354, "hp=%d expected=%d raw=%d" % [int(stats2.max_hp), expected_hp2, expected_raw2])
	var hud := LegacyHUD.new()
	hud.configure(lib)
	get_root().add_child(hud)
	hud.rebuild(true, state2)
	hud.refresh(state2, stats2, true)
	check("HUD refresh accepts new stats and shows level 2", hud.level_label != null and hud.level_label.text == "2" and hud.xp_bar != null)
	check("HUD town power label matches new LegacyHeroPower value", hud.power_label != null and hud.power_label.text == str(LegacyHeroPower.value(lib, state2)), hud.power_label.text if hud.power_label != null else "null")
	check("HUD level 2 has no full-level label", not _contains_label(hud, "经验值   已满级"))
	hud.queue_free()

	print("== property panel (LegacyInventory) shows same hero_stats values ==")
	var inv_dir := _temp_dir("panel")
	var inv_saves := SaveStore.new(inv_dir)
	var inv_opened := inv_saves.open(true)
	var inv_committed := inv_saves.commit(state2)
	var eq_service := EquipmentService.new(lib, inv_saves)
	var inv := LegacyInventory.new()
	get_root().add_child(inv)
	inv.open(lib, inv_saves.state, eq_service)
	var panel_stats := CombatRules.hero_stats(lib, inv_saves.state)
	var expected_label := "等级 2   生命 %d\n攻击 %d   防御 %d" % [int(panel_stats.max_hp), int(panel_stats.attack), int(panel_stats.defense)]
	check("inventory panel setup succeeds", inv_opened and inv_committed and inv.stats_label != null, inv_saves.last_error)
	check("inventory stats label matches hero_stats (level 2: 20 atk / 10 def / reduced HP)", inv.stats_label != null and inv.stats_label.text.begins_with(expected_label), inv.stats_label.text if inv.stats_label != null else "null")
	var combo_state := inv_saves.state.duplicate(true)
	var item_id := 0
	for candidate in range(0, lib.tables[2].rows.size()):
		var link: Array = lib.row(2, candidate).values[30]
		if int(link[0]) != 13:
			item_id = candidate
			break
	combo_state["equipment"] = [{"uid": 9001, "id": item_id, "quantity": 1, "stats": {"attack": 7, "defense": 3, "max_hp": 100}, "gems": [], "rare_attributes": []}]
	combo_state["equipped"] = {"0": 9001}
	combo_state["souls"] = {"0": 50}
	combo_state["active_soul"] = 0
	var combo_stats := CombatRules.hero_stats(lib, combo_state)
	inv.refresh(combo_state)
	var combo_expected_label := "等级 2   生命 %d\n攻击 %d   防御 %d" % [int(combo_stats.max_hp), int(combo_stats.attack), int(combo_stats.defense)]
	check("inventory stats label includes gear/soul bonuses on top of hero_stats once", inv.stats_label.text.begins_with(combo_expected_label), inv.stats_label.text)

	print("== combat arena loads stats snapshot from hero_stats and restores consistently ==")
	var state3 := base_state.duplicate(true)
	state3["level"] = 3
	state3["active_stage"] = {"id": 13, "quest_id": 0}
	var stats3 := CombatRules.hero_stats(lib, state3)
	var arena := CombatArena.new()
	get_root().add_child(arena)
	arena.load_room(lib, 4, state3)
	check("arena hero attack/defense/max_hp equal hero_stats(level 3)",
		int(arena.hero.stats.attack) == int(stats3.attack) and int(arena.hero.stats.defense) == int(stats3.defense) and int(arena.hero.stats.max_hp) == int(stats3.max_hp),
		"arena atk=%d def=%d hp=%d expected atk=%d def=%d hp=%d" % [int(arena.hero.stats.attack), int(arena.hero.stats.defense), int(arena.hero.stats.max_hp), int(stats3.attack), int(stats3.defense), int(stats3.max_hp)])
	check("arena level 3 attack/defense = +30/+15 from level growth", int(arena.hero.stats.attack) == 30 and int(arena.hero.stats.defense) == 15)
	var snap := arena.snapshot()
	for record in snap.get("fighters", []):
		if int(record.get("id", -1)) == int(arena.hero.editor_id):
			record["hp"] = int(stats3.max_hp) + 99999
			record["resource"] = int(stats3.max_resource) + 99999
	var arena2 := CombatArena.new()
	get_root().add_child(arena2)
	arena2.load_room(lib, 4, state3)
	arena2.restore(snap)
	check("restored arena hero keeps same new-formula attack/defense/max_hp",
		int(arena2.hero.stats.attack) == int(stats3.attack) and int(arena2.hero.stats.defense) == int(stats3.defense) and int(arena2.hero.stats.max_hp) == int(stats3.max_hp))
	check("restored arena clamps snapshot hp/resource to new reduced max_hp/max_resource",
		int(arena2.hero.stats.hp) == int(stats3.max_hp) and int(arena2.hero.stats.resource) == int(stats3.max_resource),
		"hp=%d max=%d res=%d maxres=%d" % [int(arena2.hero.stats.hp), int(arena2.hero.stats.max_hp), int(arena2.hero.stats.resource), int(arena2.hero.stats.max_resource)])
	arena.queue_free()
	arena2.queue_free()

	print("== old 88 save reloads and recomputes new stats without migration ==")
	var state88 := base_state.duplicate(true)
	state88["level"] = 88
	state88["xp"] = step87
	state88["skill_points"] = 0
	check("old level 88 state validates under unchanged schema", validator.validate(state88) == "", validator.validate(state88))
	check("save state stores level/xp only, not cached attack/defense/max_hp",
		not state88.has("attack") and not state88.has("defense") and not state88.has("max_hp"))
	var save_dir := _temp_dir("old88")
	var saves := SaveStore.new(save_dir)
	var opened := saves.open(true)
	var committed := saves.commit(state88)
	var reloaded := SaveStore.new(save_dir)
	var reopened := reloaded.open(false)
	check("old level 88 save commits and reloads", opened and committed and reopened and int(reloaded.state.level) == 88 and validator.validate(reloaded.state) == "", reloaded.last_error)
	var stats88 := CombatRules.hero_stats(lib, reloaded.state)
	var expected_raw88 := int(row[2]) + _idiv(int(row[3]) * 88, 10)
	var expected_defpct88 := int(row[4]) + int(row[5]) * 88
	var expected_hp88 := CombatRules.health_limit(expected_raw88, expected_defpct88)
	check("reloaded level 88 stats use new +10/+5 growth (attack 880 / defense 440)", int(stats88.attack) == 880 and int(stats88.defense) == 440, "atk=%d def=%d" % [int(stats88.attack), int(stats88.defense)])
	check("reloaded level 88 max_hp uses base 300 + reduced growth 2376 raw then health_limit (unchanged defense_percent)",
		int(stats88.max_hp) == expected_hp88 and expected_raw88 == 2676 and int(stats88.defense_percent) == expected_defpct88,
		"hp=%d expected=%d raw=%d defpct=%d" % [int(stats88.max_hp), expected_hp88, expected_raw88, int(stats88.defense_percent)])
	check("reloaded level 88 health limit factor still uses unchanged defense_percent", expected_defpct88 == 2640)
	var old88_banked := state88.duplicate(true)
	old88_banked["xp"] = step87 + 500000
	saves.commit(old88_banked)
	reloaded.open(false)
	var banked_stats := CombatRules.hero_stats(lib, reloaded.state)
	check("old 88 partial/banked xp reload keeps level 88 and recomputes same new stats",
		int(reloaded.state.xp) == step87 + 500000 and validator.validate(reloaded.state) == "" and int(banked_stats.attack) == int(stats88.attack) and int(banked_stats.defense) == int(stats88.defense) and int(banked_stats.max_hp) == int(stats88.max_hp))

	print("== level 89 boundary / high level / power consistency ==")
	var state89 := base_state.duplicate(true)
	state89["level"] = 89
	state89["xp"] = step88
	state89["skill_points"] = 0
	check("level 89 state validates with unchanged schema", validator.validate(state89) == "", validator.validate(state89))
	var stats89 := CombatRules.hero_stats(lib, state89)
	var expected_raw89 := int(row[2]) + _idiv(int(row[3]) * 89, 10)
	var expected_hp89 := CombatRules.health_limit(expected_raw89, int(row[4]) + int(row[5]) * 89)
	check("level 89 attack/defense are 890/445", int(stats89.attack) == 890 and int(stats89.defense) == 445, "atk=%d def=%d" % [int(stats89.attack), int(stats89.defense)])
	check("level 89 max_hp uses reduced growth (300 + 2403 raw)", int(stats89.max_hp) == expected_hp89 and expected_raw89 == 2703, "hp=%d expected=%d raw=%d" % [int(stats89.max_hp), expected_hp89, expected_raw89])
	check("level 89 LegacyHeroPower exceeds level 88", LegacyHeroPower.value(lib, state89) > LegacyHeroPower.value(lib, reloaded.state))
	var state_million := base_state.duplicate(true)
	state_million["level"] = 1000000
	var stats_million := CombatRules.hero_stats(lib, state_million)
	check("level 1,000,000 stays linear with +10/+5 and reduced HP growth",
		int(stats_million.attack) == 10000000 and int(stats_million.defense) == 5000000 and int(stats_million.max_hp) == CombatRules.health_limit(int(row[2]) + _idiv(int(row[3]) * 1000000, 10), int(row[4]) + int(row[5]) * 1000000))
	inv.refresh(reloaded.state)
	var reloaded_label := "等级 88   生命 %d\n攻击 %d   防御 %d" % [int(stats88.max_hp), int(stats88.attack), int(stats88.defense)]
	check("property panel after old 88 save reload matches recomputed hero_stats", inv.stats_label.text.begins_with(reloaded_label), inv.stats_label.text)
	check("old 88 save roundtrip level/xp preserved", int(reloaded.state.level) == 88 and int(reloaded.state.xp) == step87 + 500000)

	inv.queue_free()
	for dir in dirs:
		_cleanup_dir(dir)
	print("HERO_LEVEL_STATS_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
