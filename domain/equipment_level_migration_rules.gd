class_name EquipmentLevelMigrationRules
extends RefCounted
const EquipmentStatSystemRules = preload ( "res://domain/equipment_stat_system_rules.gd" )
## 旧存档高等级（高周期）装备实例迁移规则。
##
## 两层处理：
## 1) 旧动态行 ID 重映射：v2（2634 基线，q5/q6 静态武器追加前）与 v3（2744 基线，神将变体武器
##    追加前）两代旧布局的旧动态物品 id，按各代模板顺序反推 source/cycle，重映射到当前表的新
##    动态行 id，并写 equip_row_layout=4（当前 ROW_LAYOUT_VERSION）。
## 2) 高周期实例数值重落点：在修正后的动态行区间内确定性 roll_base 重建 base_stats，
##    保留强化差值（旧 stats - 旧 base）；宝石 / 词条 / 精炼 / 强化品质 / 等级 / 版本号等不动。
##
## 幂等：数值层写 level_stat_version 标记，已 >= STAT_VERSION 不二次叠加；
## 布局层写 equip_row_layout 标记，已 >= ROW_LAYOUT_VERSION 不重复重映射（两层独立判断）。
## 老 1-60 / 静态 65 行（id<2634）不处理、不改值、不写标记。

const STAT_VERSION := 3
const VERSION_KEY := "level_stat_version"

## 旧 v2 基线行数与旧模板数（thread4 追加静态武器行之前）。
const V2_BASELINE := 2634
const V2_TEMPLATE_COUNT := 2530
## v2 实际生成序列：cycle1 因与静态 65 行 identity 撞号跳过 88 个模板，仅 2442 行（id 2634..5075）；
## cycle2..6 每周期 2530 行；旧布局最大 id = 2634+2442+5*2530-1 = 17725。
const V2_C1_COUNT := 2442
const V2_MAX_ID := 17725
## v2 cycle1 被跳过的模板 id（与静态 65 行 quality/role/slot/set 撞号；实测固定 88 个）。
const V2_C1_SKIPPED := [0, 1, 2, 3, 4, 65, 66, 67, 68, 130, 131, 132, 133, 195, 196, 197, 198,
	260, 261, 262, 263, 325, 326, 327, 328, 329, 390, 391, 392, 393, 455, 456, 457, 458,
	520, 521, 522, 523, 585, 586, 587, 588, 763, 764, 765, 766, 767, 828, 829, 830, 831,
	893, 894, 895, 896, 958, 959, 960, 961, 1023, 1024, 1025, 1026, 1143, 1144, 1145, 1146,
	1147, 1208, 1209, 1210, 1211, 1273, 1274, 1275, 1276, 1338, 1339, 1340, 1341, 1403, 1404,
	1405, 1406, 1891, 1956, 2024, 2089]
const ROW_LAYOUT_KEY := "equip_row_layout"
const ROW_LAYOUT_VERSION := 4

## 旧 v3 基线（神将变体武器追加 72 行之前）：基线 2744 行 / 模板 2632 / cycle1 实生成 2536 / 最大 id 221103。
const V3_BASELINE := 2744
const V3_TEMPLATE_COUNT := 2632
const V3_C1_COUNT := 2536
const V3_MAX_ID := 221103
## v3 cycle1 被跳过的模板 id（v2 的 88 个 + v3 静态 lv5 q5/q6 武器行撞静态 65 的 8 个 = 96 个）。
const V3_C1_SKIPPED := [0, 1, 2, 3, 4, 65, 66, 67, 68, 130, 131, 132, 133, 195, 196, 197, 198,
	260, 261, 262, 263, 325, 326, 327, 328, 329, 390, 391, 392, 393, 455, 456, 457, 458,
	520, 521, 522, 523, 585, 586, 587, 588, 763, 764, 765, 766, 767, 828, 829, 830, 831,
	893, 894, 895, 896, 958, 959, 960, 961, 1023, 1024, 1025, 1026, 1143, 1144, 1145, 1146,
	1147, 1208, 1209, 1210, 1211, 1273, 1274, 1275, 1276, 1338, 1339, 1340, 1341, 1403, 1404,
	1405, 1406, 1891, 1956, 2024, 2089, 2634, 2635, 2660, 2661, 2692, 2693, 2718, 2719]

## 旧 v2 模板（公开只读）：id < 2634 且 level 1..60，按 id 升序排列。
static func legacy_templates(library: LegacyLibrary) -> Array:
	return _legacy_templates(library)

static func _legacy_templates(library: LegacyLibrary) -> Array:
	var result: Array = []
	var rows: Array = library.tables[2].rows
	for i in range(mini(V2_BASELINE, rows.size())):
		var v: Array = rows[i].values
		var lv := int(v[5])
		if lv >= 1 and lv <= 60: result.append(i)
	result.sort()
	return result

## v2 cycle1 实际生成的模板顺序（模板序减去跳过的 88 个），与旧库 cycle1 id 块一一对应。
static func _legacy_c1_sources(library: LegacyLibrary) -> Array:
	var result: Array = []
	for src in _legacy_templates(library):
		if not V2_C1_SKIPPED.has(src): result.append(src)
	return result

## v3 模板（公开只读）：id < 2744 且 level 1..60，按 id 升序排列。
static func v3_templates(library: LegacyLibrary) -> Array:
	return _v3_templates(library)

static func _v3_templates(library: LegacyLibrary) -> Array:
	var result: Array = []
	var rows: Array = library.tables[2].rows
	for i in range(mini(V3_BASELINE, rows.size())):
		var v: Array = rows[i].values
		var lv := int(v[5])
		if lv >= 1 and lv <= 60: result.append(i)
	result.sort()
	return result

## v3 cycle1 实际生成的模板顺序（模板序减去跳过的 96 个）。
static func _v3_c1_sources(library: LegacyLibrary) -> Array:
	var result: Array = []
	for src in _v3_templates(library):
		if not V3_C1_SKIPPED.has(src): result.append(src)
	return result

## 重映射单个旧布局动态物品（v2 / v3）；返回 true 表示 id 被改写并写当前布局标记。
## v2：缺 mark 且 id∈[2634,17725] → 走 v2 反推；
## v3：mark==3 且 id∈[2744,221103] → 按 v3 布局反推 → 当前动态行；
## 越界 / 找不到对应新动态行时不修改、不猜测，返回 false。
static func remap_legacy_row_id(library: LegacyLibrary, item: Dictionary) -> bool:
	if library == null or not item is Dictionary: return false
	if not item.has("id") or not item.has("uid"): return false
	var layout := int(item.get(ROW_LAYOUT_KEY, 0))
	if layout >= ROW_LAYOUT_VERSION: return false
	var old_id := int(item.id)
	if layout < 3 and old_id >= V2_BASELINE and old_id <= V2_MAX_ID:
		return _remap_v2_row(library, item, old_id)
	if old_id >= V3_BASELINE and old_id <= V3_MAX_ID:
		return _remap_v3_row(library, item, old_id)
	return false

## 旧 v2 动态 id 反推并改写（layout<3 时才调用）。
static func _remap_v2_row(library: LegacyLibrary, item: Dictionary, old_id: int) -> bool:
	var c1_end := V2_BASELINE + V2_C1_COUNT
	var source_id := -1
	var cycle := 0
	if old_id < c1_end:
		# cycle1 块：2634..5075，按下标取 cycle1 实际生成列表。
		var c1: Array = _legacy_c1_sources(library)
		var t := old_id - V2_BASELINE
		if t < 0 or t >= c1.size(): return false
		source_id = int(c1[t])
		cycle = 1
	else:
		# cycle2..6 块：5076..17725，按完整模板序反推。
		var offset := old_id - c1_end
		cycle = offset / V2_TEMPLATE_COUNT + 2
		var t := offset % V2_TEMPLATE_COUNT
		var templates: Array = _legacy_templates(library)
		if t < 0 or t >= templates.size(): return false
		source_id = int(templates[t])

	EquipmentLevelRules.ensure_for_cycle(library, cycle)
	var new_id := EquipmentLevelRules.generated_id_for(library, source_id, cycle)
	if new_id < 0: return false
	if EquipmentLevelRules.row_cycle(library, new_id) <= 0: return false

	item.id = new_id
	item[ROW_LAYOUT_KEY] = ROW_LAYOUT_VERSION
	return true

## 旧 v3 动态 id 反推并改写到当前动态行。
static func _remap_v3_row(library: LegacyLibrary, item: Dictionary, old_id: int) -> bool:
	var c1_end := V3_BASELINE + V3_C1_COUNT
	var source_id := -1
	var cycle := 0
	if old_id < c1_end:
		var c1: Array = _v3_c1_sources(library)
		var t := old_id - V3_BASELINE
		if t < 0 or t >= c1.size(): return false
		source_id = int(c1[t])
		cycle = 1
	else:
		var offset := old_id - c1_end
		cycle = offset / V3_TEMPLATE_COUNT + 2
		var t := offset % V3_TEMPLATE_COUNT
		var templates: Array = _v3_templates(library)
		if t < 0 or t >= templates.size(): return false
		source_id = int(templates[t])

	EquipmentLevelRules.ensure_for_cycle(library, cycle)
	var new_id := EquipmentLevelRules.generated_id_for(library, source_id, cycle)
	if new_id < 0: return false
	if EquipmentLevelRules.row_cycle(library, new_id) <= 0: return false

	item.id = new_id
	item[ROW_LAYOUT_KEY] = ROW_LAYOUT_VERSION
	return true

## 重映射角色存档内全部装备容器（equipment/storage/pouch/waiting/reserve）。
static func remap_state(library: LegacyLibrary, state: Dictionary) -> bool:
	if library == null or not state is Dictionary: return false
	var changed := false
	for field in [ "equipment", "storage_equipment", "pouch_equipment", "waiting_equipment" ]:
		var list: Array = state.get(field, [])
		if list is Array:
			for item in list:
				if item is Dictionary and remap_legacy_row_id(library, item): changed = true
	var menu: Variant = state.get("menu_script", {})
	if menu is Dictionary:
		var reserve: Variant = menu.get("reserve", {})
		if reserve is Dictionary:
			var reserve_items: Array = reserve.get("equipment", [])
			if reserve_items is Array:
				for item in reserve_items:
					if item is Dictionary and remap_legacy_row_id(library, item): changed = true
	return changed

## 重映射共享仓库快照内的 storage_equipment / waiting_equipment。
static func remap_warehouse(library: LegacyLibrary, snapshot: Dictionary) -> bool:
	if library == null or not snapshot is Dictionary: return false
	var changed := false
	for field in [ "storage_equipment", "waiting_equipment" ]:
		var list: Array = snapshot.get(field, [])
		if list is Array:
			for item in list:
				if item is Dictionary and remap_legacy_row_id(library, item): changed = true
	return changed

## 迁移单个装备实例；返回 true 表示本次发生了迁移改动。
static func migrate_item(library: LegacyLibrary, item: Dictionary) -> bool:
	if library == null or not item is Dictionary: return false
	if not item.has("id") or not item.has("uid"): return false

	# 兜底先重映射旧布局 id（已是当前布局 / 非旧动态物品时返回 false，不改动）。
	remap_legacy_row_id(library, item)

	# v5/v6 统一装备属性系统迁移：Lv1-60 静态装 / q5-q7 武器 / >60 动态装按新表重算 base_stats/stats
	# （独立幂等标记 equipment_stat_system_version=7，与旧 level_stat_version 兼容）。
	var system_changed := EquipmentStatSystemRules.migrate_instance(library, item)

	if int(item.get(VERSION_KEY, 0)) >= STAT_VERSION: return system_changed
	var row_id := int(item.id)
	if EquipmentLevelRules.row_cycle(library, row_id) <= 0: return system_changed

	# 兜底补全：旧档可能缺 base_stats/stats 等字段；complete_instance 只补缺键，不改已有值。
	EquipmentRules.complete_instance(library, item)

	var row: Dictionary = library.row(2, row_id)
	if row.is_empty(): return false

	var old_base: Variant = item.get("base_stats", {})
	var old_stats: Variant = item.get("stats", {})
	var old_base_map: Dictionary = old_base if old_base is Dictionary else {}
	var old_stats_map: Dictionary = old_stats if old_stats is Dictionary else {}

	# 与 EquipmentRules.create / complete_instance 完全相同的确定性种子。
	var random := RandomNumberGenerator.new()
	random.seed = int(item.uid) * 7919 + row_id
	var new_base: Dictionary = EquipmentRules.roll_base(row.values, random)

	var new_stats: Dictionary = {}
	for key in EquipmentRules.STAT_KEYS:
		var old_b := int(old_base_map.get(key, 0))
		var old_s := int(old_stats_map.get(key, 0))
		new_stats[key] = int(new_base.get(key, 0)) + (old_s - old_b)

	item.base_stats = new_base
	item.stats = new_stats
	item[VERSION_KEY] = STAT_VERSION
	return true

## 迁移角色存档内全部装备容器：equipment（背包/已穿戴，equipped 用 uid 引用同一数组）、
## storage_equipment、pouch_equipment、waiting_equipment、menu_script.reserve.equipment。
## 开头先做旧 v2 id 重映射兜底；reserve / 缺键 / 非字典均安全跳过。
static func migrate_state(library: LegacyLibrary, state: Dictionary) -> bool:
	if library == null or not state is Dictionary: return false
	var changed := remap_state(library, state)
	for field in [ "equipment", "storage_equipment", "pouch_equipment", "waiting_equipment" ]:
		var list: Array = state.get(field, [])
		if list is Array:
			for item in list:
				if item is Dictionary and migrate_item(library, item): changed = true
	var menu: Variant = state.get("menu_script", {})
	if menu is Dictionary:
		var reserve: Variant = menu.get("reserve", {})
		if reserve is Dictionary:
			var reserve_items: Array = reserve.get("equipment", [])
			if reserve_items is Array:
				for item in reserve_items:
					if item is Dictionary and migrate_item(library, item): changed = true
	return changed

## 迁移共享仓库快照内的 storage_equipment / waiting_equipment；
## 开头先重映射；旧仓库物品自带 warehouse_uid 额外键，迁移保留不动。
static func migrate_warehouse(library: LegacyLibrary, snapshot: Dictionary) -> bool:
	if library == null or not snapshot is Dictionary: return false
	var changed := remap_warehouse(library, snapshot)
	for field in [ "storage_equipment", "waiting_equipment" ]:
		var list: Array = snapshot.get(field, [])
		if list is Array:
			for item in list:
				if item is Dictionary and migrate_item(library, item): changed = true
	return changed
