extends SceneTree

## v4 怪物掉落等级验收矩阵（正常版 / 低难度版同内容）。
## 口径（2026-12-22 用户更正）：
##   - BossRush 的 Boss 等级 = 角色/出战等级 stage.attributes.level；掉落目标按下一档探针 L+10 推导
##     （tier/band/cycle 取探针），不读 BOSSES 场景 actor 的原始表等级，也不看玩家当前等级。
##   - 普通怪地面掉落：装备按被击杀怪物自身等级 L 的探针 L+10 过滤。
##   - loot_enemy 保留 result[2]=stage.attributes.level，经验 result[22]=20×该等级；
##     Boss 无经验 / 精英给经验由 test_xp_immediate 维持，本用例不重复覆盖。
## 覆盖：探针矩阵、逐 Boss 索引独立性、单/多人连战/大满贯结算池、BossRush 预览一致性、
##       普通怪地面池、loot_enemy 等级与经验。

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

## 校验池中全部装备命中目标探针区间：套装按 band，非套装按 (tier-10,tier]；无 q3；高周期只含生成行。
func _assert_pool_target(lib: LegacyLibrary, pool: Dictionary, target: Dictionary, tag: String) -> void:
	var tgt_tier := int(target.tier)
	var tgt_band := int(target.band)
	var q3_bad := 0
	var band_bad := 0
	var window_bad := 0
	var stale_low := 0
	for row in _equip_rows(lib, pool):
		var v: Array = row.values
		if int(v[2]) == 3:
			q3_bad += 1
		if tgt_tier > 60 and not row.has("level_rule_source"):
			stale_low += 1
		var is_set := int(v[30][0]) == 13 and int(v[30][1]) >= 0
		if is_set:
			if BossRushRules.row_set_band(lib, row) != tgt_band:
				band_bad += 1
		else:
			var lv := int(v[5])
			if not (lv > tgt_tier - 10 and lv <= tgt_tier):
				window_bad += 1
	check(tag + " 池内无橙装(q3)", q3_bad == 0, str(q3_bad))
	check(tag + " 套装件命中目标 band%d" % tgt_band, band_bad == 0, str(band_bad))
	check(tag + " 非套装件命中窗口(%d,%d]" % [tgt_tier - 10, tgt_tier], window_bad == 0, str(window_bad))
	if tgt_tier > 60:
		check(tag + " 高周期仅含动态生成行", stale_low == 0, str(stale_low))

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

	print("== 2. 逐 Boss 索引独立：level65 任意 Boss/轮次 → 71-80 band1 cycle1，禁止 61-70/65 级 ==")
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
	# 显式禁止：level65 池不得出现 61-70 或 65 级装备。
	var stage65_pool := BossRushRules.loot_pool(lib, stage65, 413, -1, 0)
	var forbidden_lv: Array = []
	for row in _equip_rows(lib, stage65_pool):
		var lv := int(row.values[5])
		if (lv > 60 and lv <= 70) or lv == 65:
			forbidden_lv.append(int(row.id))
	check("level65 池无 61-70/65 级装备", forbidden_lv.is_empty(), str(forbidden_lv.size()))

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
		var tgt_tier := int(target.tier)
		var tgt_band := int(target.band)
		var bad_band := 0
		var bad_window := 0
		var equip_n := 0
		for awarded in result.get("awarded", []):
			var reward: Dictionary = awarded.get("reward", {})
			if int(reward.get("table", -1)) != 2:
				continue
			equip_n += 1
			var row := lib.row(2, int(reward.item))
			var v: Array = row.values
			var is_set := int(v[30][0]) == 13 and int(v[30][1]) >= 0
			if is_set:
				if BossRushRules.row_set_band(lib, row) != tgt_band:
					bad_band += 1
			else:
				var lv := int(v[5])
				if not (lv > tgt_tier - 10 and lv <= tgt_tier):
					bad_window += 1
		check(sc.tag + " 结算套装档位匹配 band%d" % tgt_band, bad_band == 0, str(bad_band))
		check(sc.tag + " 结算非套装窗口(%d,%d]" % [tgt_tier - 10, tgt_tier], bad_window == 0, str(bad_window))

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

	print("== 5. 普通怪地面池：怪物自身等级 L → 探针 L+10 ==")
	var ground_pool_row := lib.row(17, 97)
	var ground_cases := [9, 51, 60, 65]
	for L in ground_cases:
		var target := LootPoolRules.monster_drop_target(L)
		var tgt_tier := int(target.tier)
		var tgt_band := int(target.band)
		var sampled_equip := 0
		var band_bad := 0
		var window_bad := 0
		for seed_value in range(1, 401):
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var item := GroundLootRules.select_good(lib, ground_pool_row, 0, false, rng, false, L)
			if item.is_empty() or int(item.table) != 2:
				continue
			sampled_equip += 1
			var row := lib.row(2, int(item.item))
			var v: Array = row.values
			var is_set := int(v[30][0]) == 13 and int(v[30][1]) >= 0
			if is_set:
				if BossRushRules.row_set_band(lib, row) != tgt_band:
					band_bad += 1
			else:
				var lv := int(v[5])
				if not (lv > tgt_tier - 10 and lv <= tgt_tier):
					window_bad += 1
		check("普通怪 L%d 抽样出装备" % L, sampled_equip > 0, "n=%d" % sampled_equip)
		check("普通怪 L%d 套装档位 band%d" % [L, tgt_band], band_bad == 0, str(band_bad))
		check("普通怪 L%d 非套装窗口(%d,%d]" % [L, tgt_tier - 10, tgt_tier], window_bad == 0, str(window_bad))
	# 直接过滤接口：filter_pool_for_monster_drop 同样按探针重建装备候选。
	for L in [9, 65]:
		var filtered := LootPoolRules.filter_pool_for_monster_drop(lib, ground_pool_row, L)
		var ft := LootPoolRules.monster_drop_target(L)
		var f_window := 0
		for row in _equip_rows(lib, filtered):
			var lv := int(row.values[5])
			var is_set := int(row.values[30][0]) == 13 and int(row.values[30][1]) >= 0
			if not is_set and not (lv > int(ft.tier) - 10 and lv <= int(ft.tier)):
				f_window += 1
		check("filter_pool_for_monster_drop L%d 非套窗口匹配" % L, f_window == 0, str(f_window))

	print("== 6. loot_enemy：保留出战等级，经验=20×出战等级 ==")
	var enemy_ref: Array = lib.row(4, 291).values.duplicate(true)
	var enemy_stage := _stage(30, 1, [[0]])
	var enemy_out: Array = BossRushRules.loot_enemy(lib, enemy_stage, enemy_ref)
	check("loot_enemy 等级=stage 出战等级 30", int(enemy_out[2]) == 30, "got=%d" % int(enemy_out[2]))
	check("loot_enemy 经验=20×30=600", int(enemy_out[22]) == 600, "got=%d" % int(enemy_out[22]))
	check("loot_enemy 掉落参考字段保留", int(enemy_out[18]) >= 0 and int(enemy_out[20]) >= 0 and int(enemy_out[21]) >= 0)

	print("V4_MONSTER_DROP_STAGE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
