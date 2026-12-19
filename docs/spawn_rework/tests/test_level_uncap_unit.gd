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

func original_threshold(lib: LegacyLibrary, hero: int, level: int) -> int:
	var values: Array = lib.row(3, hero).values
	var total = int(values[22])
	for column in range(23, 27):
		total = total * level + int(values[column])
	return total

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

	print("== uncapped level constants and curve ==")
	check("original max level boundary remains 88", Progression.ORIGINAL_MAX_LEVEL == 88)
	check("safe max level is large and not capped at 88", Progression.MAX_LEVEL >= 1000000, str(Progression.MAX_LEVEL))
	check("safe xp cap matches save validator safe max", Progression.SAFE_XP_CAP == 9007199254740990)
	var step := Progression.flat_step(lib, hero)
	check("flat step equals original 87->88 per-level xp 1030875", step == 1030875, str(step))
	check("original threshold 87 is 30540945", original_threshold(lib, hero, 87) == 30540945 and Progression.threshold(lib, hero, 87) == 30540945)
	check("original threshold 88 formula (31595550) is no longer used for 88->89", original_threshold(lib, hero, 88) == 31595550 and Progression.threshold(lib, hero, 88) == 31571820, "threshold88=%d" % Progression.threshold(lib, hero, 88))
	var curve_ok := true
	for test_hero in range(0, 3):
		for level in range(1, 88):
			if Progression.threshold(lib, test_hero, level) != original_threshold(lib, test_hero, level):
				curve_ok = false
				print("curve mismatch hero=", test_hero, " level=", level)
	check("1..87 threshold curve unchanged for all heroes (86 upgrades incl 87->88 target)", curve_ok)
	check("all heroes flat step fixed at 87->88 value", Progression.flat_step(lib, 0) == step and Progression.flat_step(lib, 1) == step and Progression.flat_step(lib, 2) == step)
	for level in range(88, 121):
		var delta: int = Progression.threshold(lib, hero, level) - Progression.threshold(lib, hero, level - 1)
		if delta != step:
			curve_ok = false
	check("88..120 every next-level threshold increments by fixed step", curve_ok)

	print("== 87->88 boundary unchanged ==")
	var s87 = base_state.duplicate(true)
	s87["level"] = 87
	s87["xp"] = Progression.threshold(lib, hero, 87) - 1
	s87["skill_points"] = 0
	var gained = Progression.settle(lib, s87)
	check("level 87 with threshold-1 xp stays 87", gained == 0 and int(s87.level) == 87 and int(s87.skill_points) == 0)
	var bar87 = Progression.bar(lib, s87)
	check("level 87 bar just below full is capacity-1/1030875", bar87.x == step - 1 and bar87.y == step, str(bar87))
	s87["xp"] = Progression.threshold(lib, hero, 87)
	gained = Progression.settle(lib, s87)
	check("level 87 with exact threshold xp levels to 88", gained == 1 and int(s87.level) == 88 and int(s87.skill_points) == 1)
	check("87->88 settle keeps cumulative xp", int(s87.xp) == Progression.threshold(lib, hero, 87))
	bar87 = Progression.bar(lib, s87)
	check("newly reached 88 bar starts 0/1030875", bar87.x == 0 and bar87.y == step, str(bar87))

	print("== 88->89 boundary and fixed tail ==")
	var s88 = base_state.duplicate(true)
	s88["level"] = 88
	s88["xp"] = Progression.threshold(lib, hero, 88) - 1
	s88["skill_points"] = 0
	gained = Progression.settle(lib, s88)
	check("level 88 with threshold(88)-1 xp stays 88", gained == 0 and int(s88.level) == 88 and int(s88.skill_points) == 0)
	var bar88 = Progression.bar(lib, s88)
	check("level 88 bar just below full is capacity-1/1030875", bar88.x == step - 1 and bar88.y == step, str(bar88))
	s88["xp"] = Progression.threshold(lib, hero, 88)
	gained = Progression.settle(lib, s88)
	check("level 88 with exact threshold(88) xp levels to 89", gained == 1 and int(s88.level) == 89 and int(s88.skill_points) == 1)
	check("88->89 settle keeps cumulative xp", int(s88.xp) == Progression.threshold(lib, hero, 88))
	var bar89 = Progression.bar(lib, s88)
	check("newly reached 89 bar starts 0/1030875", bar89.x == 0 and bar89.y == step, str(bar89))
	var s89 = base_state.duplicate(true)
	s89["level"] = 89
	s89["xp"] = Progression.threshold(lib, hero, 89) - 1
	s89["skill_points"] = 0
	gained = Progression.settle(lib, s89)
	check("level 89 with threshold(89)-1 xp stays 89", gained == 0 and int(s89.level) == 89)
	var bar89_near = Progression.bar(lib, s89)
	check("level 89 bar near full uses 1,030,875 capacity", bar89_near.x == step - 1 and bar89_near.y == step, str(bar89_near))
	s89["xp"] = Progression.threshold(lib, hero, 89)
	gained = Progression.settle(lib, s89)
	check("level 89 with exact threshold(89) xp levels to 90", gained == 1 and int(s89.level) == 90 and int(s89.skill_points) == 1)
	var bar90 = Progression.bar(lib, s89)
	check("newly reached 90 bar starts 0/1030875", bar90.x == 0 and bar90.y == step, str(bar90))

	print("== multi-level tail settlement ==")
	var multi = base_state.duplicate(true)
	multi["level"] = 88
	multi["xp"] = Progression.threshold(lib, hero, 87) + step * 5
	multi["skill_points"] = 2
	gained = Progression.settle(lib, multi)
	check("level 88 + 5 fixed steps jumps to level 93 in one settle", gained == 5 and int(multi.level) == 93 and int(multi.skill_points) == 7, "level=%d skill=%d" % [int(multi.level), int(multi.skill_points)])
	check("multi-level settle preserves cumulative xp", int(multi.xp) == Progression.threshold(lib, hero, 87) + step * 5)
	var multi_bar = Progression.bar(lib, multi)
	check("level 93 bar starts 0/1030875", multi_bar.x == 0 and multi_bar.y == step, str(multi_bar))
	multi["xp"] = int(multi.xp) + step * 2
	gained = Progression.settle(lib, multi)
	check("level 93 with two more fixed steps jumps to 95", gained == 2 and int(multi.level) == 95)
	var multi_bar2 = Progression.bar(lib, multi)
	check("level 95 bar starts 0/1030875", multi_bar2.x == 0 and multi_bar2.y == step, str(multi_bar2))
	multi["xp"] = int(multi.xp) + step - 1
	gained = Progression.settle(lib, multi)
	var multi_bar3 = Progression.bar(lib, multi)
	check("level 95 near next fixed boundary stays 95 at capacity-1", gained == 0 and int(multi.level) == 95 and multi_bar3.x == step - 1 and multi_bar3.y == step, str(multi_bar3))

	print("== old level 88 save compatibility and roundtrip ==")
	var old88 = base_state.duplicate(true)
	old88["level"] = 88
	old88["xp"] = Progression.threshold(lib, hero, 87)
	old88["skill_points"] = 0
	check("old level 88 save passes SaveValidator", validator.validate(old88) == "", validator.validate(old88))
	var old88_before = old88.duplicate(true)
	gained = Progression.settle(lib, old88)
	check("old level 88 settle does not drop level/xp or lose progress", gained == 0 and int(old88.level) == 88 and int(old88.xp) == int(old88_before.xp))
	var old_bar = Progression.bar(lib, old88)
	check("old level 88 bar displays 0/1030875 instead of forced full", old_bar.x == 0 and old_bar.y == step, str(old_bar))
	var old88_progress = base_state.duplicate(true)
	old88_progress["level"] = 88
	old88_progress["xp"] = Progression.threshold(lib, hero, 87) + 500000
	check("old level 88 save with banked xp validates", validator.validate(old88_progress) == "")
	var progress_bar = Progression.bar(lib, old88_progress)
	check("old level 88 banked xp shows real progress", progress_bar.x == 500000 and progress_bar.y == step, str(progress_bar))
	var posted = JSON.parse_string(JSON.stringify(old88_progress))
	check("old level 88 save JSON roundtrip validates and keeps level/xp", posted is Dictionary and validator.validate(posted) == "" and int(posted.level) == 88 and int(posted.xp) == int(old88_progress.xp), validator.validate(posted) if posted is Dictionary else "not dict")
	var store_dir := "user://level_uncap_test_%d" % Time.get_ticks_usec()
	var saves := SaveStore.new(store_dir)
	var committed := saves.open(true) and saves.commit(old88_progress)
	var reloaded := SaveStore.new(store_dir)
	var reopened := reloaded.open(false)
	check("old level 88 save SaveStore roundtrip keeps level/xp", committed and reopened and int(reloaded.state.level) == 88 and int(reloaded.state.xp) == int(old88_progress.xp) and validator.validate(reloaded.state) == "", reloaded.last_error)
	_cleanup_dir(store_dir)

	print("== level 89 save, attribute growth and validator bounds ==")
	var state89 = base_state.duplicate(true)
	state89["level"] = 89
	state89["xp"] = Progression.threshold(lib, hero, 88)
	check("level 89 save passes SaveValidator", validator.validate(state89) == "", validator.validate(state89))
	var stats88 = CombatRules.hero_stats(lib, old88)
	var stats89 = CombatRules.hero_stats(lib, state89)
	var v: Array = lib.row(3, hero).values
	var expected_hp89 := CombatRules.health_limit(CombatRules.hero_base_max_hp(v, 89), int(v[4]) + int(v[5]) * 89)
	check("level 89 max_hp matches reduced HP growth formula (per-level /50)", int(stats89.max_hp) == expected_hp89 and int(stats89.max_hp) > int(stats88.max_hp), "hp88=%d hp89=%d expected=%d" % [int(stats88.max_hp), int(stats89.max_hp), expected_hp89])
	check("level 89 defense_percent grows by table per-level", int(stats89.defense_percent) - int(stats88.defense_percent) == int(v[5]), "defpct88=%d defpct89=%d" % [int(stats88.defense_percent), int(stats89.defense_percent)])
	check("level 89 max_resource grows by table per-level", int(stats89.max_resource) - int(stats88.max_resource) == int(v[7]))
	check("level 89 hero power exceeds level 88", LegacyHeroPower.value(lib, state89) > LegacyHeroPower.value(lib, old88))
	check("level 89 xp bar starts 0/1030875", Progression.bar(lib, state89).x == 0 and Progression.bar(lib, state89).y == step)

	print("== huge xp / max level boundary and xp overflow guard ==")
	var huge = base_state.duplicate(true)
	huge["level"] = 88
	huge["xp"] = Progression.SAFE_XP_CAP
	huge["skill_points"] = 0
	gained = Progression.settle(lib, huge)
	check("safe-cap xp settles directly to safe max level without truncating at 88", int(huge.level) == Progression.MAX_LEVEL and gained == Progression.MAX_LEVEL - 88, "level=%d gained=%d" % [int(huge.level), gained])
	check("max-level settle preserves xp and awards skill points", int(huge.xp) == Progression.SAFE_XP_CAP and int(huge.skill_points) == Progression.MAX_LEVEL - 88)
	check("max-level save still validates at safe boundary", validator.validate(huge) == "", validator.validate(huge))
	var top_bar = Progression.bar(lib, huge)
	check("max-level bar capacity stays fixed 1030875 and fits safely", top_bar.y == step and top_bar.x == step, str(top_bar))
	var capped_again = huge.duplicate(true)
	gained = Progression.settle(lib, capped_again)
	check("settle at safe max level is stable", gained == 0 and int(capped_again.level) == Progression.MAX_LEVEL)
	var over = huge.duplicate(true)
	over["level"] = Progression.MAX_LEVEL + 1
	check("save validator rejects level above safe max", validator.validate(over) != "")
	var threshold_top = Progression.threshold(lib, hero, Progression.MAX_LEVEL)
	var threshold_over = Progression.threshold(lib, hero, Progression.MAX_LEVEL + 1000)
	check("threshold clamps at safe max and stays positive/int64-safe", threshold_top > 0 and threshold_top == threshold_over, "top=%d" % threshold_top)
	var xp_state = base_state.duplicate(true)
	xp_state["xp"] = Progression.SAFE_XP_CAP - 5
	var added = Progression.add_xp(xp_state, 10)
	check("add_xp caps at safe cap without overflow", added == Progression.SAFE_XP_CAP and int(xp_state.xp) == Progression.SAFE_XP_CAP)
	check("add_xp at safe cap stays stable", Progression.add_xp(xp_state, 999) == Progression.SAFE_XP_CAP and int(xp_state.xp) == Progression.SAFE_XP_CAP)
	check("add_xp ignores negative amount", Progression.add_xp(xp_state, -100) == Progression.SAFE_XP_CAP and int(xp_state.xp) == Progression.SAFE_XP_CAP)
	var normal_xp = base_state.duplicate(true)
	normal_xp["xp"] = 123
	check("add_xp normal addition unchanged", Progression.add_xp(normal_xp, 456) == 579 and int(normal_xp.xp) == 579)

	print("LEVEL_UNCAPPED_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)