class_name SpawnGate
extends RefCounted
## Original spawn-gate runtime (spawn_runtime r7-1, 226 scenes).
## Pure logic: CombatArena owns the fighters and applies the events returned by evaluate().
## Rules implemented (schema r7-1):
##  A. each real CF: one-time trigger when hero point is inside its box (rec15=0) or
##     the 1280x720 camera rect intersects its box (rec15=1); both edges inclusive.
##  B. each dt4 enemy: mode 5 = visible while alive; mode 1 = parent CF triggered;
##     mode 2 = parent CF triggered and hero point inside own box;
##     mode 3 = parent CF triggered and target hp <= absolute threshold (0 = target dead).
##     runtime_override hidden_orphan / dead_hidden stay hidden by default (orphan switches off).
##  C. each CF closes when triggered, every linked child is dead, not yet closed and ui not busy;
##     closing releases its "ok" slots (kind44 exit doors).
##  D. alive count is the number of non-dead linked children (equivalent to the engine's
##     alive_count counter, recomputed instead of incremented so snapshots restore cleanly).

const RUNTIME_KEY := "spawn_runtime.json"
const VIEW_SIZE := Vector2(1280, 720)
const SNAPSHOT_VERSION := 1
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
		_enemy_boxes[actor_index] = _box_of(enemy.get("box", [0, 0, 0, 0]))
		if str(enemy.get("parent_class", "")) == "real_cf" and enemy.get("parent_actor") != null:
			var parent_id := int(enemy.get("parent_actor"))
			if _cfs.has(parent_id):
				_cfs[parent_id].children.append(actor_index)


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
	# B. per-enemy visibility rule
	for actor_index: int in _enemies:
		var dead := bool(dead_by_actor.get(actor_index, false))
		var visible := false
		if not dead:
			visible = _enemy_should_show(_enemies[actor_index], hero_point, hp_by_actor, dead_by_actor)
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
	var mode := int(enemy.get("mode", 0))
	if mode == 5:
		return true
	var override := str(enemy.get("runtime_override", "none"))
	if override == "hidden_orphan" or override == "dead_hidden":
		return false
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
			return true
		2:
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
	return { "version": SNAPSHOT_VERSION, "triggered": triggered, "closed": closed }


func restore_state(saved: Variant) -> bool:
	if not saved is Dictionary or int(saved.get("version", 0)) != SNAPSHOT_VERSION:
		return false
	_triggered.clear()
	_closed.clear()
	_released.clear()
	_last_visibility.clear()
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
	return true


## Validator helper: returns "" when valid, otherwise a save error message.
static func validate_snapshot(library: Variant, id: int, saved: Variant) -> String:
	if not saved is Dictionary:
		return "出怪门控检查点无效。"
	if not _is_whole_number(saved.get("version", null)) or int(saved.get("version", 0)) != SNAPSHOT_VERSION:
		return "出怪门控版本无效。"
	for key in saved:
		if key != "version" and key != "triggered" and key != "closed":
			return "出怪门控检查点字段无效。"
	var runtime_scene := find_scene(library, id)
	if runtime_scene.is_empty():
		return "出怪门控场景无效。"
	var cf_ids: Dictionary = {}
	for cf in runtime_scene.get("cfs", []):
		cf_ids[int(cf.get("actor_index", -1))] = true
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
	return ""


static func _is_whole_number(value: Variant) -> bool:
	if value is int:
		return true
	if value is float:
		return value == floorf(value) and absf(value) < 1e12
	return false