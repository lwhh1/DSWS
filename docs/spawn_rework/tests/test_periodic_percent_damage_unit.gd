extends SceneTree

## 中毒/灼烧百分比最大生命值伤害单元测试：
## 1) 表5所有中毒/灼烧来源描述/字段已统一（含基底、粉红、红、武器特效行）；
## 2) 每跳 = max(1, floor(MaxHP * 1%))，英雄/敌怪均按自身实际 max_hp；
## 3) 持续时间内多跳累计，高周期延长持续时间后仍 1%/跳，旧固定伤害不再出现；
## 4) 中毒+灼烧独立结算；其他控制/持续效果不变；双分支（正常/低难度）通用。

var passed := 0
var failed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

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

func _simulate_control(arena: CombatArena, fighter: CombatFighter, type: int, duration: int, interval: int, start_hp: int) -> Dictionary:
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
	return { "drops" : drops, "remaining_hp" : previous }

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()

	# ---- 1. 表5 所有中毒/灼烧行文案/字段统一（含武器特效追加行） ----
	var dot_rows := 0
	var desc_ok := true
	var old_text_gone := true
	var fields_ok := true
	var bad_detail := ""
	for row in lib.tables[5].rows:
		var v: Array = row.values
		var type := int(v[4])
		if type != 21 and type != 24: continue
		dot_rows += 1
		var d := str(v[1])
		if d.find("每秒损失1%最大生命值") < 0:
			desc_ok = false
			bad_detail += "id=%d desc=%s; " % [int(row.id), d]
		if d.find("点伤害") >= 0 or d.find("每3秒") >= 0:
			old_text_gone = false
			bad_detail += "old:id=%d desc=%s; " % [int(row.id), d]
		if int(v[7]) != 0 or int(v[8]) != 40:
			fields_ok = false
			bad_detail += "field:id=%d v7=%d v8=%d; " % [int(row.id), int(v[7]), int(v[8])]
	check("all table5 poison/burn rows (set+weapon) normalized", dot_rows >= 25, "rows=%d" % dot_rows)
	check("all poison/burn descriptions say 每秒损失1%最大生命值", desc_ok, bad_detail)
	check("old fixed damage wording removed from all poison/burn descriptions", old_text_gone, bad_detail)
	check("legacy fixed strength cleared and burn interval=40 (1s) on all poison/burn rows", fields_ok, bad_detail)
	var spec_ok := true
	var spec_count := 0
	for spec in WeaponSpecialEffectRules.SPECS:
		var t := int(spec.t)
		if t != 21 and t != 24: continue
		spec_count += 1
		var d := str(spec.d)
		if d.find("每秒损失1%最大生命值") < 0 or d.find("点伤害") >= 0 or int(spec.get("iv", 0)) != 40:
			spec_ok = false
	check("weapon special specs poison/burn descriptions+interval updated", spec_ok and spec_count >= 5, "specs=%d" % spec_count)
	# 其他控制类型未被改写
	var stun_ok := true
	for row in lib.tables[5].rows:
		var v: Array = row.values
		if int(v[4]) == 22:
			if str(v[1]).find("每秒损失1%最大生命值") >= 0:
				stun_ok = false
	check("other control types untouched", stun_ok)

	# ---- 2. 取整规则：floor(maxHP*1%) 且至少 1 ----
	var cases := [ [ 100000 , 1000 ] , [ 999 , 9 ] , [ 100 , 1 ] , [ 99 , 1 ] , [ 200 , 2 ] , [ 199 , 1 ] , [ 1 , 1 ] , [ 0 , 1 ] , [ -5 , 1 ] , [ 150 , 1 ] , [ 19999 , 199 ] ]
	var rounding_ok := true
	var rounding_detail := ""
	for pair in cases:
		var expected := maxi(1, int(pair[0]) * 1 / 100)
		var got := CombatControlRules.periodic_damage(21, int(pair[0]))
		var got_burn := CombatControlRules.periodic_damage(24, int(pair[0]))
		if got != expected or got_burn != expected or got != int(pair[1]):
			rounding_ok = false
			rounding_detail += "max=%d got=%d/%d want=%d; " % [int(pair[0]), got, got_burn, int(pair[1])]
	check("periodic_damage = max(1, floor(maxHP*1%)) for poison and burn", rounding_ok, rounding_detail)
	check("non poison/burn type returns 0 from periodic_damage", CombatControlRules.periodic_damage(22, 10000) == 0 and CombatControlRules.periodic_damage(10, 10000) == 0)

	# ---- 3. 真实 CombatArena：英雄/敌怪单跳、多跳累计、旧固定伤害不再出现 ----
	var arena: CombatArena = load("res://presentation/combat_arena.gd").new()
	root.add_child(arena)
	var state := ProfileService.new_hero(lib, 0, "测试")
	state.erase("active_stage")
	state["level"] = 10
	arena.load_room(lib, 4, state)
	var enemies: Array = []
	for fighter in arena.fighters:
		if not fighter.hero_controlled: enemies.append(fighter)
	check("CombatArena loaded hero+enemy", arena.hero != null and not enemies.is_empty(), "enemies=%d" % enemies.size())
	if arena.hero == null or enemies.is_empty():
		print("PERIODIC_PERCENT_DAMAGE_UNIT passed=%d failed=%d" % [passed, failed])
		quit(1)
		return
	var enemy: CombatFighter = enemies[0]
	var hero: CombatFighter = arena.hero

	# 敌怪单跳：maxHP=100000 -> 1000，忽略旧固定值 500/1000
	enemy.stats.max_hp = 100000
	enemy.stats.hp = 100000
	enemy.dead = false
	enemy.phase_ticks = 0
	arena.apply_control_pulse(enemy, 21, 500, -2)
	check("enemy poison single pulse: 1% of enemy maxHP (100000->1000), old 500 ignored", int(enemy.stats.hp) == 99000, "hp=%d" % int(enemy.stats.hp))
	enemy.stats.hp = 100000
	arena.apply_control_pulse(enemy, 24, 1000, -2)
	check("enemy burn single pulse: 1% of enemy maxHP (100000->1000), old 1000 ignored", int(enemy.stats.hp) == 99000, "hp=%d" % int(enemy.stats.hp))
	# 低血量目标保底 1（floor(99*1%)=0 -> 1）
	enemy.stats.max_hp = 99
	enemy.stats.hp = 50
	arena.apply_control_pulse(enemy, 21, 30, -2)
	check("enemy low maxHP 99 floor->0 clamped to 1", int(enemy.stats.hp) == 49, "hp=%d" % int(enemy.stats.hp))
	# 模拟低难度血量倍率：maxHP=150000（1.5x 缩放后实际值）-> 1500
	enemy.stats.max_hp = 150000
	enemy.stats.hp = 150000
	arena.apply_control_pulse(enemy, 24, 60, -2)
	check("scaled maxHP 150000 uses actual maxHP -> 1500", int(enemy.stats.hp) == 148500, "hp=%d" % int(enemy.stats.hp))

	# 英雄目标单跳：maxHP=5000 -> 50
	hero.stats.max_hp = 5000
	hero.stats.hp = 5000
	hero.phase_ticks = 0
	hero.dead = false
	arena.apply_control_pulse(hero, 21, 30, -2)
	check("hero poison single pulse: 1% of hero maxHP (5000->50)", int(hero.stats.hp) == 4950, "hp=%d" % int(hero.stats.hp))
	hero.stats.hp = 5000
	arena.apply_control_pulse(hero, 24, 60, -2)
	check("hero burn single pulse: 1% of hero maxHP (5000->50)", int(hero.stats.hp) == 4950, "hp=%d" % int(hero.stats.hp))

	# 敌怪多跳：duration=200 (5s), interval=40 (1s), maxHP=100000 -> 每跳1000
	enemy.stats.max_hp = 100000
	var poison_run := _simulate_control(arena, enemy, 21, 200, 40, 100000)
	var drops: Array = poison_run.drops
	var all_equal := not drops.is_empty()
	for d in drops:
		if int(d) != 1000: all_equal = false
	check("enemy poison multi-tick: every tick is 1% maxHP", all_equal and drops.size() >= 5, "drops=%s" % str(drops))
	check("enemy poison multi-tick cumulative equals ticks*1000", int(poison_run.remaining_hp) == 100000 - drops.size() * 1000, "ticks=%d hp=%d" % [drops.size(), int(poison_run.remaining_hp)])

	# 英雄多跳：duration=120 (3s), interval=40, maxHP=5000 -> 每跳50
	hero.stats.max_hp = 5000
	var burn_run := _simulate_control(arena, hero, 24, 120, 40, 5000)
	var hero_drops: Array = burn_run.drops
	var hero_equal := not hero_drops.is_empty()
	for d in hero_drops:
		if int(d) != 50: hero_equal = false
	check("hero burn multi-tick: every tick is 1% maxHP", hero_equal and hero_drops.size() >= 3, "drops=%s" % str(hero_drops))

	# 同时存在：中毒 duration=200 (5跳) + 灼烧 duration=120 (3跳) 独立结算，maxHP=100000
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
	var expected_poison_ticks := 0
	var expected_burn_ticks := 0
	# 按现有 _advance_controls 调度规则（到期当 tick 先移除不再跳）：duration 200/interval40 -> 5跳；120/40 -> 3跳
	expected_poison_ticks = 5
	expected_burn_ticks = 3
	check("poison+burn coexist independently: cumulative equals sum of both tick streams", int(enemy.stats.hp) == 100000 - (expected_poison_ticks + expected_burn_ticks) * 1000, "hp=%d poison_ticks=%d burn_ticks=%d" % [int(enemy.stats.hp), expected_poison_ticks, expected_burn_ticks])

	# ---- 4. 高周期延长的中毒持续时间同样 1%/跳，描述与实战一致 ----
	EquipmentLevelRules.ensure_for_level(lib, 200)
	var set0_cycle1 := _gen_items_for_set(lib, 0, 1)
	var set0_cycle2 := _gen_items_for_set(lib, 0, 2)
	check("high-cycle set0 has generated 4 armor pieces in cycle1/2", set0_cycle1.size() == 4 and set0_cycle2.size() == 4)
	if set0_cycle1.size() == 4 and set0_cycle2.size() == 4:
		var eff1 := EquipmentRules.active_suit_effects(lib, [ { "id" : int(set0_cycle1[0]) }, { "id" : int(set0_cycle1[1]) } ])
		var poison1 := -1
		for eid in eff1:
			if int(lib.tables[5].rows[int(eid)].values[4]) == 21: poison1 = int(eid)
		var eff2 := EquipmentRules.active_suit_effects(lib, [ { "id" : int(set0_cycle2[0]) }, { "id" : int(set0_cycle2[1]) } ])
		var poison2 := -1
		for eid in eff2:
			if int(lib.tables[5].rows[int(eid)].values[4]) == 21: poison2 = int(eid)
		check("cycle1/cycle2 poison effects resolved", poison1 >= 0 and poison2 >= 0)
		if poison1 >= 0 and poison2 >= 0:
			var r1: Array = lib.tables[5].rows[poison1].values
			var r2: Array = lib.tables[5].rows[poison2].values
			check("high-cycle poison descriptions keep percent wording and extended duration", str(r1[1]).find("持续11秒") >= 0 and str(r1[1]).find("每秒损失1%最大生命值") >= 0 and str(r2[1]).find("持续12秒") >= 0 and str(r2[1]).find("每秒损失1%最大生命值") >= 0, "%s | %s" % [str(r1[1]), str(r2[1])])
			check("high-cycle poison duration extended 440->480 ticks", int(r1[6]) == 440 and int(r2[6]) == 480)
			enemy.stats.max_hp = 100000
			var run1 := _simulate_control(arena, enemy, 21, int(r1[6]), 40, 100000)
			enemy.stats.max_hp = 100000
			var run2 := _simulate_control(arena, enemy, 21, int(r2[6]), 40, 100000)
			var d1: Array = run1.drops
			var d2: Array = run2.drops
			var pct_ok := not d1.is_empty() and not d2.is_empty()
			for d in d1:
				if int(d) != 1000: pct_ok = false
			for d in d2:
				if int(d) != 1000: pct_ok = false
			check("cycle1/cycle2 extended poison ticks remain 1% maxHP each", pct_ok, "c1=%s c2=%s" % [str(d1), str(d2)])
			check("cycle2 longer duration yields more total ticks than cycle1", d2.size() > d1.size(), "c1=%d c2=%d" % [d1.size(), d2.size()])

	print("PERIODIC_PERCENT_DAMAGE_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)