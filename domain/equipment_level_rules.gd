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
		generated_by_source[cycle] = cycle_map
		state["generated_by_source"] = generated_by_source
		state["cycle_done"] = cycle
	state["cycle_done"] = maxi(done, max_cycle)

static func _build_generated(library: LegacyLibrary, source_row: Dictionary, cycle: int,
		gold_slope: Dictionary, own_slope: Dictionary, cycle_map: Dictionary) -> Dictionary:
	var copy: Dictionary = source_row.duplicate(true)
	var values: Array = copy.values
	var quality: int = int(values[2])
	var role: int = int(values[8])
	var slot: int = int(values[11])
	var set_id: int = int(values[30][1])
	var target_level: int = int(values[5]) + CYCLE_LEVEL * cycle
	values[5] = target_level
	for col in range(STAT_COL_START, STAT_COL_END):
		var base: int = int(values[col])
		if base == 0:
			values[col] = 0
			continue
		var slope: int = 0
		if set_id < 0:
			slope = int(own_slope.get([quality, role, slot, col], gold_slope.get([role, slot, col], 0)))
		else:
			slope = int(gold_slope.get([role, slot, col], 0))
		var steps: int = cycle * (CYCLE_LEVEL / 5)
		var result: int = base + slope * steps
		values[col] = maxi(0, result)
	# 粉/红相对上一级品质保持 boost(×1.15)，并把来源指针指向同周期的高等级对应件。
	if quality == 6:
		var green_id: int = int(source_row.get("green_source", -1))
		if green_id >= 0 and cycle_map.has(green_id):
			copy.green_source = int(cycle_map[green_id])
		var green_row: Dictionary = _row(library, green_id)
		if not green_row.is_empty():
			for col in range(STAT_COL_START, STAT_COL_END):
				var high: int = _extrapolate_from_source(library, green_row, col, cycle, gold_slope)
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
				for col in range(STAT_COL_START, STAT_COL_END):
					var green_high: int = _extrapolate_from_source(library, green_row, col, cycle, gold_slope)
					var pink_high: int = boost(green_high)
					values[col] = boost(pink_high)
		else:
			# 非套装红色副本：来源金色件挂在 gold_source 上，红 = boost(外推金装)。
			var gold_row: Dictionary = _row(library, gold_id)
			if not gold_row.is_empty():
				for col in range(STAT_COL_START, STAT_COL_END):
					var gold_high: int = _extrapolate_from_source(library, gold_row, col, cycle, gold_slope)
					values[col] = boost(gold_high)
	copy["level_rule_source"] = int(source_row.id)
	copy["level_rule_cycle"] = cycle
	return copy

static func _extrapolate_from_source(library: LegacyLibrary, source_row: Dictionary, col: int,
		cycle: int, gold_slope: Dictionary) -> int:
	var base := int(source_row.values[col])
	if base == 0: return 0
	var role := int(source_row.values[8])
	var slot := int(source_row.values[11])
	var slope := int(gold_slope.get([role, slot, col], 0))
	var steps := cycle * (CYCLE_LEVEL / 5)
	return maxi(0, base + slope * steps)

static func _identity_exists(library: LegacyLibrary, source_row: Dictionary, target_level: int) -> bool:
	var quality := int(source_row.values[2])
	var role := int(source_row.values[8])
	var slot := int(source_row.values[11])
	var set_link: Array = source_row.values[30]
	var baseline := _baseline_size(library)
	for row_index in range(baseline):
		var row: Dictionary = library.tables[TABLE].rows[row_index]
		var v: Array = row.values
		if int(v[5]) != target_level: continue
		if int(v[2]) != quality or int(v[8]) != role or int(v[11]) != slot: continue
		if int(v[30][1]) != int(set_link[1]): continue
		return true
	return false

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
	for quality in range(0, 5):
		var part := _build_slope_table(library, quality, false)
		for key in part:
			table[[quality, key[0], key[1], key[2]]] = part[key]
	state["own_slope"] = table
	return table

## 测量指定品质非套装件每 5 级步长斜率；use_gold_key=true 时键为 (role,slot,col)，否则 (quality,role,slot,col)。
static func _build_slope_table(library: LegacyLibrary, quality: int, use_gold_key: bool) -> Dictionary:
	var groups: Dictionary = {}
	var baseline := _baseline_size(library)
	for row_index in range(baseline):
		var row: Dictionary = library.tables[TABLE].rows[row_index]
		var v: Array = row.values
		if int(v[2]) != quality: continue
		if int(v[30][1]) >= 0: continue
		var role := int(v[8])
		var slot := int(v[11])
		for col in range(STAT_COL_START, STAT_COL_END):
			var key := [role, slot, col] if use_gold_key else [quality, role, slot, col]
			if not groups.has(key): groups[key] = {}
			groups[key][int(v[5])] = int(v[col])
	var result: Dictionary = {}
	for key in groups:
		var levels: Array = groups[key].keys()
		levels.sort()
		if levels.size() < 2: continue
		var deltas: Array = []
		for i in range(levels.size() - 1):
			var level_a := int(levels[i])
			var level_b := int(levels[i + 1])
			if level_b <= level_a: continue
			var value_a := int(groups[key][level_a])
			var value_b := int(groups[key][level_b])
			var step := (level_b - level_a) / 5.0
			deltas.append((value_b - value_a) / step)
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
