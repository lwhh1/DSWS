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
	# ---- scene 4: gate exists, mode1 enemies hidden + waiting, mode5 visible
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
	# tick with camera far away: nothing triggers; mode5 a8 becomes visible, mode1 stays hidden
	arena.camera_center = Vector2(5000, 5000)
	arena.tick(Vector2.ZERO)
	check("s4 far tick keeps a4 hidden and shows mode5 a8", not arena.spawn_gate.is_triggered(1) and not a4.visible and a8.visible and not a8.waiting_for_activation)
	# move hero into CF box and camera rect onto box: trigger
	arena.hero.position = Vector2(965, 429)
	arena.camera_center = Vector2(965, 429)
	arena.tick(Vector2.ZERO)
	check("s4 tick triggers CF1", arena.spawn_gate.is_triggered(1))
	check("s4 CF trigger alone does not show mode1 a4", not a4.visible and a4.waiting_for_activation)
	# walk to a4's own trigger zone (anchor 1356,515) -> only a4 shows
	arena.hero.position = Vector2(1356, 515)
	arena.camera_center = Vector2(1356, 515)
	arena.tick(Vector2.ZERO)
	check("s4 mode1 a4 shown in own trigger zone", a4.visible and not a4.waiting_for_activation)
	check("s4 mode3 a3 still hidden while a4 hp > threshold", not a3.visible)
	# drop a4 hp below threshold 16000 and wait a tick -> a3 shows
	a4.stats.hp = 16000
	arena.tick(Vector2.ZERO)
	check("s4 mode3 a3 shown when a4 hp<=16000", a3.visible and not a3.waiting_for_activation)
	# live snapshot BEFORE killing: restore must bring back visible waiting state
	var live_snap := arena.snapshot()
	# kill all gate children -> CF closes, exit released (needs cleared/remaining too for actual availability but gate-level released)
	for id in [3,4,5,7]:
		var f := enemy_by_actor(arena, id)
		if f != null and not f.dead:
			f.dead = true
			f.stats.hp = 0
	arena.tick(Vector2.ZERO)
	check("s4 CF closed when children dead", arena.spawn_gate.is_closed(1))
	check("s4 exit released after CF closed", arena._exit_released(arena.exits[0]) and arena.spawn_gate.is_released(2))
	# snapshot contains spawn_gate
	var snap := arena.snapshot()
	check("s4 snapshot has spawn_gate", snap.has("spawn_gate") and snap["spawn_gate"].version == 2 and snap["spawn_gate"].triggered.has(1) and snap["spawn_gate"].closed.has(1) and snap["spawn_gate"].spawned.has(4) and snap["spawn_gate"].spawned.has(3), str(snap.get("spawn_gate")))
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
	arena.queue_free(); arena2.queue_free(); arena3.queue_free()

	# ---- scene 90: remaining excludes hidden orphan a5 (formerly counted)
	var lib2 := LegacyLibrary.new()
	lib2.load_tables()
	var arena90 := CombatArena.new()
	get_root().add_child(arena90)
	var sc90: Variant = lib2.read_json("scenes/90.json")
	var expected_visible_count := 0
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
	# compare remaining vs total counted enemies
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

	# ---- save validator integration (_combat)
	var sv = SaveValidator.new(lib)
	var s4 := state.duplicate(true)
	s4["scene_id"] = 4
	s4["map_id"] = 4
	var no_gate_msg: String = sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0"}, 4, s4)
	check("validator requires spawn_gate on gate scene", no_gate_msg == "出怪门控检查点缺失。", no_gate_msg)
	var bad_gate := {"version": 3, "triggered": [], "closed": [], "spawned": []}
	var bad_msg: String = sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": bad_gate}, 4, s4)
	check("validator rejects bad spawn_gate snapshot", bad_msg != "" and bad_msg != "出怪门控检查点缺失。", bad_msg)
	var ok_msg: String = sv._combat(live_snap, 4, s4)
	check("validator accepts real live snapshot with spawn_gate", ok_msg == "", ok_msg)
	var town_state := state.duplicate(true)
	town_state["scene_id"] = 2
	town_state["map_id"] = 2
	var town_msg: String = sv._combat({"scene": 2, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": {"version": 1, "triggered": [], "closed": []}}, 2, town_state)
	check("validator rejects spawn_gate on non-gate scene", town_msg == "出怪门控场景无效。", town_msg)
	check("validator accepts non-gate scene without spawn_gate", sv._combat({}, 2, town_state) == "", sv._combat({}, 2, town_state))
	check("validate_snapshot accepts legal s4 gate", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [1], "closed": []}) == "")
	check("validate_snapshot rejects bad version", SpawnGate.validate_snapshot(lib, 4, {"version": 3, "triggered": [], "closed": [], "spawned": []}) != "")
	check("validate_snapshot rejects closed without trigger", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [], "closed": [1]}) != "")
	check("validate_snapshot rejects unknown key", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [], "closed": [], "x": 1}) != "")
	check("validate_snapshot rejects duplicate trigger", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [1, 1], "closed": []}) != "")
	check("validate_snapshot rejects non-array", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": "x", "closed": []}) != "")
	check("validate_snapshot rejects bool version", SpawnGate.validate_snapshot(lib, 4, {"version": true, "triggered": [], "closed": []}) != "")

	print("ARENA_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
