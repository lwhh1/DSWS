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
	var base_state = ProfileService.new_hero(lib, 2, "测试")
	base_state.erase("active_stage")
	var hero = int(base_state.hero)
	var mult := 50

	print("== soul fragment multiplier config ==")
	check("soul fragment table is 14", GroundLootRules.SOUL_FRAGMENT_TABLE == 14)
	check("easy branch soul fragment multiplier is 50", GroundLootRules.SOUL_FRAGMENT_DROP_MULTIPLIER == mult, str(GroundLootRules.SOUL_FRAGMENT_DROP_MULTIPLIER))
	check("soul fragment safe cap matches save integer cap", GroundLootRules.SOUL_FRAGMENT_SAFE_CAP == 9007199254740990)
	check("is_soul_fragment_table only matches 14", GroundLootRules.is_soul_fragment_table(14) and not GroundLootRules.is_soul_fragment_table(1) and not GroundLootRules.is_soul_fragment_table(2) and not GroundLootRules.is_soul_fragment_table(27))

	print("== quantity scaling helper ==")
	check("scale 1 piece -> 50", GroundLootRules.scale_soul_fragment_quantity(1) == 50, str(GroundLootRules.scale_soul_fragment_quantity(1)))
	check("scale 2 pieces -> 100", GroundLootRules.scale_soul_fragment_quantity(2) == 100, str(GroundLootRules.scale_soul_fragment_quantity(2)))
	check("scale 3 pieces -> 150", GroundLootRules.scale_soul_fragment_quantity(3) == 150)
	check("scale 5 pieces -> 250", GroundLootRules.scale_soul_fragment_quantity(5) == 250)
	check("scale 0 pieces -> 0", GroundLootRules.scale_soul_fragment_quantity(0) == 0)
	check("scale nonpositive pieces -> 0", GroundLootRules.scale_soul_fragment_quantity(-3) == 0)
	check("scale explicit multiplier 2", GroundLootRules.scale_soul_fragment_quantity(1, 2) == 2 and GroundLootRules.scale_soul_fragment_quantity(2, 2) == 4)
	check("scale explicit multiplier 1 restores original", GroundLootRules.scale_soul_fragment_quantity(2, 1) == 2)
	check("scale nonpositive multiplier falls back to 1x", GroundLootRules.scale_soul_fragment_quantity(2, 0) == 2)
	check("scale overflow clamps to safe cap without overflow", GroundLootRules.scale_soul_fragment_quantity(9007199254740990) == 9007199254740990 and GroundLootRules.scale_soul_fragment_quantity(9007199254740990 - 1) == 9007199254740990)
	check("scale large safe base multiplies normally", GroundLootRules.scale_soul_fragment_quantity(1000) == 50000)
	check("drop helper scales table 14 1 -> 50", GroundLootRules.scale_soul_fragment_drop(14, 1) == 50)
	check("drop helper scales table 14 2 -> 100", GroundLootRules.scale_soul_fragment_drop(14, 2) == 100)
	check("drop helper leaves table 1 unchanged", GroundLootRules.scale_soul_fragment_drop(1, 1) == 1 and GroundLootRules.scale_soul_fragment_drop(1, 7) == 7)
	check("drop helper leaves table 2 unchanged", GroundLootRules.scale_soul_fragment_drop(2, 1) == 1 and GroundLootRules.scale_soul_fragment_drop(2, 3) == 3)
	check("drop helper leaves other tables unchanged", GroundLootRules.scale_soul_fragment_drop(27, 2) == 2 and GroundLootRules.scale_soul_fragment_drop(30, 5) == 5)

	print("== centralized QuestRules.reward ==")
	var frag1 = QuestRules.reward(lib, 14, 0, 1)
	check("reward table 14 base 1 -> 50", int(frag1.quantity) == 50 and int(frag1.table) == 14 and int(frag1.item) == 0 and str(frag1.kind) == "item", str(frag1))
	var frag_default = QuestRules.reward(lib, 14, 0)
	check("reward table 14 default quantity 1 -> 50", int(frag_default.quantity) == 50)
	var frag2 = QuestRules.reward(lib, 14, 11, 2)
	check("reward table 14 base 2 -> 100", int(frag2.quantity) == 100 and int(frag2.item) == 11 and str(frag2.name) == str(lib.row(14, 11).values[0]))
	var frag5 = QuestRules.reward(lib, 14, 4, 5)
	check("reward table 14 base 5 -> 250", int(frag5.quantity) == 250)
	var normal_item = QuestRules.reward(lib, 1, 1, 1)
	check("reward normal table 1 quantity unchanged", int(normal_item.quantity) == 1 and int(normal_item.table) == 1)
	check("reward normal table 1 base 7 unchanged", int(QuestRules.reward(lib, 1, 1, 7).quantity) == 7)
	var equip_reward = QuestRules.reward(lib, 2, 966, 1)
	check("reward equipment table 2 quantity unchanged", str(equip_reward.kind) == "equipment" and int(equip_reward.quantity) == 1)
	var currency_value = int(lib.row(1, 78).values[30])
	var currency_reward = QuestRules.reward(lib, 1, 78, 1)
	check("reward table 1 special currency quantity keeps table value", int(currency_reward.quantity) == currency_value and int(currency_reward.quantity) != currency_value * 50, "qty=%d value=%d" % [int(currency_reward.quantity), currency_value])

	print("== other boss/rule paths through central reward ==")
	var q98 = QuestRules.rewards(lib, 98, hero)
	var q98_frag := 0
	var q98_coin := 0
	var q98_equip := 0
	for r in q98:
		if int(r.get("table", -1)) == 14:
			q98_frag += 1
			check("first-kill quest 98 fragment base 5 -> 250", int(r.quantity) == 250, str(r))
		elif str(r.kind) == "coins":
			q98_coin = int(r.quantity)
		elif str(r.kind) == "equipment":
			q98_equip = int(r.quantity)
	check("first-kill quest 98 has fragment reward and non-fragment unchanged", q98_frag >= 2 and q98_coin == 3600 and q98_equip == 1, "frag=%d coin=%d equip=%d" % [q98_frag, q98_coin, q98_equip])
	var q99 = QuestRules.rewards(lib, 99, hero)
	var q99_found := false
	for r in q99:
		if int(r.get("table", -1)) == 14:
			q99_found = true
			check("first-kill quest 99 fragment base 2 -> 100", int(r.quantity) == 100, str(r))
	check("first-kill quest 99 fragment reward found", q99_found)
	var signin4 = SigninRules.rewards(lib, 4, hero)
	var signin_frags := 0
	var signin_coins := 0
	for r in signin4:
		if int(r.get("table", -1)) == 14:
			signin_frags += 1
			check("signin row 4 fragment base 5 -> 250", int(r.quantity) == 250, str(r))
		elif str(r.kind) == "coins":
			signin_coins = int(r.quantity)
	check("signin row 4 fragment links scaled and coin unchanged", signin_frags == 2 and signin_coins == 8000, "frag=%d coin=%d" % [signin_frags, signin_coins])
	var reward30 = RewardRules.rewards(lib, 7, hero)
	var found30 := false
	for r in reward30:
		if int(r.get("table", -1)) == 14:
			found30 = true
			check("reward rule row 7 fragment base 20 -> 1000", int(r.quantity) == 1000, str(r))
	check("reward rule row 7 fragment found", found30)

	print("== drop probability/count untouched ==")
	var rng = RandomNumberGenerator.new()
	rng.seed = 424242
	var counts_ok := true
	for _i in 300:
		var c142 = GroundLootRules.draw_count(lib.row(17, 142), rng)
		var c133 = GroundLootRules.draw_count(lib.row(17, 133), rng)
		if c142 not in [1, 2] or c133 not in [2, 3]:
			counts_ok = false
	check("boss draw_count ranges unchanged (1..2 and 2..3, never x50)", counts_ok)
	var selected = GroundLootRules.select_good(lib, lib.row(17, 142), hero, false, rng)
	check("select_good returns drop descriptor without multiplied quantity", not selected.is_empty() and not selected.has("quantity") and int(selected.table) in [1, 2, 14], str(selected))

	print("== inventory/save entry behavior ==")
	var next = base_state.duplicate(true)
	InventoryService.migrate(lib, next)
	var boss_reward = QuestRules.reward(lib, 14, 1)
	check("bag can pick up scaled fragment stack", InventoryService.can_pick_up(lib, next, boss_reward))
	PurchaseService.grant(next, [boss_reward], lib, 1)
	check("grant adds 50 fragment pieces to inventory", int(next.inventory.get("14:1", 0)) == 50 and int(next.inventory.get("2:966", 0)) == 0, str(next.inventory))
	var entries = InventoryService.item_entries(lib, next, "bag")
	check("inventory entry displays aggregate quantity 50", entries.size() == 1 and int(entries[0].table) == 14 and int(entries[0].item) == 1 and int(entries[0].quantity) == 50 and int(entries[0].aggregate_quantity) == 50, str(entries))
	PurchaseService.grant(next, [QuestRules.reward(lib, 14, 1, 2)], lib, 2)
	check("two-piece scaled drop adds 100 more pieces (50 + 100 = 150)", int(next.inventory.get("14:1", 0)) == 150, str(next.inventory.get("14:1", 0)))
	var validator = SaveValidator.new(lib)
	next.erase("active_stage")
	check("state with scaled fragment inventory passes SaveValidator", validator.validate(next) == "", validator.validate(next))
	var posted = JSON.parse_string(JSON.stringify(next))
	check("scaled fragment inventory survives JSON roundtrip", posted is Dictionary and int(posted.inventory.get("14:1", 0)) == 150 and validator.validate(posted) == "")

	print("SOUL_FRAGMENT_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)