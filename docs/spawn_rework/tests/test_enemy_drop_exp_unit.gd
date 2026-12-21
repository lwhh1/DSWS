extends SceneTree

# 轮2_D 单元测试：怪物掉落覆盖 + 经验口径（20×等级 / 低难度外层×20 / 连战经验 / 幂等）
# 表数据一律走运行时表（LegacyLibrary.load_tables() 编译表），不读静态 JSON。

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _candidates(pool: Dictionary, tables: Array) -> Array:
	var out: Array = []
	for l in pool.links:
		var t: int = int(l[0])
		var item: int = int(l[1])
		if not t in [1, 2, 14]:
			continue
		if item < 0 or item >= tables[t].rows.size():
			continue
		var w: int = int(tables[t].rows[item].values[8 if t == 14 else 3])
		if w > 0:
			out.append([t, item, w])
	return out

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var tables: Array = lib.tables
	var enemies: Array = tables[4].rows
	var pools: Array = tables[17].rows

	check("enemy table has 408 rows", enemies.size() == 408, "size=%d" % enemies.size())

	# ---------- A. 全表不变量 ----------
	var bad_chance: Array = []
	var bad_coin: Array = []
	var bad_pool: Array = []
	var bad_weight: Array = []
	var bad_exp: Array = []
	for row in enemies:
		var v: Array = row.values
		var eid: int = int(row.id)
		if int(v[18]) <= 0:
			bad_chance.append(eid)
		if int(v[20]) <= 0 or int(v[21]) <= 0:
			bad_coin.append(eid)
		var pid := -1
		var link: Variant = v[19]
		if link is Array and link.size() >= 2 and int(link[0]) == 17:
			pid = int(link[1])
		if pid < 0 or pid >= pools.size() or pools[pid].links.is_empty():
			bad_pool.append(eid)
			continue
		if _candidates(pools[pid], tables).is_empty():
			bad_weight.append(eid)
		var level: int = int(v[2])
		if int(v[22]) != maxi(0, level) * 20:
			bad_exp.append([eid, level, int(v[22])])

	check("all enemies item chance v[18]>0", bad_chance.is_empty(), str(bad_chance))
	check("all enemies coin chance/base v[20]/v[21]>0", bad_coin.is_empty(), str(bad_coin))
	check("all enemies pool link valid & non-empty", bad_pool.is_empty(), str(bad_pool))
	check("all pools have >=1 positive-weight drop", bad_weight.is_empty(), str(bad_weight))
	check("all exp v[22]==20*max(0,level)", bad_exp.is_empty(), str(bad_exp))

	# ---------- B. 三类修复名单精确集合 ----------
	var empty_pool_expected := [0, 1, 215, 216, 217, 218, 228, 229, 230, 231, 273, 274, 275, 276, 277, 296, 297, 298, 391, 392, 393, 394, 395, 396, 397, 398, 399, 400, 401, 402, 403, 404]
	var special_expected := [173, 265, 405, 406]
	var greed_expected := [344, 345, 346, 347, 348, 349, 350, 351, 352, 353]
	var by_id := {}
	for row in enemies:
		by_id[int(row.id)] = row.values

	# B1 空池补池名单：运行时这些 id 的池均已有效且非空
	for eid in empty_pool_expected:
		var v: Array = by_id[eid]
		var pid := int(v[19][1]) if int(v[19][0]) == 17 else -1
		check("empty-pool repaired eid=%d valid pool" % eid, pid >= 0 and pid < pools.size() and not pools[pid].links.is_empty() and not _candidates(pools[pid], tables).is_empty())

	# B2 4 只无池特殊怪 -> 池 75
	for eid in special_expected:
		var v: Array = by_id[eid]
		var pid := int(v[19][1]) if int(v[19][0]) == 17 else -1
		check("special eid=%d -> pool 75" % eid, pid == 75, "pid=%d" % pid)

	# B3 10 只贪财鬼：物品掉率 0 -> 8%；池按等级映射到有效池
	var level_pools := [2, 5, 14, 21, 27, 32, 38, 50, 56, 67, 78]
	for eid in greed_expected:
		var v: Array = by_id[eid]
		var pid := int(v[19][1]) if int(v[19][0]) == 17 else -1
		check("greed eid=%d chance==8" % eid, int(v[18]) == 8, "chance=%d" % int(v[18]))
		check("greed eid=%d level-mapped valid pool" % eid, pid in level_pools and not pools[pid].links.is_empty(), "pid=%d" % pid)

	# B4 修复名单并集 = 原 46 只无掉落怪
	var repaired_union: Array = empty_pool_expected.duplicate()
	repaired_union.append_array(special_expected)
	repaired_union.append_array(greed_expected)
	check("repair union size == 46", repaired_union.size() == 46, "size=%d" % repaired_union.size())
	var union_set := {}
	for e in repaired_union:
		union_set[e] = int(union_set.get(e, 0)) + 1
	var dupes: Array = []
	for k in union_set.keys():
		if union_set[k] > 1:
			dupes.append(k)
	check("repair union has no duplicate", dupes.is_empty(), str(dupes))

	# ---------- C. 经验公式入口 ----------
	var gl := GroundLootRules.new()
	var t20: Array = []
	t20.resize(23)
	t20[2] = 20
	t20[22] = 400
	var exp_hero1: int = gl.experience(t20, 1, 0)
	var exp_hero60: int = gl.experience(t20, 60, 0)
	check("normal exp 20lvl == 400", exp_hero1 == 400, "got=%d" % exp_hero1)
	check("exp no hero-level reduction (hero1==hero60)", exp_hero1 == exp_hero60, "%d vs %d" % [exp_hero1, exp_hero60])
	check("exp adds bonus 25", gl.experience(t20, 20, 25) == 425)
	check("exp negative bonus floored at 0", gl.experience(t20, 20, -500) == 0)

	check("experience_base level1 == 20", EnemyDropRules.experience_base(1) == 20)
	check("experience_base level20 == 400", EnemyDropRules.experience_base(20) == 400)
	check("experience_base level100 == 2000", EnemyDropRules.experience_base(100) == 2000)
	check("experience_base level0 == 0", EnemyDropRules.experience_base(0) == 0)
	check("experience_base negative level == 0", EnemyDropRules.experience_base(-5) == 0)
	check("experience_base level60 == 1200", EnemyDropRules.experience_base(60) == 1200)

	var is_easy: bool = gl.has_method("kill_experience")
	if is_easy:
		check("easy kill_experience 20lvl == 8000 (outer x20 on inner 400)", gl.kill_experience(t20, 60, 0) == 8000, "got=%d" % gl.kill_experience(t20, 60, 0))
		check("easy kill_experience no double x20", gl.kill_experience(t20, 60, 0) == 20 * gl.experience(t20, 60, 0))
	else:
		check("normal branch has no kill_experience", not gl.has_method("kill_experience"))

	# ---------- D. 连战 loot_enemy：等级按玩家重写并回写经验 ----------
	var stage := { "attributes": { "level": 30 } }
	var ref: Array = tables[4].rows[291].values.duplicate()
	var looted: Array = BossRushRules.loot_enemy(lib, stage, ref)
	check("loot_enemy rewrites level to player stage 30", int(looted[2]) == 30, "got=%d" % int(looted[2]))
	check("loot_enemy writes exp == 20*30 == 600", int(looted[22]) == 600, "got=%d" % int(looted[22]))

	# ---------- E. 幂等 + 不破坏关卡侧表引用 ----------
	var other_before := {}
	for tid in [19, 33, 45, 46]:
		other_before[tid] = tables[tid].rows.size()
	var enemy_count_before := enemies.size()
	EnemyDropRules.extend_tables(tables)
	EnemyDropRules.extend_tables(tables)
	check("idempotent: enemy row count unchanged", tables[4].rows.size() == enemy_count_before)
	for tid in [19, 33, 45, 46]:
		check("table %d row count untouched by drop rules" % tid, tables[tid].rows.size() == other_before[tid])

	print("ENEMY_DROP_EXP_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
