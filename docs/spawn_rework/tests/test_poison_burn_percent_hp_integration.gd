extends SceneTree

## thread_d 独立验收 · 集成层（真实 CombatArena / CombatFighter 结算路径）。
## 覆盖：英雄与敌怪各自按自身 maxHP；单跳=1%maxHP（向下取整、保底 1）；多跳累计；
## 中毒+灼烧共存独立结算；旧固定强度数值被忽略；高周期延长时长后每跳仍 1%；
## 其他控制类型（眩晕）仍走原固定值路径。双分支通用。

var passed := 0
var failed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _reset(fighter: CombatFighter, max_hp: int, start_hp: int = -1) -> void:
	fighter.age = 0
	fighter._controls.clear()
	fighter._next_control_step = 0
	fighter.stats.max_hp = max_hp
	fighter.stats.hp = max_hp if start_hp < 0 else start_hp
	fighter.dead = false
	fighter.phase_ticks = 0

func _simulate(fighter: CombatFighter, type: int, duration: int, interval: int, start_hp: int) -> Dictionary:
	fighter.apply_control(type, duration, 0, false, true, interval, -2)
	var drops: Array = []
	var previous := start_hp
	for step in range(1, duration + interval * 2 + 5):
		fighter.age = step
		if fighter._next_control_step > 0 and fighter.age >= fighter._next_control_step:
			fighter._advance_controls()
		var current := int(fighter.stats.hp)
		if current != previous:
			drops.append(previous - current)
			previous = current
		if fighter._controls.is_empty():
			break
	return { "drops": drops, "remaining_hp": previous }

func _gen_items_for_set(lib: LegacyLibrary, set_id: int, cycle: int) -> Array:
	var result: Array = []
	for row in lib.tables[2].rows:
		if int(row.get("level_rule_cycle", 0)) != cycle: continue
		var link: Array = row.values[30]
		if int(link[0]) != 13 or int(link[1]) != set_id: continue
		var slot := int(row.values[11])
		if slot < 1 or slot > 4: continue
		result.append(int(row.id))
	result.sort()
	return result

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()

	var arena: CombatArena = load("res://presentation/combat_arena.gd").new()
	root.add_child(arena)
	var state := ProfileService.new_hero(lib, 0, "测试")
	state.erase("active_stage")
	state["level"] = 10
	arena.load_room(lib, 4, state)
	var enemies: Array = []
	for fighter in arena.fighters:
		if not fighter.hero_controlled: enemies.append(fighter)
	check("arena loaded hero + enemy", arena.hero != null and not enemies.is_empty(), "enemies=%d" % enemies.size())
	if arena.hero == null or enemies.is_empty():
		print("POISON_BURN_PERCENT_HP_INTEGRATION passed=%d failed=%d" % [passed, failed])
		quit(1)
		return
	var enemy: CombatFighter = enemies[0]
	var hero: CombatFighter = arena.hero

	# ---- 1. 敌怪单跳：按敌怪自身 maxHP；旧固定强度（30/500/1000）被忽略 ----
	_reset(enemy, 100000)
	arena.apply_control_pulse(enemy, 21, 500, -2)
	check("enemy poison pulse: 1% own maxHP (100000->1000), old 500 ignored", int(enemy.stats.hp) == 99000, "hp=%d" % int(enemy.stats.hp))
	_reset(enemy, 100000)
	arena.apply_control_pulse(enemy, 24, 1000, -2)
	check("enemy burn pulse: 1% own maxHP (100000->1000), old 1000 ignored", int(enemy.stats.hp) == 99000, "hp=%d" % int(enemy.stats.hp))

	# ---- 2. 英雄单跳：按英雄自身 maxHP ----
	_reset(hero, 5000)
	arena.apply_control_pulse(hero, 21, 30, -2)
	check("hero poison pulse: 1% own maxHP (5000->50)", int(hero.stats.hp) == 4950, "hp=%d" % int(hero.stats.hp))
	_reset(hero, 5000)
	arena.apply_control_pulse(hero, 24, 60, -2)
	check("hero burn pulse: 1% own maxHP (5000->50)", int(hero.stats.hp) == 4950, "hp=%d" % int(hero.stats.hp))

	# ---- 3. 无法整除 maxHP：向下取整，保底 1 ----
	_reset(enemy, 999)
	arena.apply_control_pulse(enemy, 21, 30, -2)
	check("maxHP 999 -> floor 9", int(enemy.stats.hp) == 990, "hp=%d" % int(enemy.stats.hp))
	_reset(enemy, 199)
	arena.apply_control_pulse(enemy, 24, 60, -2)
	check("maxHP 199 -> floor 1 (>=1)", int(enemy.stats.hp) == 198, "hp=%d" % int(enemy.stats.hp))
	_reset(enemy, 99, 50)
	arena.apply_control_pulse(enemy, 21, 30, -2)
	check("maxHP 99 floor->0 clamped to 1", int(enemy.stats.hp) == 49, "hp=%d" % int(enemy.stats.hp))

	# ---- 4. 敌怪中毒多跳：duration 400/interval 40 -> 10 跳，每跳 1000 ----
	_reset(enemy, 100000)
	var poison_run := _simulate(enemy, 21, 400, 40, 100000)
	var p_drops: Array = poison_run.drops
	var p_equal := not p_drops.is_empty()
	for d in p_drops:
		if int(d) != 1000: p_equal = false
	check("enemy poison multi-tick: every tick 1% maxHP", p_equal and p_drops.size() == 10, "drops=%s" % str(p_drops))
	check("enemy poison cumulative = ticks*1000", int(poison_run.remaining_hp) == 100000 - p_drops.size() * 1000, "hp=%d" % int(poison_run.remaining_hp))

	# ---- 5. 敌怪灼烧多跳：duration 600/interval 40（每秒跳）-> 15 跳，每跳 1000 ----
	_reset(enemy, 100000)
	var burn_run := _simulate(enemy, 24, 600, 40, 100000)
	var b_drops: Array = burn_run.drops
	var b_equal := not b_drops.is_empty()
	for d in b_drops:
		if int(d) != 1000: b_equal = false
	check("enemy burn multi-tick: every tick 1% maxHP, 1s interval", b_equal and b_drops.size() == 15, "drops=%s" % str(b_drops))
	check("enemy burn cumulative = ticks*1000", int(burn_run.remaining_hp) == 100000 - b_drops.size() * 1000, "hp=%d" % int(burn_run.remaining_hp))

	# ---- 6. 英雄灼烧多跳：duration 120/40 -> 3 跳，每跳 50 ----
	_reset(hero, 5000)
	var hero_run := _simulate(hero, 24, 120, 40, 5000)
	var h_drops: Array = hero_run.drops
	var h_equal := not h_drops.is_empty()
	for d in h_drops:
		if int(d) != 50: h_equal = false
	check("hero burn multi-tick: every tick 1% own maxHP", h_equal and h_drops.size() == 3, "drops=%s" % str(h_drops))

	# ---- 7. 中毒+灼烧共存：毒 200/40(5跳) + 灼 120/40(3跳)，合计 8 跳 × 1000 ----
	_reset(enemy, 100000)
	enemy.apply_control(21, 200, 0, false, true, 40, -2)
	enemy.apply_control(24, 120, 0, false, true, 40, -2)
	for step in range(1, 320):
		enemy.age = step
		if enemy._next_control_step > 0 and enemy.age >= enemy._next_control_step:
			enemy._advance_controls()
		if enemy._controls.is_empty():
			break
	var total_dropped := 100000 - int(enemy.stats.hp)
	check("poison+burn coexist: cumulative 8 ticks x1000", total_dropped == 8000, "dropped=%d hp=%d" % [total_dropped, int(enemy.stats.hp)])

	# ---- 8. 其他控制类型（眩晕 22）仍走原固定值路径，不被百分比改写 ----
	_reset(enemy, 100000)
	arena.apply_control_pulse(enemy, 22, 50, -2)
	check("stun pulse still uses passed fixed amount 50 (not 1% maxHP)", int(enemy.stats.hp) == 99950, "hp=%d" % int(enemy.stats.hp))

	# ---- 9. 高周期延长持续时间：每跳仍 1% maxHP，周期更长跳数更多 ----
	EquipmentLevelRules.ensure_for_level(lib, 200)
	var c1 := _gen_items_for_set(lib, 0, 1)
	var c2 := _gen_items_for_set(lib, 0, 2)
	check("high-cycle set0 generated 4 pieces cycle1/cycle2", c1.size() == 4 and c2.size() == 4, "c1=%d c2=%d" % [c1.size(), c2.size()])
	if c1.size() == 4 and c2.size() == 4:
		var eff1 := EquipmentRules.active_suit_effects(lib, [{"id": int(c1[0])}, {"id": int(c1[1])}])
		var eff2 := EquipmentRules.active_suit_effects(lib, [{"id": int(c2[0])}, {"id": int(c2[1])}])
		var p1 := -1
		var p2 := -1
		for eid in eff1:
			if int(lib.tables[5].rows[int(eid)].values[4]) == 21: p1 = int(eid)
		for eid in eff2:
			if int(lib.tables[5].rows[int(eid)].values[4]) == 21: p2 = int(eid)
		check("cycle1/cycle2 poison effects resolved", p1 >= 0 and p2 >= 0)
		if p1 >= 0 and p2 >= 0:
			var r1: Array = lib.tables[5].rows[p1].values
			var r2: Array = lib.tables[5].rows[p2].values
			check("high-cycle poison desc keeps percent wording",
				str(r1[1]).find("1%最大生命值") >= 0 and str(r2[1]).find("1%最大生命值") >= 0, "%s | %s" % [str(r1[1]), str(r2[1])])
			check("high-cycle poison rows also clear fixed strength v7 and keep interval 40",
				int(r1[7]) == 0 and int(r1[8]) == 40 and int(r2[7]) == 0 and int(r2[8]) == 40,
				"r1 v7=%d v8=%d; r2 v7=%d v8=%d" % [int(r1[7]), int(r1[8]), int(r2[7]), int(r2[8])])
			_reset(enemy, 100000)
			var run1 := _simulate(enemy, 21, int(r1[6]), 40, 100000)
			_reset(enemy, 100000)
			var run2 := _simulate(enemy, 21, int(r2[6]), 40, 100000)
			var d1: Array = run1.drops
			var d2: Array = run2.drops
			var pct_ok := not d1.is_empty() and not d2.is_empty()
			for d in d1:
				if int(d) != 1000: pct_ok = false
			for d in d2:
				if int(d) != 1000: pct_ok = false
			check("high-cycle extended poison ticks remain 1% maxHP each", pct_ok, "c1=%s c2=%s" % [str(d1), str(d2)])
			check("cycle2 longer duration yields more ticks than cycle1", d2.size() > d1.size(), "c1=%d c2=%d" % [d1.size(), d2.size()])

	print("POISON_BURN_PERCENT_HP_INTEGRATION passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
