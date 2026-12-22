extends SceneTree

## 任务C 验收：斗神连战掉落 / 职业权重过滤 / 未拥有优先 / 掉率文案 / 全路径 owned 传递。
## 口径修正说明：本测试对应的实现已从“只掉本职业”改为“条件于装备掉落时，
## 本职业 1/2、其余三职业各 1/6”；职业权重只作用于装备职业选择，不乘到品质/类别掉率上。

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var items: Array = lib.tables[2].rows

	print("== A 掉率常量/类别概率不漂移（橙装 q3 已移除） ==")
	check("DROP_CATEGORIES = [5,6,14,4,7]", BossRushRules.DROP_CATEGORIES == [5, 6, 14, 4, 7])
	var dp: Array = BossRushRules.DROP_PERCENTAGES
	var sp: Array = BossRushRules.SINGLE_DROP_PERCENTAGES
	check("多人概率长度5 合计100", dp.size() == 5 and absf(dp.reduce(func(a, b): return a + b) - 100.0) < 0.001)
	check("单人概率长度5 合计100", sp.size() == 5 and absf(sp.reduce(func(a, b): return a + b) - 100.0) < 0.001)
	check("多人权重合计400", BossRushRules.DROP_WEIGHTS.reduce(func(a, b): return a + b) == 400)
	check("单人权重合计400", BossRushRules.SINGLE_DROP_WEIGHTS.reduce(func(a, b): return a + b) == 400)
	check("多人 绿20 粉15 碎片35 金20 红10", dp == [20, 15, 35, 20, 10])
	check("单人 绿20.25 粉13.25 碎片36 金20.25 红10.25", sp == [20.25, 13.25, 36.0, 20.25, 10.25])
	# 类别频率与权重一致（大样本），确认职业权重没有被重复加权到类别掉率上；橙装(q3)命中恒为 0。
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var cat_count := { 5: 0, 6: 0, 14: 0, 4: 0, 7: 0 }
	var N := 60000
	for i in N:
		var c = BossRushRules.category(rng.randi_range(0, BossRushRules.DROP_WEIGHT_SUM - 1), 1)
		cat_count[c] = int(cat_count.get(c, 0)) + 1
	var cat_drift_ok := true
	for i in 5:
		var cat = BossRushRules.DROP_CATEGORIES[i]
		var expect = float(BossRushRules.DROP_WEIGHTS[i]) / float(BossRushRules.DROP_WEIGHT_SUM)
		var actual = float(cat_count[cat]) / float(N)
		if absf(actual - expect) > 0.02:
			cat_drift_ok = false
	check("多人类别频率与权重一致（容差2%）", cat_drift_ok)
	check("多人采样橙装(q3)命中为0", cat_count.get(3, 0) == 0)
	var cat_s := { 5: 0, 6: 0, 14: 0, 4: 0, 7: 0 }
	for i in N:
		var c = BossRushRules.category(rng.randi_range(0, BossRushRules.DROP_WEIGHT_SUM - 1), 0)
		cat_s[c] = int(cat_s.get(c, 0)) + 1
	var sdrift := true
	for i in 5:
		var cat = BossRushRules.DROP_CATEGORIES[i]
		var expect = float(BossRushRules.SINGLE_DROP_WEIGHTS[i]) / float(BossRushRules.DROP_WEIGHT_SUM)
		if absf(float(cat_s[cat]) / float(N) - expect) > 0.02:
			sdrift = false
	check("单人类别频率与权重一致（容差2%）", sdrift)
	check("单人采样橙装(q3)命中为0", cat_s.get(3, 0) == 0)

	print("== B 池构成/去重/等级窗口/无橙装 ==")
	for level in [10, 30, 60]:
		var stage := { "attributes": { "level": level }, "mode": 1 }
		var pool: Dictionary = BossRushRules.loot_pool(lib, stage, 413, -1, 0)
		var seen := { }
		var dup := false
		var pool_ids := { }
		for link in pool.links:
			if int(link[0]) != 2:
				continue
			var k = int(link[1])
			if seen.has(k):
				dup = true
			seen[k] = true
			pool_ids[k] = true
		check("level %d 池无重复表2行" % level, not dup)
		# 怪物掉落按下一档探针 L+10 取目标区间；tier/band/cycle 由探针推导。
		var target := LootPoolRules.monster_drop_target(level)
		var tier := int(target.tier)
		var band := int(target.band)
		var q3_bad: Array = []
		var window_bad: Array = []
		var band_bad: Array = []
		for row in items:
			if not pool_ids.has(int(row.id)):
				continue
			var v: Array = row.values
			var q = int(v[2])
			var lvl = int(v[5])
			var is_set = int(v[30][0]) == 13 and int(v[30][1]) >= 0
			if q == 3:
				q3_bad.append(int(row.id))
			elif is_set:
				if BossRushRules.row_set_band(lib, row) != band:
					band_bad.append(int(row.id))
			elif q == 4:
				if not (lvl > tier - 10 and lvl <= tier):
					window_bad.append(int(row.id))
		check("level %d 池内无橙装(q3)" % level, q3_bad.is_empty(), str(q3_bad.size()))
		check("level %d 套装件档位 band%d" % [level, band], band_bad.is_empty(), str(band_bad.size()))
		check("level %d 金装散件按等级窗口裁切" % level, window_bad.is_empty(), str(window_bad.size()))

	print("== C 装备职业条件分布 1/2 + 1/6×3 ==")
	var stage60 := { "id": 1, "kind": BossRushRules.KIND, "mode": 1, "round": 0, "rounds": [[0]],
		"attributes": { "hero": 0, "level": 60, "equipment": [], "equipped": {}, "souls": {}, "active_soul": -1 } }
	var pool60: Dictionary = BossRushRules.loot_pool(lib, stage60, 413, -1, 0)
	for role in 4:
		var r2 := RandomNumberGenerator.new()
		r2.seed = 20261221 + role
		var role_hits := { 0: 0, 1: 0, 2: 0, 3: 0 }
		var equip_n := 0
		for draw in 20000:
			var item: Dictionary = BossRushRules.select_good(lib, stage60, pool60, role, false, r2, {})
			if item.is_empty() or int(item.table) != 2:
				continue
			var row: Dictionary = items[int(item.item)]
			var q = int(row.values[2])
			if q not in [5, 6, 7]:
				continue
			equip_n += 1
			role_hits[int(row.values[8])] = int(role_hits.get(int(row.values[8]), 0)) + 1
		var own_share = float(role_hits[role]) / float(equip_n) if equip_n > 0 else 0.0
		var dist_ok := equip_n > 500 and own_share >= 0.42 and own_share <= 0.58
		for r in 4:
			if r == role:
				continue
			var share = float(role_hits[r]) / float(equip_n)
			if share < 0.10 or share > 0.24:
				dist_ok = false
		check("role %d 装备职业分布 本职业~1/2 其余~1/6" % role, dist_ok, "own=%.2f n=%d" % [own_share, equip_n])
	# 单职业可用池：候选只含某一职业，需按可用职业归一化，结果不得崩、不得抽到不存在的职业。
	var single_links: Array = []
	for row in items:
		var sv: Array = row.values
		if int(sv[2]) in [5, 6, 7] and int(sv[8]) == 1:
			single_links.append([2, int(row.id)])
	var single_pool := { "links": single_links }
	var rs := RandomNumberGenerator.new()
	rs.seed = 202612211
	var single_ok := true
	var single_n := 0
	for draw in 3000:
		var sit: Dictionary = BossRushRules.select_good(lib, stage60, single_pool, 0, false, rs, {})
		if sit.is_empty() or int(sit.table) != 2:
			continue
		var srow: Dictionary = items[int(sit.item)]
		if int(srow.values[2]) in [5, 6, 7]:
			single_n += 1
			if int(srow.values[8]) != 1:
				single_ok = false
	check("单职业池按可用职业归一化（样本%d）" % single_n, single_ok and single_n > 0)

	print("== D 未拥有优先 / 全拥有回退 / 旧存档边界 ==")
	var synth := { "equipment": [{ "id": 650, "uid": 1 }], "storage_equipment": [{ "id": 651, "uid": 2 }], "pouch_equipment": [{ "id": 652, "uid": 3 }] }
	var owned_sample = BossRushRules.owned_item_ids(synth)
	check("owned 扫描背包/仓库/口袋三处", owned_sample.has(650) and owned_sample.has(651) and owned_sample.has(652))
	var empty_o = BossRushRules.owned_item_ids({})
	check("owned 空存档返回空集", empty_o is Dictionary and empty_o.is_empty())
	# 预填本职业 q5 若干件：未集齐前该职业 q5 只出未拥有。
	var role0 := 0
	var pre := {}
	var pre_list: Array = []
	for row in items:
		var v: Array = row.values
		if int(v[2]) == 5 and int(v[8]) == role0 and int(v[30][0]) == 13:
			pre[int(row.id)] = true
			pre_list.append(int(row.id))
			if pre_list.size() >= 6:
				break
	var r3 := RandomNumberGenerator.new()
	r3.seed = 777
	var pref_ok := true
	var pref_tested := 0
	for draw in 4000:
		var item: Dictionary = BossRushRules.select_good(lib, stage60, pool60, role0, false, r3, pre)
		if item.is_empty() or int(item.table) != 2:
			continue
		var row: Dictionary = items[int(item.item)]
		if int(row.values[2]) == 5:
			if pre.has(int(item.item)):
				pref_ok = false
			pref_tested += 1
	check("未集齐前 q5 只出未拥有（样本%d）" % pref_tested, pref_ok and pref_tested > 0)
	# 全拥有回退普通随机不崩。
	var all_owned := {}
	for row in items:
		var v: Array = row.values
		if int(v[2]) in [5, 6, 7] and int(v[8]) == role0:
			all_owned[int(row.id)] = true
	var r4 := RandomNumberGenerator.new()
	r4.seed = 42
	var fallback_ok := true
	for draw in 200:
		var item: Dictionary = BossRushRules.select_good(lib, stage60, pool60, role0, false, r4, all_owned)
		if not (item is Dictionary):
			fallback_ok = false
	check("全拥有后回退普通随机不崩", fallback_ok)

	print("== E 结算路径 owned 传递与同批去重 ==")
	var sr := FileAccess.get_file_as_string("res://domain/settlement_rules.gd")
	var ca := FileAccess.get_file_as_string("res://presentation/combat_arena.gd")
	check("结算规则 select_good 调用传入 owned", sr.contains("BossRushRules . select_good") and sr.contains("owned"))
	check("战斗 Arena select_good 调用传入 owned", ca.contains("owned"))
	var base_state := ProfileService.new_hero(lib, 0, "测试")
	base_state.erase("active_stage")
	base_state.ingots = 10000
	# 同批多箱（all）装备不重复：去重判定只在同一批（同一次 plan 调用）内进行。
	var dup := false
	var tested := 0
	for seed in range(1, 500):
		var state := base_state.duplicate(true)
		state["active_stage"] = stage60.duplicate(true)
		state["settlement"] = {
			"stage": 1, "scene": BossRushRules.SCENE, "hp_percent": 100, "combo": 0, "hits": 0,
			"rng_state": str(seed), "opened": {}, "paid": false, "closed": false,
			"kind": BossRushRules.KIND, "origin_stage": stage60.duplicate(true), "departed": true }
		var result := SettlementRules.plan(lib, state, "all")
		if not bool(result.get("ok", false)):
			continue
		tested += 1
		var batch_q2 := {}
		for awarded in result.get("awarded", []):
			var reward: Dictionary = awarded.get("reward", {})
			if int(reward.get("table", -1)) == 2:
				if batch_q2.has(int(reward.item)):
					dup = true
				batch_q2[int(reward.item)] = true
	check("结算 all 路径可开出装备（样本%d）" % tested, tested > 0)
	check("结算同批装备不重复", not dup)
	# 结算未拥有优先：把一件本职业套装件预填进背包，结算开出的装备不得是该已拥有件。
	var owned_piece: int = pre_list[0]
	PurchaseService.grant(base_state, [QuestRules.reward(lib, 2, owned_piece)], lib, 1)
	var pre_owned := BossRushRules.owned_item_ids(base_state)
	check("预填已拥有件进入 owned 集合", pre_owned.has(owned_piece))
	var settle_pref_ok := true
	var pref_samples := 0
	for seed in range(1, 500):
		var state := base_state.duplicate(true)
		state["active_stage"] = stage60.duplicate(true)
		state["settlement"] = {
			"stage": 1, "scene": BossRushRules.SCENE, "hp_percent": 100, "combo": 0, "hits": 0,
			"rng_state": str(seed), "opened": {}, "paid": false, "closed": false,
			"kind": BossRushRules.KIND, "origin_stage": stage60.duplicate(true), "departed": true }
		var result := SettlementRules.plan(lib, state, "open", SettlementRules.SPECIAL)
		if not bool(result.get("ok", false)):
			continue
		for awarded in result.get("awarded", []):
			var reward: Dictionary = awarded.get("reward", {})
			if int(reward.get("table", -1)) == 2:
				if pre_owned.has(int(reward.item)):
					settle_pref_ok = false
				pref_samples += 1
	check("结算路径未拥有优先（样本%d）" % pref_samples, settle_pref_ok)

	print("== F 掉率文案对账 ==")
	var gfd := FileAccess.get_file_as_string("res://presentation/legacy_god_fight.gd")
	check("UI 文案由 BossRushRules.drop_text 同源生成", gfd.contains("BossRushRules . drop_text ( mode )"))
	check("UI 源码无橙装文字", not gfd.contains("橙装"))
	var text0 := BossRushRules.drop_text(0)
	var text1 := BossRushRules.drop_text(1)
	check("单人文案与单人权重/百分比一致", text0 == "绿装20.25% · 粉装13.25% · 碎片36% · 金装20.25% · 红装10.25%", text0)
	check("多人文案与多人权重/百分比一致", text1 == "绿装20% · 粉装15% · 碎片35% · 金装20% · 红装10%", text1)
	check("文案无橙装字样", not text0.contains("橙") and not text1.contains("橙"))

	print("BOSS_RUSH_ACCEPTANCE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
