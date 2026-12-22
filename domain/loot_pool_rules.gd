class_name LootPoolRules
extends RefCounted
## 共享掉落池等级过滤规则。
## - 套装件：按表13成员最大基础等级归档的套装档位过滤，档位 = ((base_level-1) % 60)/10，
##   61-70 回 1-10 档，71-80 回 11-20 档，121-130 回 1-10 档(+120)。
## - 通用 filter_pool_for_level(level)：按“传入目标等级 level”的 10 级窗口 (tier-10, tier] 匹配，
##   tier=ceili(level/10)*10；抽奖/普通关结算/GodFight 等非怪物击杀路径沿用玩家/关卡等级。
## - 怪物击杀掉落：先取目标探针 probe=L+10（被击杀怪物自身等级 L 的下一 10 级阶段），再复用同一
##   tier/band/cycle 规则：1-10→11-20、11-20→21-30、…、51-60→70，61-70→71-80；玩家等级不参与。
## - 高周期(tier>60)映射到核心模块 ensure_for_level 生成的同模板副本（level_rule_source/level_rule_cycle），
##   旧周期低等级件不得出现。
## 本文件只调用 EquipmentLevelRules 公开 API，不修改 core 正式模块内容。

static func set_band_of_level(level: int) -> int:
	return ((int(level) - 1) % 60) / 10

static func tier_of_level(level: int) -> int:
	return ceili(float(level) / 10.0) * 10

static func target_cycle_of_level(level: int) -> int:
	return int(floor(float(level - 1) / 60.0))

## 怪物击杀掉落目标探针：怪物自身等级 L → 下一 10 级阶段探针 L+10（L<=0 视为未提供等级）。
static func monster_drop_probe_level(monster_level: int) -> int:
	var lv := int(monster_level)
	return lv + 10 if lv > 0 else 0

## 怪物掉落目标区间信息（统一口径，供掉落/BossRush/预览/测试使用）。
static func monster_drop_target(monster_level: int) -> Dictionary:
	var probe := monster_drop_probe_level(monster_level)
	if probe <= 0:
		return { "probe": 0, "tier": 0, "band": 0, "cycle": 0 }
	return { "probe": probe, "tier": tier_of_level(probe), "band": set_band_of_level(probe), "cycle": target_cycle_of_level(probe) }

## 怪物击杀掉落池：保留原池全部非装备 links（道具/碎片等，权重不变），装备候选按怪物等级 L 的下一阶段
## （探针 L+10）从表2 全部 q4..q7 行重建：套装按目标 band/cycle 成员，非套装按 (target_tier-10,target_tier] 窗口；
## 高周期走 EquipmentLevelRules.ensure_for_level 动态行；无 q3、不读玩家等级。BossRushRules.loot_pool 同口径。
static func filter_pool_for_monster_drop(library: LegacyLibrary, pool_row: Dictionary, monster_level: int) -> Dictionary:
	var probe := monster_drop_probe_level(monster_level)
	if probe <= 0:
		return { "links": pool_row.links.duplicate(true) }
	var target := monster_drop_target(monster_level)
	var tier := int(target.tier)
	var target_band := int(target.band)
	var target_cycle := int(target.cycle)
	var high_cycle := tier > 60
	if high_cycle:
		EquipmentLevelRules.ensure_for_level(library, tier)
	var links: Array = []
	for link in pool_row.links:
		if int(link[0]) != 2:
			links.append(link.duplicate(true))
	for row in library.tables[2].rows:
		var v: Array = row.values
		if not int(v[2]) in [4, 5, 6, 7]:
			continue
		var is_generated: bool = row.has("level_rule_source")
		if high_cycle and not is_generated:
			continue
		if high_cycle and int(row.get("level_rule_cycle", -1)) != target_cycle:
			continue
		var is_set_piece := int(v[30][0]) == 13 and int(v[30][1]) >= 0
		var include := false
		if is_set_piece:
			include = row_set_band(library, row) == target_band
		else:
			include = int(v[5]) > tier - 10 and int(v[5]) <= tier
		if include:
			links.append([2, int(row.id), 0, 0])
	return { "links": links }

## 套装件所属档位：动态生成行经 level_rule_source 回溯基线模板；基线行直接取自身。
## 档位以表13该套装全部成员的最大基础等级为准（旧集合同 set_id 高低两组归同一档）。
static var _set_band_cache: Dictionary = {}
static func row_set_band(library: LegacyLibrary, row: Dictionary) -> int:
	var source_id := int(row.get("level_rule_source", -1))
	var template: Dictionary = row
	if source_id >= 0:
		var source: Dictionary = library.row(2, source_id)
		if not source.is_empty():
			template = source
	var set_id := int(template.values[30][1])
	var cache_key := str(library.get_instance_id()) + ":" + str(set_id)
	if _set_band_cache.has(cache_key):
		return int(_set_band_cache[cache_key])
	var t13_band := _set_band_from_table13(library, set_id)
	var result := t13_band if t13_band >= 0 else set_band_of_level(int(template.values[5]))
	_set_band_cache[cache_key] = result
	return int(result)

static func _set_band_from_table13(library: LegacyLibrary, set_id: int) -> int:
	if set_id < 0 or library.tables.size() <= 13:
		return -1
	for set_row in library.tables[13].rows:
		if int(set_row.id) != set_id:
			continue
		var max_level := 0
		for member in set_row.values.slice(4):
			if int(member[0]) != 2:
				continue
			var item: Dictionary = library.row(2, int(member[1]))
			if item.is_empty():
				continue
			max_level = maxi(max_level, int(item.values[5]))
		if max_level > 0:
			return set_band_of_level(max_level)
		return -1
	return -1

## 过滤池：保留所有非装备 links；table2 links 按套装档/非套窗口保留，高周期映射到生成副本。
## level<=0 视为未提供等级，原样返回池（不做等级过滤）。
## 注意：这里 level 是“目标等级”；怪物击杀请走 filter_pool_for_monster_drop(monster_level)。
static func filter_pool_for_level(library: LegacyLibrary, pool_row: Dictionary, level: int) -> Dictionary:
	if level <= 0:
		return { "links": pool_row.links.duplicate(true) }
	var tier := tier_of_level(level)
	var target_band := set_band_of_level(level)
	var target_cycle := target_cycle_of_level(level)
	var high_cycle := tier > 60
	if high_cycle:
		EquipmentLevelRules.ensure_for_level(library, tier)
	var links: Array = []
	for link in pool_row.links:
		var table := int(link[0])
		if table != 2:
			links.append(link.duplicate(true))
			continue
		var row: Dictionary = library.row(2, int(link[1]))
		if row.is_empty():
			continue
		var mapped := _map_equipment(library, row, tier, target_band, target_cycle, high_cycle)
		if not mapped.is_empty():
			links.append(mapped)
	return { "links": links }

static func _map_equipment(library: LegacyLibrary, row: Dictionary, tier: int, target_band: int, target_cycle: int, high_cycle: bool) -> Array:
	var source_id := int(row.get("level_rule_source", -1))
	var template: Dictionary = row
	if source_id >= 0:
		var source: Dictionary = library.row(2, source_id)
		if not source.is_empty():
			template = source
	var is_set := int(template.values[30][0]) == 13 and int(template.values[30][1]) >= 0
	if is_set:
		if row_set_band(library, template) != target_band:
			return []
	else:
		# 非套装：高周期比较“模板基准等级 + 60*target_cycle”与目标窗口，低周期等价同级窗口。
		var lv := int(template.values[5]) + (target_cycle * 60 if high_cycle else 0)
		if not (lv > tier - 10 and lv <= tier):
			return []
	if high_cycle:
		var copy := _find_copy(library, template, target_cycle)
		if copy.is_empty():
			return []
		return [2, int(copy.id), 0, 0]
	return [2, int(row.id), 0, 0]

static func _find_copy(library: LegacyLibrary, template: Dictionary, cycle: int) -> Dictionary:
	for candidate in library.tables[2].rows:
		if int(candidate.get("level_rule_source", -1)) == int(template.id) and int(candidate.get("level_rule_cycle", -1)) == cycle:
			return candidate
	return {}
