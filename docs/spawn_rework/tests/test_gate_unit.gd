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
	var runtime = lib.read_json("spawn_runtime.json")
	check("read_json spawn_runtime", runtime is Dictionary and runtime.get("scenes", []).size() == 226, "scenes=%d" % (runtime.get("scenes", []).size() if runtime is Dictionary else -1))
	var index := {}
	for sc in runtime["scenes"]:
		index[int(sc["scene_id"])] = sc
	var state := { "hero": 2, "active_stage": { "id": 13, "quest_id": 0 } }
	# applies()
	var room4 = lib.read_json("scenes/4.json")
	check("applies s4 true", SpawnGate.applies(lib, 4, room4, state, {}))
	check("applies spawn_options false", not SpawnGate.applies(lib, 4, room4, state, { "spawn_options": [3, 5] }))
	check("applies money false", not SpawnGate.applies(lib, 4, room4, state, { "kind": "money" }))
	check("applies god_fight false", not SpawnGate.applies(lib, 4, room4, state, { "kind": "god_fight" }))
	check("applies boss_rush false", not SpawnGate.applies(lib, 4, room4, state, { "kind": "boss_rush" }))
	check("applies trial false", not SpawnGate.applies(lib, 4, room4, { "hero": 2, "trial_skill_ids": [] }, {}))
	check("applies training 220 false", not SpawnGate.applies(lib, 220, { "flags": 4 }, state, {}))
	check("applies ending 318 false", not SpawnGate.applies(lib, 318, { "flags": 4 }, state, {}))
	check("applies town flags false", not SpawnGate.applies(lib, 4, { "flags": 1 }, state, {}))

	# ---- s4: mode1/mode3/mode5 + trigger + close + exit release
	var gate := SpawnGate.create(lib, 4, room4, state, {})
	check("gate s4 created", gate != null and gate.cf_count() == 1 and gate.enemy_count() == 5, "cf=%d en=%d" % [gate.cf_count() if gate else -1, gate.enemy_count() if gate else -1])
	var hp := {}
	var dead := {}
	for e in index[4]["enemies"]:
		hp[int(e["actor_index"])] = int(e["hp"])
		dead[int(e["actor_index"])] = false
	# outside box, far camera
	var ev: Dictionary = gate.evaluate(Vector2(10, 700), Rect2(2000, 2000, 1280, 720), hp, dead, false)
	# mode5 (a8) is always visible even before CF trigger; mode1/mode3 stay hidden
	check("s4 before trigger only mode5 a8 visible", ev.show == [8] and not gate.is_triggered(1), str(ev))
	# boundary inclusive: box [208,44,1663,684], point (208,44) exactly
	ev = gate.evaluate(Vector2(208, 44), Rect2(0, 0, 1280, 720), hp, dead, false)
	check("s4 boundary point triggers CF1 (inclusive)", gate.is_triggered(1))
	# mode1 no longer shares the CF bucket: entering CF box must NOT spawn a4
	check("s4 CF trigger alone does not show mode1 a4", not ev.show.has(4) and not ev.show.has(3) and not ev.show.has(5) and not ev.show.has(7) and not ev.show.has(8), str(ev.show))
	check("s4 after trigger a4 still hidden, a8 visible", not bool(gate._last_visibility.get(4, false)) and bool(gate._last_visibility.get(8, false)), str(gate._last_visibility))
	# enter a4's own trigger zone (anchor 1356,515) -> only a4 shows
	ev = gate.evaluate(Vector2(1356, 515), Rect2(0, 0, 1280, 720), hp, dead, false)
	check("s4 a4 own trigger zone shows a4 only", ev.show == [4], str(ev.show))
	check("s4 exit not released while children alive", not gate.is_exit_released(2) and not gate.is_released(2))
	# target a4 reduced to threshold 16000 -> a3 mode3 appears (th 16000 hp a4 23340)
	hp[4] = 16000
	ev = gate.evaluate(Vector2(208, 44), Rect2(0, 0, 1280, 720), hp, dead, false)
	check("s4 a3 appears at hp<=16000 (inclusive)", ev.show.has(3), str(ev.show))
	hp[4] = 16001
	ev = gate.evaluate(Vector2(208, 44), Rect2(0, 0, 1280, 720), hp, dead, false)
	check("s4 a3 stays spawned above threshold (one-shot latch)", not ev.hide.has(3) and bool(gate._last_visibility.get(3, false)), str(ev.hide))
	# kill all linked children -> close triggers release only when ui not busy
	for e in index[4]["enemies"]:
		dead[int(e["actor_index"])] = true
	gate._triggered.clear()  # fresh gate for close test
	for e in index[4]["enemies"]:
		dead[int(e["actor_index"])] = false
	var gate2 := SpawnGate.create(lib, 4, room4, state, {})
	ev = gate2.evaluate(Vector2(965, 429), Rect2(0, 0, 1280, 720), hp, dead, true)  # ui_busy blocks close
	check("s4 ui_busy blocks close", gate2.is_triggered(1) and not gate2.is_closed(1) and ev.closed.is_empty())
	for e in index[4]["enemies"]:
		dead[int(e["actor_index"])] = true
	ev = gate2.evaluate(Vector2(965, 429), Rect2(0, 0, 1280, 720), hp, dead, false)
	check("s4 closes when all children dead and releases exit a2", gate2.is_closed(1) and ev.released.has(2) and gate2.is_exit_released(2) and ev.changed, str(ev))

	# ---- rec15==1 camera rect scene
	var cam_sid := -1
	var cam_cf := {}
	for sc in runtime["scenes"]:
		for cf in sc["cfs"]:
			if int(cf["rec15"]) == 1:
				cam_sid = int(sc["scene_id"]); cam_cf = cf; break
		if cam_sid >= 0: break
	var cam_room = lib.read_json("scenes/%d.json" % cam_sid)
	var cg := SpawnGate.create(lib, cam_sid, cam_room, state, {})
	var cbox: Array = cam_cf["box"]
	# camera rect far away
	cg.evaluate(Vector2(5000, 5000), Rect2(cbox[2] + 50, cbox[3] + 50, 1280, 720), {}, {}, false)
	check("rec15=1 not triggered far away", not cg.is_triggered(int(cam_cf["actor_index"])))
	# camera rect touching the right edge inclusive
	cg.evaluate(Vector2(5000, 5000), Rect2(cbox[2], cbox[1], 1280, 720), {}, {}, false)
	check("rec15=1 triggered at touching edge", cg.is_triggered(int(cam_cf["actor_index"])))

	# ---- hidden orphans never shown; default hidden detection; remaining exclusion list
	var hidden_count := 0
	var counted_hidden := {}
	for sc in runtime["scenes"]:
		for e in sc["enemies"]:
			if str(e["runtime_override"]) in ["hidden_orphan", "dead_hidden"]:
				hidden_count += 1
				if str(e["name"]).begins_with("") and str(e["visible_rule"]).begins_with("hidden") and int(e.get("parent_slot_v16", -1)) == -1 or str(e["runtime_override"]) == "dead_hidden":
					pass
			if str(e["runtime_override"]) == "dead_hidden" or str(e["runtime_override"]) == "hidden_orphan":
				var g = SpawnGate.new()
				g.setup(sc)
				if not g.is_default_hidden(int(e["actor_index"])):
					check("is_default_hidden true for %d/%d" % [sc["scene_id"], e["actor_index"]], false)
	check("hidden override count == 18", hidden_count == 18, str(hidden_count))
	# s90/a5: hidden orphan even when all actors dead except it and hero inside all boxes
	var g90 := SpawnGate.new()
	g90.setup(index[90])
	var hp90 := {}; var dead90 := {}
	for e in index[90]["enemies"]:
		hp90[int(e["actor_index"])] = 0 if int(e["actor_index"]) != 5 else int(e["hp"])
		dead90[int(e["actor_index"])] = int(e["actor_index"]) != 5
	dead90[5] = false
	var ev90 := g90.evaluate(Vector2(500, 300), Rect2(-5000, -5000, 1280, 720), hp90, dead90, false)
	check("s90/a5 hidden_orphan never shows", not ev90.show.has(5) and not ev90.hide.has(5) and g90.is_default_hidden(5), str(ev90.show))
	# ---- dual_gated s296/a9,a10
	var g296 := SpawnGate.new()
	g296.setup(index[296])
	var hp296 := {}; var dead296 := {}
	for e in index[296]["enemies"]:
		hp296[int(e["actor_index"])] = int(e["hp"])
		dead296[int(e["actor_index"])] = false
	var cf296 = index[296]["cfs"][0]
	var b296: Array = cf296["box"]
	var hero_in := Vector2((float(b296[0]) + float(b296[2])) * 0.5, (float(b296[1]) + float(b296[3])) * 0.5)
	var ev296 := g296.evaluate(hero_in, Rect2(-5000, -5000, 1280, 720), hp296, dead296, false)
	check("s296 dual_gated kids hidden while dual parent alive", not ev296.show.has(9) and not ev296.show.has(10), str(ev296.show))
	dead296[4] = true; hp296[4] = 0
	ev296 = g296.evaluate(hero_in, Rect2(-5000, -5000, 1280, 720), hp296, dead296, false)
	# data says target_actor == 6 (not dual parent 4): kids also require target a6 hp<=0 -> dead
	check("s296 dual_gated kids still hidden after only dual parent dead (target a6 alive)", not ev296.show.has(9) and not ev296.show.has(10), str(ev296.show))
	dead296[6] = true; hp296[6] = 0
	ev296 = g296.evaluate(hero_in, Rect2(-5000, -5000, 1280, 720), hp296, dead296, false)
	check("s296 dual_gated kids appear when dual parent a4 dead and target a6 dead", ev296.show.has(9) and ev296.show.has(10), str(ev296.show))

	# ---- snapshot/restore/validate
	var gate3 := SpawnGate.create(lib, 4, room4, state, {})
	gate3.evaluate(Vector2(965, 429), Rect2(0, 0, 1280, 720), hp, {}, false)
	gate3.evaluate(Vector2(1356, 515), Rect2(0, 0, 1280, 720), hp, {}, false)
	var snap: Dictionary = gate3.snapshot()
	check("snapshot has triggered [1] and spawned a4/a8", snap.version == 2 and snap.triggered == [1] and snap.closed.is_empty() and snap.spawned == [4, 8], str(snap))
	check("validate ok", SpawnGate.validate_snapshot(lib, 4, snap) == "")
	check("validate legacy version 1 ok", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [1], "closed": [] }) == "")
	check("validate bad version", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [], "spawned": [] }) != "")
	check("validate v2 missing spawned", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [] }) != "")
	check("validate bad spawned id", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [99] }) != "")
	check("validate bad cf id", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [99], "closed": [] }) != "")
	check("validate closed not subset", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [], "closed": [1] }) != "")
	check("validate extra key", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [1], "closed": [], "x": 1 }) != "")
	check("validate non dict", SpawnGate.validate_snapshot(lib, 4, []) != "")
	# find a scene whose CF ids do not contain 1 -> snapshot referencing CF 1 must be rejected
	var other_scene := -1
	for sid in index.keys():
		var has_cf1 := false
		for c in index[sid].get("cfs", []):
			if int(c.get("actor_index", -1)) == 1:
				has_cf1 = true
		if not has_cf1:
			other_scene = int(sid); break
	check("validate wrong scene rejects foreign CF id", other_scene > 0 and SpawnGate.validate_snapshot(lib, other_scene, snap) != "", "scene=%d msg=%s" % [other_scene, SpawnGate.validate_snapshot(lib, other_scene, snap) if other_scene > 0 else ""])
	var gate4 := SpawnGate.create(lib, 4, room4, state, {})
	gate4.restore_state(snap)
	check("restore re-triggers", gate4.is_triggered(1))
	var ev4: Dictionary = gate4.evaluate(Vector2(10, 700), Rect2(2000, 2000, 1280, 720), hp, {}, false)
	check("restored gate keeps trigger and spawned visibility", gate4.is_triggered(1) and ev4.show.has(4) and ev4.show.has(8) and not ev4.show.has(3), str(ev4.show))

	print("GATE_UNIT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
