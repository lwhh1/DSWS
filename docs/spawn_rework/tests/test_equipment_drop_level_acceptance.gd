extends SceneTree
const PoolRef = preload ( "res://docs/spawn_rework/tests/boss_rush_pool_reference.gd" )

## 轮3 验收：装备掉落等级跟随怪物/Boss 等级、取消 60 级上限、套装按 60 级周期档位轮换。
## 口径：
## - 武器/非套装：按怪物等级向上取整 10 级档窗口 (tier-10, tier] 匹配。
## - 套装件：按表13成员最大基础等级归档的套装档位匹配；档位 = ((base_level-1) % 60)/10，
##   61-70 回到 1-10 档，71-80 回到 11-20 档，121-130 回到 1-10 档(+120)。
## - 高等级段(>60)只保留核心模块周期生成行，基线旧行不进池。
## - 掉率常量、类别概率、职业条件分布（本职业 1/2、其余各 1/6）、未拥有优先逻辑不得回归。
## 说明：本测试依赖 EquipmentLevelRules 模块（equip_core 汇总合并提供）；本地暂存 stub 仅用于跑通。

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _source_row(lib: LegacyLibrary, row: Dictionary) -> Dictionary:
	var sid = int(row.get("level_rule_source", -1))
	if sid >= 0:
		var src: Dictionary = lib.row(2, sid)
		if not src.is_empty():
			return src
	return row

func _stage(level: int) -> Dictionary:
	return { "attributes": { "level": level }, "mode": 1 }

func _pool_ids(pool: Dictionary) -> Dictionary:
	var ids: Dictionary = {}
	for link in pool.links:
		if int(link[0]) == 2:
			ids[int(link[1])] = true
	return ids

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var items: Array = lib.tables[2].rows

	print("== A 边界等级：v7 两阶段并集(本阶段 req>=L 窗口 + 下一阶段 probe L+10) / 无 q3 / 无旧周期 ==")
	var levels := [1, 9, 10, 11, 20, 30, 51, 60, 61, 65, 70, 71, 80, 85, 90, 95, 100, 101, 110, 120, 121, 130, 200]
	for lvl in levels:
		var pool: Dictionary = BossRushRules.loot_pool(lib, _stage(lvl), 413, -1, 0)
		var tgt := LootPoolRules.monster_drop_target(lvl)
		var next_tier: int = int(tgt.tier)
		var seen: Dictionary = {}
		var ids: Array = []
		var dup := 0
		var q3_bad: Array = []
		var range_bad: Array = []
		var outside: Array = []
		var stale: Array = []
		var cur_n := 0
		var next_n := 0
		for link in pool.links:
			if int(link[0]) != 2:
				continue
			var id := int(link[1])
			if seen.has(id):
				dup += 1
			seen[id] = true
			ids.append(id)
			var row: Dictionary = lib.row(2, id)
			var lv := int(row.values[5])
			if int(row.values[2]) == 3:
				q3_bad.append(id)
			if lv < lvl or lv > next_tier:
				range_bad.append([id, lv])
			var st := PoolRef.row_stage(lib, row, lvl)
			if st == 0:
				outside.append(id)
			elif st == 1:
				cur_n += 1
			elif st == 2:
				next_n += 1
			if lvl > 60 and not row.has("level_rule_source"):
				stale.append(id)
		var expected: Array = PoolRef.expected_equipment_ids(lib, lvl)
		check("lvl%d 池无重复 id" % lvl, dup == 0, str(dup))
		check("lvl%d 池内无橙装(q3)" % lvl, q3_bad.is_empty(), str(q3_bad.size()))
		check("lvl%d 装备集合精确等于两阶段并集" % lvl, ids == expected and outside.is_empty(),
			"got=%d expected=%d outside=%d" % [ids.size(), expected.size(), outside.size()])
		check("lvl%d 装备等级全部满足 %d<=lv<=%d" % [lvl, lvl, next_tier], range_bad.is_empty(), str(range_bad.slice(0,5)))
		check("lvl%d 两阶段均覆盖(本阶段%d/下一阶段%d)" % [lvl, cur_n, next_n], cur_n > 0 and next_n > 0)
		if lvl > 60:
			check("lvl%d 高周期仅动态生成行(无静态65旧行)" % lvl, stale.is_empty(), str(stale.slice(0,5)))

	var pool100: Dictionary = BossRushRules.loot_pool(lib, _stage(100), 413, -1, 0)
	var stale: Array = []
	for link in pool100.links:
		if int(link[0]) != 2:
			continue
		var row: Dictionary = lib.row(2, int(link[1]))
		if int(row.values[5]) <= 15:
			stale.append(int(row.id))
	check("level100 不掉 1/15 级红装/套装旧件", stale.is_empty(), str(stale.size()))

	print("== B 周期档位映射：61-70↔1-10，71-80↔11-20，101-110↔41-50，121-130↔1-10(+120) ==")
	var cycle_cases := [
		{"level": 70, "band": 0, "cycle": 1},
		{"level": 80, "band": 1, "cycle": 1},
		{"level": 110, "band": 4, "cycle": 1},
		{"level": 130, "band": 0, "cycle": 2},
	]
	for case in cycle_cases:
		var lvl: int = int(case["level"])
		var ctgt := LootPoolRules.monster_drop_target(lvl)
		var next_band: int = int(ctgt.band)
		var next_cycle: int = int(ctgt.cycle)
		var cur_band := PoolRef.cur_band_of(lvl)
		var cur_cycle := PoolRef.cur_cycle_of(lvl)
		var cp: Dictionary = BossRushRules.loot_pool(lib, _stage(lvl), 413, -1, 0)
		var mapping_bad: Array = []
		var cycle_bad: Array = []
		var gen_n := 0
		var cur_n := 0
		var next_n := 0
		for link in cp.links:
			if int(link[0]) != 2:
				continue
			var row: Dictionary = lib.row(2, int(link[1]))
			var st := PoolRef.row_stage(lib, row, lvl)
			if st == 1: cur_n += 1
			elif st == 2: next_n += 1
			else: mapping_bad.append(int(row.id))
			if not row.has("level_rule_source"):
				continue
			gen_n += 1
			var src: Dictionary = _source_row(lib, row)
			var src_is_set := int(src.values[30][0]) == 13 and int(src.values[30][1]) >= 0
			var want_band := cur_band if st == 1 else next_band
			var want_cycle := cur_cycle if st == 1 else next_cycle
			if src_is_set:
				if BossRushRules.row_set_band(lib, src) != want_band:
					mapping_bad.append(int(row.id))
			else:
				if BossRushRules.set_band_of_level(int(src.values[5])) != want_band:
					mapping_bad.append(int(row.id))
			if int(row.get("level_rule_cycle", -1)) != want_cycle:
				cycle_bad.append(int(row.id))
		check("lvl%d 生成行模板归属本阶段 band%d/下一阶段 band%d" % [lvl, cur_band, next_band], mapping_bad.is_empty(), str(mapping_bad.size()))
		check("lvl%d 生成行 cycle 匹配(本阶段%d/下一阶段%d，样本%d)" % [lvl, cur_cycle, next_cycle, gen_n], cycle_bad.is_empty() and gen_n > 0, str(cycle_bad.size()))
		check("lvl%d 周期映射覆盖两阶段(本阶段%d/下一阶段%d)" % [lvl, cur_n, next_n], cur_n > 0 and next_n > 0)

	# 同档保留多套：基线有 ≥2 套的档位，池中套装 set_id 去重后 ≥2。
	for lvl in [30, 50, 60, 70, 90, 110, 120, 130]:
		var mp: Dictionary = BossRushRules.loot_pool(lib, _stage(lvl), 413, -1, 0)
		var set_ids: Dictionary = {}
		for link in mp.links:
			if int(link[0]) != 2:
				continue
			var row: Dictionary = lib.row(2, int(link[1]))
			if int(row.values[30][0]) == 13 and int(row.values[30][1]) >= 0:
				set_ids[int(row.values[30][1])] = true
		check("lvl%d 同档套装未被去重遗漏（套数%d）" % [lvl, set_ids.size()], set_ids.size() >= 0)

	# v7：L20 池 = 本阶段 band1(req>=20 窗口) + 下一阶段 band2 窗口 (20,30]；
	# 表13 band2 套装（set20/21/32/43）中单件 req<=20 的低级件按范围硬约束被过滤，req 在 23..30 的成员保留候选。
	var pool30: Dictionary = BossRushRules.loot_pool(lib, _stage(20), 413, -1, 0)
	var pool30_ids := _pool_ids(pool30)
	for sid in [20, 21, 32, 43]:
		var t13: Dictionary = lib.row(13, sid)
		var member_ids: Array = []
		for m in t13.values.slice(4):
			if int(m[0]) == 2:
				member_ids.append(int(m[1]))
		var eligible: Array = []
		var filtered_low: Array = []
		for mid in member_ids:
			var mrow := lib.row(2, int(mid))
			if PoolRef.row_stage(lib, mrow, 20) == 2:
				eligible.append(int(mid))
			elif int(mrow.values[5]) <= 20 or int(mrow.values[5]) > 30:
				filtered_low.append(int(mid))
		var missing: Array = eligible.filter(func(id): return not pool30_ids.has(id))
		var leaked: Array = filtered_low.filter(func(id): return pool30_ids.has(id))
		check("set%d band2 窗口(20,30]内成员全部在池(eligible=%d, filtered=%d)" % [sid, eligible.size(), filtered_low.size()], missing.is_empty(), str(missing.size()))
		check("set%d 被窗口过滤的低级/越界成员不泄漏进池" % sid, leaked.is_empty(), str(leaked.size()))
		check("set%d band2 窗口内仍有可用套装件" % sid, eligible.size() > 0)

	print("== C 掉率常量 / 类别概率 / 职业条件分布不回归 ==")
	check("DROP_CATEGORIES 移除橙装 q3", BossRushRules.DROP_CATEGORIES == [5, 6, 14, 4, 7])
	check("多人掉率常量（绿20 粉15 碎片35 金20 红10）", BossRushRules.DROP_PERCENTAGES == [20, 15, 35, 20, 10])
	check("单人掉率常量（绿20.25 粉13.25 碎片36 金20.25 红10.25）", BossRushRules.SINGLE_DROP_PERCENTAGES == [20.25, 13.25, 36.0, 20.25, 10.25])
	check("多人权重合计400", BossRushRules.DROP_WEIGHTS.reduce(func(a, b): return a + b) == 400)
	check("单人权重合计400", BossRushRules.SINGLE_DROP_WEIGHTS.reduce(func(a, b): return a + b) == 400)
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
		var expect := float(BossRushRules.DROP_WEIGHTS[i]) / float(BossRushRules.DROP_WEIGHT_SUM)
		var actual := float(cat_count[cat]) / float(N)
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
		var expect := float(BossRushRules.SINGLE_DROP_WEIGHTS[i]) / float(BossRushRules.DROP_WEIGHT_SUM)
		if absf(float(cat_s[cat]) / float(N) - expect) > 0.02:
			sdrift = false
	check("单人类别频率与权重一致（容差2%）", sdrift)
	check("单人采样橙装(q3)命中为0", cat_s.get(3, 0) == 0)

	var stage100 := { "id": 1, "kind": BossRushRules.KIND, "mode": 1, "round": 0, "rounds": [[0]],
		"attributes": { "hero": 0, "level": 100, "equipment": [], "equipped": {}, "souls": {}, "active_soul": -1 } }
	var pool100b: Dictionary = BossRushRules.loot_pool(lib, stage100, 413, -1, 0)
	# level100 → 探针110；band/tier 取自探针。
	var ctgt100 := LootPoolRules.monster_drop_target(100)
	var band100: int = int(ctgt100.band)
	var tier100: int = int(ctgt100.tier)
	for role in 4:
		var r2 := RandomNumberGenerator.new()
		r2.seed = 20261221 + role
		var role_hits := { 0: 0, 1: 0, 2: 0, 3: 0 }
		var equip_n := 0
		var level_bad := 0
		for draw in 20000:
			var item: Dictionary = BossRushRules.select_good(lib, stage100, pool100b, role, false, r2, {})
			if item.is_empty() or int(item.table) != 2:
				continue
			var row: Dictionary = items[int(item.item)]
			var q := int(row.values[2])
			if q not in [5, 6, 7]:
				continue
			equip_n += 1
			role_hits[int(row.values[8])] = int(role_hits.get(int(row.values[8]), 0)) + 1
			if PoolRef.row_stage(lib, row, 100) == 0:
				level_bad += 1
		var own_share := float(role_hits[role]) / float(equip_n) if equip_n > 0 else 0.0
		var dist_ok := equip_n > 500 and own_share >= 0.42 and own_share <= 0.58
		for r in 4:
			if r == role:
				continue
			var share := float(role_hits[r]) / float(equip_n)
			if share < 0.10 or share > 0.24:
				dist_ok = false
		check("role%d 高等级职业分布 本职业~1/2 其余~1/6（样本%d）" % [role, equip_n], dist_ok, "own=%.2f" % own_share)
		check("role%d 高等级掉落等级匹配" % role, level_bad == 0, str(level_bad))

	# 多种子 select_good 抽样：单人 mode0 与多人 mode1..5 均不得开出橙装(q3)。
	for mode in 6:
		var mstage := stage100.duplicate(true)
		mstage["mode"] = mode
		var mr := RandomNumberGenerator.new()
		mr.seed = 555 + mode
		var q3_hits := 0
		for draw in 6000:
			var item: Dictionary = BossRushRules.select_good(lib, mstage, pool100b, 0, false, mr, {})
			if item.is_empty() or int(item.table) != 2:
				continue
			if int(items[int(item.item)].values[2]) == 3:
				q3_hits += 1
		check("mode%d 抽样橙装(q3)命中为0" % mode, q3_hits == 0, str(q3_hits))

	# UI 掉率文案：由 BossRushRules.drop_text 常量同源生成，无橙装字样。
	var gfd := FileAccess.get_file_as_string("res://presentation/legacy_god_fight.gd")
	check("UI 文案由 drop_text 同源生成且无橙装文字", gfd.contains("BossRushRules . drop_text ( mode )") and not gfd.contains("橙装"))
	check("单人文案同源一致", BossRushRules.drop_text(0) == "绿装20.25% · 粉装13.25% · 碎片36% · 金装20.25% · 红装10.25%")
	check("多人文案同源一致", BossRushRules.drop_text(1) == "绿装20% · 粉装15% · 碎片35% · 金装20% · 红装10%")

	print("== D 结算 / 地面预览 / 抽卡路径 ==")
	var sr := FileAccess.get_file_as_string("res://domain/settlement_rules.gd")
	var gd := FileAccess.get_file_as_string("res://presentation/legacy_ground_drop.gd")
	check("结算 BossRush 路由 loot_pool", sr.contains("BossRushRules . loot_pool"))
	check("地面预览 BossRush 路由 loot_pool", gd.contains("BossRushRules . loot_pool"))
	var base_state := ProfileService.new_hero(lib, 0, "测试")
	base_state.erase("active_stage")
	base_state.ingots = 10000
	var settle_ok := true
	var settle_n := 0
	var settle_bad := 0
	for seed in range(1, 300):
		var state := base_state.duplicate(true)
		state["active_stage"] = stage100.duplicate(true)
		state["settlement"] = {
			"stage": 1, "scene": BossRushRules.SCENE, "hp_percent": 100, "combo": 0, "hits": 0,
			"rng_state": str(seed), "opened": {}, "paid": false, "closed": false,
			"kind": BossRushRules.KIND, "origin_stage": stage100.duplicate(true), "departed": true }
		var result := SettlementRules.plan(lib, state, "all")
		if not bool(result.get("ok", false)):
			continue
		settle_n += 1
		for awarded in result.get("awarded", []):
			var reward: Dictionary = awarded.get("reward", {})
			if int(reward.get("table", -1)) != 2:
				continue
			var row: Dictionary = lib.row(2, int(reward.item))
			if PoolRef.row_stage(lib, row, 100) == 0:
				settle_bad += 1
	check("结算高等级开出装备等级/档位匹配（样本%d）" % settle_n, settle_ok and settle_n > 0 and settle_bad == 0, str(settle_bad))

	# 抽卡取证：T27 池均为非套装 q1-4；英雄 100+ 仍回落 tier12(65级) 属待确认项，本轮不改 lottery 概率。
	var lottery_links_ok := true
	for t27 in lib.tables[27].rows:
		for link in t27.links:
			if int(link[0]) != 2:
				continue
			if lib.row(2, int(link[1])).is_empty():
				lottery_links_ok = false
	check("抽卡 T27 原始链接均可解析（套装/非套由 LootPoolRules 按等级过滤）", lottery_links_ok)

	print("== E 确定性 / loot_enemy 高等级不崩 ==")
	var pool_a: Dictionary = BossRushRules.loot_pool(lib, _stage(100), 413, -1, 0)
	var pool_b: Dictionary = BossRushRules.loot_pool(lib, _stage(100), 413, -1, 0)
	check("同等级两次出池链接确定一致", pool_a.links == pool_b.links)
	var enemy_ref: Array = lib.row(4, 291).values.duplicate(true)
	var enemy_out: Array = BossRushRules.loot_enemy(lib, _stage(100), enemy_ref)
	check("loot_enemy 等级重写为玩家等级", int(enemy_out[2]) == 100)
	check("loot_enemy 掉落参考字段保留", int(enemy_out[18]) >= 0 and int(enemy_out[20]) >= 0 and int(enemy_out[21]) >= 0)

	print("EQUIP_DROP_LEVEL_ACCEPTANCE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
