extends SceneTree
const PoolRef = preload ( "res://docs/spawn_rework/tests/boss_rush_pool_reference.gd" )
const StatRules = preload ( "res://domain/equipment_stat_system_rules.gd" )
## 套装档位动态重分配 + 绿/粉配套补齐 验收测试。
## 口径：不合并/不删除/不裁撤任何红补套；保留全部 52 金 + 52 红；补 52 绿 + 52 粉。
## 每角色每品阶：band0..5 = [4,4,4,4,4,5]，q5=q6=q7 同档一致；旧套 0..143 成员/ID/表2旧行不变。
## 覆盖：矩阵分布、四部位齐全、红防具全归有效套、旧行快照比对、2/3/4 件组真实可触发、
## 掉落池代表档位/跨 60 周期同档正确、无低档掉高装。

var failed := 0
var passed := 0

const TARGET_BAND := [ 4 , 4 , 4 , 4 , 4 , 5 ]
const OLD_SET_COUNT := 144

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _band_of_level(level: int) -> int:
	return ((maxi(1, level) - 1) % 60) / 10

func _set_quality(lib: LegacyLibrary, row: Dictionary) -> int:
	if row.has("quality"):
		return int(row["quality"])
	return int(lib.row(2, int(row.values[4][1])).values[2])

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var items: Array = lib.tables[2].rows
	var sets: Array = lib.tables[13].rows

	# ---------- A. 旧行/旧套快照不变 ----------
	print("== A. baseline invariance ==")
	var raw_lib := LegacyLibrary.new()
	var raw: Array = raw_lib.read_json("tables.json")
	GemRules.extend_table(raw[1])
	PinkEquipmentRules.extend_tables(raw)
	RedEquipmentRules.extend_tables(raw)
	EquipmentExpansionRules.extend_tables(raw)
	NonSetSuitRules.extend_tables(raw)
	# 快照：本轮规则之前的全部行/套。本轮只允许重标 8 套新增红补（成员等级/属性/gold_source），
	# 其余既有行（含旧套 0..143 成员、既有非补套、上一轮指入新金套的 q4 防具）必须完全不变。
	var snap_sets: Array = []
	for s in raw[13].rows:
		snap_sets.append(s.duplicate(true))
	var snap_rows: Dictionary = {}
	for row in raw[2].rows:
		snap_rows[int(row.id)] = { "values": (row.values as Array).duplicate(true), "links": (row.links as Array).duplicate(true) }
	# 被移动红族成员 id（源等级 55/65 → 目标 20/15）。
	var movable_ids: Dictionary = {}
	for s in snap_sets:
		if not bool(s.get(NonSetSuitRules.SENTINEL, false)):
			continue
		if int(s.get("quality", -1)) != 7:
			continue
		var member_level := int(raw[2].rows[int(s.values[4][1])].values[5])
		if member_level == 55 or member_level == 65:
			for m in s.values.slice(4):
				movable_ids[int(m[1])] = true
	SuitRedistributionRules.extend_tables(raw)

	var old_set_bad := 0
	for i in OLD_SET_COUNT:
		if raw[13].rows[i].values != snap_sets[i].values:
			old_set_bad += 1
	check("old 144 set id/name/members/group links unchanged", old_set_bad == 0, str(old_set_bad))
	# 旧套 0..143 成员：整套行（含套装链接）完全不变。
	var old_member_ids: Dictionary = {}
	for s in snap_sets:
		for m in s.values.slice(4):
			old_member_ids[int(m[1])] = true
	var old_row_bad := 0
	var other_row_bad := 0
	for row in raw[2].rows:
		var row_d: Dictionary = row
		var rid := int(row_d.id)
		if not snap_rows.has(rid):
			continue
		var snap: Dictionary = snap_rows[rid]
		if movable_ids.has(rid):
			continue
		if row_d.values != snap["values"] or row_d.links != snap["links"]:
			if old_member_ids.has(rid):
				old_row_bad += 1
			else:
				other_row_bad += 1
	check("old 0..143 members' full rows unchanged", old_row_bad == 0, str(old_row_bad))
	check("all other pre-existing rows unchanged (except 8 moved red sets)", other_row_bad == 0, str(other_row_bad))
	check("old set ids 0..143 retained", sets.size() >= OLD_SET_COUNT and int(sets[OLD_SET_COUNT - 1].id) == OLD_SET_COUNT - 1)

	# ---------- B. 矩阵：每角色每档 q5=q6=q7 = [4,4,4,4,4,5] ----------
	print("== B. tier matrix ==")
	var matrix: Dictionary = {}
	for role in 4:
		matrix[role] = {}
		for band in 6:
			matrix[role][band] = { 4: 0, 5: 0, 6: 0, 7: 0 }
	for set_row in sets:
		var quality := _set_quality(lib, set_row)
		var member := int(set_row.values[4][1])
		var role := int(items[member].values[8])
		var level := int(items[member].values[5])
		matrix[role][_band_of_level(level)][quality] += 1
	var matrix_bad := 0
	var q_equal_bad := 0
	var q4_bad := 0
	for role in 4:
		for band in 6:
			var q5 := int(matrix[role][band][5])
			var q6 := int(matrix[role][band][6])
			var q7 := int(matrix[role][band][7])
			var q4 := int(matrix[role][band][4])
			if q5 != TARGET_BAND[band] or q6 != TARGET_BAND[band] or q7 != TARGET_BAND[band]:
				matrix_bad += 1
			if q5 != q6 or q6 != q7:
				q_equal_bad += 1
			if q4 > 3:
				q4_bad += 1
	check("per role/band q5=q6=q7 = [4,4,4,4,4,5]", matrix_bad == 0, str(matrix_bad))
	check("q5/q6/q7 counts equal within each band", q_equal_bad == 0, str(q_equal_bad))
	check("q4 gold sets <= 3 per band (distribution untouched)", q4_bad == 0, str(q4_bad))

	# 总数复核
	var quality_sets := { 4: 0, 5: 0, 6: 0, 7: 0 }
	for set_row in sets:
		quality_sets[_set_quality(lib, set_row)] += 1
	check("set totals 52 gold / 100 green / 100 pink / 100 red",
		quality_sets == { 4: 52, 5: 100, 6: 100, 7: 100 }, str(quality_sets))

	# ---------- C. 四部位齐全；红防具全归有效套 ----------
	print("== C. set structure & red armor coverage ==")
	var slot_bad := 0
	var red_member_bad := 0
	var red_nonset_armor := 0
	var member_ids := {}
	for set_row in sets:
		var members: Array = set_row.values.slice(4)
		var slots: Dictionary = {}
		for m in members:
			var row: Dictionary = items[int(m[1])]
			slots[int(row.values[11])] = true
			member_ids[int(row.id)] = int(set_row.id)
		if slots != { 1: true, 2: true, 3: true, 4: true }:
			slot_bad += 1
		var q := _set_quality(lib, set_row)
		if q == 7:
			for m in members:
				if int(items[int(m[1])].values[2]) != 7:
					red_member_bad += 1
	for row in items:
		if int(row.values[2]) == 7 and int(row.values[11]) != 0:
			if int(row.values[30][1]) < 0:
				red_nonset_armor += 1
	check("every set covers slots 1/2/3/4 (four armor parts)", slot_bad == 0, str(slot_bad))
	check("red set members all q7", red_member_bad == 0, str(red_member_bad))
	check("no red non-set armor (all red armor in valid sets)", red_nonset_armor == 0, str(red_nonset_armor))

	# ---------- D. 配套族：金/红/绿/粉成员等级与品质一致对应 ----------
	print("== D. companion family consistency ==")
	var gold_sets: Array = []
	for set_row in sets:
		if bool(set_row.get(NonSetSuitRules.SENTINEL, false)) and _set_quality(lib, set_row) == 4:
			gold_sets.append(set_row)
	gold_sets.sort_custom(func(a, b): return int(a.id) < int(b.id))
	var companion_bad := 0
	var companion_count := 0
	for gold_set in gold_sets:
		var gold_id := int(gold_set.id)
		var red_set_id := gold_id + 1
		var family_green: Array = []
		var family_pink: Array = []
		for set_row in sets:
			if int(set_row.get("source_set", -1)) != gold_id:
				continue
			if _set_quality(lib, set_row) == 5:
				family_green.append(set_row)
			elif _set_quality(lib, set_row) == 6:
				family_pink.append(set_row)
		if family_green.size() != 1 or family_pink.size() != 1:
			companion_bad += 1
			continue
		companion_count += 1
		var green_set: Dictionary = family_green[0]
		var pink_set: Dictionary = family_pink[0]
		var red_set: Dictionary = sets[red_set_id]
		# 族内成员等级一致（红/绿/粉目标等级相同；金套等级可能保持未挪）
		var red_levels: Array = []
		var green_levels: Array = []
		var pink_levels: Array = []
		for m in red_set.values.slice(4): red_levels.append(int(items[int(m[1])].values[5]))
		for m in green_set.values.slice(4): green_levels.append(int(items[int(m[1])].values[5]))
		for m in pink_set.values.slice(4): pink_levels.append(int(items[int(m[1])].values[5]))
		if red_levels != green_levels or green_levels != pink_levels:
			companion_bad += 1
		# 粉件 = boost(绿件)；绿件数值 = 目标等级 q4 基准（不二次放大）
		for gi in range(green_set.values.slice(4).size()):
			var g_row: Dictionary = items[int(green_set.values.slice(4)[gi][1])]
			var p_row: Dictionary = items[int(pink_set.values.slice(4)[gi][1])]
			var anchor := StatRules.anchor_for(lib, int(g_row.values[8]), int(g_row.values[11]))
			for col in range(12, 30):
				var gv := int(g_row.values[col])
				var pv := int(p_row.values[col])
				var si := (col - 12) / 2
				var exp_g := 0
				var exp_p := 0
				if gv > 0:
					var pg := StatRules.level_stats_for(int(anchor.lowers[si]), int(anchor.uppers[si]), int(g_row.values[5]), 5)
					var pp := StatRules.level_stats_for(int(anchor.lowers[si]), int(anchor.uppers[si]), int(g_row.values[5]), 6)
					var odd := (col - 12) % 2 == 1
					exp_g = pg.y if odd else pg.x
					exp_p = pp.y if odd else pp.x
					if gv > pv or pv <= gv: companion_bad += 1
				if gv != exp_g or pv != exp_p:
					companion_bad += 1
		# 名称无双前缀；粉名以“粉·”起、绿名以“绿·”起
		if not str(green_set.values[0]).begins_with("绿·") or str(green_set.values[0]).begins_with("绿·绿·"):
			companion_bad += 1
		if not str(pink_set.values[0]).begins_with("粉·") or str(pink_set.values[0]).begins_with("粉·粉·") or str(pink_set.values[0]).begins_with("粉·绿·"):
			companion_bad += 1
		# 成员名/描述保留金套原家族主题：去前缀后同槽位一致，粉=绿，描述不被换成目标等级另一家族。
		var gold_by_slot := {}
		for m in gold_set.values.slice(4):
			var gm: Dictionary = items[int(m[1])]
			gold_by_slot[int(gm.values[11])] = gm
		for gi in range(green_set.values.slice(4).size()):
			var g_row: Dictionary = items[int(green_set.values.slice(4)[gi][1])]
			var p_row: Dictionary = items[int(pink_set.values.slice(4)[gi][1])]
			var slot := int(g_row.values[11])
			var gold_row: Dictionary = gold_by_slot[slot]
			var g_name := str(g_row.values[0]).trim_prefix("绿·")
			var p_name := str(p_row.values[0]).trim_prefix("粉·")
			var gold_name := str(gold_row.values[0])
			if g_name != gold_name or p_name != g_name:
				companion_bad += 1
			if str(g_row.values[6]) != str(gold_row.values[6]):
				companion_bad += 1
	check("companion families 52 (green+pink each, level/quality aligned)", companion_count == 52, str(companion_count))
	check("companion stats/name/chain consistent", companion_bad == 0, str(companion_bad))

	# 分组控制档：绿=1级控制(332..340)，粉=3级控制(350..358)，红=5级控制(368..376)
	var control_bad := 0
	for set_row in sets:
		var q := _set_quality(lib, set_row)
		var link: Array = set_row.values[1]
		if int(link[0]) != 21:
			control_bad += 1
			continue
		var group: Dictionary = lib.tables[21].rows[int(link[1])]
		var controls: Array = []
		for g in group.links:
			var gid := int(g[1])
			if int(g[0]) == 5 and gid >= 332 and gid <= 376:
				controls.append(gid)
		if controls.is_empty() or controls.size() != 1:
			control_bad += 1
			continue
		var cid := int(controls[0])
		var ok := (q == 4 and cid >= 332 and cid <= 340) or (q == 5 and cid >= 332 and cid <= 340) \
			or (q == 6 and cid >= 350 and cid <= 358) or (q == 7 and cid >= 368 and cid <= 376)
		if not ok:
			control_bad += 1
	check("green=control1 / pink=control3 / red=control5 group tiers", control_bad == 0, str(control_bad))

	# ---------- E. 2/3/4 件组非空且效果 id 有效 ----------
	print("== E. 2/3/4 piece groups ==")
	var group_bad := 0
	for set_row in sets:
		for tier_slot in range(1, 4):
			var link: Array = set_row.values[tier_slot]
			if int(link[0]) != 21:
				group_bad += 1
				continue
			var group: Dictionary = lib.tables[21].rows[int(link[1])]
			if group.links.is_empty():
				group_bad += 1
				continue
			for g in group.links:
				if int(g[0]) == 5:
					if int(g[1]) < 0 or int(g[1]) >= lib.tables[5].rows.size():
						group_bad += 1
	check("2/3/4 piece groups non-empty and effect ids valid", group_bad == 0, str(group_bad))

	# ---------- F. 掉落池代表档位：无低档掉高装、无 q3 ----------
	print("== F. drop pool band correctness ==")
	var rep_levels := [ 5, 15, 25, 35, 45, 55, 60, 61, 65, 71, 101, 121 ]
	var pool_band_bad := 0
	var pool_window_bad := 0
	var pool_q3 := 0
	for lvl in rep_levels:
		var stage := { "attributes": { "level": lvl }, "mode": 1 }
		var pool: Dictionary = BossRushRules.loot_pool(lib, stage, 413, -1, 0)
		# v7：池 = 本阶段(>=L 窗口) ∪ 下一阶段(probe L+10 窗口)，按独立参考精确校验阶段 band/窗口。
		for link in pool.links:
			if int(link[0]) != 2:
				continue
			var row: Dictionary = items[int(link[1])]
			var v: Array = row.values
			if int(v[2]) == 3:
				pool_q3 += 1
			var st := PoolRef.row_stage(lib, row, lvl)
			if st == 0:
				pool_window_bad += 1
			var is_set := int(v[30][0]) == 13 and int(v[30][1]) >= 0
			if is_set and st == 0:
				pool_band_bad += 1
	check("pool set pieces all in matching band (v7 two-stage union)", pool_band_bad == 0, str(pool_band_bad))
	check("pool all pieces within own stage window (v7 two-stage union)", pool_window_bad == 0, str(pool_window_bad))
	check("pool has no q3 orange links", pool_q3 == 0, str(pool_q3))

	# ---------- G. 跨 60 周期同档正确；成员完整 ----------
	print("== G. high-cycle redistribution ==")
	EquipmentLevelRules.ensure_for_level(lib, 130)
	var gen_ids: Array = EquipmentLevelRules.generated_ids(lib)
	var cycle_bad := 0
	var source_band_bad := 0
	var gen_by_set := {}
	var member_count := {}
	for set_row in sets:
		member_count[int(set_row.id)] = set_row.values.slice(4).size()
	for gid in gen_ids:
		var info: Dictionary = EquipmentLevelRules.generated_info(lib, gid)
		var source: Dictionary = items[int(info.get("source", -1))]
		var row: Dictionary = items[gid]
		var cycle := int(info.get("cycle", -1))
		if int(row.values[5]) != int(source.values[5]) + EquipmentLevelRules.CYCLE_LEVEL * cycle:
			cycle_bad += 1
		if _band_of_level(int(row.values[5])) % 6 != _band_of_level(int(source.values[5])) % 6:
			source_band_bad += 1
		var sid := int(row.values[30][1])
		if sid >= 0:
			var key := [ cycle, sid ]
			gen_by_set[key] = int(gen_by_set.get(key, 0)) + 1
	var completeness_bad := 0
	for key in gen_by_set:
		var sid := int(key[1])
		if member_count.has(sid) and int(gen_by_set[key]) != int(member_count[sid]):
			completeness_bad += 1
	check("generated level = base + 60*cycle", cycle_bad == 0, str(cycle_bad))
	check("generated band maps back to source band modulo 6", source_band_bad == 0, str(source_band_bad))
	check("high-cycle sets keep all members", completeness_bad == 0, str(completeness_bad))

	# 被移动红族（源 15/20）周期 1 副本应落在 band7/band8，而不是 band2/band5
	var moved_red_bad := 0
	for gold_set in gold_sets:
		var red_set: Dictionary = sets[int(gold_set.id) + 1]
		for m in red_set.values.slice(4):
			var base: Dictionary = items[int(m[1])]
			var base_level := int(base.values[5])
			if base_level != 15 and base_level != 20:
				continue
			var high := {}
			for gid in gen_ids:
				var info: Dictionary = EquipmentLevelRules.generated_info(lib, gid)
				if int(info.get("source", -1)) == int(m[1]) and int(info.get("cycle", -1)) == 1:
					high = items[gid]
					break
			if high.is_empty():
				moved_red_bad += 1
				continue
			if _band_of_level(int(high.values[5])) != _band_of_level(base_level):
				moved_red_bad += 1
	check("moved red families cycle-1 copies stay in target band", moved_red_bad == 0, str(moved_red_bad))

	print("SUIT_TIER_DYNAMIC_ACCEPTANCE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
