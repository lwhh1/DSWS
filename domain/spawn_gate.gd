class_name SpawnGate
extends RefCounted
## Original spawn-gate runtime (spawn_runtime r8-1, 226 scenes).
## Pure logic: CombatArena owns the fighters and applies the events returned by evaluate().
## Rules implemented (schema r8-1, Round 8 ruling Y1-Y7):
##  A. each real CF: one-time trigger when hero point is inside its box (rec15=0) or
##     the 1280x720 camera rect intersects its box (rec15=1); both edges inclusive.
##  B. each dt4 enemy is gated independently (per-enemy granularity):
##     mode 5 = visible while alive;
##     mode 1 = parent CF triggered ONLY (original zero-geometry parent gate: once the
##              parent CF is triggered every mode 1 child under it shows on the same frame;
##              no per-enemy trigger square);
##     mode 2 = parent CF triggered AND hero point inside this enemy's own 2D activation
##              box (closed interval, original raw box; re-evaluated every tick so leaving
##              the box hides it again);
##     mode 3 = parent CF triggered AND target current raw hp <= threshold (inclusive,
##              0 = target dead); once shown this enemy latches on (per-enemy, +0x2a0)
##              and does not hide again when the target heals above the threshold.
##     runtime_override hidden_orphan / dead_hidden stay hidden by default (orphan switches off).
##  C. each CF closes when triggered, every linked child is dead, not yet closed and ui not busy;
##     closing releases its "ok" slots (kind44 exit doors).
##  D. alive count is the number of non-dead linked children (equivalent to the engine's
##     alive_count counter, recomputed instead of incremented so snapshots restore cleanly).

const RUNTIME_KEY := "spawn_runtime.json"
const VIEW_SIZE := Vector2(1280, 720)
const SNAPSHOT_VERSION := 3
const LEGACY_SNAPSHOT_VERSION := 1
const LEGACY_V2_SNAPSHOT_VERSION := 2
## Only used as a fallback for a malformed mode 2 box; mode 1 is zero-geometry (parent gate).
const ENEMY_TRIGGER_HALF := 48.0
const SPECIAL_KINDS := ["money", "god_fight", "boss_rush"]

var scene_id: int = -1
var _cf_ids: Array[int] = []
var _cfs: Dictionary = {}
var _enemies: Dictionary = {}
var _enemy_boxes: Dictionary = {}
var _cf_of_exit: Dictionary = {}
var _triggered: Dictionary = {}
var _closed: Dictionary = {}
var _released: Dictionary = {}
var _last_visibility: Dictionary = {}
## Per-enemy one-shot latch for mode 3 only (original +0x2a0: shown once, never reverts).
var _mode3_latched: Dictionary = {}


static func find_scene(library: Variant, id: int) -> Dictionary:
	if library == null:
		return {}
	var runtime: Variant = library.read_json(RUNTIME_KEY)
	if not runtime is Dictionary:
		return {}
	var scenes: Variant = runtime.get("scenes", [])
	if not scenes is Array:
		return {}
	for entry in scenes:
		if entry is Dictionary and int(entry.get("scene_id", -1)) == id:
			return entry
	return {}


## True when the original spawn-gate system drives this room. Special modes, training,
## prologue/ending, trial runs and the player spawn_options multiplier keep the legacy flow.
static func applies(library: Variant, id: int, room: Dictionary, state: Dictionary, stage: Dictionary) -> bool:
	if int(room.get("flags", 0)) != 4:
		return false
	if stage.has("spawn_options"):
		return false
	if str(stage.get("kind", "")) in SPECIAL_KINDS:
		return false
	if BossRushRules.active(state):
		return false
	if state.has("trial_skill_ids"):
		return false
	if id in ScriptService.TRAINING_GUIDES:
		return false
	if id in ScriptService.PROLOGUE_SCENES or id == ScriptService.ENDING_SCENE:
		return false
	return not find_scene(library, id).is_empty()


static func create(library: Variant, id: int, room: Dictionary, state: Dictionary, stage: Dictionary) -> SpawnGate:
	if not applies(library, id, room, state, stage):
		return null
	var runtime_scene := find_scene(library, id)
	if runtime_scene.is_empty():
		return null
	var gate := SpawnGate.new()
	gate.setup(runtime_scene)
	return gate


func setup(runtime_scene: Dictionary) -> void:
	scene_id = int(runtime_scene.get("scene_id", -1))
	_cf_ids.clear()
	_cfs.clear()
	_enemies.clear()
	_enemy_boxes.clear()
	_cf_of_exit.clear()
	_triggered.clear()
	_closed.clear()
	_released.clear()
	_last_visibility.clear()
	_mode3_latched.clear()
	for cf in runtime_scene.get("cfs", []):
		var cf_id := int(cf.get("actor_index", -1))
		var slots: Array[int] = []
		for slot in cf.get("slots", []):
			if str(slot.get("status", "")) == "ok" and slot.get("target_actor") != null:
				var target := int(slot.get("target_actor"))
				slots.append(target)
				if not _cf_of_exit.has(target):
					_cf_of_exit[target] = cf_id
		var record := {
			"rec15": _rec15_value(cf.get("rec15")),
			"box": _box_of(cf.get("box", [0, 0, 0, 0])),
			"slots": slots,
			"children": [],
		}
		_cfs[cf_id] = record
		_cf_ids.append(cf_id)
	for enemy in runtime_scene.get("enemies", []):
		var actor_index := int(enemy.get("actor_index", -1))
		_enemies[actor_index] = enemy
		_enemy_boxes[actor_index] = _trigger_box(enemy)
		if str(enemy.get("parent_class", "")) == "real_cf" and enemy.get("parent_actor") != null:
			var parent_id := int(enemy.get("parent_actor"))
			if _cfs.has(parent_id):
				_cfs[parent_id].children.append(actor_index)


## Per-enemy activation box for mode 2 only. Mode 1 is a pure parent-CF gate with zero
## geometry (its raw box is a legacy hit box, never read by the activation chain); modes
## 3/5 do not use geometry either. Mode 2 keeps its original 2D activation box (closed
## interval, raw[10..13] normalized). ENEMY_TRIGGER_HALF is retained solely as a malformed
## mode 2 fallback so broken data stays reachable.
func _trigger_box(enemy: Dictionary) -> Rect2:
	var mode := int(enemy.get("mode", 0))
	if mode != 2:
		return Rect2()
	var parent_class := "" if enemy.get("parent_class") == null else str(enemy.get("parent_class"))
	var has_cf := parent_class == "real_cf" and enemy.get("parent_actor") != null and _cfs.has(int(enemy.get("parent_actor")))
	var cf_box := Rect2()
	if has_cf:
		cf_box = _cfs[int(enemy.get("parent_actor"))]["box"]
	var raw := _box_of(enemy.get("box", [0, 0, 0, 0]))
	if not has_cf or (raw.size.x > 0.0 and raw.size.y > 0.0 and box_intersects(raw, cf_box)):
		return raw
	var anchor := Vector2(float(enemy.get("x", 0.0)), float(enemy.get("y", 0.0)))
	anchor.x = clampf(anchor.x, cf_box.position.x, cf_box.end.x)
	anchor.y = clampf(anchor.y, cf_box.position.y, cf_box.end.y)
	var box := Rect2(anchor - Vector2(ENEMY_TRIGGER_HALF, ENEMY_TRIGGER_HALF), Vector2(ENEMY_TRIGGER_HALF * 2.0, ENEMY_TRIGGER_HALF * 2.0))
	return _clip_box(box, cf_box)


static func _clip_box(box: Rect2, limits: Rect2) -> Rect2:
	var x1 := maxf(box.position.x, limits.position.x)
	var y1 := maxf(box.position.y, limits.position.y)
	var x2 := minf(box.end.x, limits.end.x)
	var y2 := minf(box.end.y, limits.end.y)
	if x2 < x1 or y2 < y1:
		return Rect2(limits.position, Vector2.ZERO)
	return Rect2(x1, y1, x2 - x1, y2 - y1)


static func _rec15_value(value: Variant) -> int:
	if value == null:
		return -1
	return int(value)


static func _box_of(raw: Variant) -> Rect2:
	if not raw is Array or raw.size() < 4:
		return Rect2()
	var x1 := float(raw[0])
	var y1 := float(raw[1])
	var x2 := float(raw[2])
	var y2 := float(raw[3])
	return Rect2(minf(x1, x2), minf(y1, y2), absf(x2 - x1), absf(y2 - y1))


func has_enemy(actor_index: int) -> bool:
	return _enemies.has(actor_index)


## Default-permanently-hidden enemies (16 hidden_orphan + 2 dead_hidden).
func is_default_hidden(actor_index: int) -> bool:
	if not _enemies.has(actor_index):
		return false
	var override := str(_enemies[actor_index].get("runtime_override", "none"))
	return override == "hidden_orphan" or override == "dead_hidden"


## Exits that are not targeted by any CF ok slot keep the legacy behaviour (released).
func is_exit_released(exit_actor: int) -> bool:
	if not _cf_of_exit.has(exit_actor):
		return true
	return _released.has(exit_actor)


func cf_count() -> int:
	return _cf_ids.size()


func enemy_count() -> int:
	return _enemies.size()


func is_triggered(cf_id: int) -> bool:
	return _triggered.has(cf_id)


func is_closed(cf_id: int) -> bool:
	return _closed.has(cf_id)


func is_released(target_actor: int) -> bool:
	return _released.has(target_actor)


## Runs A -> B -> C for one 40Hz logic tick.
## hp_by_actor / dead_by_actor are keyed by actor_index (= fighter.editor_id).
## Returns {"show": Array[int], "hide": Array[int], "released": Array[int], "closed": Array[int], "changed": bool}
func evaluate(hero_point: Vector2, camera_rect: Rect2, hp_by_actor: Dictionary, dead_by_actor: Dictionary, ui_busy: bool = false) -> Dictionary:
	var show: Array[int] = []
	var hide: Array[int] = []
	var newly_released: Array[int] = []
	var newly_closed: Array[int] = []
	# A. real CF one-time trigger
	for cf_id in _cf_ids:
		if _triggered.has(cf_id):
			continue
		var cf: Dictionary = _cfs[cf_id]
		var rec15 := int(cf["rec15"])
		var hit := false
		if rec15 == 0:
			hit = box_contains(cf["box"], hero_point)
		elif rec15 == 1:
			hit = box_intersects(cf["box"], camera_rect)
		if hit:
			_triggered[cf_id] = true
	# B. per-enemy visibility rule:
	#    mode 1/2/5 are re-evaluated every tick (mode 2 hides when the hero leaves its box);
	#    mode 3 is the only mode with a per-enemy one-shot latch (shown once, never reverts).
	for actor_index: int in _enemies:
		var enemy: Dictionary = _enemies[actor_index]
		var dead := bool(dead_by_actor.get(actor_index, false))
		var visible := false
		if not dead:
			var override := str(enemy.get("runtime_override", "none"))
			var always_hidden := override == "hidden_orphan" or override == "dead_hidden"
			if not always_hidden:
				var mode := int(enemy.get("mode", 0))
				if mode == 3 and _mode3_latched.has(actor_index):
					visible = true
				elif _enemy_should_show(enemy, hero_point, hp_by_actor, dead_by_actor):
					visible = true
					if mode == 3:
						_mode3_latched[actor_index] = true
		var previous := bool(_last_visibility.get(actor_index, false))
		if visible and not previous:
			show.append(actor_index)
		elif previous and not visible and not dead:
			hide.append(actor_index)
		_last_visibility[actor_index] = visible
	# C. group gate close + ok-slot release
	for cf_id in _cf_ids:
		if _closed.has(cf_id) or not _triggered.has(cf_id) or ui_busy:
			continue
		var alive := false
		for child: int in _cfs[cf_id]["children"]:
			if not bool(dead_by_actor.get(child, false)):
				alive = true
				break
		if alive:
			continue
		_closed[cf_id] = true
		newly_closed.append(cf_id)
		for target: int in _cfs[cf_id]["slots"]:
			if not _released.has(target):
				_released[target] = true
				newly_released.append(target)
	return {
		"show": show,
		"hide": hide,
		"released": newly_released,
		"closed": newly_closed,
		"changed": not newly_closed.is_empty() or not newly_released.is_empty(),
	}


func _enemy_should_show(enemy: Dictionary, hero_point: Vector2, hp_by_actor: Dictionary, dead_by_actor: Dictionary) -> bool:
	var override := str(enemy.get("runtime_override", "none"))
	if override == "hidden_orphan" or override == "dead_hidden":
		return false
	var mode := int(enemy.get("mode", 0))
	if mode == 5:
		return true
	var parent_class := "" if enemy.get("parent_class") == null else str(enemy.get("parent_class"))
	var parent_triggered := false
	if parent_class == "real_cf" and enemy.get("parent_actor") != null:
		parent_triggered = _triggered.has(int(enemy.get("parent_actor")))
	elif parent_class == "dual" and enemy.get("parent_actor") != null:
		# dual objects are monster + gate: their gate part triggers once the monster is dead
		parent_triggered = bool(dead_by_actor.get(int(enemy.get("parent_actor")), false))
	else:
		return false
	if not parent_triggered:
		return false
	match mode:
		1:
			# Original mode 1: pure parent-CF gate (zero geometry; whole group shows same frame).
			return true
		2:
			# Original mode 2: hero point inside own 2D activation box (closed interval).
			return box_contains(_enemy_boxes.get(int(enemy.get("actor_index", -1)), Rect2()), hero_point)
		3:
			if enemy.get("target_actor") == null:
				return false
			var target := int(enemy.get("target_actor"))
			if bool(dead_by_actor.get(target, false)):
				return true
			if not hp_by_actor.has(target):
				return false
			return int(hp_by_actor[target]) <= int(enemy.get("threshold", 0))
	return false


static func box_contains(box: Rect2, point: Vector2) -> bool:
	return point.x >= box.position.x and point.x <= box.end.x and point.y >= box.position.y and point.y <= box.end.y


static func box_intersects(a: Rect2, b: Rect2) -> bool:
	return a.position.x <= b.end.x and a.end.x >= b.position.x and a.position.y <= b.end.y and a.end.y >= b.position.y


func snapshot() -> Dictionary:
	var triggered: Array[int] = []
	var closed: Array[int] = []
	for cf_id in _cf_ids:
		if _triggered.has(cf_id):
			triggered.append(cf_id)
		if _closed.has(cf_id):
			closed.append(cf_id)
	var latched: Array[int] = []
	for actor_index: int in _enemies:
		if _mode3_latched.has(actor_index):
			latched.append(actor_index)
	return { "version": SNAPSHOT_VERSION, "triggered": triggered, "closed": closed, "mode3_latched": latched }


func restore_state(saved: Variant) -> bool:
	if not saved is Dictionary:
		return false
	var version := int(saved.get("version", 0))
	if version != SNAPSHOT_VERSION and version != LEGACY_V2_SNAPSHOT_VERSION and version != LEGACY_SNAPSHOT_VERSION:
		return false
	_triggered.clear()
	_closed.clear()
	_released.clear()
	_last_visibility.clear()
	_mode3_latched.clear()
	for raw in saved.get("triggered", []):
		var cf_id := int(raw)
		if _cfs.has(cf_id):
			_triggered[cf_id] = true
	for raw in saved.get("closed", []):
		var cf_id := int(raw)
		if _cfs.has(cf_id):
			_closed[cf_id] = true
			_triggered[cf_id] = true
	for cf_id in _closed:
		for target: int in _cfs[cf_id]["slots"]:
			_released[target] = true
	if version == SNAPSHOT_VERSION:
		for raw in saved.get("mode3_latched", []):
			var actor_index := int(raw)
			if _is_latchable_mode3(actor_index):
				_mode3_latched[actor_index] = true
	elif version == LEGACY_V2_SNAPSHOT_VERSION:
		# Legacy v2 stored every shown enemy in "spawned" (global latch). Only mode 3
		# keeps a permanent latch now; mode 1 is rebuilt from triggered and mode 2 is
		# re-evaluated against the restored hero position / its own box.
		for raw in saved.get("spawned", []):
			var actor_index := int(raw)
			if _is_latchable_mode3(actor_index):
				_mode3_latched[actor_index] = true
	return true


func _is_latchable_mode3(actor_index: int) -> bool:
	if not _enemies.has(actor_index):
		return false
	var enemy: Dictionary = _enemies[actor_index]
	if int(enemy.get("mode", 0)) != 3:
		return false
	var override := str(enemy.get("runtime_override", "none"))
	return override != "hidden_orphan" and override != "dead_hidden"


## Validator helper: returns "" when valid, otherwise a save error message.
static func validate_snapshot(library: Variant, id: int, saved: Variant) -> String:
	if not saved is Dictionary:
		return "出怪门控检查点无效。"
	if not _is_whole_number(saved.get("version", null)):
		return "出怪门控版本无效。"
	var version := int(saved.get("version", 0))
	if version != SNAPSHOT_VERSION and version != LEGACY_V2_SNAPSHOT_VERSION and version != LEGACY_SNAPSHOT_VERSION:
		return "出怪门控版本无效。"
	for key in saved:
		if key == "version" or key == "triggered" or key == "closed":
			continue
		if key == "spawned" and version == LEGACY_V2_SNAPSHOT_VERSION:
			continue
		if key == "mode3_latched" and version == SNAPSHOT_VERSION:
			continue
		return "出怪门控检查点字段无效。"
	var runtime_scene := find_scene(library, id)
	if runtime_scene.is_empty():
		return "出怪门控场景无效。"
	var cf_ids: Dictionary = {}
	var enemy_ids: Dictionary = {}
	for cf in runtime_scene.get("cfs", []):
		cf_ids[int(cf.get("actor_index", -1))] = true
	for enemy in runtime_scene.get("enemies", []):
		enemy_ids[int(enemy.get("actor_index", -1))] = true
	var triggered_raw: Variant = saved.get("triggered", null)
	if not triggered_raw is Array:
		return "出怪门控触发状态无效。"
	var triggered: Dictionary = {}
	for raw in triggered_raw:
		if not _is_whole_number(raw):
			return "出怪门控触发状态无效。"
		var cf_id := int(raw)
		if not cf_ids.has(cf_id) or triggered.has(cf_id):
			return "出怪门控触发状态无效。"
		triggered[cf_id] = true
	var closed_raw: Variant = saved.get("closed", null)
	if not closed_raw is Array:
		return "出怪门控关场状态无效。"
	var closed: Dictionary = {}
	for raw in closed_raw:
		if not _is_whole_number(raw):
			return "出怪门控关场状态无效。"
		var cf_id := int(raw)
		if not cf_ids.has(cf_id) or closed.has(cf_id) or not triggered.has(cf_id):
			return "出怪门控关场状态无效。"
		closed[cf_id] = true
	if version == LEGACY_V2_SNAPSHOT_VERSION:
		var spawned_raw: Variant = saved.get("spawned", null)
		if not spawned_raw is Array:
			return "出怪门控刷出状态无效。"
		var spawned: Dictionary = {}
		for raw in spawned_raw:
			if not _is_whole_number(raw):
				return "出怪门控刷出状态无效。"
			var actor_index := int(raw)
			if not enemy_ids.has(actor_index) or spawned.has(actor_index):
				return "出怪门控刷出状态无效。"
			spawned[actor_index] = true
	elif version == SNAPSHOT_VERSION:
		var latched_raw: Variant = saved.get("mode3_latched", null)
		if not latched_raw is Array:
			return "出怪门控锁存状态无效。"
		var latched: Dictionary = {}
		for raw in latched_raw:
			if not _is_whole_number(raw):
				return "出怪门控锁存状态无效。"
			var actor_index := int(raw)
			if not enemy_ids.has(actor_index) or latched.has(actor_index):
				return "出怪门控锁存状态无效。"
			if not _is_latchable_mode3_in_scene(runtime_scene, actor_index):
				return "出怪门控锁存状态无效。"
			latched[actor_index] = true
	return ""

static func _is_latchable_mode3_in_scene(runtime_scene: Dictionary, actor_index: int) -> bool:
	for enemy in runtime_scene.get("enemies", []):
		if int(enemy.get("actor_index", -1)) != actor_index:
			continue
		if int(enemy.get("mode", 0)) != 3:
			return false
		var override := str(enemy.get("runtime_override", "none"))
		return override != "hidden_orphan" and override != "dead_hidden"
	return false

static func _is_whole_number(value: Variant) -> bool:
	if value is int:
		return true
	if value is float:
		return value == floorf(value) and absf(value) < 1e12
	return false