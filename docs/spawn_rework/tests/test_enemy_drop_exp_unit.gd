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

	# ---------- A. 全表经验字段归一化（只保留经验改动） ----------
	var bad_exp: Array = []
	for row in enemies:
		var v: Array = row.values
		var eid: int = int(row.id)
		var level: int = int(v[2])
		if int(v[22]) != maxi(0, level) * 20:
			bad_exp.append([eid, level, int(v[22])])
	check("all exp v[22]==20*max(0,level)", bad_exp.is_empty(), str(bad_exp))

	# ---------- B. v5：extend_tables 只写经验，不改主线掉落字段 ----------
	# 构造空池/0掉率/0金币/无池行，调用后仅 values[22] 改变，其余掉落字段原样。
	var dummy_rows: Array = []
	for li in 4:
		var vals: Array = []
		vals.resize(23)
		var lv: int = [0, 1, 20, 65][li]
		vals[2] = lv
		vals[18] = 0
		vals[19] = [-1, -1] if li != 2 else [17, 0]
		vals[20] = 0
		vals[21] = 0
		vals[22] = 0
		dummy_rows.append({ "id": li, "values": vals })
	var dummy_tables: Array = [ {}, {}, {}, {}, { "rows": dummy_rows } ]
	EnemyDropRules.extend_tables(dummy_tables)
	var drop_untouched := true
	var dummy_exp_ok := true
	for row in dummy_rows:
		var dv: Array = row.values
		if int(dv[18]) != 0 or int(dv[20]) != 0 or int(dv[21]) != 0 or int(dv[19][1]) != (0 if int(row.id) == 2 else -1):
			drop_untouched = false
		if int(dv[22]) != maxi(0, int(dv[2])) * 20:
			dummy_exp_ok = false
	check("extend_tables only writes exp: empty pool/0 chance/0 coin untouched", drop_untouched)
	check("extend_tables writes exp=20*level", dummy_exp_ok)
	check("extend_tables sets applied flag", int(dummy_tables[4].get("enemy_drop_rule_applied", 0)) == 1)
	check("extend_tables idempotent on drop fields", (func() -> bool:
		for row in dummy_rows:
			row.values[18] = 0
		EnemyDropRules.extend_tables(dummy_tables)
		return int(dummy_rows[0].values[18]) == 0).call())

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
