extends SceneTree
## Round 10 runtime sweep: every one of the 226 runtime scenes is set up with the real
## compiled spawn_runtime table + a0 owner_index and exercised through SpawnGate:
##   faithful default  = owner gate ON (only CF whose actor_index == a0.raw19 triggers),
##                        mode2 one-shot latch (leave does not hide), snapshot v4;
##   baseline mode     = owner gate OFF + mode2 rehide ON (legacy 708d772 parity).
## Covers CF trigger rules, mode1/mode2/mode3 visibility, non-owner suppression,
## snapshot validate/restore and static counts.

func _fail(failures: Array[String], msg: String) -> void:
	failures.append(msg)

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
	var off_bad := 0
	var mode2_checked := 0
	var mode3_checked := 0
	var cf_checked := 0
	var enemies_checked := 0
	var owner_cf_checked := 0
	var nonowner_cf_checked := 0
	var mode2_owner_checked := 0
	var mode2_nonowner_checked := 0
	var mode3_nonowner_checked := 0
	var baseline_cf_checked := 0
	var failures: Array[String] = []
	for sc in scenes:
		var sid := int(sc["scene_id"])
		var room: Variant = lib.read_json("scenes/%d.json" % sid)
		var owner_index := SpawnGate.hero_owner_index_from_room(lib, room)
		if owner_index < 0:
			setup_bad += 1
			_fail(failures, "missing a0 raw19 s%d" % sid)
		var gate := SpawnGate.new()
		gate.setup(sc, owner_index)
		if gate.cf_count() != sc["cfs"].size() or gate.enemy_count() != sc["enemies"].size():
			setup_bad += 1
			_fail(failures, "setup s%d" % sid)
		var owner_cf_ids := {}
		for cf0 in sc["cfs"]:
			if int(cf0["actor_index"]) == owner_index:
				owner_cf_ids[int(cf0["actor_index"])] = true
		if owner_cf_ids.is_empty():
			setup_bad += 1
			_fail(failures, "owner CF missing s%d owner=%d" % [sid, owner_index])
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
		# 1) initial far evaluation (owner gate ON, nothing triggered): only mode5 visible; hidden overrides stay hidden
		var far_point := Vector2(-100000.0, -100000.0)
		var far_rect := Rect2(-200000.0, -200000.0, 1280.0, 720.0)
		var ev: Dictionary = gate.evaluate(far_point, far_rect, hp, dead, false)
		for ai2 in enemy_modes:
			var m0 := int(enemy_modes[ai2])
			var ov0 := str(enemy_override[ai2])
			var vis0 := bool(gate._last_visibility.get(ai2, false))
			if ov0 in ["hidden_orphan", "dead_hidden"] and vis0:
				initial_bad += 1
				_fail(failures, "initial hidden override visible s%d/a%d" % [sid, ai2])
			elif m0 == 5 and not vis0:
				initial_bad += 1
				_fail(failures, "initial mode5 not visible s%d/a%d" % [sid, ai2])
			elif m0 in [1, 2, 3] and vis0:
				initial_bad += 1
				_fail(failures, "initial mode%d visible before CF trigger s%d/a%d" % [m0, sid, ai2])
		# 2) trigger every CF once by its rec15 rule: only owner CF may trigger; non-owner must stay untriggered
		for cf in sc["cfs"]:
			cf_checked += 1
			var cf_id := int(cf["actor_index"])
			var expect_owner := owner_cf_ids.has(cf_id)
			if expect_owner:
				owner_cf_checked += 1
			else:
				nonowner_cf_checked += 1
			var rec15 := int(cf.get("rec15", 0))
			var box: Array = cf["box"]
			var cx := (float(box[0]) + float(box[2])) * 0.5
			var cy := (float(box[1]) + float(box[3])) * 0.5
			if rec15 == 0:
				gate.evaluate(Vector2(cx, cy), far_rect, hp, dead, false)
			elif rec15 == 1:
				gate.evaluate(far_point, Rect2(cx - 640.0, cy - 360.0, 1280.0, 720.0), hp, dead, false)
			else:
				_fail(failures, "unexpected rec15 s%d/a%d=%d" % [sid, cf_id, rec15])
				trigger_bad += 1
			var trig := gate.is_triggered(cf_id)
			if expect_owner and not trig:
				trigger_bad += 1
				_fail(failures, "owner cf not triggered s%d/a%d rec15=%d" % [sid, cf_id, rec15])
			if not expect_owner and trig:
				trigger_bad += 1
				_fail(failures, "non-owner cf triggered s%d/a%d" % [sid, cf_id])
		# 3) far evaluation after owner CF triggered (mode2 checked separately below):
		#    mode1 under triggered owner CF visible, under non-owner CF hidden; mode3 hidden before damage;
		#    hidden overrides never visible; mode5 visible.
		ev = gate.evaluate(far_point, far_rect, hp, dead, false)
		for ai3 in enemy_modes:
			var vis := bool(gate._last_visibility.get(ai3, false))
			var m3 := int(enemy_modes[ai3])
			var ov := str(enemy_override[ai3])
			if ov in ["hidden_orphan", "dead_hidden"]:
				if vis:
					far_bad += 1
					_fail(failures, "hidden override visible s%d/a%d" % [sid, ai3])
				continue
			if m3 == 3 and vis:
				far_bad += 1
				_fail(failures, "mode3 visible before target damage s%d/a%d" % [sid, ai3])
			if m3 == 5 and not vis:
				far_bad += 1
				_fail(failures, "mode5 not visible s%d/a%d" % [sid, ai3])
			if m3 == 1:
				var e1: Dictionary = gate._enemies[ai3]
				if str(e1.get("parent_class", "")) == "real_cf":
					var parent_cf := -1 if e1.get("parent_actor") == null else int(e1["parent_actor"])
					var should_show := gate.is_triggered(parent_cf)
					if should_show != vis:
						far_bad += 1
						_fail(failures, "mode1 visibility mismatch s%d/a%d parent_cf=%d triggered=%s vis=%s" % [sid, ai3, parent_cf, str(should_show), str(vis)])
		# 4) every mode2: owner-CF mode2 shows at box center and stays visible at far (one-shot latch);
		#    non-owner-CF mode2 never shows even at box center.
		for e in sc["enemies"]:
			if int(e.get("mode", 0)) != 2:
				continue
			var ai := int(e["actor_index"])
			var parent2 := -1 if e.get("parent_actor") == null else int(e["parent_actor"])
			var parent_on := gate.is_triggered(parent2)
			if parent_on:
				mode2_owner_checked += 1
			else:
				mode2_nonowner_checked += 1
			mode2_checked += 1
			var b: Array = e["box"]
			var bx := (float(b[0]) + float(b[2])) * 0.5
			var by := (float(b[1]) + float(b[3])) * 0.5
			gate.evaluate(Vector2(bx, by), far_rect, hp, dead, false)
			var vis_box := bool(gate._last_visibility.get(ai, false))
			if parent_on and not vis_box:
				mode2_bad += 1
				_fail(failures, "mode2 box center not shown s%d/a%d" % [sid, ai])
			if not parent_on and vis_box:
				mode2_bad += 1
				_fail(failures, "non-owner mode2 shown at box center s%d/a%d" % [sid, ai])
		gate.evaluate(far_point, far_rect, hp, dead, false)
		for e in sc["enemies"]:
			if int(e.get("mode", 0)) != 2:
				continue
			var ai4 := int(e["actor_index"])
			var parent4 := -1 if e.get("parent_actor") == null else int(e["parent_actor"])
			var parent_on4 := gate.is_triggered(parent4)
			var vis4 := bool(gate._last_visibility.get(ai4, false))
			if parent_on4 and not vis4:
				mode2_bad += 1
				_fail(failures, "mode2 not latched after leaving box s%d/a%d" % [sid, ai4])
			if not parent_on4 and vis4:
				mode2_bad += 1
				_fail(failures, "non-owner mode2 visible at far s%d/a%d" % [sid, ai4])
		# 5) snapshot v4 validate + restore roundtrip (after CF trigger / mode2 latch)
		var snap: Dictionary = gate.snapshot()
		if int(snap.get("version", 0)) != 4 or SpawnGate.validate_snapshot(lib, sid, snap) != "":
			snap_bad += 1
			_fail(failures, "snapshot v4 validate s%d %s" % [sid, SpawnGate.validate_snapshot(lib, sid, snap)])
		var restored := SpawnGate.new()
		restored.setup(sc, owner_index)
		if not restored.restore_state(snap) or restored.snapshot() != snap:
			snap_bad += 1
			_fail(failures, "snapshot v4 restore s%d" % sid)
		# 6) every mode3 actor: target dead (+ dual parent dead if needed) -> visible iff owning CF triggered.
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
			var parent_class := "" if e.get("parent_class") == null else str(e["parent_class"])
			if parent_class != "real_cf" and parent_class != "dual":
				continue
			var dead3: Dictionary = dead.duplicate()
			var hp3: Dictionary = hp.duplicate()
			dead3[target] = true
			hp3[target] = 0
			var owner_triggered := false
			if parent_class == "real_cf":
				owner_triggered = gate.is_triggered(int(e["parent_actor"]))
			else:
				var dual_parent_id := int(e["parent_actor"])
				if dual_parent_id != ai5:
					dead3[dual_parent_id] = true
				for pe in sc["enemies"]:
					if int(pe["actor_index"]) == dual_parent_id and pe.get("parent_actor") != null:
						owner_triggered = gate.is_triggered(int(pe["parent_actor"]))
						break
			if not owner_triggered:
				mode3_nonowner_checked += 1
			mode3_checked += 1
			gate.evaluate(far_point, far_rect, hp3, dead3, false)
			var vis3 := bool(gate._last_visibility.get(ai5, false))
			if owner_triggered and not vis3:
				mode3_bad += 1
				_fail(failures, "mode3 not shown on target dead s%d/a%d target%d" % [sid, ai5, target])
			if not owner_triggered and vis3:
				mode3_bad += 1
				_fail(failures, "non-owner mode3 shown on target dead s%d/a%d" % [sid, ai5])
		# 7) baseline 708d772 semantics: owner gate OFF + mode2 rehide ON; every CF geometry triggers.
		var gate_off := SpawnGate.new()
		gate_off.setup(sc, owner_index)
		gate_off.set_cf_hero_owner_gate(false)
		gate_off.set_mode2_rehide_on_leave(true)
		for cf2 in sc["cfs"]:
			baseline_cf_checked += 1
			var cf2_id := int(cf2["actor_index"])
			var rec15b := int(cf2.get("rec15", 0))
			var box2: Array = cf2["box"]
			var cx2 := (float(box2[0]) + float(box2[2])) * 0.5
			var cy2 := (float(box2[1]) + float(box2[3])) * 0.5
			if rec15b == 0:
				gate_off.evaluate(Vector2(cx2, cy2), far_rect, hp, dead, false)
			else:
				gate_off.evaluate(far_point, Rect2(cx2 - 640.0, cy2 - 360.0, 1280.0, 720.0), hp, dead, false)
			if not gate_off.is_triggered(cf2_id):
				off_bad += 1
				_fail(failures, "baseline cf not triggered s%d/a%d" % [sid, cf2_id])
		gate_off.evaluate(far_point, far_rect, hp, dead, false)
		for ai6 in enemy_modes:
			var vis6 := bool(gate_off._last_visibility.get(ai6, false))
			var m6 := int(enemy_modes[ai6])
			var ov6 := str(enemy_override[ai6])
			if ov6 in ["hidden_orphan", "dead_hidden"]:
				if vis6:
					off_bad += 1
					_fail(failures, "baseline hidden override visible s%d/a%d" % [sid, ai6])
			elif m6 == 1:
				var e6: Dictionary = gate_off._enemies[ai6]
				if str(e6.get("parent_class", "")) == "real_cf" and not vis6:
					off_bad += 1
					_fail(failures, "baseline mode1 not visible s%d/a%d" % [sid, ai6])
			elif m6 == 3 and vis6:
				off_bad += 1
				_fail(failures, "baseline mode3 visible before damage s%d/a%d" % [sid, ai6])
			elif m6 == 2 and vis6:
				off_bad += 1
				_fail(failures, "baseline mode2 visible at far s%d/a%d" % [sid, ai6])
		for e in sc["enemies"]:
			if int(e.get("mode", 0)) != 2:
				continue
			var ai7 := int(e["actor_index"])
			var b7: Array = e["box"]
			var bx7 := (float(b7[0]) + float(b7[2])) * 0.5
			var by7 := (float(b7[1]) + float(b7[3])) * 0.5
			gate_off.evaluate(Vector2(bx7, by7), far_rect, hp, dead, false)
			if not bool(gate_off._last_visibility.get(ai7, false)):
				off_bad += 1
				_fail(failures, "baseline mode2 box not shown s%d/a%d" % [sid, ai7])
		gate_off.evaluate(far_point, far_rect, hp, dead, false)
		for e in sc["enemies"]:
			if int(e.get("mode", 0)) != 2:
				continue
			var ai8 := int(e["actor_index"])
			if bool(gate_off._last_visibility.get(ai8, false)):
				off_bad += 1
				_fail(failures, "baseline mode2 rehidden expected at far s%d/a%d" % [sid, ai8])
	print("ALL_SCENES_RUNTIME checked_scenes=%d cf=%d owner_cf=%d nonowner_cf=%d enemies=%d mode2=%d mode2_owner=%d mode2_nonowner=%d mode3=%d mode3_nonowner=%d baseline_cf=%d" % [scenes.size(), cf_checked, owner_cf_checked, nonowner_cf_checked, enemies_checked, mode2_checked, mode2_owner_checked, mode2_nonowner_checked, mode3_checked, mode3_nonowner_checked, baseline_cf_checked])
	print("ALL_SCENES_RUNTIME failures setup=%d initial=%d trigger=%d far=%d mode2=%d mode3=%d snapshot=%d baseline=%d" % [setup_bad, initial_bad, trigger_bad, far_bad, mode2_bad, mode3_bad, snap_bad, off_bad])
	for msg in failures.slice(0, 40):
		print("FAIL ", msg)
	var failed_categories := 0
	for count_bad in [setup_bad, initial_bad, trigger_bad, far_bad, mode2_bad, mode3_bad, snap_bad, off_bad]:
		if count_bad > 0:
			failed_categories += 1
	print("ALL_SCENES_RUNTIME passed=%d failed=%d" % [8 - failed_categories, failed_categories])
	quit(0 if failures.is_empty() else 1)