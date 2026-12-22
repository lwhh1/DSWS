extends SceneTree

## thread_d 独立验收 · 单元层（中毒/灼烧 = 目标最大 HP 1%/跳）。
## 覆盖：表5 全部毒/灼行（基底/敌人档位/武器特效）字段与文案；periodic_damage 取整保底；
## 其他控制/回复类型未被改写；概率/叠加/持续时间保留；武器特效规格同步。
## 双分支通用（normal / easy 各自副本运行）。

var passed := 0
var failed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()

	# ---- 1. 表5 全部 type21(中毒)/24(灼烧) 行字段与文案 ----
	var dot_rows := 0
	var desc_ok := true
	var old_text_gone := true
	var fields_ok := true
	var chance_stack_ok := true
	var bad := ""
	for row in lib.tables[5].rows:
		var v: Array = row.values
		var type := int(v[4])
		if type != 21 and type != 24: continue
		dot_rows += 1
		var d := str(v[1])
		if d.find("1%最大生命值") < 0:
			desc_ok = false
			bad += "desc:id=%d %s; " % [int(row.id), d]
		if d.find("点伤害") >= 0 or d.find("每3秒") >= 0 or d.find("每秒造成") >= 0:
			old_text_gone = false
			bad += "old:id=%d %s; " % [int(row.id), d]
		# v7=旧每跳固定伤害必须清零；v8=间隔必须 40 tick（1 秒）
		if int(v[7]) != 0 or int(v[8]) != 40:
			fields_ok = false
			bad += "field:id=%d v7=%d v8=%d; " % [int(row.id), int(v[7]), int(v[8])]
		# 概率 v3 与叠加方式 v9 保留基线（v3>0，v9==0 不可叠加取大）
		if int(v[3]) <= 0 or int(v[9]) != 0:
			chance_stack_ok = false
			bad += "chance:id=%d v3=%d v9=%d; " % [int(row.id), int(v[3]), int(v[9])]
	check("table5 poison/burn rows present (baseline 25)", dot_rows == 25, "rows=%d" % dot_rows)
	check("all poison/burn descriptions say 1%最大生命值", desc_ok, bad)
	check("old fixed damage wording removed from all poison/burn descriptions", old_text_gone, bad)
	check("legacy fixed strength v7 cleared; interval v8=40 (1s) on all poison/burn rows", fields_ok, bad)
	check("probability v3 and stack mode v9 preserved", chance_stack_ok, bad)

	# ---- 2. 持续时间保留基线：中毒 400 tick(10s) / 灼烧 600 tick(15s) ----
	var dur_ok := true
	var dur_bad := ""
	for row in lib.tables[5].rows:
		var v: Array = row.values
		var type := int(v[4])
		if type != 21 and type != 24: continue
		var want := 400 if type == 21 else 600
		if int(v[6]) != want:
			dur_ok = false
			dur_bad += "id=%d type=%d v6=%d; " % [int(row.id), type, int(v[6])]
	check("poison duration 400 ticks / burn duration 600 ticks preserved", dur_ok, dur_bad)

	# ---- 3. periodic_damage 取整：max(1, floor(maxHP*1%))，毒/灼一致 ----
	var cases := [ [100000, 1000], [999, 9], [100, 1], [99, 1], [200, 2], [199, 1], [1, 1], [0, 1], [-5, 1], [150, 1], [19999, 199], [1234, 12] ]
	var round_ok := true
	var round_bad := ""
	for pair in cases:
		var want := maxi(1, int(pair[0]) * 1 / 100)
		var got_p := CombatControlRules.periodic_damage(21, int(pair[0]))
		var got_b := CombatControlRules.periodic_damage(24, int(pair[0]))
		if got_p != want or got_b != want or got_p != int(pair[1]):
			round_ok = false
			round_bad += "max=%d got=%d/%d want=%d; " % [int(pair[0]), got_p, got_b, int(pair[1])]
	check("periodic_damage = max(1, floor(maxHP*1%)) poison==burn", round_ok, round_bad)
	check("non poison/burn type returns 0 from periodic_damage",
		CombatControlRules.periodic_damage(22, 10000) == 0 and CombatControlRules.periodic_damage(10, 10000) == 0
		and CombatControlRules.periodic_damage(37, 10000) == 0 and CombatControlRules.periodic_damage(38, 10000) == 0)
	check("percent constant = 1, interval constant = 40 ticks",
		CombatControlRules.PERIODIC_MAX_HP_PERCENT == 1 and CombatControlRules.PERIODIC_INTERVAL == 40)

	# ---- 4. 其他控制类型未被百分比口径污染 ----
	var other_ok := true
	var other_bad := ""
	for row in lib.tables[5].rows:
		var v: Array = row.values
		var type := int(v[4])
		if type == 21 or type == 24: continue
		if str(v[1]).find("1%最大生命值") >= 0:
			other_ok = false
			other_bad += "id=%d type=%d %s; " % [int(row.id), type, str(v[1])]
	check("only poison/burn carry percent wording; stun/freeze/slow/weak/recovery untouched", other_ok, other_bad)

	# ---- 5. 武器特效规格：毒/灼描述百分比、间隔 40、不再声明固定强度 ----
	var spec_ok := true
	var spec_count := 0
	var spec_bad := ""
	for spec in WeaponSpecialEffectRules.SPECS:
		var t := int(spec.t)
		if t != 21 and t != 24: continue
		spec_count += 1
		var d := str(spec.d)
		if d.find("1%最大生命值") < 0 or d.find("点伤害") >= 0 or int(spec.get("iv", 0)) != 40 or spec.has("str"):
			spec_ok = false
			spec_bad += "%s; " % d
	check("weapon special specs poison/burn: percent desc, iv=40, no fixed str", spec_ok and spec_count == 5, "specs=%d %s" % [spec_count, spec_bad])

	# ---- 6. 校验器允许灼烧 40 tick 间隔（PULSE_INTERVALS 含 40） ----
	check("validator accepts burn interval 40 (PULSE_INTERVALS BURN contains 40)",
		CombatControlRules.PULSE_INTERVALS[CombatControlRules.BURN].has(40))
	check("poison interval 40 remains valid", CombatControlRules.PULSE_INTERVALS[CombatControlRules.POISON].has(40))

	print("POISON_BURN_PERCENT_HP_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
