extends SceneTree
const PoolRef = preload ( "res://docs/spawn_rework/tests/boss_rush_pool_reference.gd" )

## v5 BossRush 专项验收矩阵 + 主线/普通怪掉落回归（正常版 / 低难度版同内容）。
## 口径（2026-12-23 用户更正，v5）：
##   - 只有 BossRush（斗神连战/大满贯等全部连战模式）：Boss 等级 = 角色/出战等级 stage.attributes.level；
##     掉落目标按下一档探针 L+10 推导（tier/band/cycle 取探针），不读 BOSSES 场景 actor 原始表等级。
##   - 主线关卡/普通怪/普通关 Boss/精英/结算/预览：恢复原版基线 37c7e06 掉落逻辑（GroundLootRules.select_good
##     原实现：无 level 过滤、原池原权重、原职业权重、later 跳过品质≥3）；不套 L+10、不重建 q4-q7、不改怪物等级。
##     仅保留经验新逻辑（20×怪物等级/即时入账/Boss 0 经验/精英给经验）。
##   - loot_enemy 保留 result[2]=stage.attributes.level，经验 result[22]=20×该等级；
##     Boss 无经验 / 精英给经验由 test_xp_immediate 维持，本用例不重复覆盖。
## 覆盖：探针矩阵、逐 Boss 索引独立性、单/多人连战/大满贯结算池、BossRush 预览一致性、
##       主线地面池 v3 回归、loot_enemy 等级与经验。

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _stage(level: int, mode: int, rounds: Array) -> Dictionary:
	return {
		"id": 1, "kind": BossRushRules.KIND, "mode": mode, "round": 0, "rounds": rounds.duplicate(true),
		"attributes": { "hero": 0, "level": level, "equipment": [], "equipped": {}, "souls": {}, "active_soul": -1 },
	}

func _equip_rows(lib: LegacyLibrary, pool: Dictionary) -> Array:
	var out: Array = []
	for link in pool.links:
		if int(link[0]) == 2:
			out.append(lib.row(2, int(link[1])))
	return out

## 原版基线 37c7e06 的 GroundLootRules.select_good 参考实现（仅测试内用于逐次比对）。
func _orig_select_good(library: LegacyLibrary, row: Dictionary, role: int, later: bool,
	random: RandomNumberGenerator, forced: bool = false) -> Dictionary:
	var candidates: Array = []
	var total = 0
	for link in row.links:
		var table = int(link[0])
		if not table in [1, 2, 14]:
			continue
		var item = int(link[1])
		var values: Array = library.row(table, item).values
		var weight = int(values[8 if table == 14 else 3])
		if table == 2:
			if (forced and int(values[8]) != role) or (later and int(values[2]) >= 3):
				continue
			if not forced and int(values[8]) == role:
				weight *= 3
		if weight <= 0:
			continue
		total += weight
		candidates.append([table, item, total])
	if total == 0:
		return {}
	var ticket = GroundLootRules.roll(random, total)
	for candidate in candidates:
		if ticket < int(candidate[2]):
			var seed = random.randi() if int(candidate[0]) == 2 else 0
			return { "kind": GroundLootRules.GOOD, "table": int(candidate[0]), "item": int(candidate[1]), "seed": seed }
	return {}

## 校验池中装备精确等于 v7 两阶段并集：本阶段(req>=L 且窗口内) ∪ 下一阶段(probe L+10)；无重复 id/null q3。
func _assert_pool_target(lib: LegacyLibrary, pool: Dictionary, target: Dictionary, tag: String) -> void:
	var level := int(target.probe) - 10
	var seen: Dictionary = {}
	var dup := 0
	var q3_bad := 0
	var ids: Array = []
	for link in pool.links:
		if int(link[0]) != 2:
			continue
		var id := int(link[1])
		if seen.has(id):
			dup += 1
		seen[id] = true
		ids.append(id)
		var row := lib.row(2, id)
		if int(row.values[2]) == 3:
			q3_bad += 1
	var expected: Array = PoolRef.expected_equipment_ids(lib, level)
	var cur_n := 0
	var next_n := 0
	var outside := 0
	var stale_low := 0
	for id in ids:
		var row := lib.row(2, id)
		var stage := PoolRef.row_stage(lib, row, level)
		if stage == 1:
			cur_n += 1
		elif stage == 2:
			next_n += 1
		else:
			outside += 1
		if level > 60 and not row.has("level_rule_source"):
			stale_low += 1
	check(tag + " 池内无重复 id", dup == 0, str(dup))
	check(tag + " 池内无橙装(q3)", q3_bad == 0, str(q3_bad))
	check(tag + " 装备集合精确等于两阶段并集(L=%d)" % level, ids == expected and outside == 0,
		"got=%d expected=%d outside=%d" % [ids.size(), expected.size(), outside])
	check(tag + " 两阶段均覆盖（本阶段%d件 / 下一阶段%d件）" % [cur_n, next_n], cur_n > 0 and next_n > 0)
	if level > 60:
		check(tag + " 高周期仅动态生成行（无静态65旧行）", stale_low == 0, str(stale_low))

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()

	print("== 1. 探针矩阵：L → 下一档探针 L+10 ==")
	var matrix := {
		1: [20, 1, 0], 9: [20, 1, 0], 10: [20, 1, 0],
		11: [30, 2, 0], 20: [30, 2, 0],
		51: [70, 0, 1], 60: [70, 0, 1],
		61: [80, 1, 1], 65: [80, 1, 1],
	}
	for L in matrix.keys():
		var expect: Array = matrix[L]
		var target := LootPoolRules.monster_drop_target(L)
		check("L%d 探针 tier=%d band=%d cycle=%d" % [L, expect[0], expect[1], expect[2]],
			int(target.tier) == expect[0] and int(target.band) == expect[1] and int(target.cycle) == expect[2],
			"got tier=%d band=%d cycle=%d" % [target.tier, target.band, target.cycle])
		var stage := _stage(L, 1, [[0]])
		var pool := BossRushRules.loot_pool(lib, stage, 413, -1, 0)
		_assert_pool_target(lib, pool, target, "L%d BossRush池" % L)

	print("== 2. 逐 Boss 索引独立：level65 任意 Boss/轮次 → 本阶段65-70 + 下一阶段71-80 并集，禁 <=64/>80/静态65旧行 ==")
	var stage65 := _stage(65, 1, [[0]])
	var tgt65 := LootPoolRules.monster_drop_target(65)
	for boss_i in range(BossRushRules.BOSSES.size()):
		var pool := BossRushRules.loot_pool(lib, stage65, 413, -1, boss_i)
		_assert_pool_target(lib, pool, tgt65, "level65 boss%d" % boss_i)
		# 碎片链接与 FRAGMENTS[boss] 对应。
		var frags: Array = []
		for link in pool.links:
			if int(link[0]) == 14:
				frags.append(int(link[1]))
		check("boss%d 碎片链接匹配 FRAGMENTS" % boss_i, frags == BossRushRules.FRAGMENTS[boss_i], str(frags))
	# 显式边界：level65 池每件装备等级 65<=lv<=80，且全部为 cycle1 动态生成行（静态65旧行不进）。
	var stage65_pool := BossRushRules.loot_pool(lib, stage65, 413, -1, 0)
	var forbidden_lv: Array = []
	var stale65_static: Array = []
	for row in _equip_rows(lib, stage65_pool):
		var lv := int(row.values[5])
		if lv < 65 or lv > 80:
			forbidden_lv.append([int(row.id), lv])
		if not row.has("level_rule_source"):
			stale65_static.append(int(row.id))
	check("level65 池等级范围严格 65<=lv<=80（无<=64 无>80）", forbidden_lv.is_empty(), str(forbidden_lv.slice(0,5)))
	check("level65 池无静态65旧行", stale65_static.is_empty(), str(stale65_static.slice(0,5)))

	print("== 3. 结算池：取 origin_stage.attributes.level，最终轮不改变等级口径 ==")
	var base_state := ProfileService.new_hero(lib, 0, "测试")
	base_state.erase("active_stage")
	base_state.ingots = 10000

	var _grand_rounds: Array = []
	for i in range(BossRushRules.BOSSES.size()):
		_grand_rounds.append(i)

	var settle_cases := [
		{"level": 65, "mode": 1, "rounds": [[0]], "tag": "单人连战 level65"},
		{"level": 65, "mode": BossRushRules.GRAND_SLAM, "rounds": [_grand_rounds.duplicate(true)], "tag": "大满贯 level65"},
		{"level": 9, "mode": 0, "rounds": [[0]], "tag": "mode0 单 Boss level9"},
	]
	for sc in settle_cases:
		var L: int = int(sc.level)
		var stage := _stage(L, int(sc.mode), sc.rounds)
		var target := LootPoolRules.monster_drop_target(L)
		var state := base_state.duplicate(true)
		state["active_stage"] = stage.duplicate(true)
		state["settlement"] = {
			"stage": 1, "scene": BossRushRules.SCENE, "hp_percent": 100, "combo": 0, "hits": 0,
			"rng_state": "123456", "opened": {}, "paid": false, "closed": false,
			"kind": BossRushRules.KIND, "origin_stage": stage.duplicate(true), "departed": true,
		}
		var result := SettlementRules.plan(lib, state, "all")
		var ok := bool(result.get("ok", false))
		check(sc.tag + " 结算可开出", ok, str(result.get("message", "")))
		var bad_union := 0
		var bad_q3 := 0
		var equip_n := 0
		for awarded in result.get("awarded", []):
			var reward: Dictionary = awarded.get("reward", {})
			if int(reward.get("table", -1)) != 2:
				continue
			equip_n += 1
			var row := lib.row(2, int(reward.item))
			if int(row.values[2]) == 3:
				bad_q3 += 1
			if PoolRef.row_stage(lib, row, L) == 0:
				bad_union += 1
		check(sc.tag + " 结算装备全部命中两阶段并集", bad_union == 0, str(bad_union))
		check(sc.tag + " 结算无橙装(q3)", bad_q3 == 0, str(bad_q3))

	print("== 4. 地面预览缓存：BossRush active_stage 与击杀掉落同池同口径 ==")
	var preview_state := base_state.duplicate(true)
	preview_state["active_stage"] = stage65.duplicate(true)
	var paths: Dictionary = {}
	var room: Dictionary = {}
	# collect_room_art 内部对 BossRush 调 BossRushRules.loot_pool(active_stage)；这里确认其可运行且汇集资源。
	LegacyGroundDrop.collect_room_art(lib, paths, room, preview_state, false)
	check("预览缓存汇集资源路径", not paths.is_empty(), str(paths.size()))
	# 预览所复用的池与直接掉落池链接一致（同一 active_stage）。
	var preview_pool := BossRushRules.loot_pool(lib, preview_state.active_stage, 413)
	_assert_pool_target(lib, preview_pool, tgt65, "level65 预览池")

	print("== 5. 主线/普通怪回归：恢复原版 37c7e06 掉落逻辑（无 level 过滤/原池原权重/原职业权重）==")
	var gl_src := FileAccess.get_file_as_string("res://domain/ground_loot_rules.gd")
	var lgd_src := FileAccess.get_file_as_string("res://presentation/legacy_ground_drop.gd")
	var ca_src := FileAccess.get_file_as_string("res://presentation/combat_arena.gd")
	var st_src := FileAccess.get_file_as_string("res://domain/settlement_rules.gd")
	var ed_src := FileAccess.get_file_as_string("res://domain/enemy_drop_rules.gd")
	check("GroundLootRules select_good 无 level 参数/无 filter_pool 调用",
		not gl_src.contains("filter_pool_for_level") and not gl_src.contains("filter_pool_for_monster_drop") and not gl_src.contains("level : int = 0"))
	# 同一 pool + 同一 seed：与 37c7e06 原版逐次完全一致（含 seed 字段）。
	for pool_id in [97, 413, 430, 431]:
		var prow: Dictionary = lib.row(17, pool_id)
		var mismatch := 0
		var draws := 0
		for role in 4:
			for later in [false, true]:
				for forced in [false, true]:
					for sv in range(1, 41):
						var ra := RandomNumberGenerator.new()
						ra.seed = pool_id * 100000 + role * 10000 + (1000 if later else 0) + (100 if forced else 0) + sv
						var rb := RandomNumberGenerator.new()
						rb.seed = ra.seed
						var got := GroundLootRules.select_good(lib, prow, role, later, ra, forced)
						var ref := _orig_select_good(lib, prow, role, later, rb, forced)
						if got != ref:
							mismatch += 1
						draws += 1
		check("地面池%d 与 37c7e06 select_good 逐次一致" % pool_id, mismatch == 0, "%d/%d" % [mismatch, draws])
	# 主线 Lv9 普通怪（pool97）仍原池原品质：只出 lv10 q2/q3，不套 L+10、不全局金色以上。
	var ground_pool_row := lib.row(17, 97)
	var sampled_equip := 0
	var sample_bad_lv := 0
	var sample_bad_q := 0
	var sample_q := {}
	for sv in range(1, 401):
		var rng := RandomNumberGenerator.new()
		rng.seed = sv
		var item := GroundLootRules.select_good(lib, ground_pool_row, 0, false, rng, false)
		if item.is_empty() or int(item.table) != 2:
			continue
		sampled_equip += 1
		var row := lib.row(2, int(item.item))
		var q := int(row.values[2])
		sample_q[q] = int(sample_q.get(q, 0)) + 1
		if int(row.values[5]) > 10:
			sample_bad_lv += 1
		if q >= 4:
			sample_bad_q += 1
	check("主线普通怪 Lv9 抽样出装备", sampled_equip > 0, "n=%d" % sampled_equip)
	check("主线普通怪 Lv9 仍原池原等级<=10（不套下一档15/20）", sample_bad_lv == 0, str(sample_bad_lv))
	check("主线普通怪 Lv9 原品质白/蓝/紫保留（无金色以上）", sample_bad_q == 0 and sample_q.has(2) and sample_q.has(3), str(sample_q))
	# 池430（40级原池）同样保持原全品质，不重建为 q4-q7。
	var p430 := lib.row(17, 430)
	var low_q430 := 0
	var high_q430 := 0
	var high_lv430 := 0
	for sv in range(1, 401):
		var rng := RandomNumberGenerator.new()
		rng.seed = sv + 5000
		var item := GroundLootRules.select_good(lib, p430, 0, false, rng, false)
		if item.is_empty() or int(item.table) != 2:
			continue
		var row := lib.row(2, int(item.item))
		if int(row.values[2]) <= 3: low_q430 += 1
		if int(row.values[2]) >= 4: high_q430 += 1
		if int(row.values[5]) > 40: high_lv430 += 1
	check("主线 40 级原池保留低品质 q0-q3", low_q430 > 0, str(low_q430))
	check("主线 40 级原池无 >40 级装备（不套下一档）", high_lv430 == 0, str(high_lv430))
	# 主线怪物等级原样：fighter_died 仅 BossRush 重写 enemy；主线 _drop_goods 不传 level。
	check("战斗主线不重写怪物等级（仅 BossRush 调 loot_enemy）",
		ca_src.contains("if BossRushRules . active ( profile ) : enemy = BossRushRules . loot_enemy ( content , profile . active_stage , enemy )"))
	check("CombatArena 主线 _drop_goods 恢复原版调用（不传 level）",
		ca_src.contains("GroundLootRules . select_good ( content , row , int ( profile . hero ) , i > 0 and not forced , random , forced )") and not ca_src.contains("random , forced , level )"))
	# 主线结算池原样返回原池（不调用 filter_pool_for_level）。
	var normal_record := { "stage": 1, "hp_percent": 100 }
	var sres := SettlementRules.pool(lib, normal_record, 0)
	var sref: Array = lib.row(19, 1).values[5]
	var raw_pool: Dictionary = lib.row(17, int(sref[1]))
	check("主线结算池直接返回原池 links", sres.links == raw_pool.links)
	check("SettlementRules 非 BossRush 不调用 filter_pool_for_level",
		not st_src.contains("LootPoolRules . filter_pool_for_level") and st_src.contains("return library . row ( 17 , int ( reference [ 1 ] ) )"))
	# 主线预览直接读原池 links；仅 BossRush 走 loot_pool 新预览。
	check("LegacyGroundDrop 主线预览直接读原池",
		lgd_src.contains("content . row ( 17 , int ( pool ) )") and not lgd_src.contains("filter_pool_for_level") and not lgd_src.contains("filter_pool_for_monster_drop"))
	check("LegacyGroundDrop BossRush 预览仍用 loot_pool(stage attrs)",
		lgd_src.contains("BossRushRules . loot_pool ( content , state . active_stage , int ( pool ) )"))
	# EnemyDropRules 只改经验：无空池补全/8%补丁/无池兜底。
	check("EnemyDropRules 仅保留经验基础值逻辑",
		not ed_src.contains("EMPTY_POOL_TEMPLATE") and not ed_src.contains("DEFAULT_ITEM_DROP_CHANCE") and not ed_src.contains("SPECIAL_NO_POOL_FALLBACK") and ed_src.contains("values [ 22 ] = experience_base"))

	print("== 6. loot_enemy：保留出战等级，经验=20×出战等级 ==")
	var enemy_ref: Array = lib.row(4, 291).values.duplicate(true)
	var enemy_stage := _stage(30, 1, [[0]])
	var enemy_out: Array = BossRushRules.loot_enemy(lib, enemy_stage, enemy_ref)
	check("loot_enemy 等级=stage 出战等级 30", int(enemy_out[2]) == 30, "got=%d" % int(enemy_out[2]))
	check("loot_enemy 经验=20×30=600", int(enemy_out[22]) == 600, "got=%d" % int(enemy_out[22]))
	check("loot_enemy 掉落参考字段保留", int(enemy_out[18]) >= 0 and int(enemy_out[20]) >= 0 and int(enemy_out[21]) >= 0)

	print("V5_BOSS_RUSH_DROP_STAGE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
