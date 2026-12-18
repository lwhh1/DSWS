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
	check("welfare daily limit is 1", RewardBoostRules.WELFARE_YUANBAO_DAILY_LIMIT == 1, str(RewardBoostRules.WELFARE_YUANBAO_DAILY_LIMIT))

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
	enemy[22] = 100
	check("original GroundLootRules.experience unchanged: equal level 100", GroundLootRules.experience(enemy, 10, 0) == 100)
	check("original GroundLootRules.experience unchanged: +1 level 60", GroundLootRules.experience(enemy, 11, 0) == 60)
	check("original GroundLootRules.experience unchanged: +2 level 40", GroundLootRules.experience(enemy, 12, 0) == 40)
	check("original GroundLootRules.experience unchanged: +3 level 20", GroundLootRules.experience(enemy, 13, 0) == 20)
	check("original GroundLootRules.experience unchanged: +4 level 1", GroundLootRules.experience(enemy, 14, 0) == 1)
	check("kill_experience equal level x20 = 2000", GroundLootRules.kill_experience(enemy, 10, 0) == 2000)
	check("kill_experience +1 level x20 = 1200", GroundLootRules.kill_experience(enemy, 11, 0) == 1200)
	check("kill_experience +4 level x20 = 20", GroundLootRules.kill_experience(enemy, 14, 0) == 20)
	check("kill_experience bonus included before x20 = 3000", GroundLootRules.kill_experience(enemy, 10, 50) == 3000)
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

	print("== yuanbao claim rules ==")
	var day := 20261218
	var fresh = state.duplicate(true)
	fresh["ingots"] = 0
	var status = RewardBoostRules.welfare_yuanbao_status(fresh, day)
	check("fresh status can claim", bool(status.can_claim) and not bool(status.claimed_today) and int(status.amount) == 100)
	var next = fresh.duplicate(true)
	var result = RewardBoostRules.claim_welfare_yuanbao(next, day)
	check("first claim succeeds +100", bool(result.ok) and int(result.amount) == 100 and int(result.balance) == 100 and int(next.ingots) == 100, str(result))
	check("claim writes optional day/used keys", int(next.get(RewardBoostRules.WELFARE_DAY_KEY, 0)) == day and int(next.get(RewardBoostRules.WELFARE_USED_KEY, 0)) == 1)
	var after_first = next.duplicate(true)
	var second = RewardBoostRules.claim_welfare_yuanbao(next, day)
	check("second same-day claim rejected", not bool(second.ok) and str(second.reason) == "claimed" and int(next.ingots) == 100 and int(next.get(RewardBoostRules.WELFARE_USED_KEY, 0)) == 1, str(second))
	check("rejected claim leaves state unchanged", JSON.stringify(next) == JSON.stringify(after_first))
	var next_day = RewardBoostRules.claim_welfare_yuanbao(next, day + 1)
	check("next-day claim succeeds +100", bool(next_day.ok) and int(next.ingots) == 200 and int(next.get(RewardBoostRules.WELFARE_DAY_KEY, 0)) == day + 1 and int(next.get(RewardBoostRules.WELFARE_USED_KEY, 0)) == 1, str(next_day))
	var invalid_day = next.duplicate(true)
	var bad_day = RewardBoostRules.claim_welfare_yuanbao(invalid_day, -1)
	check("invalid day rejected without mutation", not bool(bad_day.ok) and str(bad_day.reason) == "bad_day" and int(invalid_day.ingots) == 200)
	var negative = fresh.duplicate(true)
	negative["ingots"] = -1
	var neg_status = RewardBoostRules.welfare_yuanbao_status(negative, day)
	var neg_claim = RewardBoostRules.claim_welfare_yuanbao(negative, day)
	check("negative balance rejected", not bool(neg_status.can_claim) and not bool(neg_claim.ok) and str(neg_claim.reason) == "bad_balance" and int(negative.ingots) == -1)
	var cap_state = fresh.duplicate(true)
	cap_state["ingots"] = RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP - 50
	var cap_claim = RewardBoostRules.claim_welfare_yuanbao(cap_state, day)
	check("overflow clamped to safe cap", bool(cap_claim.ok) and int(cap_claim.amount) == 50 and int(cap_state.ingots) == RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP, str(cap_claim))
	var cap_again = RewardBoostRules.claim_welfare_yuanbao(cap_state, day + 1)
	check("claim at cap rejected", not bool(cap_again.ok) and str(cap_again.reason) == "cap" and int(cap_state.ingots) == RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP)
	check("old save without welfare keys stays valid", SaveValidator.new(lib).validate(fresh) == "", SaveValidator.new(lib).validate(fresh))
	var posted = JSON.parse_string(JSON.stringify(next))
	check("claimed save JSON roundtrip valid", posted is Dictionary and SaveValidator.new(lib).validate(posted) == "", SaveValidator.new(lib).validate(posted) if posted is Dictionary else "not dict")
	var bad_pair = fresh.duplicate(true)
	bad_pair[RewardBoostRules.WELFARE_DAY_KEY] = day
	check("validator rejects day without used", SaveValidator.new(lib).validate(bad_pair) != "")
	var bad_used = fresh.duplicate(true)
	bad_used[RewardBoostRules.WELFARE_DAY_KEY] = day
	bad_used[RewardBoostRules.WELFARE_USED_KEY] = -1
	check("validator rejects negative used", SaveValidator.new(lib).validate(bad_used) != "")
	var bad_saved_day = fresh.duplicate(true)
	bad_saved_day[RewardBoostRules.WELFARE_DAY_KEY] = 123
	bad_saved_day[RewardBoostRules.WELFARE_USED_KEY] = 1
	check("validator rejects invalid saved day", SaveValidator.new(lib).validate(bad_saved_day) != "")
	# SaveStore roundtrip in an isolated temp directory
	var store_dir := "user://easy_boost_test_%d" % Time.get_ticks_usec()
	var saves := SaveStore.new(store_dir)
	var opened := saves.open(true)
	var committed := opened and saves.commit(next)
	var reloaded := SaveStore.new(store_dir)
	var reopened := reloaded.open(false)
	check("SaveStore commit/open roundtrip keeps ingots and welfare keys", committed and reopened and int(reloaded.state.get("ingots", -1)) == 200 and int(reloaded.state.get(RewardBoostRules.WELFARE_DAY_KEY, 0)) == day + 1 and int(reloaded.state.get(RewardBoostRules.WELFARE_USED_KEY, 0)) == 1 and SaveValidator.new(lib).validate(reloaded.state) == "", reloaded.last_error)
	var remove_dir := DirAccess.open(store_dir)
	if remove_dir != null:
		for file_name in remove_dir.get_files():
			remove_dir.remove(file_name)
	print("EASY_BOOST_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)