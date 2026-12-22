extends SceneTree

## 【独立验收 · 线程C】品阶档位最终口径 + 历史需求不变量（动态重分配补丁后）
## 最终口径（独立统计，不沿用 thread_b 旧结论）：
##  1) 表13 总 352 套：q4=52、q5=100、q6=100、q7=100；表2 总 2634 件。
##  2) 每角色每品阶 q5=q6=q7 各 25 套；档位分布 [4,4,4,4,4,5]（band0..4 各4，band5 为5）；
##     同角色同档 q5=q6=q7；金 q4 分布保持 ≤3/档不被挪动。
##  3) 旧套 0..143 ID/成员/组链接/表2旧行不变；红防具全部归入有效套；四部位齐全；2/3/4 件组非空且效果 id 有效。
##  4) 配套族：52 族各 1 绿(q5)+1 粉(q6)，族内等级/品质对齐。
##  5) 掉落池按档/10级窗口/品阶过滤（无 q3、无低档掉高装）；跨 60 周期同档映射。
##  6) 历史不变量：经验 20×等级不折减；斗魂时长正常 ×3 / easy 自身倍率。

var passed := 0
var failed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _band_of_level(level: int) -> int:
	return ((maxi(1, level) - 1) % 60) / 10

func _set_quality(lib: LegacyLibrary, row: Dictionary) -> int:
	if row.has("quality"):
		return int(row["quality"])
	return int(lib.row(2, int(row.values[4][1])).values[2])

func _set_role(lib: LegacyLibrary, row: Dictionary) -> int:
	return int(lib.row(2, int(row.values[4][1])).values[8])

func _soul_rules() -> Variant:
	if FileAccess.file_exists("res://domain/soul_duration_rules.gd"):
		return load("res://domain/soul_duration_rules.gd")
	return null

func _reward_rules() -> Variant:
	if FileAccess.file_exists("res://domain/reward_boost_rules.gd"):
		return load("res://domain/reward_boost_rules.gd")
	return null

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var items: Array = lib.tables[2].rows
	var sets: Array = lib.tables[13].rows

	# ---------- 1. 总量复核 ----------
	var quality_sets := { 4: 0, 5: 0, 6: 0, 7: 0 }
	for s in sets:
		quality_sets[_set_quality(lib, s)] += 1
	check("table13 total 352 sets", sets.size() == 352, "sets=%d" % sets.size())
	check("quality split q4=52 q5=100 q6=100 q7=100",
		quality_sets == { 4: 52, 5: 100, 6: 100, 7: 100 }, str(quality_sets))
	check("table2 total 2744 items", items.size() == 2744, "items=%d" % items.size())

	# ---------- 2. 矩阵：每角色每档 q5=q6=q7=[4,4,4,4,4,5] ----------
	var TARGET := [4, 4, 4, 4, 4, 5]
	var matrix: Dictionary = {}
	for role in 4:
		matrix[role] = {}
		for band in 6:
			matrix[role][band] = { 4: 0, 5: 0, 6: 0, 7: 0 }
	for s in sets:
		var q := _set_quality(lib, s)
		var role := _set_role(lib, s)
		var level := int(items[int(s.values[4][1])].values[5])
		matrix[role][_band_of_level(level)][q] += 1
	var matrix_bad := 0
	var equal_bad := 0
	var q4_bad := 0
	var role_tot: Dictionary = {}
	for role in 4:
		role_tot[role] = { 5: 0, 6: 0, 7: 0 }
		for band in 6:
			var q5 := int(matrix[role][band][5])
			var q6 := int(matrix[role][band][6])
			var q7 := int(matrix[role][band][7])
			var q4 := int(matrix[role][band][4])
			role_tot[role][5] += q5
			role_tot[role][6] += q6
			role_tot[role][7] += q7
			if q5 != TARGET[band] or q6 != TARGET[band] or q7 != TARGET[band]:
				matrix_bad += 1
			if q5 != q6 or q6 != q7:
				equal_bad += 1
			if q4 > 3:
				q4_bad += 1
	check("per role/band q5=q6=q7 = [4,4,4,4,4,5]", matrix_bad == 0, "bad=%d" % matrix_bad)
	check("q5/q6/q7 equal within each band", equal_bad == 0, "bad=%d" % equal_bad)
	check("gold q4 sets <=3 per band untouched", q4_bad == 0, "bad=%d" % q4_bad)
	var role_total_bad := 0
	for role in 4:
		if role_tot[role][5] != 25 or role_tot[role][6] != 25 or role_tot[role][7] != 25:
			role_total_bad += 1
	check("per role each quality q5=q6=q7=25", role_total_bad == 0, str(role_tot))

	# ---------- 3. 旧套 0..143 ID/成员/旧行不变（快照比对） ----------
	var raw_lib := LegacyLibrary.new()
	var raw: Array = raw_lib.read_json("tables.json")
	GemRules.extend_table(raw[1])
	PinkEquipmentRules.extend_tables(raw)
	RedEquipmentRules.extend_tables(raw)
	EquipmentExpansionRules.extend_tables(raw)
	NonSetSuitRules.extend_tables(raw)
	var snap_sets: Array = []
	for s in raw[13].rows:
		snap_sets.append(s.duplicate(true))
	var snap_rows: Dictionary = {}
	for row in raw[2].rows:
		snap_rows[int(row.id)] = { "values": (row.values as Array).duplicate(true), "links": (row.links as Array).duplicate(true) }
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
	for i in 144:
		if raw[13].rows[i].values != snap_sets[i].values:
			old_set_bad += 1
	var old_member_ids: Dictionary = {}
	for s in snap_sets:
		for m in s.values.slice(4):
			old_member_ids[int(m[1])] = true
	var old_row_bad := 0
	var other_row_bad := 0
	for row in raw[2].rows:
		var rid := int(row.id)
		if not snap_rows.has(rid):
			continue
		var snap: Dictionary = snap_rows[rid]
		if movable_ids.has(rid):
			continue
		if row.values != snap["values"] or row.links != snap["links"]:
			if old_member_ids.has(rid):
				old_row_bad += 1
			else:
				other_row_bad += 1
	check("old 0..143 set id/name/members/group links unchanged", old_set_bad == 0, "bad=%d" % old_set_bad)
	check("old 0..143 members' full rows unchanged", old_row_bad == 0, "bad=%d" % old_row_bad)
	check("other pre-existing rows unchanged except moved red families", other_row_bad == 0, "bad=%d" % other_row_bad)
	check("legacy set ids 0..143 retained", sets.size() >= 144 and int(sets[143].id) == 143)

	# ---------- 4. 四部位齐全；红防具全归有效套 ----------
	var slot_bad := 0
	var red_member_bad := 0
	var red_nonset := 0
	for s in sets:
		var members: Array = s.values.slice(4)
		var slots: Dictionary = {}
		for m in members:
			var row: Dictionary = items[int(m[1])]
			slots[int(row.values[11])] = true
			if _set_quality(lib, s) == 7 and int(row.values[2]) != 7:
				red_member_bad += 1
		if slots != { 1: true, 2: true, 3: true, 4: true }:
			slot_bad += 1
	for row in items:
		if int(row.values[2]) == 7 and int(row.values[11]) != 0:
			if int(row.values[30][1]) < 0:
				red_nonset += 1
	check("every set covers armor slots 1/2/3/4", slot_bad == 0, "bad=%d" % slot_bad)
	check("red set members all q7", red_member_bad == 0, "bad=%d" % red_member_bad)
	check("no red non-set armor (all red armor in valid sets)", red_nonset == 0, "bad=%d" % red_nonset)

	# ---------- 5. 2/3/4 件组非空且效果 id 有效；配套族 52 ----------
	var group_bad := 0
	for s in sets:
		for tier_slot in range(1, 4):
			var link: Array = s.values[tier_slot]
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
	check("2/3/4 piece groups non-empty and effect ids valid", group_bad == 0, "bad=%d" % group_bad)

	var gold_sets: Array = []
	for s in sets:
		if bool(s.get(NonSetSuitRules.SENTINEL, false)) and _set_quality(lib, s) == 4:
			gold_sets.append(s)
	gold_sets.sort_custom(func(a, b): return int(a.id) < int(b.id))
	var companion_count := 0
	var companion_bad := 0
	for gold_set in gold_sets:
		var gold_id := int(gold_set.id)
		var fam_green: Array = []
		var fam_pink: Array = []
		for s in sets:
			if int(s.get("source_set", -1)) != gold_id:
				continue
			if _set_quality(lib, s) == 5:
				fam_green.append(s)
			elif _set_quality(lib, s) == 6:
				fam_pink.append(s)
		if fam_green.size() != 1 or fam_pink.size() != 1:
			companion_bad += 1
			continue
		companion_count += 1
		var green: Dictionary = fam_green[0]
		var pink: Dictionary = fam_pink[0]
		var red_set: Dictionary = sets[gold_id + 1]
		var red_lv: Array = []
		var green_lv: Array = []
		var pink_lv: Array = []
		for m in red_set.values.slice(4): red_lv.append(int(items[int(m[1])].values[5]))
		for m in green.values.slice(4): green_lv.append(int(items[int(m[1])].values[5]))
		for m in pink.values.slice(4): pink_lv.append(int(items[int(m[1])].values[5]))
		if red_lv != green_lv or green_lv != pink_lv:
			companion_bad += 1
	check("companion families 52 (one green + one pink each)", companion_count == 52, "families=%d" % companion_count)
	check("companion red/green/pink member levels aligned", companion_bad == 0, "bad=%d" % companion_bad)

	# ---------- 6. 掉落池过滤：档位/窗口；q3 由 BossRushRules.loot_pool 选池时剔除 ----------
	EquipmentLevelRules.ensure_for_level(lib, 200)
	var sample_levels := [5, 15, 25, 35, 45, 55, 61, 65, 71, 80, 101, 110, 121, 130, 131, 200]
	var pool_bad := 0
	var pool_detail := ""
	for pool_row in lib.tables[17].rows:
		if pool_row.links.is_empty():
			continue
		for lv in sample_levels:
			var filtered := LootPoolRules.filter_pool_for_level(lib, pool_row, lv)
			var tier := LootPoolRules.tier_of_level(lv)
			var target_band := LootPoolRules.set_band_of_level(lv)
			for link in filtered.links:
				if int(link[0]) != 2:
					continue
				var row: Dictionary = lib.row(2, int(link[1]))
				if row.is_empty():
					continue
				var template := row
				var src := int(row.get("level_rule_source", -1))
				if src >= 0:
					var srow: Dictionary = lib.row(2, src)
					if not srow.is_empty():
						template = srow
				var is_set := int(template.values[30][0]) == 13 and int(template.values[30][1]) >= 0
				if is_set:
					if LootPoolRules.row_set_band(lib, template) != target_band:
						pool_bad += 1
						pool_detail += "set-band lv=%d; " % lv
				else:
					# 非套装窗口按候选行自身等级（高周期动态副本 values[5] 已映射到本周期等级）比对。
					var lv0 := int(row.values[5])
					if not (lv0 > tier - 10 and lv0 <= tier):
						pool_bad += 1
						pool_detail += "nonset-window lv=%d lv0=%d; " % [lv, lv0]
	check("loot pool filtered by band / 10-window", pool_bad == 0, pool_detail)

	# 斗神连战/结算选池结果不得含橙装 q3（按 BossRushRules.loot_pool 入口核对）
	var q3_bad := 0
	for lv in [5, 15, 25, 35, 45, 55, 61, 71, 101, 121]:
		var stage := { "attributes": { "level": lv }, "mode": 1 }
		var pool: Dictionary = BossRushRules.loot_pool(lib, stage, 413, -1, 0)
		for link in pool.links:
			if int(link[0]) != 2:
				continue
			var row: Dictionary = lib.row(2, int(link[1]))
			if not row.is_empty() and int(row.values[2]) == 3:
				q3_bad += 1
	check("bossrush/settlement pool has no q3 orange links", q3_bad == 0, "bad=%d" % q3_bad)

	var high_ok := true
	var high_detail := ""
	for lv in [61, 65, 70, 71, 80, 101, 110, 121, 130, 131]:
		var target_cycle := LootPoolRules.target_cycle_of_level(lv)
		for pool_row in lib.tables[17].rows:
			if pool_row.links.is_empty():
				continue
			var filtered := LootPoolRules.filter_pool_for_level(lib, pool_row, lv)
			for link in filtered.links:
				if int(link[0]) != 2:
					continue
				var row: Dictionary = lib.row(2, int(link[1]))
				if row.is_empty():
					continue
				if int(row.get("level_rule_cycle", 0)) != target_cycle:
					high_ok = false
					high_detail += "lv=%d cycle=%d; " % [lv, int(row.get("level_rule_cycle", 0))]
	check("high-cycle levels map to correct generated cycle copies", high_ok, high_detail)

	# ---------- 7. 历史不变量：经验 / 斗魂时长 ----------
	check("experience_base level1=20", EnemyDropRules.experience_base(1) == 20)
	check("experience_base level20=400", EnemyDropRules.experience_base(20) == 400)
	check("experience_base level100=2000", EnemyDropRules.experience_base(100) == 2000)
	check("experience_base level0=0", EnemyDropRules.experience_base(0) == 0)
	check("experience_base negative=0", EnemyDropRules.experience_base(-5) == 0)
	var t20: Array = []
	t20.resize(23)
	t20[2] = 20
	t20[22] = 400
	var gl := GroundLootRules.new()
	var exp_h1: int = gl.experience(t20, 1, 0)
	var exp_h60: int = gl.experience(t20, 60, 0)
	check("exp no hero-level reduction (hero1==hero60)", exp_h1 == exp_h60, "%d vs %d" % [exp_h1, exp_h60])
	check("exp inner 20lvl=400", exp_h1 == 400, "got=%d" % exp_h1)

	var reward: Variant = _reward_rules()
	if reward != null and gl.has_method("kill_experience"):
		var kill20: int = gl.kill_experience(t20, 60, 0)
		check("easy kill_experience outer x20 on inner 400 -> 8000", kill20 == 8000, "got=%d" % kill20)
		check("easy kill_experience not double x20", kill20 == 20 * gl.experience(t20, 60, 0))
	else:
		check("normal branch has no outer kill-experience multiplier", not gl.has_method("kill_experience"))

	var soul: Variant = _soul_rules()
	if soul != null:
		check("normal soul duration multiplier = 3", soul.NORMAL_DURATION_MULTIPLIER == 3, str(soul.NORMAL_DURATION_MULTIPLIER))
		check("normal soul base 1400 x3 = 4200", soul.normal_duration(1400) == 4200, str(soul.normal_duration(1400)))
		check("normal soul star bonus total 2600 x3 = 7800", soul.normal_duration(2600) == 7800)
		check("normal soul zero/negative base = 0", soul.normal_duration(0) == 0 and soul.normal_duration(-5) == 0)
	else:
		check("easy branch keeps its own soul duration multiplier", reward != null and reward.DOUHUN_DURATION_MULTIPLIER == 10.0,
			str(reward.DOUHUN_DURATION_MULTIPLIER if reward != null else "none"))
		if reward != null:
			check("easy soul 1400 x10 = 14000", reward.scale_soul_duration(1400) == 14000, str(reward.scale_soul_duration(1400)))

	print("TIER_LEGACY_INDEPENDENT passed=%d failed=%d" % [passed, failed])
	print("ROUND4_INDEPENDENT_TIER_AND_LEGACY passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
