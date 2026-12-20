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

func owner_index_for(lib: Variant, sid: int) -> int:
	return SpawnGate.hero_owner_index_from_room(lib, lib.read_json("scenes/%d.json" % sid))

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
	g14.setup(index[14], owner_index_for(lib, 14))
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

	# ---- s9: mode2 a3 closed interval boundary + one-shot latch (Round 10 P3); playable rehide switch
	var g9 := SpawnGate.new()
	g9.setup(index[9], owner_index_for(lib, 9))
	var st9 := hp_dead_for(index[9])
	var hp9: Dictionary = st9["hp"]
	var dead9: Dictionary = st9["dead"]
	ev = g9.evaluate(Vector2(300, 500), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 CF2 triggered at (300,500); only mode5 20/21 show", g9.is_triggered(2) and ev.show == [20, 21], str(ev.show))
	ev = g9.evaluate(Vector2(651, 400), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 a3 shows at box corner (651,400) inclusive and latches", ev.show.has(3) and bool(g9._last_visibility.get(3, false)) and g9._mode2_latched.has(3), str(ev.show))
	ev = g9.evaluate(Vector2(650, 400), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 a3 stays visible after leaving box to (650,400) (mode2 latch, no hide)", not ev.hide.has(3) and bool(g9._last_visibility.get(3, false)), str(ev.hide))
	check("s9 a4 still hidden outside its box", not bool(g9._last_visibility.get(4, false)) and not g9._mode2_latched.has(4))
	ev = g9.evaluate(Vector2(713, 759), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 a4 shows in overlapping box at (713,759) and latches while a3 stays", bool(g9._last_visibility.get(3, false)) and ev.show.has(4) and g9._mode2_latched.has(4), str(ev.show))
	ev = g9.evaluate(Vector2(715, 759), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 a3/a4 both stay visible outside all boxes after latching", ev.hide.is_empty() and bool(g9._last_visibility.get(3, false)) and bool(g9._last_visibility.get(4, false)), str(ev.hide))
	# playable baseline: mode2_rehide_on_leave=true re-evaluates every tick like 708d772
	var g9r := SpawnGate.new()
	g9r.setup(index[9], owner_index_for(lib, 9))
	g9r.set_mode2_rehide_on_leave(true)
	g9r.evaluate(Vector2(300, 500), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	ev = g9r.evaluate(Vector2(651, 400), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 rehide switch: a3 shows at (651,400)", ev.show.has(3))
	ev = g9r.evaluate(Vector2(650, 400), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 rehide switch: a3 hides at (650,400)", ev.hide.has(3) and not bool(g9r._last_visibility.get(3, false)))
	ev = g9r.evaluate(Vector2(715, 759), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 rehide switch: outside boxes a3/a4 hidden", not bool(g9r._last_visibility.get(3, false)) and not bool(g9r._last_visibility.get(4, false)))
	# mode3 target death independent (kill a3 -> a5 shows)
	dead9[3] = true
	ev = g9.evaluate(Vector2(682, 500), Rect2(0, 0, 1280, 720), hp9, dead9, false)
	check("s9 mode3 a5 shows when target a3 dies", ev.show.has(5), str(ev.show))

	# ---- s17: mode2 a18/a19 same-line pair: first hit latches; rehide switch still hides at anchor x
	var g17 := SpawnGate.new()
	g17.setup(index[17], owner_index_for(lib, 17))
	var st17 := hp_dead_for(index[17])
	var hp17: Dictionary = st17["hp"]
	var dead17: Dictionary = st17["dead"]
	ev = g17.evaluate(Vector2(1050, 500), Rect2(0, 0, 1280, 720), hp17, dead17, false)
	check("s17 mode2 a18/a19 show together at common column (1050,500)", ev.show.has(18) and ev.show.has(19), str(ev.show))
	ev = g17.evaluate(Vector2(1776, 500), Rect2(0, 0, 1280, 720), hp17, dead17, false)
	check("s17 a18/a19 stay visible at anchor x (1776) after latch", ev.hide.is_empty() and bool(g17._last_visibility.get(18, false)) and bool(g17._last_visibility.get(19, false)), str(ev.hide))
	var g17r := SpawnGate.new()
	g17r.setup(index[17], owner_index_for(lib, 17))
	g17r.set_mode2_rehide_on_leave(true)
	g17r.evaluate(Vector2(1050, 500), Rect2(0, 0, 1280, 720), hp17, dead17, false)
	ev = g17r.evaluate(Vector2(1776, 500), Rect2(0, 0, 1280, 720), hp17, dead17, false)
	check("s17 rehide switch: a18/a19 hide at anchor x (1776)", ev.hide.has(18) and ev.hide.has(19), str(ev.hide))

	# ---- s50: mode2 a3/a4 with 13px x gap: latch once each, gap midpoint still hides before either latch
	var g50 := SpawnGate.new()
	g50.setup(index[50], owner_index_for(lib, 50))
	var st50 := hp_dead_for(index[50])
	var hp50: Dictionary = st50["hp"]
	var dead50: Dictionary = st50["dead"]
	ev = g50.evaluate(Vector2(263, 51), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	check("s50 CF1 triggered", g50.is_triggered(1))
	ev = g50.evaluate(Vector2(961, 400), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	check("s50 gap midpoint shows neither a3 nor a4 before latch", not ev.show.has(3) and not ev.show.has(4) and not bool(g50._last_visibility.get(3, false)) and not bool(g50._last_visibility.get(4, false)), str(ev.show))
	ev = g50.evaluate(Vector2(937, 400), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	check("s50 a3 shows at box corner (937,400) and latches", ev.show.has(3) and g50._mode2_latched.has(3) and not g50._mode2_latched.has(4), str(ev.show))
	ev = g50.evaluate(Vector2(961, 400), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	check("s50 a3 remains visible at gap midpoint after latch; a4 still hidden", bool(g50._last_visibility.get(3, false)) and not bool(g50._last_visibility.get(4, false)))
	ev = g50.evaluate(Vector2(968, 400), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	check("s50 a4 shows at box corner (968,400) and latches while a3 stays", ev.show.has(4) and g50._mode2_latched.has(4) and bool(g50._last_visibility.get(3, false)), str(ev.show))
	ev = g50.evaluate(Vector2(1000, 400), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	check("s50 a3/a4 both remain visible outside boxes after latching", ev.hide.is_empty() and bool(g50._last_visibility.get(3, false)) and bool(g50._last_visibility.get(4, false)), str(ev.hide))
	var g50r := SpawnGate.new()
	g50r.setup(index[50], owner_index_for(lib, 50))
	g50r.set_mode2_rehide_on_leave(true)
	g50r.evaluate(Vector2(263, 51), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	var both_seen := false
	for x in range(930, 1001):
		var e2: Dictionary = g50r.evaluate(Vector2(x, 400), Rect2(0, 0, 1280, 720), hp50, dead50, false)
		if e2.show.has(3) and e2.show.has(4):
			both_seen = true
	check("s50 rehide switch: a3/a4 never show on same tick across sweep", not both_seen)
	ev = g50r.evaluate(Vector2(961, 400), Rect2(0, 0, 1280, 720), hp50, dead50, false)
	check("s50 rehide switch: gap midpoint shows neither a3 nor a4", not ev.show.has(3) and not ev.show.has(4), str(ev.show))

	# ---- s32: boss a5 HP15000 -> 7000/4000 thresholds inclusive + latch on heal
	var g32 := SpawnGate.new()
	g32.setup(index[32], owner_index_for(lib, 32))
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
	g55.setup(index[55], owner_index_for(lib, 55))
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
	g38.setup(index[38], owner_index_for(lib, 38))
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
	g188.setup(index[188], owner_index_for(lib, 188))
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
	g90.setup(index[90], owner_index_for(lib, 90))
	var hp90 := {}; var dead90 := {}
	for e in index[90]["enemies"]:
		hp90[int(e["actor_index"])] = 0 if int(e["actor_index"]) != 5 else int(e["hp"])
		dead90[int(e["actor_index"])] = int(e["actor_index"]) != 5
	dead90[5] = false
	var ev90 := g90.evaluate(Vector2(500, 300), Rect2(-5000, -5000, 1280, 720), hp90, dead90, false)
	check("s90/a5 hidden_orphan never shows", not ev90.show.has(5) and not ev90.hide.has(5) and g90.is_default_hidden(5), str(ev90.show))
	# ---- dual_gated s296/a9,a10
	var g296 := SpawnGate.new()
	g296.setup(index[296], owner_index_for(lib, 296))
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

	# ---- Round 10 P1/P2 owner gate: s20 龙宫前殿3 (a0.raw19=29; owner CF29 rec15=1; non-owner CF8/22 rec15=0)
	var g20 := SpawnGate.new()
	g20.setup(index[20], owner_index_for(lib, 20))
	check("s20 owner index == 29", g20.hero_owner_index == 29, str(g20.hero_owner_index))
	var st20a := hp_dead_for(index[20])
	var hp20a: Dictionary = st20a["hp"]
	var dead20a: Dictionary = st20a["dead"]
	var cf8_box: Array = []
	var cf29_box: Array = []
	for c in index[20]["cfs"]:
		if int(c["actor_index"]) == 8: cf8_box = c["box"]
		if int(c["actor_index"]) == 29: cf29_box = c["box"]
	var cf8_center := Vector2((float(cf8_box[0]) + float(cf8_box[2])) * 0.5, (float(cf8_box[1]) + float(cf8_box[3])) * 0.5)
	check("R14 s20 chain head is owner CF29; CF22/CF8 start unarmed", g20.chain_head_ids() == [29] and g20.is_armed(29) and not g20.is_armed(22) and not g20.is_armed(8) and g20.next_cf_of(29) == 22 and g20.next_cf_of(22) == 8 and g20.next_cf_of(8) == -1)
	ev = g20.evaluate(cf8_center, Rect2(-5000, -5000, 1280, 720), hp20a, dead20a, false)
	check("R14 s20 unarmed CF8/CF22 do NOT trigger by hero point", not g20.is_triggered(8) and not g20.is_triggered(22), str(ev))
	check("R14 s20 unarmed CF8/CF22 children stay hidden", not ev.show.has(5) and not ev.show.has(23), str(ev.show))
	ev = g20.evaluate(Vector2(5000, 5000), Rect2(100, 40, 1280, 720), hp20a, dead20a, false)
	check("R14 s20 head CF29 triggers by camera rect", g20.is_triggered(29))
	check("R14 s20 CF29 mode1 a27/a28 show same frame; later groups hidden", ev.show.has(27) and ev.show.has(28) and not g20.is_triggered(8) and not g20.is_triggered(22) and not ev.show.has(5) and not ev.show.has(23), str(ev.show))
	# explicit opt-in owner gate (comparison/debug only): non-owner CFs still never trigger
	var g20_on := SpawnGate.new()
	g20_on.setup(index[20], owner_index_for(lib, 20))
	g20_on.set_cf_hero_owner_gate(true)
	ev = g20_on.evaluate(cf8_center, Rect2(-5000, -5000, 1280, 720), hp20a, dead20a, false)
	check("R10 explicit owner gate ON: non-owner CF8/CF22 never trigger", not g20_on.is_triggered(8) and not g20_on.is_triggered(22), str(ev))
	check("R10 explicit owner gate ON: non-owner mode1 children stay hidden", ev.show.is_empty(), str(ev.show))
	ev = g20_on.evaluate(Vector2(5000, 5000), Rect2(100, 40, 1280, 720), hp20a, dead20a, false)
	check("R10 explicit owner gate ON: owner CF29 triggers by camera rect and shows a27/a28", g20_on.is_triggered(29) and ev.show.has(27) and ev.show.has(28), str(ev.show))
	check("R10 explicit owner gate ON: non-owner CF8/22 still untriggered and hidden", not g20_on.is_triggered(8) and not g20_on.is_triggered(22) and not bool(g20_on._last_visibility.get(5, false)) and not bool(g20_on._last_visibility.get(23, false)))
	var g20b := SpawnGate.new()
	g20b.setup(index[20], owner_index_for(lib, 20))
	g20b.set_cf_hero_owner_gate(false)
	ev = g20b.evaluate(cf8_center, Rect2(-5000, -5000, 1280, 720), hp20a, dead20a, false)
	check("R14 s20 baseline gate=false: unarmed CF8 stays untriggered by hero point", not g20b.is_triggered(8) and not g20b.is_triggered(22))
	check("R14 s20 baseline gate=false: CF8 mode1 children stay hidden before relay", not ev.show.has(5) and not ev.show.has(23), str(ev.show))

	# ---- s210 owner CF1 (mode2 a4/a5 + mode1 a6/a7) vs non-owner CF15 (mode1 a11-13 + mode3 a14)
	var g210 := SpawnGate.new()
	g210.setup(index[210], owner_index_for(lib, 210))
	var st210 := hp_dead_for(index[210])
	var hp210: Dictionary = st210["hp"]
	var dead210: Dictionary = st210["dead"]
	ev = g210.evaluate(Vector2(419, 500), Rect2(-5000, -5000, 1280, 720), hp210, dead210, false)
	check("R13 s210 default gate=false: CF1 triggers and mode2 a4/a5 show + latch", g210.is_triggered(1) and ev.show.has(4) and ev.show.has(5) and g210._mode2_latched.has(4) and g210._mode2_latched.has(5), str(ev.show))
	check("R13 s210 default gate=false: CF1 mode1 a6/a7 show same frame", ev.show.has(6) and ev.show.has(7), str(ev.show))
	check("R14 s210 CF15 is unarmed next_cf; does not trigger/show with CF1", not g210.is_triggered(15) and not ev.show.has(11) and not ev.show.has(12) and not ev.show.has(13), str(ev.show))
	ev = g210.evaluate(Vector2(1000, 500), Rect2(-5000, -5000, 1280, 720), hp210, dead210, false)
	check("s210 mode2 a4/a5 stay visible after leaving their boxes", ev.hide.is_empty() and bool(g210._last_visibility.get(4, false)) and bool(g210._last_visibility.get(5, false)), str(ev.hide))
	var g210b := SpawnGate.new()
	g210b.setup(index[210], owner_index_for(lib, 210))
	g210b.set_cf_hero_owner_gate(false)
	ev = g210b.evaluate(Vector2(500, -30), Rect2(-5000, -5000, 1280, 720), hp210, dead210, false)
	check("R14 s210 unarmed CF15 does not trigger before CF1 closes", not g210b.is_triggered(15) and not g210b.is_triggered(1) and not ev.show.has(11), str(ev.show))
	# Trigger head CF1 from a point that is inside CF1 (but outside CF15), then clear it.
	ev = g210b.evaluate(Vector2(419, 500), Rect2(-5000, -5000, 1280, 720), hp210, dead210, false)
	check("R14 s210 head CF1 triggers from inside its box", g210b.is_triggered(1) and not g210b.is_triggered(15), str(ev.show))
	for child in [4, 5, 6, 7]:
		dead210[child] = true
		hp210[child] = 0
	ev = g210b.evaluate(Vector2(500, -30), Rect2(-5000, -5000, 1280, 720), hp210, dead210, false)
	check("R14 s210 CF1 closes and arms successor CF15; same evaluate A ran before close, so CF15 not triggered yet", g210b.is_closed(1) and g210b.is_armed(15) and not g210b.is_triggered(15), str(ev))
	ev = g210b.evaluate(Vector2(100, 450), Rect2(-5000, -5000, 1280, 720), hp210, dead210, false)
	check("R14 s210 hero outside CF15 box -> armed successor stays untriggered", not g210b.is_triggered(15), str(ev.show))
	ev = g210b.evaluate(Vector2(500, -30), Rect2(-5000, -5000, 1280, 720), hp210, dead210, false)
	check("R14 s210 armed CF15 triggers at hero point inside its box and shows a11-13", g210b.is_triggered(15) and ev.show.has(11) and ev.show.has(12) and ev.show.has(13), str(ev.show))

	# ---- s342 owner CF20 mode2 a24; non-owner empty CF26 (slot->a21 kind44) must not arm
	var g342 := SpawnGate.new()
	g342.setup(index[342], owner_index_for(lib, 342))
	var st342 := hp_dead_for(index[342])
	var hp342: Dictionary = st342["hp"]
	var dead342: Dictionary = st342["dead"]
	ev = g342.evaluate(Vector2(200, 450), Rect2(-5000, -5000, 1280, 720), hp342, dead342, false)
	check("R13 s342 default gate=false: CF20 triggers and mode2 a24 shows + latches", g342.is_triggered(20) and ev.show.has(24) and g342._mode2_latched.has(24), str(ev.show))
	check("R14 s342 CF26 is unarmed successor; stays untriggered/hidden while CF20 alive", not g342.is_armed(26) and not g342.is_triggered(26) and not g342.is_closed(26) and not g342.is_exit_released(21), str(ev))
	ev = g342.evaluate(Vector2(1000, 450), Rect2(-5000, -5000, 1280, 720), hp342, dead342, false)
	check("s342 mode2 a24 latched: stays visible after leaving its box (no hide)", ev.hide.is_empty() and bool(g342._last_visibility.get(24, false)), str(ev.hide))
	for child342 in [22, 23, 24, 25, 27, 28, 29, 30, 32]:
		dead342[child342] = true
		hp342[child342] = 0
	ev = g342.evaluate(Vector2(200, 450), Rect2(-5000, -5000, 1280, 720), hp342, dead342, false)
	check("R14 s342 CF20 closes and arms CF26", g342.is_closed(20) and g342.is_armed(26) and not g342.is_triggered(26), str(ev))
	ev = g342.evaluate(Vector2(200, 450), Rect2(-5000, -5000, 1280, 720), hp342, dead342, false)
	check("R14 s342 armed empty CF26 triggers, closes immediately and releases exit a21", g342.is_triggered(26) and g342.is_closed(26) and g342.is_exit_released(21), str(ev))
	ev = g342.evaluate(Vector2(1000, 450), Rect2(-5000, -5000, 1280, 720), hp342, dead342, false)
	check("s342 CF20 children dead incl a24: no hide emitted for dead latched mode2", ev.hide.is_empty() and not bool(g342._last_visibility.get(24, false)), str(ev.hide))

	# ---- hidden orphan priority: s90/a5 never latches/show even under parent CF; mode2 latch isolation
	var g90c := SpawnGate.new()
	g90c.setup(index[90], owner_index_for(lib, 90))
	var hp90c := {}; var dead90c := {}
	for e in index[90]["enemies"]:
		hp90c[int(e["actor_index"])] = int(e.get("hp", 0))
		dead90c[int(e["actor_index"])] = false
	ev = g90c.evaluate(Vector2(500, 300), Rect2(-5000, -5000, 1280, 720), hp90c, dead90c, false)
	check("s90 hidden_orphan a5 never latches into mode2/mode3", not g90c._mode3_latched.has(5) and not g90c._mode2_latched.has(5) and not bool(g90c._last_visibility.get(5, false)), str(ev.show))

	# ---- Round 10/11 P6 snapshot v5 / legacy v1-v4 compatibility / validator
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
	check("snapshot v5 has triggered [1], closed [], mode3_latched [3], mode2_latched [], entry_armed true", int(snap.version) == 5 and snap.get("entry_armed", null) == true and snap.triggered == [1] and snap.closed.is_empty() and snap.mode3_latched == [3] and snap.mode2_latched.is_empty(), str(snap))
	check("validate v5 ok", SpawnGate.validate_snapshot(lib, 4, snap) == "", SpawnGate.validate_snapshot(lib, 4, snap))
	check("validate legacy v1 ok", SpawnGate.validate_snapshot(lib, 4, { "version": 1, "triggered": [1], "closed": [] }) == "")
	check("validate legacy v2 ok (spawned all shown)", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [3, 4, 8] }) == "", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [3, 4, 8] }))
	check("validate legacy v3 ok (mode3_latched only)", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [], "mode3_latched": [3] }) == "")
	check("validate legacy v4 ok (mode3+mode2 latches, no entry_armed key)", SpawnGate.validate_snapshot(lib, 4, { "version": 4, "triggered": [1], "closed": [], "mode3_latched": [3], "mode2_latched": [] }) == "")
	check("validate v5 missing entry_armed accepted (restore defaults true)", SpawnGate.validate_snapshot(lib, 4, { "version": 5, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [] }) == "")
	check("validate v5 entry_armed true ok", SpawnGate.validate_snapshot(lib, 4, { "version": 5, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": true }) == "")
	check("validate v5 entry_armed false ok", SpawnGate.validate_snapshot(lib, 4, { "version": 5, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": false }) == "")
	check("validate v5 non-bool entry_armed (int 1) rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 5, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": 1 }) != "")
	check("validate v5 non-bool entry_armed (string) rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 5, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": "true" }) != "")
	check("validate legacy v4 with entry_armed key rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 4, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": true }) != "")
	check("validate v6 rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 6, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": true }) != "")
	check("validate v4 missing mode2_latched rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 4, "triggered": [1], "closed": [], "mode3_latched": [] }) != "")
	check("validate v4 missing mode3_latched rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 4, "triggered": [1], "closed": [], "mode2_latched": [] }) != "")
	check("validate v4 bad mode2 id rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 4, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [99] }) != "")
	check("validate v4 non-mode2 id (a3 mode3) in mode2_latched rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 4, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [3] }) != "")
	check("validate v4 duplicate mode2 id rejected", SpawnGate.validate_snapshot(lib, 9, { "version": 4, "triggered": [2], "closed": [], "mode3_latched": [], "mode2_latched": [3, 3] }) != "")
	check("validate v4 extra spawned key rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 4, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [], "spawned": [] }) != "")
	check("validate v4 string version rejected", SpawnGate.validate_snapshot(lib, 4, { "version": "4", "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [] }) != "")
	check("validate v4 float version 4.5 rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 4.5, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [] }) != "")
	check("validate v4 bool version rejected", SpawnGate.validate_snapshot(lib, 4, { "version": true, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [] }) != "")
	check("validate v4 non-array mode2_latched rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 4, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": 3 }) != "")
	check("validate v3 missing mode3_latched rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [] }) != "")
	check("validate v3 bad latched id rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [], "mode3_latched": [99] }) != "")
	check("validate v3 non-mode3 latched id (a4 mode1) rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [], "mode3_latched": [4] }) != "")
	check("validate v3 duplicate latched rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [], "mode3_latched": [3, 3] }) != "")
	check("validate v3 with mode2_latched key rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 3, "triggered": [1], "closed": [], "mode3_latched": [], "mode2_latched": [] }) != "")
	check("validate v2 missing spawned rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [] }) != "")
	check("validate v2 bad spawned id rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [99] }) != "")
	check("validate v2 with mode3_latched key rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [], "mode3_latched": [] }) != "")
	check("validate v2 with mode2_latched key rejected", SpawnGate.validate_snapshot(lib, 4, { "version": 2, "triggered": [1], "closed": [], "spawned": [], "mode2_latched": [] }) != "")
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
	check("restore v5 ok", gate4.restore_state(snap))
	check("restore v5 re-triggers", gate4.is_triggered(1))
	check("restore v5 entry_armed true", gate4.is_entry_armed())
	ev = gate4.evaluate(Vector2(10, 700), Rect2(2000, 2000, 1280, 720), hp3, dead3, false)
	check("restore v5: mode3 a3 stays latched, mode1 a4 and mode5 a8 show", ev.show.has(3) and ev.show.has(4) and ev.show.has(8) and not ev.show.has(5) and not ev.show.has(7), str(ev.show))
	# legacy v3 restore keeps mode3 latch only; mode2 starts empty
	var gate4v3 := SpawnGate.create(lib, 4, room4, state, {})
	check("restore legacy v3 ok", gate4v3.restore_state({ "version": 3, "triggered": [1], "closed": [], "mode3_latched": [3] }))
	check("legacy v3 keeps mode3 a3 and empty mode2 latch", gate4v3._mode3_latched.has(3) and gate4v3._mode2_latched.is_empty())
	# legacy v2 restore migrates mode3 latch; mode1 rebuilt from triggered; mode2 migrated when present
	var gate5 := SpawnGate.create(lib, 4, room4, state, {})
	check("restore legacy v2 ok", gate5.restore_state({ "version": 2, "triggered": [1], "closed": [], "spawned": [3, 4, 8] }))
	check("legacy v2 restore migrates only mode3 a3 latch", gate5._mode3_latched.has(3) and not gate5._mode2_latched.has(4) and not gate5._mode2_latched.has(8), str(gate5._mode3_latched))
	ev = gate5.evaluate(Vector2(10, 700), Rect2(2000, 2000, 1280, 720), hp3, dead3, false)
	check("legacy v2 restore: a3 latched, a4 via parent CF, a8 mode5", ev.show.has(3) and ev.show.has(4) and ev.show.has(8), str(ev.show))
	# legacy v2 with mode2 a3 id on s9 migrates into mode2 latch (P6 #4)
	var g9b := SpawnGate.new()
	g9b.setup(index[9], owner_index_for(lib, 9))
	var st9b := hp_dead_for(index[9])
	var hp9b: Dictionary = st9b["hp"]
	var dead9b: Dictionary = st9b["dead"]
	check("restore legacy v2 s9 ok", g9b.restore_state({ "version": 2, "triggered": [2], "closed": [], "spawned": [3, 20, 21] }))
	check("legacy v2 mode2 a3 migrates into mode2 latch", g9b._mode2_latched.has(3) and not g9b._mode3_latched.has(3), str(g9b._mode2_latched))
	ev = g9b.evaluate(Vector2(300, 500), Rect2(2000, 2000, 1280, 720), hp9b, dead9b, false)
	check("legacy v2 mode2 a3 stays visible outside its box after restore", ev.show.has(3) and bool(g9b._last_visibility.get(3, false)), str(ev.show))
	# legacy v3 on s9 has no mode2 latch: first tick re-evaluates, then latches on box hit
	var g9c := SpawnGate.new()
	g9c.setup(index[9], owner_index_for(lib, 9))
	check("restore legacy v3 s9 ok", g9c.restore_state({ "version": 3, "triggered": [2], "closed": [], "mode3_latched": [] }))
	ev = g9c.evaluate(Vector2(300, 500), Rect2(2000, 2000, 1280, 720), hp9b, dead9b, false)
	check("legacy v3 mode2 a3 hidden outside box (no mode2 latch recorded)", not ev.show.has(3) and not bool(g9c._last_visibility.get(3, false)) and g9c._mode2_latched.is_empty(), str(ev.show))
	ev = g9c.evaluate(Vector2(651, 400), Rect2(2000, 2000, 1280, 720), hp9b, dead9b, false)
	check("legacy v3 mode2 a3 latches on first box hit", ev.show.has(3) and g9c._mode2_latched.has(3), str(ev.show))
	# v4 s9 roundtrip preserves mode2 latch
	var st9c := hp_dead_for(index[9])
	var g9d := SpawnGate.new()
	g9d.setup(index[9], owner_index_for(lib, 9))
	g9d.evaluate(Vector2(651, 400), Rect2(0, 0, 1280, 720), st9c["hp"], st9c["dead"], false)
	var snap9: Dictionary = g9d.snapshot()
	check("s9 v5 snapshot records mode2_latched [3] and entry_armed true", int(snap9.version) == 5 and snap9.get("entry_armed", null) == true and snap9.mode2_latched == [3] and SpawnGate.validate_snapshot(lib, 9, snap9) == "", str(snap9))
	var g9e := SpawnGate.new()
	g9e.setup(index[9], owner_index_for(lib, 9))
	check("restore v5 s9 roundtrip ok", g9e.restore_state(snap9))
	ev = g9e.evaluate(Vector2(300, 500), Rect2(0, 0, 1280, 720), st9c["hp"], st9c["dead"], false)
	check("restore v5 s9 keeps mode2 a3 visible outside its box", bool(g9e._last_visibility.get(3, false)) and g9e._mode2_latched.has(3), str(ev))
	# legacy v4 s9 (no entry_armed) restores with armed=true and keeps mode2 latch
	var snap9v4: Dictionary = snap9.duplicate(true)
	snap9v4["version"] = 4
	snap9v4.erase("entry_armed")
	var g9v4 := SpawnGate.new()
	g9v4.setup(index[9], owner_index_for(lib, 9))
	check("restore legacy v4 s9 ok and armed=true", g9v4.restore_state(snap9v4) and g9v4.is_entry_armed() and g9v4._mode2_latched.has(3) and SpawnGate.validate_snapshot(lib, 9, snap9v4) == "")
	# legacy v2 with hidden orphan in spawned must stay hidden
	var g90b := SpawnGate.new()
	g90b.setup(index[90], owner_index_for(lib, 90))
	var hp90b := {}; var dead90b := {}
	for e in index[90]["enemies"]:
		hp90b[int(e["actor_index"])] = int(e.get("hp", 0))
		dead90b[int(e["actor_index"])] = false
	g90b.restore_state({ "version": 2, "triggered": [], "closed": [], "spawned": [5] })
	ev = g90b.evaluate(Vector2(500, 300), Rect2(-5000, -5000, 1280, 720), hp90b, dead90b, false)
	check("legacy v2 hidden_orphan id in spawned stays hidden", not ev.show.has(5) and not bool(g90b._last_visibility.get(5, false)))
	# restore width: missing spawn_gate (empty dict) resets to default and succeeds; bad types fail cleanly
	var g9empty := SpawnGate.new()
	g9empty.setup(index[9], owner_index_for(lib, 9))
	check("restore empty dict (old save without spawn_gate) succeeds as default", g9empty.restore_state({}) and g9empty.snapshot() == SpawnGate.default_snapshot(), str(g9empty.snapshot()))
	check("restore string version rejected", not g9empty.restore_state({ "version": "4", "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": [] }))
	check("restore float 4.5 version rejected", not g9empty.restore_state({ "version": 4.5, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": [] }))
	check("restore bool version rejected", not g9empty.restore_state({ "version": true, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": [] }))
	check("restore non-array triggered rejected", not g9empty.restore_state({ "version": 4, "triggered": 2, "closed": [], "mode3_latched": [], "mode2_latched": [] }))
	check("restore v4 missing latch keys defaults to []", g9empty.restore_state({ "version": 4, "triggered": [2], "closed": [] }) and g9empty._mode2_latched.is_empty() and g9empty._mode3_latched.is_empty())

	# ---- Round 11 entry grace: D=96 playable default, D=0 original faithful, snapshot v5 entry_armed
	var ew20 := Vector2(160, 576)
	var st20 := hp_dead_for(index[20])
	var hp20: Dictionary = st20["hp"]
	var dead20: Dictionary = st20["dead"]
	var g20r := SpawnGate.new()
	g20r.setup(index[20], owner_index_for(lib, 20))
	check("R11 defaults: entry grace 96 and unbound gate is armed", g20r.entry_grace_distance == 96.0 and g20r.is_entry_armed() and not g20r._entry_anchor_bound)
	g20r.begin_entry(ew20)
	check("R11 begin_entry binds anchor and suspends at D=96", not g20r.is_entry_armed() and g20r._entry_anchor_bound and g20r._entry_anchor == ew20)
	ev = g20r.evaluate(ew20, Rect2(ew20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 s20 entry frame0 suspended: CF29 not triggered, a27/a28 hidden", not g20r.is_entry_armed() and not g20r.is_triggered(29) and not ev.show.has(27) and not ev.show.has(28), str(ev.show))
	var p95_20 := ew20 + Vector2(95, 0)
	ev = g20r.evaluate(p95_20, Rect2(p95_20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 s20 95px still suspended and CF29 not triggered", not g20r.is_entry_armed() and not g20r.is_triggered(29) and not ev.show.has(27) and not ev.show.has(28), str(ev.show))
	var p96_20 := ew20 + Vector2(96, 0)
	ev = g20r.evaluate(p96_20, Rect2(p96_20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 s20 96px arms once and CF29 triggers with a27/a28", g20r.is_entry_armed() and g20r.is_triggered(29) and ev.show.has(27) and ev.show.has(28), str(ev.show))
	ev = g20r.evaluate(ew20, Rect2(ew20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 armed never retracts when walking back to entry", g20r.is_entry_armed() and g20r.is_triggered(29) and bool(g20r._last_visibility.get(27, false)) and bool(g20r._last_visibility.get(28, false)), str(ev))
	# D=0 is original faithful: first tick at entry triggers CF29
	var g20f := SpawnGate.new()
	g20f.setup(index[20], owner_index_for(lib, 20))
	g20f.set_entry_grace_distance(0.0)
	g20f.begin_entry(ew20)
	ev = g20f.evaluate(ew20, Rect2(ew20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 D=0 faithful: s20 entry frame0 triggers CF29 and shows a27/a28", g20f.is_entry_armed() and g20f.is_triggered(29) and ev.show.has(27) and ev.show.has(28), str(ev.show))
	# set_entry_anchor only rebinds, never changes armed
	var g20a := SpawnGate.new()
	g20a.setup(index[20], owner_index_for(lib, 20))
	g20a.begin_entry(ew20)
	g20a.set_entry_anchor(ew20 + Vector2(200, 0))
	check("R11 set_entry_anchor only rebinds, keeps suspended", not g20a.is_entry_armed() and g20a._entry_anchor == ew20 + Vector2(200, 0))
	ev = g20a.evaluate(ew20, Rect2(ew20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 after rebind anchor, distance>=96 from new anchor arms", g20a.is_entry_armed() and g20a.is_triggered(29), str(ev.show))
	g20a.setup(index[20], owner_index_for(lib, 20))
	check("R11 setup resets entry anchor/armed", g20a.is_entry_armed() and not g20a._entry_anchor_bound)
	# snapshot v5 carries entry_armed=false and restore keeps it suspended until 96px from restore anchor
	var g20s := SpawnGate.new()
	g20s.setup(index[20], owner_index_for(lib, 20))
	g20s.begin_entry(ew20)
	var snap_unarmed: Dictionary = g20s.snapshot()
	check("R11 v5 snapshot records entry_armed false", int(snap_unarmed.version) == 5 and snap_unarmed.get("entry_armed", null) == false and SpawnGate.validate_snapshot(lib, 20, snap_unarmed) == "", str(snap_unarmed))
	var g20r2 := SpawnGate.new()
	g20r2.setup(index[20], owner_index_for(lib, 20))
	check("R11 restore v5 unarmed ok", g20r2.restore_state(snap_unarmed))
	g20r2.set_entry_anchor(ew20)
	ev = g20r2.evaluate(ew20, Rect2(ew20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 restored v5 unarmed stays suspended at reload point", not g20r2.is_entry_armed() and not g20r2.is_triggered(29) and not ev.show.has(27), str(ev.show))
	var p95r := ew20 + Vector2(95, 0)
	ev = g20r2.evaluate(p95r, Rect2(p95r - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 restored v5 unarmed 95px still suspended", not g20r2.is_entry_armed() and not g20r2.is_triggered(29) and not ev.show.has(27), str(ev.show))
	var p96r := ew20 + Vector2(96, 0)
	ev = g20r2.evaluate(p96r, Rect2(p96r - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 restored v5 unarmed 96px arms and shows a27/a28", g20r2.is_entry_armed() and g20r2.is_triggered(29) and ev.show.has(27) and ev.show.has(28), str(ev.show))
	# v5 unarmed with already-triggered CF keeps triggered (trigger state is independent of entry_armed)
	var g20p := SpawnGate.new()
	g20p.setup(index[20], owner_index_for(lib, 20))
	check("R11 restore v5 unarmed with triggered [29] ok", g20p.restore_state({ "version": 5, "triggered": [29], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": false }))
	g20p.set_entry_anchor(ew20)
	ev = g20p.evaluate(ew20, Rect2(ew20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 v5 unarmed keeps triggered CF29 triggered and shows its mode1", not g20p.is_entry_armed() and g20p.is_triggered(29) and bool(g20p._last_visibility.get(27, false)) and bool(g20p._last_visibility.get(28, false)), str(ev.show))
	# legacy v1-v4 restore is always armed=true (old saves never re-suspend)
	var g20v4 := SpawnGate.new()
	g20v4.setup(index[20], owner_index_for(lib, 20))
	check("R11 restore legacy v4 ok and armed=true", g20v4.restore_state({ "version": 4, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": [] }) and g20v4.is_entry_armed())
	ev = g20v4.evaluate(ew20, Rect2(ew20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 legacy v4 restored room triggers CF29 on first eval", g20v4.is_triggered(29) and ev.show.has(27) and ev.show.has(28), str(ev.show))
	# owner gate=false baseline: entry grace suspends all CFs, after 96px both non-owner CF8/22 trigger by point
	var g20off := SpawnGate.new()
	g20off.setup(index[20], owner_index_for(lib, 20))
	g20off.set_cf_hero_owner_gate(false)
	g20off.begin_entry(ew20)
	ev = g20off.evaluate(ew20, Rect2(ew20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R11 gate=false entry frame0 suspended (no CF8/22/29)", not g20off.is_entry_armed() and not g20off.is_triggered(8) and not g20off.is_triggered(22) and not g20off.is_triggered(29), str(ev.show))
	ev = g20off.evaluate(p96_20, Rect2(p96_20 - Vector2(640, 360), Vector2(1280, 720)), hp20, dead20, false)
	check("R14 after 96px only head CF29 triggers; unarmed CF22/8 stay hidden", g20off.is_entry_armed() and g20off.is_triggered(29) and not g20off.is_triggered(22) and not g20off.is_triggered(8) and not g20off._last_visibility.get(5, false) and bool(g20off._last_visibility.get(27, false)), str(ev.show))
	# mode5 unaffected by entry grace (s14 entry 256,544; mode5 a16 always visible)
	var ew14 := Vector2(256, 544)
	var st14r11 := hp_dead_for(index[14])
	var g14e := SpawnGate.new()
	g14e.setup(index[14], owner_index_for(lib, 14))
	g14e.begin_entry(ew14)
	ev = g14e.evaluate(ew14, Rect2(ew14 - Vector2(640, 360), Vector2(1280, 720)), st14r11["hp"], st14r11["dead"], false)
	check("R11 mode5 a16 visible at entry while CF4 suspended", not g14e.is_entry_armed() and not g14e.is_triggered(4) and bool(g14e._last_visibility.get(16, false)) and ev.show.has(16) and not ev.show.has(8) and not ev.show.has(9), str(ev.show))

	# ---- Round 13: owner gate defaults OFF; R12 owner-blocked exclusions rolled back
	var g20x := SpawnGate.new()
	g20x.setup(index[20], owner_index_for(lib, 20))
	check("R13 s20 default gate=false: CF_HERO_OWNER_GATE_DEFAULT false and no CF owner-blocked", SpawnGate.CF_HERO_OWNER_GATE_DEFAULT == false and not g20x.cf_hero_owner_gate and not g20x.is_cf_owner_blocked(8) and not g20x.is_cf_owner_blocked(22) and not g20x.is_cf_owner_blocked(29))
	var r13_all_countable := true
	for aid21 in [3, 4, 5, 6, 7, 9, 18, 19, 23, 24, 25, 26, 34, 35]:
		if g20x.is_owner_blocked_enemy(aid21) or g20x.is_clear_excluded(aid21) or g20x.is_default_hidden(aid21):
			r13_all_countable = false
	check("R13 s20 14 non-owner children are NOT clear-excluded (all count for clear)", r13_all_countable)
	check("R13 s20 owner chain children not excluded", not g20x.is_clear_excluded(27) and not g20x.is_clear_excluded(33))
	check("R13 s20 exit17 stays gated until CF8 actually closes", not g20x.is_exit_released(17) and not g20x.is_triggered(8) and not g20x.is_closed(8))
	# s342 empty children CF26: under gate=false it triggers and closes normally, releasing exit21
	var g342x := SpawnGate.new()
	g342x.setup(index[342], owner_index_for(lib, 342))
	var st342x := hp_dead_for(index[342])
	var ev342x := g342x.evaluate(Vector2(200, 450), Rect2(-5000, -5000, 1280, 720), st342x["hp"], st342x["dead"], false)
	check("R14 s342 unarmed CF26 stays untriggered/gated while owner CF20 alive", not g342x.is_triggered(26) and not g342x.is_closed(26) and not g342x.is_exit_released(21), str(ev342x))
	# s75 exit14 is shared by CF1 and CF16: stays gated until one of them actually closes
	var g75x := SpawnGate.new()
	g75x.setup(index[75], owner_index_for(lib, 75))
	check("R13 s75 shared exit14 is gated (not derived released) and CF16 children are countable", not g75x.is_cf_owner_blocked(16) and not g75x.is_clear_excluded(4) and not g75x.is_exit_released(14))
	# explicit owner gate ON remains diagnostic only: no clear/exit exclusion or derived release
	var g20onx := SpawnGate.new()
	g20onx.setup(index[20], owner_index_for(lib, 20))
	g20onx.set_cf_hero_owner_gate(true)
	check("R13 explicit owner gate ON keeps predicates but never excludes clear or derives exit release", g20onx.is_cf_owner_blocked(8) and g20onx.is_owner_blocked_enemy(3) and not g20onx.is_clear_excluded(3) and not g20onx.is_exit_released(17))
	var g342onx := SpawnGate.new()
	g342onx.setup(index[342], owner_index_for(lib, 342))
	g342onx.set_cf_hero_owner_gate(true)
	check("R13 explicit owner gate ON: s342 exit21 not auto-released without trigger/close", g342onx.is_cf_owner_blocked(26) and not g342onx.is_exit_released(21) and not g342onx.is_triggered(26) and not g342onx.is_closed(26))

	# ---- Round 14: CF relay chain unit cases (s111 1->8->9, s148 8->7->6->4, s157 7->6->5->1, s158 ring, s302 door link)
	var g111 := SpawnGate.new()
	g111.setup(index[111], owner_index_for(lib, 111))
	check("R14 s111 chain 1->8->9, head=1 armed only", g111.chain_head_ids() == [1] and g111.next_cf_of(1) == 8 and g111.next_cf_of(8) == 9 and g111.next_cf_of(9) == -1 and g111.is_armed(1) and not g111.is_armed(8) and not g111.is_armed(9))
	var st111 := hp_dead_for(index[111])
	var hp111: Dictionary = st111["hp"]; var dead111: Dictionary = st111["dead"]
	var in111 := Vector2(900, 400)
	var ev111 := g111.evaluate(in111, Rect2(-5000, -5000, 1280, 720), hp111, dead111, false)
	check("R14 s111 head CF1 triggers; children a5/a6 are mode2 and hidden until own box", g111.is_triggered(1) and not ev111.show.has(5) and not ev111.show.has(6) and not g111.is_triggered(8), str(ev111.show))
	dead111[5] = true; dead111[6] = true; hp111[5] = 0; hp111[6] = 0
	ev111 = g111.evaluate(Vector2(200, 500), Rect2(-5000, -5000, 1280, 720), hp111, dead111, false)
	check("R14 s111 CF1 closes and arms CF8; wrong hero position leaves CF8 untriggered", g111.is_closed(1) and g111.is_armed(8) and not g111.is_triggered(8), str(ev111))
	ev111 = g111.evaluate(in111, Rect2(-5000, -5000, 1280, 720), hp111, dead111, false)
	check("R14 s111 armed CF8 triggers by hero point and shows mode1 a7/a10/a11", g111.is_triggered(8) and ev111.show.has(7) and ev111.show.has(10) and ev111.show.has(11) and not g111.is_triggered(9), str(ev111.show))
	var g148 := SpawnGate.new()
	g148.setup(index[148], owner_index_for(lib, 148))
	check("R14 s148 tower chain 8->7->6->4 head8 armed only; exit CF4 tail", g148.chain_head_ids() == [8] and g148.next_cf_of(8) == 7 and g148.next_cf_of(7) == 6 and g148.next_cf_of(6) == 4 and g148.next_cf_of(4) == -1 and g148.is_armed(8) and not g148.is_armed(7) and not g148.is_exit_released(5))
	var g157 := SpawnGate.new()
	g157.setup(index[157], owner_index_for(lib, 157))
	check("R14 s157 tower chain 7->6->5->1 head7 armed only; exit CF1 tail", g157.chain_head_ids() == [7] and g157.next_cf_of(7) == 6 and g157.next_cf_of(6) == 5 and g157.next_cf_of(5) == 1 and g157.next_cf_of(1) == -1 and g157.is_armed(7) and not g157.is_armed(1))
	var g158 := SpawnGate.new()
	g158.setup(index[158], owner_index_for(lib, 158))
	check("R14 s158 ring 4->3->2->3 head4 only armed; ring next kept", g158.chain_head_ids() == [4] and g158.next_cf_of(4) == 3 and g158.next_cf_of(3) == 2 and g158.next_cf_of(2) == 3 and g158.is_armed(4) and not g158.is_armed(3) and not g158.is_armed(2))
	var st158 := hp_dead_for(index[158])
	var hp158: Dictionary = st158["hp"]; var dead158: Dictionary = st158["dead"]
	var in158 := Vector2(500, 400)
	var ev158 := g158.evaluate(in158, Rect2(-5000, -5000, 1280, 720), hp158, dead158, false)
	check("R14 s158 only CF4 triggers first", g158.is_triggered(4) and not g158.is_triggered(3) and not g158.is_triggered(2), str(ev158.show))
	var chain158 := {4: [5, 6, 9, 10], 3: [7, 11, 12, 13, 14, 15, 16, 17], 2: [8, 18, 19, 20, 21, 22, 23, 24]}
	for cfid in [4, 3, 2]:
		for aid in chain158[cfid]:
			dead158[aid] = true; hp158[aid] = 0
		for step in range(2):
			ev158 = g158.evaluate(in158, Rect2(-5000, -5000, 1280, 720), hp158, dead158, false)
	check("R14 s158 ring 4->3->2 all trigger/close; re-arm closed CF3 is no-op; exit1 released", g158.is_closed(4) and g158.is_closed(3) and g158.is_closed(2) and g158.is_triggered(3) and g158.is_exit_released(1), str(ev158))
	var snap158_after: Dictionary = g158.snapshot()
	var ev158_extra: Dictionary = g158.evaluate(in158, Rect2(-5000, -5000, 1280, 720), hp158, dead158, false)
	check("R14 s158 ring closed CF3 re-arm no-op is idempotent (snapshot unchanged, no show)", g158.snapshot() == snap158_after and ev158_extra.show.is_empty(), str(ev158_extra))
	var g302 := SpawnGate.new()
	g302.setup(index[302], owner_index_for(lib, 302))
	check("R14 s302 single CF raw23 points door -> next_cf=-1, self head armed", g302.chain_head_ids() == [1] and g302.next_cf_of(1) == -1 and g302.is_armed(1))
	# Round 14 mid-wave snapshot v5 (no new persisted fields): armed/relay derived from closed+heads
	var gs111 := SpawnGate.new()
	gs111.setup(index[111], owner_index_for(lib, 111))
	var sts111 := hp_dead_for(index[111])
	var hps111: Dictionary = sts111["hp"]; var deads111: Dictionary = sts111["dead"]
	gs111.evaluate(in111, Rect2(-5000, -5000, 1280, 720), hps111, deads111, false)
	var snap_mid1: Dictionary = gs111.snapshot()
	var gr111a := SpawnGate.new(); gr111a.setup(index[111], owner_index_for(lib, 111))
	check("R14 s111 mid-wave snapshot restore: CF1 triggered, CF8 unarmed, v5 snapshot identical", gr111a.restore_state(snap_mid1) and gr111a.snapshot() == snap_mid1 and gr111a.is_triggered(1) and not gr111a.is_closed(1) and not gr111a.is_armed(8) and not gr111a.is_triggered(8) and SpawnGate.validate_snapshot(lib, 111, snap_mid1) == "")
	deads111[5] = true; deads111[6] = true; hps111[5] = 0; hps111[6] = 0
	gs111.evaluate(Vector2(200, 500), Rect2(-5000, -5000, 1280, 720), hps111, deads111, false)
	var snap_mid2: Dictionary = gs111.snapshot()
	var gr111b := SpawnGate.new(); gr111b.setup(index[111], owner_index_for(lib, 111))
	check("R14 s111 snapshot after CF1 close: restore rebuilds armed CF8, successor still untriggered", gr111b.restore_state(snap_mid2) and gr111b.snapshot() == snap_mid2 and gr111b.is_closed(1) and gr111b.is_armed(8) and not gr111b.is_triggered(8) and not gr111b.is_closed(8) and not gr111b.is_armed(9))
	# legacy v1-v4 snapshots stay readable and rebuild relay armed state (v4 + v1-v3)
	var sv4: Dictionary = snap_mid2.duplicate(true); sv4["version"] = 4; sv4.erase("entry_armed")
	var grv4 := SpawnGate.new(); grv4.setup(index[111], owner_index_for(lib, 111))
	check("R14 legacy v4 restore with chain: entry armed true, CF1 closed, CF8 armed, valid", SpawnGate.validate_snapshot(lib, 111, sv4) == "" and grv4.restore_state(sv4) and grv4.is_entry_armed() and grv4.is_closed(1) and grv4.is_armed(8) and not grv4.is_triggered(8))
	var sv3: Dictionary = {"version": 3, "triggered": [1], "closed": [], "mode3_latched": []}
	var grv3 := SpawnGate.new(); grv3.setup(index[111], owner_index_for(lib, 111))
	check("R14 legacy v3 restore with chain: CF1 triggered, CF8 unarmed, valid", SpawnGate.validate_snapshot(lib, 111, sv3) == "" and grv3.restore_state(sv3) and grv3.is_triggered(1) and not grv3.is_closed(1) and not grv3.is_armed(8))
	var sv2: Dictionary = {"version": 2, "triggered": [1], "closed": [], "spawned": []}
	var grv2 := SpawnGate.new(); grv2.setup(index[111], owner_index_for(lib, 111))
	check("R14 legacy v2 restore with chain: CF1 triggered, CF8 unarmed, valid", SpawnGate.validate_snapshot(lib, 111, sv2) == "" and grv2.restore_state(sv2) and grv2.is_triggered(1) and not grv2.is_armed(8))
	var sv1: Dictionary = {"version": 1, "triggered": [1], "closed": []}
	var grv1 := SpawnGate.new(); grv1.setup(index[111], owner_index_for(lib, 111))
	check("R14 legacy v1 restore with chain: CF1 triggered, CF8 unarmed, valid", SpawnGate.validate_snapshot(lib, 111, sv1) == "" and grv1.restore_state(sv1) and grv1.is_triggered(1) and not grv1.is_armed(8))
	# diagnostic switch off restores Round13 all-CF-armed baseline
	var g20sw := SpawnGate.new()
	g20sw.setup(index[20], owner_index_for(lib, 20))
	g20sw.set_cf_relay_chain(false)
	check("R14 diagnostic relay off restores all CF armed", g20sw.is_armed(29) and g20sw.is_armed(22) and g20sw.is_armed(8))
	# legacy synthetic scene without next_cf keys fails open to all CF armed
	var gsyn := SpawnGate.new()
	gsyn.setup({"scene_id": 9999, "cfs": [{"actor_index": 1, "rec15": 0, "box": [0, 0, 100, 100], "slots": []}, {"actor_index": 2, "rec15": 0, "box": [0, 0, 100, 100], "slots": []}], "enemies": []}, 1)
	check("R14 legacy synthetic runtime without next_cf fails open all CF armed", gsyn.is_armed(1) and gsyn.is_armed(2))

	print("GATE_UNIT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)