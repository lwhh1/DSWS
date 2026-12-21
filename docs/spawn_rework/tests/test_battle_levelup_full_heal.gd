extends SceneTree

## 战斗内升级回满血验收测试（正常版 / 低难度版同内容）。
## 覆盖链路：
##   - _on_room_cleared()     清怪战斗结算升级
##   - _claim_ground_drops()  战斗中拾取地面掉落触发升级
## 断言：升级后运行时 HP == 升级后 CombatRules.hero_stats(state).max_hp；
##       存档 next.combat 中英雄 fighter 的 hp 与运行时一致，重载后仍一致；
##       未升级时受伤血量按原逻辑保留；死亡状态 HP=0 不被回满；
##       高等级（88/100）与连续跳多级同样回满。
## 说明：_settlement_action 走同一套 _refresh_hero_stats(false, full_heal) + 快照补丁逻辑，
##       但其奖励来自结算宝箱池，需要构造完整结算记录与掉落池夹具，本测试未直接驱动（见报告边界）。

var failed := 0
var passed := 0
var _tmp_dirs: Array[String] = []

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

## 替换 HUD，避免无头环境构建完整 UI；方法签名与 LegacyHUD 保持一致。
class StubHud:
	func refresh(_profile: Dictionary, _stats: Dictionary, _is_town: bool) -> void:
		pass
	func refresh_activity_clock(_ticks: int) -> void:
		pass

## 地面掉落桩：声明 drop 属性，与 LegacyGroundDrop 接口一致。
class StubDrop:
	var drop: Dictionary = {}

func _cleanup_dirs() -> void:
	for path in _tmp_dirs:
		var dir := DirAccess.open(path)
		if dir != null:
			for file in dir.get_files():
				dir.remove(file)

func _build_state(lib: LegacyLibrary, level: int, xp: int) -> Dictionary:
	var state := ProfileService.new_hero(lib, 2, "测试")
	state.erase("active_stage")
	state["level"] = level
	state["xp"] = xp
	state["active_stage"] = {"id": 13, "quest_id": 0}
	state["settings"]["sound"] = false
	return state

func _harness(lib: LegacyLibrary, state: Dictionary) -> Node2D:
	var dir := "user://full_heal_%d" % Time.get_ticks_usec()
	_tmp_dirs.append(dir)
	var saves := SaveStore.new(dir)
	saves.commit(state)
	var arena := CombatArena.new()
	get_root().add_child(arena)
	arena.load_room(lib, 4, state)
	var main_script := load("res://presentation/main.gd")
	var main := Node2D.new()
	main.set_script(main_script)
	main.content = lib
	main.saves = saves
	main.world = arena
	main.hero = arena.hero
	main.active_stage = state.active_stage.duplicate(true)
	main.current_scene = 4
	main.current_map = 0
	main.pending_xp = 0
	main.legacy_hud = StubHud.new()
	main.notice_label = Label.new()
	return main

func _hero_record(combat: Dictionary, hero_id: int) -> Dictionary:
	for record in combat.get("fighters", []):
		if int(record.get("id", -1)) == hero_id:
			return record
	return {}

func _injure(hero: CombatFighter, amount: int) -> int:
	var injured := maxi(1, int(hero.stats.max_hp) - amount)
	hero.stats.hp = injured
	return injured

func _expected_max(lib: LegacyLibrary, state: Dictionary) -> int:
	return int(CombatRules.hero_stats(lib, state).max_hp)

## 断言：升级后运行时 / 存档快照 / 重载存档三处 HP 都等于新 max_hp。
func _assert_full_heal(lib: LegacyLibrary, main: Node2D, hero: CombatFighter, injured: int, from_level: int, label: String) -> void:
	var saves: SaveStore = main.saves
	var expected := _expected_max(lib, saves.state)
	check(label + " leveled up at least one level", int(saves.state.level) > from_level,
		"level=%d expected>%d" % [int(saves.state.level), from_level])
	check(label + " runtime hp equals post-level max_hp", int(hero.stats.hp) == expected,
		"hp=%d max=%d" % [int(hero.stats.hp), expected])
	check(label + " runtime hp healed above injured value", int(hero.stats.hp) > injured,
		"hp=%d injured=%d" % [int(hero.stats.hp), injured])
	var record := _hero_record(saves.state.get("combat", {}), hero.editor_id)
	check(label + " saved combat record for hero exists", not record.is_empty(), "hero_id=%d" % hero.editor_id)
	check(label + " saved combat hp equals runtime/new max", int(record.get("hp", -1)) == expected,
		"record_hp=%d expected=%d" % [int(record.get("hp", -1)), expected])
	var reloaded := SaveStore.new(_tmp_dirs[-1])
	var reopened := reloaded.open(false)
	var reload_record := _hero_record(reloaded.state.get("combat", {}), hero.editor_id)
	check(label + " save reloads from disk", reopened and int(reloaded.state.level) == int(saves.state.level),
		reloaded.last_error)
	check(label + " reloaded combat hp still equals new max", int(reload_record.get("hp", -1)) == expected,
		"reload_hp=%d expected=%d" % [int(reload_record.get("hp", -1)), expected])

## 断言：未升级时受伤 HP 按原逻辑保留（运行时与存档一致）。
func _assert_preserve_injury(lib: LegacyLibrary, main: Node2D, hero: CombatFighter, injured: int, from_level: int, label: String) -> void:
	var saves: SaveStore = main.saves
	check(label + " level unchanged", int(saves.state.level) == from_level, "level=%d expected=%d" % [int(saves.state.level), from_level])
	check(label + " runtime injured hp preserved", int(hero.stats.hp) == injured,
		"hp=%d injured=%d" % [int(hero.stats.hp), injured])
	var record := _hero_record(saves.state.get("combat", {}), hero.editor_id)
	check(label + " saved combat hp preserves injured value", int(record.get("hp", -1)) == injured,
		"record_hp=%d injured=%d" % [int(record.get("hp", -1)), injured])

func _run_room_cleared(lib: LegacyLibrary, level: int, xp: int, pending_xp: int, dead: bool = false) -> Dictionary:
	var state := _build_state(lib, level, xp)
	var main := _harness(lib, state)
	var hero: CombatFighter = main.hero
	var injured := _injure(hero, 10)
	if dead:
		hero.dead = true
	main.pending_xp = pending_xp
	main._on_room_cleared()
	return {"main": main, "hero": hero, "injured": injured}

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var hero_id := 2

	print("== room-cleared: low level 2->3 full heal ==")
	var step2 := Progression.threshold(lib, hero_id, 2)
	var c1 := _run_room_cleared(lib, 2, 0, step2 + 1)
	_assert_full_heal(lib, c1.main, c1.hero, c1.injured, 2, "room-cleared low level")

	print("== room-cleared: no level-up keeps injured hp ==")
	var c2 := _run_room_cleared(lib, 2, 0, 0)
	_assert_preserve_injury(lib, c2.main, c2.hero, c2.injured, 2, "room-cleared no level")

	print("== room-cleared: level 88 -> 89 (flat step boundary) full heal ==")
	var step88 := Progression.threshold(lib, hero_id, 88)
	var c3 := _run_room_cleared(lib, 88, 0, step88 + 1)
	_assert_full_heal(lib, c3.main, c3.hero, c3.injured, 88, "room-cleared level 88")

	print("== room-cleared: level 100 -> 101 high level full heal ==")
	var step100 := Progression.threshold(lib, hero_id, 100)
	var c4 := _run_room_cleared(lib, 100, 0, step100 + 1)
	_assert_full_heal(lib, c4.main, c4.hero, c4.injured, 100, "room-cleared level 100")

	print("== room-cleared: multi-level jump 2 -> >=5 full heal to final max ==")
	var multi_xp := Progression.threshold(lib, hero_id, 2) + Progression.threshold(lib, hero_id, 3) + Progression.threshold(lib, hero_id, 4) + 1
	var c5 := _run_room_cleared(lib, 2, 0, multi_xp)
	var saves5: SaveStore = c5.main.saves
	check("multi-level jump reaches at least level 5", int(saves5.state.level) >= 5, "level=%d" % int(saves5.state.level))
	_assert_full_heal(lib, c5.main, c5.hero, c5.injured, 2, "room-cleared multi level")

	print("== room-cleared: with max_hp gear bonus, full heal uses gear-adjusted max_hp ==")
	var gear_item_id := 0
	for candidate in range(0, lib.tables[2].rows.size()):
		var link: Array = lib.row(2, candidate).values[30]
		if int(link[0]) != 13:
			gear_item_id = candidate
			break
	var state_gear := _build_state(lib, 2, 0)
	state_gear["equipment"] = [{"uid": 9001, "id": gear_item_id, "quantity": 1,
		"stats": {"attack": 7, "defense": 3, "max_hp": 120}, "gems": [], "rare_attributes": []}]
	state_gear["equipped"] = {"0": 9001}
	var main_gear := _harness(lib, state_gear)
	var hero_gear: CombatFighter = main_gear.hero
	var injured_gear := _injure(hero_gear, 10)
	var base_gear := _build_state(lib, 2, 0)
	var expected_base := _expected_max(lib, base_gear)
	main_gear.pending_xp = Progression.threshold(lib, hero_id, 2) + 1
	main_gear._on_room_cleared()
	var saves_gear: SaveStore = main_gear.saves
	var expected_gear := _expected_max(lib, saves_gear.state)
	check("gear bonus raises max_hp above base", expected_gear > expected_base,
		"gear_max=%d base_max=%d" % [expected_gear, expected_base])
	check("gear scenario leveled up", int(saves_gear.state.level) > 2, "level=%d" % int(saves_gear.state.level))
	check("gear scenario runtime hp equals gear-adjusted max_hp", int(hero_gear.stats.hp) == expected_gear,
		"hp=%d expected=%d" % [int(hero_gear.stats.hp), expected_gear])
	var record_gear := _hero_record(saves_gear.state.get("combat", {}), hero_gear.editor_id)
	check("gear scenario saved combat hp equals gear-adjusted max", int(record_gear.get("hp", -1)) == expected_gear,
		"record_hp=%d expected=%d" % [int(record_gear.get("hp", -1)), expected_gear])

	print("== ground drops: reward xp triggers level-up full heal ==")
	var state6 := _build_state(lib, 2, Progression.threshold(lib, hero_id, 2) + 50)
	var main6 := _harness(lib, state6)
	var hero6: CombatFighter = main6.hero
	var injured6 := _injure(hero6, 10)
	var drop6 := StubDrop.new()
	drop6.drop = {"kind": GroundLootRules.COINS, "amount": 5}
	main6._claim_ground_drops([drop6])
	_assert_full_heal(lib, main6, hero6, injured6, 2, "ground-drop level-up")

	print("== ground drops: no level-up keeps injured hp ==")
	var state7 := _build_state(lib, 2, 0)
	var main7 := _harness(lib, state7)
	var hero7: CombatFighter = main7.hero
	var injured7 := _injure(hero7, 10)
	var drop7 := StubDrop.new()
	drop7.drop = {"kind": GroundLootRules.COINS, "amount": 5}
	main7._claim_ground_drops([drop7])
	_assert_preserve_injury(lib, main7, hero7, injured7, 2, "ground-drop no level")

	print("== dead hero level-up still stays at hp 0 ==")
	var c8 := _run_room_cleared(lib, 2, 0, Progression.threshold(lib, hero_id, 2) + 1, true)
	var saves8: SaveStore = c8.main.saves
	check("dead hero still leveled up", int(saves8.state.level) > 2, "level=%d" % int(saves8.state.level))
	check("dead hero runtime hp stays 0", int(c8.hero.stats.hp) == 0, "hp=%d" % int(c8.hero.stats.hp))
	var record8 := _hero_record(saves8.state.get("combat", {}), c8.hero.editor_id)
	check("dead hero saved combat record flagged dead", bool(record8.get("dead", false)), "dead=%s" % str(record8.get("dead", false)))

	_cleanup_dirs()
	print("BATTLE_LEVELUP_FULL_HEAL passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
