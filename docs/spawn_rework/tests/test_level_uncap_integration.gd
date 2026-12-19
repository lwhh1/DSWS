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

func _contains_label(node: Node, text: String) -> bool:
	if node is Label and node.text == text:
		return true
	for child in node.get_children():
		if _contains_label(child, text):
			return true
	return false

func _cleanup_dir(path: String) -> void:
	var remove_dir := DirAccess.open(path)
	if remove_dir != null:
		for file_name in remove_dir.get_files():
			remove_dir.remove(file_name)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var validator = SaveValidator.new(lib)
	var base_state = ProfileService.new_hero(lib, 2, "测试")
	base_state.erase("active_stage")
	var hero = int(base_state.hero)
	var step := Progression.flat_step(lib, hero)
	var threshold87 := Progression.threshold(lib, hero, 87)
	var threshold88 := Progression.threshold(lib, hero, 88)
	check("integration uses fixed step 1030875", step == 1030875 and threshold88 == threshold87 + step, "step=%d t88=%d" % [step, threshold88])

	print("== HUD level/xp display beyond 88 ==")
	var hud := LegacyHUD.new()
	hud.configure(lib)
	get_root().add_child(hud)
	var state88 = base_state.duplicate(true)
	state88["level"] = 88
	state88["xp"] = threshold87
	state88["skill_points"] = 0
	hud.rebuild(true, state88)
	hud.refresh(state88, CombatRules.hero_stats(lib, state88), true)
	check("HUD old level 88 shows level 88", hud.level_label != null and hud.level_label.text == "88", hud.level_label.text if hud.level_label != null else "null")
	check("HUD old level 88 no longer shows 已满级", not _contains_label(hud, "经验值   已满级"))
	check("HUD old level 88 xp label shows 0/1030875", hud.xp_label != null and hud.xp_label.text == "经验值   0/1030875", hud.xp_label.text if hud.xp_label != null else "null")
	check("HUD old level 88 xp bar is 0 percent", hud.xp_bar != null and is_equal_approx(hud.xp_bar.value, 0.0), str(hud.xp_bar.value) if hud.xp_bar != null else "null")
	var partial88 = state88.duplicate(true)
	partial88["xp"] = threshold87 + 500000
	hud.refresh(partial88, CombatRules.hero_stats(lib, partial88), true)
	check("HUD level 88 partial progress label uses real progress", hud.xp_label != null and hud.xp_label.text == "经验值   500000/1030875", hud.xp_label.text if hud.xp_label != null else "null")
	var expected_percent := 500000.0 / float(step) * 100.0
	check("HUD level 88 xp bar reflects partial progress", hud.xp_bar != null and absf(hud.xp_bar.value - expected_percent) <= 1.0, "bar=%s expected=%s" % [str(hud.xp_bar.value), str(expected_percent)])
	var state89 = base_state.duplicate(true)
	state89["level"] = 89
	state89["xp"] = threshold88
	state89["skill_points"] = 1
	hud.refresh(state89, CombatRules.hero_stats(lib, state89), true)
	check("HUD level 89 shows level 89", hud.level_label != null and hud.level_label.text == "89", hud.level_label.text if hud.level_label != null else "null")
	check("HUD level 89 xp label shows 0/1030875", hud.xp_label != null and hud.xp_label.text == "经验值   0/1030875", hud.xp_label.text if hud.xp_label != null else "null")
	check("HUD level 89 xp bar is 0 percent", hud.xp_bar != null and is_equal_approx(hud.xp_bar.value, 0.0), str(hud.xp_bar.value) if hud.xp_bar != null else "null")
	check("HUD level 89 has no 已满级 label", not _contains_label(hud, "经验值   已满级"))

	print("== level 89 combat stats continue growing ==")
	var stats88 = CombatRules.hero_stats(lib, state88)
	var stats89 = CombatRules.hero_stats(lib, state89)
	var row: Array = lib.row(3, hero).values
	var expected_hp89 := CombatRules.health_limit(CombatRules.hero_base_max_hp(row, 89), int(row[4]) + int(row[5]) * 89)
	check("level 89 stats max_hp matches reduced HP growth formula (per-level /10)", int(stats89.max_hp) == expected_hp89 and int(stats89.max_hp) > int(stats88.max_hp), "hp88=%d hp89=%d expected=%d" % [int(stats88.max_hp), int(stats89.max_hp), expected_hp89])
	check("level 89 stats defense_percent grows by table per-level", int(stats89.defense_percent) - int(stats88.defense_percent) == int(row[5]))
	check("level 89 stats max_resource grows by table per-level", int(stats89.max_resource) - int(stats88.max_resource) == int(row[7]))
	check("level 89 combat stats report level 89", int(stats89.level) == 89 and int(LegacyHeroPower.value(lib, state89)) > int(LegacyHeroPower.value(lib, state88)))

	print("== 88 save -> coin gift xp -> 89 save roundtrip ==")
	var tmp_dir := "user://level_uncap_int_%d" % Time.get_ticks_usec()
	var saves := SaveStore.new(tmp_dir)
	var opened := saves.open(true)
	var initial = base_state.duplicate(true)
	initial["level"] = 88
	initial["xp"] = threshold88 - 10000
	initial["skill_points"] = 0
	initial["ingots"] = 1000
	initial["coins"] = 0
	initial.erase("active_stage")
	var initial_committed := saves.commit(initial)
	check("level 88 initial save commits through validator", opened and initial_committed and int(saves.state.level) == 88, saves.last_error)
	var purchases := PurchaseService.new(lib, saves)
	var result = purchases.buy(PurchaseService.COIN_GIFT, "level-uncap-88-to-89", 12345, Callable(), 1)
	check("coin gift purchase succeeds at level 88", bool(result.get("ok", false)), str(result))
	check("coin gift 34000 xp levels 88 -> 89", int(result.get("levels_gained", 0)) == 1 and int(saves.state.level) == 89 and int(saves.state.skill_points) == 1, "level=%d levels=%s" % [int(saves.state.level), str(result.get("levels_gained", "?"))])
	check("post level-up cumulative xp preserved exactly", int(saves.state.xp) == threshold88 + 24000, "xp=%d expected=%d" % [int(saves.state.xp), threshold88 + 24000])
	check("level 89 save after purchase passes validator", validator.validate(saves.state) == "", validator.validate(saves.state))
	hud.refresh(saves.state, CombatRules.hero_stats(lib, saves.state), true)
	check("HUD after purchase shows level 89", hud.level_label != null and hud.level_label.text == "89", hud.level_label.text if hud.level_label != null else "null")
	check("HUD after purchase shows xp progress 24000/1030875", hud.xp_label != null and hud.xp_label.text == "经验值   24000/1030875", hud.xp_label.text if hud.xp_label != null else "null")
	var reloaded := SaveStore.new(tmp_dir)
	var reopened := reloaded.open(false)
	check("level 89 save reloads from disk and validates", reopened and int(reloaded.state.level) == 89 and int(reloaded.state.xp) == threshold88 + 24000 and validator.validate(reloaded.state) == "", reloaded.last_error)

	print("== old level 88 save reload + HUD ==")
	var old_dir := "user://level_uncap_old88_%d" % Time.get_ticks_usec()
	var old_saves := SaveStore.new(old_dir)
	var old_open := old_saves.open(true)
	var old_state = base_state.duplicate(true)
	old_state["level"] = 88
	old_state["xp"] = threshold87 + 12345
	old_state["skill_points"] = 0
	old_state.erase("active_stage")
	var old_committed := old_saves.commit(old_state)
	var old_reloaded := SaveStore.new(old_dir)
	var old_reopened := old_reloaded.open(false)
	check("old level 88 save with banked xp reloads", old_open and old_committed and old_reopened and int(old_reloaded.state.level) == 88 and int(old_reloaded.state.xp) == threshold87 + 12345 and validator.validate(old_reloaded.state) == "", old_reloaded.last_error)
	hud.refresh(old_reloaded.state, CombatRules.hero_stats(lib, old_reloaded.state), true)
	check("reloaded old level 88 HUD shows progress 12345/1030875", hud.level_label.text == "88" and hud.xp_label != null and hud.xp_label.text == "经验值   12345/1030875", hud.xp_label.text if hud.xp_label != null else "null")

	for node in [hud]:
		if is_instance_valid(node): node.queue_free()
	for path in [tmp_dir, old_dir]:
		_cleanup_dir(path)
	print("LEVEL_UNCAPPED_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)