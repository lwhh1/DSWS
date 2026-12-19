extends SceneTree

var failed := 0
var passed := 0
var dirs: Array = []
var seq: int = 0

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

func _count_prefix(parent: Node, prefix: String) -> int:
	var count := 0
	if parent != null:
		for child in parent.get_children():
			if str(child.name).begins_with(prefix):
				count += 1
	return count

func _setup(lib: LegacyLibrary, coins: int, level: int) -> Dictionary:
	seq += 1
	var state = ProfileService.new_hero(lib, 2, "测试")
	state.erase("active_stage")
	state["souls"] = {"0": level}
	state["coins"] = coins
	var dir := "user://soul_hold_%d_%d" % [Time.get_ticks_usec(), seq]
	dirs.append(dir)
	var saves := SaveStore.new(dir)
	var opened = saves.open(true)
	var committed = saves.commit(state)
	var service := SoulService.new(lib, saves)
	var souls := LegacySouls.new()
	souls.open(lib, service)
	souls.select_fragment(0)
	souls.open_cultivation()
	return {"souls": souls, "saves": saves, "dir": dir, "service": service, "opened": opened, "committed": committed}

func _level(saves: SaveStore) -> int:
	return SoulService.level(saves.state, 0)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var row = SoulService.linked_row(lib, 0)
	var cost := int(row[40])
	var max_level := SoulService.max_level(row)
	check("soul 0 setup has valid cost/max", cost == 3800 and max_level == 3000, "cost=%d max=%d" % [cost, max_level])

	print("== short click still upgrades exactly 1 level ==")
	var r = _setup(lib, 1000000, 1)
	var souls = r.souls
	var saves: SaveStore = r.saves
	var btn: LegacyUIButton = souls._upgrade_button
	var sounds: Array = []
	var messages: Array = []
	var profile_changes: Array = [0]
	souls.sound_requested.connect(func(h): sounds.append(h))
	souls.message_requested.connect(func(m): messages.append(m))
	souls.profile_changed.connect(func(): profile_changes[0] += 1)
	check("setup opens cultivation and upgrade button", r.opened and r.committed and is_instance_valid(btn) and is_instance_valid(souls.cultivation))
	btn.button_down.emit()
	btn.button_up.emit()
	btn.pressed.emit()
	check("short press upgrades exactly 1 level", _level(saves) == 2, "level=%d" % _level(saves))
	check("short press deducts exactly one upgrade cost", int(saves.state.coins) == 1000000 - cost, "coins=%d" % int(saves.state.coins))
	check("short press emits one level-up sound", sounds.size() == 1, str(sounds))
	check("short press UI shows level 2", is_instance_valid(souls._cultivation_card_level) and souls._cultivation_card_level.text == "2", souls._cultivation_card_level.text if is_instance_valid(souls._cultivation_card_level) else "null")
	check("short press cost label shows deducted coins", is_instance_valid(souls._cultivation_cost_label) and souls._cultivation_cost_label.text.contains("持有：%d" % (1000000 - cost)), souls._cultivation_cost_label.text if is_instance_valid(souls._cultivation_cost_label) else "null")

	print("== hold 1 second: 100 ticks at 10ms cadence ==")
	r = _setup(lib, 1000000, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	sounds = []
	messages = []
	profile_changes = [0]
	souls.sound_requested.connect(func(h): sounds.append(h))
	souls.message_requested.connect(func(m): messages.append(m))
	souls.profile_changed.connect(func(): profile_changes[0] += 1)
	var card_ref = souls._cultivation_card
	var level_ref = souls._cultivation_card_level
	var stat_ref = souls._cultivation_stat_labels[0]
	btn.button_down.emit()
	for tick in range(1, 101):
		souls._process(0.01)
		check("hold tick %d at 10ms increments level by 1" % tick, _level(saves) == 1 + tick, "level=%d" % _level(saves))
	check("1 second hold upgrades exactly 100 levels", _level(saves) == 101, "level=%d" % _level(saves))
	check("100 ticks deduct 100 * cost", int(saves.state.coins) == 1000000 - 100 * cost, "coins=%d" % int(saves.state.coins))
	check("no click sound stacks during hold ticks", sounds.is_empty(), str(sounds))
	check("no per-tick gain/particle animation spawns", _count_prefix(souls.cultivation, "SoulUpgradeGain") == 0 and _count_prefix(souls.cultivation, "SoulUpgradeParticles") == 0)
	check("lightweight refresh keeps same card/level/stat nodes (no full rebuild per 10ms)", is_same(souls._cultivation_card, card_ref) and is_same(souls._cultivation_card_level, level_ref) and is_same(souls._cultivation_stat_labels[0], stat_ref))
	check("live card level label shows 101", souls._cultivation_card_level.text == "101", souls._cultivation_card_level.text)
	check("live stat label matches level 101 properties", souls._cultivation_stat_labels[0].text == str(SoulService.properties(row, 101)[13]), souls._cultivation_stat_labels[0].text)
	check("live cost label shows remaining coins", souls._cultivation_cost_label.text.contains("持有：%d" % (1000000 - 100 * cost)), souls._cultivation_cost_label.text)
	check("profile changed fired on every upgraded level", profile_changes[0] == 100, str(profile_changes[0]))
	btn.button_up.emit()
	btn.pressed.emit()
	check("release after long hold does not add an extra click level", _level(saves) == 101, "level=%d" % _level(saves))
	check("release emits only one final level-up sound", sounds.size() == 1, str(sounds))
	check("final full refresh shows level 101 and valid cost label", is_instance_valid(souls._cultivation_card_level) and souls._cultivation_card_level.text == "101" and souls._cultivation_cost_label.text.contains("持有：%d" % (1000000 - 100 * cost)))
	check("final refresh keeps effects bounded (<=9 stat gains)", _count_prefix(souls.cultivation, "SoulUpgradeGain") <= 9, str(_count_prefix(souls.cultivation, "SoulUpgradeGain")))
	var reloaded := SaveStore.new(r.dir)
	var reopened = reloaded.open(false)
	check("save reload keeps level 101 and coins after 1s hold", reopened and SoulService.level(reloaded.state, 0) == 101 and int(reloaded.state.coins) == 1000000 - 100 * cost, "level=%d coins=%d" % [SoulService.level(reloaded.state, 0), int(reloaded.state.coins)])
	check("reloaded save passes SaveValidator", SaveValidator.new(lib).validate(reloaded.state) == "", SaveValidator.new(lib).validate(reloaded.state))

	print("== single large frame delta catches up 2 seconds = 200 levels ==")
	r = _setup(lib, 1000000, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	btn.button_down.emit()
	souls._process(2.0)
	check("hold 2 seconds upgrades exactly 200 levels", _level(saves) == 201, "level=%d" % _level(saves))
	check("hold 2 seconds deducts 200 * cost", int(saves.state.coins) == 1000000 - 200 * cost, "coins=%d" % int(saves.state.coins))
	btn.button_up.emit()
	btn.pressed.emit()
	check("2s hold release adds no extra level", _level(saves) == 201)
	var reloaded2 := SaveStore.new(r.dir)
	check("2s hold save reload keeps 201 level", reloaded2.open(false) and SoulService.level(reloaded2.state, 0) == 201)

	print("== press threshold boundaries: 9ms no tick / 10ms first tick ==")
	r = _setup(lib, 1000000, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	btn.button_down.emit()
	souls._process(0.009)
	check("9ms held is below 10ms threshold, no upgrade yet", _level(saves) == 1 and souls._upgrade_hold_active, "level=%d active=%s" % [_level(saves), str(souls._upgrade_hold_active)])
	souls._process(0.001)
	check("reaching 10ms triggers first upgrade exactly once", _level(saves) == 2 and int(saves.state.coins) == 1000000 - cost, "level=%d" % _level(saves))
	btn.button_up.emit()
	btn.pressed.emit()
	check("releasing at first hold tick does not add click upgrade", _level(saves) == 2)

	print("== release/repeat/move-out/cancel/popup stop conditions ==")
	r = _setup(lib, 1000000, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	btn.button_down.emit()
	btn.button_down.emit()
	souls._begin_upgrade_hold()
	souls._process(0.5)
	check("duplicate press does not stack timers (0.5s -> 50 levels, not 100)", _level(saves) == 51, "level=%d" % _level(saves))
	btn.button_up.emit()
	souls._process(0.5)
	check("after release immediate stop - further delta adds no levels", _level(saves) == 51)
	btn.pressed.emit()
	check("after long hold release click signal is consumed without extra level", _level(saves) == 51)

	r = _setup(lib, 1000000, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	btn.button_down.emit()
	souls._process(0.10)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(-50, -50)
	souls._input(motion)
	check("moving pointer outside button immediately stops hold", not souls._upgrade_hold_active and _level(saves) == 11, "level=%d active=%s" % [_level(saves), str(souls._upgrade_hold_active)])
	souls._process(0.5)
	check("no catch-up upgrades after move-out stop", _level(saves) == 11)
	btn.pressed.emit()
	check("pointer move-out long hold does not add release click", _level(saves) == 11)

	r = _setup(lib, 1000000, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	btn.button_down.emit()
	souls._process(0.01)
	var cancel := InputEventScreenTouch.new()
	cancel.index = 0
	cancel.position = Vector2(-50, -50)
	cancel.pressed = false
	cancel.canceled = true
	souls._input(cancel)
	check("touch cancel/release immediately stops hold", not souls._upgrade_hold_active and _level(saves) == 2, "level=%d active=%s" % [_level(saves), str(souls._upgrade_hold_active)])
	souls._process(0.2)
	check("after touch cancel no further upgrades", _level(saves) == 2)

	r = _setup(lib, 1000000, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	btn.button_down.emit()
	souls._process(0.10)
	var popup = LegacyConfirmation.new()
	souls._confirmation = popup
	souls._process(0.05)
	check("confirmation popup appearing immediately stops hold", not souls._upgrade_hold_active and _level(saves) == 11, "level=%d active=%s" % [_level(saves), str(souls._upgrade_hold_active)])
	souls._process(0.5)
	check("after popup stop no further upgrades", _level(saves) == 11)
	souls._confirmation = null
	popup.free()

	r = _setup(lib, 1000000, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	btn.button_down.emit()
	souls._process(0.10)
	souls.close_cultivation()
	check("closing cultivation immediately stops active hold", not souls._upgrade_hold_active and _level(saves) == 11, "level=%d active=%s" % [_level(saves), str(souls._upgrade_hold_active)])
	souls._process(0.5)
	check("after cultivation closed no further upgrades or crash", _level(saves) == 11 and not is_instance_valid(souls.cultivation))

	print("== resource exhaustion auto-stop ==")
	r = _setup(lib, cost * 3 + 100, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	var messages2: Array = []
	souls.message_requested.connect(func(m): messages2.append(m))
	btn.button_down.emit()
	souls._process(1.0)
	check("coins afford exactly 3 levels then hold stops", _level(saves) == 4 and int(saves.state.coins) == 100 and not souls._upgrade_hold_active, "level=%d coins=%d active=%s" % [_level(saves), int(saves.state.coins), str(souls._upgrade_hold_active)])
	souls._process(1.0)
	check("after coins exhausted no negative balance / no further upgrades", _level(saves) == 4 and int(saves.state.coins) == 100)
	btn.button_up.emit()
	btn.pressed.emit()
	check("release after auto-stop adds no extra upgrade or negative coins", _level(saves) == 4 and int(saves.state.coins) == 100)

	r = _setup(lib, cost - 1, 1)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	var messages3: Array = []
	souls.message_requested.connect(func(m): messages3.append(m))
	btn.button_down.emit()
	souls._process(0.01)
	check("insufficient coins at first hold tick emits one message and stops", messages3.size() == 1 and not souls._upgrade_hold_active and _level(saves) == 1 and int(saves.state.coins) == cost - 1, "msgs=%s level=%d coins=%d" % [str(messages3), _level(saves), int(saves.state.coins)])
	souls._process(1.0)
	btn.button_up.emit()
	btn.pressed.emit()
	check("insufficient hold does not spam messages or click-upgrade", messages3.size() == 1 and _level(saves) == 1 and int(saves.state.coins) == cost - 1)

	print("== max level auto-stop ==")
	r = _setup(lib, 1000000, max_level - 2)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	btn.button_down.emit()
	souls._process(2.0)
	check("hold stops when soul reaches max level", _level(saves) == max_level and int(saves.state.coins) == 1000000 - 2 * cost and not souls._upgrade_hold_active, "level=%d coins=%d active=%s" % [_level(saves), int(saves.state.coins), str(souls._upgrade_hold_active)])
	souls._process(1.0)
	btn.button_up.emit()
	btn.pressed.emit()
	check("after max level no extra upgrades or cost", _level(saves) == max_level and int(saves.state.coins) == 1000000 - 2 * cost)

	r = _setup(lib, 1000000, max_level)
	souls = r.souls
	saves = r.saves
	btn = souls._upgrade_button
	var messages4: Array = []
	souls.message_requested.connect(func(m): messages4.append(m))
	btn.button_down.emit()
	souls._process(0.01)
	check("holding at max level stops safely with one max-level message", messages4.size() == 1 and not souls._upgrade_hold_active and _level(saves) == max_level and int(saves.state.coins) == 1000000, "msgs=%s level=%d coins=%d" % [str(messages4), _level(saves), int(saves.state.coins)])
	souls._process(1.0)
	btn.button_up.emit()
	btn.pressed.emit()
	check("max level hold leaves state/save/coins untouched", messages4.size() == 1 and _level(saves) == max_level and int(saves.state.coins) == 1000000)

	for d in dirs:
		_cleanup_dir(d)
	print("SOUL_UPGRADE_HOLD_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)