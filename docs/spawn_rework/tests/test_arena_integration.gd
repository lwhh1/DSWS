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

## Round 11: old Round 10 integration cases exercise the faithful baseline (D=0); new Round 11
## cases below exercise the playable default D=96 through the real load_room/restore paths.
func use_faithful_entry(arena: CombatArena) -> void:
	if arena.spawn_gate != null:
		arena.spawn_gate.set_entry_grace_distance(0.0)
		arena.spawn_gate.begin_entry(arena.hero.position)

func kill_and_tick(arena: CombatArena, actor_id: int) -> void:
	var f := enemy_by_actor(arena, actor_id)
	if f != null and not f.dead:
		f.receive_damage(int(f.stats.hp), {}, false, arena.hero)
	arena.tick(Vector2.ZERO)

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
	use_faithful_entry(arena)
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
	# live snapshot BEFORE killing: v5 stores triggered + mode3 latch, empty mode2 latch, entry_armed true (D=0 baseline)
	var live_snap := arena.snapshot()
	var live_gate = live_snap["spawn_gate"]
	check("s4 live snapshot spawn_gate v5: triggered [1], mode3_latched [3], mode2_latched [], entry_armed true", int(live_gate.version) == 5 and live_gate.get("entry_armed", null) == true and live_gate.triggered.has(1) and live_gate.closed.is_empty() and live_gate.mode3_latched == [3] and live_gate.mode2_latched.is_empty(), str(live_gate))
	# kill all gate children -> CF closes, exit released (needs cleared/remaining too for actual availability but gate-level released)
	for id in [3,4,5,7]:
		var f := enemy_by_actor(arena, id)
		if f != null and not f.dead:
			f.dead = true
			f.stats.hp = 0
	arena.tick(Vector2.ZERO)
	check("s4 CF closed when children dead", arena.spawn_gate.is_closed(1))
	check("s4 exit released after CF closed", arena._exit_released(arena.exits[0]) and arena.spawn_gate.is_released(2))
	# snapshot contains spawn_gate v5
	var snap := arena.snapshot()
	check("s4 snapshot has spawn_gate v5 closed [1], mode3_latched [3], entry_armed true", snap.has("spawn_gate") and int(snap["spawn_gate"].version) == 5 and snap["spawn_gate"].get("entry_armed", null) == true and snap["spawn_gate"].triggered.has(1) and snap["spawn_gate"].closed.has(1) and snap["spawn_gate"].mode3_latched.has(3) and not snap["spawn_gate"].mode3_latched.has(4) and snap["spawn_gate"].mode2_latched.is_empty(), str(snap.get("spawn_gate")))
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
	check("s4 restore v5 mode3 a3 stays latched after heal", enemy_by_actor(arena3, 3).visible)
	arena.queue_free(); arena2.queue_free(); arena3.queue_free()

	# ---- scene 14: CF trigger shows mode1 a8 and a9 same tick
	var arena14 := CombatArena.new()
	get_root().add_child(arena14)
	arena14.load_room(lib, 14, state)
	use_faithful_entry(arena14)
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

	# ---- scene 9: mode2 a3 boundary show, one-shot latch (leave does not hide); mode3 death unlock
	var arena9 := CombatArena.new()
	get_root().add_child(arena9)
	arena9.load_room(lib, 9, state)
	use_faithful_entry(arena9)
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
	check("s9 mode2 a3 stays visible after leaving box to (650,400) (Round 10 latch)", a9_3.visible and not a9_3.waiting_for_activation)
	arena9.hero.position = Vector2(682, 500)
	arena9.camera_center = Vector2(682, 500)
	arena9.tick(Vector2.ZERO)
	check("s9 overlapping mode2 a3/a4 both shown at (682,500)", a9_3.visible and a9_4.visible)
	arena9.hero.position = Vector2(715, 759)
	arena9.camera_center = Vector2(715, 759)
	arena9.tick(Vector2.ZERO)
	check("s9 mode2 a3/a4 remain visible outside all boxes after latch", a9_3.visible and a9_4.visible and not a9_3.waiting_for_activation and not a9_4.waiting_for_activation)
	a9_3.dead = true
	a9_3.stats.hp = 0
	arena9.tick(Vector2.ZERO)
	check("s9 mode3 a5 shown when target a3 dies", a9_5.visible and not a9_5.waiting_for_activation)
	arena9.queue_free()

	# ---- scene 20 龙宫前殿3: owner CF29 (rec15=1 camera), non-owner CF8/22 (rec15=0 hero point)
	var arena20 := CombatArena.new()
	get_root().add_child(arena20)
	arena20.load_room(lib, 20, state)
	use_faithful_entry(arena20)
	var a20_5 := enemy_by_actor(arena20, 5)
	var a20_23 := enemy_by_actor(arena20, 23)
	var a20_27 := enemy_by_actor(arena20, 27)
	var a20_28 := enemy_by_actor(arena20, 28)
	arena20.hero.position = Vector2(5000, 5000)
	arena20.camera_center = Vector2(5000, 5000)
	arena20.tick(Vector2.ZERO)
	check("R14 s20 initial far: only head CF29 armed, no CF triggered, a5/a23 hidden", arena20.spawn_gate.chain_head_ids() == [29] and arena20.spawn_gate.is_armed(29) and not arena20.spawn_gate.is_armed(22) and not arena20.spawn_gate.is_armed(8) and not arena20.spawn_gate.is_triggered(29) and not arena20.spawn_gate.is_triggered(8) and not arena20.spawn_gate.is_triggered(22) and not a20_5.visible and not a20_23.visible)
	# hero inside CF8 box center (784,385), camera far: CF8/CF22 are unarmed successors, nothing fires
	arena20.hero.position = Vector2(784, 385)
	arena20.camera_center = Vector2(5000, 5000)
	arena20.tick(Vector2.ZERO)
	check("R14 s20 hero inside CF8 box: unarmed CF8/CF22 do NOT trigger, a5/a23 hidden", not arena20.spawn_gate.is_triggered(8) and not arena20.spawn_gate.is_triggered(22) and not arena20.spawn_gate.is_triggered(29) and not a20_5.visible and not a20_23.visible)
	# hero far, camera in CF29 box: only head CF29 triggers; a27/a28 visible, later groups hidden
	arena20.hero.position = Vector2(5000, 5000)
	arena20.camera_center = Vector2(500, 300)
	arena20.tick(Vector2.ZERO)
	check("R14 s20 head CF29 camera trigger fires; CF8/22 remain untriggered", arena20.spawn_gate.is_triggered(29) and not arena20.spawn_gate.is_triggered(8) and not arena20.spawn_gate.is_triggered(22))
	check("R14 s20 a27/a28 visible; unarmed CF8/22 children a5/a23 stay hidden", a20_27.visible and a20_28.visible and not a20_27.waiting_for_activation and not a20_5.visible and not a20_23.visible)
	arena20.queue_free()
	# explicit owner gate ON stays available for comparison/debug only
	var arena20on := CombatArena.new()
	get_root().add_child(arena20on)
	arena20on.load_room(lib, 20, state)
	use_faithful_entry(arena20on)
	arena20on.spawn_gate.set_cf_hero_owner_gate(true)
	arena20on.hero.position = Vector2(784, 385)
	arena20on.camera_center = Vector2(5000, 5000)
	arena20on.tick(Vector2.ZERO)
	var a20on_5 := enemy_by_actor(arena20on, 5)
	check("R10 explicit owner gate ON arena: non-owner CF8/a5 stay hidden", not arena20on.spawn_gate.is_triggered(8) and not a20on_5.visible)
	arena20on.hero.position = Vector2(5000, 5000)
	arena20on.camera_center = Vector2(500, 300)
	arena20on.tick(Vector2.ZERO)
	var a20on_27 := enemy_by_actor(arena20on, 27)
	check("R10 explicit owner gate ON arena: CF29 camera trigger shows a27", arena20on.spawn_gate.is_triggered(29) and a20on_27.visible and not arena20on.spawn_gate.is_triggered(8))
	arena20on.queue_free()

	# ---- Round 10 P5: camera_world_rect derives from actual view size and zoom
	var probe := CombatArena.new()
	probe.camera_center = Vector2.ZERO
	check("P5 default camera rect equals legacy 1280x720", probe.camera_world_rect() == Rect2(-640, -360, 1280, 720), str(probe.camera_world_rect()))
	probe.set_camera_view(Vector2(1560, 720), Vector2.ONE)
	check("P5 19.5:9 view 1560x720 -> half 780x360", probe.camera_world_rect() == Rect2(-780, -360, 1560, 720), str(probe.camera_world_rect()))
	probe.set_camera_view(Vector2(1600, 720), Vector2.ONE)
	check("P5 20:9 view 1600x720 -> half 800x360", probe.camera_world_rect() == Rect2(-800, -360, 1600, 720), str(probe.camera_world_rect()))
	probe.set_camera_view(Vector2(1280, 960), Vector2(1.176, 1.176))
	var r43 := probe.camera_world_rect()
	check("P5 4:3 view 1280x960 zoom 1.176 -> half 544.2x408.2", absf(r43.position.x + 544.217687) < 0.01 and absf(r43.position.y + 408.163265) < 0.01 and absf(r43.size.x - 1088.435374) < 0.01 and absf(r43.size.y - 816.326531) < 0.01, str(r43))
	probe.camera_view_size = Vector2.ZERO
	probe.camera_zoom = Vector2.ZERO
	check("P5 invalid view/zoom falls back to 1280x720", probe.camera_world_rect() == Rect2(-640, -360, 1280, 720), str(probe.camera_world_rect()))
	probe.set_camera_view(Vector2(NAN, 720), Vector2(NAN, 1))
	check("P5 NaN view/zoom falls back to 1280x720", probe.camera_world_rect() == Rect2(-640, -360, 1280, 720), str(probe.camera_world_rect()))
	probe.queue_free()
	# wide viewport (1560) reaches CF29 where legacy 1280 rect misses (camera x=-600: right edge 40 vs 180, CF29 x1=111)
	var arena20w := CombatArena.new()
	get_root().add_child(arena20w)
	arena20w.load_room(lib, 20, state)
	use_faithful_entry(arena20w)
	arena20w.hero.position = Vector2(5000, 5000)
	arena20w.camera_center = Vector2(-600, 400)
	arena20w.tick(Vector2.ZERO)
	check("P5 wide-screen: legacy 1280 rect misses CF29 at camera x=-600", not arena20w.spawn_gate.is_triggered(29))
	arena20w.set_camera_view(Vector2(1560, 720), Vector2.ONE)
	arena20w.tick(Vector2.ZERO)
	check("P5 wide-screen: actual 1560 rect reaches CF29 at camera x=-600", arena20w.spawn_gate.is_triggered(29))
	arena20w.queue_free()
	# 4:3 zoom 1.176 narrows world half-width to 544.2; camera x=-500 right edge 44.2 misses CF29 (x1=111) where 1280 rect hits (140)
	var arena20m := CombatArena.new()
	get_root().add_child(arena20m)
	arena20m.load_room(lib, 20, state)
	use_faithful_entry(arena20m)
	arena20m.hero.position = Vector2(5000, 5000)
	arena20m.camera_center = Vector2(-500, 400)
	arena20m.tick(Vector2.ZERO)
	check("P5 16:9 legacy 1280 rect hits CF29 at camera x=-500", arena20m.spawn_gate.is_triggered(29))
	arena20m.queue_free()
	var arena20m2 := CombatArena.new()
	get_root().add_child(arena20m2)
	arena20m2.load_room(lib, 20, state)
	use_faithful_entry(arena20m2)
	arena20m2.hero.position = Vector2(5000, 5000)
	arena20m2.set_camera_view(Vector2(1280, 960), Vector2(1.176, 1.176))
	arena20m2.camera_center = Vector2(-500, 400)
	arena20m2.tick(Vector2.ZERO)
	check("P5 4:3 zoom 1.176 real rect does not reach CF29 at camera x=-500", not arena20m2.spawn_gate.is_triggered(29))
	arena20m2.queue_free()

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
	use_faithful_entry(arena296)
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

	# ---- Round 11 entry grace via real CombatArena load_room/restore paths (playable default D=96)
	var ew20_r11 := Vector2(160, 576)
	var arenaR11 := CombatArena.new()
	get_root().add_child(arenaR11)
	arenaR11.load_room(lib, 20, state, ew20_r11)
	check("R11 s20 loaded at real entry is suspended and CF29 untriggered", arenaR11.spawn_gate != null and not arenaR11.spawn_gate.is_entry_armed() and not arenaR11.spawn_gate.is_triggered(29), "hero=%s armed=%s" % [str(arenaR11.hero.position), str(arenaR11.spawn_gate.is_entry_armed() if arenaR11.spawn_gate != null else false)])
	arenaR11.camera_center = arenaR11.hero.position
	arenaR11.tick(Vector2.ZERO)
	var r11_27 := enemy_by_actor(arenaR11, 27)
	var r11_28 := enemy_by_actor(arenaR11, 28)
	var r11_5 := enemy_by_actor(arenaR11, 5)
	check("R11 s20 frame0: CF29 untriggered, a27/a28 hidden, non-owner a5 hidden", not arenaR11.spawn_gate.is_triggered(29) and r11_27 != null and not r11_27.visible and r11_28 != null and not r11_28.visible and r11_5 != null and not r11_5.visible)
	arenaR11.hero.position = ew20_r11 + Vector2(95, 0)
	arenaR11.camera_center = arenaR11.hero.position
	arenaR11.tick(Vector2.ZERO)
	check("R11 s20 95px: still suspended, CF29 untriggered, a27 hidden", not arenaR11.spawn_gate.is_entry_armed() and not arenaR11.spawn_gate.is_triggered(29) and not r11_27.visible)
	arenaR11.hero.position = ew20_r11 + Vector2(96, 0)
	arenaR11.camera_center = arenaR11.hero.position
	arenaR11.tick(Vector2.ZERO)
	check("R14/R11 s20 96px: armed, only head CF29 triggers, a27/a28 visible, unarmed CF8/22 and a5 hidden", arenaR11.spawn_gate.is_entry_armed() and arenaR11.spawn_gate.is_triggered(29) and not arenaR11.spawn_gate.is_triggered(22) and not arenaR11.spawn_gate.is_triggered(8) and r11_27.visible and r11_28.visible and not r11_27.waiting_for_activation and not r11_28.waiting_for_activation and not r11_5.visible)
	# re-enter same room: new gate resets entry anchor and suspension
	arenaR11.load_room(lib, 20, state, ew20_r11)
	check("R11 reload/re-enter resets entry gate to suspended", arenaR11.spawn_gate != null and not arenaR11.spawn_gate.is_entry_armed() and not arenaR11.spawn_gate.is_triggered(29))
	arenaR11.camera_center = arenaR11.hero.position
	arenaR11.tick(Vector2.ZERO)
	var r11b_27 := enemy_by_actor(arenaR11, 27)
	check("R11 re-entered s20 frame0 hidden", not arenaR11.spawn_gate.is_triggered(29) and r11b_27 != null and not r11b_27.visible)
	arenaR11.queue_free()
	# D=0 original faithful through CombatArena
	var arenaR11f := CombatArena.new()
	get_root().add_child(arenaR11f)
	arenaR11f.load_room(lib, 20, state, ew20_r11)
	use_faithful_entry(arenaR11f)
	arenaR11f.camera_center = arenaR11f.hero.position
	arenaR11f.tick(Vector2.ZERO)
	var r11f_27 := enemy_by_actor(arenaR11f, 27)
	var r11f_28 := enemy_by_actor(arenaR11f, 28)
	check("R11 D=0 faithful: s20 immediate CF29 trigger with a27/a28 on frame0", arenaR11f.spawn_gate.is_entry_armed() and arenaR11f.spawn_gate.is_triggered(29) and r11f_27 != null and r11f_27.visible and r11f_28 != null and r11f_28.visible)
	arenaR11f.queue_free()
	# mode5 stays visible while suspended (s14 entry 256,544; mode5 a16)
	var arenaR11m := CombatArena.new()
	get_root().add_child(arenaR11m)
	arenaR11m.load_room(lib, 14, state, Vector2(256, 544))
	arenaR11m.camera_center = arenaR11m.hero.position
	arenaR11m.tick(Vector2.ZERO)
	var r11m_16 := enemy_by_actor(arenaR11m, 16)
	var r11m_8 := enemy_by_actor(arenaR11m, 8)
	var r11m_9 := enemy_by_actor(arenaR11m, 9)
	check("R11 s14 entry: mode5 a16 visible while CF4/a8/a9 suspended", not arenaR11m.spawn_gate.is_entry_armed() and not arenaR11m.spawn_gate.is_triggered(4) and r11m_16 != null and r11m_16.visible and r11m_8 != null and not r11m_8.visible and r11m_9 != null and not r11m_9.visible)
	arenaR11m.queue_free()
	# v5 snapshot saved before moving (entry_armed=false): restore keeps suspension, then 96px arms
	var arenaR11s := CombatArena.new()
	get_root().add_child(arenaR11s)
	arenaR11s.load_room(lib, 20, state, ew20_r11)
	var snap_unarmed: Dictionary = arenaR11s.snapshot()
	check("R11 arena snapshot spawn_gate v5 entry_armed false", snap_unarmed.has("spawn_gate") and int(snap_unarmed["spawn_gate"].get("version", 0)) == 5 and snap_unarmed["spawn_gate"].get("entry_armed", null) == false, str(snap_unarmed.get("spawn_gate")))
	var arenaR11r := CombatArena.new()
	get_root().add_child(arenaR11r)
	arenaR11r.load_room(lib, 20, state, ew20_r11)
	arenaR11r.restore(snap_unarmed)
	check("R11 arena restore v5 unarmed stays suspended at reload point", arenaR11r.spawn_gate != null and not arenaR11r.spawn_gate.is_entry_armed() and not arenaR11r.spawn_gate.is_triggered(29) and enemy_by_actor(arenaR11r, 27) != null and not enemy_by_actor(arenaR11r, 27).visible)
	arenaR11r.camera_center = arenaR11r.hero.position
	arenaR11r.tick(Vector2.ZERO)
	check("R11 restored v5 unarmed still suspended after tick", not arenaR11r.spawn_gate.is_entry_armed() and not arenaR11r.spawn_gate.is_triggered(29) and not enemy_by_actor(arenaR11r, 27).visible)
	arenaR11r.hero.position = ew20_r11 + Vector2(95, 0)
	arenaR11r.camera_center = arenaR11r.hero.position
	arenaR11r.tick(Vector2.ZERO)
	check("R11 restored v5 unarmed 95px still suspended", not arenaR11r.spawn_gate.is_entry_armed() and not arenaR11r.spawn_gate.is_triggered(29) and not enemy_by_actor(arenaR11r, 27).visible)
	arenaR11r.hero.position = ew20_r11 + Vector2(96, 0)
	arenaR11r.camera_center = arenaR11r.hero.position
	arenaR11r.tick(Vector2.ZERO)
	check("R11 restored v5 unarmed 96px arms and shows a27/a28", arenaR11r.spawn_gate.is_entry_armed() and arenaR11r.spawn_gate.is_triggered(29) and enemy_by_actor(arenaR11r, 27).visible and enemy_by_actor(arenaR11r, 28).visible)
	arenaR11s.queue_free(); arenaR11r.queue_free()
	# legacy v4 restore (no entry_armed key) is armed immediately; old saves never re-suspend
	var snap_v4: Dictionary = snap_unarmed.duplicate(true)
	snap_v4["spawn_gate"]["version"] = 4
	snap_v4["spawn_gate"].erase("entry_armed")
	var arenaR11v4 := CombatArena.new()
	get_root().add_child(arenaR11v4)
	arenaR11v4.load_room(lib, 20, state, ew20_r11)
	arenaR11v4.restore(snap_v4)
	arenaR11v4.camera_center = arenaR11v4.hero.position
	arenaR11v4.tick(Vector2.ZERO)
	check("R11 legacy v4 restore armed=true and s20 triggers on first frame", arenaR11v4.spawn_gate != null and arenaR11v4.spawn_gate.is_entry_armed() and arenaR11v4.spawn_gate.is_triggered(29) and enemy_by_actor(arenaR11v4, 27) != null and enemy_by_actor(arenaR11v4, 27).visible)
	arenaR11v4.queue_free()

	# ---- Round 13: s20 龙宫前殿3 full multi-CF wave flow; all non-hidden children count and must die
	var state61 := state.duplicate(true)
	state61["active_stage"] = {"id": 61, "quest_id": 0}
	var arenaR12 := CombatArena.new()
	get_root().add_child(arenaR12)
	arenaR12.load_room(lib, 20, state61, ew20_r11)
	var gateR12 = arenaR12.spawn_gate
	var r13_nonowner := [3, 4, 5, 6, 7, 9, 18, 19, 23, 24, 25, 26, 34, 35]
	var r13_all_countable := true
	for aid in r13_nonowner:
		var hf := enemy_by_actor(arenaR12, aid)
		if hf == null or not bool(hf.get_meta("counts_for_clear", false)) or bool(hf.get_meta("spawn_excluded", false)):
			r13_all_countable = false
	check("R13 s20 load: remaining counts all 20 monsters (14 former non-owner children included)", gateR12 != null and arenaR12.remaining == 20, "remaining=%d" % arenaR12.remaining)
	check("R13 s20 load: 14 non-owner children counts_for_clear=true and not spawn_excluded", r13_all_countable)
	check("R13 s20 load: all mode1/2/3 children wait hidden before trigger", enemy_by_actor(arenaR12, 5).waiting_for_activation and enemy_by_actor(arenaR12, 27).waiting_for_activation and not enemy_by_actor(arenaR12, 5).visible)
	check("R13 s20 load: all visible-wave bosses 3/18 registered as live bosses", arenaR12._bosses_registered == 2 and arenaR12._bosses_remaining == 2 and arenaR12._has_live_boss(), "reg=%d rem=%d" % [arenaR12._bosses_registered, arenaR12._bosses_remaining])
	check("R13 s20 load: exit 17 stays gated until CF8 actually closes", not gateR12.is_cf_owner_blocked(8) and not gateR12.is_exit_released(17) and not arenaR12._exit_released(arenaR12.exits[0]))
	# default D=96 frame0: still suspended, no trigger
	arenaR12.camera_center = arenaR12.hero.position
	arenaR12.tick(Vector2.ZERO)
	check("R13 s20 frame0: entry suspended, all CF untriggered, remaining 20", not gateR12.is_entry_armed() and not gateR12.is_triggered(8) and not gateR12.is_triggered(29) and arenaR12.remaining == 20)
	# move 96 px -> only head CF29 triggers; unarmed successors CF22/CF8 stay hidden
	arenaR12.hero.position = ew20_r11 + Vector2(96, 0)
	arenaR12.camera_center = arenaR12.hero.position
	arenaR12.tick(Vector2.ZERO)
	check("R14 s20 96px: only head CF29 triggers; a27/a28 visible; unarmed CF22/CF8 and a5/a23 hidden", gateR12.is_entry_armed() and gateR12.is_triggered(29) and not gateR12.is_triggered(22) and not gateR12.is_triggered(8) and not gateR12.is_armed(8) and enemy_by_actor(arenaR12, 27).visible and enemy_by_actor(arenaR12, 28).visible and not enemy_by_actor(arenaR12, 23).visible and not enemy_by_actor(arenaR12, 5).visible)
	# CF29 mode3 chain: 27/28 dead -> 30/31 -> 32/33; remaining must drop by 2 each wave
	kill_and_tick(arenaR12, 27)
	kill_and_tick(arenaR12, 28)
	var r13_30 := enemy_by_actor(arenaR12, 30)
	var r13_31 := enemy_by_actor(arenaR12, 31)
	check("R14 s20 CF29 after 27/28 dead: a30/a31 show, remaining 18", r13_30 != null and r13_30.visible and r13_31 != null and r13_31.visible and arenaR12.remaining == 18, "remaining=%d" % arenaR12.remaining)
	kill_and_tick(arenaR12, 30)
	kill_and_tick(arenaR12, 31)
	var r13_32 := enemy_by_actor(arenaR12, 32)
	var r13_33 := enemy_by_actor(arenaR12, 33)
	check("R14 s20 CF29 after 30/31 dead: a32/a33 show, remaining 16", r13_32 != null and r13_32.visible and r13_33 != null and r13_33.visible and arenaR12.remaining == 16, "remaining=%d" % arenaR12.remaining)
	kill_and_tick(arenaR12, 32)
	kill_and_tick(arenaR12, 33)
	check("R14 s20 CF29 chain dead: CF29 closes and arms CF22, remaining 14, NOT cleared, exit17 still gated", arenaR12.remaining == 14 and not arenaR12.cleared and not arenaR12.exits_available() and gateR12.is_closed(29) and gateR12.is_armed(22) and not gateR12.is_triggered(22) and not gateR12.is_exit_released(17) and not arenaR12._exit_released(arenaR12.exits[0]), "remaining=%d cleared=%s" % [arenaR12.remaining, str(arenaR12.cleared)])
	# Next tick: armed CF22 triggers by hero point (inside its box); its mode1 a23/a24 show, CF8 still unarmed
	arenaR12.tick(Vector2.ZERO)
	check("R14 s20 armed CF22 triggers next tick; a23/a24 visible, a5 hidden, CF8 still unarmed", gateR12.is_triggered(22) and not gateR12.is_armed(8) and not gateR12.is_triggered(8) and enemy_by_actor(arenaR12, 23).visible and enemy_by_actor(arenaR12, 24).visible and not enemy_by_actor(arenaR12, 5).visible)
	for aid in [23, 24]:
		kill_and_tick(arenaR12, aid)
	var r13_cf22_children := [25, 26, 34, 35]
	var r13_all_shown := true
	for aid in r13_cf22_children:
		var hf2 := enemy_by_actor(arenaR12, aid)
		if hf2 == null or not hf2.visible or hf2.waiting_for_activation:
			r13_all_shown = false
	check("R14 s20 CF22 after mode1 a23/a24 dead: mode3 a25/a26/a34/a35 show", r13_all_shown)
	check("R14 s20 CF22 remains open while mode3 children alive; CF8 not yet armed, remaining 12", arenaR12.remaining == 12 and not arenaR12.cleared and not gateR12.is_closed(22) and not gateR12.is_armed(8) and not gateR12.is_exit_released(17), "remaining=%d" % arenaR12.remaining)
	for aid in r13_cf22_children:
		kill_and_tick(arenaR12, aid)
	check("R14 s20 CF22 children dead: CF22 closed and arms CF8, remaining 8, not cleared, exit17 still gated", gateR12.is_closed(22) and gateR12.is_armed(8) and not gateR12.is_triggered(8) and arenaR12.remaining == 8 and not arenaR12.cleared and not gateR12.is_exit_released(17) and not arenaR12.exits_available(), "remaining=%d" % arenaR12.remaining)
	# Next tick: armed CF8 triggers by hero point; its mode1 a5/a6/a7/a9 show, mode3 a3/a4/a18/a19 still hidden
	arenaR12.tick(Vector2.ZERO)
	check("R14 s20 armed CF8 triggers next tick: a5/a6/a7/a9 visible; mode3 children hidden while targets alive", gateR12.is_triggered(8) and enemy_by_actor(arenaR12, 5).visible and enemy_by_actor(arenaR12, 6).visible and enemy_by_actor(arenaR12, 7).visible and enemy_by_actor(arenaR12, 9).visible and not enemy_by_actor(arenaR12, 3).visible and not enemy_by_actor(arenaR12, 18).visible)
	for aid in [5, 6, 7, 9]:
		kill_and_tick(arenaR12, aid)
	var r13_cf8_children := [3, 4, 18, 19]
	var r13_cf8_ok := true
	for aid in r13_cf8_children:
		var hf3 := enemy_by_actor(arenaR12, aid)
		if hf3 == null or not hf3.visible or hf3.waiting_for_activation:
			r13_cf8_ok = false
	check("R14 s20 CF8 after mode1 dead: mode3 a3/a4/a18/a19 show; remaining 4, not cleared, CF8 open, exit gated", r13_cf8_ok and arenaR12.remaining == 4 and not arenaR12.cleared and not gateR12.is_closed(8) and not gateR12.is_exit_released(17) and not arenaR12.exits_available(), "remaining=%d" % arenaR12.remaining)
	check("R14 s20 visible-wave bosses 3/18 registered as live bosses", arenaR12._bosses_remaining == 2 and arenaR12._has_live_boss(), "bosses_rem=%d" % arenaR12._bosses_remaining)
	# kill CF8 children (including bosses 3/18) -> CF8 closes and releases exit17; all bosses dead -> cleared
	for aid in r13_cf8_children:
		kill_and_tick(arenaR12, aid)
	check("R14 s20 all 20 killed: remaining 0, cleared true, CF8 closed, exits available and exit17 visible", arenaR12.remaining == 0 and arenaR12.cleared and gateR12.is_closed(8) and arenaR12.exits_available() and arenaR12._exit_released(arenaR12.exits[0]) and arenaR12.exits[0].art != null and arenaR12.exits[0].art.visible and not arenaR12._has_live_boss(), "remaining=%d cleared=%s" % [arenaR12.remaining, str(arenaR12.cleared)])
	# snapshot + validator roundtrip for fully cleared room
	var snap_r13: Dictionary = arenaR12.snapshot()
	var sv_r13 = SaveValidator.new(lib)
	var sv_r13_msg: String = sv_r13._combat(snap_r13, 20, state61)
	check("R13 SaveValidator accepts fully cleared s20 snapshot", sv_r13_msg == "", sv_r13_msg)
	var arenaR13r := CombatArena.new()
	get_root().add_child(arenaR13r)
	arenaR13r.load_room(lib, 20, state61, ew20_r11)
	arenaR13r.restore(snap_r13)
	check("R13 s20 restore v5 cleared snapshot: remaining 0, cleared, exit released, no live boss", arenaR13r.remaining == 0 and arenaR13r.cleared and arenaR13r.exits_available() and arenaR13r._exit_released(arenaR13r.exits[0]) and not arenaR13r._has_live_boss(), "remaining=%d cleared=%s" % [arenaR13r.remaining, str(arenaR13r.cleared)])
	arenaR13r.queue_free(); arenaR12.queue_free()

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
	check("validator accepts old save missing spawn_gate via default snapshot", no_gate_msg == "", no_gate_msg)
	var bad_gate := {"version": 5, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": 1}
	var bad_msg: String = sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": bad_gate}, 4, s4)
	check("validator rejects v5 spawn_gate snapshot with non-bool entry_armed", bad_msg == "出怪门控起步门状态无效。", bad_msg)
	var bad_v5_version := {"version": 6, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": []}
	check("validator rejects spawn_gate snapshot unknown version v6", sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": bad_v5_version}, 4, s4) != "")
	var v5_missing_armed := {"version": 5, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": []}
	check("validator accepts v5 snapshot missing entry_armed (restore defaults true)", sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": v5_missing_armed}, 4, s4) == "")
	var v4_with_armed := {"version": 4, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": true}
	check("validator rejects v4 snapshot carrying entry_armed key", sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": v4_with_armed}, 4, s4) != "")
	var v4_ok := {"version": 4, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": []}
	check("validator accepts legacy v4 snapshot", sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": v4_ok}, 4, s4) == "")
	var bad_missing_mode2 := {"version": 4, "triggered": [], "closed": [], "mode3_latched": []}
	check("validator rejects v4 snapshot missing mode2_latched", sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": bad_missing_mode2}, 4, s4) != "")
	var ok_msg: String = sv._combat(live_snap, 4, s4)
	check("validator accepts real live snapshot v5 with spawn_gate", ok_msg == "", ok_msg)
	var v3_msg: String = sv._combat({"scene": 4, "cleared": false, "fighters": [], "rng_state": "0", "spawn_gate": {"version": 3, "triggered": [1], "closed": [], "mode3_latched": [3]}}, 4, s4)
	check("validator accepts legacy v3 snapshot", v3_msg == "", v3_msg)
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
	check("validate_snapshot accepts legal s4 gate v4", SpawnGate.validate_snapshot(lib, 4, {"version": 4, "triggered": [1], "closed": [], "mode3_latched": [3], "mode2_latched": []}) == "")
	check("validate_snapshot accepts legal s4 gate v5", SpawnGate.validate_snapshot(lib, 4, {"version": 5, "triggered": [1], "closed": [], "mode3_latched": [3], "mode2_latched": [], "entry_armed": true}) == "")
	check("validate_snapshot accepts v5 missing entry_armed", SpawnGate.validate_snapshot(lib, 4, {"version": 5, "triggered": [1], "closed": [], "mode3_latched": [3], "mode2_latched": []}) == "")
	check("validate_snapshot rejects v5 non-bool entry_armed", SpawnGate.validate_snapshot(lib, 4, {"version": 5, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": 1}) != "")
	check("validate_snapshot rejects v4 carrying entry_armed", SpawnGate.validate_snapshot(lib, 4, {"version": 4, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": [], "entry_armed": true}) != "")
	check("validate_snapshot rejects unknown version v6", SpawnGate.validate_snapshot(lib, 4, {"version": 6, "triggered": [], "closed": [], "mode3_latched": [], "mode2_latched": []}) != "")
	check("validate_snapshot rejects closed without trigger", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [], "closed": [1]}) != "")
	check("validate_snapshot rejects unknown key", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [], "closed": [], "x": 1}) != "")
	check("validate_snapshot rejects duplicate trigger", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": [1, 1], "closed": []}) != "")
	check("validate_snapshot rejects non-array", SpawnGate.validate_snapshot(lib, 4, {"version": 1, "triggered": "x", "closed": []}) != "")
	check("validate_snapshot rejects bool version", SpawnGate.validate_snapshot(lib, 4, {"version": true, "triggered": [], "closed": []}) != "")
	# restore (load path) with missing spawn_gate key uses default snapshot and does not crash
	var arena4missing := CombatArena.new()
	get_root().add_child(arena4missing)
	arena4missing.load_room(lib, 4, state)
	arena4missing.hero.position = Vector2(5000, 5000)
	arena4missing.camera_center = Vector2(5000, 5000)
	var no_gate_snap: Dictionary = {"scene": 4, "cleared": false, "fighters": [], "rng_state": "0"}
	arena4missing.restore(no_gate_snap)
	check("restore old save without spawn_gate resets gate to default", arena4missing.spawn_gate != null and not arena4missing.spawn_gate.is_triggered(1) and arena4missing.spawn_gate.snapshot() == SpawnGate.default_snapshot(), str(arena4missing.spawn_gate.snapshot()))
	arena4missing.queue_free()

	print("ARENA_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)