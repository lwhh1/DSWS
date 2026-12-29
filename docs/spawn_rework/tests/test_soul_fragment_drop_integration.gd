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

func _cleanup_dir(path: String) -> void:
	var remove_dir := DirAccess.open(path)
	if remove_dir != null:
		for file_name in remove_dir.get_files():
			remove_dir.remove(file_name)

func _find_ground_fragment_seed(lib: LegacyLibrary, pool_id: int, hero: int) -> int:
	for seed_value in range(1, 500):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var item = GroundLootRules.select_good(lib, lib.row(17, pool_id), hero, false, rng)
		if not item.is_empty() and int(item.table) == 14:
			return seed_value
	return -1

func _find_boss_rush_chest_seed(lib: LegacyLibrary, base_state: Dictionary, stage: Dictionary, want_table: int) -> int:
	for seed_value in range(1, 800):
		var state = base_state.duplicate(true)
		state["active_stage"] = stage.duplicate(true)
		state["settlement"] = {
			"stage": 1, "scene": BossRushRules.SCENE, "hp_percent": 100, "combo": 0, "hits": 0,
			"rng_state": str(seed_value), "opened": {}, "paid": false, "closed": false,
			"kind": BossRushRules.KIND, "origin_stage": stage.duplicate(true), "departed": true,
		}
		var result = SettlementRules.plan(lib, state, "open", SettlementRules.SPECIAL)
		if not bool(result.get("ok", false)):
			continue
		for awarded in result.get("awarded", []):
			var reward: Dictionary = awarded.get("reward", {})
			if int(reward.get("table", -1)) == want_table:
				return seed_value
	return -1

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var validator = SaveValidator.new(lib)
	var base_state = ProfileService.new_hero(lib, 2, "测试")
	base_state.erase("active_stage")
	var hero = int(base_state.hero)
	var mult := 50

	print("== ordinary boss ground drop path ==")
	var pool_id := 133
	var ground_seed := _find_ground_fragment_seed(lib, pool_id, hero)
	check("pool 133 can deterministically select a soul fragment drop", ground_seed > 0, "seed=%d" % ground_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = ground_seed
	var picked = GroundLootRules.select_good(lib, lib.row(17, pool_id), hero, false, rng)
	check("picked ground drop is soul fragment table 14 without quantity field", not picked.is_empty() and int(picked.table) == 14 and not picked.has("quantity"), str(picked))
	var frag_item := int(picked.item)
	var reward_one = QuestRules.reward(lib, 14, frag_item)
	check("ordinary boss fragment drop 1 -> 50", int(reward_one.quantity) == mult, str(reward_one))
	var ground_state = base_state.duplicate(true)
	InventoryService.migrate(lib, ground_state)
	check("scaled fragment passes bag capacity check", InventoryService.can_pick_up(lib, ground_state, reward_one))
	PurchaseService.grant(ground_state, [reward_one], lib, 1)
	check("ordinary boss pickup adds 50 to inventory", int(ground_state.inventory.get("14:%d" % frag_item, 0)) == 50)
	var two_drops_state = ground_state.duplicate(true)
	PurchaseService.grant(two_drops_state, [QuestRules.reward(lib, 14, frag_item)], lib, 2)
	check("two ordinary boss fragment drops 1 + 1 -> 100 total pieces", int(two_drops_state.inventory.get("14:%d" % frag_item, 0)) == 100, str(two_drops_state.inventory.get("14:%d" % frag_item, 0)))
	var two_piece_reward = QuestRules.reward(lib, 14, frag_item, 2)
	check("base 2 fragment stack -> 100 pieces", int(two_piece_reward.quantity) == 100)
	var entries = InventoryService.item_entries(lib, two_drops_state, "bag")
	check("bag entry aggregate quantity shows 100", entries.size() == 1 and int(entries[0].quantity) == 100 and int(entries[0].aggregate_quantity) == 100, str(entries))
	check("ground_drop count logic still draws 2..3 items for pool 133", GroundLootRules.draw_count(lib.row(17, 133), rng) in [2, 3])
	# Non-fragment drops from same pool remain single/no quantity multiplier.
	var equipment_reward = QuestRules.reward(lib, 2, 966)
	check("non-fragment equipment reward stays quantity 1", str(equipment_reward.kind) == "equipment" and int(equipment_reward.quantity) == 1, str(equipment_reward))
	var equip_before = ground_state.equipment.size()
	PurchaseService.grant(ground_state, [equipment_reward], lib, 3)
	check("non-fragment equipment grant adds exactly one item", ground_state.equipment.size() == equip_before + 1)
	var coins_reward = QuestRules.reward(lib, 1, 78, 1)
	check("non-fragment special currency reward unchanged", int(coins_reward.quantity) == int(lib.row(1, 78).values[30]), str(coins_reward))

	print("== boss rush ground pool and settlement chest paths ==")
	var origin_stage = {
		"id": 1, "kind": BossRushRules.KIND, "mode": 0, "round": 0, "rounds": [[0]],
		"attributes": {"hero": hero, "level": 20, "equipment": [], "equipped": {}, "souls": {}, "active_soul": -1},
	}
	var rush_pool = BossRushRules.loot_pool(lib, origin_stage, 413, -1, 0)
	var rush_frag_links: Array = []
	for link in rush_pool.links:
		if int(link[0]) == 14:
			rush_frag_links.append(int(link[1]))
	check("boss rush ground pool contains boss fragment links", not rush_frag_links.is_empty(), str(rush_frag_links))
	var rush_reward = QuestRules.reward(lib, 14, rush_frag_links[0])
	check("boss rush ground fragment 1 -> 50", int(rush_reward.quantity) == mult, str(rush_reward))
	var rush_state = base_state.duplicate(true)
	InventoryService.migrate(lib, rush_state)
	PurchaseService.grant(rush_state, [rush_reward], lib, 4)
	check("boss rush ground fragment pickup adds 50", int(rush_state.inventory.get("14:%d" % rush_frag_links[0], 0)) == 50)
	var chest_frag_seed := _find_boss_rush_chest_seed(lib, base_state, origin_stage, 14)
	check("boss rush settlement chest can deterministically open a fragment", chest_frag_seed > 0, "seed=%d" % chest_frag_seed)
	var chest_state = base_state.duplicate(true)
	chest_state["active_stage"] = origin_stage.duplicate(true)
	chest_state["settlement"] = {
		"stage": 1, "scene": BossRushRules.SCENE, "hp_percent": 100, "combo": 0, "hits": 0,
		"rng_state": str(chest_frag_seed), "opened": {}, "paid": false, "closed": false,
		"kind": BossRushRules.KIND, "origin_stage": origin_stage.duplicate(true), "departed": true,
	}
	var chest_result = SettlementRules.plan(lib, chest_state, "open", SettlementRules.SPECIAL)
	var chest_reward: Dictionary = {}
	if bool(chest_result.get("ok", false)) and not chest_result.get("awarded", []).is_empty():
		chest_reward = chest_result.awarded[0].reward
	check("boss rush chest fragment reward 1 -> 50", int(chest_reward.get("table", -1)) == 14 and int(chest_reward.get("quantity", 0)) == mult, str(chest_reward))
	check("boss rush chest grant adds scaled quantity to inventory", int(chest_result.get("state", {}).get("inventory", {}).get("14:%d" % int(chest_reward.get("item", -1)), 0)) == mult, str(chest_result.get("state", {}).get("inventory", {})))
	var chest_equip_seed := _find_boss_rush_chest_seed(lib, base_state, origin_stage, 2)
	check("boss rush settlement chest can open non-fragment equipment", chest_equip_seed > 0, "seed=%d" % chest_equip_seed)
	var equip_chest_state = base_state.duplicate(true)
	equip_chest_state["active_stage"] = origin_stage.duplicate(true)
	equip_chest_state["settlement"] = {
		"stage": 1, "scene": BossRushRules.SCENE, "hp_percent": 100, "combo": 0, "hits": 0,
		"rng_state": str(chest_equip_seed), "opened": {}, "paid": false, "closed": false,
		"kind": BossRushRules.KIND, "origin_stage": origin_stage.duplicate(true), "departed": true,
	}
	var equip_chest_result = SettlementRules.plan(lib, equip_chest_state, "open", SettlementRules.SPECIAL)
	var equip_required_count := 1
	check("boss rush chest non-fragment reward stays quantity 1", bool(equip_chest_result.get("ok", false)) and not equip_chest_result.get("awarded", []).is_empty() and int(equip_chest_result.awarded[0].reward.table) == 2 and int(equip_chest_result.awarded[0].reward.quantity) == equip_required_count, str(equip_chest_result.get("awarded", [])))

	print("== script path ==")
	var service := ScriptService.new(lib)
	service.bind_scene(3)
	var script_state = base_state.duplicate(true)
	script_state["intro_received"] = true
	var block: Dictionary = service.scripts[3].scripts[28][0]
	var script_result = service.plan(script_state, {"binding": {"actor": 1, "script": 28}, "index": 0, "block": block}, 123)
	var script_frag: Dictionary = {}
	for reward in script_result.get("rewards", []):
		if int(reward.get("table", -1)) == 14:
			script_frag = reward
	check("script opcode 39 table 14 base 10 -> 500", int(script_frag.get("quantity", 0)) == 500, str(script_frag))
	check("script grant adds 500 fragments to inventory", int(script_result.get("state", {}).get("inventory", {}).get("14:0", 0)) == 500, str(script_result.get("state", {}).get("inventory", {})))

	print("== first-kill quest and signin paths ==")
	var quest_state = base_state.duplicate(true)
	quest_state["quests"]["98"] = 100
	quest_state["pending_side_rewards"] = {"98": 1}
	var claimed = QuestRules.claim_side_reward(lib, quest_state, 98)
	check("first-kill side quest 98 claims scaled fragments", claimed and int(quest_state.inventory.get("14:0", 0)) == 250 and int(quest_state.inventory.get("14:8", 0)) == 250, str(quest_state.inventory))
	var signin_state = base_state.duplicate(true)
	signin_state["signin"] = {"claimed": 4, "last_day": 0}
	var signin_result = SigninRules.plan_claim(lib, signin_state, 4, 19700105, 77)
	check("signin row 4 scales fragment rewards to 250 each and leaves coins unchanged", not signin_result.is_empty() and int(signin_result.state.inventory.get("14:0", 0)) == 250 and int(signin_result.state.inventory.get("14:1", 0)) == 250 and int(signin_result.rewards[2].quantity) == 8000, str(signin_result.get("rewards", [])))

	print("== save/load roundtrip with scaled fragments ==")
	var tmp_dir := "user://soul_fragment_drop_%d" % Time.get_ticks_usec()
	var saves := SaveStore.new(tmp_dir)
	var opened := saves.open(true)
	var save_initial = two_drops_state.duplicate(true)
	save_initial.erase("active_stage")
	var committed := saves.commit(save_initial)
	check("scaled fragment inventory save commits through validator", opened and committed and validator.validate(saves.state) == "", saves.last_error)
	var reloaded := SaveStore.new(tmp_dir)
	var reopened := reloaded.open(false)
	check("scaled fragment inventory reloads with quantity 100", reopened and int(reloaded.state.inventory.get("14:%d" % frag_item, 0)) == 100 and validator.validate(reloaded.state) == "", reloaded.last_error)
	var reloaded_entries = InventoryService.item_entries(lib, reloaded.state, "bag")
	check("reloaded bag entry still shows aggregate quantity 100", reloaded_entries.size() == 1 and int(reloaded_entries[0].aggregate_quantity) == 100, str(reloaded_entries))
	_cleanup_dir(tmp_dir)

	print("SOUL_FRAGMENT_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)