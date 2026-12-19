extends SceneTree
## Round 13：真实 CombatArena headless 复现“后续波次全部出现、未杀完不得过关/进下层”。
## 覆盖：第3章后多 CF 房 s111（万妖洞1）、镇妖塔 s148（4 个 CF 组）与 s157（mode1→mode3→mode3 链）。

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

func kill_and_tick(arena: CombatArena, actor_id: int) -> void:
	var f := enemy_by_actor(arena, actor_id)
	if f != null and not f.dead:
		f.receive_damage(int(f.stats.hp), {}, false, arena.hero)
	arena.tick(Vector2.ZERO)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var state := ProfileService.new_hero(lib, 2, "测试")

	# ================= 第3章后普通多 CF 房：s111 万妖洞1（3 CF，8 怪） =================
	var s111_state := state.duplicate(true)
	s111_state["active_stage"] = {"id": 16, "quest_id": 0}
	var a111 := CombatArena.new()
	get_root().add_child(a111)
	a111.load_room(lib, 111, s111_state, Vector2(134, 525))
	var g111 = a111.spawn_gate
	check("R13 s111 gate exists and owner gate defaults OFF", g111 != null and not g111.cf_hero_owner_gate and SpawnGate.CF_HERO_OWNER_GATE_DEFAULT == false)
	check("R13 s111 all 8 monsters count for clear", a111.remaining == 8, "remaining=%d" % a111.remaining)
	a111.camera_center = a111.hero.position
	a111.tick(Vector2.ZERO)
	check("R13 s111 frame0 entry grace suspended; no wave visible, remaining 8", not g111.is_entry_armed() and not g111.is_triggered(1) and not g111.is_triggered(8) and not g111.is_triggered(9) and a111.remaining == 8 and not enemy_by_actor(a111, 7).visible and not enemy_by_actor(a111, 12).visible)
	# 走入房间后三个 CF 全部按几何触发：第1波 mode1 6 只，mode2 a5/a6 仍等待各自框
	a111.hero.position = Vector2(300, 525)
	a111.camera_center = a111.hero.position
	a111.tick(Vector2.ZERO)
	check("R13 s111 default gate=false: CF1/CF8/CF9 all trigger", g111.is_entry_armed() and g111.is_triggered(1) and g111.is_triggered(8) and g111.is_triggered(9))
	check("R13 s111 wave1 mode1 a7/a10/a11/a12/a13/a14 show", enemy_by_actor(a111, 7).visible and enemy_by_actor(a111, 10).visible and enemy_by_actor(a111, 11).visible and enemy_by_actor(a111, 12).visible and enemy_by_actor(a111, 13).visible and enemy_by_actor(a111, 14).visible)
	check("R13 s111 mode2 a5/a6 hidden until own box, still counted; room not cleared", not enemy_by_actor(a111, 5).visible and not enemy_by_actor(a111, 6).visible and bool(enemy_by_actor(a111, 5).get_meta("counts_for_clear", false)) and bool(enemy_by_actor(a111, 6).get_meta("counts_for_clear", false)) and a111.remaining == 8 and not a111.cleared)
	# 进入 mode2 a5/a6 各自触发框
	a111.hero.position = Vector2(812, 475)
	a111.camera_center = a111.hero.position
	a111.tick(Vector2.ZERO)
	check("R13 s111 mode2 a5 shows in its own box", enemy_by_actor(a111, 5).visible)
	a111.hero.position = Vector2(813, 538)
	a111.camera_center = a111.hero.position
	a111.tick(Vector2.ZERO)
	check("R13 s111 mode2 a6 shows in its own box", enemy_by_actor(a111, 6).visible)
	# 先杀 CF9 的 3 只：CF9 关门释放出口槽，但场上还剩 5 只 -> 不得过关/出口不可用
	for aid in [12, 13, 14]:
		kill_and_tick(a111, aid)
	check("R13 s111 CF9 closes/releases its slot but remaining 5 keeps room uncleared and exit unavailable", g111.is_closed(9) and a111._exit_released(a111.exits[0]) and a111.remaining == 5 and not a111.cleared and not a111.exits_available(), "remaining=%d" % a111.remaining)
	# 再杀其余 5 只（CF1 a5/a6 + CF8 a7/a10/a11）才过关
	for aid in [5, 6, 7, 10, 11]:
		kill_and_tick(a111, aid)
	check("R13 s111 all 8 killed: remaining 0, cleared, all CFs closed, exit available", a111.remaining == 0 and a111.cleared and g111.is_closed(1) and g111.is_closed(8) and a111.exits_available(), "remaining=%d cleared=%s" % [a111.remaining, str(a111.cleared)])
	a111.queue_free()

	# ================= 镇妖塔 4 CF 组：s148（4 个 CF 组共 22 只） =================
	var tower_state := state.duplicate(true)
	tower_state["active_stage"] = {"id": 1003, "quest_id": 92, "kind": "tower"}
	var a148 := CombatArena.new()
	get_root().add_child(a148)
	a148.load_room(lib, 148, tower_state, Vector2(161, 574))
	var g148 = a148.spawn_gate
	check("R13 tower s148 gate exists, default OFF, remaining 22", g148 != null and not g148.cf_hero_owner_gate and a148.remaining == 22, "remaining=%d" % a148.remaining)
	a148.camera_center = a148.hero.position
	a148.tick(Vector2.ZERO)
	check("R13 tower s148 frame0 suspended; no CF triggered", not g148.is_entry_armed() and not g148.is_triggered(4) and not g148.is_triggered(6) and not g148.is_triggered(7) and not g148.is_triggered(8))
	a148.hero.position = Vector2(257, 574)
	a148.camera_center = a148.hero.position
	a148.tick(Vector2.ZERO)
	var s148_all_visible := true
	for aid in [12,21,26,14,16,24,25,27,28,9,13,15,18,19,20,22,23,10,11,17,29,30]:
		var f := enemy_by_actor(a148, aid)
		if f == null or not f.visible or f.waiting_for_activation:
			s148_all_visible = false
	check("R13 tower s148 all 4 CF groups trigger at 96px", g148.is_entry_armed() and g148.is_triggered(4) and g148.is_triggered(6) and g148.is_triggered(7) and g148.is_triggered(8))
	check("R13 tower s148 all 4 groups / 22 monsters of wave 1-4 visible and countable", s148_all_visible and a148.remaining == 22)
	# 只杀 CF4 的 3 只：CF4 关门释放出口，但 remaining 19，不得过关
	for aid in [12, 21, 26]:
		kill_and_tick(a148, aid)
	check("R13 tower s148 CF4 closes but remaining 19 keeps room uncleared/exit unavailable", g148.is_closed(4) and a148.remaining == 19 and not a148.cleared and not a148.exits_available(), "remaining=%d" % a148.remaining)
	for aid in [14,16,24,25,27,28,9,13,15,18,19,20,22,23,10,11,17,29,30]:
		kill_and_tick(a148, aid)
	check("R13 tower s148 all 22 killed: remaining 0, cleared, exit available", a148.remaining == 0 and a148.cleared and a148.exits_available() and g148.is_closed(6) and g148.is_closed(7) and g148.is_closed(8), "remaining=%d" % a148.remaining)
	a148.queue_free()

	# ================= 镇妖塔链式判定：s157（4 CF / 25 只；a4 死->a3，a3 死->a28-31） =================
	var a157 := CombatArena.new()
	get_root().add_child(a157)
	a157.load_room(lib, 157, tower_state, Vector2(186, 557))
	var g157 = a157.spawn_gate
	check("R13 tower s157 gate exists, default OFF, remaining 25", g157 != null and not g157.cf_hero_owner_gate and a157.remaining == 25, "remaining=%d" % a157.remaining)
	a157.camera_center = a157.hero.position
	a157.tick(Vector2.ZERO)
	check("R13 tower s157 frame0 suspended", not g157.is_entry_armed() and not g157.is_triggered(1))
	a157.hero.position = Vector2(282, 557)
	a157.camera_center = a157.hero.position
	a157.tick(Vector2.ZERO)
	check("R13 tower s157 all 4 CF (1/5/6/7) trigger at 96px", g157.is_triggered(1) and g157.is_triggered(5) and g157.is_triggered(6) and g157.is_triggered(7))
	check("R13 tower s157 wave1 mode1 (a4/a23-26 + CF5/6/7) visible; mode3 a3/a28-31 still hidden", enemy_by_actor(a157, 4).visible and enemy_by_actor(a157, 23).visible and enemy_by_actor(a157, 17).visible and enemy_by_actor(a157, 8).visible and enemy_by_actor(a157, 12).visible and not enemy_by_actor(a157, 3).visible and not enemy_by_actor(a157, 28).visible)
	# 杀 a4：第2波 a3 出现
	kill_and_tick(a157, 4)
	check("R13 tower s157 wave2 a3 appears after wave1 a4 dies", enemy_by_actor(a157, 3).visible and not enemy_by_actor(a157, 3).waiting_for_activation)
	# 杀 a3：第3波 a28/a29/a30/a31 出现
	kill_and_tick(a157, 3)
	var s157_wave3 := true
	for aid in [28, 29, 30, 31]:
		var f3 := enemy_by_actor(a157, aid)
		if f3 == null or not f3.visible or f3.waiting_for_activation:
			s157_wave3 = false
	check("R13 tower s157 wave3 a28-a31 appear after wave2 a3 dies", s157_wave3)
	# 杀完 CF1 全部 10 只（a4/a23-26 + a3/a28-31）：CF1 关门释放出口，但 CF5/6/7 15 只仍在 -> 不得过关
	for aid in [23, 24, 25, 26, 28, 29, 30, 31]:
		kill_and_tick(a157, aid)
	check("R13 tower s157 CF1 closes/releases slot but 15 left in CF5/6/7 -> uncleared", g157.is_closed(1) and a157._exit_released(a157.exits[0]) and a157.remaining == 15 and not a157.cleared and not a157.exits_available(), "remaining=%d" % a157.remaining)
	# 杀 CF5/6/7 的 15 只后才 cleared/出口可用
	for aid in [17,18,19,20,21,22,8,9,10,11,15,16,12,13,14]:
		kill_and_tick(a157, aid)
	check("R13 tower s157 all 25 killed: remaining 0, cleared, all CFs closed, exit available", a157.remaining == 0 and a157.cleared and g157.is_closed(5) and g157.is_closed(6) and g157.is_closed(7) and a157.exits_available(), "remaining=%d" % a157.remaining)
	a157.queue_free()

	# ================= 既有非 e 前缀怪不计数规则保持不变（s150/a7 bHeiwuchang） =================
	var a150 := CombatArena.new()
	get_root().add_child(a150)
	a150.load_room(lib, 150, tower_state, Vector2(154, 595))
	var f150_7 := enemy_by_actor(a150, 7)
	check("R13 tower s150 b-series a7 keeps existing counts_for_clear=false rule", f150_7 != null and not bool(f150_7.get_meta("counts_for_clear", true)) and not f150_7.get_meta("spawn_excluded", false))
	a150.queue_free()

	print("SPAWN_WAVE_CHAIN_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
