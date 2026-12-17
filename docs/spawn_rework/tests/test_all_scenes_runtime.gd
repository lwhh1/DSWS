extends SceneTree
## Round 8 runtime sweep: every one of the 226 runtime scenes is set up with the real
## compiled spawn_runtime table and exercised through SpawnGate (all CFs, every mode2
## box boundary, every mode3 target-death unlock, snapshot v3 validate/restore).

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var runtime: Variant = lib.read_json("spawn_runtime.json")
	var scenes: Array = runtime["scenes"]
	var setup_bad := 0
	var initial_bad := 0
	var trigger_bad := 0
	var far_bad := 0
	var mode2_bad := 0
	var mode3_bad := 0
	var snap_bad := 0
	var mode2_checked := 0
	var mode3_checked := 0
	var cf_checked := 0
	var enemies_checked := 0
	var failures: Array[String] = []
	for sc in scenes:
		var sid := int(sc["scene_id"])
		var gate := SpawnGate.new()
		gate.setup(sc)
		if gate.cf_count() != sc["cfs"].size() or gate.enemy_count() != sc["enemies"].size():
			setup_bad += 1
			failures.append("setup s%d" % sid)
		var hp := {}
		var dead := {}
		var enemy_modes := {}
		var enemy_override := {}
		for e in sc["enemies"]:
			var ai := int(e["actor_index"])
			hp[ai] = int(e.get("hp", 0))
			dead[ai] = false
			enemy_modes[ai] = int(e.get("mode", 0))
			enemy_override[ai] = str(e.get("runtime_override", "none"))
		enemies_checked += sc["enemies"].size()
		# initial far evaluation: only mode5 should be visible; hidden overrides stay hidden
		var far_point := Vector2(-100000.0, -100000.0)
		var far_rect := Rect2(-200000.0, -200000.0, 1280.0, 720.0)
		var ev: Dictionary = gate.evaluate(far_point, far_rect, hp, dead, false)
		for shown in ev.show:
			var ai2 := int(shown)
			if enemy_modes.get(ai2, -1) != 5 or enemy_override.get(ai2, "none") in ["hidden_orphan", "dead_hidden"]:
				initial_bad += 1
				failures.append("initial show s%d/a%d mode%d" % [sid, ai2, enemy_modes.get(ai2, -1)])
		# trigger every CF once by its rec15 rule
		for cf in sc["cfs"]:
			cf_checked += 1
			var rec15 := int(cf.get("rec15", 0))
			var box: Array = cf["box"]
			var cx := (float(box[0]) + float(box[2])) * 0.5
			var cy := (float(box[1]) + float(box[3])) * 0.5
			if rec15 == 0:
				gate.evaluate(Vector2(cx, cy), far_rect, hp, dead, false)
			elif rec15 == 1:
				gate.evaluate(far_point, Rect2(cx - 640.0, cy - 360.0, 1280.0, 720.0), hp, dead, false)
			else:
				failures.append("unexpected rec15 s%d/a%d=%d" % [sid, int(cf["actor_index"]), rec15])
				trigger_bad += 1
			if not gate.is_triggered(int(cf["actor_index"])):
				trigger_bad += 1
				failures.append("cf not triggered s%d/a%d rec15=%d" % [sid, int(cf["actor_index"]), rec15])
		# far evaluation after all CFs triggered:
		#   mode1 (non-hidden) and mode5 visible; mode2 hidden (far point outside all boxes);
		#   no hidden override visible; no mode3 visible before its target is damaged/dead.
		ev = gate.evaluate(far_point, far_rect, hp, dead, false)
		for ai3 in enemy_modes:
			var vis := bool(gate._last_visibility.get(ai3, false))
			var mode3 := int(enemy_modes[ai3])
			var ov := str(enemy_override[ai3])
			if ov in ["hidden_orphan", "dead_hidden"] and vis:
				far_bad += 1
				failures.append("hidden override visible s%d/a%d" % [sid, ai3])
			if mode3 == 2 and vis:
				far_bad += 1
				failures.append("mode2 visible at far point s%d/a%d" % [sid, ai3])
			if mode3 == 3 and vis:
				far_bad += 1
				failures.append("mode3 visible before target damage s%d/a%d" % [sid, ai3])
			if mode3 == 1 and not vis:
				# mode1 with real_cf parent must be visible; dual/null parents stay hidden by design
				var e1: Dictionary = gate._enemies[ai3]
				if str(e1.get("parent_class", "")) == "real_cf" and not (ov in ["hidden_orphan", "dead_hidden"]):
					far_bad += 1
					failures.append("mode1 not visible s%d/a%d" % [sid, ai3])
		# every mode2 original box: hero point at box center shows that actor; far point hides all mode2
		for e in sc["enemies"]:
			if int(e.get("mode", 0)) != 2:
				continue
			var ai := int(e["actor_index"])
			if str(e.get("runtime_override", "none")) in ["hidden_orphan", "dead_hidden"]:
				continue
			mode2_checked += 1
			var b: Array = e["box"]
			var bx := (float(b[0]) + float(b[2])) * 0.5
			var by := (float(b[1]) + float(b[3])) * 0.5
			gate.evaluate(Vector2(bx, by), far_rect, hp, dead, false)
			if not bool(gate._last_visibility.get(ai, false)):
				mode2_bad += 1
				failures.append("mode2 box center not shown s%d/a%d" % [sid, ai])
		gate.evaluate(far_point, far_rect, hp, dead, false)
		for e in sc["enemies"]:
			if int(e.get("mode", 0)) != 2:
				continue
			var ai4 := int(e["actor_index"])
			if bool(gate._last_visibility.get(ai4, false)):
				mode2_bad += 1
				failures.append("mode2 still shown at far point s%d/a%d" % [sid, ai4])
		# snapshot v3 validate + restore roundtrip (after CF trigger / mode2 evaluation)
		var snap: Dictionary = gate.snapshot()
		if int(snap.get("version", 0)) != 3 or SpawnGate.validate_snapshot(lib, sid, snap) != "":
			snap_bad += 1
			failures.append("snapshot validate s%d %s" % [sid, SpawnGate.validate_snapshot(lib, sid, snap)])
		var restored := SpawnGate.new()
		restored.setup(sc)
		if not restored.restore_state(snap) or restored.snapshot() != snap:
			snap_bad += 1
			failures.append("snapshot restore s%d" % sid)
		# every mode3 actor: trigger target dead (and dual parent dead if needed) -> actor shows
		for e in sc["enemies"]:
			if int(e.get("mode", 0)) != 3:
				continue
			var ai5 := int(e["actor_index"])
			if str(e.get("runtime_override", "none")) in ["hidden_orphan", "dead_hidden"]:
				continue
			if e.get("target_actor") == null:
				continue
			var target := int(e["target_actor"])
			if target == ai5:
				continue  # target is self: actor death prevents visibility; no such live case in data
			var parent_class := "" if e.get("parent_class") == null else str(e.get("parent_class"))
			var dead3: Dictionary = dead.duplicate()
			var hp3: Dictionary = hp.duplicate()
			dead3[target] = true
			hp3[target] = 0
			if parent_class == "dual" and e.get("parent_actor") != null:
				var parent := int(e["parent_actor"])
				if parent == ai5:
					continue
				dead3[parent] = true
			if parent_class != "real_cf" and parent_class != "dual":
				continue
			mode3_checked += 1
			gate.evaluate(far_point, far_rect, hp3, dead3, false)
			if not bool(gate._last_visibility.get(ai5, false)):
				mode3_bad += 1
				failures.append("mode3 not shown on target dead s%d/a%d target%d" % [sid, ai5, target])
	print("ALL_SCENES_RUNTIME checked_scenes=%d cf=%d enemies=%d mode2=%d mode3=%d" % [scenes.size(), cf_checked, enemies_checked, mode2_checked, mode3_checked])
	print("ALL_SCENES_RUNTIME failures setup=%d initial=%d trigger=%d far=%d mode2=%d mode3=%d snapshot=%d" % [setup_bad, initial_bad, trigger_bad, far_bad, mode2_bad, mode3_bad, snap_bad])
	for msg in failures.slice(0, 30):
		print("FAIL ", msg)
	var failed_categories := 0
	for count_bad in [setup_bad, initial_bad, trigger_bad, far_bad, mode2_bad, mode3_bad, snap_bad]:
		if count_bad > 0:
			failed_categories += 1
	print("ALL_SCENES_RUNTIME passed=%d failed=%d" % [7 - failed_categories, failed_categories])
	quit(0 if failures.is_empty() else 1)