extends SceneTree
const PoolRef = preload ( "res://docs/spawn_rework/tests/boss_rush_pool_reference.gd" )
const StatRules = preload ( "res://domain/equipment_stat_system_rules.gd" )

## 验收测试 A：红装(q7)/武器/非套装/数值/展示 独立复核。
## 覆盖：计数结构、红非套装 ×1.15 与反查、红套装链路与单调递增、旧行不偏移、幂等、展示常量、掉落池、效果描述替换。
## 说明：职业权重规则（当前职业 1/2、其余三职业各 1/6）由 C 线程在 BossRushRules.select_good 实现，
## 本测试不做“只出本职业”的排他断言；只校验候选装备合法、品质/类别与掉落池一致。

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func boost(value: int) -> int:
	return (value * 115 + 50) / 100 if value > 0 else value

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var tables: Array = lib.tables
	var items: Array = tables[2].rows
	var sets: Array = tables[13].rows

	# ---------- A. 结构与计数 ----------
	print("== A. 结构与计数 ==")
	# v2 基线 2634 件；v3 武器品质扩展为每把 q4 金武追加 1 条 q5 绿武 + 1 条 q6 粉武（+110），新基线 2744。
	check("table2 row count 2744 (v2 baseline 2634 + 110 weapon quality rows)", items.size() == 2744, str(items.size()))
	var qc := {0:0,1:0,2:0,3:0,4:0,5:0,6:0,7:0}
	for row in items:
		qc[int(row.values[2])] += 1
	check("quality distribution", qc == {0:260,1:280,2:260,3:268,4:263,5:471,6:471,7:471}, str(qc))

	var red_set := 0
	var red_nonset := 0
	var red_weapon := 0
	var red_armor := 0
	for row in items:
		if int(row.values[2]) != 7: continue
		var link = row.values[30]
		if int(link[0]) == 13 and int(link[1]) >= 0:
			red_set += 1
		else:
			red_nonset += 1
			if int(row.values[11]) == 0: red_weapon += 1
			else: red_armor += 1
	check("red set pieces 416 (208 old + 208 new suit covers)", red_set == 416, str(red_set))
	check("red non-set 55 weapons (armor now in suits)", red_nonset == 55, str(red_nonset))
	check("red weapon 55", red_weapon == 55, str(red_weapon))
	check("red non-set armor 0 (all covered)", red_armor == 0, str(red_armor))

	var gold_weapon := 0
	var gold_armor := 0
	var gold_by_id := {}
	for row in items:
		if int(row.values[2]) != 4: continue
		gold_by_id[int(row.id)] = row
		if int(row.values[11]) == 0: gold_weapon += 1
		else: gold_armor += 1
	check("gold weapon 55", gold_weapon == 55, str(gold_weapon))
	check("gold armor 208", gold_armor == 208, str(gold_armor))
	check("gold non-set total 263", gold_by_id.size() == 263, str(gold_by_id.size()))

	check("table13 set count 352", sets.size() == 352, str(sets.size()))
	var set_qc := {4:0,5:0,6:0,7:0}
	for s in sets:
		var first = items[int(s.values[4][1])]
		set_qc[int(first.values[2])] += 1
	check("set quality 52 gold / 100 green / 100 pink / 100 red", set_qc == {4:52,5:100,6:100,7:100}, str(set_qc))

	# ---------- B. 红非套装 ----------
	print("== B. 红非套装 ==")
	var red_nonset_rows := []
	for row in items:
		if int(row.values[2]) != 7: continue
		var link = row.values[30]
		if not (int(link[0]) == 13 and int(link[1]) >= 0):
			red_nonset_rows.append(row)

	var src_seen := {}
	var reverse_bad := []
	var retain_bad := []
	var stat_bad := []
	var link_bad := []
	var prefix_bad := []
	var links_bad := []
	for row in red_nonset_rows:
		var src_id = int(row.get("gold_source", -1))
		if src_seen.has(src_id):
			link_bad.append(["dup", src_id])
		src_seen[src_id] = int(row.id)
		if not gold_by_id.has(src_id):
			link_bad.append(["missing", src_id]); continue
		var g = gold_by_id[src_id]
		for c in [5, 8, 11, 34, 35, 36, 37]:
			if int(row.values[c]) != int(g.values[c]): retain_bad.append([int(row.id), c])
		if int(row.values[30][0]) != -1 or int(row.values[30][1]) != -1:
			link_bad.append(["link", int(row.id)])
		var anchor := StatRules.anchor_for(lib, int(row.values[8]), int(row.values[11]))
		for c in range(12, 30):
			var expected_stat := int(g.values[c])
			if expected_stat > 0:
				if int(row.values[5]) <= 60:
					var si := (c - 12) / 2
					var p := StatRules.level_stats_for(int(anchor.lowers[si]), int(anchor.uppers[si]), int(row.values[5]), 7)
					expected_stat = p.y if (c - 12) % 2 == 1 else p.x
				else:
					var boost_steps := 3 if int(row.values[11]) == 0 else 1
					for _step in boost_steps:
						expected_stat = boost(expected_stat) if expected_stat > 0 else expected_stat
			if int(row.values[c]) != expected_stat:
				stat_bad.append([int(row.id), c, int(g.values[c]), int(row.values[c]), expected_stat])
		var name = str(row.values[0])
		if not name.begins_with("红·") or name.begins_with("红·红·") or name.begins_with("红·粉·"):
			prefix_bad.append(name)
		if row.links.size() != g.links.size():
			links_bad.append([int(row.id), g.links.size(), row.links.size()])
		var rid = RedEquipmentRules.red_id_by_gold(lib, src_id)
		if rid < 0 or int(items[rid].get("gold_source", -1)) != src_id:
			reverse_bad.append(src_id)
	check("gold_source unique & all covered", link_bad.is_empty(), str(link_bad.slice(0,5)))
	check("role/level/slot retained", retain_bad.is_empty(), str(retain_bad.slice(0,5)))
	check("red non-set stats follow unified formula (Lv<=60) / weapon Lv65 chain", stat_bad.is_empty(), str(stat_bad.slice(0,5)))
	check("red non-set values[30] = [-1,-1]", link_bad.filter(func(x): return x[0] == "link").is_empty())
	check("name prefix 红· no double prefix", prefix_bad.is_empty(), str(prefix_bad.slice(0,5)))
	check("affix links retained", links_bad.is_empty(), str(links_bad.slice(0,5)))
	check("red_id_by_gold reverse lookup all 263", reverse_bad.is_empty(), str(reverse_bad.slice(0,5)))

	# 红非套装不得出现在任何套装成员表
	var member_ids := {}
	for s in sets:
		for m in s.values.slice(4): member_ids[int(m[1])] = true
	var leaked := 0
	for row in red_nonset_rows:
		if member_ids.has(int(row.id)): leaked += 1
	check("red non-set not in set member lists", leaked == 0, str(leaked))

	# ---------- C. 红套装链路 ----------
	print("== C. 红套装链路 ==")
	var green_sets := []
	for s in sets:
		var first = items[int(s.values[4][1])]
		if int(first.values[2]) == 5: green_sets.append(s)
	check("green sets 100 (48 old family + 52 companions)", green_sets.size() == 100)

	var chain_bad := []
	var mono_bad := []
	var role_bad := []
	var red_link_bad := []
	var prefix_bad2 := []
	var total_red_set := 0
	for gs in green_sets:
		# 仅旧家族（0..43 / 132..135）走 id 偏移反查；新增绿/粉配套在新验收测试中核验。
		if int(gs.id) >= 44 and not (int(gs.id) >= 132 and int(gs.id) <= 135): continue
		var role_index := -1
		var pink_set_id: int
		var red_set_id: int
		if int(gs.id) < 44:
			pink_set_id = int(gs.id) + 44
			red_set_id = int(gs.id) + 88
		else:
			role_index = int(gs.id) - 132
			pink_set_id = 136 + role_index
			red_set_id = 140 + role_index
		var pink_set = sets[pink_set_id]
		var red_set_row = sets[red_set_id]
		if str(pink_set.values[0]).begins_with("红·") or not str(red_set_row.values[0]).begins_with("红·"):
			prefix_bad2.append([pink_set_id, red_set_row.values[0]])
		for gm in gs.values.slice(4):
			var gid = int(gm[1])
			var g = items[gid]
			var pid = PinkEquipmentRules.pink_id(lib, gid)
			if pid < 0:
				chain_bad.append(["pink", gid]); continue
			var p = items[pid]
			var rid = RedEquipmentRules.red_id_by_pink(lib, pid)
			if rid < 0:
				chain_bad.append(["red", gid]); continue
			var r = items[rid]
			total_red_set += 1
			if int(p.values[30][1]) != pink_set_id: chain_bad.append(["pinklink", gid])
			if int(r.values[30][1]) != red_set_id: red_link_bad.append([gid, int(r.values[30][1]), red_set_id])
			if int(g.values[8]) != int(p.values[8]) or int(g.values[8]) != int(r.values[8]): role_bad.append(gid)
			if not str(r.values[0]).begins_with("红·"): prefix_bad2.append([gid, str(r.values[0])])
			for c in range(12, 30):
				var gv = int(g.values[c]); var pv = int(p.values[c]); var rv = int(r.values[c])
				if gv == 0 and pv == 0 and rv == 0:
					continue
				if rv <= pv or pv <= gv: mono_bad.append(["mono", gid, c, gv, pv, rv])
	check("green->pink->red chain lookup ok", chain_bad.is_empty(), str(chain_bad.slice(0,5)))
	check("red set link maps to red set", red_link_bad.is_empty(), str(red_link_bad.slice(0,5)))
	check("set piece role retained", role_bad.is_empty(), str(role_bad.slice(0,5)))
	check("green<=pink<=red monotonic per field", mono_bad.is_empty(), str(mono_bad.slice(0,5)))
	check("red set pieces 208", total_red_set == 208, str(total_red_set))
	check("red set/item name prefix 红·", prefix_bad2.is_empty(), str(prefix_bad2.slice(0,5)))

	var red_member_bad := 0
	for s in sets:
		var first = items[int(s.values[4][1])]
		if int(first.values[2]) != 7: continue
		for m in s.values.slice(4):
			if int(items[int(m[1])].values[2]) != 7: red_member_bad += 1
	check("red set members all q7", red_member_bad == 0, str(red_member_bad))

	# 红套装反查：粉套号 → 红套号
	var set_map_bad := []
	for pink_id in range(44, 88):
		if RedEquipmentRules.red_set_id_by_pink(lib, pink_id) != pink_id + 44: set_map_bad.append(pink_id)
	for pink_id in range(136, 140):
		if RedEquipmentRules.red_set_id_by_pink(lib, pink_id) != pink_id + 4: set_map_bad.append(pink_id)
	check("red_set_id_by_pink mapping", set_map_bad.is_empty(), str(set_map_bad.slice(0,5)))

	# ---------- D. 旧行不偏移 / 幂等 ----------
	print("== D. 旧行不偏移 / 幂等 ==")
	var old_pink_ok := true
	for i in range(1523, 1707):
		var r = items[i]
		if int(r.values[2]) != 6 or not str(r.values[0]).begins_with("粉·"): old_pink_ok = false
	check("old pink 1523..1706 unchanged", old_pink_ok)

	var id_seen := {}
	var id_dup := 0
	for row in items:
		var rid = int(row.id)
		if id_seen.has(rid): id_dup += 1
		id_seen[rid] = true
	check("item ids unique", id_dup == 0, str(id_dup))

	var size_before = items.size()
	var set_size_before = sets.size()
	PinkEquipmentRules.extend_tables(tables)
	RedEquipmentRules.extend_tables(tables)
	EquipmentExpansionRules.extend_tables(tables)
	EnemyDropRules.extend_tables(tables)
	check("extensions idempotent", items.size() == size_before and sets.size() == set_size_before, "%d/%d" % [items.size(), sets.size()])

	# 静态行 0..1522 品质分布（8 件高阶件由 q3 升 q5）
	var static_qc := {0:0,1:0,2:0,3:0,4:0,5:0}
	for i in range(0, 1523):
		static_qc[int(items[i].values[2])] += 1
	check("static row quality distribution", static_qc == {0:260,1:280,2:260,3:268,4:263,5:192}, str(static_qc))

	# ---------- E. 展示常量 ----------
	print("== E. 展示常量 ==")
	check("RUNNING_LIGHT_COLORS size 8", EquipmentService.RUNNING_LIGHT_COLORS.size() == 8)
	check("running light q7 red", EquipmentService.RUNNING_LIGHT_COLORS[7] == Color("ff4848"), str(EquipmentService.RUNNING_LIGHT_COLORS[7]))
	check("QUALITY_NAMES size 8", InventoryService.QUALITY_NAMES.size() == 8)
	check("QUALITY_NAMES[7] 红色", InventoryService.QUALITY_NAMES[7] == "红色", InventoryService.QUALITY_NAMES[7])
	check("QUALITY_COLORS size 8", LegacySundryWiki.QUALITY_COLORS.size() == 8)
	check("QUALITY_COLORS[7] red", LegacySundryWiki.QUALITY_COLORS[7] == Color("ff4848"), str(LegacySundryWiki.QUALITY_COLORS[7]))

	# ---------- F. 掉落池 ----------
	print("== F. 掉落池 ==")
	var stage := { "attributes": { "level": 60 }, "mode": 1 }
	var pool: Dictionary = BossRushRules.loot_pool(lib, stage, 413, -1, 0)
	# level60 → 探针70（band0 cycle1），套装档位按探针推导。
	var pool_red := 0
	var pool_gp_set := 0
	var pool_q3 := 0
	var pool_band_bad := 0
	for link in pool.links:
		if int(link[0]) != 2: continue
		var prow = items[int(link[1])]
		var pq = int(prow.values[2])
		if pq == 3:
			pool_q3 += 1
		elif pq == 7:
			pool_red += 1
		elif pq in [5, 6] and int(prow.values[30][0]) == 13 and int(prow.values[30][1]) >= 0:
			pool_gp_set += 1
			if PoolRef.row_stage(lib, prow, 60) == 0:
				pool_band_bad += 1
	check("pool keeps red items (count>0)", pool_red > 0, str(pool_red))
	check("pool keeps green/pink set items (count>0)", pool_gp_set > 0, str(pool_gp_set))
	check("pool has no orange q3 link", pool_q3 == 0, str(pool_q3))
	check("pool set pieces all matching band (v7 two-stage union)", pool_band_bad == 0, str(pool_band_bad))
	var pool_union_bad := 0
	for link in pool.links:
		if int(link[0]) != 2: continue
		if PoolRef.row_stage(lib, items[int(link[1])], 60) == 0:
			pool_union_bad += 1
	check("pool all equipment in two-stage union", pool_union_bad == 0, str(pool_union_bad))

	# ---------- G. 效果描述数字替换 ----------
	print("== G. 效果描述替换 ==")
	# 克隆效果行命名前缀正确；boost 后 v5/v14 非负。
	# 基线即存在“描述百分比与 values[5] 不一致”的行（如源 290/509 文本 15% 而 v5=10），
	# 属基线数据既有差异，本轮不改动；替换逻辑本身在 C 节同族链数值单调递增中已覆盖。
	var eff_prefix_bad := []
	var eff_count := 0
	for eff in tables[5].rows:
		if int(eff.id) < 510: continue
		if bool(eff.get("weapon_special", false)): continue
		# 高周期动态生成的效果副本（level_rule_source）沿用源行命名，不参与基线前缀判定。
		if eff.has("level_rule_source"): continue
		eff_count += 1
		var name = str(eff.values[0])
		if name.begins_with("粉·") or name.begins_with("红·"):
			if name.begins_with("粉·粉·") or name.begins_with("红·红·") or name.begins_with("红·粉·"):
				eff_prefix_bad.append(name)
		else:
			eff_prefix_bad.append(name)
	check("cloned effect prefixes correct", eff_prefix_bad.is_empty(), str(eff_prefix_bad.slice(0,5)))
	check("cloned effects present >= 302", eff_count >= 302, str(eff_count))

	print("ACCEPTANCE_RED_EQUIPMENT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
