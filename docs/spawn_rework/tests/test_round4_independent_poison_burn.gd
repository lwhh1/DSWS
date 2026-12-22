extends SceneTree

## 【独立验收 · 线程C】中毒/灼烧最大生命百分比（口径2）
## 独立回查：
##  A. periodic_damage：中毒(21)/灼烧(24) 每跳 = max(1, floor(maxHP*1%))；其他类型 0。
##  B. 表5 全部中毒/灼烧行（套装 + 武器特效追加行）：文案“每秒损失1%最大生命值”，
##     无旧固定跳伤数值/“每3秒”，v7 旧固定强度清零，v8 间隔=40（每秒一跳）。
##  C. 武器专属 SPECS 中毒/灼烧：文案百分比、iv=40，无固定跳伤。
##  D. 真实 CombatArena：英雄/敌怪单跳按各自 maxHP；低血量保底 1；多跳累计每跳相等；
##     中毒+灼烧独立叠加；高周期延长时长后仍每秒 1%。
##  E. 其他控制/持续类型未被改写。

var passed := 0
var failed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _simulate(arena: CombatArena, fighter: CombatFighter, type: int, duration: int, interval: int, start_hp: int) -> Dictionary:
	fighter.age = 0
	fighter._controls.clear()
	fighter._next_control_step = 0
	fighter.stats.hp = start_hp
	fighter.dead = false
	fighter.phase_ticks = 0
	var drops: Array = []
	var previous := start_hp
	fighter.apply_control(type, duration, 0, false, true, interval, -2)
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
	return { "drops": drops, "remaining": previous }

func _gen_pieces(lib: LegacyLibrary, set_id: int, cycle: int) -> Array:
	var out: Array = []
	for row in lib.tables[2].rows:
		if int(row.get("level_rule_cycle", 0)) != cycle:
			continue
		var link: Array = row.values[30]
		if int(link[0]) != 13 or int(link[1]) != set_id:
			continue
		if int(row.values[11]) < 1 or int(row.values[11]) > 4:
			continue
		out.append(int(row.id))
	out.sort()
	return out

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()

	# A. 取整规则
	var cases := [[100000, 1000], [999, 9], [100, 1], [99, 1], [200, 2], [199, 1], [1, 1], [0, 1], [-5, 1], [150, 1], [19999, 199]]
	var round_ok := true
	var detail := ""
	for pair in cases:
		var want := maxi(1, int(pair[0]) * 1 / 100)
		var gp := CombatControlRules.periodic_damage(21, int(pair[0]))
		var gb := CombatControlRules.periodic_damage(24, int(pair[0]))
		if gp != want or gb != want or gp != int(pair[1]):
			round_ok = false
			detail += "max=%d got=%d/%d want=%d; " % [int(pair[0]), gp, gb, int(pair[1])]
	check("poison/burn periodic_damage = max(1, floor(maxHP*1%))", round_ok, detail)
	check("non poison/burn types return 0 from periodic_damage",
		CombatControlRules.periodic_damage(22, 10000) == 0 and CombatControlRules.periodic_damage(27, 10000) == 0
		and CombatControlRules.periodic_damage(10, 10000) == 0)

	# B. 表5 全量扫描
	var dot_rows := 0
	var desc_ok := true
	var old_gone := true
	var field_ok := true
	var bad := ""
	for row in lib.tables[5].rows:
		var v: Array = row.values
		var t := int(v[4])
		if t != 21 and t != 24:
			continue
		dot_rows += 1
		var d := str(v[1])
		if d.find("每秒损失1%最大生命值") < 0:
			desc_ok = false
			bad += "id=%d desc=%s; " % [int(row.id), d]
		if d.find("点伤害") >= 0 or d.find("每3秒") >= 0:
			old_gone = false
			bad += "old:id=%d desc=%s; " % [int(row.id), d]
		if int(v[7]) != 0 or int(v[8]) != 40:
			field_ok = false
			bad += "field:id=%d v7=%d v8=%d; " % [int(row.id), int(v[7]), int(v[8])]
	check("table5 poison/burn row count present", dot_rows >= 25, "rows=%d" % dot_rows)
	check("all poison/burn descriptions say 每秒损失1%最大生命值", desc_ok, bad)
	check("old fixed damage / 每3秒 wording removed", old_gone, bad)
	check("legacy fixed strength cleared and interval=40 on all poison/burn rows", field_ok, bad)

	# C. 武器专属 SPECS
	var spec_count := 0
	var spec_ok := true
	for spec in WeaponSpecialEffectRules.SPECS:
		var t := int(spec.t)
		if t != 21 and t != 24:
			continue
		spec_count += 1
		var d := str(spec.d)
		if d.find("每秒损失1%最大生命值") < 0 or d.find("点伤害") >= 0 or int(spec.get("iv", 0)) != 40:
			spec_ok = false
	check("weapon special poison/burn specs: percent wording + iv=40", spec_ok and spec_count >= 5, "specs=%d" % spec_count)

	# E. 其他控制类型未被改成百分比文案
	var other_ok := true
	for row in lib.tables[5].rows:
		var v: Array = row.values
		if int(v[4]) in [22, 23, 25, 26, 27, 28, 39]:
			if str(v[1]).find("每秒损失1%最大生命值") >= 0:
				other_ok = false
	check("other control/持续 types untouched", other_ok)

	# D. 真实战斗
	var arena: CombatArena = load("res://presentation/combat_arena.gd").new()
	root.add_child(arena)
	var state := ProfileService.new_hero(lib, 0, "测试")
	state.erase("active_stage")
	state["level"] = 10
	arena.load_room(lib, 4, state)
	var enemies: Array = []
	for fighter in arena.fighters:
		if not fighter.hero_controlled:
			enemies.append(fighter)
	check("arena loaded hero+enemy", arena.hero != null and not enemies.is_empty(), "enemies=%d" % enemies.size())
	if arena.hero == null or enemies.is_empty():
		print("POISON_BURN_INDEPENDENT passed=%d failed=%d" % [passed, failed])
		quit(1)
		return
	var enemy: CombatFighter = enemies[0]
	var hero: CombatFighter = arena.hero

	# 敌怪单跳：100000 -> 1000
	enemy.stats.max_hp = 100000
	enemy.stats.hp = 100000
	enemy.dead = false
	enemy.phase_ticks = 0
	arena.apply_control_pulse(enemy, 21, 500, -2)
	check("enemy poison pulse: 1% of enemy maxHP (100000->1000), old 500 ignored", int(enemy.stats.hp) == 99000, "hp=%d" % int(enemy.stats.hp))
	enemy.stats.hp = 100000
	arena.apply_control_pulse(enemy, 24, 1000, -2)
	check("enemy burn pulse: 1% of enemy maxHP (100000->1000), old 1000 ignored", int(enemy.stats.hp) == 99000, "hp=%d" % int(enemy.stats.hp))
	# 低血量保底 1
	enemy.stats.max_hp = 99
	enemy.stats.hp = 50
	arena.apply_control_pulse(enemy, 21, 30, -2)
	check("enemy maxHP 99 floor->0 clamped to 1", int(enemy.stats.hp) == 49, "hp=%d" % int(enemy.stats.hp))
	# 缩放后实际血量 150000 -> 1500
	enemy.stats.max_hp = 150000
	enemy.stats.hp = 150000
	arena.apply_control_pulse(enemy, 24, 60, -2)
	check("scaled maxHP 150000 uses actual maxHP -> 1500", int(enemy.stats.hp) == 148500, "hp=%d" % int(enemy.stats.hp))

	# 英雄单跳：5000 -> 50
	hero.stats.max_hp = 5000
	hero.stats.hp = 5000
	hero.phase_ticks = 0
	hero.dead = false
	arena.apply_control_pulse(hero, 21, 30, -2)
	check("hero poison pulse: 1% of hero maxHP (5000->50)", int(hero.stats.hp) == 4950, "hp=%d" % int(hero.stats.hp))
	hero.stats.hp = 5000
	arena.apply_control_pulse(hero, 24, 60, -2)
	check("hero burn pulse: 1% of hero maxHP (5000->50)", int(hero.stats.hp) == 4950, "hp=%d" % int(hero.stats.hp))

	# 敌怪多跳：duration 200 / interval 40 / maxHP 100000 -> 每跳 1000
	enemy.stats.max_hp = 100000
	var poison_run := _simulate(arena, enemy, 21, 200, 40, 100000)
	var pd: Array = poison_run.drops
	var p_eq := not pd.is_empty()
	for d in pd:
		if int(d) != 1000:
			p_eq = false
	check("enemy poison multi-tick: every tick 1% maxHP", p_eq and pd.size() >= 5, "drops=%s" % str(pd))
	check("enemy poison cumulative equals ticks*1000", int(poison_run.remaining) == 100000 - pd.size() * 1000, "ticks=%d" % pd.size())

	# 英雄多跳：duration 120 / interval 40 / maxHP 5000 -> 每跳 50
	hero.stats.max_hp = 5000
	var burn_run := _simulate(arena, hero, 24, 120, 40, 5000)
	var hd: Array = burn_run.drops
	var h_eq := not hd.is_empty()
	for d in hd:
		if int(d) != 50:
			h_eq = false
	check("hero burn multi-tick: every tick 1% maxHP", h_eq and hd.size() >= 3, "drops=%s" % str(hd))

	# 中毒+灼烧独立叠加：200(5跳) + 120(3跳)，maxHP 100000
	enemy.stats.max_hp = 100000
	enemy.stats.hp = 100000
	enemy.dead = false
	enemy.phase_ticks = 0
	enemy.age = 0
	enemy._controls.clear()
	enemy._next_control_step = 0
	enemy.apply_control(21, 200, 0, false, true, 40, -2)
	enemy.apply_control(24, 120, 0, false, true, 40, -2)
	for step in range(1, 320):
		enemy.age = step
		if enemy._next_control_step > 0 and enemy.age >= enemy._next_control_step:
			enemy._advance_controls()
		if enemy._controls.is_empty():
			break
	check("poison+burn coexist: cumulative = (5+3)*1000", int(enemy.stats.hp) == 100000 - 8 * 1000, "hp=%d" % int(enemy.stats.hp))

	# 高周期延长时长仍每秒 1%
	EquipmentLevelRules.ensure_for_level(lib, 200)
	var p1 := _gen_pieces(lib, 0, 1)
	var p2 := _gen_pieces(lib, 0, 2)
	check("high-cycle set0 has 4 armor pieces cycle1/2", p1.size() == 4 and p2.size() == 4)
	if p1.size() == 4 and p2.size() == 4:
		var eff1 := EquipmentRules.active_suit_effects(lib, [{ "id": int(p1[0]) }, { "id": int(p1[1]) }])
		var poison1 := -1
		for eid in eff1:
			if int(lib.tables[5].rows[int(eid)].values[4]) == 21:
				poison1 = int(eid)
		var eff2 := EquipmentRules.active_suit_effects(lib, [{ "id": int(p2[0]) }, { "id": int(p2[1]) }])
		var poison2 := -1
		for eid in eff2:
			if int(lib.tables[5].rows[int(eid)].values[4]) == 21:
				poison2 = int(eid)
		check("cycle1/cycle2 poison rows resolved", poison1 >= 0 and poison2 >= 0)
		if poison1 >= 0 and poison2 >= 0:
			var r1: Array = lib.tables[5].rows[poison1].values
			var r2: Array = lib.tables[5].rows[poison2].values
			check("high-cycle poison desc keeps percent wording and extended duration",
				str(r1[1]).find("持续11秒") >= 0 and str(r1[1]).find("每秒损失1%最大生命值") >= 0
				and str(r2[1]).find("持续12秒") >= 0 and str(r2[1]).find("每秒损失1%最大生命值") >= 0,
				"%s | %s" % [str(r1[1]), str(r2[1])])
			check("high-cycle poison duration 440->480 ticks", int(r1[6]) == 440 and int(r2[6]) == 480)
			enemy.stats.max_hp = 100000
			var run1 := _simulate(arena, enemy, 21, int(r1[6]), 40, 100000)
			enemy.stats.max_hp = 100000
			var run2 := _simulate(arena, enemy, 21, int(r2[6]), 40, 100000)
			var d1: Array = run1.drops
			var d2: Array = run2.drops
			var pct_ok := not d1.is_empty() and not d2.is_empty()
			for d in d1:
				if int(d) != 1000:
					pct_ok = false
			for d in d2:
				if int(d) != 1000:
					pct_ok = false
			check("cycle1/cycle2 extended poison ticks remain 1% maxHP each", pct_ok, "c1=%s c2=%s" % [str(d1), str(d2)])
			check("cycle2 longer duration yields more ticks than cycle1", d2.size() > d1.size(), "c1=%d c2=%d" % [d1.size(), d2.size()])

	print("POISON_BURN_INDEPENDENT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
