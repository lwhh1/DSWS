extends SceneTree
## Task B 独立审计探针：直接加载运行时表逐项核对套装矩阵 / 8件套 / 表5控制行 / 复制幂等与放大 / 规则消费链路。

var failed := 0
var passed := 0
const STATIC_TABLE5_ROWS := 510

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var tables: Array = lib.tables
	var items: Array = tables[2].rows
	var sets: Array = tables[13].rows

	# ---- A. 基线行数与品质分布 ----
	print("== A. baseline ==")
	check("table2 size 2218", items.size() == 2218, str(items.size()))
	var qc := {}
	for row in items:
		var q = int(row.values[2])
		qc[q] = int(qc.get(q, 0)) + 1
	print("quality counts: ", qc)
	check("sets size 144", sets.size() == 144, str(sets.size()))

	# ---- B. 逐套矩阵：品质/职业/成员一致 ----
	print("== B. per-set matrix ==")
	var role_green := { 0 : 0 , 1 : 0 , 2 : 0 , 3 : 0 }
	var set_info := {}
	var bad_quality := 0
	var bad_level := 0
	for set_id in sets.size():
		var row = sets[set_id]
		var members: Array = row.values.slice(4)
		if members.is_empty():
			check("set %d has members" % set_id, false)
			continue
		var first = items[int(members[0][1])]
		var q = int(first.values[2])
		var role = int(first.values[8])
		set_info[set_id] = { "q" : q , "role" : role , "name" : str(row.values[0]) , "members" : members }
		if q == 5:
			role_green[role] += 1
		for m in members:
			var it = items[int(m[1])]
			if int(it.values[2]) != q or int(it.values[8]) != role:
				bad_quality += 1
			if int(it.values[5]) <= 0:
				bad_level += 1
	print("role green counts: ", role_green)
	check("all members share quality/role", bad_quality == 0, str(bad_quality))
	check("all members have positive required level", bad_level == 0, str(bad_level))
	check("each role 12 green sets", role_green[0] == 12 and role_green[1] == 12 and role_green[2] == 12 and role_green[3] == 12)
	var q5 := 0; var q6 := 0; var q7 := 0
	for sid in set_info:
		match int(set_info[sid].q):
			5: q5 += 1
			6: q6 += 1
			7: q7 += 1
	check("48 green / 48 pink / 48 red", q5 == 48 and q6 == 48 and q7 == 48, "g%d p%d r%d" % [q5, q6, q7])

	# ---- C. 表5 孤儿控制行 332..376：类型集合与字段有效性 ----
	print("== C. control rows ==")
	var expected_types := [ 21 , 22 , 23 , 24 , 25 , 26 , 27 , 28 , 39 ]
	var type_bad := 0
	var field_bad := 0
	for tier_base in [ 332 , 350 , 368 ]:
		var seen := {}
		for i in 9:
			var row = tables[5].rows[tier_base + i]
			var t = int(row.values[4])
			seen[t] = true
			if int(row.values[3]) <= 0: field_bad += 1
			var max_dur = int(CombatControlRules.MAX_DURATION.get(t, 99999))
			if int(row.values[6]) < 0 or int(row.values[6]) > max_dur: field_bad += 1
			var max_str = int(CombatControlRules.MAX_STRENGTH.get(t, 99999))
			if int(row.values[7]) < 0 or int(row.values[7]) > max_str: field_bad += 1
		for et in expected_types:
			if not seen.has(et): type_bad += 1
	print("static control block type set ok: ", type_bad == 0)
	check("control block has all 9 types per tier", type_bad == 0, str(type_bad))
	check("control row chance/duration/strength fields valid", field_bad == 0, str(field_bad))
	for i in 9:
		var r = tables[5].rows[332 + i]
		print("  L1 row", 332 + i, " type=", r.values[4], " chance=", r.values[3], " dur=", r.values[6], " str=", r.values[7], " interval=", r.values[8])

	# ---- D. 每套 2 件组恰好 1 个控制；等级档/类型正确；无重复 ----
	print("== D. injection per set ==")
	var control_bad := 0
	var tier_bad := 0
	var dup_bad := 0
	for set_id in sets.size():
		var row = sets[set_id]
		var link = row.values[1]
		if int(link[0]) != 21 or int(link[1]) < 0:
			control_bad += 1
			continue
		var group = tables[21].rows[int(link[1])]
		var controls := []
		var eff_seen := {}
		for existing in group.links:
			if int(existing[0]) != 5: continue
			var eid = int(existing[1])
			if eff_seen.has(eid): dup_bad += 1
			eff_seen[eid] = true
			if eid >= 332 and eid <= 376:
				controls.append(eid)
		if controls.size() != 1:
			control_bad += 1
			print("  set", set_id, "controls=", controls)
		if controls.size() > 1:
			dup_bad += 1
		if controls.size() == 1:
			var cid = controls[0]
			var q = int(set_info[set_id].q)
			var ok_tier = (q == 5 and cid >= 332 and cid <= 340) or (q == 6 and cid >= 350 and cid <= 358) or (q == 7 and cid >= 368 and cid <= 376)
			if not ok_tier: tier_bad += 1
			# 观察项（不作为断言）：静态孤儿块偏移 7=定身39、偏移 8=混乱28，与规范文档列举顺序相反；
			# 按硬约束不改动既有行映射，仅记录实际绑定类型，待需求方确认后再定。
			if q == 5:
				print("  observe set", set_id, "control row=", cid, "type=", tables[5].rows[cid].values[4])
	check("each set exactly one control special skill", control_bad == 0, str(control_bad))
	check("control tier green1/pink3/red5 by quality", tier_bad == 0, str(tier_bad))
	check("no duplicate effect id in any group", dup_bad == 0, str(dup_bad))

	# ---- E. 同套三色共用控制类型 ----
	print("== E. family same control type ==")
	var family_bad := 0
	var family_pairs := []
	for g in 44:
		family_pairs.append([ g , g + 44 , g + 88 ])
	for i in 4:
		family_pairs.append([ 132 + i , 136 + i , 140 + i ])
	for trio in family_pairs:
		var types := []
		for sid in trio:
			var gr = tables[21].rows[int(sets[sid].values[1][1])]
			var found := -1
			for l in gr.links:
				if int(l[0]) == 5 and int(l[1]) >= 332 and int(l[1]) <= 376:
					found = int(tables[5].rows[int(l[1])].values[4])
			types.append(found)
		if types[0] != types[1] or types[0] != types[2]:
			family_bad += 1
			print("  family", trio, "types=", types)
	check("green/pink/red family share same control type", family_bad == 0, str(family_bad))

	# ---- F. 8 件套：8 成员、无悬空/重复/错链接 ----
	print("== F. eight-piece sets ==")
	var eight_bad := 0
	for base_id in [ 20 , 21 , 32 , 43 ]:
		for off in [ 0 , 44 , 88 ]:
			var sid = base_id + off
			var row = sets[sid]
			var members: Array = row.values.slice(4)
			if members.size() != 8:
				eight_bad += 1
				print("  set", sid, "members=", members.size())
			var seen := {}
			for m in members:
				var mid = int(m[1])
				if mid < 0 or mid >= items.size():
					eight_bad += 1
					continue
				if seen.has(mid):
					eight_bad += 1
					print("  dup member", mid, "set", sid)
				seen[mid] = true
				var it = items[mid]
				if int(it.values[30][1]) != sid:
					eight_bad += 1
					print("  backlink mismatch", mid, "set", sid, "link", it.values[30])
	check("eight-piece 8 members, no dup/dangle, backlink correct", eight_bad == 0, str(eight_bad))

	# ---- G. 原 q3 橙 8 件：保留原 ID、改绿、粉红副本补齐 ----
	print("== G. original q3 high pieces ==")
	var extra_bad := 0
	for source_id in [ 1139 , 1140 , 1141 , 1142 , 1519 , 1520 , 1521 , 1522 ]:
		var green = items[source_id]
		if int(green.values[2]) != 5:
			extra_bad += 1
			print("  original id", source_id, "quality", green.values[2])
		var green_set = int(green.values[30][1])
		var pink_copy := -1
		var red_copy := -1
		for row in items:
			if int(row.get("green_source", -1)) == source_id:
				if int(row.values[2]) == 6: pink_copy = int(row.id)
				elif int(row.values[2]) == 7: red_copy = int(row.id)
		if pink_copy < 0 or red_copy < 0:
			extra_bad += 1
			print("  missing pink/red for", source_id, pink_copy, red_copy)
		else:
			if int(items[pink_copy].values[30][1]) != green_set + 44: extra_bad += 1
			if int(items[red_copy].values[30][1]) != green_set + 88: extra_bad += 1
	check("original 8 orange ids kept, turned green, pink/red copies linked", extra_bad == 0, str(extra_bad))

	# ---- H. 表21/表5 复制：粉红套装效果组指向复制行；数值放大 ----
	print("== H. copied table21/table5 ==")
	var copy_bad := 0
	var boost_bad := 0
	for g in 44:
		var pink = g + 44
		var p_group = tables[21].rows[int(sets[pink].values[1][1])]
		for l in p_group.links:
			if int(l[0]) != 5: continue
			var pid = int(l[1])
			if pid >= 332 and pid <= 376: continue
			if pid < STATIC_TABLE5_ROWS: copy_bad += 1
	for g in 44:
		var red = g + 88
		var r_group = tables[21].rows[int(sets[red].values[1][1])]
		for l in r_group.links:
			if int(l[0]) != 5: continue
			var pid = int(l[1])
			if pid >= 332 and pid <= 376: continue
			if pid < STATIC_TABLE5_ROWS: copy_bad += 1
	var sample_green := [ 650 , 1133 , 1513 , 1139 , 1519 ]
	for sample in sample_green:
		var pink_id = PinkEquipmentRules.pink_id(lib, int(sample))
		if pink_id < 0:
			boost_bad += 1
			continue
		var red_id = RedEquipmentRules.red_id_by_pink(lib, pink_id)
		if red_id < 0:
			boost_bad += 1
			continue
		var green_row = items[int(sample)]
		for col in range(12, 30):
			var gv = int(green_row.values[col])
			var pv = int(items[pink_id].values[col])
			var rv = int(items[red_id].values[col])
			var exp_p = EquipmentExpansionRules.boost(gv) if gv > 0 else gv
			var exp_r = RedEquipmentRules.boost(pv) if pv > 0 else pv
			if pv != exp_p or rv != exp_r:
				boost_bad += 1
	check("pink/red set groups link copied table5 rows", copy_bad == 0, str(copy_bad))
	check("green->pink->red stats x1.15 each step", boost_bad == 0, str(boost_bad))

	# ---- I. 幂等性：重复调用不重复追加 ----
	print("== I. idempotence ==")
	var n2 = items.size()
	var n13 = sets.size()
	var n21 = tables[21].rows.size()
	var n5 = tables[5].rows.size()
	PinkEquipmentRules.extend_tables(tables)
	RedEquipmentRules.extend_tables(tables)
	EquipmentExpansionRules.extend_tables(tables)
	EnemyDropRules.extend_tables(tables)
	check("extensions idempotent row counts", items.size() == n2 and sets.size() == n13 and tables[21].rows.size() == n21 and tables[5].rows.size() == n5,
		"%d/%d/%d/%d" % [items.size(), sets.size(), tables[21].rows.size(), tables[5].rows.size()])

	# ---- J. 规则消费链路：2/3/4 件档 + 8 件不越界；控制行进 equipped_effects 且 configure_stats 可消费 ----
	print("== J. rule consumption ==")
	var consume_bad := 0
	var eight_members: Array = sets[20].values.slice(4)
	var eight_pair: Array = []
	for m in eight_members.slice(0, 2): eight_pair.append({ "id" : int(m[1]) })
	var eight_effects = EquipmentRules.active_suit_effects(lib, eight_pair)
	var set20_control = -1
	for m in eight_members.slice(0, 2):
		var gr = tables[21].rows[int(sets[20].values[1][1])]
		for l in gr.links:
			if int(l[0]) == 5 and int(l[1]) >= 332 and int(l[1]) <= 376: set20_control = int(l[1])
	if not eight_effects.has(set20_control): consume_bad += 1
	var eight_all: Array = []
	for m in eight_members: eight_all.append({ "id" : int(m[1]) })
	var eight_all_effects = EquipmentRules.active_suit_effects(lib, eight_all)
	if eight_all_effects.size() == 0: consume_bad += 1
	var three: Array = []
	for m in eight_members.slice(0, 3): three.append({ "id" : int(m[1]) })
	var four: Array = []
	for m in eight_members.slice(0, 4): four.append({ "id" : int(m[1]) })
	var eff3 = EquipmentRules.active_suit_effects(lib, three)
	var eff4 = EquipmentRules.active_suit_effects(lib, four)
	if eff3.size() < eight_effects.size(): consume_bad += 1
	if eff4.size() < eff3.size(): consume_bad += 1
	var merged = EquipmentRules.equipped_effects(lib, eight_pair)
	var stats := {}
	CombatControlRules.configure_stats(stats, merged)
	var attacks: Array = stats.get("control_attacks", [])
	if attacks.is_empty(): consume_bad += 1
	check("active/equipped effects + configure_stats consume control rows", consume_bad == 0, str(consume_bad))

	# ---- K. 表13/表21 链接完整性：所有套装档位组、组内效果链接均存在 ----
	print("== K. link integrity ==")
	var bad_group := 0
	var bad_eff := 0
	for sid in sets.size():
		var row = sets[sid]
		for slot in range(1, 4):
			var link: Array = row.values[slot]
			if int(link[0]) != 21: continue
			var gid = int(link[1])
			if gid < 0 or gid >= tables[21].rows.size():
				bad_group += 1
				continue
			var group = tables[21].rows[gid]
			for l in group.links:
				if int(l[0]) == 5:
					var eid = int(l[1])
					if eid < 0 or eid >= tables[5].rows.size(): bad_eff += 1
	check("all suit group links valid", bad_group == 0, str(bad_group))
	check("all group effect links valid", bad_eff == 0, str(bad_eff))

	print("PROBE_B_AUDIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
