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

func enemy_by_actor(arena: CombatArena, actor_id: int) -> CombatFighter:
	for f in arena.fighters:
		if not f.hero_controlled and f.editor_id == actor_id:
			return f
	return null

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var state := ProfileService.new_hero(lib, 2, "测试")
	state["active_stage"] = {"id": 13, "quest_id": 0}

	print("== real arena kill exp x20 ==")
	var arena := CombatArena.new()
	get_root().add_child(arena)
	arena.load_room(lib, 4, state)
	if arena.spawn_gate != null:
		arena.spawn_gate.set_entry_grace_distance(0.0)
		arena.spawn_gate.begin_entry(arena.hero.position)
	arena.hero.position = Vector2(965, 429)
	arena.camera_center = Vector2(965, 429)
	arena.tick(Vector2.ZERO)
	var target := enemy_by_actor(arena, 4)
	check("s4 target enemy a4 exists and is active", target != null and target.visible and not target.waiting_for_activation)
	if target != null:
		var enemy_values: Array = lib.row(4, target.data_id).values
		var base_xp := GroundLootRules.experience(enemy_values, int(arena.hero.stats.level), 0)
		var expected_xp := RewardBoostRules.scale_kill_experience(base_xp)
		var earned: Array = []
		arena.experience_earned.connect(func(amount: int): earned.append(amount))
		target.receive_damage(int(target.stats.hp), {}, false, arena.hero)
		arena.tick(Vector2.ZERO)
		check("hero kill base exp is positive", base_xp > 0, "base=%d" % base_xp)
		check("hero kill emits one experience_earned", earned.size() == 1 and int(earned[0]) == expected_xp, "base=%d expected=%d earned=%s" % [base_xp, expected_xp, str(earned)])
		check("kill exp is exactly x20 of base", expected_xp == base_xp * RewardBoostRules.KILL_EXP_MULTIPLIER and expected_xp == base_xp * 20, "x20=%d" % expected_xp)
		check("kill experience formula matches GroundLootRules.kill_experience", GroundLootRules.kill_experience(enemy_values, int(arena.hero.stats.level), 0) == expected_xp)
		var other := enemy_by_actor(arena, 5)
		var attacker := enemy_by_actor(arena, 7)
		if other != null and attacker != null:
			other.receive_damage(int(other.stats.hp), {}, false, attacker)
			arena.tick(Vector2.ZERO)
			check("non-hero-attributed death does not emit kill exp", earned.size() == 1, str(earned))
	arena.queue_free()

	print("== real Arena douhun duration x10 ==")
	var soul_state = state.duplicate(true)
	soul_state["active_soul"] = 0
	soul_state["souls"] = {"0": 1}
	soul_state["soul_stars"] = {"0": 0}
	var soul_arena := CombatArena.new()
	get_root().add_child(soul_arena)
	soul_arena.load_room(lib, 15, soul_state)
	var soul = soul_arena.soul
	check("real scene 15 creates CombatSoul for active_soul", is_instance_valid(soul) and int(soul.fragment) == 0)
	if soul != null:
		var soul_row: Array = lib.row(11, 0).values
		var base_duration := int(soul_row[5]) + int(soul.effects.duration)
		check("base duration from table is 1400 ticks = 35s", base_duration == 1400 and is_equal_approx(float(base_duration) / float(CombatArena.TICK_RATE), 35.0), "base=%d sec=%.1f" % [base_duration, float(base_duration) / float(CombatArena.TICK_RATE)])
		check("scaled duration is 14000 ticks = 350s", int(soul.duration) == 14000 and int(soul.duration) == base_duration * 10 and is_equal_approx(float(soul.duration) / float(CombatArena.TICK_RATE), 350.0), "duration=%d sec=%.1f" % [int(soul.duration), float(soul.duration) / float(CombatArena.TICK_RATE)])
		check("soul starts CHARGING with zero remaining", soul.phase == CombatSoul.Phase.CHARGING and int(soul.remaining) == 0, "phase=%d remaining=%d" % [int(soul.phase), int(soul.remaining)])
		soul.phase = CombatSoul.Phase.READY
		soul.charge = soul.capacity
		var started := soul.start_transform()
		check("start_transform enters ENTERING", started and soul.phase == CombatSoul.Phase.ENTERING, "phase=%d" % int(soul.phase))
		var activation_ticks := 0
		for i in 100:
			soul_arena.tick(Vector2.ZERO)
			activation_ticks += 1
			if soul.phase == CombatSoul.Phase.ACTIVE:
				break
		check("real tick reaches ACTIVE with remaining 14000", soul.phase == CombatSoul.Phase.ACTIVE and int(soul.remaining) == 14000, "phase=%d remaining=%d ticks=%d" % [int(soul.phase), int(soul.remaining), activation_ticks])
		var active_remaining_before := int(soul.remaining)
		check("start_transform rejected while ACTIVE", not soul.start_transform() and soul.phase == CombatSoul.Phase.ACTIVE and int(soul.remaining) == active_remaining_before)
		var profile_before: Dictionary = soul_arena.profile.duplicate(true)
		var capacity_before := int(soul.capacity)
		for i in 1401:
			soul_arena.tick(Vector2.ZERO)
		check("ACTIVE survives past old 1400-tick duration (now tick 1401)", soul.phase == CombatSoul.Phase.ACTIVE and int(soul.remaining) == 14000 - 1401, "phase=%d remaining=%d" % [int(soul.phase), int(soul.remaining)])
		check("duration multiplier does not alter charge capacity or other profile fields", int(soul.capacity) == capacity_before and int(soul_arena.profile.ingots) == int(profile_before.ingots) and int(soul_arena.profile.coins) == int(profile_before.coins) and int(soul_arena.profile.xp) == int(profile_before.xp) and int(soul_arena.profile.level) == int(profile_before.level) and soul._cooldowns.is_empty(), "ingots=%d coins=%d xp=%d level=%d" % [int(soul_arena.profile.ingots), int(soul_arena.profile.coins), int(soul_arena.profile.xp), int(soul_arena.profile.level)])
		var snap := soul_arena.snapshot()
		var saved_soul: Dictionary = snap.get("soul", {})
		check("snapshot stores scaled remaining and duration_multiplier 10", is_equal_approx(float(saved_soul.get("duration_multiplier", 0.0)), 10.0) and int(saved_soul.get("remaining", 0)) == int(soul.remaining) and int(soul.remaining) > 1400, "remaining=%d marker=%s" % [int(saved_soul.get("remaining", -1)), str(saved_soul.get("duration_multiplier", null))])
		var validator := SaveValidator.new(lib)
		check("SaveValidator accepts scaled ACTIVE snapshot", validator._combat_soul(saved_soul, soul_state), str(saved_soul))
		var old_soul := saved_soul.duplicate(true)
		old_soul.erase("duration_multiplier")
		old_soul["remaining"] = 700
		check("SaveValidator accepts old snapshot without multiplier marker", validator._combat_soul(old_soul, soul_state))
		var soul_arena_r := CombatArena.new()
		get_root().add_child(soul_arena_r)
		soul_arena_r.load_room(lib, 15, soul_state)
		soul_arena_r.restore(snap, null)
		var restored = soul_arena_r.soul
		check("arena restore keeps ACTIVE and scaled remaining", is_instance_valid(restored) and restored.phase == CombatSoul.Phase.ACTIVE and int(restored.duration) == 14000 and int(restored.remaining) == int(soul.remaining), "phase=%d remaining=%d duration=%d" % [int(restored.phase), int(restored.remaining), int(restored.duration)])
		if restored != null:
			restored.restore_checkpoint(old_soul)
			check("old save remaining 700 is migrated x10 to 7000", restored.phase == CombatSoul.Phase.ACTIVE and int(restored.duration) == 14000 and int(restored.remaining) == 7000, "remaining=%d duration=%d" % [int(restored.remaining), int(restored.duration)])
			restored.remaining = 2
			for i in 6:
				soul_arena_r.tick(Vector2.ZERO)
				if restored.phase != CombatSoul.Phase.ACTIVE:
					break
			check("douhun exits normally when scaled remaining reaches zero", restored.phase == CombatSoul.Phase.RETURNING and int(restored.remaining) == 0 and int(restored.health) == 0 and int(restored.active_skill) == -1 and restored._cooldowns.is_empty(), "phase=%d remaining=%d health=%d skill=%d" % [int(restored.phase), int(restored.remaining), int(restored.health), int(restored.active_skill)])
			for i in 120:
				soul_arena_r.tick(Vector2.ZERO)
				if restored.phase == CombatSoul.Phase.CHARGING:
					break
			check("RETURNING finishes back at CHARGING", restored.phase == CombatSoul.Phase.CHARGING, "phase=%d" % int(restored.phase))
			restored.charge = restored.capacity
			for i in 160:
				soul_arena_r.tick(Vector2.ZERO)
				if restored.phase == CombatSoul.Phase.READY:
					break
			var restarted := restored.start_transform()
			for i in 100:
				if restored.phase == CombatSoul.Phase.ACTIVE:
					break
				soul_arena_r.tick(Vector2.ZERO)
			check("can transform again after expiry with full scaled duration", restarted and restored.phase == CombatSoul.Phase.ACTIVE and int(restored.remaining) == 14000 and int(restored.duration) == 14000, "phase=%d remaining=%d duration=%d" % [int(restored.phase), int(restored.remaining), int(restored.duration)])
		soul_arena_r.queue_free()
	soul_arena.queue_free()

	print("== real LegacyStore yuanbao claim UI ==")
	var tmp_dir := "user://easy_boost_ui_%d" % Time.get_ticks_usec()
	var saves := SaveStore.new(tmp_dir)
	var purchases := PurchaseService.new(lib, saves)
	var ui_state = state.duplicate(true)
	ui_state["ingots"] = 0
	var store := LegacyStore.new()
	store.open(lib, ui_state, purchases)
	get_root().add_child(store)
	var btn := store.claim_yuanbao_button
	check("store claim button exists", is_instance_valid(btn) and btn.name == "StoreClaimYuanbao")
	check("store claim button initial label + enabled", btn != null and btn.text == "领取元宝 +100" and not btn.disabled, btn.text if btn != null else "null")
	check("store wallet shows 0 ingots initially", store._wallet != null and store._wallet.text.contains("元宝 0"), store._wallet.text if store._wallet != null else "null")
	var btn_rect := Rect2(btn.position, btn.size)
	check("store claim button does not overlap heading or wallet", not btn_rect.intersects(Rect2(424, 60, 432, 59)) and not btn_rect.intersects(Rect2(570, 124, 495, 42)), str(btn_rect))
	var signal_count := [0]
	var current_state := [ui_state]
	store.claim_yuanbao_requested.connect(func():
		signal_count[0] += 1
		var next = current_state[0].duplicate(true)
		var result = RewardBoostRules.claim_welfare_yuanbao(next)
		if bool(result.ok):
			current_state[0] = next
		store.refresh_profile(current_state[0])
	)
	var deltas := []
	for i in 5:
		var before := int(current_state[0].ingots)
		btn.pressed.emit()
		deltas.append(int(current_state[0].ingots) - before)
	check("5 rapid consecutive presses each credit +100 (no busy/cooldown)", signal_count[0] == 5 and deltas == [100, 100, 100, 100, 100] and int(current_state[0].ingots) == 500, "signals=%d deltas=%s ingots=%d" % [signal_count[0], str(deltas), int(current_state[0].ingots)])
	check("UI after 5 rapid clicks: wallet 500, button remains clickable +100", store._wallet.text.contains("元宝 500") and not btn.disabled and btn.text == "领取元宝 +100", "%s / disabled=%s / %s" % [store._wallet.text, str(btn.disabled), btn.text])
	check("rapid clicks do not write legacy day/used keys", not current_state[0].has("welfare_yuanbao_day") and not current_state[0].has("welfare_yuanbao_used"))
	btn.pressed.emit()
	check("6th immediate click also credits +100", signal_count[0] == 6 and int(current_state[0].ingots) == 600 and store._wallet.text.contains("元宝 600") and not btn.disabled and btn.text == "领取元宝 +100", "ingots=%d" % int(current_state[0].ingots))
	store.queue_free()
	var remove_dir := DirAccess.open(tmp_dir)
	if remove_dir != null:
		for file_name in remove_dir.get_files():
			remove_dir.remove(file_name)
	print("EASY_BOOST_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)