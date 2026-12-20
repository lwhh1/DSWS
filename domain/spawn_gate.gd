class_name SpawnGate
extends RefCounted
## Original spawn-gate runtime (spawn_runtime r8-1, 226 scenes).
## Pure logic: CombatArena owns the fighters and applies the events returned by evaluate().
## Rules implemented (Round 8 + Round 10 rulings; Round 13 owner-gate rollback; Round 14 CF relay chain):
##  A. each real CF: one-time trigger when hero point is inside its box (rec15=0)
##     or the real camera viewport rect intersects its box (rec15=1); both edges inclusive.
##     Round 14: CF relay chain (raw[23]=attr23 / +0x3c0). Only the chain head(s) start
##     ARMED (+0x3a4=1); a CF may only be triggered by geometry when armed. When a CF closes,
##     checkFieldClosed arms its next_cf (+0x3c0 successor +0x3a4=1); the successor still must
##     satisfy its own rec15 geometry on a later tick to trigger (+0x3a5). In production the
##     unique head equals hero.raw[19] (115/115 multi-CF rooms); single-CF rooms are their own
##     head. If next_cf data is absent (legacy synthetic scenes) the gate fails open to the
##     Round 13 all-CF-armed baseline. cf_hero_owner_gate stays default OFF: head=owner already
##     gives wave 1 its owner semantics without permanently suppressing relayed successors.
##     Round 10's owner gate (hero a0.raw[19] == CF actor_index) is kept behind an explicit
##     switch but defaults OFF (r8-1 data-contract baseline): multi-CF rooms rely on every CF
##     group's geometry/chain to spawn waves 2/3/4. Set true only for explicit comparison.
##  B. each dt4 enemy is gated independently (per-enemy granularity):
##     mode 5 = visible while alive;
##     mode 1 = parent CF triggered ONLY (original zero-geometry parent gate: once the
##              parent CF is triggered every mode 1 child under it shows on the same frame;
##              no per-enemy trigger square);
##     mode 2 = parent CF triggered AND hero point inside this enemy's own 2D activation
##              box (closed interval); once shown it latches on (original +0x2a0), so
##              leaving the box no longer hides it. mode2_rehide_on_leave=true restores
##              the old playable per-tick re-evaluation;
##     mode 3 = parent CF triggered AND target current raw hp <= threshold (inclusive,
##              0 = target dead); once shown this enemy latches on (per-enemy, +0x2a0)
##              and does not hide again when the target heals above the threshold.
##     runtime_override hidden_orphan / dead_hidden stay hidden by default (orphan switches off).
##  C. each CF closes when triggered, every linked child is dead, not yet closed and ui not busy;
##     closing releases its "ok" slots (kind44 exit doors) and arms next_cf (idempotent; an
##     already-closed ring target is a no-op, never revives children or releases slots again).
##  D. alive count is the number of non-dead linked children (equivalent to the engine's
##     alive_count counter, recomputed instead of incremented so snapshots restore cleanly).
##  E. PLAYABLE-ONLY entry grace (Round 11; NOT original faithful): after a room loads, CF
##     triggering (rec15=0 hero-point AND rec15=1 camera-rect) is suspended until the hero's
##     distance from the entry anchor reaches entry_grace_distance. 0.0 = original faithful
##     (trigger on the very first tick). Snapshot v5 adds entry_armed; v1-v4 read as armed.

const RUNTIME_KEY := "spawn_runtime.json"
const VIEW_SIZE := Vector2(1280, 720)
const SNAPSHOT_VERSION := 5
const LEGACY_V4_SNAPSHOT_VERSION := 4
const LEGACY_V3_SNAPSHOT_VERSION := 3
const LEGACY_V2_SNAPSHOT_VERSION := 2
const LEGACY_SNAPSHOT_VERSION := 1
## Round 13 consensus: default OFF (r8-1 data contract / playable baseline). Round 10 had
## defaulted this ON, which permanently suppressed non-owner CF groups in multi-CF rooms
## (later chapters, tower) so only wave 1 spawned. Explicit true remains for A/B comparison.
const CF_HERO_OWNER_GATE_DEFAULT := false
## Round 14: CF raw[23] relay chain (armed +0x3a4 -> geometry trigger +0x3a5).
const CF_RELAY_CHAIN_DEFAULT := true
const MODE2_REHIDE_ON_LEAVE_DEFAULT := false
## Round 11 playable entry grace (NOT original): while the hero is closer than this many px
## to the room entry anchor, CF triggering (rec15=0 point and rec15=1 camera alike) is suspended.
## 0.0 disables the grace and restores the original faithful "trigger on the first tick".
const ENTRY_GRACE_DISTANCE_DEFAULT := 96.0
## Only used as a fallback for a malformed mode 2 box; mode 1 is zero-geometry (parent gate).
const ENEMY_TRIGGER_HALF := 48.0
const SPECIAL_KINDS := ["money", "god_fight", "boss_rush"]

var scene_id: int = -1
var cf_hero_owner_gate: bool = CF_HERO_OWNER_GATE_DEFAULT
var cf_relay_chain: bool = CF_RELAY_CHAIN_DEFAULT
var hero_owner_index: int = -1
var mode2_rehide_on_leave: bool = MODE2_REHIDE_ON_LEAVE_DEFAULT
## Round 11 entry grace (playable default; set 0.0 for original faithful behaviour).
var entry_grace_distance: float = ENTRY_GRACE_DISTANCE_DEFAULT
var _entry_anchor: Vector2 = Vector2.ZERO
var _entry_anchor_bound: bool = false
var _entry_armed: bool = true
var _cf_ids: Array[int] = []
var _cfs: Dictionary = {}
var _enemies: Dictionary = {}
var _enemy_boxes: Dictionary = {}
var _cf_of_exit: Dictionary = {}
var _exit_cfs: Dictionary = {}
var _has_chain_data: bool = false
var _next_cf: Dictionary = {}
var _heads: Dictionary = {}
var _armed: Dictionary = {}
var _relay_armed: Dictionary = {}
var _triggered: Dictionary = {}
var _closed: Dictionary = {}
var _released: Dictionary = {}
var _last_visibility: Dictionary = {}
## Per-enemy one-shot latches (original +0x2a0: shown once, never reverts).
var _mode3_latched: Dictionary = {}
var _mode2_latched: Dictionary = {}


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


## Owner index (a0.raw[19]) of the hero actor in the room. The original engine registers
## the cat-3 actor as hero and copies raw[19] into hero.attr19. Returns -1 when absent.
static func hero_owner_index_from_room(library: Variant, room: Dictionary) -> int:
	if library == null or not room is Dictionary:
		return -1
	var actors: Variant = room.get("actors", [])
	if not actors is Array:
		return -1
	var definitions: Variant = null
	if library != null:
		var config: Variant = library.read_json("scenes/config.json")
		if config is Dictionary:
			definitions = config.get("object_types", null)
	if definitions is Array:
		for actor in actors:
			if not actor is Dictionary:
				continue
			var values: Variant = actor.get("values", [])
			if not values is Array or values.size() <= 19:
				continue
			var type_id := int(values[0])
			if type_id >= 0 and type_id < definitions.size() and definitions[type_id] is Array and definitions[type_id].size() > 4 and int(definitions[type_id][4]) == 3:
				return int(values[19])
	for actor in actors:
		if actor is Dictionary and actor.get("id") != null and int(actor.get("id")) == 0:
			var values0: Variant = actor.get("values", [])
			if values0 is Array and values0.size() > 19:
				return int(values0[19])
	return -1


static func create(library: Variant, id: int, room: Dictionary, state: Dictionary, stage: Dictionary) -> SpawnGate:
	if not applies(library, id, room, state, stage):
		return null
	var runtime_scene := find_scene(library, id)
	if runtime_scene.is_empty():
		return null
	var gate := SpawnGate.new()
	var owner_index := hero_owner_index_from_room(library, room)
	gate.setup(runtime_scene, owner_index)
	# Fail open to the playable baseline only when the hero actor / raw[19] is absent,
	# so a data gap cannot silently suppress every CF in the room.
	if owner_index < 0:
		gate.cf_hero_owner_gate = false
	return gate


func setup(runtime_scene: Dictionary, owner_index: int = -1) -> void:
	scene_id = int(runtime_scene.get("scene_id", -1))
	hero_owner_index = owner_index
	entry_anchor_reset()
	_cf_ids.clear()
	_cfs.clear()
	_enemies.clear()
	_enemy_boxes.clear()
	_cf_of_exit.clear()
	_exit_cfs.clear()
	_next_cf.clear()
	_heads.clear()
	_has_chain_data = false
	_reset_runtime_state()
	for cf in runtime_scene.get("cfs", []):
		var cf_id := int(cf.get("actor_index", -1))
		var slots: Array[int] = []
		for slot in cf.get("slots", []):
			if str(slot.get("status", "")) == "ok" and slot.get("target_actor") != null:
				var target := int(slot.get("target_actor"))
				slots.append(target)
				if not _cf_of_exit.has(target):
					_cf_of_exit[target] = cf_id
				if not _exit_cfs.has(target):
					_exit_cfs[target] = []
				_exit_cfs[target].append(cf_id)
		var cf_owner_index := cf_id
		var owner_gate: Variant = cf.get("owner_gate", null)
		if owner_gate is Dictionary and owner_gate.get("hero_attr19_must_equal") != null:
			cf_owner_index = int(owner_gate.get("hero_attr19_must_equal"))
		var record := {
			"rec15": _rec15_value(cf.get("rec15")),
			"box": _box_of(cf.get("box", [0, 0, 0, 0])),
			"slots": slots,
			"children": [],
			"owner_index": cf_owner_index,
		}
		_cfs[cf_id] = record
		_cf_ids.append(cf_id)
		if cf.has("next_cf") and _is_whole_number(cf.get("next_cf")):
			_has_chain_data = true
			_next_cf[cf_id] = int(cf.get("next_cf"))
	for cf_id in _cf_ids:
		if not _next_cf.has(cf_id):
			_next_cf[cf_id] = -1
		var next_id := int(_next_cf[cf_id])
		if next_id == cf_id or not _cfs.has(next_id):
			_next_cf[cf_id] = -1
	var pointed: Dictionary = {}
	for cf_id in _cf_ids:
		var next_id := int(_next_cf[cf_id])
		if next_id >= 0:
			pointed[next_id] = true
	for cf_id in _cf_ids:
		if not pointed.has(cf_id):
			_heads[cf_id] = true
	if _heads.is_empty():
		# Pure cycle / broken chain: fail open to every CF armed.
		for cf_id in _cf_ids:
			_heads[cf_id] = true
	for enemy in runtime_scene.get("enemies", []):
		var actor_index := int(enemy.get("actor_index", -1))
		_enemies[actor_index] = enemy
		_enemy_boxes[actor_index] = _trigger_box(enemy)
		if str(enemy.get("parent_class", "")) == "real_cf" and enemy.get("parent_actor") != null:
			var parent_id := int(enemy.get("parent_actor"))
			if _cfs.has(parent_id):
				_cfs[parent_id].children.append(actor_index)
	_chain_rebuild_armed()


func _reset_runtime_state() -> void:
	_triggered.clear()
	_closed.clear()
	_released.clear()
	_last_visibility.clear()
	_mode3_latched.clear()
	_mode2_latched.clear()
	_armed.clear()
	_relay_armed.clear()


## Round 14: compute the +0x3a4 armed set. Head(s) are armed from room load; each closed CF
## arms its next_cf (relay). Missing chain data fails open to every CF armed (Round 13 base).
func _chain_rebuild_armed() -> void:
	_armed.clear()
	_relay_armed.clear()
	if not (cf_relay_chain and _has_chain_data):
		for cf_id in _cf_ids:
			_armed[cf_id] = true
		return
	for head in _heads:
		_armed[head] = true
	for cf_id in _closed:
		var next_id := int(_next_cf.get(cf_id, -1))
		if next_id >= 0 and _cfs.has(next_id) and not _closed.has(next_id):
			_armed[next_id] = true
			_relay_armed[next_id] = true


func is_armed(cf_id: int) -> bool:
	return _armed.has(cf_id)


func chain_head_ids() -> Array[int]:
	var out: Array[int] = []
	for cf_id in _cf_ids:
		if _heads.has(cf_id):
			out.append(cf_id)
	return out


func next_cf_of(cf_id: int) -> int:
	return int(_next_cf.get(cf_id, -1))


static func default_snapshot() -> Dictionary:
	return {
		"version": SNAPSHOT_VERSION,
		"triggered": [],
		"closed": [],
		"mode3_latched": [],
		"mode2_latched": [],
		"entry_armed": true,
	}


func set_hero_owner_index(owner_index: int) -> void:
	hero_owner_index = owner_index


func set_cf_hero_owner_gate(enabled: bool) -> void:
	cf_hero_owner_gate = enabled


## Round 14 diagnostic switch: false restores the Round 13 all-CF-armed baseline.
func set_cf_relay_chain(enabled: bool) -> void:
	cf_relay_chain = enabled
	_chain_rebuild_armed()


func set_mode2_rehide_on_leave(enabled: bool) -> void:
	mode2_rehide_on_leave = enabled
	if enabled:
		_mode2_latched.clear()


## Round 11: reset the entry-grace state; unbound gates stay armed (unit-test friendly).
func entry_anchor_reset() -> void:
	_entry_anchor_bound = false
	_entry_anchor = Vector2.ZERO
	_entry_armed = true


## Round 11: call once per room load AFTER hero.position is clamped (combat_arena.gd).
## Arms immediately when entry_grace_distance <= 0.0 (original faithful).
func begin_entry(hero_point: Vector2) -> void:
	_entry_anchor = hero_point
	_entry_anchor_bound = true
	_entry_armed = entry_grace_distance <= 0.0


## Round 11: restore path only rebinds the anchor; it never re-arms or re-suspends.
func set_entry_anchor(hero_point: Vector2) -> void:
	_entry_anchor = hero_point
	_entry_anchor_bound = true


func set_entry_grace_distance(distance: float) -> void:
	entry_grace_distance = maxf(0.0, distance)


func is_entry_armed() -> bool:
	return _entry_armed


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


## Diagnostic predicates for the explicit owner-gate comparison switch (default OFF).
## Round 13: owner-blocked children must NOT be excluded from clear, boss registration or
## exit release; these predicates never alter clear/exit progression.
func is_cf_owner_blocked(cf_id: int) -> bool:
	if not cf_hero_owner_gate or hero_owner_index < 0:
		return false
	if not _cfs.has(cf_id):
		return false
	return int(_cfs[cf_id].get("owner_index", -1)) != hero_owner_index


func is_owner_blocked_enemy(actor_index: int) -> bool:
	if not _enemies.has(actor_index):
		return false
	var enemy: Dictionary = _enemies[actor_index]
	if str(enemy.get("parent_class", "")) != "real_cf":
		return false
	if enemy.get("parent_actor") == null:
		return false
	return is_cf_owner_blocked(int(enemy.get("parent_actor")))


## Round 13: only static hidden overrides (hidden_orphan / dead_hidden) are excluded from
## clear/boss accounting. Owner-blocked children and dual_gated children are never excluded
## here; every non-hidden enemy must actually spawn and be killed before the room clears.
func is_clear_excluded(actor_index: int) -> bool:
	return is_default_hidden(actor_index)


## Exits not targeted by any CF ok slot stay released (legacy). Otherwise the exit stays
## gated until one of its owning CFs actually closes and releases its ok slot. Round 13
## removed Round 12's "all owning CFs owner-blocked => derived release" shortcut.
func is_exit_released(exit_actor: int) -> bool:
	if not _exit_cfs.has(exit_actor):
		return true
	if _released.has(exit_actor):
		return true
	var owners: Array = _exit_cfs[exit_actor]
	return owners.is_empty()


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
	# Round 11 playable entry grace: suspend ALL CF triggering (rec15=0 point and rec15=1
	# camera alike) until the hero has moved entry_grace_distance px from the entry anchor.
	if _entry_anchor_bound and not _entry_armed:
		if hero_point.distance_to(_entry_anchor) >= entry_grace_distance:
			_entry_armed = true
	# A. real CF one-time trigger (owner gate checked before any geometry / relay)
	if _entry_armed:
		for cf_id in _cf_ids:
			if _triggered.has(cf_id):
				continue
			if not _armed.has(cf_id):
				continue
			var cf: Dictionary = _cfs[cf_id]
			if cf_hero_owner_gate and int(cf.get("owner_index", -1)) != hero_owner_index and not _relay_armed.has(cf_id):
				continue
			var rec15 := int(cf["rec15"])
			var hit := false
			if rec15 == 0:
				hit = box_contains(cf["box"], hero_point)
			elif rec15 == 1:
				hit = box_intersects(cf["box"], camera_rect)
			if hit:
				_triggered[cf_id] = true
	# B. per-enemy visibility rule:
	#    mode 1/5 are re-evaluated every tick;
	#    mode 2 and mode 3 are per-enemy one-shot latches (shown once, never revert);
	#    mode2_rehide_on_leave=true restores the old playable per-tick mode 2 geometry.
	for actor_index: int in _enemies:
		var enemy: Dictionary = _enemies[actor_index]
		var dead := bool(dead_by_actor.get(actor_index, false))
		var visible := false
		if not dead:
			var override := str(enemy.get("runtime_override", "none"))
			var always_hidden := override == "hidden_orphan" or override == "dead_hidden"
			if not always_hidden:
				var mode := int(enemy.get("mode", 0))
				if mode == 2 and not mode2_rehide_on_leave and _mode2_latched.has(actor_index):
					visible = true
				elif mode == 3 and _mode3_latched.has(actor_index):
					visible = true
				elif _enemy_should_show(enemy, hero_point, hp_by_actor, dead_by_actor):
					visible = true
					if mode == 3:
						_mode3_latched[actor_index] = true
					elif mode == 2 and not mode2_rehide_on_leave:
						_mode2_latched[actor_index] = true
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
		if cf_relay_chain and _has_chain_data:
			var next_id := int(_next_cf.get(cf_id, -1))
			if next_id >= 0 and _cfs.has(next_id) and not _closed.has(next_id):
				_armed[next_id] = true
				_relay_armed[next_id] = true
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
	var latched3: Array[int] = []
	var latched2: Array[int] = []
	for actor_index: int in _enemies:
		if _mode3_latched.has(actor_index):
			latched3.append(actor_index)
		if _mode2_latched.has(actor_index):
			latched2.append(actor_index)
	return {
		"version": SNAPSHOT_VERSION,
		"triggered": triggered,
		"closed": closed,
		"mode3_latched": latched3,
		"mode2_latched": latched2,
		"entry_armed": _entry_armed,
	}


func restore_state(saved: Variant) -> bool:
	if not saved is Dictionary:
		return false
	if saved.is_empty():
		_reset_runtime_state()
		return true
	if not _is_whole_number(saved.get("version", null)):
		return false
	var version := int(saved.get("version", 0))
	if version != SNAPSHOT_VERSION and version != LEGACY_V4_SNAPSHOT_VERSION and version != LEGACY_V3_SNAPSHOT_VERSION and version != LEGACY_V2_SNAPSHOT_VERSION and version != LEGACY_SNAPSHOT_VERSION:
		return false
	for key in ["triggered", "closed", "mode3_latched", "mode2_latched", "spawned"]:
		if saved.has(key) and not saved[key] is Array:
			return false
	if saved.has("entry_armed") and not saved["entry_armed"] is bool:
		return false
	_reset_runtime_state()
	# v5 carries entry_armed; v1-v4 legacy saves were made before the entry grace existed and
	# stay armed (never re-suspend a room that is already in progress).
	_entry_armed = bool(saved.get("entry_armed", true)) if version == SNAPSHOT_VERSION else true
	for raw in saved.get("triggered", []):
		if not _is_whole_number(raw):
			continue
		var cf_id := int(raw)
		if _cfs.has(cf_id):
			_triggered[cf_id] = true
	for raw in saved.get("closed", []):
		if not _is_whole_number(raw):
			continue
		var cf_id := int(raw)
		if _cfs.has(cf_id):
			_closed[cf_id] = true
			_triggered[cf_id] = true
	for cf_id in _closed:
		for target: int in _cfs[cf_id]["slots"]:
			_released[target] = true
	# Round 14: snapshot stays v5 (no new persisted field); derive armed + relay state.
	_chain_rebuild_armed()
	if version == SNAPSHOT_VERSION or version == LEGACY_V4_SNAPSHOT_VERSION:
		for raw in saved.get("mode3_latched", []):
			if _is_whole_number(raw) and _is_latchable_mode3(int(raw)):
				_mode3_latched[int(raw)] = true
		if not mode2_rehide_on_leave:
			for raw in saved.get("mode2_latched", []):
				if _is_whole_number(raw) and _is_latchable_mode2(int(raw)):
					_mode2_latched[int(raw)] = true
	elif version == LEGACY_V3_SNAPSHOT_VERSION:
		# Legacy v3 had only mode3_latched; mode2 re-evaluates on the first tick after restore.
		for raw in saved.get("mode3_latched", []):
			if _is_whole_number(raw) and _is_latchable_mode3(int(raw)):
				_mode3_latched[int(raw)] = true
	elif version == LEGACY_V2_SNAPSHOT_VERSION:
		# Legacy v2 stored every shown enemy in "spawned" (global latch). Migrate mode 3
		# to mode3_latched and mode 2 to mode2_latched; mode 1 is rebuilt from triggered
		# and mode 5 is always re-evaluated.
		for raw in saved.get("spawned", []):
			if not _is_whole_number(raw):
				continue
			var actor_index := int(raw)
			if _is_latchable_mode3(actor_index):
				_mode3_latched[actor_index] = true
			elif not mode2_rehide_on_leave and _is_latchable_mode2(actor_index):
				_mode2_latched[actor_index] = true
	return true


func _is_latchable_mode3(actor_index: int) -> bool:
	if not _enemies.has(actor_index):
		return false
	var enemy: Dictionary = _enemies[actor_index]
	if int(enemy.get("mode", 0)) != 3:
		return false
	var override := str(enemy.get("runtime_override", "none"))
	return override != "hidden_orphan" and override != "dead_hidden"


func _is_latchable_mode2(actor_index: int) -> bool:
	if not _enemies.has(actor_index):
		return false
	var enemy: Dictionary = _enemies[actor_index]
	if int(enemy.get("mode", 0)) != 2:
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
	if version != SNAPSHOT_VERSION and version != LEGACY_V4_SNAPSHOT_VERSION and version != LEGACY_V3_SNAPSHOT_VERSION and version != LEGACY_V2_SNAPSHOT_VERSION and version != LEGACY_SNAPSHOT_VERSION:
		return "出怪门控版本无效。"
	var allowed: Dictionary = { "version": true, "triggered": true, "closed": true }
	if version == LEGACY_V2_SNAPSHOT_VERSION:
		allowed["spawned"] = true
	elif version == LEGACY_V3_SNAPSHOT_VERSION:
		allowed["mode3_latched"] = true
	elif version == LEGACY_V4_SNAPSHOT_VERSION:
		allowed["mode3_latched"] = true
		allowed["mode2_latched"] = true
	elif version == SNAPSHOT_VERSION:
		allowed["mode3_latched"] = true
		allowed["mode2_latched"] = true
		allowed["entry_armed"] = true
	for key in saved:
		if not allowed.has(key):
			return "出怪门控检查点字段无效。"
	if saved.has("entry_armed") and not saved["entry_armed"] is bool:
		return "出怪门控起步门状态无效。"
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
	elif version == LEGACY_V3_SNAPSHOT_VERSION:
		var v3_mode3_error := _validate_latch_array(saved, "mode3_latched", 3, enemy_ids, runtime_scene)
		if not v3_mode3_error.is_empty():
			return v3_mode3_error
	elif version == SNAPSHOT_VERSION or version == LEGACY_V4_SNAPSHOT_VERSION:
		var v4_mode3_error := _validate_latch_array(saved, "mode3_latched", 3, enemy_ids, runtime_scene)
		if not v4_mode3_error.is_empty():
			return v4_mode3_error
		var v4_mode2_error := _validate_latch_array(saved, "mode2_latched", 2, enemy_ids, runtime_scene)
		if not v4_mode2_error.is_empty():
			return v4_mode2_error
	return ""


static func _validate_latch_array(saved: Dictionary, key: String, mode: int, enemy_ids: Dictionary, runtime_scene: Dictionary) -> String:
	var raw_array: Variant = saved.get(key, null)
	if not raw_array is Array:
		return "出怪门控锁存状态无效。"
	var seen: Dictionary = {}
	for raw in raw_array:
		if not _is_whole_number(raw):
			return "出怪门控锁存状态无效。"
		var actor_index := int(raw)
		if not enemy_ids.has(actor_index) or seen.has(actor_index):
			return "出怪门控锁存状态无效。"
		if not _is_latchable_in_scene(runtime_scene, actor_index, mode):
			return "出怪门控锁存状态无效。"
		seen[actor_index] = true
	return ""


static func _is_latchable_in_scene(runtime_scene: Dictionary, actor_index: int, mode: int) -> bool:
	for enemy in runtime_scene.get("enemies", []):
		if int(enemy.get("actor_index", -1)) != actor_index:
			continue
		if int(enemy.get("mode", 0)) != mode:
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