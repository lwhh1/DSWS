extends SceneTree
## Round 14 runtime sweep: every one of the 226 runtime scenes is set up with the real
## compiled spawn_runtime table + a0 owner_index and exercised through SpawnGate:
##   playable default  = owner gate OFF + CF raw[23] relay chain: only chain heads armed,
##                        clearing a CF's children closes it and arms its next_cf; successor still
##                        needs its own rec15 geometry; mode2 one-shot latch, snapshot v5;
##   baseline mode     = owner gate OFF + relay chain OFF + mode2 rehide ON (legacy direct-geometry parity);
##   explicit ON mode  = owner gate ON kept only as a diagnostic/comparison switch.
## Round 13 rollback: only hidden_orphan/dead_hidden are clear-excluded; owner-blocked children stay
## countable and no exit is auto-released without a real CF close. Sweep also proves every CF in all
## 226 scenes is reachable/closed via the relay chain (no orphan CF / dead chain).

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
	var owner_exclude_bad := 0
	var excluded_enemies_checked := 0
	var excluded_rooms_checked := 0
	var auto_exits_checked := 0
	var shared_exits_checked := 0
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
		# 2) Round 14 default gate=false + relay chain ON: only chain heads start armed;
		#    walk the chain: trigger an armed CF by its rec15 geometry, mark its children dead,
		#    close it on a far tick -> arms next_cf; repeat until every CF is triggered and closed.
		if gate.cf_hero_owner_gate or SpawnGate.CF_HERO_OWNER_GATE_DEFAULT:
			trigger_bad += 1
			_fail(failures, "owner gate default not OFF s%d" % sid)
		var head_ids: Array = gate.chain_head_ids()
		if head_ids.is_empty():
			trigger_bad += 1
			_fail(failures, "no chain head s%d" % sid)
		for cf in sc["cfs"]:
			var cf_id := int(cf["actor_index"])
			var expect_owner := owner_cf_ids.has(cf_id)
			if expect_owner:
				owner_cf_checked += 1
			else:
				nonowner_cf_checked += 1
			if gate.is_armed(cf_id) != head_ids.has(cf_id):
				trigger_bad += 1
				_fail(failures, "initial armed mismatch (only heads) s%d/a%d head=%s" % [sid, cf_id, str(head_ids)])
		var chain_hp := hp.duplicate()
		var chain_dead := dead.duplicate()
		var cf_children := {}
		for cf0b in sc["cfs"]:
			cf_children[int(cf0b["actor_index"])] = []
		for e0b in sc["enemies"]:
			if str(e0b.get("parent_class", "")) == "real_cf" and e0b.get("parent_actor") != null:
				var pa0b := int(e0b["parent_actor"])
				if cf_children.has(pa0b):
					cf_children[pa0b].append(int(e0b["actor_index"]))
		var chain_guard: int = int(sc["cfs"].size()) * 3 + 8
		var chain_steps: int = 0
		while chain_steps < chain_guard:
			chain_steps += 1
			var progressed := false
			for cf in sc["cfs"]:
				var cf_id := int(cf["actor_index"])
				if gate.is_triggered(cf_id) or not gate.is_armed(cf_id):
					continue
				var rec15 := int(cf.get("rec15", 0))
				var box: Array = cf["box"]
				var cx := (float(box[0]) + float(box[2])) * 0.5
				var cy := (float(box[1]) + float(box[3])) * 0.5
				if rec15 == 0:
					gate.evaluate(Vector2(cx, cy), far_rect, chain_hp, chain_dead, false)
				elif rec15 == 1:
					gate.evaluate(far_point, Rect2(cx - 640.0, cy - 360.0, 1280.0, 720.0), chain_hp, chain_dead, false)
				else:
					_fail(failures, "unexpected rec15 s%d/a%d=%d" % [sid, cf_id, rec15])
					trigger_bad += 1
				if gate.is_triggered(cf_id):
					progressed = true
			var closed_before := 0
			var closed_after := 0
			for cf in sc["cfs"]:
				var cf_id := int(cf["actor_index"])
				if gate.is_closed(cf_id):
					closed_before += 1
				if gate.is_triggered(cf_id) and not gate.is_closed(cf_id):
					for ch in cf_children.get(cf_id, []):
						chain_dead[int(ch)] = true
						chain_hp[int(ch)] = 0
			gate.evaluate(far_point, far_rect, chain_hp, chain_dead, false)
			for cf in sc["cfs"]:
				if gate.is_closed(int(cf["actor_index"])):
					closed_after += 1
			if closed_after > closed_before:
				progressed = true
			if not progressed:
				break
		for cf in sc["cfs"]:
			cf_checked += 1
			var cf_id := int(cf["actor_index"])
			if not gate.is_triggered(cf_id):
				trigger_bad += 1
				_fail(failures, "cf not reached by relay chain s%d/a%d head=%s" % [sid, cf_id, str(head_ids)])
			if not gate.is_closed(cf_id):
				trigger_bad += 1
				_fail(failures, "cf not closed after children dead s%d/a%d" % [sid, cf_id])
		# Keep all CF triggered/closed, but clear latches left by the chain-clear simulation so
		# visibility rules below are tested from a clean, undamaged state (restore also proves
		# armed state can be rebuilt from closed CFs without persisting new fields).
		var trig_clean: Dictionary = gate.snapshot()
		trig_clean["mode3_latched"] = []
		trig_clean["mode2_latched"] = []
		if not gate.restore_state(trig_clean):
			trigger_bad += 1
			_fail(failures, "restore triggered-clean state failed s%d" % sid)
		# 3) far evaluation after all CFs triggered (mode2 checked separately below):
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
		# 5) snapshot v5 validate + restore roundtrip (after CF trigger / mode2 latch)
		var snap: Dictionary = gate.snapshot()
		if int(snap.get("version", 0)) != 5 or not snap.has("entry_armed") or SpawnGate.validate_snapshot(lib, sid, snap) != "":
			snap_bad += 1
			_fail(failures, "snapshot v5 validate s%d %s" % [sid, SpawnGate.validate_snapshot(lib, sid, snap)])
		var restored := SpawnGate.new()
		restored.setup(sc, owner_index)
		if not restored.restore_state(snap) or restored.snapshot() != snap:
			snap_bad += 1
			_fail(failures, "snapshot v5 restore s%d" % sid)
		# 5b) legacy snapshots stay readable: v4 = v5 minus entry_armed, v1 = 3 keys
		var v4snap: Dictionary = snap.duplicate()
		v4snap["version"] = 4
		v4snap.erase("entry_armed")
		var legacy4 := SpawnGate.new()
		legacy4.setup(sc, owner_index)
		if not legacy4.restore_state(v4snap) or not legacy4.is_entry_armed() or SpawnGate.validate_snapshot(lib, sid, v4snap) != "":
			snap_bad += 1
			_fail(failures, "snapshot v4 legacy restore s%d" % sid)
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
		gate_off.set_cf_relay_chain(false)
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
		# 9) Round 13 rollback: default gate=false; only hidden overrides are clear-excluded;
		#    no exit is auto-released without a real CF close. Explicit ON remains diagnostic only.
		var gate_x := SpawnGate.new()
		gate_x.setup(sc, owner_index)
		var scene_has_excluded := false
		for cf3 in sc["cfs"]:
			var cf3_id := int(cf3["actor_index"])
			if gate_x.is_cf_owner_blocked(cf3_id):
				owner_exclude_bad += 1
				_fail(failures, "default gate off but cf owner-blocked s%d/a%d" % [sid, cf3_id])
		for e9 in sc["enemies"]:
			var ai9 := int(e9["actor_index"])
			if gate_x.is_owner_blocked_enemy(ai9):
				owner_exclude_bad += 1
				_fail(failures, "default gate off but enemy owner-blocked s%d/a%d" % [sid, ai9])
			var expect_hidden := str(e9.get("runtime_override", "none")) in ["hidden_orphan", "dead_hidden"]
			if expect_hidden:
				excluded_enemies_checked += 1
				scene_has_excluded = true
				if not gate_x.is_clear_excluded(ai9) or not gate_x.is_default_hidden(ai9):
					owner_exclude_bad += 1
					_fail(failures, "hidden override not clear-excluded s%d/a%d" % [sid, ai9])
			elif gate_x.is_clear_excluded(ai9):
				owner_exclude_bad += 1
				_fail(failures, "non-hidden enemy clear-excluded s%d/a%d" % [sid, ai9])
		if scene_has_excluded:
			excluded_rooms_checked += 1
		var exit_owners := {}
		for cf4 in sc["cfs"]:
			for sl in cf4.get("slots", []):
				if str(sl.get("status", "")) == "ok" and int(sl.get("target_kind", -1)) == 44 and sl.get("target_actor") != null:
					var ex_id := int(sl["target_actor"])
					if not exit_owners.has(ex_id):
						exit_owners[ex_id] = []
					exit_owners[ex_id].append(int(cf4["actor_index"]))
		for ex_key in exit_owners:
			var owners: Array = exit_owners[ex_key]
			if owners.size() == 1:
				auto_exits_checked += 1
			else:
				shared_exits_checked += 1
			if gate_x.is_exit_released(int(ex_key)):
				owner_exclude_bad += 1
				_fail(failures, "exit released before owning CF close s%d/exit%d" % [sid, int(ex_key)])
		# explicit ON diagnostics: owner predicate matches raw19, but clear/exit never excluded/derived
		var gate_on := SpawnGate.new()
		gate_on.setup(sc, owner_index)
		gate_on.set_cf_hero_owner_gate(true)
		for cf5 in sc["cfs"]:
			var cf5_id := int(cf5["actor_index"])
			var expect_blocked5 := not owner_cf_ids.has(cf5_id)
			if gate_on.is_cf_owner_blocked(cf5_id) != expect_blocked5:
				owner_exclude_bad += 1
				_fail(failures, "explicit ON owner-blocked cf predicate mismatch s%d/a%d" % [sid, cf5_id])
		for e10 in sc["enemies"]:
			var ai10 := int(e10["actor_index"])
			var ov10 := str(e10.get("runtime_override", "none"))
			if gate_on.is_clear_excluded(ai10) != (ov10 in ["hidden_orphan", "dead_hidden"]):
				owner_exclude_bad += 1
				_fail(failures, "explicit ON clear exclusion changed s%d/a%d" % [sid, ai10])
		for ex_key2 in exit_owners:
			if gate_on.is_exit_released(int(ex_key2)):
				owner_exclude_bad += 1
				_fail(failures, "explicit ON derived exit release s%d/exit%d" % [sid, int(ex_key2)])
	# 8) Round 14: entry_world first frame table regenerated from the real runtime under relay chain.
	#    faithful D=0 -> only chain heads whose geometry hits at entry show their own mode1/own-box mode2;
	#    playable default D=96 -> 0 visible on frame 0, suspended at +95px, armed at +96px with only
	#    chain-head children showing (non-head CFs stay unarmed/hidden).
	var entry_bad := 0
	var grace_bad := 0
	var entry_rooms_checked := 0
	var entry_table_path := "res://docs/spawn_rework/tests/entry_world_first_frame.json"
	if not FileAccess.file_exists(entry_table_path):
		entry_bad += 1
		_fail(failures, "missing %s" % entry_table_path)
	else:
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(entry_table_path))
		if not table is Array:
			entry_bad += 1
			_fail(failures, "bad entry_world_first_frame.json")
		else:
			for row in table:
				var esid := int(row["scene"])
				var esc: Dictionary = {}
				for sc2 in scenes:
					if int(sc2["scene_id"]) == esid:
						esc = sc2
						break
				if esc.is_empty():
					entry_bad += 1
					_fail(failures, "entry table scene missing %d" % esid)
					continue
				var eroom: Variant = lib.read_json("scenes/%d.json" % esid)
				var eowner := SpawnGate.hero_owner_index_from_room(lib, eroom)
				var ehp := {}
				var edead := {}
				for e2 in esc["enemies"]:
					ehp[int(e2["actor_index"])] = int(e2.get("hp", 0))
					edead[int(e2["actor_index"])] = false
				var ew := Vector2(float(row["entry"][0]), float(row["entry"][1]))
				var cam := Rect2(ew - Vector2(640.0, 360.0), Vector2(1280.0, 720.0))
				var want0: Array = []
				for wv in row["first_frame"]:
					want0.append(int(wv))
				want0.sort()
				var want_m5: Array = []
				for wm in row["mode5"]:
					want_m5.append(int(wm))
				# 8a) original faithful: D=0, first tick triggers
				var g0 := SpawnGate.new()
				g0.setup(esc, eowner)
				g0.set_entry_grace_distance(0.0)
				g0.begin_entry(ew)
				var ev0: Dictionary = g0.evaluate(ew, cam, ehp, edead, false)
				var got0: Array = []
				for shown0a in ev0["show"]:
					if not want_m5.has(int(shown0a)):
						got0.append(int(shown0a))
				got0.sort()
				if got0 != want0:
					entry_bad += 1
					_fail(failures, "entry first frame mismatch s%d got=%s want=%s" % [esid, str(got0), str(want0)])
				# 8b) playable default D=96: frame 0 shows no first-frame actor (mode5 may still show),
				#     and nothing triggers while paused at the entry.
				var g1 := SpawnGate.new()
				g1.setup(esc, eowner)
				g1.begin_entry(ew)
				var ev1: Dictionary = g1.evaluate(ew, cam, ehp, edead, false)
				for shown0 in ev1["show"]:
					if want0.has(int(shown0)):
						grace_bad += 1
						_fail(failures, "entry grace frame0 showed first-frame actor s%d/a%d" % [esid, int(shown0)])
				# 8c) moving 95 px stays suspended; 96 px arms and expected chain-head mode1 actors show
				#     (mode2 keeps its original own-box rule: it shows once the hero is inside its box).
				var p95 := ew + Vector2(95.0, 0.0)
				var ev95: Dictionary = g1.evaluate(p95, Rect2(p95 - Vector2(640.0, 360.0), Vector2(1280.0, 720.0)), ehp, edead, false)
				var early95 := false
				for shown95 in ev95["show"]:
					if want0.has(int(shown95)):
						early95 = true
				if early95 or g1.is_entry_armed():
					grace_bad += 1
					_fail(failures, "entry grace 95px armed s%d" % esid)
				var p96 := ew + Vector2(96.0, 0.0)
				var ev96: Dictionary = g1.evaluate(p96, Rect2(p96 - Vector2(640.0, 360.0), Vector2(1280.0, 720.0)), ehp, edead, false)
				if not g1.is_entry_armed():
					grace_bad += 1
					_fail(failures, "entry grace 96px not armed s%d" % esid)
				for m1a in row["mode1"]:
					if not ev96["show"].has(int(m1a)):
						grace_bad += 1
						_fail(failures, "entry grace 96px missing mode1 s%d/a%d show=%s" % [esid, int(m1a), str(ev96["show"])])
				for shown96 in ev96["show"]:
					if not want0.has(int(shown96)):
						grace_bad += 1
						_fail(failures, "entry grace 96px unexpected show s%d/a%d" % [esid, int(shown96)])
				# 8d) Round 11 mode2 original own-box rule after arming: at +96px the 3 table mode2
				#     actors (s210 a4/a5, s342 a24) are outside their own boxes and must stay hidden;
				#     entering each own box shows it (one-shot latch).
				for m2a in row["mode2"]:
					var m2id := int(m2a)
					if ev96["show"].has(m2id):
						grace_bad += 1
						_fail(failures, "entry grace 96px showed mode2 outside own box s%d/a%d" % [esid, m2id])
					var e3: Dictionary = {}
					for en2 in esc["enemies"]:
						if int(en2["actor_index"]) == m2id:
							e3 = en2
							break
					if e3.is_empty():
						grace_bad += 1
						_fail(failures, "entry grace mode2 actor missing in runtime s%d/a%d" % [esid, m2id])
						continue
					var bb: Array = e3["box"]
					var bc := Vector2((float(bb[0]) + float(bb[2])) * 0.5, (float(bb[1]) + float(bb[3])) * 0.5)
					# use a fresh gate per mode2 actor so overlapping own boxes (s210 a4/a5) cannot
					# latch one actor before its own box is entered
					var g2 := SpawnGate.new()
					g2.setup(esc, eowner)
					g2.begin_entry(ew)
					g2.evaluate(p96, Rect2(p96 - Vector2(640.0, 360.0), Vector2(1280.0, 720.0)), ehp, edead, false)
					var ev_in: Dictionary = g2.evaluate(bc, Rect2(bc - Vector2(640.0, 360.0), Vector2(1280.0, 720.0)), ehp, edead, false)
					if not ev_in["show"].has(m2id):
						grace_bad += 1
						_fail(failures, "entry grace mode2 not shown inside own box s%d/a%d" % [esid, m2id])
				entry_rooms_checked += 1
	print("ENTRY_FIRST_FRAME rooms=%d bad=%d grace_bad=%d" % [entry_rooms_checked, entry_bad, grace_bad])
	print("R13_EXCLUSIONS hidden_rooms=%d hidden_enemies=%d single_owner_exits=%d shared_exits=%d bad=%d" % [excluded_rooms_checked, excluded_enemies_checked, auto_exits_checked, shared_exits_checked, owner_exclude_bad])
	print("ALL_SCENES_RUNTIME checked_scenes=%d cf=%d owner_cf=%d nonowner_cf=%d enemies=%d mode2=%d mode2_owner=%d mode2_nonowner=%d mode3=%d mode3_nonowner=%d baseline_cf=%d" % [scenes.size(), cf_checked, owner_cf_checked, nonowner_cf_checked, enemies_checked, mode2_checked, mode2_owner_checked, mode2_nonowner_checked, mode3_checked, mode3_nonowner_checked, baseline_cf_checked])
	print("ALL_SCENES_RUNTIME failures setup=%d initial=%d trigger=%d far=%d mode2=%d mode3=%d snapshot=%d baseline=%d owner_exclude=%d entry=%d grace=%d" % [setup_bad, initial_bad, trigger_bad, far_bad, mode2_bad, mode3_bad, snap_bad, off_bad, owner_exclude_bad, entry_bad, grace_bad])
	for msg in failures.slice(0, 40):
		print("FAIL ", msg)
	var failed_categories := 0
	for count_bad in [setup_bad, initial_bad, trigger_bad, far_bad, mode2_bad, mode3_bad, snap_bad, off_bad, owner_exclude_bad, entry_bad, grace_bad]:
		if count_bad > 0:
			failed_categories += 1
	print("ALL_SCENES_RUNTIME passed=%d failed=%d" % [11 - failed_categories, failed_categories])
	quit(0 if failures.is_empty() else 1)