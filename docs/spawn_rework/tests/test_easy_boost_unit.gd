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

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var state := ProfileService.new_hero(lib, 2, "测试")
	print("== RewardBoostRules constants ==")
	check("kill exp multiplier default is 20", RewardBoostRules.KILL_EXP_MULTIPLIER == 20, str(RewardBoostRules.KILL_EXP_MULTIPLIER))
	check("welfare yuanbao amount is 100", RewardBoostRules.WELFARE_YUANBAO_AMOUNT == 100, str(RewardBoostRules.WELFARE_YUANBAO_AMOUNT))
	check("welfare daily limit is 0 (unlimited)", RewardBoostRules.WELFARE_YUANBAO_DAILY_LIMIT == 0, str(RewardBoostRules.WELFARE_YUANBAO_DAILY_LIMIT))

	print("== kill exp x20 and boundaries ==")
	check("scale 100 x20 = 2000", RewardBoostRules.scale_kill_experience(100) == 2000)
	check("scale 100 x1 = 100 (restore original)", RewardBoostRules.scale_kill_experience(100, 1) == 100)
	check("scale 0 = 0", RewardBoostRules.scale_kill_experience(0) == 0)
	check("scale negative = 0", RewardBoostRules.scale_kill_experience(-5) == 0)
	check("scale non-positive multiplier falls back to x1", RewardBoostRules.scale_kill_experience(100, 0) == 100 and RewardBoostRules.scale_kill_experience(100, -3) == 100)
	check("scale clamps to safe cap", RewardBoostRules.scale_kill_experience(1000000000, 20) == RewardBoostRules.KILL_EXP_SAFE_CAP)
	check("scale avoids int64 overflow", RewardBoostRules.scale_kill_experience(9007199254740990, 20) == RewardBoostRules.KILL_EXP_SAFE_CAP)
	var enemy: Array = []
	enemy.resize(23)
	enemy[2] = 10
	enemy[22] = 200
	check("GroundLootRules.experience level10 = 200 (inner 20*level)", GroundLootRules.experience(enemy, 10, 0) == 200)
	check("GroundLootRules.experience ignores hero level (+1 still 200)", GroundLootRules.experience(enemy, 11, 0) == 200)
	check("GroundLootRules.experience ignores hero level (+4 still 200)", GroundLootRules.experience(enemy, 14, 0) == 200)
	check("kill_experience level10 x20 = 4000 (outer 20 on inner 200)", GroundLootRules.kill_experience(enemy, 10, 0) == 4000)
	check("kill_experience hero level diff still 4000", GroundLootRules.kill_experience(enemy, 11, 0) == 4000)
	check("kill_experience bonus included before x20 = 5000 ((200+50)*20)", GroundLootRules.kill_experience(enemy, 10, 50) == 5000)
	var enemy20: Array = []
	enemy20.resize(23)
	enemy20[2] = 20
	enemy20[22] = 400
	check("kill_experience 20lvl inner 400 -> outer x20 = 8000", GroundLootRules.kill_experience(enemy20, 10, 0) == 8000)
	check("non-kill experience 20lvl inner = 400 (no outer multiplier)", GroundLootRules.experience(enemy20, 10, 0) == 400)
	var threshold := Progression.threshold(lib, int(state.hero), 1)
	var normal_xp := maxi(1, ceili(float(threshold) / float(RewardBoostRules.KILL_EXP_MULTIPLIER)))
	var boosted_xp := RewardBoostRules.scale_kill_experience(normal_xp)
	check("threshold sanity normal_xp < threshold <= boosted_xp", normal_xp < threshold and boosted_xp >= threshold, "threshold=%d normal=%d boosted=%d" % [threshold, normal_xp, boosted_xp])
	var normal_state = state.duplicate(true)
	normal_state["level"] = 1
	normal_state["xp"] = normal_xp
	Progression.settle(lib, normal_state)
	var boosted_state = state.duplicate(true)
	boosted_state["level"] = 1
	boosted_state["xp"] = boosted_xp
	Progression.settle(lib, boosted_state)
	check("x20 kill xp reaches level-up where x1 does not", int(normal_state.level) == 1 and int(boosted_state.level) > 1, "normal_level=%d boosted_level=%d" % [int(normal_state.level), int(boosted_state.level)])

	print("== douhun duration x10 ==")
	check("douhun duration multiplier default is 10", is_equal_approx(RewardBoostRules.DOUHUN_DURATION_MULTIPLIER, 10.0), str(RewardBoostRules.DOUHUN_DURATION_MULTIPLIER))
	var all_soul_base_1400: bool = lib.tables[11].rows.size() == 11
	for soul_row in lib.tables[11].rows:
		if int(soul_row.values[5]) != 1400:
			all_soul_base_1400 = false
	check("all 11 soul rows base duration 1400 ticks (35s)", all_soul_base_1400, "rows=%d" % lib.tables[11].rows.size())
	check("base 1400 ticks x10 = 14000 ticks (350s)", RewardBoostRules.scale_soul_duration(1400) == 14000, str(RewardBoostRules.scale_soul_duration(1400)))
	check("star bonus total 2600 ticks x10 = 26000", RewardBoostRules.scale_soul_duration(2600) == 26000)
	check("star bonus total 3200 ticks x10 = 32000", RewardBoostRules.scale_soul_duration(3200) == 32000)
	check("star bonus total 4400 ticks x10 = 44000", RewardBoostRules.scale_soul_duration(4400) == 44000)
	check("scale soul duration multiplier 1.0 restores original 1400", RewardBoostRules.scale_soul_duration(1400, 1.0) == 1400)
	check("scale soul duration zero/negative base = 0", RewardBoostRules.scale_soul_duration(0) == 0 and RewardBoostRules.scale_soul_duration(-5) == 0)
	check("scale soul duration non-positive/invalid multiplier falls back x1", RewardBoostRules.scale_soul_duration(1400, 0.0) == 1400 and RewardBoostRules.scale_soul_duration(1400, -2.0) == 1400 and RewardBoostRules.scale_soul_duration(1400, INF) == 1400)
	check("scale soul duration clamps to safe cap", RewardBoostRules.scale_soul_duration(1000000000) == RewardBoostRules.DOUHUN_DURATION_SAFE_CAP and RewardBoostRules.scale_soul_duration(9007199254740990) == RewardBoostRules.DOUHUN_DURATION_SAFE_CAP)
	var effects0 = SoulService.evolution_effects(lib.row(11, 0).values, 0)
	check("soul row0 star0 effects duration 0 -> total 1400 x10 = 14000", int(effects0.duration) == 0 and RewardBoostRules.scale_soul_duration(int(lib.row(11, 0).values[5]) + int(effects0.duration)) == 14000)
	var effects3 = SoulService.evolution_effects(lib.row(11, 4).values, 3)
	check("soul row4 star3 bonus 1200 -> total 2600 x10 = 26000", int(effects3.duration) == 1200 and RewardBoostRules.scale_soul_duration(int(lib.row(11, 4).values[5]) + int(effects3.duration)) == 26000)
	check("rescale remaining same saved multiplier keeps value", RewardBoostRules.rescale_soul_remaining(12599, 10.0, 10.0) == 12599)
	check("rescale old save (missing marker=1) expands remaining x10", RewardBoostRules.rescale_soul_remaining(700, 1.0, 10.0) == 7000 and RewardBoostRules.rescale_soul_remaining(1400, 1.0, 10.0) == 14000)
	check("rescale back to multiplier 1 divides remaining", RewardBoostRules.rescale_soul_remaining(14000, 10.0, 1.0) == 1400)
	check("rescale zero stays zero and invalid saved multiplier falls back x1", RewardBoostRules.rescale_soul_remaining(0, 1.0, 10.0) == 0 and RewardBoostRules.rescale_soul_remaining(100, 0.0, 10.0) == 1000)
	var soul_state = state.duplicate(true)
	soul_state["active_soul"] = 0
	soul_state["souls"] = {"0": 1}
	var soul_checkpoint = {"fragment": 0, "phase": CombatSoul.Phase.ACTIVE, "charge": 100, "remaining": 14000, "duration_multiplier": 10.0, "health": 100, "max_health": 100, "skill": -1, "cooldowns": {}, "spirit": [0, 0, 1, 0, 0, 0, false, false], "follow": [false, 0]}
	var validator = SaveValidator.new(lib)
	check("validator accepts new ACTIVE remaining 14000 with multiplier 10", validator._combat_soul(soul_checkpoint, soul_state), str(soul_checkpoint))
	var too_big = soul_checkpoint.duplicate(true)
	too_big["remaining"] = 14001
	check("validator rejects remaining above x10 duration", not validator._combat_soul(too_big, soul_state))
	var old_checkpoint = soul_checkpoint.duplicate(true)
	old_checkpoint.erase("duration_multiplier")
	old_checkpoint["remaining"] = 1400
	check("validator accepts old checkpoint without marker (remaining 1400)", validator._combat_soul(old_checkpoint, soul_state))
	var bad_marker = soul_checkpoint.duplicate(true)
	bad_marker["duration_multiplier"] = 0.0
	check("validator rejects invalid duration_multiplier", not validator._combat_soul(bad_marker, soul_state))
	var non_active = soul_checkpoint.duplicate(true)
	non_active["phase"] = CombatSoul.Phase.CHARGING
	non_active["health"] = 0
	check("validator still rejects non-ACTIVE checkpoint with nonzero remaining", not validator._combat_soul(non_active, soul_state))

	print("== yuanbao unlimited claim rules ==")
	var fresh = state.duplicate(true)
	fresh["ingots"] = 0
	var status = RewardBoostRules.welfare_yuanbao_status(fresh)
	check("fresh status can claim unlimited", bool(status.can_claim) and bool(status.unlimited) and int(status.amount) == 100, str(status))
	var next = fresh.duplicate(true)
	var result = RewardBoostRules.claim_welfare_yuanbao(next)
	check("first claim succeeds +100", bool(result.ok) and int(result.amount) == 100 and int(result.balance) == 100 and int(next.ingots) == 100 and bool(result.get("unlimited", false)), str(result))
	check("claim does not write legacy day/used keys", not next.has("welfare_yuanbao_day") and not next.has("welfare_yuanbao_used"), str(next.keys()))
	var repeated_ok := true
	for i in 4:
		var more = RewardBoostRules.claim_welfare_yuanbao(next)
		if not bool(more.ok) or int(more.amount) != 100:
			repeated_ok = false
	check("repeated same-instant claims each credit +100 (5 clicks = 500)", repeated_ok and int(next.ingots) == 500, "ingots=%d" % int(next.ingots))
	var repeated_many := fresh.duplicate(true)
	var many_ok := true
	for i in 20:
		var many = RewardBoostRules.claim_welfare_yuanbao(repeated_many)
		if not bool(many.ok) or int(many.amount) != 100:
			many_ok = false
	check("20 consecutive clicks all credit (2000 ingots)", many_ok and int(repeated_many.ingots) == 2000, "ingots=%d" % int(repeated_many.ingots))
	check("unlimited status remains claimable after many claims", bool(RewardBoostRules.welfare_yuanbao_status(next).can_claim) and bool(RewardBoostRules.welfare_yuanbao_status(next).unlimited))
	var legacy = fresh.duplicate(true)
	legacy["welfare_yuanbao_day"] = 20261218
	legacy["welfare_yuanbao_used"] = 1
	check("old save with legacy day/used keys validates", SaveValidator.new(lib).validate(legacy) == "", SaveValidator.new(lib).validate(legacy))
	check("legacy fields do not block claim", bool(RewardBoostRules.welfare_yuanbao_status(legacy).can_claim) and bool(RewardBoostRules.welfare_yuanbao_status(legacy).unlimited))
	var legacy_claim = RewardBoostRules.claim_welfare_yuanbao(legacy)
	check("legacy save claim succeeds +100 and ignores old counters", bool(legacy_claim.ok) and int(legacy.ingots) == 100 and int(legacy.get("welfare_yuanbao_day", 0)) == 20261218 and int(legacy.get("welfare_yuanbao_used", 0)) == 1, str(legacy_claim))
	var legacy_claim2 = RewardBoostRules.claim_welfare_yuanbao(legacy)
	check("legacy save repeated claim also succeeds", bool(legacy_claim2.ok) and int(legacy.ingots) == 200)
	var legacy_partial = fresh.duplicate(true)
	legacy_partial["welfare_yuanbao_day"] = -1
	legacy_partial["welfare_yuanbao_used"] = -9
	check("validator tolerates any legacy field content", SaveValidator.new(lib).validate(legacy_partial) == "", SaveValidator.new(lib).validate(legacy_partial))
	var negative = fresh.duplicate(true)
	negative["ingots"] = -1
	var neg_status = RewardBoostRules.welfare_yuanbao_status(negative)
	var neg_claim = RewardBoostRules.claim_welfare_yuanbao(negative)
	check("negative balance rejected", not bool(neg_status.can_claim) and not bool(neg_claim.ok) and str(neg_claim.reason) == "bad_balance" and int(negative.ingots) == -1)
	var cap_state = fresh.duplicate(true)
	cap_state["ingots"] = RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP - 50
	var cap_claim = RewardBoostRules.claim_welfare_yuanbao(cap_state)
	check("overflow clamped to safe cap", bool(cap_claim.ok) and int(cap_claim.amount) == 50 and int(cap_state.ingots) == RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP, str(cap_claim))
	var cap_again = RewardBoostRules.claim_welfare_yuanbao(cap_state)
	check("claim at cap rejected and balance safe", not bool(cap_again.ok) and str(cap_again.reason) == "cap" and int(cap_state.ingots) == RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP)
	check("old save without welfare keys stays valid", SaveValidator.new(lib).validate(fresh) == "", SaveValidator.new(lib).validate(fresh))
	var posted = JSON.parse_string(JSON.stringify(next))
	check("claimed save JSON roundtrip valid", posted is Dictionary and SaveValidator.new(lib).validate(posted) == "", SaveValidator.new(lib).validate(posted) if posted is Dictionary else "not dict")
	# SaveStore roundtrip in an isolated temp directory
	var store_dir := "user://easy_boost_test_%d" % Time.get_ticks_usec()
	var saves := SaveStore.new(store_dir)
	var opened := saves.open(true)
	var committed := opened and saves.commit(next)
	var reloaded := SaveStore.new(store_dir)
	var reopened := reloaded.open(false)
	check("SaveStore commit/open roundtrip keeps unlimited ingots", committed and reopened and int(reloaded.state.get("ingots", -1)) == 500 and not reloaded.state.has("welfare_yuanbao_day") and not reloaded.state.has("welfare_yuanbao_used") and SaveValidator.new(lib).validate(reloaded.state) == "", reloaded.last_error)
	var remove_dir := DirAccess.open(store_dir)
	if remove_dir != null:
		for file_name in remove_dir.get_files():
			remove_dir.remove(file_name)
	print("== yuanbao + arbitrary input grant ==")
	check("max single grant constant is 1000000000", RewardBoostRules.WELFARE_YUANBAO_MAX_GRANT == 1000000000, str(RewardBoostRules.WELFARE_YUANBAO_MAX_GRANT))
	check("yuanbao + entry enabled by default", RewardBoostRules.WELFARE_YUANBAO_GRANT_ENABLED)
	for pair in [["1", 1], ["100", 100], ["99999", 99999]]:
		var parsed_ok = RewardBoostRules.parse_welfare_yuanbao_grant(pair[0])
		check("parse %s -> %d" % [pair[0], int(pair[1])], bool(parsed_ok.ok) and int(parsed_ok.amount) == int(pair[1]), str(parsed_ok))
	for bad_text in ["", "0", "-5", "+0", "abc", "1.5", "12a", " 0 "]:
		var parsed_bad = RewardBoostRules.parse_welfare_yuanbao_grant(bad_text)
		check("parse rejects '%s'" % bad_text, not bool(parsed_bad.ok) and int(parsed_bad.get("amount", 0)) == 0, str(parsed_bad))
	var parsed_too_large = RewardBoostRules.parse_welfare_yuanbao_grant("1000000001")
	check("parse rejects over max single grant", not bool(parsed_too_large.ok) and str(parsed_too_large.reason) == "too_large", str(parsed_too_large))
	var base_zero = state.duplicate(true)
	base_zero["ingots"] = 0
	for amount in [1, 100, 99999]:
		var once = base_zero.duplicate(true)
		var once_result = RewardBoostRules.grant_welfare_yuanbao(once, amount)
		check("grant %d credits exact %d" % [amount, amount], bool(once_result.ok) and int(once_result.amount) == amount and int(once.ingots) == amount, str(once_result))
	var sequential = base_zero.duplicate(true)
	var seq_ok := true
	for amount in [1, 100, 99999]:
		var seq_result = RewardBoostRules.grant_welfare_yuanbao(sequential, amount)
		if not bool(seq_result.ok) or int(seq_result.amount) != amount:
			seq_ok = false
	check("sequential 1 + 100 + 99999 = 100100", seq_ok and int(sequential.ingots) == 100100, "ingots=%d" % int(sequential.ingots))
	var rapid_grant = base_zero.duplicate(true)
	var rapid_grant_ok := true
	for i in 30:
		var rapid_result = RewardBoostRules.grant_welfare_yuanbao(rapid_grant, 100)
		if not bool(rapid_result.ok) or int(rapid_result.amount) != 100:
			rapid_grant_ok = false
	check("30 consecutive grants each add +100 (no cooldown/lock)", rapid_grant_ok and int(rapid_grant.ingots) == 3000, "ingots=%d" % int(rapid_grant.ingots))
	check("grant does not write legacy day/used keys", not rapid_grant.has("welfare_yuanbao_day") and not rapid_grant.has("welfare_yuanbao_used"))
	for bad_amount in [0, -1, -99999, 1000000001]:
		var reject_state = base_zero.duplicate(true)
		var reject_result = RewardBoostRules.grant_welfare_yuanbao(reject_state, bad_amount)
		check("grant rejects amount %d" % bad_amount, not bool(reject_result.ok) and int(reject_state.ingots) == 0, str(reject_result))
	var legacy_grant = base_zero.duplicate(true)
	legacy_grant["welfare_yuanbao_day"] = 20261218
	legacy_grant["welfare_yuanbao_used"] = 99
	var legacy_grant_result = RewardBoostRules.grant_welfare_yuanbao(legacy_grant, 99999)
	check("legacy fields do not block arbitrary grant and remain ignored", bool(legacy_grant_result.ok) and int(legacy_grant.ingots) == 99999 and int(legacy_grant.welfare_yuanbao_day) == 20261218 and int(legacy_grant.welfare_yuanbao_used) == 99, str(legacy_grant_result))
	check("legacy granted save validates", SaveValidator.new(lib).validate(legacy_grant) == "", SaveValidator.new(lib).validate(legacy_grant))
	var negative_grant = base_zero.duplicate(true)
	negative_grant["ingots"] = -1
	var negative_grant_result = RewardBoostRules.grant_welfare_yuanbao(negative_grant, 100)
	check("grant rejects negative balance and keeps value", not bool(negative_grant_result.ok) and str(negative_grant_result.reason) == "bad_balance" and int(negative_grant.ingots) == -1, str(negative_grant_result))
	var near_cap = base_zero.duplicate(true)
	near_cap["ingots"] = RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP - 10
	var over_cap_result = RewardBoostRules.grant_welfare_yuanbao(near_cap, 11)
	check("grant over safe cap rejected without partial credit", not bool(over_cap_result.ok) and str(over_cap_result.reason) == "cap" and int(near_cap.ingots) == RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP - 10, str(over_cap_result))
	var exact_cap_result = RewardBoostRules.grant_welfare_yuanbao(near_cap, 10)
	check("grant exactly to safe cap succeeds", bool(exact_cap_result.ok) and int(exact_cap_result.amount) == 10 and int(near_cap.ingots) == RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP, str(exact_cap_result))
	var at_cap_result = RewardBoostRules.grant_welfare_yuanbao(near_cap, 1)
	check("grant at safe cap rejected", not bool(at_cap_result.ok) and str(at_cap_result.reason) == "cap" and int(near_cap.ingots) == RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP, str(at_cap_result))
	check("granted save validates", SaveValidator.new(lib).validate(sequential) == "", SaveValidator.new(lib).validate(sequential))
	var granted_store_dir := "user://easy_grant_test_%d" % Time.get_ticks_usec()
	var granted_store := SaveStore.new(granted_store_dir)
	var granted_committed := granted_store.open(true) and granted_store.commit(sequential)
	var granted_reloaded := SaveStore.new(granted_store_dir)
	var granted_reopened := granted_reloaded.open(false)
	check("granted save commit/reopen roundtrip keeps exact ingots", granted_committed and granted_reopened and int(granted_reloaded.state.ingots) == 100100 and SaveValidator.new(lib).validate(granted_reloaded.state) == "", granted_reloaded.last_error)
	var grant_remove_dir := DirAccess.open(granted_store_dir)
	if grant_remove_dir != null:
		for file_name in grant_remove_dir.get_files():
			grant_remove_dir.remove(file_name)
	print("EASY_BOOST_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)