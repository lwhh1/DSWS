extends SceneTree
## 装备等级动态生成 / 数值延续 / 套装循环 单元测试。
## 覆盖：既有行不变、ensure 幂等与确定性、等级边界与套装循环映射、数值延续与粉/红 boost 关系、
## ensure_for_state 旧存档/高等级装备可解析。

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var items: Array = lib.tables[2].rows
	var baseline := items.size()

	# ---- 基线快照：既有行内容必须保持不变 ----
	var snapshot: Array = []
	for row in items:
		snapshot.append(row.duplicate(true))

	var sets_before: int = lib.tables[13].rows.size()
	var groups_before: int = lib.tables[21].rows.size()
	var effects_before: int = lib.tables[5].rows.size()

	# ---- 幂等：重复 ensure 不重复追加 ----
	var effects_snapshot: Array = []
	for effect_row in lib.tables[5].rows:
		effects_snapshot.append(effect_row.duplicate(true))
	EquipmentLevelRules.ensure_for_level(lib, 200)
	var size_after_first := items.size()
	var effects_after_first: int = lib.tables[5].rows.size()
	EquipmentLevelRules.ensure_for_level(lib, 70)
	EquipmentLevelRules.ensure_for_level(lib, 130)
	EquipmentLevelRules.ensure_for_level(lib, 200)
	check("idempotent: repeated ensure does not append rows", items.size() == size_after_first,
		"size=%d baseline=%d" % [items.size(), baseline])
	check("idempotent: repeated ensure does not append table5 effect rows", lib.tables[5].rows.size() == effects_after_first,
		"effects=%d after_first=%d" % [lib.tables[5].rows.size(), effects_after_first])
	check("table13/21 rows untouched by level generation; table5 baseline rows unchanged + cycle copies appended",
		lib.tables[13].rows.size() == sets_before and lib.tables[21].rows.size() == groups_before \
		and lib.tables[5].rows.size() >= effects_before,
		"sets=%d/%d groups=%d/%d effects=%d/%d" % [
			lib.tables[13].rows.size(), sets_before, lib.tables[21].rows.size(), groups_before,
			lib.tables[5].rows.size(), effects_before])
	var effect_baseline_unchanged := true
	for index in range(effects_before):
		if lib.tables[5].rows[index].values != effects_snapshot[index].values:
			effect_baseline_unchanged = false
			break
	check("baseline table5 rows unchanged after ensure", effect_baseline_unchanged)

	# ---- 确定性：不同调用顺序得到相同的动态行 id 与内容 ----
	var lib_a := LegacyLibrary.new()
	lib_a.load_tables()
	EquipmentLevelRules.ensure_for_level(lib_a, 70)
	EquipmentLevelRules.ensure_for_level(lib_a, 130)
	EquipmentLevelRules.ensure_for_level(lib_a, 200)
	var lib_b := LegacyLibrary.new()
	lib_b.load_tables()
	EquipmentLevelRules.ensure_for_level(lib_b, 200)
	var ids_a: Array = EquipmentLevelRules.generated_ids(lib_a)
	var ids_b: Array = EquipmentLevelRules.generated_ids(lib_b)
	check("deterministic: generated id sets match across call orders", ids_a == ids_b,
		"a=%d b=%d" % [ids_a.size(), ids_b.size()])
	var content_ok := true
	for gid in ids_a:
		var ra: Dictionary = lib_a.tables[2].rows[gid]
		var rb: Dictionary = lib_b.tables[2].rows[gid]
		if ra.values != rb.values:
			content_ok = false
			break
	check("deterministic: generated row contents match", content_ok)

	# ---- 既有基线行未被改动 ----
	var baseline_unchanged := true
	for index in range(baseline):
		if items[index].values != snapshot[index].values or items[index].links != snapshot[index].links:
			baseline_unchanged = false
			break
	check("baseline rows unchanged after ensure", baseline_unchanged)

	# ---- 循环映射与数值延续 ----
	print("== cycle mapping & stat continuation ==")
	var gen_rows: Array = []
	for gid in ids_b:
		gen_rows.append(lib_b.tables[2].rows[gid])
	check("generated rows present after ensure(200)", gen_rows.size() > 0, "count=%d" % gen_rows.size())

	var cycle_ok := true
	var band_ok := true
	var stat_ok := true
	var zero_kept := true
	var negative := false
	var boost_ok := true
	var identity_ok := true
	var range_ok := true
	var linear_ok := true
	for row in gen_rows:
		var info: Dictionary = EquipmentLevelRules.generated_info(lib_b, int(row.id))
		var source_id := int(info.get("source", -1))
		var cycle := int(info.get("cycle", -1))
		var source: Dictionary = lib_b.tables[2].rows[source_id]
		var v: Array = row.values
		var sv: Array = source.values
		var source_level := int(sv[5])
		var target_level := int(v[5])
		if target_level != source_level + EquipmentLevelRules.CYCLE_LEVEL * cycle:
			cycle_ok = false
		var source_band := int((source_level - 1) / 10)
		var target_band := int((target_level - 1) / 10)
		if target_band % 6 != source_band:
			band_ok = false
		if int(v[2]) != int(sv[2]) or int(v[8]) != int(sv[8]) or int(v[11]) != int(sv[11]) \
				or int(v[30][1]) != int(sv[30][1]):
			identity_ok = false
		# 武器不挂防具套装链接；非套装保持无套装链接
		if int(v[11]) == 0 and int(v[30][1]) >= 0: identity_ok = false
		for stat_index in range(9):
			var lo := 12 + stat_index * 2
			var hi := lo + 1
			if int(v[lo]) > int(v[hi]): range_ok = false
		for col in range(12, 30):
			var base_v := int(sv[col])
			var new_v := int(v[col])
			if base_v == 0:
				if new_v != 0: zero_kept = false
			else:
				if new_v <= base_v: stat_ok = false
			if new_v < 0: negative = true
			# 非 boost 链直接外推行：new == base + slope*steps（线性 exact）
			if int(v[2]) not in [6, 7] and base_v != 0:
				var slope := _slope_for(lib_b, sv, int(v[2]), col)
				var steps := cycle * (EquipmentLevelRules.CYCLE_LEVEL / 5)
				var expect := maxi(0, base_v + slope * steps)
				if new_v != expect: linear_ok = false
		# 粉/红 boost 关系
		var quality := int(v[2])
		if quality == 6:
			var green_id := int(source.get("green_source", -1))
			var green_high := _generated_by(lib_b, green_id, cycle)
			if not green_high.is_empty():
				for col in range(12, 30):
					var expected: int = EquipmentLevelRules.boost(int(green_high.values[col]))
					if int(v[col]) != expected: boost_ok = false
		elif quality == 7:
			var pink_id := int(source.get("pink_source", -1))
			var pink_high := _generated_by(lib_b, pink_id, cycle) if pink_id >= 0 else {}
			if pink_high.is_empty():
				var gold_id := int(source.get("gold_source", -1))
				pink_high = _generated_by(lib_b, gold_id, cycle) if gold_id >= 0 else {}
			if not pink_high.is_empty():
				for col in range(12, 30):
					var expected: int = EquipmentLevelRules.boost(int(pink_high.values[col]))
					if int(v[col]) != expected: boost_ok = false

	check("target level = base level + 60*cycle", cycle_ok)
	check("target band maps back to base band modulo 6 cycles", band_ok)
	check("positive stats grow strictly vs source", stat_ok)
	check("zero columns stay zero", zero_kept)
	check("no negative generated stats", not negative)
	check("generated rows keep min<=max for every stat pair", range_ok)
	check("direct extrapolation matches base + slope*steps exactly", linear_ok)
	check("pink/red keep x1.15 boost over green/gold counterpart", boost_ok)
	check("quality/role/slot/set link preserved; weapon keeps no armor set link", identity_ok)

	# 具体档位映射：61-70 ↔ 1-10；71-80 ↔ 11-20；101-110 ↔ 41-50；121-130 ↔ 1-10(+120)
	check("band 61-70 sourced from base 1-10", _band_source_ok(lib_b, gen_rows, 6, 0))
	check("band 71-80 sourced from base 11-20", _band_source_ok(lib_b, gen_rows, 7, 1))
	check("band 101-110 sourced from base 41-50", _band_source_ok(lib_b, gen_rows, 10, 4))
	check("band 121-130 sourced from base 1-10 (cycle 2)", _band_source_ok(lib_b, gen_rows, 12, 0, 2))

	# 多套保留：30 级档 / 60 级档对应的循环档内仍有多套 set_id
	var set_30 := _set_ids_in_target_band(lib_b, gen_rows, 2)   # 21-30 档
	var set_60 := _set_ids_in_target_band(lib_b, gen_rows, 5)   # 51-60 档
	check("multiple sets preserved in 30-level band", set_30.size() >= 4, "sets=%d" % set_30.size())
	check("multiple sets preserved in 60-level band", set_60.size() >= 4, "sets=%d" % set_60.size())

	# 高周期套装成员完整性：每个周期内每个 set_id 生成件数与基线套装成员数一致；
	# 套装档位为 2/3/4 件累加（表13 values[1..3]），不按 8 件要求；成员只统计胸/肩/腰/鞋四部位(槽1..4)。
	var member_count := {}
	for s in lib_b.tables[13].rows:
		member_count[int(s.id)] = s.values.slice(4).size()
	var gen_by_set := {}
	var armor_slot_ok := true
	for row in gen_rows:
		var sid := int(row.values[30][1])
		if sid < 0: continue
		var slot := int(row.values[11])
		if slot < 1 or slot > 4: armor_slot_ok = false
		var info: Dictionary = EquipmentLevelRules.generated_info(lib_b, int(row.id))
		var key := [int(info.get("cycle", -1)), sid]
		gen_by_set[key] = int(gen_by_set.get(key, 0)) + 1
	var completeness_ok := true
	var missing_detail := ""
	for key in gen_by_set:
		var sid := int(key[1])
		if member_count.has(sid) and int(gen_by_set[key]) != int(member_count[sid]):
			completeness_ok = false
			missing_detail = "cycle=%d set=%d got=%d want=%d" % [
				int(key[0]), sid, int(gen_by_set[key]), int(member_count[sid])]
	check("high-cycle sets keep all baseline members (four armor slots 1-4)", completeness_ok, missing_detail)
	check("generated set pieces are armor slots 1-4 only", armor_slot_ok)
	# 基线每个套装成员在第 1 周期都有对应生成件
	var baseline_member_ok := true
	for row in lib_b.tables[2].rows.slice(0, EquipmentLevelRules.baseline_size(lib_b)):
		if int(row.values[30][1]) < 0: continue
		if int(row.values[5]) > 60: continue
		if _generated_by(lib_b, int(row.id), 1).is_empty():
			baseline_member_ok = false
			break
	check("every baseline set member has a cycle-1 generated counterpart", baseline_member_ok)
	# 表13 套装 2/3/4 档链接行未被改动（数量与基线一致）
	check("table13 2/3/4 tier links untouched", lib_b.tables[13].rows.size() == sets_before)

	# ---- 等级边界：ensure 到 200 覆盖到第 3 周期，各目标档位有行 ----
	print("== level boundary ==")
	var max_level := 0
	for row in gen_rows:
		max_level = maxi(max_level, int(row.values[5]))
	check("generated rows reach cycle 3 (>=181) when ensuring to 200", max_level >= 181, "max=%d" % max_level)
	for target_band in [6, 7, 8, 9, 10, 11, 12, 13, 19, 20]:
		var any := false
		for row in gen_rows:
			if int((int(row.values[5]) - 1) / 10) == target_band:
				any = true
				break
		check("band %d-%d has rows" % [target_band * 10 + 1, target_band * 10 + 10], any)

	# ---- 抽样打印基线 / 生成值供人工核对 ----
	print("== sample rows ==")
	var sample_ids := _pick_samples(lib_b, gen_rows, 8)
	for sid in sample_ids:
		var row: Dictionary = lib_b.tables[2].rows[sid]
		var info: Dictionary = EquipmentLevelRules.generated_info(lib_b, sid)
		var source: Dictionary = lib_b.tables[2].rows[int(info.get("source", -1))]
		print("  gen id=%d cycle=%d q=%d role=%d slot=%d set=%d name=%s" % [
			sid, int(info.get("cycle", -1)), int(row.values[2]), int(row.values[8]),
			int(row.values[11]), int(row.values[30][1]), str(row.values[0])])
		print("    base L=%s stats=%s" % [str(source.values[5]), str(source.values.slice(12, 30))])
		print("    gen  L=%s stats=%s" % [str(row.values[5]), str(row.values.slice(12, 30))])

	# ---- ensure_for_state：高等级旧存档含动态/未知 id，载入后可解析 ----
	print("== ensure_for_state ==")
	var last_gen: int = ids_b[ids_b.size() - 1]
	var lib_c := LegacyLibrary.new()
	lib_c.load_tables()
	var state := {
		"level" : 200,
		"equipment" : [ { "id" : int(last_gen), "uid" : 1001 } ],
		"storage_equipment" : [ { "id" : 650, "uid" : 1002 } ],
		"pouch_equipment" : [],
		"menu_script" : { "reserve" : { "equipment" : [ { "id" : int(last_gen), "uid" : 1003 } ] } }
	}
	EquipmentLevelRules.ensure_for_state(lib_c, state)
	var resolved: bool = last_gen < lib_c.tables[2].rows.size()
	check("ensure_for_state resolves unknown dynamic id", resolved)
	if resolved:
		var grown: Dictionary = lib_c.tables[2].rows[last_gen]
		var info_c: Dictionary = EquipmentLevelRules.generated_info(lib_c, last_gen)
		check("resolved row carries cycle/source marker", int(info_c.get("cycle", -1)) >= 1)
		check("resolved row keeps name", str(grown.values[0]) == str(lib_b.tables[2].rows[last_gen].values[0]))
	# 未知超出行号也不报错，并按反推周期补齐
	var lib_d := LegacyLibrary.new()
	lib_d.load_tables()
	var huge_id: int = EquipmentLevelRules.baseline_size(lib_d) + EquipmentLevelRules.generated_ids(lib_b).size() + 5
	var state2 := { "level" : 200, "equipment" : [ { "id" : int(huge_id), "uid" : 2001 } ] }
	EquipmentLevelRules.ensure_for_state(lib_d, state2)
	check("ensure_for_state handles out-of-range id without crash", true)

	print("EQUIPMENT_LEVEL_PROGRESSION_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _slope_for(library: LegacyLibrary, source_values: Array, quality: int, col: int) -> int:
	var state: Dictionary = library.get_meta("equipment_level_rules_state")
	var gs: Dictionary = state.get("gold_slope", {})
	var os: Dictionary = state.get("own_slope", {})
	var role := int(source_values[8])
	var slot := int(source_values[11])
	var set_id := int(source_values[30][1])
	var own_key := [quality, role, slot, col]
	var slope := 0
	if set_id < 0 and os.has(own_key):
		slope = int(os[own_key])
	else:
		var gold_s := int(gs.get([role, slot, col], 0))
		slope = roundi(float(gold_s) * pow(1.15, float(quality - 4))) if quality >= 5 else gold_s
	return slope

var _gen_lookup := {}
var _gen_lookup_ready := false

func _generated_by(library: LegacyLibrary, source_id: int, cycle: int) -> Dictionary:
	if source_id < 0: return {}
	if not _gen_lookup_ready:
		_gen_lookup_ready = true
		for gid in EquipmentLevelRules.generated_ids(library):
			var info: Dictionary = EquipmentLevelRules.generated_info(library, gid)
			_gen_lookup[[int(info.get("source", -1)), int(info.get("cycle", -1))]] = gid
	var key := [source_id, cycle]
	if _gen_lookup.has(key):
		return library.tables[2].rows[int(_gen_lookup[key])]
	return {}

func _band_source_ok(library: LegacyLibrary, gen_rows: Array, target_band: int, expect_source_band: int,
		exact_cycle: int = -1) -> bool:
	for row in gen_rows:
		var info: Dictionary = EquipmentLevelRules.generated_info(library, int(row.id))
		var cycle := int(info.get("cycle", -1))
		if exact_cycle >= 0 and cycle != exact_cycle: continue
		var source: Dictionary = library.tables[2].rows[int(info.get("source", -1))]
		var tb := int((int(row.values[5]) - 1) / 10)
		var sb := int((int(source.values[5]) - 1) / 10)
		if tb == target_band and sb != expect_source_band:
			return false
	return true

func _set_ids_in_target_band(library: LegacyLibrary, gen_rows: Array, source_band: int) -> Array:
	var result: Array = []
	for row in gen_rows:
		var info: Dictionary = EquipmentLevelRules.generated_info(library, int(row.id))
		var source: Dictionary = library.tables[2].rows[int(info.get("source", -1))]
		if int(source.values[30][1]) < 0: continue
		if int((int(source.values[5]) - 1) / 10) != source_band: continue
		var set_id := int(row.values[30][1])
		if not result.has(set_id): result.append(set_id)
	return result

func _pick_samples(library: LegacyLibrary, gen_rows: Array, count: int) -> Array:
	var picked: Array = []
	var seen_q := {}
	for row in gen_rows:
		var q := int(row.values[2])
		if seen_q.has(q): continue
		seen_q[q] = true
		picked.append(int(row.id))
		if picked.size() >= count: break
	for row in gen_rows:
		if picked.size() >= count: break
		var gid := int(row.id)
		if not picked.has(gid): picked.append(gid)
	return picked
