extends SceneTree
## 装备等级斜率 / 范围 单元测试：
## - gold 斜率表覆盖防具 (role,slot,col)，r1s3 关键斜率与基线数值核对；
## - 全部动态行（全职业/槽位/品质 q4..q7/cycle1..7）min<=max；
## - roll_base 大量种子落在 [min,max] 内；
## - Lv24 绿九曲镇魔带 vs 高周期红血涯七殇腰：基础属性与战力同步明显提升。

var failed := 0
var passed := 0

const STAT_NAMES := [ "max_hp", "defense_percent", "max_resource", "attack", "defense", "attack_percent", "hit", "dodge", "critical" ]

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	EquipmentLevelRules.ensure_for_level(lib, 460)

	var state: Dictionary = lib.get_meta("equipment_level_rules_state")
	var gs: Dictionary = state.get("gold_slope", {})
	var gen: Dictionary = state.get("generated", {})
	print("== gold slope size ==", gs.size())
	check("gold slope table non-empty", gs.size() > 0, "size=%d" % gs.size())

	# 防具 r1s3 关键列斜率（v6 品质基准 q2 紫=1，新 1-60 表 ×1.08/5级）：max_hp col12 +15/步；critical col28 +7/步（旧 v5 11/5、v4 50/40 已废弃）
	check("r1s3 max_hp slope = 15 (v6 8%/5-level curve, purple=1)", int(gs.get([1, 3, 12], -999)) == 15, "v=%d" % int(gs.get([1, 3, 12], -999)))
	check("r1s3 defense min slope > 0", int(gs.get([1, 3, 20], -999)) > 0, "v=%d" % int(gs.get([1, 3, 20], -999)))
	check("r1s3 attack_percent min slope > 0", int(gs.get([1, 3, 22], -999)) > 0, "v=%d" % int(gs.get([1, 3, 22], -999)))
	check("r1s3 critical slope = 7 (v6 8%/5-level curve, purple=1)", int(gs.get([1, 3, 28], -999)) == 7, "v=%d" % int(gs.get([1, 3, 28], -999)))
	check("weapon slot0 slope present", gs.has([1, 0, 12]) or gs.has([0, 0, 12]))

	# r1s3 q4 基线 5..65 级数值打印核对
	print("== r1s3 q4 baseline levels ==")
	var baseline_rows: Array = []
	for row in lib.tables[2].rows.slice(0, EquipmentLevelRules.baseline_size(lib)):
		var v: Array = row.values
		if int(v[2]) == 4 and int(v[8]) == 1 and int(v[11]) == 3:
			baseline_rows.append(row)
	baseline_rows.sort_custom(func(a, b): return int(a.values[5]) < int(b.values[5]))
	var hp_growth_ok := true
	var prev_hp := -1
	for row in baseline_rows:
		var v: Array = row.values
		var hp := int(v[12])
		print("  L=%d %s hp=%d def=[%d,%d] atk%%=[%d,%d] crit=%d" % [
			int(v[5]), str(v[0]), hp, int(v[20]), int(v[21]), int(v[22]), int(v[23]), int(v[28])])
		if prev_hp >= 0 and hp <= prev_hp: hp_growth_ok = false
		prev_hp = hp
	check("r1s3 q4 hp grows monotonically 5->65", hp_growth_ok, "levels=%d" % baseline_rows.size())

	# 全动态行 min<=max；cycle 覆盖 1..7；全职业/槽位/品质
	print("== generated rows range check ==")
	var range_ok := true
	var cycles: Dictionary = {}
	var roles: Dictionary = {}
	var slots: Dictionary = {}
	var qualities: Dictionary = {}
	var range_detail := ""
	for gid in gen.keys():
		var row: Dictionary = lib.tables[2].rows[int(gid)]
		var v: Array = row.values
		var cycle := int(gen[gid].get("cycle", -1))
		cycles[cycle] = 1
		roles[int(v[8])] = 1
		slots[int(v[11])] = 1
		qualities[int(v[2])] = 1
		for index in range(9):
			var lo := 12 + index * 2
			var hi := lo + 1
			if int(v[lo]) > int(v[hi]):
				range_ok = false
				range_detail = "id=%d col%d/%d" % [int(gid), lo, hi]
	check("every generated row keeps min<=max", range_ok, range_detail)
	check("generated cycles reach 7", cycles.has(7), "cycles=%s" % str(cycles.keys()))
	check("generated roles cover 0..1", roles.has(0) and roles.has(1), "roles=%s" % str(roles.keys()))
	check("generated slots cover weapon 0 and armor 1..4", slots.has(0) and slots.has(1) and slots.has(3) and slots.has(4))
	check("generated qualities cover q4..q7", qualities.has(4) and qualities.has(5) and qualities.has(6) and qualities.has(7),
		"q=%s" % str(qualities.keys()))

	# roll_base 大量种子落在 [min,max]
	var random := RandomNumberGenerator.new()
	random.seed = 20261222
	var roll_ok := true
	var checked := 0
	for gid in gen.keys():
		var row: Dictionary = lib.tables[2].rows[int(gid)]
		var stats := EquipmentRules.roll_base(row.values, random)
		for index in range(9):
			var key: String = STAT_NAMES[index]
			var lo := int(row.values[12 + index * 2])
			var hi := int(row.values[13 + index * 2])
			var rolled := int(stats[key])
			if rolled < lo or rolled > hi:
				roll_ok = false
				break
		checked += 1
		if checked >= 300: break
	check("roll_base samples fall inside [min,max] over %d rows" % checked, roll_ok)

	# Lv24 绿九曲镇魔带 vs 高周期红血涯七殇腰
	print("== baseline green waist vs generated high-cycle red waist ==")
	var green_base: Dictionary = _find_by_name(lib, "九曲镇魔带")
	var red_base: Dictionary = _find_by_name(lib, "红·血涯七殇腰")
	check("baseline green waist found", not green_base.is_empty())
	check("baseline red waist found", not red_base.is_empty())
	if not green_base.is_empty():
		print("  green Lv%d %s stats=%s power=%d" % [
			int(green_base.values[5]), str(green_base.values[0]),
			str(_stats_of(green_base)), _power_of(green_base)])
	if not red_base.is_empty():
		print("  red baseline Lv%d %s stats=%s power=%d" % [
			int(red_base.values[5]), str(red_base.values[0]),
			str(_stats_of(red_base)), _power_of(red_base)])

	var red_gen: Dictionary = _generated_by(lib, int(red_base.id), 6) if not red_base.is_empty() else {}
	check("high-cycle red waist counterpart exists", not red_gen.is_empty())
	if not red_gen.is_empty():
		print("  red gen Lv%d cycle=%d %s stats=%s power=%d" % [
			int(red_gen.values[5]), int(red_gen.get("level_rule_cycle", -1)), str(red_gen.values[0]),
			str(_stats_of(red_gen)), _power_of(red_gen)])
		var grown := true
		for index in range(9):
			var lo := 12 + index * 2
			if int(red_base.values[lo]) > 0 and int(red_gen.values[lo]) <= int(red_base.values[lo]):
				grown = false
		check("generated red waist stats grow vs red baseline", grown)
		check("generated red waist power exceeds red baseline", _power_of(red_gen) > _power_of(red_base),
			"gen=%d base=%d" % [_power_of(red_gen), _power_of(red_base)])
		check("generated red waist power exceeds baseline green waist", _power_of(red_gen) > _power_of(green_base),
			"gen=%d green=%d" % [_power_of(red_gen), _power_of(green_base)])

	print("EQUIPMENT_LEVEL_SLOPE_RANGE_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _find_by_name(lib: LegacyLibrary, name: String) -> Dictionary:
	for row in lib.tables[2].rows:
		if str(row.values[0]) == name:
			return row
	return {}

func _stats_of(row: Dictionary) -> Dictionary:
	var stats: Dictionary = {}
	for index in range(9):
		var lo := int(row.values[12 + index * 2])
		var hi := int(row.values[13 + index * 2])
		stats[STAT_NAMES[index]] = (lo + hi) / 2
	return stats

func _power_of(row: Dictionary) -> int:
	return EquipmentRules.fight_power(_stats_of(row))

func _generated_by(lib: LegacyLibrary, source_id: int, cycle: int) -> Dictionary:
	var state: Dictionary = lib.get_meta("equipment_level_rules_state")
	var gen: Dictionary = state.get("generated", {})
	for gid in gen.keys():
		var info: Dictionary = gen[gid]
		if int(info.get("source", -1)) == source_id and int(info.get("cycle", -1)) == cycle:
			return lib.tables[2].rows[int(gid)]
	return {}
