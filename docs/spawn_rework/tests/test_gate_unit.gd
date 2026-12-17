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

func hp_dead_for(sc: Dictionary) -> Dictionary:
	var hp := {}
	var dead := {}
	for e in sc["enemies"]:
		hp[int(e["actor_index"])] = int(e.get("hp", 0))
		dead[int(e["actor_index"])] = false
	return { "hp": hp, "dead": dead }

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var runtime = lib.read_json("spawn_runtime.json")
	check("read_json spawn_runtime r8-1", runtime is Dictionary and runtime.get("schema_version", "") == "r8-1" and runtime.get("scenes", []).size() == 226, "scenes=%d schema=%s" % [runtime.get("scenes", []).size() if runtime is Dictionary else -1, runtime.get("schema_version", "") if runtime is Dictionary else "?"])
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

	# ---- s4: mode1 pure parent gate + mode3 threshold latch + mode5 + close
	var gate := SpawnGate.create(lib, 4, room4, state, {})
	check("gate s4 created", gate != null and gate.cf_count() == 1 and gate.enemy_count() == 5, "cf=%d en=%d" % [gate.cf_count() if gate else -1, gate.enemy_count() if gate else -1])
	var st := hp_dead_for(index[4])
	var hp: Dictionary = st["hp"]
	var dead: Dictionary = st["dead"]
	# outside box, far camera
	var ev: Dictionary = gate.evaluate(Vector2(10, 700), Rect2(2000, 2000, 1280, 720), hp, dead, false)
	check("s4 before trigger only mode5 a8 visible", ev.show == [8] and not gate.is_triggered(1), str(ev))
	# boundary inclusive: box [208,44,1663,684], point (208,44) exactly -> CF1 triggers, mode1 a4 shows SAME frame
	ev = gate.evaluate(Vector2(208, 44), Rect2(0, 0, 1280, 720), hp, dead, false)
	check("s4 boundary point triggers CF1 (inclusive)", gate.is_triggered(1))
	check("s4 CF trigger shows mode1 a4 same frame (pure parent gate)", ev.show.has(4), str(ev.show))
	check("s4 CF trigger alone still hides mode3 a3/a5/a7", not ev.show.has(3) and not ev.show.has(5) and not ev.show.has(7), str(ev.show))
	check("s4 mode1 a4/mode5 a8 visible after trigger", bool(gate._last_visibility.get(4, false)) and bool(gate._last_visibility.get(8, false)), str(gate._last_visibility))
	# walking anywhere (including old anchor) does not hide mode1 a4; no extra spawn
	ev = gate.evaluate(Vector2(1356, 515), Rect2(0, 0, 1280, 720), hp, dead, false)
	check("s4 mode1 a4 stays visible away from anchor", ev.show.is_empty() and ev.hide.is_empty() and bool(gate._last_visibility.get(4, false)), str(ev))
	check("s4 exit not released while children alive", not gate.is_exit_released(2) and not gate.is_released(2))
	# target a4 reduced to threshold 16000 -> a3 mode3 appears (th 16000 hp a4 23340)
	hp[4] = 16000
	ev = gate.evaluate(Vector2(208, 44), Rect2(0, 0, 1280, 720), hp, dead, false)
	check("s4 a3 appears at hp<=16000 (inclusive)", ev.show.has(3), str(ev.show))
	check("s4 mode3 latch records a3 only", gate._mode3_latched.has(3) and not gate._mode3_latched.has(4) and not gate._mode3_latched.has(8), str(gate._mode3_latched))
	hp[4] = 16001
	ev = gate.evaluate(Vector2(208, 44), Rect2(0, 0, 1280, 720), hp, dead, false)
	check("s4 a3 stays shown after target heals above threshold (mode3 latch)", not ev.hide.has(3) and bool(gate._last_visibility.get(3, false)), str(ev.hide))
	# kill all linked children -> close triggers release only when ui not busy
	for e in index[4]["enemies"]:
		dead[int(e["actor_index"])] = true
	var gate2 := SpawnGate.create(lib, 4, room4, state, {})
	var st2 := hp_dead_for(index[4])
	var hp2: Dictionary = st2["hp"]
	var dead2: Dictionary = st2["dead"]
	ev = gate2.evaluate(Vector2(965, 429), Rect2(0, 0, 1280, 720), hp2, dead2, true)  # ui_busy blocks close
	check("s4 ui_busy blocks close", gate2.is_triggered(1) and not gate2.is_closed(1) and ev.closed.is_empty())
	for e in index[4]["enemies"]:
		dead2[int(e["actor_index"])] = true
	ev = gate2.evaluate(Vector2(965, 429), Rect2(0, 0, 1280, 720), hp2, dead2, false)
	check("s4 closes when all children dead and releases exit a2", gate2.is_closed(1) and ev.released.has(2) and gate2.is_exit_released(2) and ev.changed, str(ev))

	# ---- s14: same parent CF, mode1 a8/a9 (dy=105) must show on the SAME frame at CF boundary
	var g14 := SpawnGate.new()
	g14.setup(index[14])
	var st14 := hp_dead_for(index[14])
	var hp14: Dictionary = st14["hp"]
	var dead14: Dictionary = st14["dead"]
	ev = g14.evaluate(Vector2(-100, -100), Rect2(-2000, -2000, 1280, 720), hp14, dead14, false)
	check("s14 initial only mode5 a16 visible", ev.show == [16] and not g14.is_triggered(4), str(ev.show))
	ev = g14.evaluate(Vector2(238, 53), Rect2(0, 0, 1280, 720), hp14, dead14, false)
	check("s14 CF4 boundary triggers", g14.is_triggered(4))
	check("s14 CF4 trigger shows mode1 a8/a9/a21 same frame", ev.show.has(8) and ev.show.has(9) and ev.show.has(21), str(ev.show))
	check("s14 mode1 a8/a9 visible same tick without anchor visit", bool(g14._last_visibility.get(8, false)) and bool(g14._last_visibility.get(9, false)), str(g14._last_visibility))
	check("s14 mode3 a5/a6/a7/a22/a23 stay hidden", not ev.show.has(5) and not ev.show.has(6) and not ev.show.has(7) and not ev.show.has(22) and not ev.show.has(23), str(ev.show))

	# ---- s9: mode2 a3 closed interval boundary, leave box hides, re-enter shows
	var g9 := SpawnGate.new()
	g9.setup(index[9])
	var st9 := hp_dead_for(index[9])
	var hp9: Dictionary = st9["hp"]
	var dead9: Dictionary = st9["dead"]
	ev = g9.evaluate(Vector2(300, 500), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 CF2 triggered at (300,500); only mode5 20/21 show", g9.is_triggered(2) and ev.show == [20, 21], str(ev.show))
	ev = g9.evaluate(Vector2(651, 400), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 a3 shows at box corner (651,400) inclusive", ev.show.has(3) and bool(g9._last_visibility.get(3, false)), str(ev.show))
	ev = g9.evaluate(Vector2(650, 400), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 a3 hides when hero point leaves box to (650,400)", ev.hide.has(3) and not bool(g9._last_visibility.get(3, false)), str(ev.hide))
	ev = g9.evaluate(Vector2(713, 759), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 a3 re-shows at opposite box corner (713,759)", ev.show.has(3) and not ev.hide.has(3), str(ev))
	ev = g9.evaluate(Vector2(713.01, 759), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 a3 hides just outside right edge (713.01,759)", ev.hide.has(3), str(ev.hide))
	ev = g9.evaluate(Vector2(650, 400), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 outside all mode2 boxes: a3/a4 both hidden", not bool(g9._last_visibility.get(3, false)) and not bool(g9._last_visibility.get(4, false)), str(ev.hide))
	ev = g9.evaluate(Vector2(682, 500), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 overlapping mode2 boxes a3/a4 both visible at overlap point (682,500)", bool(g9._last_visibility.get(3, false)) and bool(g9._last_visibility.get(4, false)), str(ev.show))
	# mode3 target death independent (kill a3 -> a5 shows)
	dead9[3] = true
	ev = g9.evaluate(Vector2(682, 500), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 mode3 a5 shows when target a3 dies", ev.show.has(5), str(ev.show))

	# ---- s17: mode2 a18/a19 same-line pair can trigger together at common box column; anchor x does not
	var g17 := SpawnGate.new()
	g17.setup(index[17])
	var st17 := hp_dead_for(index[17])
	var hp17: Dictionary = st17["hp"]
	var dead17: Dictionary = st17["dead"]
	ev = g17.evaluate(Vector2(1050, 500), Rect2(0, 0, 1280, 720), hp17, dead17, false)
	check("s17 mode2 a18/a19 show together at common column (1050,500)", ev.show.has(18) and ev.show.has(19), str(ev.show))
	ev = g17.evaluate(Vector2(1776, 500), Rect2(0, 0, 1280, 720), hp17, dead17, false)
	check("s17 mode2 a18/a19 hide at their anchor x (1776 not in boxes)", ev.hide.has(18) and ev.hide.has(19), str(ev.hide))

	# ---- s50: only mode2 counter-example pair a3/a4 with 13px x gap: never both at same point
	var g50 := SpawnGate.new()
	g50.setup(index[50])
	var st50 := hp_dead_for(index[50])
	var hp50: Dictionary = st50["hp"]
	var dead50: Dictionary = st50["dead"]
	ev = g50.evaluate(Vector2(263, 51), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	check("s50 CF1 triggered", g50.is_triggered(1))
	var both_seen := false
	for x in range(930, 1001):
		var e2: Dictionary = g50.evaluate(Vector2(x, 400), Rect2(0, 0, 1280, 720), hp50, dead50, false)
		if e2.show.has(3) and e2.show.has(4):
			both_seen = true
	check("s50 mode2 a3/a4 never show on same tick across sweep", not both_seen)
	ev = g50.evaluate(Vector2(961, 400), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	check("s50 gap midpoint shows neither a3 nor a4", not ev.show.has(3) and not ev.show.has(4), str(ev.show))

	# ---- s32: boss a5 HP15000 -> 7000/4000 thresholds inclusive + latch on heal
	var g32 := SpawnGate.new()
	g32.setup(index[32])
	var st32 := hp_dead_for(index[32])
	var hp32: Dictionary = st32["hp"]
	var dead32: Dictionary = st32["dead"]
	ev = g32.evaluate(Vector2(204, 81), Rect2(0, 0, 1280, 720), hp32, dead32, false)
	check("s32 CF4 trigger shows mode1 a5 and mode5 a23", ev.show.has(5) and ev.show.has(23) and not ev.show.has(19) and not ev.show.has(20), str(ev.show))
	hp32[5] = 7001
	ev = g32.evaluate(Vector2(204, 81), Rect2(0, 0, 1280, 720), hp32, dead32, false)
	check("s32 th7000 not shown at HP7001", not ev.show.has(19) and not ev.show.has(22), str(ev.show))
	hp32[5] = 7000
	ev = g32.evaluate(Vector2(204, 81), Rect2(0, 0, 1280, 720), hp32, dead32, false)
	check("s32 th7000 shown at HP7000 inclusive", ev.show.has(19) and ev.show.has(22) and not ev.show.has(20) and not ev.show.has(21), str(ev.show))
	hp32[5] = 7001
	ev = g32.evaluate(Vector2(204, 81), Rect2(0, 0, 1280, 720), hp32, dead32, false)
	check("s32 th7000 latch stays after HP heals to 7001", not ev.hide.has(19) and not ev.hide.has(22) and bool(g32._last_visibility.get(19, false)), str(ev.hide))
	hp32[5] = 4000
	ev = g32.evaluate(Vector2(204, 81), Rect2(0, 0, 1280, 720), hp32, dead32, false)
	check("s32 th4000 shown at HP4000 inclusive", ev.show.has(20) and ev.show.has(21), str(ev.show))
	hp32[5] = 4001
	ev = g32.evaluate(Vector2(204, 81), Rect2(0, 0, 1280, 720), hp32, dead32, false)
	check("s32 th4000 latch stays after HP heals to 4001", not ev.hide.has(20) and not ev.hide.has(21), str(ev.hide))

	# ---- s55: 30000/20000/10000 tiers
	var g55 := SpawnGate.new()
	g55.setup(index[55])
	var st55 := hp_dead_for(index[55])
	var hp55: Dictionary = st55["hp"]
	var dead55: Dictionary = st55["dead"]
	ev = g55.evaluate(Vector2(265, 78), Rect2(0, 0, 1280, 720), hp55, dead55, false)
	check("s55 CF1 shows mode1 a8", ev.show.has(8), str(ev.show))
	hp55[8] = 30000
	ev = g55.evaluate(Vector2(265, 78), Rect2(0, 0, 1280, 720), hp55, dead55, false)
	check("s55 HP30000 shows 30000 tier a16/a17", ev.show.has(16) and ev.show.has(17) and not ev.show.has(5) and not ev.show.has(3), str(ev.show))
	hp55[8] = 20000
	ev = g55.evaluate(Vector2(265, 78), Rect2(0, 0, 1280, 720), hp55, dead55, false)
	check("s55 HP20000 shows 20000 tier a5/a6", ev.show.has(5) and ev.show.has(6) and not ev.show.has(3), str(ev.show))
	hp55[8] = 10000
	ev = g55.evaluate(Vector2(265, 78), Rect2(0, 0, 1280, 720), hp55, dead55, false)
	check("s55 HP10000 shows 10000 tier a3/a4/a18/a19", ev.show.has(3) and ev.show.has(4) and ev.show.has(18) and ev.show.has(19), str(ev.show))
	hp55[8] = 46680
	ev = g55.evaluate(Vector2(265, 78), Rect2(0, 0, 1280, 720), hp55, dead55, false)
	check("s55 all shown tiers stay latched when HP heals", ev.hide.is_empty(), str(ev.hide))

	# ---- s38: 8000/6000/5000 tiers
	var g38 := SpawnGate.new()
	g38.setup(index[38])
	var st38 := hp_dead_for(index[38])
	var hp38: Dictionary = st38["hp"]
	var dead38: Dictionary = st38["dead"]
	g38.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp38, dead38, false)
	hp38[10] = 8000
	ev = g38.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp38, dead38, false)
	check("s38 HP8000 shows a8/a9", ev.show.has(8) and ev.show.has(9), str(ev.show))
	hp38[10] = 6000
	ev = g38.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp38, dead38, false)
	check("s38 HP6000 shows a11/a12", ev.show.has(11) and ev.show.has(12), str(ev.show))
	hp38[10] = 5000
	ev = g38.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp38, dead38, false)
	check("s38 HP5000 shows a6/a7", ev.show.has(6) and ev.show.has(7), str(ev.show))

	# ---- s188: 15000/10000 on a10; secondary 40 threshold targets a6/a7 -> a8/a9
	var g188 := SpawnGate.new()
	g188.setup(index[188])
	var st188 := hp_dead_for(index[188])
	var hp188: Dictionary = st188["hp"]
	var dead188: Dictionary = st188["dead"]
	g188.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp188, dead188, false)
	hp188[10] = 15000
	ev = g188.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp188, dead188, false)
	check("s188 HP15000 shows a11/a12", ev.show.has(11) and ev.show.has(12), str(ev.show))
	hp188[10] = 10000
	ev = g188.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp188, dead188, false)
	check("s188 HP10000 shows a6/a7", ev.show.has(6) and ev.show.has(7), str(ev.show))
	hp188[6] = 41
	ev = g188.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp188, dead188, false)
	check("s188 a8 hidden at target a6 HP41", not ev.show.has(8))
	hp188[6] = 40
	ev = g188.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp188, dead188, false)
	check("s188 a8 shown at target a6 HP40", ev.show.has(8), str(ev.show))
	hp188[6] = 3328
	ev = g188.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp188, dead188, false)
	check("s188 a8 latch stays after a6 heals", not ev.hide.has(8))
	hp188[7] = 40
	ev = g188.evaluate(Vector2(252, -5), Rect2(0, 0, 1280, 720), hp188, dead188, false)
	check("s188 a9 shown at target a7 HP40", ev.show.has(9), str(ev.show))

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
	for sc in runtime["scenes"]:
		for e in sc["enemies"]:
			if str(e["runtime_override"]) in ["hidden_orphan", "dead_hidden"]:
				hidden_count += 1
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

	# ---- snapshot v3 / legacy v1+v2 compatibility / validator
	var gate3 := SpawnGate.create(lib, 4, room4, state, {})
	var st3 := hp_dead_for(index[4])
	var hp3: Dictionary = st3["hp"]
	var dead3: Dictionary = st3["dead"]
	gate3.evaluate(Vector2(965, 429), Rect2(0, 0, 1280, 720), hp3, dead3, false)
	hp3[4] = 16000
	gate3.evaluate(Vector2(965, 429), Rect2(0, 0, 1280, 720), hp3, dead3, false)
	hp3[4] = 16001
	gate3.evaluate(Vector2(965, 429), Rect2(0, 0, 1280, 720), hp3, dead3, false)
	var snap: Dictionary = gate3.snapshot()
	check("snapshot v3 has triggered [1], closed [], mode3_latched [3]", int(snap.version) == 3 and snap.triggered == [1] and snap.closed.is_empty() and snap.mode3_latched == [3], str(snap))
	check("validate v3 ok", SpawnGate.validate_snapshot(lib, 4, snap) == "", SpawnGate.validate_snapshot(lib, 4, snap))
	check("validate legacy v1 ok", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [1], "closed": [] }) == "")
	check("validate legacy v2 ok (spawned all shown)", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [3, 4, 8] }) == "", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [3, 4, 8] }))
	check("validate v4 rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 4, "triggered": [1], "closed": [], "mode3_latched": [] }) != "")
	check("validate v3 missing mode3_latched rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [] }) != "")
	check("validate v3 bad latched id rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [], "mode3_latched": [99] }) != "")
	check("validate v3 non-mode3 latched id (a4 mode1) rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [], "mode3_latched": [4] }) != "")
	check("validate v3 duplicate latched rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [], "mode3_latched": [3, 3] }) != "")
	check("validate v2 missing spawned rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [] }) != "")
	check("validate v2 bad spawned id rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [99] }) != "")
	check("validate v2 with mode3_latched key rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [], "mode3_latched": [] }) != "")
	check("validate v1 extra spawned rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [1], "closed": [], "spawned": [] }) != "")
	check("validate bad cf id rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [99], "closed": [] }) != "")
	check("validate closed not subset rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [], "closed": [1] }) != "")
	check("validate extra key rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [1], "closed": [], "x": 1 }) != "")
	check("validate non dict rejected", SpawnGate.validate_snapshot(lib, 4, []) != "")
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
	check("restore v3 ok", gate4.restore_state(snap))
	check("restore v3 re-triggers", gate4.is_triggered(1))
	ev = gate4.evaluate(Vector2(10, 700), Rect2(2000, 2000, 1280, 720), hp3, dead3, false)
	check("restore v3: mode3 a3 stays latched, mode1 a4 and mode5 a8 show", ev.show.has(3) and ev.show.has(4) and ev.show.has(8) and not ev.show.has(5) and not ev.show.has(7), str(ev.show))
	# legacy v2 restore migrates only mode3 latch; mode1 rebuilt from triggered; mode2 re-eval box
	var gate5 := SpawnGate.create(lib, 4, room4, state, {})
	check("restore legacy v2 ok", gate5.restore_state({ "version": 2, "triggered": [1], "closed": [], "spawned": [3, 4, 8] }))
	check("legacy v2 restore migrates only mode3 a3 latch", gate5._mode3_latched.has(3) and not gate5._mode3_latched.has(4) and not gate5._mode3_latched.has(8), str(gate5._mode3_latched))
	ev = gate5.evaluate(Vector2(10, 700), Rect2(2000, 2000, 1280, 720), hp3, dead3, false)
	check("legacy v2 restore: a3 latched, a4 via parent CF, a8 mode5", ev.show.has(3) and ev.show.has(4) and ev.show.has(8), str(ev.show))
	# legacy v2 with mode2 a3 id on s9 must NOT lock a3 permanently when outside its box
	var g9b := SpawnGate.new()
	g9b.setup(index[9])
	var st9b := hp_dead_for(index[9])
	var hp9b: Dictionary = st9b["hp"]
	var dead9b: Dictionary = st9b["dead"]
	check("restore legacy v2 s9 ok", g9b.restore_state({ "version": 2, "triggered": [2], "closed": [], "spawned": [3, 20, 21] }))
	ev = g9b.evaluate(Vector2(300, 500), Rect2(2000, 2000, 1280, 720), hp9b, dead9b, false)
	check("legacy v2 mode2 a3 not latched: hidden outside its box", not ev.show.has(3) and not bool(g9b._last_visibility.get(3, false)) and not g9b._mode3_latched.has(3), str(ev.show))
	# legacy v2 with hidden orphan in spawned must stay hidden
	var g90b := SpawnGate.new()
	g90b.setup(index[90])
	var hp90b := {}; var dead90b := {}
	for e in index[90]["enemies"]:
		hp90b[int(e["actor_index"])] = int(e.get("hp", 0))
		dead90b[int(e["actor_index"])] = false
	g90b.restore_state({ "version": 2, "triggered": [], "closed": [], "spawned": [5] })
	ev = g90b.evaluate(Vector2(500, 300), Rect2(-5000, -5000, 1280, 720), hp90b, dead90b, false)
	check("legacy v2 hidden_orphan id in spawned stays hidden", not ev.show.has(5) and not bool(g90b._last_visibility.get(5, false)))

	print("GATE_UNIT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)