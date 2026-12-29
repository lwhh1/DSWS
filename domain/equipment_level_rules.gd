class_name EquipmentLevelRules
extends RefCounted
## 高等级装备动态生成 / 数值延续 / 套装循环规则。
##
## 基线：LegacyLibrary.load_tables() 完成全部既有静态表 + 运行时粉/红装/新增套装追加后的 table2。
## 循环口径：基础等级 L0 ∈ [1,60] 的装备行作为模板；目标等级 L1 = L0 + 60*cycle（cycle >= 1）。
## 61-70 对应基础 1-10 档，71-80 对应 11-20 档，……，121-130 回到基础 1-10 档(+120)，依此类推。
## 不新增套装 set_id，不改表5套装效果；既有行的 id / 内容保持不变。
##
## 数值延续：同 (品质,职业,槽位,属性列) 在基线表上测量每 5 级步长斜率（相邻段中位、规整取整）；
## 套装件统一用 q4 金色非套装同职业/槽位的斜率。按目标等级相对基础等级的 5 级步数线性外推，
## 保留整数与符号/0 值。粉/红相对绿/金保持既有 boost(×1.15) 关系。

const TABLE := 2
const STAT_COL_START := 12
const STAT_COL_END := 30
const CYCLE_LEVEL := 60
const MAX_BASE_LEVEL := 60
const BASELINE_META := "equipment_level_rules_state"
const STEPS_PER_CYCLE := CYCLE_LEVEL / 5
const STEPS_PER_SECOND := 40
## 属性数值类套装效果（表5 types 1-9）：每周期按 1-60 基线档位实测斜率线性外推。
const ATTR_TYPES := [ 1 , 2 , 3 , 4 , 5 , 6 , 7 , 8 , 9 ]
## 持续型对敌减益/控制（表5 types 21-28、39）：只延长 v[6] 持续时间（tick，40/秒），不改概率/强度/间隔。
const DURATION_TYPES := [ 21 , 22 , 23 , 24 , 25 , 26 , 27 , 28 , 39 ]
## 每 60 级周期持续时间 +1 秒。
const DURATION_STEP_PER_CYCLE := STEPS_PER_SECOND

## 粉/红相对上一级品质的放大系数，与 EquipmentExpansionRules.boost 保持一致。
static func boost(value: int) -> int:
	return (value * 115 + 50) / 100 if value > 0 else value

static func ensure_for_level(library: LegacyLibrary, level: int) -> void:
	if library == null: return
	var state := _state(library)
	var level_value := int(level)
	if level_value <= MAX_BASE_LEVEL: return
	var cycle := int(floor((level_value - 1) / float(CYCLE_LEVEL)))
	_ensure_cycles(library, cycle)

static func ensure_for_state(library: LegacyLibrary, state: Dictionary) -> void:
	if library == null: return
	var level := int(state.get("level", 0))
	ensure_for_level(library, level + 10)
	var baseline := _baseline_size(library)
	var max_cycle := 0
	for item_id in _collect_item_ids(state):
		if item_id < 0: continue
		if item_id < baseline: continue
		var generated := state_generated(library)
		if generated.has(item_id):
			max_cycle = maxi(max_cycle, int(generated[item_id].get("cycle", 1)))
			continue
		# 动态行按生成块顺序反推 cycle：每块模板数相同，cycle = floor((id - baseline) / T) + 1。
		var template_count := _templates(library).size()
		var inferred := 1 if template_count <= 0 else int(floor(float(item_id - baseline) / float(template_count))) + 1
		max_cycle = maxi(max_cycle, inferred)
	if max_cycle > 0:
		_ensure_cycles(library, max_cycle)

## 掉落线程口径：等级所属的循环周期（cycle = floor((level-1)/60)）；1..60 → 0，61..120 → 1，依此类推。
static func cycle_for_level(level: int) -> int:
	return int(floor((maxi(1, level) - 1) / float(CYCLE_LEVEL)))

## 高周期套装效果入口：确保指定周期的装备行与效果行已生成（只读补生，幂等）。
static func ensure_for_cycle(library: LegacyLibrary, cycle: int) -> void:
	if library == null or cycle <= 0: return
	_ensure_cycles(library, cycle)

## 测试/排查辅助：返回指定套装/件数在指定周期下生效的表5效果 id 列表；cycle<=0 返回空（调用方回退基线表）。
static func suit_effect_ids_for_cycle(library: LegacyLibrary, set_id: int, pieces: int, cycle: int) -> Array[int]:
	var result: Array[int] = [ ]
	if library == null or cycle <= 0 or pieces < 2 or pieces > 4: return result
	_ensure_cycles(library, cycle)
	var states: Dictionary = _state(library).get("effect_cycle_map", {})
	var key := _cycle_key(cycle, set_id, pieces)
	if not states.has(key): return result
	for effect_id in states[key]:
		result.append(int(effect_id))
	return result

## 测试/排查辅助：返回动态生成的表5效果行信息（source/cycle/kind/type）。
static func effect_generated_info(library: LegacyLibrary, effect_id: int) -> Dictionary:
	var info: Dictionary = _state(library).get("generated_effects", {})
	return info.get(effect_id, { })

## 装备行所属周期：只认动态生成标记，1-60 静态行（含静态 65 级行）恒为 0。
static func row_cycle(library: LegacyLibrary, row_id: int) -> int:
	var row := _row(library, row_id)
	if row.is_empty(): return 0
	return int(row.get("level_rule_cycle", 0))

## 测试/排查辅助：返回表5属性数值外推斜率（type -> 每 5 级步长增量）。
static func effect_slopes(library: LegacyLibrary) -> Dictionary:
	return _effect_slopes(library)

## 掉落线程口径：等级所属的 10 级基础档位（0..5 循环）；1-10→0，…，51-60→5，61-70→0。
static func band_for_level(level: int) -> int:
	return int((maxi(1, level) - 1) / 10) % 6

## 掉落线程口径：两件装备等级是否落在同一循环档位（同 base band、任意周期）。
static func same_band(level_a: int, level_b: int) -> bool:
	return band_for_level(level_a) == band_for_level(level_b)

## 测试/排查辅助：返回基线（未动态生成）行数。
static func baseline_size(library: LegacyLibrary) -> int:
	return _baseline_size(library)

## 测试/排查辅助：返回所有已动态生成行的 id 数组（按追加顺序）。
static func generated_ids(library: LegacyLibrary) -> Array:
	return state_generated(library).keys()

## 测试/排查辅助：返回某动态行的模板来源 id 与 cycle。
static func generated_info(library: LegacyLibrary, generated_id: int) -> Dictionary:
	return state_generated(library).get(generated_id, {})

## 只读 helper：按模板 source_id 与周期查找当前动态行 id；找不到返回 -1。
static func generated_id_for(library: LegacyLibrary, source_id: int, cycle: int) -> int:
	var key := "%d:%d" % [int(source_id), int(cycle)]
	var lookup: Dictionary = _generated_lookup(library)
	if lookup.has(key): return int(lookup[key])
	# 兼容测试/旧状态直接写入 state_generated 的情况：首次未命中时重建一次索引。
	var generated: Dictionary = state_generated(library)
	for gid in generated:
		var info: Dictionary = generated[gid]
		var k := "%d:%d" % [int(info.get("source", -1)), int(info.get("cycle", -1))]
		if not lookup.has(k): lookup[k] = int(gid)
	return int(lookup.get(key, -1))

static func _ensure_cycles(library: LegacyLibrary, max_cycle: int) -> void:
	if max_cycle <= 0: return
	var state := _state(library)
	var done := int(state.get("cycle_done", 0))
	var templates := _templates(library)
	var gold_slope := _gold_slope(library)
	var own_slope := _own_slope(library)
	var generated_by_source: Dictionary = state.get("generated_by_source", {})
	for cycle in range(done + 1, max_cycle + 1):
		var cycle_map: Dictionary = generated_by_source.get(cycle, {})
		for source_id in templates:
			var source_row := _row(library, source_id)
			if source_row.is_empty(): continue
			if cycle_map.has(source_id): continue
			if _identity_exists(library, source_row, int(source_row.values[5]) + CYCLE_LEVEL * cycle): continue
			var new_row := _build_generated(library, source_row, cycle, gold_slope, own_slope, cycle_map)
			if new_row.is_empty(): continue
			var new_id: int = library.tables[TABLE].rows.size()
			new_row.id = new_id
			library.tables[TABLE].rows.append(new_row)
			cycle_map[source_id] = new_id
			state_generated(library)[new_id] = { "source" : int(source_id), "cycle" : cycle }
			_generated_lookup(library)["%d:%d" % [int(source_id), cycle]] = new_id
		generated_by_source[cycle] = cycle_map
		state["generated_by_source"] = generated_by_source
		state["cycle_done"] = cycle
	state["cycle_done"] = maxi(done, max_cycle)
	_ensure_cycle_effects(library, max_cycle)

static func _build_generated(library: LegacyLibrary, source_row: Dictionary, cycle: int,
		gold_slope: Dictionary, own_slope: Dictionary, cycle_map: Dictionary) -> Dictionary:
	# 只深拷贝会被修改的 values 标量与 3 个嵌套小数组（7/30/33）；links 内容只读，仅复制外层避免整行递归深拷贝开销。
	var copy: Dictionary = source_row.duplicate(false)
	var src_values: Array = source_row.values
	var values: Array = src_values.duplicate(false)
	for nested_idx in [ 7 , 30 , 33 ]:
		if int(nested_idx) < values.size() and values[nested_idx] is Array:
			values[nested_idx] = values[nested_idx].duplicate(false)
	copy.values = values
	if source_row.get("links") is Array:
		copy.links = source_row.links.duplicate(false)
	var quality: int = int(values[2])
	var role: int = int(values[8])
	var slot: int = int(values[11])
	var set_id: int = int(values[30][1])
	var target_level: int = int(values[5]) + CYCLE_LEVEL * cycle
	values[5] = target_level
	var steps: int = cycle * (CYCLE_LEVEL / 5)
	var base_values: Array = source_row.values
	var slopes: Array = _row_slope_vector(library, source_row, own_slope, gold_slope)
	for col in range(STAT_COL_START, STAT_COL_END):
		var base: int = int(base_values[col])
		if base == 0:
			values[col] = 0
			continue
		values[col] = maxi(0, base + int(slopes[col - STAT_COL_START]) * steps)
	# 粉/红相对上一级品质保持 boost(×1.15)，并把来源指针指向同周期的高等级对应件。
	if quality == 6:
		var green_id: int = int(source_row.get("green_source", -1))
		if green_id >= 0 and cycle_map.has(green_id):
			copy.green_source = int(cycle_map[green_id])
		var green_row: Dictionary = _row(library, green_id)
		if not green_row.is_empty():
			var green_slopes: Array = _row_slope_vector(library, green_row, own_slope, gold_slope)
			for col in range(STAT_COL_START, STAT_COL_END):
				var high: int = _extrapolate_with_slopes(green_row, col, cycle, green_slopes)
				values[col] = boost(high)
	elif quality == 7:
		var pink_id: int = int(source_row.get("pink_source", -1))
		var green_id: int = int(source_row.get("green_source", -1))
		var gold_id: int = int(source_row.get("gold_source", -1))
		if pink_id >= 0 or green_id >= 0:
			# 套装红：沿 红←粉←绿 链路，先外推绿装，再逐级 boost 到粉、红。
			if green_id < 0:
				var pink_row: Dictionary = _row(library, pink_id)
				green_id = int(pink_row.get("green_source", -1))
			var green_row: Dictionary = _row(library, green_id)
			if pink_id >= 0 and cycle_map.has(pink_id):
				copy.pink_source = int(cycle_map[pink_id])
			if green_id >= 0 and cycle_map.has(green_id):
				copy.green_source = int(cycle_map[green_id])
			if not green_row.is_empty():
				var green_slopes: Array = _row_slope_vector(library, green_row, own_slope, gold_slope)
				for col in range(STAT_COL_START, STAT_COL_END):
					var green_high: int = _extrapolate_with_slopes(green_row, col, cycle, green_slopes)
					var pink_high: int = boost(green_high)
					values[col] = boost(pink_high)
		else:
			# 非套装红色副本：来源金色件挂在 gold_source 上，红 = boost(外推金装)。
			var gold_row: Dictionary = _row(library, gold_id)
			if not gold_row.is_empty():
				var gold_slopes: Array = _row_slope_vector(library, gold_row, own_slope, gold_slope)
				for col in range(STAT_COL_START, STAT_COL_END):
					var gold_high: int = _extrapolate_with_slopes(gold_row, col, cycle, gold_slopes)
					values[col] = boost(gold_high)
	# 逐属性保证 min<=max：外推/boost 逐列单调，极端斜率差异下防上下限反转。
	for stat_index in range(9):
		var lo := STAT_COL_START + stat_index * 2
		var hi := lo + 1
		if int(values[lo]) > int(values[hi]):
			var swap := int(values[lo])
			values[lo] = int(values[hi])
			values[hi] = swap
	copy["level_rule_source"] = int(source_row.id)
	copy["level_rule_cycle"] = cycle
	return copy

## 每个模板源行的 18 列每周期步长斜率向量（与周期无关，一次计算缓存复用）。
## 键为源行 id；同一源行被 q6/q7 链引用时也直接复用。
static func _row_slope_vector(library: LegacyLibrary, source_row: Dictionary, own_slope: Dictionary, gold_slope: Dictionary) -> Array:
	var state := _state(library)
	var cache: Dictionary = state.get("source_slope_vectors", {})
	var sid := int(source_row.id)
	if cache.has(sid): return cache[sid]
	var quality := int(source_row.values[2])
	var role := int(source_row.values[8])
	var slot := int(source_row.values[11])
	var set_id := int(source_row.values[30][1])
	var vectors: Array = []
	for col in range(STAT_COL_START, STAT_COL_END):
		var slope: int = 0
		var own_key := [quality, role, slot, col]
		if set_id < 0 and own_slope.has(own_key):
			slope = int(own_slope[own_key])
		else:
			var gold_s := int(gold_slope.get([role, slot, col], 0))
			# 新 1-60 表按每 5 级 ×1.08 重建；q5+ 无自身样本时按品质系数缩放金装斜率。
			slope = roundi(float(gold_s) * pow(1.15, float(quality - 4))) if quality >= 5 else gold_s
		vectors.append(slope)
	cache[sid] = vectors
	state["source_slope_vectors"] = cache
	return vectors

static func _extrapolate_with_slopes(source_row: Dictionary, col: int, cycle: int, slopes: Array) -> int:
	var base := int(source_row.values[col])
	if base == 0: return 0
	var steps: int = cycle * (CYCLE_LEVEL / 5)
	return maxi(0, base + int(slopes[col - STAT_COL_START]) * steps)

static func _identity_key(level: int, quality: int, role: int, slot: int, set_id: int) -> String:
	return "%d:%d:%d:%d:%d" % [level, quality, role, slot, set_id]

## 基线身份哈希索引（level, quality, role, slot, set_id）一次构建 O(baseline)，之后 O(1) 查重。
## 基线表只包含静态行（含静态 65 行），动态生成只追加在 baseline 之后，因此索引稳定不变。
static func _baseline_identity_index(library: LegacyLibrary) -> Dictionary:
	var state := _state(library)
	if state.has("baseline_identity_index"): return state["baseline_identity_index"]
	var index: Dictionary = {}
	var baseline := _baseline_size(library)
	for row_index in range(baseline):
		var v: Array = library.tables[TABLE].rows[row_index].values
		index[_identity_key(int(v[5]), int(v[2]), int(v[8]), int(v[11]), int(v[30][1]))] = true
	state["baseline_identity_index"] = index
	return index

static func _generated_lookup(library: LegacyLibrary) -> Dictionary:
	var state := _state(library)
	if not state.has("generated_lookup"): state["generated_lookup"] = {}
	return state["generated_lookup"]

static func _identity_exists(library: LegacyLibrary, source_row: Dictionary, target_level: int) -> bool:
	var quality := int(source_row.values[2])
	var role := int(source_row.values[8])
	var slot := int(source_row.values[11])
	var set_link: Array = source_row.values[30]
	return _baseline_identity_index(library).has(_identity_key(target_level, quality, role, slot, int(set_link[1])))

static func _templates(library: LegacyLibrary) -> Array:
	var state := _state(library)
	if state.has("templates"): return state["templates"]
	var result: Array = []
	var baseline := _baseline_size(library)
	for row_index in range(baseline):
		var row: Dictionary = library.tables[TABLE].rows[row_index]
		var level: int = int(row.values[5])
		if level < 1 or level > MAX_BASE_LEVEL: continue
		result.append(int(row.id))
	result.sort()
	state["templates"] = result
	return result

static func _gold_slope(library: LegacyLibrary) -> Dictionary:
	var state := _state(library)
	if state.has("gold_slope"): return state["gold_slope"]
	state["gold_slope"] = _build_slope_table(library, 4, true)
	return state["gold_slope"]

static func _own_slope(library: LegacyLibrary) -> Dictionary:
	var state := _state(library)
	if state.has("own_slope"): return state["own_slope"]
	var table := {}
	for quality in range(0, 9):
		var part := _build_slope_table(library, quality, false)
		for key in part:
			table[[quality, key[0], key[1], key[2]]] = part[key]
	state["own_slope"] = table
	return table

## 测量指定品质件每 5 级步长斜率；use_gold_key=true 时键为 (role,slot,col)，否则 (quality,role,slot,col)。
## gold 表（use_gold_key=true）纳入全部 q4 行（含已挂 set 链接的原 q4 非套/金套件）；
## own_slope（use_gold_key=false）保持原语义：只测无套装链接行。
## 同一 (role,slot,level) 存在多行时取该层样本中位数，避免被随机覆盖。
static func _build_slope_table(library: LegacyLibrary, quality: int, use_gold_key: bool) -> Dictionary:
	var groups: Dictionary = {}
	var baseline := _baseline_size(library)
	for row_index in range(baseline):
		var row: Dictionary = library.tables[TABLE].rows[row_index]
		var v: Array = row.values
		if int(v[2]) != quality: continue
		if not use_gold_key and int(v[30][1]) >= 0: continue
		var role := int(v[8])
		var slot := int(v[11])
		var level := int(v[5])
		for col in range(STAT_COL_START, STAT_COL_END):
			var key := [role, slot, col] if use_gold_key else [quality, role, slot, col]
			if not groups.has(key): groups[key] = {}
			if not groups[key].has(level): groups[key][level] = []
			groups[key][level].append(int(v[col]))
	var result: Dictionary = {}
	for key in groups:
		var levels: Array = groups[key].keys()
		levels.sort()
		if levels.size() < 2: continue
		var level_value: Dictionary = {}
		for level in levels:
			var samples: Array = groups[key][level].duplicate()
			samples.sort()
			level_value[level] = int(samples[samples.size() / 2])
		var deltas: Array = []
		for i in range(levels.size() - 1):
			var level_a := int(levels[i])
			var level_b := int(levels[i + 1])
			if level_b <= level_a: continue
			var step := (level_b - level_a) / 5.0
			deltas.append((level_value[level_b] - level_value[level_a]) / step)
		if deltas.is_empty(): continue
		deltas.sort()
		var median: float = deltas[deltas.size() / 2]
		result[key] = roundi(median)
	return result

static func _collect_item_ids(state: Dictionary) -> Array:
	var ids: Array = []
	for field in [ "equipment" , "storage_equipment" , "pouch_equipment" , "waiting_equipment" ]:
		for item in state.get(field, []):
			if item is Dictionary and item.has("id"):
				ids.append(int(item.id))
	var reserve: Dictionary = state.get("menu_script", {})
	if reserve is Dictionary:
		var reserve_items: Dictionary = reserve.get("reserve", {})
		if reserve_items is Dictionary:
			for item in reserve_items.get("equipment", []):
				if item is Dictionary and item.has("id"):
					ids.append(int(item.id))
	return ids

static func _row(library: LegacyLibrary, row_id: int) -> Dictionary:
	if row_id < 0 or row_id >= library.tables[TABLE].rows.size(): return {}
	return library.tables[TABLE].rows[row_id]

static func _baseline_size(library: LegacyLibrary) -> int:
	var state := _state(library)
	if state.has("baseline"): return state["baseline"]
	state["baseline"] = library.tables[TABLE].rows.size()
	return state["baseline"]

static func state_generated(library: LegacyLibrary) -> Dictionary:
	var state := _state(library)
	if not state.has("generated"): state["generated"] = {}
	return state["generated"]

static func _state(library: LegacyLibrary) -> Dictionary:
	if not library.has_meta(BASELINE_META):
		library.set_meta(BASELINE_META, {})
	return library.get_meta(BASELINE_META)

static func _cycle_key(cycle: int, set_id: int, pieces: int) -> String:
	return "%d:%d:%d" % [cycle, set_id, pieces]

static func _effect_baseline_size(library: LegacyLibrary) -> int:
	var state := _state(library)
	if state.has("effect_baseline"): return int(state["effect_baseline"])
	state["effect_baseline"] = library.tables[5].rows.size()
	return int(state["effect_baseline"])

## 每个周期按基线表13套装 2/3/4 档组生成“周期效果 id 表”；
## 属性类复制新表5行并外推 v[5]（v[14] 战力同比放大），持续类复制新行并延长 v[6]，其余直接复用原 id。
static func _ensure_cycle_effects(library: LegacyLibrary, max_cycle: int) -> void:
	var state := _state(library)
	var done := int(state.get("effect_cycle_done", 0))
	if max_cycle <= done: return
	var baseline := _effect_baseline_size(library)
	var slopes := _effect_slopes(library)
	var maps: Dictionary = state.get("effect_cycle_map", {})
	var cache: Dictionary = state.get("effect_copy_cache", {})
	var info: Dictionary = state.get("generated_effects", {})
	var sets: Array = library.tables[13].rows
	for cycle in range(done + 1, max_cycle + 1):
		for set_index in range(sets.size()):
			var set_row: Dictionary = sets[set_index]
			var set_id := int(set_row.id)
			var quality_kind := _set_quality_kind(library, set_row)
			for pieces in range(2, 5):
				var key := _cycle_key(cycle, set_id, pieces)
				if maps.has(key): continue
				var base_ids := _baseline_effect_ids(library, set_row, pieces)
				if base_ids.is_empty(): continue
				var cycle_ids: Array = []
				for source_id in base_ids:
					cycle_ids.append(_cycle_effect_id(library, int(source_id), cycle, slopes, cache, info, baseline, quality_kind))
				maps[key] = cycle_ids
		state["effect_cycle_map"] = maps
		state["effect_copy_cache"] = cache
		state["generated_effects"] = info
		state["effect_cycle_done"] = cycle

static func _baseline_effect_ids(library: LegacyLibrary, set_row: Dictionary, pieces: int) -> Array:
	var result: Array = []
	if pieces < 2 or pieces > 4: return result
	var link: Array = set_row.values[pieces - 1]
	if int(link[0]) != 21 or int(link[1]) < 0: return result
	var group_id := int(link[1])
	if group_id < 0 or group_id >= library.tables[21].rows.size(): return result
	for group_link in library.tables[21].rows[group_id].links:
		if int(group_link[0]) == 5 and int(group_link[1]) >= 0:
			result.append(int(group_link[1]))
	return result

static func _set_quality_kind(library: LegacyLibrary, set_row: Dictionary) -> int:
	for member in set_row.values.slice(4):
		if int(member[0]) != 2: continue
		var member_row: Dictionary = library.row(2, int(member[1]))
		if member_row.is_empty(): continue
		var quality := int(member_row.values[2])
		return quality if quality == 6 or quality == 7 else 5
	return 5

static func _quality_factor(quality_kind: int) -> float:
	if quality_kind == 6: return 1.15
	if quality_kind == 7: return 1.15 * 1.15
	return 1.0

static func _cycle_effect_id(library: LegacyLibrary, source_id: int, cycle: int, slopes: Dictionary,
		cache: Dictionary, info: Dictionary, baseline: int, quality_kind: int) -> int:
	if source_id < 0 or source_id >= baseline: return source_id
	var cache_key := "%d:%d:%d" % [cycle, source_id, quality_kind]
	if cache.has(cache_key): return int(cache[cache_key])
	var source_row: Dictionary = library.tables[5].rows[source_id]
	var ev: Array = source_row.values
	var effect_type := int(ev[4])
	var new_id := source_id
	if effect_type in ATTR_TYPES and int(ev[5]) > 0:
		var base_value := int(ev[5])
		var slope := maxi(1, roundi(float(int(slopes.get(effect_type, 1))) * _quality_factor(quality_kind)))
		var new_value := base_value + slope * cycle * STEPS_PER_CYCLE
		new_id = _append_effect_copy(library, source_row, cycle, "attribute")
		var attr_row: Dictionary = library.tables[5].rows[new_id]
		attr_row.values[5] = new_value
		attr_row.values[1] = EquipmentExpansionRules.replace_number(str(ev[1]), base_value, new_value)
		if int(ev[14]) > 0:
			attr_row.values[14] = maxi(int(ev[14]) + 1, roundi(float(ev[14]) * float(new_value) / float(base_value)))
		info[new_id] = { "source" : source_id, "cycle" : cycle, "kind" : "attribute", "type" : effect_type }
	elif effect_type in DURATION_TYPES and int(ev[6]) > 0:
		var base_duration := int(ev[6])
		var new_duration := base_duration + DURATION_STEP_PER_CYCLE * cycle
		var cap := int(CombatControlRules.MAX_DURATION.get(effect_type, new_duration))
		new_duration = mini(new_duration, cap)
		if new_duration > base_duration:
			new_id = _append_effect_copy(library, source_row, cycle, "duration")
			var duration_row: Dictionary = library.tables[5].rows[new_id]
			duration_row.values[6] = new_duration
			duration_row.values[1] = _replace_duration_text(str(ev[1]), base_duration, new_duration)
			info[new_id] = { "source" : source_id, "cycle" : cycle, "kind" : "duration", "type" : effect_type }
	cache[cache_key] = new_id
	return new_id

static func _append_effect_copy(library: LegacyLibrary, source_row: Dictionary, cycle: int, kind: String) -> int:
	var copy: Dictionary = source_row.duplicate(false)
	var src_values: Array = source_row.values
	var values: Array = src_values.duplicate(false)
	for nested_idx in range(values.size()):
		if values[nested_idx] is Array:
			values[nested_idx] = values[nested_idx].duplicate(false)
		elif values[nested_idx] is Dictionary:
			values[nested_idx] = values[nested_idx].duplicate(false)
	copy.values = values
	if source_row.get("links") is Array:
		copy.links = source_row.links.duplicate(false)
	copy.id = library.tables[5].rows.size()
	copy["level_rule_source"] = int(source_row.id)
	copy["level_rule_cycle"] = cycle
	copy["level_rule_kind"] = kind
	library.tables[5].rows.append(copy)
	return int(copy.id)

static func _replace_duration_text(text: String, old_steps: int, new_steps: int) -> String:
	if old_steps <= 0 or new_steps <= 0 or old_steps == new_steps: return text
	if old_steps % STEPS_PER_SECOND != 0 or new_steps % STEPS_PER_SECOND != 0: return text
	var old_text := "持续%d秒" % (old_steps / STEPS_PER_SECOND)
	var new_text := "持续%d秒" % (new_steps / STEPS_PER_SECOND)
	if text.find(old_text) >= 0:
		return text.replace(old_text, new_text)
	return text

## 测量 1-60 绿色（q5）套装属性类效果在每个 10 级档位上的最大值，再取相邻档位每 5 级增量中位数，
## 与装备属性外推同样的“5 级步长线性外推”口径；无样本类型最低保底斜率 1（每周期 +12）。
static func _effect_slopes(library: LegacyLibrary) -> Dictionary:
	var state := _state(library)
	if state.has("effect_slopes"): return state["effect_slopes"]
	var band_max: Dictionary = {}
	var sets: Array = library.tables[13].rows
	for set_row in sets:
		var max_level := 0
		var quality := -1
		for member in set_row.values.slice(4):
			if int(member[0]) != 2: continue
			var item: Dictionary = library.row(2, int(member[1]))
			if item.is_empty(): continue
			max_level = maxi(max_level, int(item.values[5]))
			quality = int(item.values[2])
		if quality != 5 or max_level <= 0 or max_level > MAX_BASE_LEVEL: continue
		var band := int((max_level - 1) / 10)
		for slot in range(1, 4):
			var link: Array = set_row.values[slot]
			if int(link[0]) != 21 or int(link[1]) < 0: continue
			var group: Dictionary = library.tables[21].rows[int(link[1])]
			for group_link in group.links:
				if int(group_link[0]) != 5: continue
				var ev: Array = library.tables[5].rows[int(group_link[1])].values
				var effect_type := int(ev[4])
				if effect_type not in ATTR_TYPES: continue
				var value := int(ev[5])
				if value <= 0: continue
				var type_bands: Dictionary = band_max.get(effect_type, {})
				type_bands[band] = maxi(int(type_bands.get(band, 0)), value)
				band_max[effect_type] = type_bands
	var slopes: Dictionary = {}
	for effect_type in band_max:
		var bands: Array = band_max[effect_type].keys()
		bands.sort()
		var deltas: Array = []
		for index in range(bands.size() - 1):
			var band_a := int(bands[index])
			var band_b := int(bands[index + 1])
			var value_a := int(band_max[effect_type][band_a])
			var value_b := int(band_max[effect_type][band_b])
			# 相邻 10 级档位相差 2 个 5 级步长。
			deltas.append((value_b - value_a) / float((band_b - band_a) * 2))
		var slope := 1
		if not deltas.is_empty():
			deltas.sort()
			slope = roundi(float(deltas[int(deltas.size() / 2)]))
		slopes[effect_type] = maxi(1, slope)
	state["effect_slopes"] = slopes
	return slopes
