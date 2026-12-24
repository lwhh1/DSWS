class_name LootPoolRules
extends RefCounted
## 共享掉落池等级过滤规则。
## - 套装件：按表13成员最大基础等级归档的套装档位过滤，档位 = ((base_level-1) % 60)/10，
##   61-70 回 1-10 档，71-80 回 11-20 档，121-130 回 1-10 档(+120)。
## - 武器/非套装：按怪物等级 10 级窗口 (tier-10, tier] 匹配，tier=ceili(level/10)*10，不受 60 上限截断。
## - 高周期(level>60)映射到核心模块 ensure_for_level 生成的同模板副本（level_rule_source/level_rule_cycle），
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

## 仅 BossRush 使用的两阶段并集掉落池 helper（主线关卡/普通怪/普通关结算/抽奖绝不调用本函数；
## 主线仍走下方 v3 原样 filter_pool_for_level）。对 Boss 连战角色/出战等级 L：
##   - 当前阶段（v7 新增）：cur_tier=tier_of_level(L)，cur_band=set_band_of_level(L)，cur_cycle=target_cycle_of_level(L)；
##     L>60 先 ensure_for_level(cur_tier)，且只取带 level_rule_source 且 level_rule_cycle==cur_cycle 的生成行；
##     非套装 reqlv >= L && reqlv > cur_tier-10 && reqlv <= cur_tier；
##     套装 row_set_band==cur_band && reqlv >= L && reqlv > cur_tier-10 && reqlv <= cur_tier。
##   - 下一阶段（保留 v4/v5/v6）：probe=L+10，target tier/band/cycle；高周期确保生成行并只取该 cycle；
##     套装 band==target_band；非套装 reqlv > target_tier-10 && reqlv <= target_tier。
## 两阶段只取 q4..q7，按 item id 去重合并；无 q3、不读玩家实时等级。
static func _row_matches_boss_stage(library: LegacyLibrary, row: Dictionary, level: int,
		stage_tier: int, stage_band: int, stage_cycle: int, is_current: bool) -> bool:
	var v: Array = row.values
	if not int(v[2]) in [4, 5, 6, 7]:
		return false
	if stage_tier > 60:
		if not row.has("level_rule_source"):
			return false
		if int(row.get("level_rule_cycle", -1)) != stage_cycle:
			return false
	var lv := int(v[5])
	var is_set_piece := int(v[30][0]) == 13 and int(v[30][1]) >= 0
	if is_current and lv < level:
		return false
	## 两阶段统一 required level 窗口：下一阶段窗口下界 > target_tier-10 >= L，
	## 因而始终满足 L<=lv<=next_tier；同时过滤表13中 band 归属下一档但单件 req=1/5/10 的低级套装件
	## （如 set20/21 band2），避免 L=20 时掉出 Lv1 低级装备（v7 范围硬约束）。
	if not (lv > stage_tier - 10 and lv <= stage_tier):
		return false
	if is_set_piece:
		return row_set_band(library, row) == stage_band
	return true

## 返回 BossRush 当前阶段 + 下一阶段并集装备链接（按 item id 去重，保持表2行序；q4-q7，无 q3）。
static func monster_drop_equipment_links(library: LegacyLibrary, monster_level: int) -> Array:
	var level := int(monster_level)
	if level <= 0:
		return []
	var next_target := monster_drop_target(level)
	var next_tier := int(next_target.tier)
	var next_band := int(next_target.band)
	var next_cycle := int(next_target.cycle)
	var cur_tier := tier_of_level(level)
	var cur_band := set_band_of_level(level)
	var cur_cycle := target_cycle_of_level(level)
	if cur_tier > 60 or next_tier > 60:
		EquipmentLevelRules.ensure_for_level(library, maxi(cur_tier, next_tier))
	var links: Array = []
	var seen: Dictionary = {}
	for row in library.tables[2].rows:
		var include := _row_matches_boss_stage(library, row, level, cur_tier, cur_band, cur_cycle, true) \
			or _row_matches_boss_stage(library, row, level, next_tier, next_band, next_cycle, false)
		if not include:
			continue
		var id := int(row.id)
		if seen.has(id):
			continue
		seen[id] = true
		links.append([2, id, 0, 0])
	return links

static func filter_pool_for_monster_drop(library: LegacyLibrary, pool_row: Dictionary, monster_level: int) -> Dictionary:
	if int(monster_level) <= 0:
		return { "links": pool_row.links.duplicate(true) }
	var links: Array = []
	for link in pool_row.links:
		if int(link[0]) != 2:
			links.append(link.duplicate(true))
	for link in monster_drop_equipment_links(library, int(monster_level)):
		links.append(link)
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
static func filter_pool_for_level(library: LegacyLibrary, pool_row: Dictionary, level: int) -> Dictionary:
	if level <= 0:
		return { "links": pool_row.links.duplicate(true) }
	var tier := tier_of_level(level)
	var target_band := set_band_of_level(level)
	var target_cycle := target_cycle_of_level(level)
	if tier > 60:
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
		var mapped := _map_equipment(library, row, tier, target_band, target_cycle, level > 60)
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
		var lv := int(template.values[5])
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
