extends SceneTree

# 正常分支（feature/original-spawn-system）斗魂维持时长 ×3 单元测试。
# 口径：整段原值（基础 row[5] + 星级追加 effects.duration，tick，40 tick = 1 秒）整体 ×3。
# 低难度分支不走本文件；这里只校验正常分支规则与存档校验上界。

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()

	print("== SoulDurationRules constant ==")
	check("normal duration multiplier default is 3", SoulDurationRules.NORMAL_DURATION_MULTIPLIER == 3, str(SoulDurationRules.NORMAL_DURATION_MULTIPLIER))

	print("== normal_duration x3 math ==")
	check("base 1400 ticks x3 = 4200", SoulDurationRules.normal_duration(1400) == 4200, str(SoulDurationRules.normal_duration(1400)))
	check("star bonus total 2600 ticks x3 = 7800", SoulDurationRules.normal_duration(2600) == 7800)
	check("star bonus total 3200 ticks x3 = 9600", SoulDurationRules.normal_duration(3200) == 9600)
	check("star bonus total 4400 ticks x3 = 13200", SoulDurationRules.normal_duration(4400) == 13200)
	check("zero base = 0", SoulDurationRules.normal_duration(0) == 0)
	check("negative base = 0", SoulDurationRules.normal_duration(-5) == 0)
	check("non-positive multiplier falls back to x1", SoulDurationRules.normal_duration(1400, 0) == 1400 and SoulDurationRules.normal_duration(1400, -3) == 1400)
	check("explicit multiplier 1 restores original 1400", SoulDurationRules.normal_duration(1400, 1) == 1400)
	check("large base clamps to safe cap", SoulDurationRules.normal_duration(1000000000) == SoulDurationRules.DOUHUN_DURATION_SAFE_CAP and SoulDurationRules.normal_duration(9007199254740990) == SoulDurationRules.DOUHUN_DURATION_SAFE_CAP)

	print("== real soul table rows ==")
	var all_base_1400: bool = lib.tables[11].rows.size() == 11
	for soul_row in lib.tables[11].rows:
		if int(soul_row.values[5]) != 1400:
			all_base_1400 = false
	check("all 11 soul rows base duration 1400 ticks (35s)", all_base_1400, "rows=%d" % lib.tables[11].rows.size())
	var effects0 = SoulService.evolution_effects(lib.row(11, 0).values, 0)
	check("soul row0 star0 effects duration 0 -> total 1400 x3 = 4200", int(effects0.duration) == 0 and SoulDurationRules.normal_duration(int(lib.row(11, 0).values[5]) + int(effects0.duration)) == 4200)
	var effects3 = SoulService.evolution_effects(lib.row(11, 4).values, 3)
	check("soul row4 star3 bonus 1200 -> total 2600 x3 = 7800", int(effects3.duration) == 1200 and SoulDurationRules.normal_duration(int(lib.row(11, 4).values[5]) + int(effects3.duration)) == 7800)

	print("== SaveValidator upper bound follows x3 duration ==")
	var soul_state := ProfileService.new_hero(lib, 2, "测试")
	soul_state["active_soul"] = 0
	soul_state["souls"] = {"0": 1}
	soul_state["soul_stars"] = {"0": 0}
	var checkpoint = {"fragment": 0, "phase": CombatSoul.Phase.ACTIVE, "charge": 0, "remaining": 4200, "health": 100, "max_health": 100, "skill": -1, "cooldowns": {}, "spirit": [0, 0, 1, 0, 0, 0, false, false], "follow": [false, 0]}
	var validator := SaveValidator.new(lib)
	check("validator accepts ACTIVE remaining 4200 (=1400 x3)", validator._combat_soul(checkpoint, soul_state), str(checkpoint))
	var too_big = checkpoint.duplicate(true)
	too_big["remaining"] = 4201
	check("validator rejects remaining above x3 duration 4200", not validator._combat_soul(too_big, soul_state))
	var old_baseline = checkpoint.duplicate(true)
	old_baseline["remaining"] = 1400
	check("validator still accepts an old-baseline remaining 1400 (<= 4200 bound)", validator._combat_soul(old_baseline, soul_state))
	var non_active = checkpoint.duplicate(true)
	non_active["phase"] = CombatSoul.Phase.CHARGING
	non_active["health"] = 0
	check("validator rejects non-ACTIVE checkpoint with nonzero remaining", not validator._combat_soul(non_active, soul_state))

	print("SOUL_DURATION_X3_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
