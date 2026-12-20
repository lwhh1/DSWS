extends SceneTree
## Round 14：真实 CombatArena headless 验证 CF raw[23] 后继链式武装/波次（头武装→清完才武装后继→后继仍需自身几何）。
## 覆盖：s111（1→8→9）、镇妖塔 s148（8→7→6→4）与 s157（7→6→5→1 + CF1 内 mode1→mode3→mode3 链）。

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

	# ================= Round 14 链式波次：s111 万妖洞1（CF 1->8->9，8 怪） =================
	var s111_state := state.duplicate(true)
	s111_state["active_stage"] = {"id": 16, "quest_id": 0}
	var a111 := CombatArena.new()
	get_root().add_child(a111)
	a111.load_room(lib, 111, s111_state, Vector2(134, 525))
	var g111 = a111.spawn_gate
	check("R14 s111 gate exists, owner gate OFF, chain head CF1 only armed, remaining 8", g111 != null and not g111.cf_hero_owner_gate and SpawnGate.CF_HERO_OWNER_GATE_DEFAULT == false and g111.chain_head_ids() == [1] and g111.is_armed(1) and not g111.is_armed(8) and not g111.is_armed(9) and a111.remaining == 8, "remaining=%d" % a111.remaining)
	check("R14 s111 all 8 monsters count for clear", not bool(enemy_by_actor(a111, 5).get_meta("spawn_excluded", false)) and bool(enemy_by_actor(a111, 5).get_meta("counts_for_clear", false)) and bool(enemy_by_actor(a111, 12).get_meta("counts_for_clear", false)))
	a111.camera_center = a111.hero.position
	a111.tick(Vector2.ZERO)
	check("R14 s111 frame0 entry grace suspended; no CF triggered, no wave visible, remaining 8", not g111.is_entry_armed() and not g111.is_triggered(1) and not g111.is_triggered(8) and not g111.is_triggered(9) and a111.remaining == 8 and not enemy_by_actor(a111, 5).visible and not enemy_by_actor(a111, 7).visible and not enemy_by_actor(a111, 12).visible)
	# 走入房间 96px -> 仅链头 CF1 按几何触发；CF8/CF9 未武装
	a111.hero.position = Vector2(300, 525)
	a111.camera_center = a111.hero.position
	a111.tick(Vector2.ZERO)
	check("R14 s111 96px: only chain head CF1 triggers; CF8/CF9 unarmed and untriggered", g111.is_entry_armed() and g111.is_triggered(1) and not g111.is_armed(8) and not g111.is_triggered(8) and not g111.is_triggered(9))
	check("R14 s111 CF1 children are mode2 a5/a6 outside own box -> hidden; CF8/9 children hidden", not enemy_by_actor(a111, 5).visible and not enemy_by_actor(a111, 6).visible and not enemy_by_actor(a111, 7).visible and not enemy_by_actor(a111, 10).visible and not enemy_by_actor(a111, 12).visible)
	# 进入 mode2 a5/a6 各自触发框 -> 显形并锁存
	a111.hero.position = Vector2(812, 475)
	a111.camera_center = a111.hero.position
	a111.tick(Vector2.ZERO)
	check("R14 s111 mode2 a5 shows in its own box (CF1 triggered)", enemy_by_actor(a111, 5).visible)
	a111.hero.position = Vector2(813, 538)
	a111.camera_center = a111.hero.position
	a111.tick(Vector2.ZERO)
	check("R14 s111 mode2 a6 shows in its own box (CF1 triggered)", enemy_by_actor(a111, 6).visible)
	# 杀 a5/a6 -> CF1 关闭并武装 CF8；关门当 tick A 已跑完，下一 tick CF8 才按几何触发
	kill_and_tick(a111, 5)
	check("R14 s111 a5 dead/a6 alive: CF1 stays open, CF8 still unarmed", not g111.is_closed(1) and not g111.is_armed(8) and a111.remaining == 7, "remaining=%d" % a111.remaining)
	kill_and_tick(a111, 6)
	check("R14 s111 CF1 children dead: CF1 closes and arms CF8; CF8 not triggered same tick, room uncleared", g111.is_closed(1) and g111.is_armed(8) and not g111.is_triggered(8) and a111.remaining == 6 and not a111.cleared and not a111.exits_available(), "remaining=%d" % a111.remaining)
	a111.tick(Vector2.ZERO)
	check("R14 s111 next tick armed CF8 triggers by hero point; mode1 a7/a10/a11 show; CF9 still unarmed", g111.is_triggered(8) and not g111.is_armed(9) and not g111.is_triggered(9) and enemy_by_actor(a111, 7).visible and enemy_by_actor(a111, 10).visible and enemy_by_actor(a111, 11).visible and not enemy_by_actor(a111, 12).visible, "remaining=%d" % a111.remaining)
	# 杀 CF8 的 3 只 -> CF8 关闭并武装 CF9（持有出口槽15）
	for aid in [7, 10, 11]:
		kill_and_tick(a111, aid)
	check("R14 s111 CF8 children dead: CF8 closes and arms CF9; exit still gated, remaining 3, uncleared", g111.is_closed(8) and g111.is_armed(9) and not g111.is_triggered(9) and not g111.is_exit_released(15) and a111.remaining == 3 and not a111.cleared and not a111.exits_available(), "remaining=%d" % a111.remaining)
	a111.tick(Vector2.ZERO)
	check("R14 s111 next tick armed CF9 triggers; mode1 a12/a13/a14 show; exit not yet released while they alive", g111.is_triggered(9) and not g111.is_closed(9) and enemy_by_actor(a111, 12).visible and enemy_by_actor(a111, 13).visible and enemy_by_actor(a111, 14).visible and not a111.cleared and not a111.exits_available(), "remaining=%d" % a111.remaining)
	for aid in [12, 13, 14]:
		kill_and_tick(a111, aid)
	check("R14 s111 all 8 killed: remaining 0, cleared, CF1/8/9 closed, exit15 released and available", a111.remaining == 0 and a111.cleared and g111.is_closed(1) and g111.is_closed(8) and g111.is_closed(9) and g111.is_exit_released(15) and a111.exits_available(), "remaining=%d cleared=%s" % [a111.remaining, str(a111.cleared)])
	a111.queue_free()

	# ================= 镇妖塔 4 CF 链：s148（CF 8->7->6->4，共 22 只） =================
	var tower_state := state.duplicate(true)
	tower_state["active_stage"] = {"id": 1003, "quest_id": 92, "kind": "tower"}
	var a148 := CombatArena.new()
	get_root().add_child(a148)
	a148.load_room(lib, 148, tower_state, Vector2(161, 574))
	var g148 = a148.spawn_gate
	check("R14 tower s148 gate exists, default OFF, chain head CF8 only armed, remaining 22", g148 != null and not g148.cf_hero_owner_gate and g148.chain_head_ids() == [8] and g148.is_armed(8) and not g148.is_armed(7) and not g148.is_armed(6) and not g148.is_armed(4) and a148.remaining == 22, "remaining=%d" % a148.remaining)
	a148.camera_center = a148.hero.position
	a148.tick(Vector2.ZERO)
	check("R14 tower s148 frame0 suspended; no CF triggered", not g148.is_entry_armed() and not g148.is_triggered(4) and not g148.is_triggered(6) and not g148.is_triggered(7) and not g148.is_triggered(8))
	a148.hero.position = Vector2(257, 574)
	a148.camera_center = a148.hero.position
	a148.tick(Vector2.ZERO)
	check("R14 tower s148 96px: only head CF8 triggers; CF7/6/4 unarmed", g148.is_entry_armed() and g148.is_triggered(8) and not g148.is_armed(7) and not g148.is_triggered(7) and not g148.is_triggered(6) and not g148.is_triggered(4))
	var s148_w1 := true
	for aid in [10, 11, 17, 29, 30]:
		var f := enemy_by_actor(a148, aid)
		if f == null or not f.visible or f.waiting_for_activation:
			s148_w1 = false
	check("R14 tower s148 wave1 CF8 children (5) visible; later CF groups hidden", s148_w1 and not enemy_by_actor(a148, 14).visible and not enemy_by_actor(a148, 9).visible and not enemy_by_actor(a148, 12).visible, "remaining=%d" % a148.remaining)
	for aid in [10, 11, 17, 29, 30]:
		kill_and_tick(a148, aid)
	check("R14 tower s148 CF8 dead: CF8 closes arms CF7; remaining 17, uncleared, exit gated", g148.is_closed(8) and g148.is_armed(7) and not g148.is_triggered(7) and a148.remaining == 17 and not a148.cleared and not a148.exits_available(), "remaining=%d" % a148.remaining)
	a148.tick(Vector2.ZERO)
	var s148_w2 := true
	for aid in [9, 13, 15, 18, 19, 20, 22, 23]:
		var f2 := enemy_by_actor(a148, aid)
		if f2 == null or not f2.visible or f2.waiting_for_activation:
			s148_w2 = false
	check("R14 tower s148 next tick CF7 triggers; wave2 (8) visible; CF6/CF4 still unarmed", g148.is_triggered(7) and s148_w2 and not g148.is_armed(6) and not g148.is_triggered(6) and not g148.is_triggered(4), "remaining=%d" % a148.remaining)
	for aid in [9, 13, 15, 18, 19, 20, 22, 23]:
		kill_and_tick(a148, aid)
	check("R14 tower s148 CF7 dead: CF7 closes arms CF6; remaining 9, uncleared, exit gated", g148.is_closed(7) and g148.is_armed(6) and not g148.is_triggered(6) and a148.remaining == 9 and not a148.cleared and not a148.exits_available(), "remaining=%d" % a148.remaining)
	a148.tick(Vector2.ZERO)
	var s148_w3 := true
	for aid in [14, 16, 24, 25, 27, 28]:
		var f3 := enemy_by_actor(a148, aid)
		if f3 == null or not f3.visible or f3.waiting_for_activation:
			s148_w3 = false
	check("R14 tower s148 next tick CF6 triggers; wave3 (6) visible; CF4 tail still unarmed", g148.is_triggered(6) and s148_w3 and not g148.is_armed(4) and not g148.is_triggered(4), "remaining=%d" % a148.remaining)
	for aid in [14, 16, 24, 25, 27, 28]:
		kill_and_tick(a148, aid)
	check("R14 tower s148 CF6 dead: CF6 closes arms CF4; remaining 3, uncleared, exit5 gated", g148.is_closed(6) and g148.is_armed(4) and not g148.is_triggered(4) and not g148.is_exit_released(5) and a148.remaining == 3 and not a148.cleared and not a148.exits_available(), "remaining=%d" % a148.remaining)
	a148.tick(Vector2.ZERO)
	check("R14 tower s148 next tick armed CF4 triggers; its 3 children a12/a21/a26 visible; remaining 3 uncleared", g148.is_triggered(4) and enemy_by_actor(a148, 12).visible and enemy_by_actor(a148, 21).visible and enemy_by_actor(a148, 26).visible and a148.remaining == 3 and not a148.cleared and not a148.exits_available(), "remaining=%d" % a148.remaining)
	for aid in [12, 21, 26]:
		kill_and_tick(a148, aid)
	check("R14 tower s148 all 22 killed: remaining 0, cleared, all CFs closed, exit5 released/available", a148.remaining == 0 and a148.cleared and a148.exits_available() and g148.is_closed(8) and g148.is_closed(7) and g148.is_closed(6) and g148.is_closed(4) and g148.is_exit_released(5), "remaining=%d" % a148.remaining)
	a148.queue_free()

	# ================= 镇妖塔链式判定：s157（CF 7->6->5->1；CF1 内模式链 a4 死->a3，a3 死->a28-31） =================
	var a157 := CombatArena.new()
	get_root().add_child(a157)
	a157.load_room(lib, 157, tower_state, Vector2(186, 557))
	var g157 = a157.spawn_gate
	check("R14 tower s157 gate exists, default OFF, chain head CF7 only armed, remaining 25", g157 != null and not g157.cf_hero_owner_gate and g157.chain_head_ids() == [7] and g157.is_armed(7) and not g157.is_armed(6) and not g157.is_armed(5) and not g157.is_armed(1) and a157.remaining == 25, "remaining=%d" % a157.remaining)
	a157.camera_center = a157.hero.position
	a157.tick(Vector2.ZERO)
	check("R14 tower s157 frame0 suspended", not g157.is_entry_armed() and not g157.is_triggered(7) and not g157.is_triggered(1))
	a157.hero.position = Vector2(282, 557)
	a157.camera_center = a157.hero.position
	a157.tick(Vector2.ZERO)
	check("R14 tower s157 96px: only head CF7 triggers; CF6/5/1 unarmed", g157.is_entry_armed() and g157.is_triggered(7) and not g157.is_armed(6) and not g157.is_triggered(6) and not g157.is_triggered(5) and not g157.is_triggered(1))
	check("R14 tower s157 wave1 CF7 children a12/a13/a14 visible; CF6/5/1 children hidden", enemy_by_actor(a157, 12).visible and enemy_by_actor(a157, 13).visible and enemy_by_actor(a157, 14).visible and not enemy_by_actor(a157, 8).visible and not enemy_by_actor(a157, 17).visible and not enemy_by_actor(a157, 4).visible, "remaining=%d" % a157.remaining)
	for aid in [12, 13, 14]:
		kill_and_tick(a157, aid)
	check("R14 tower s157 CF7 dead: CF7 closes arms CF6; remaining 22, uncleared, exit gated", g157.is_closed(7) and g157.is_armed(6) and not g157.is_triggered(6) and a157.remaining == 22 and not a157.cleared and not a157.exits_available(), "remaining=%d" % a157.remaining)
	a157.tick(Vector2.ZERO)
	var s157_w2 := true
	for aid in [8, 9, 10, 11, 15, 16]:
		var f2b := enemy_by_actor(a157, aid)
		if f2b == null or not f2b.visible or f2b.waiting_for_activation:
			s157_w2 = false
	check("R14 tower s157 next tick CF6 triggers; wave2 (6) visible; CF5/1 still unarmed", g157.is_triggered(6) and s157_w2 and not g157.is_armed(5) and not g157.is_triggered(5) and not g157.is_triggered(1), "remaining=%d" % a157.remaining)
	for aid in [8, 9, 10, 11, 15, 16]:
		kill_and_tick(a157, aid)
	check("R14 tower s157 CF6 dead: CF6 closes arms CF5; remaining 16, uncleared, exit gated", g157.is_closed(6) and g157.is_armed(5) and not g157.is_triggered(5) and a157.remaining == 16 and not a157.cleared and not a157.exits_available(), "remaining=%d" % a157.remaining)
	a157.tick(Vector2.ZERO)
	var s157_w3 := true
	for aid in [17, 18, 19, 20, 21, 22]:
		var f3b := enemy_by_actor(a157, aid)
		if f3b == null or not f3b.visible or f3b.waiting_for_activation:
			s157_w3 = false
	check("R14 tower s157 next tick CF5 triggers; wave3 (6) visible; CF1 tail still unarmed", g157.is_triggered(5) and s157_w3 and not g157.is_armed(1) and not g157.is_triggered(1), "remaining=%d" % a157.remaining)
	for aid in [17, 18, 19, 20, 21, 22]:
		kill_and_tick(a157, aid)
	check("R14 tower s157 CF5 dead: CF5 closes arms CF1; remaining 10, uncleared, exit2 gated", g157.is_closed(5) and g157.is_armed(1) and not g157.is_triggered(1) and not g157.is_exit_released(2) and a157.remaining == 10 and not a157.cleared and not a157.exits_available(), "remaining=%d" % a157.remaining)
	a157.tick(Vector2.ZERO)
	check("R14 tower s157 next tick CF1 triggers; mode1 a4/a23-26 visible; mode3 a3/a28-31 hidden", g157.is_triggered(1) and enemy_by_actor(a157, 4).visible and enemy_by_actor(a157, 23).visible and enemy_by_actor(a157, 24).visible and enemy_by_actor(a157, 25).visible and enemy_by_actor(a157, 26).visible and not enemy_by_actor(a157, 3).visible and not enemy_by_actor(a157, 28).visible and not enemy_by_actor(a157, 31).visible, "remaining=%d" % a157.remaining)
	# 杀 a4：模式链第2波 a3 出现
	kill_and_tick(a157, 4)
	check("R14 tower s157 CF1 mode-chain wave2 a3 appears after a4 dies", enemy_by_actor(a157, 3).visible and not enemy_by_actor(a157, 3).waiting_for_activation)
	# 杀 a3：模式链第3波 a28/a29/a30/a31 出现
	kill_and_tick(a157, 3)
	var s157_wave3 := true
	for aid in [28, 29, 30, 31]:
		var f3c := enemy_by_actor(a157, aid)
		if f3c == null or not f3c.visible or f3c.waiting_for_activation:
			s157_wave3 = false
	check("R14 tower s157 CF1 mode-chain wave3 a28-a31 appear after a3 dies", s157_wave3, "remaining=%d" % a157.remaining)
	# 杀 CF1 其余 mode1：还剩 a28-31 -> CF1 未关、出口未放、不得过关
	for aid in [23, 24, 25, 26]:
		kill_and_tick(a157, aid)
	check("R14 tower s157 CF1 still open with 4 children alive: remaining 4, uncleared, exit2 still gated", not g157.is_closed(1) and not g157.is_exit_released(2) and a157.remaining == 4 and not a157.cleared and not a157.exits_available(), "remaining=%d" % a157.remaining)
	# 杀完 CF1 最后 4 只 -> CF1 关闭释放出口2；全部 CF 已关、0 怪 -> cleared/出口可用
	for aid in [28, 29, 30, 31]:
		kill_and_tick(a157, aid)
	check("R14 tower s157 all 25 killed: remaining 0, cleared, all CFs closed, exit2 released and available", a157.remaining == 0 and a157.cleared and g157.is_closed(7) and g157.is_closed(6) and g157.is_closed(5) and g157.is_closed(1) and g157.is_exit_released(2) and a157.exits_available(), "remaining=%d" % a157.remaining)
	a157.queue_free()

	# ================= 共享出口不提前过关：s75 封禅台1（CF 1->15->16；出口14 同时挂 CF1 头与 CF16 尾） =================
	var a75 := CombatArena.new()
	get_root().add_child(a75)
	a75.load_room(lib, 75, state.duplicate(true), Vector2(500, 500))
	if a75.spawn_gate != null:
		a75.spawn_gate.set_entry_grace_distance(0.0)
		a75.spawn_gate.begin_entry(a75.hero.position)
	a75.hero.position = Vector2(500, 500)
	a75.camera_center = a75.hero.position
	a75.tick(Vector2.ZERO)
	var g75 = a75.spawn_gate
	check("R14 s75 shared exit14 chain head CF1 only armed, remaining 9", g75 != null and g75.chain_head_ids() == [1] and g75.is_armed(1) and not g75.is_armed(15) and not g75.is_armed(16) and a75.remaining == 9, "remaining=%d" % a75.remaining)
	check("R14 s75 CF1 triggers; CF15/CF16 unarmed/hidden", g75.is_triggered(1) and not g75.is_triggered(15) and not g75.is_triggered(16) and enemy_by_actor(a75, 5).visible and not enemy_by_actor(a75, 4).visible and not enemy_by_actor(a75, 3).visible)
	for aid in [5, 17]:
		kill_and_tick(a75, aid)
	check("R14 s75 CF1 closes arms CF15: exit14 predicate released but room NOT cleared/exits unavailable/portal hidden while later CFs alive", g75.is_closed(1) and g75.is_armed(15) and g75.is_exit_released(14) and a75.remaining == 7 and not a75.cleared and not a75.exits_available() and (a75.exits.is_empty() or a75.exits[0].art == null or not a75.exits[0].art.visible), "remaining=%d" % a75.remaining)
	a75.tick(Vector2.ZERO)
	check("R14 s75 armed CF15 triggers next tick; children a4/a6/a18 show; CF16 still unarmed", g75.is_triggered(15) and not g75.is_armed(16) and enemy_by_actor(a75, 4).visible and enemy_by_actor(a75, 6).visible and enemy_by_actor(a75, 18).visible and not enemy_by_actor(a75, 3).visible, "remaining=%d" % a75.remaining)
	for aid in [4, 6, 18]:
		kill_and_tick(a75, aid)
	check("R14 s75 CF15 closes arms CF16: remaining 4, still NOT cleared/exits unavailable/portal hidden (shared exit14 must not allow early pass)", g75.is_closed(15) and g75.is_armed(16) and not g75.is_triggered(16) and a75.remaining == 4 and not a75.cleared and not a75.exits_available() and (a75.exits.is_empty() or a75.exits[0].art == null or not a75.exits[0].art.visible), "remaining=%d" % a75.remaining)
	a75.tick(Vector2.ZERO)
	check("R14 s75 armed CF16 triggers next tick; children a3/a7/a8/a9 show", g75.is_triggered(16) and enemy_by_actor(a75, 3).visible and enemy_by_actor(a75, 7).visible and enemy_by_actor(a75, 8).visible and enemy_by_actor(a75, 9).visible and a75.remaining == 4 and not a75.cleared, "remaining=%d" % a75.remaining)
	for aid in [3, 7, 8, 9]:
		kill_and_tick(a75, aid)
	check("R14 s75 all 9 killed: remaining 0, cleared, CF1/15/16 closed, exit14 available and portal visible", a75.remaining == 0 and a75.cleared and g75.is_closed(1) and g75.is_closed(15) and g75.is_closed(16) and a75.exits_available() and (a75.exits.is_empty() or a75.exits[0].art == null or a75.exits[0].art.visible), "remaining=%d cleared=%s" % [a75.remaining, str(a75.cleared)])
	a75.queue_free()

	# ================= 环回 no-op 不复活：s158 镇妖塔（CF 4->3->2->3 环；出口1 挂 CF2） =================
	var a158 := CombatArena.new()
	get_root().add_child(a158)
	a158.load_room(lib, 158, tower_state, Vector2(500, 400))
	if a158.spawn_gate != null:
		a158.spawn_gate.set_entry_grace_distance(0.0)
		a158.spawn_gate.begin_entry(a158.hero.position)
	a158.hero.position = Vector2(500, 400)
	a158.camera_center = a158.hero.position
	a158.tick(Vector2.ZERO)
	var g158 = a158.spawn_gate
	check("R14 tower s158 ring head CF4 only armed; next CF3->CF2->CF3 cycle kept; remaining 20", g158 != null and g158.chain_head_ids() == [4] and g158.is_armed(4) and not g158.is_armed(3) and not g158.is_armed(2) and g158.next_cf_of(4) == 3 and g158.next_cf_of(3) == 2 and g158.next_cf_of(2) == 3 and a158.remaining == 20, "remaining=%d" % a158.remaining)
	check("R14 tower s158 CF4 triggers; children 5/6/9/10 visible; CF3/CF2 children hidden", g158.is_triggered(4) and enemy_by_actor(a158, 5).visible and enemy_by_actor(a158, 6).visible and enemy_by_actor(a158, 9).visible and enemy_by_actor(a158, 10).visible and not enemy_by_actor(a158, 7).visible and not enemy_by_actor(a158, 8).visible)
	for aid in [5, 6, 9, 10]:
		kill_and_tick(a158, aid)
	check("R14 tower s158 CF4 closes arms CF3; remaining 16 uncleared", g158.is_closed(4) and g158.is_armed(3) and not g158.is_triggered(3) and a158.remaining == 16 and not a158.cleared and not a158.exits_available(), "remaining=%d" % a158.remaining)
	a158.tick(Vector2.ZERO)
	var s158_w2 := true
	for aid in [7, 11, 12, 13, 14, 15, 16, 17]:
		var f158b := enemy_by_actor(a158, aid)
		if f158b == null or not f158b.visible or f158b.waiting_for_activation:
			s158_w2 = false
	check("R14 tower s158 next tick CF3 triggers; wave2 (8) visible; CF2 tail still unarmed", g158.is_triggered(3) and s158_w2 and not g158.is_armed(2) and not g158.is_triggered(2), "remaining=%d" % a158.remaining)
	for aid in [7, 11, 12, 13, 14, 15, 16, 17]:
		kill_and_tick(a158, aid)
	check("R14 tower s158 CF3 closes arms CF2; remaining 8 uncleared, exit1 gated", g158.is_closed(3) and g158.is_armed(2) and not g158.is_triggered(2) and not g158.is_exit_released(1) and a158.remaining == 8 and not a158.cleared and not a158.exits_available(), "remaining=%d" % a158.remaining)
	a158.tick(Vector2.ZERO)
	var s158_w3 := true
	for aid in [8, 18, 19, 20, 21, 22, 23, 24]:
		var f158c := enemy_by_actor(a158, aid)
		if f158c == null or not f158c.visible or f158c.waiting_for_activation:
			s158_w3 = false
	check("R14 tower s158 next tick CF2 triggers; wave3 (8) visible; remaining 8 uncleared", g158.is_triggered(2) and s158_w3 and a158.remaining == 8 and not a158.cleared and not a158.exits_available(), "remaining=%d" % a158.remaining)
	for aid in [8, 18, 19, 20, 21, 22, 23, 24]:
		kill_and_tick(a158, aid)
	check("R14 tower s158 all 20 killed: CF4/3/2 closed, exit1 released, remaining 0, cleared, exits available (ring re-arm CF3 no-op)", a158.remaining == 0 and a158.cleared and g158.is_closed(4) and g158.is_closed(3) and g158.is_closed(2) and g158.is_exit_released(1) and a158.exits_available(), "remaining=%d" % a158.remaining)
	var s158_snap_after: Dictionary = g158.snapshot()
	var hp158f := {}; var dead158f := {}
	for ff158 in a158.fighters:
		if not ff158.hero_controlled:
			hp158f[ff158.editor_id] = int(ff158.stats.hp)
			dead158f[ff158.editor_id] = ff158.dead
	var ev158_extra: Dictionary = g158.evaluate(a158.hero.position, Rect2(-5000, -5000, 1280, 720), hp158f, dead158f, false)
	check("R14 tower s158 extra evaluates after ring closure: snapshot unchanged, no show, all CFs stay closed", g158.snapshot() == s158_snap_after and ev158_extra["show"].is_empty() and g158.is_closed(4) and g158.is_closed(3) and g158.is_closed(2) and a158.remaining == 0)
	a158.queue_free()

	# ================= 既有非 e 前缀怪不计数规则保持不变（s150/a7 bHeiwuchang） =================
	var a150 := CombatArena.new()
	get_root().add_child(a150)
	a150.load_room(lib, 150, tower_state, Vector2(154, 595))
	var f150_7 := enemy_by_actor(a150, 7)
	check("R13 tower s150 b-series a7 keeps existing counts_for_clear=false rule", f150_7 != null and not bool(f150_7.get_meta("counts_for_clear", true)) and not f150_7.get_meta("spawn_excluded", false))
	a150.queue_free()

	print("SPAWN_WAVE_CHAIN_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
