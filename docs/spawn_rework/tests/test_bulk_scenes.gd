extends SceneTree
var failed := 0
var passed := 0
func check(name: String, ok: bool, extra: String = "") -> void:
	if ok: passed += 1; print("PASS ", name, " ", extra)
	else: failed += 1; print("FAIL ", name, " ", extra)
func by_id(arena: CombatArena, id: int) -> CombatFighter:
	for f in arena.fighters:
		if not f.hero_controlled and f.editor_id == id: return f
	return null
func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var state := ProfileService.new_hero(lib, 2, "测试")
	state["active_stage"] = {"id": 13, "quest_id": 0}
	var rt: Variant = lib.read_json("spawn_runtime.json")
	# 1) every runtime scene applies to a generic combat room
	var skipped_ids: Array = []
	for sc in rt["scenes"]:
		var sid := int(sc["scene_id"])
		if not SpawnGate.applies(lib, sid, {"flags": 4}, state, {}): skipped_ids.append(sid)
	# ending scene 318 is in runtime data but intentionally excluded from gating by SpawnGate.applies
	check("all 226 runtime scenes apply except ENDING_SCENE 318", skipped_ids == [318], str(skipped_ids))
	# 2) hidden enemy cases from data audit: (scene, hidden actor ids)
	var cases := [[90, [5]], [136, [12]], [202, [12]], [306, [8, 9]]]
	for c in cases:
		var sid: int = c[0]
		var hidden: Array = c[1]
		var arena := CombatArena.new()
		get_root().add_child(arena)
		arena.load_room(lib, sid, state)
		check("s%d gate created" % sid, arena.spawn_gate != null)
		for hid in hidden:
			var f := by_id(arena, hid)
			check("s%d a%d hidden orphan not counted/waiting/hidden" % [sid, hid], f != null and f.get_meta("counts_for_clear", true) == false and f.waiting_for_activation and not f.visible)
		var counted := 0
		for f in arena.fighters:
			if not f.hero_controlled and f.get_meta("counts_for_clear", false): counted += 1
		check("s%d remaining == counted (%d)" % [sid, counted], arena.remaining == counted, "remaining=%d counted=%d" % [arena.remaining, counted])
		# trigger gate: put hero inside CF box, camera on it, tick several times; orphan must stay hidden
		if arena.spawn_gate.cf_count() > 0:
			arena.hero.position = Vector2(700, 400)
			arena.camera_center = Vector2(700, 400)
			arena.ui_busy = false
			for i in 3: arena.tick(Vector2.ZERO)
			for hid in hidden:
				var f2 := by_id(arena, hid)
				check("s%d a%d orphan stays hidden after ticks" % [sid, hid], f2 != null and not f2.visible and f2.waiting_for_activation)
		arena.queue_free()
	# 3) s341 dual_gated: dual parent a22 (mode2, threshold leftovers), targets a22 for kids a23..25
	var a341 := CombatArena.new(); get_root().add_child(a341)
	a341.load_room(lib, 341, state)
	a341.hero.position = Vector2(800, 400); a341.camera_center = Vector2(800, 400)
	a341.tick(Vector2.ZERO)
	var k23 := by_id(a341, 23)
	check("s341 dual_gated a23 hidden while a22 alive", k23 != null and not k23.visible and k23.waiting_for_activation)
	var p22 := by_id(a341, 22)
	if p22 != null:
		p22.dead = true; p22.stats.hp = 0
		a341.tick(Vector2.ZERO)
		check("s341 dual kids visible when a22 dead (target==parent)", k23.visible and by_id(a341, 24).visible and by_id(a341, 25).visible)
	else:
		check("s341 a22 exists", false)
	a341.queue_free()
	print("BULK_SCENES passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
