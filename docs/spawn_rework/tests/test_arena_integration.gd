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
	print("state scene=", state.get("scene_id"), " stage keys=", state.get("active_stage", {}).keys())
	# ---- scene 4: gate exists, CF trigger shows mode1 a4 same tick; mode3 a3 waits for HP
	var arena := CombatArena.new()
	get_root().add_child(arena)
	arena.load_room(lib, 4, state)
	check("s4 spawn_gate created", arena.spawn_gate != null and arena.spawn_gate.cf_count() == 1)
	var a4 := enemy_by_actor(arena, 4)
	var a8 := enemy_by_actor(arena, 8)
	var a3 := enemy_by_actor(arena, 3)
	check("s4 gate fighters exist", a4 != null and a8 != null and a3 != null)
	check("s4 initial hidden waiting", a4.waiting_for_activation and not a4.visible and a3.waiting_for_activation and not a3.visible)
	check("s4 remaining counts gate fighters", arena.remaining >= 4, "remaining=%d" % arena.remaining)
	check("s4 exit not released before trigger", not arena._exit_released(arena.exits[0]))
	# tick with camera far away: nothing triggers; mode5 a8 becomes visible, mode1 a4 stays hidden
	arena.camera_center = Vector2(5000, 5000)
	arena.tick(Vector2.ZERO)
	check("s4 far tick keeps CF untriggered and shows mode5 a8", not arena.spawn_gate.is_triggered(1) and not a4.visible and a8.visible and not a8.waiting_for_activation)
	# move hero into CF box and camera rect onto box: trigger -> mode1 a4 and mode5 a8 visible same tick
	arena.hero.position = Vector2(965, 429)
	arena.camera_center = Vector2(965, 429)
	arena.tick(Vector2.ZERO)
	check("s4 tick triggers CF1", arena.spawn_gate.is_triggered(1))
	check("s4 CF trigger shows mode1 a4 same tick (pure parent gate)", a4.visible and not a4.waiting_for_activation)
	check("s4 mode3 a3 still hidden while a4 hp > threshold", not a3.visible and a3.waiting_for_activation)
	# moving away from old anchor does not hide mode1 a4 and spawns nothing extra
	arena.hero.position = Vector2(1356, 515)
	arena.camera_center = Vector2(1356, 515)
	arena.tick(Vector2.ZERO)
	check("s4 mode1 a4 stays visible away from spawn anchor", a4.visible and not a4.waiting_for_activation)
	check("s4 mode3 a3 still hidden while a4 hp > threshold (after walk)", not a3.visible)
	# drop a4 hp to threshold 16000 and wait a tick -> a3 shows
	a4.stats.hp = 16000
	arena.tick(Vector2.ZERO)
	check("s4 mode3 a3 shown when a4 hp<=16000", a3.visible and not a3.waiting_for_activation)
	# heal above threshold -> mode3 latch keeps a3 visible
	a4.stats.hp = 16001
	arena.tick(Vector2.ZERO)
	check("s4 mode3 a3 stays visible after target heals to 16001", a3.visible and not a3.waiting_for_activation)
	a4.stats.hp = 16000
	arena.tick(Vector2.ZERO)
	# live snapshot BEFORE killing: v3 stores triggered + only mode3 latch
	var live_snap := arena.snapshot()
	var live_gate = live_snap["spawn_gate"]
	check("s4 live snapshot spawn_gate v3: triggered [1], mode3_latched [3]", int(live_gate.version) == 3 and live_gate.triggered.has(1) and live_gate.closed.is_empty() and live_gate.mode3_latched == [3], str(live_gate))
	# kill all gate children -> CF closes, exit released (needs cleared/remaining too for actual availability but gate-level released)
	for id in [3,4,5,7]:
		var f := enemy_by_actor(arena, id)
		if f != null and not f.dead:
			f.dead = true
			f.stats.hp = 0
	arena.tick(Vector2.ZERO)
	check("s4 CF closed when children dead", arena.spawn_gate.is_closed(1))
	check("s4 exit released after CF closed", arena._exit_released(arena.exits[0]) and arena.spawn_gate.is_released(2))
	# snapshot contains spawn_gate v3
	var snap := arena.snapshot()
	check("s4 snapshot has spawn_gate v3 closed [1], mode3_latched [3]", snap.has("spawn_gate") and int(snap["spawn_gate"].version) == 3 and snap["spawn_gate"].triggered.has(1) and snap["spawn_gate"].closed.has(1) and snap["spawn_gate"].mode3_latched.has(3) and not snap["spawn_gate"].mode3_latched.has(4), str(snap.get("spawn_gate")))
	# restore CLOSED snapshot into fresh arena
	var arena2 := CombatArena.new()
	get_root().add_child(arena2)
	arena2.load_room(lib, 4, state)
	arena2.restore(snap)
	check("s4 restore keeps trigger/closed", arena2.spawn_gate.is_triggered(1) and arena2.spawn_gate.is_closed(1) and arena2.spawn_gate.is_released(2))
	check("s4 restore closed: dead gate fighter hidden, mode5 a8 visible", not enemy_by_actor(arena2, 4).visible and enemy_by_actor(arena2, 8).visible)
	check("s4 restore exit released", arena2._exit_released(arena2.exits[0]))
	# restore LIVE snapshot into fresh arena: visible state resurrects via gate evaluation
	var arena3 := CombatArena.new()
	get_root().add_child(arena3)
	arena3.load_room(lib, 4, state)
	check("s4 fresh arena loads hidden", not enemy_by_actor(arena3, 4).visible and enemy_by_actor(arena3, 4).waiting_for_activation)
	arena3.restore(live_snap)
	check("s4 restore live: trigger kept", arena3.spawn_gate.is_triggered(1) and not arena3.spawn_gate.is_closed(1))
	check("s4 restore live: a4/a3/a8 visible & activated", enemy_by_actor(arena3, 4).visible and enemy_by_actor(arena3, 3).visible and enemy_by_actor(arena3, 8).visible and not enemy_by_actor(arena3, 4).waiting_for_activation and not enemy_by_actor(arena3, 3).waiting_for_activation)
	check("s4 restore live: a5/a7 still hidden", not enemy_by_actor(arena3, 5).visible and not enemy_by_actor(arena3, 7).visible)
	# heal after restore: latched a3 still visible
	enemy_by_actor(arena3, 4).stats.hp = 16001
	arena3.tick(Vector2.ZERO)
	check("s4 restore v3 mode3 a3 stays latched after heal", enemy_by_actor(arena3, 3).visible)
	arena.queue_free(); arena2.queue_free(); arena3.queue_free()

	# ---- scene 14: CF trigger shows mode1 a8 and a9 same tick
	var arena14 := CombatArena.new()
	get_root().add_child(arena14)
	arena14.load_room(lib, 14, state)
	var a14_8 := enemy_by_actor(arena14, 8)
	var a14_9 := enemy_by_actor(arena14, 9)
	var a14_5 := enemy_by_actor(arena14, 5)
	arena14.hero.position = Vector2(5000, 5000)
	arena14.camera_center = Vector2(5000, 5000)
	arena14.tick(Vector2.ZERO)
	check("s14 before CF: CF4 not triggered, mode1 a8/a9 hidden", not arena14.spawn_gate.is_triggered(4) and not a14_8.visible and not a14_9.visible and a14_8.waiting_for_activation and a14_9.waiting_for_activation)
	arena14.hero.position = Vector2(238, 53)
	arena14.camera_center = Vector2(238, 53)
	arena14.tick(Vector2.ZERO)
	check("s14 CF4 triggers at boundary", arena14.spawn_gate.is_triggered(4))
	check("s14 mode1 a8/a9 visible same tick at CF boundary", a14_8.visible and a14_9.visible and not a14_8.waiting_for_activation and not a14_9.waiting_for_activation)
	check("s14 mode3 a5 still hidden", not a14_5.visible)
	arena14.queue_free()

	# ---- scene 9: mode2 a3 boundary show, leave hides, re-enter shows; mode3 death unlock
	var arena9 := CombatArena.new()
	get_root().add_child(arena9)
	arena9.load_room(lib, 9, state)
	var a9_3 := enemy_by_actor(arena9, 3)
	var a9_4 := enemy_by_actor(arena9, 4)
	var a9_5 := enemy_by_actor(arena9, 5)
	var a9_20 := enemy_by_actor(arena9, 20)
	arena9.camera_center = Vector2(300, 500)
	arena9.hero.position = Vector2(300, 500)
	arena9.tick(Vector2.ZERO)
	check("s9 CF2 triggers; mode2 a3/a4/a15 stay hidden; mode5 a20 visible", arena9.spawn_gate.is_triggered(2) and not a9_3.visible and not a9_4.visible and a9_20.visible)
	arena9.hero.position = Vector2(651, 400)
	arena9.camera_center = Vector2(651, 400)
	arena9.tick(Vector2.ZERO)
	check("s9 mode2 a3 shown at box corner (651,400)", a9_3.visible and not a9_3.waiting_for_activation)
	arena9.hero.position = Vector2(650, 400)
	arena9.camera_center = Vector2(650, 400)
	arena9.tick(Vector2.ZERO)
	check("s9 mode2 a3 hidden after leaving box to (650,400)", not a9_3.visible and a9_3.waiting_for_activation)
	arena9.hero.position = Vector2(682, 500)
	arena9.camera_center = Vector2(682, 500)
	arena9.tick(Vector2.ZERO)
	check("s9 overlapping mode2 a3/a4 both shown at (682,500)", a9_3.visible and a9_4.visible)
	a9_3.dead = true
	a9_3.stats.hp = 0
	arena9.tick(Vector2.ZERO)
	check("s9 mode3 a5 shown when target a3 dies", a9_5.visible and not a9_5.waiting_for_activation)
	arena9.queue_free()

	# ---- scene 90: remaining excludes hidden orphan a5 (formerly counted)
	var lib2 := LegacyLibrary.new()
	lib2.load_tables()
	var arena90 := CombatArena.new()
	get_root().add_child(arena90)
	var sc90: Variant = lib2.read_json("scenes/90.json")
	var hidden_ids: Array = []
	var sc90rt := SpawnGate.find_scene(lib2, 90)
	for e in sc90rt["enemies"]:
		var ai := int(e["actor_index"])
		var ro := str(e.get("runtime_override", "none"))
		if ro == "hidden_orphan" or ro == "dead_hidden":
			hidden_ids.append(ai)
	check("s90 has hidden orphan ids", hidden_ids.size() > 0, str(hidden_ids))
	arena90.load_room(lib2, 90, state)
	check("s90 spawn_gate created", arena90.spawn_gate != null)
	for hid in hidden_ids:
		var hf := enemy_by_actor(arena90, hid)
		check("s90 hidden orphan %d not counted for clear" % hid, hf != null and hf.get_meta("counts_for_clear", true) == false and hf.waiting_for_activation and not hf.visible)
	var counted := 0
	for f in arena90.fighters:
		if not f.hero_controlled and f.get_meta("counts_for_clear", false):
			counted += 1
	check("s90 remaining == counted enemies", arena90.remaining == counted, "remaining=%d counted=%d" % [arena90.remaining, counted])
	arena90.queue_free()

	# ---- scene 296: dual_gated kids hidden until dual parent + target dead
	var arena296 := CombatArena.new()
	get_root().add_child(arena296)
	arena296.load_room(lib, 296, state)
	arena296.camera_center = Vector2(0, 0)
	arena296.tick(Vector2.ZERO)
	arena296.hero.position = Vector2(700, 400)
	arena296.camera_center = Vector2(700, 400)
	arena296.tick(Vector2.ZERO)
	var a9 := enemy_by_actor(arena296, 9)
	var a10 := enemy_by_actor(arena296, 10)
	check("s296 dual_gated hidden initially", a9 != null and a10 != null and a9.waiting_for_activation and not a9.visible and not a10.visible)
	enemy_by_actor(arena296, 4).dead = true
	enemy_by_actor(arena296, 4).stats.hp = 0
	arena296.tick(Vector2.ZERO)
	check("s296 dual kids hidden while target a6 alive", not a9.visible)
	enemy_by_actor(arena296, 6).dead = true
	enemy_by_actor(arena296, 6).stats.hp = 0
	arena296.tick(Vector2.ZERO)
	check("s296 dual kids visible once a4 and a6 dead", a9.visible and a10.visible)
	arena296.queue_free()

	# ---- gate skip decisions (special stages covered via SpawnGate.applies in unit tests)
	check("s239 kind boss_rush skips gate", not SpawnGate.applies(lib, 239, {"flags": 4}, {"hero": 2, "active_stage": {"id": 13, "kind": "boss_rush"}}, {}))
	check("s220 training skips gate", not SpawnGate.applies(lib, 220, {"flags": 4}, state, {}))
	check("s318 ending skips gate", not SpawnGate.applies(lib, 318, {"flags": 4}, state, {}))

	# ---- save validator integration (_combat) + legacy snapshot versions
	var sv = SaveValidator.new(lib)
	var s4 := state.duplicate(true)
	s4["scene_id"] = 4
	s4["map_id"] = 4
	var no_gate_msg: String = sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0"}, 4, s4)
	check("validator requires spawn_gate on gate scene", no_gate_msg == "出怪门控检查点缺失。", no_gate_msg)
	var bad_gate := {"version": 4, "triggered": [], "closed": [], "mode3_latched": []}
	var bad_msg: String = sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": bad_gate}, 4, s4)
	check("validator rejects bad spawn_gate snapshot", bad_msg != "" and bad_msg != "出怪门控检查点缺失。", bad_msg)
	var ok_msg: String = sv._combat(live_snap, 4, s4)
	check("validator accepts real live snapshot v3 with spawn_gate", ok_msg == "", ok_msg)
	var v2_msg: String = sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": {"version": 2, "triggered": [1], "closed": [], "spawned": [3, 4, 8]}}, 4, s4)
	check("validator accepts legacy v2 snapshot", v2_msg == "", v2_msg)
	var v1_msg: String = sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": {"version": 1, "triggered": [1], "closed": []}}, 4, s4)
	check("validator accepts legacy v1 snapshot", v1_msg == "", v1_msg)
	var town_state := state.duplicate(true)
	town_state["scene_id"] = 2
	town_state["map_id"] = 2
	var town_msg: String = sv._combat({"scene": 2, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": {"version": 1, "triggered": [], "closed": []}}, 2, town_state)
	check("validator rejects spawn_gate on non-gate scene", town_msg == "出怪门控场景无效。", town_msg)
	check("validator accepts non-gate scene without spawn_gate", sv._combat({}, 2, town_state) == "", sv._combat({}, 2, town_state))
	check("validate_snapshot accepts legal s4 gate v1", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [1], "closed": []}) == "")
	check("validate_snapshot accepts legal s4 gate v2", SpawnGate.validate_snapshot(lib, 4, {"version": 2, "triggered": [1], "closed": [], "spawned": [3, 4, 8]}) == "")
	check("validate_snapshot accepts legal s4 gate v3", SpawnGate.validate_snapshot(lib, 4, {"version": 3, "triggered": [1], "closed": [], "mode3_latched": [3]}) == "")
	check("validate_snapshot rejects bad version v4", SpawnGate.validate_snapshot(lib, 4, {"version": 4, "triggered": [], "closed": [], "mode3_latched": []}) != "")
	check("validate_snapshot rejects closed without trigger", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [], "closed": [1]}) != "")
	check("validate_snapshot rejects unknown key", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [], "closed": [], "x": 1}) != "")
	check("validate_snapshot rejects duplicate trigger", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [1, 1], "closed": []}) != "")
	check("validate_snapshot rejects non-array", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": "x", "closed": []}) != "")
	check("validate_snapshot rejects bool version", SpawnGate.validate_snapshot(lib, 4, {"version": true, "triggered": [], "closed": []}) != "")

	print("ARENA_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)