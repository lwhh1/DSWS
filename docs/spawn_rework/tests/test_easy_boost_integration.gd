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

func _contains_label(node: Node, text: String) -> bool:
	if node is Label and node.text == text:
		return true
	for child in node.get_children():
		if _contains_label(child, text):
			return true
	return false

func _label_by_name(node: Node, target_name: String) -> Label:
	if node is Label and str(node.name) == target_name:
		return node
	for child in node.get_children():
		var found = _label_by_name(child, target_name)
		if found != null:
			return found
	return null

func _grant_to_save(saves: SaveStore, amount: int) -> Dictionary:
	var next = saves.state.duplicate(true)
	var result = RewardBoostRules.grant_welfare_yuanbao(next, amount)
	if not bool(result.ok):
		return result
	if not saves.commit(next):
		return {"ok": false, "message": saves.last_error}
	return result

func _cleanup_dir(path: String) -> void:
	var remove_dir := DirAccess.open(path)
	if remove_dir != null:
		for file_name in remove_dir.get_files():
			remove_dir.remove(file_name)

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

	print("== real town HUD + buttons ==")
	var ui_state = state.duplicate(true)
	ui_state["coins"] = 1000
	ui_state["ingots"] = 50000
	var hud := LegacyHUD.new()
	hud.configure(lib)
	get_root().add_child(hud)
	hud.rebuild(true, ui_state)
	var hud_actions: Array = []
	hud.action_requested.connect(func(action: String): hud_actions.append(action))
	var coin_plus = hud.form.nodes.get(48)
	var ingot_plus = hud.form.nodes.get(50)
	check("town HUD coin + exists as button", coin_plus != null and coin_plus is LegacyUIButton)
	check("town HUD ingot + exists as button", ingot_plus != null and ingot_plus is LegacyUIButton)
	if coin_plus != null:
		coin_plus.pressed.emit()
		check("coin + emits coins_gift", hud_actions == ["coins_gift"], str(hud_actions))
		check("coin + is immediately right of coin frame", hud.form.block(56).end.x <= coin_plus.position.x and coin_plus.position.y == hud.form.block(56).position.y - 1, "frame=%s plus=%s" % [str(hud.form.block(56)), str(Rect2(coin_plus.position, coin_plus.size))])
		check("HUD coin label initially shows 1000", hud.coin_label != null and hud.coin_label.text == "1000", hud.coin_label.text if hud.coin_label != null else "null")
	if ingot_plus != null:
		ingot_plus.pressed.emit()
		check("ingot + emits ingots_gift", hud_actions == ["coins_gift", "ingots_gift"], str(hud_actions))
		check("ingot + is immediately right of ingot frame", hud.form.block(55).end.x <= ingot_plus.position.x and ingot_plus.position.y == hud.form.block(55).position.y - 1, "frame=%s plus=%s" % [str(hud.form.block(55)), str(Rect2(ingot_plus.position, ingot_plus.size))])
		check("HUD ingot label initially shows 50000", hud.ingot_label != null and hud.ingot_label.text == "50000", hud.ingot_label.text if hud.ingot_label != null else "null")

	print("== copper gift two-step UI + buy 100 ==")
	var tmp_dir := "user://easy_boost_ui_%d" % Time.get_ticks_usec()
	var saves := SaveStore.new(tmp_dir)
	var opened := saves.open(true)
	var initial = state.duplicate(true)
	initial.erase("active_stage")
	initial["ingots"] = 30000
	initial["coins"] = 1000
	saves.state = initial.duplicate(true)
	var purchases := PurchaseService.new(lib, saves)
	var gift_price := purchases.unit_price(PurchaseService.COIN_GIFT)
	var one_rewards = purchases.rewards_for(PurchaseService.COIN_GIFT, int(initial.hero))
	var gift_coins := 0
	var gift_xp := 0
	for reward in one_rewards:
		if str(reward.kind) == "coins": gift_coins += int(reward.quantity)
		elif str(reward.kind) == "xp": gift_xp += int(reward.quantity)
	check("coin gift existing config: 54:0 price 210, 180000 coins + 34000 xp", PurchaseService.COIN_GIFT == "54:0" and gift_price == 210 and gift_coins == 180000 and gift_xp == 34000, "price=%d coins=%d xp=%d" % [gift_price, gift_coins, gift_xp])
	var scaled_rewards = purchases.rewards_for(PurchaseService.COIN_GIFT, int(initial.hero), 0, 100)
	var scaled_coins := 0
	var scaled_xp := 0
	for reward in scaled_rewards:
		if str(reward.kind) == "coins": scaled_coins += int(reward.quantity)
		elif str(reward.kind) == "xp": scaled_xp += int(reward.quantity)
	check("rewards_for x100 scales coins/xp exactly", scaled_coins == 18000000 and scaled_xp == 3400000, "coins=%d xp=%d" % [scaled_coins, scaled_xp])

	var intro_cancel_count := [0]
	var intro_cancel = LegacyConfirmation.new()
	intro_cancel.open_coin_gift_intro(lib, gift_price, "铜钱 +%d    经验 +%d" % [gift_coins, gift_xp])
	get_root().add_child(intro_cancel)
	check("intro prompt has 购买 and 取消 buttons", _contains_label(intro_cancel.accept_button, "购买") and _contains_label(intro_cancel.cancel_button, "取消"), str(intro_cancel.accept_button.name))
	check("intro prompt shows price and reward summary", intro_cancel.body.text.contains("210") and intro_cancel.body.text.contains("180000"), intro_cancel.body.text)
	intro_cancel.cancelled.connect(func(): intro_cancel_count[0] += 1)
	intro_cancel.cancel_button.pressed.emit()
	check("intro cancel emits cancelled without changing state", intro_cancel_count[0] == 1 and int(saves.state.ingots) == 30000)

	var intro_count := [0]
	var intro = LegacyConfirmation.new()
	intro.open_coin_gift_intro(lib, gift_price, "铜钱 +%d    经验 +%d" % [gift_coins, gift_xp])
	get_root().add_child(intro)
	intro.confirmed.connect(func(): intro_count[0] += 1)
	intro.accept_button.pressed.emit()
	check("click 购买 in intro emits confirmed (opens next step)", intro_count[0] == 1 and intro_count[0] == 1)

	var qty_cancel_prompt = LegacyConfirmation.new()
	qty_cancel_prompt.open_shop_quantity(lib, "购买铜钱礼包", {"currency": "ingots", "amount": gift_price}, 1, "个礼包", "", int(saves.state.ingots))
	get_root().add_child(qty_cancel_prompt)
	var qty_cancel_count := [0]
	qty_cancel_prompt.cancelled.connect(func(): qty_cancel_count[0] += 1)
	qty_cancel_prompt.cancel_button.pressed.emit()
	check("quantity cancel emits cancelled without changing state", qty_cancel_count[0] == 1 and int(saves.state.ingots) == 30000 and int(saves.state.coins) == 1000)

	var qty_prompt = LegacyConfirmation.new()
	qty_prompt.open_shop_quantity(lib, "购买铜钱礼包", {"currency": "ingots", "amount": gift_price}, 1, "个礼包",
		"每份：铜钱 +%d    经验 +%d" % [gift_coins, gift_xp], int(saves.state.ingots))
	get_root().add_child(qty_prompt)
	var qty_edit : LineEdit = qty_prompt.quantity_edit
	check("quantity input exists with iOS keyboard/Done attributes", qty_edit != null and qty_edit.name == "PurchaseQuantity" and qty_edit.virtual_keyboard_type == LineEdit.KEYBOARD_TYPE_NUMBER and qty_edit.virtual_keyboard_enabled and qty_edit.virtual_keyboard_show_on_focus and not qty_edit.keep_editing_on_text_submit and qty_edit.select_all_on_focus and qty_edit.max_length == 12)
	var qty_total = _label_by_name(qty_prompt.panel, "PurchaseTotal")
	for bad in ["", "abc", "0", "-5", "10000"]:
		qty_edit.text = bad
		qty_edit.text_changed.emit(bad)
		check("quantity rejects '%s'" % bad, qty_prompt.purchase_quantity == 0 and qty_prompt.accept_button.disabled, "qty=%d disabled=%s" % [qty_prompt.purchase_quantity, str(qty_prompt.accept_button.disabled)])
	qty_edit.text = "100"
	qty_edit.text_changed.emit("100")
	check("input 100 enables purchase and totals 21000 ingots", qty_prompt.purchase_quantity == 100 and not qty_prompt.accept_button.disabled and qty_total != null and qty_total.text.contains("共 100 个礼包") and qty_total.text.contains("21000 元宝"), qty_total.text if qty_total != null else "null")
	var buy_results: Array = []
	var buy_calls := [0]
	qty_prompt.confirmed.connect(func():
		buy_calls[0] += 1
		buy_results.append(purchases.buy(PurchaseService.COIN_GIFT, "ui-coin-100-%d" % Time.get_ticks_usec(), -1, Callable(), qty_prompt.purchase_quantity)))
	qty_prompt.accept_button.pressed.emit()
	check("confirm buy 100 calls purchase once", buy_calls[0] == 1 and buy_results.size() == 1 and bool(buy_results[0].get("ok", false)), str(buy_results[0].get("message", "")) if not buy_results.is_empty() else "no result")
	check("buy 100 deducts 21000 ingots (30000 -> 9000)", int(saves.state.ingots) == 9000, str(int(saves.state.ingots)))
	check("buy 100 credits 18,000,000 coins (1000 -> 18001000)", int(saves.state.coins) == 18001000, str(int(saves.state.coins)))
	check("buy 100 credits 3,400,000 xp", int(saves.state.xp) == 3400000, str(int(saves.state.xp)))
	var last_receipt = {}
	for receipt in saves.state.receipts.values():
		last_receipt = receipt
	check("receipt records quantity 100", int(last_receipt.get("quantity", 0)) == 100 and str(last_receipt.get("offer", "")) == PurchaseService.COIN_GIFT, str(last_receipt.get("quantity", -1)))
	hud.refresh(saves.state, CombatRules.hero_stats(lib, saves.state), true)
	check("HUD refreshed after coin gift purchase", hud.coin_label.text == "18001000" and hud.ingot_label.text == "9000", "coins=%s ingots=%s" % [hud.coin_label.text, hud.ingot_label.text])

	var store := LegacyStore.new()
	store.open(lib, saves.state, purchases)
	get_root().add_child(store)
	var claim_button_gone := store.find_child("StoreClaimYuanbao", true, false) == null
	check("old store claim +100 button removed (no duplicate entry)", claim_button_gone and not store.has_method("_refresh_claim_yuanbao_button"))
	check("normal store still opens with two tabs and products", store.tab_buttons.size() == 2 and store.buy_buttons.size() > 0, "tabs=%d products=%d" % [store.tab_buttons.size(), store.buy_buttons.size()])
	check("store wallet refreshed after coin gift purchase", store._wallet.text.contains("铜钱 18001000") and store._wallet.text.contains("元宝 9000"), store._wallet.text)
	var reloaded := SaveStore.new(tmp_dir)
	var reopened := reloaded.open(false)
	var reloaded_receipt = {}
	for receipt in reloaded.state.get("receipts", {}).values():
		reloaded_receipt = receipt
	check("coin gift save roundtrip keeps balances and receipt", opened and reopened and int(reloaded.state.ingots) == 9000 and int(reloaded.state.coins) == 18001000 and int(reloaded_receipt.get("quantity", 0)) == 100 and SaveValidator.new(lib).validate(reloaded.state) == "", "opened=%s reopened=%s ingots=%s coins=%s qty=%s val=%s err=%s" % [str(opened), str(reopened), str(reloaded.state.get("ingots", "?")), str(reloaded.state.get("coins", "?")), str(reloaded_receipt.get("quantity", "?")), SaveValidator.new(lib).validate(reloaded.state), reloaded.last_error])
	var repeat1 = purchases.buy(PurchaseService.COIN_GIFT, "ui-repeat-1-%d" % Time.get_ticks_usec(), -1, Callable(), 1)
	var repeat2 = purchases.buy(PurchaseService.COIN_GIFT, "ui-repeat-2-%d" % Time.get_ticks_usec(), -1, Callable(), 1)
	check("no purchase cooldown: two immediate buys both succeed", bool(repeat1.get("ok", false)) and bool(repeat2.get("ok", false)) and int(saves.state.ingots) == 8580, "ingots=%d" % int(saves.state.ingots))

	var poor_dir := "user://easy_boost_poor_%d" % Time.get_ticks_usec()
	var poor_saves := SaveStore.new(poor_dir)
	poor_saves.open(true)
	var poor_state = initial.duplicate(true)
	poor_state["ingots"] = 100
	poor_saves.state = poor_state.duplicate(true)
	var poor_purchases := PurchaseService.new(lib, poor_saves)
	var poor_prompt = LegacyConfirmation.new()
	poor_prompt.open_shop_quantity(lib, "购买铜钱礼包", {"currency": "ingots", "amount": gift_price}, 1, "个礼包", "", int(poor_saves.state.ingots))
	get_root().add_child(poor_prompt)
	poor_prompt.quantity_edit.text = "1"
	poor_prompt.quantity_edit.text_changed.emit("1")
	var poor_total = _label_by_name(poor_prompt.panel, "PurchaseTotal")
	check("insufficient balance blocks purchase button and shows message", poor_prompt.purchase_quantity == 0 and poor_prompt.accept_button.disabled and poor_total != null and poor_total.text.contains("元宝不足"), poor_total.text if poor_total != null else "null")
	var poor_result = poor_purchases.buy(PurchaseService.COIN_GIFT, "poor-%d" % Time.get_ticks_usec(), -1, Callable(), 1)
	check("insufficient balance rejected at purchase layer without mutation", not bool(poor_result.get("ok", true)) and str(poor_result.get("message", "")).contains("元宝不足") and int(poor_saves.state.ingots) == 100 and int(poor_saves.state.coins) == 1000, str(poor_result))

	print("== yuanbao + quantity input UI ==")
	var yuan_dir := "user://easy_yuanbao_ui_%d" % Time.get_ticks_usec()
	var yuan_saves := SaveStore.new(yuan_dir)
	yuan_saves.open(true)
	var y0 = state.duplicate(true)
	y0.erase("active_stage")
	y0["ingots"] = 0
	y0["coins"] = 1000
	yuan_saves.state = y0.duplicate(true)
	var yuan_purchases := PurchaseService.new(lib, yuan_saves)
	var yuan_prompt = LegacyConfirmation.new()
	yuan_prompt.open_yuanbao_grant(lib, RewardBoostRules.WELFARE_YUANBAO_MAX_GRANT, int(yuan_saves.state.ingots))
	get_root().add_child(yuan_prompt)
	var grant_edit : LineEdit = yuan_prompt.quantity_edit
	var grant_preview = _label_by_name(yuan_prompt.panel, "GrantPreview")
	check("yuanbao input exists with iOS keyboard/Done attributes", grant_edit != null and grant_edit.name == "GrantQuantity" and grant_edit.virtual_keyboard_type == LineEdit.KEYBOARD_TYPE_NUMBER and grant_edit.virtual_keyboard_enabled and grant_edit.virtual_keyboard_show_on_focus and not grant_edit.keep_editing_on_text_submit and grant_edit.select_all_on_focus and grant_edit.max_length == 12)
	check("yuanbao prompt default input 100 is ready to claim", grant_edit.text == "100" and yuan_prompt.grant_amount == 100 and not yuan_prompt.accept_button.disabled and _contains_label(yuan_prompt.accept_button, "领取") and _contains_label(yuan_prompt.cancel_button, "取消"))
	for bad in ["", "abc", "0", "-5", "1.5"]:
		grant_edit.text = bad
		grant_edit.text_changed.emit(bad)
		check("yuanbao input rejects '%s'" % bad, yuan_prompt.grant_amount == 0 and yuan_prompt.accept_button.disabled and grant_preview != null and not grant_preview.text.is_empty(), grant_preview.text if grant_preview != null else "null")
	grant_edit.text = "1000000001"
	grant_edit.text_changed.emit("1000000001")
	check("yuanbao input rejects over single max", yuan_prompt.grant_amount == 0 and yuan_prompt.accept_button.disabled and grant_preview != null and grant_preview.text.contains("1000000000"), grant_preview.text if grant_preview != null else "null")
	var yuan_cancel_count := [0]
	yuan_prompt.cancelled.connect(func(): yuan_cancel_count[0] += 1)
	yuan_prompt.cancel_button.pressed.emit()
	check("yuanbao cancel emits cancelled and leaves balance unchanged", yuan_cancel_count[0] == 1 and int(yuan_saves.state.ingots) == 0)

	var grant_calls := [0]
	var grant_results: Array = []
	for value in [1, 100, 99999]:
		var prompt = LegacyConfirmation.new()
		prompt.open_yuanbao_grant(lib, RewardBoostRules.WELFARE_YUANBAO_MAX_GRANT, int(yuan_saves.state.ingots))
		get_root().add_child(prompt)
		var edit : LineEdit = prompt.quantity_edit
		edit.text = str(value)
		edit.text_changed.emit(str(value))
		var preview = _label_by_name(prompt.panel, "GrantPreview")
		check("yuanbao input %d shows exact preview" % value, prompt.grant_amount == value and not prompt.accept_button.disabled and preview != null and preview.text.contains("将获得 %d 元宝" % value), preview.text if preview != null else "null")
		prompt.confirmed.connect(func():
			grant_calls[0] += 1
			var amount = prompt.grant_amount
			if amount < 1: return
			grant_results.append(_grant_to_save(yuan_saves, amount)))
		if value == 99999:
			edit.text_submitted.emit(str(value))
		else:
			prompt.accept_button.pressed.emit()
		check("yuanbao grant %d committed" % value, grant_results.size() >= 1 and bool(grant_results[-1].get("ok", false)) and int(grant_results[-1].get("amount", 0)) == value, str(grant_results[-1]) if not grant_results.is_empty() else "empty")
	check("three sequential inputs 1+100+99999 credit 100100 ingots", grant_calls[0] == 3 and int(yuan_saves.state.ingots) == 100100, "calls=%d ingots=%d" % [grant_calls[0], int(yuan_saves.state.ingots)])
	check("yuanbao grants do not write legacy day/used keys", not yuan_saves.state.has("welfare_yuanbao_day") and not yuan_saves.state.has("welfare_yuanbao_used"))
	hud.refresh(yuan_saves.state, CombatRules.hero_stats(lib, yuan_saves.state), true)
	check("HUD ingot label refreshed to 100100", hud.ingot_label.text == "100100", hud.ingot_label.text)
	store.refresh_profile(yuan_saves.state)
	check("store wallet refreshed to 100100 ingots", store._wallet.text.contains("元宝 100100"), store._wallet.text)
	var yuan_reloaded := SaveStore.new(yuan_dir)
	var yuan_reopened := yuan_reloaded.open(false)
	check("yuanbao grant save roundtrip keeps exact balance", yuan_reopened and int(yuan_reloaded.state.ingots) == 100100 and SaveValidator.new(lib).validate(yuan_reloaded.state) == "", "opened=%s ingots=%s val=%s err=%s" % [str(yuan_reopened), str(yuan_reloaded.state.get("ingots", "?")), SaveValidator.new(lib).validate(yuan_reloaded.state), yuan_reloaded.last_error])

	var rapid_prompt = LegacyConfirmation.new()
	rapid_prompt.open_yuanbao_grant(lib, RewardBoostRules.WELFARE_YUANBAO_MAX_GRANT, int(yuan_saves.state.ingots))
	get_root().add_child(rapid_prompt)
	var rapid_deltas: Array = []
	rapid_prompt.confirmed.connect(func():
		var before = int(yuan_saves.state.ingots)
		var result = _grant_to_save(yuan_saves, rapid_prompt.grant_amount)
		if bool(result.get("ok", false)): rapid_deltas.append(int(yuan_saves.state.ingots) - before))
	rapid_prompt.quantity_edit.text = "100"
	rapid_prompt.quantity_edit.text_changed.emit("100")
	for i in 5:
		rapid_prompt.accept_button.pressed.emit()
	check("five immediate +100 confirmations each credit (no busy lock/cooldown)", rapid_deltas == [100, 100, 100, 100, 100] and int(yuan_saves.state.ingots) == 100600, "deltas=%s ingots=%d" % [str(rapid_deltas), int(yuan_saves.state.ingots)])

	var cap_prompt = LegacyConfirmation.new()
	cap_prompt.open_yuanbao_grant(lib, RewardBoostRules.WELFARE_YUANBAO_MAX_GRANT, RewardBoostRules.WELFARE_YUANBAO_SAFE_CAP - 50)
	get_root().add_child(cap_prompt)
	cap_prompt.quantity_edit.text = "100"
	cap_prompt.quantity_edit.text_changed.emit("100")
	var cap_preview = _label_by_name(cap_prompt.panel, "GrantPreview")
	check("near cap limits UI input and blocks overflow", cap_prompt.grant_amount == 0 and cap_prompt.accept_button.disabled and cap_preview != null and cap_preview.text.contains("50"), cap_preview.text if cap_preview != null else "null")
	var neg_prompt = LegacyConfirmation.new()
	neg_prompt.open_yuanbao_grant(lib, RewardBoostRules.WELFARE_YUANBAO_MAX_GRANT, -1)
	get_root().add_child(neg_prompt)
	neg_prompt.quantity_edit.text = "100"
	neg_prompt.quantity_edit.text_changed.emit("100")
	check("negative balance prompt blocks claim", neg_prompt.grant_amount == 0 and neg_prompt.accept_button.disabled)

	var legacy_dir := "user://easy_yuanbao_legacy_%d" % Time.get_ticks_usec()
	var legacy_saves := SaveStore.new(legacy_dir)
	legacy_saves.open(true)
	var legacy_state = state.duplicate(true)
	legacy_state.erase("active_stage")
	legacy_state["ingots"] = 0
	legacy_state["welfare_yuanbao_day"] = 20261218
	legacy_state["welfare_yuanbao_used"] = 1
	legacy_saves.state = legacy_state.duplicate(true)
	var legacy_result = _grant_to_save(legacy_saves, 99999)
	check("legacy save with old welfare fields accepts +99999 and keeps old fields", bool(legacy_result.get("ok", false)) and int(legacy_saves.state.ingots) == 99999 and int(legacy_saves.state.welfare_yuanbao_day) == 20261218 and int(legacy_saves.state.welfare_yuanbao_used) == 1, str(legacy_result))
	var legacy_reloaded := SaveStore.new(legacy_dir)
	var legacy_reopened := legacy_reloaded.open(false)
	check("legacy save roundtrip validates and keeps ingots", legacy_reopened and int(legacy_reloaded.state.ingots) == 99999 and SaveValidator.new(lib).validate(legacy_reloaded.state) == "", "opened=%s ingots=%s val=%s err=%s" % [str(legacy_reopened), str(legacy_reloaded.state.get("ingots", "?")), SaveValidator.new(lib).validate(legacy_reloaded.state), legacy_reloaded.last_error])

	for node in [hud, store, poor_prompt]:
		if is_instance_valid(node): node.queue_free()
	for path in [tmp_dir, poor_dir, yuan_dir, legacy_dir]:
		_cleanup_dir(path)
	print("EASY_BOOST_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)