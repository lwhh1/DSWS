extends RefCounted
## v7 BossRush 两阶段并集掉落池测试参考实现（独立于生产 helper，用于精确集合比对）。
## 当前阶段：cur_tier=tier_of_level(L)、cur_band=set_band_of_level(L)、cur_cycle=target_cycle_of_level(L)；
## 下一阶段：probe=L+10 的 target tier/band/cycle。
## 返回 1=本阶段、2=下一阶段、0=不在并集。两阶段只取 q4..q7；高周期只取对应 cycle 生成行。

static func cur_tier_of(level: int) -> int:
	return ceili(float(level) / 10.0) * 10

static func cur_band_of(level: int) -> int:
	return ((int(level) - 1) % 60) / 10

static func cur_cycle_of(level: int) -> int:
	return int(floor(float(int(level) - 1) / 60.0))

static func row_in_current(library: LegacyLibrary, row: Dictionary, level: int) -> bool:
	var v: Array = row.values
	if not int(v[2]) in [4, 5, 6, 7]:
		return false
	var tier := cur_tier_of(level)
	if tier > 60:
		if not row.has("level_rule_source"):
			return false
		if int(row.get("level_rule_cycle", -1)) != cur_cycle_of(level):
			return false
	var lv := int(v[5])
	if lv < level or lv <= tier - 10 or lv > tier:
		return false
	var is_set := int(v[30][0]) == 13 and int(v[30][1]) >= 0
	if is_set:
		return LootPoolRules.row_set_band(library, row) == cur_band_of(level)
	return true

static func row_in_next(library: LegacyLibrary, row: Dictionary, level: int) -> bool:
	var v: Array = row.values
	if not int(v[2]) in [4, 5, 6, 7]:
		return false
	var target := LootPoolRules.monster_drop_target(level)
	var tier := int(target.tier)
	if tier > 60:
		if not row.has("level_rule_source"):
			return false
		if int(row.get("level_rule_cycle", -1)) != int(target.cycle):
			return false
	var lv := int(v[5])
	if not (lv > tier - 10 and lv <= tier):
		return false
	var is_set := int(v[30][0]) == 13 and int(v[30][1]) >= 0
	if is_set:
		return LootPoolRules.row_set_band(library, row) == int(target.band)
	return true

static func row_stage(library: LegacyLibrary, row: Dictionary, level: int) -> int:
	if row_in_current(library, row, level):
		return 1
	if row_in_next(library, row, level):
		return 2
	return 0

static func expected_equipment_ids(library: LegacyLibrary, level: int) -> Array:
	var ids: Array = []
	var seen: Dictionary = {}
	for row in library.tables[2].rows:
		var stage := row_stage(library, row, level)
		if stage == 0:
			continue
		var id := int(row.id)
		if seen.has(id):
			continue
		seen[id] = true
		ids.append(id)
	return ids
