extends SceneTree

## 高周期套装效果递增单元测试：
## 1) 基线 1-60 行与套装效果不变；2) 属性类(types 1-9)按周期线性递增，61-70 高于 51-60；
## 3) 持续类控制(21-28/39)仅延长 v[6] 时长并同步文案；4) 反伤/概率等百分比机制保持原值；
## 5) 2/3/4 件累加、显示=实战 active_suit_effects/merge_effects；6) 幂等与确定性。

var passed := 0
var failed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

class _TestWiki extends LegacyEquipmentWiki:
	func _image(parent: Control, filename: String) -> TextureRect:
		var image := TextureRect.new()
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(image)
		return image

func _is_attr(type: int) -> bool:
	return type >= 1 and type <= 9

func _is_duration_control(type: int) -> bool:
	return type in [21, 22, 23, 24, 25, 26, 27, 28, 39]

func _baseline_effect_ids(lib: LegacyLibrary, set_id: int, pieces: int) -> Array:
	var result: Array = []
	var set_row: Dictionary = lib.tables[13].rows[set_id]
	var link: Array = set_row.values[pieces - 1]
	if int(link[0]) != 21 or int(link[1]) < 0: return result
	for group_link in lib.tables[21].rows[int(link[1])].links:
		if int(group_link[0]) == 5 and int(group_link[1]) >= 0:
			result.append(int(group_link[1]))
	return result

func _set_quality_kind(lib: LegacyLibrary, set_id: int) -> int:
	var set_row: Dictionary = lib.tables[13].rows[set_id]
	for member in set_row.values.slice(4):
		if int(member[0]) != 2: continue
		var item: Dictionary = lib.row(2, int(member[1]))
		if item.is_empty(): continue
		var q := int(item.values[2])
		return q if q == 6 or q == 7 else 5
	return 5

func _set_max_level(lib: LegacyLibrary, set_id: int) -> int:
	var set_row: Dictionary = lib.tables[13].rows[set_id]
	var max_level := 0
	for member in set_row.values.slice(4):
		if int(member[0]) != 2: continue
		var item: Dictionary = lib.row(2, int(member[1]))
		if item.is_empty(): continue
		max_level = maxi(max_level, int(item.values[5]))
	return max_level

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

func _make_item(lib: LegacyLibrary, item_id: int, uid: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = uid * 7919 + item_id
	return EquipmentRules.create(lib, item_id, uid, rng)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var baseline_effects: int = lib.tables[5].rows.size()
	var baseline_items: int = lib.tables[2].rows.size()
	var baseline_sets: int = lib.tables[13].rows.size()
	var baseline_groups: int = lib.tables[21].rows.size()
	var effect_snapshot: Array = []
	for row in lib.tables[5].rows:
		effect_snapshot.append(row.duplicate(true))
	var item_snapshot: Array = []
	for row in lib.tables[2].rows:
		item_snapshot.append(row.duplicate(true))

	# 基线（1-60）套装效果快照
	var base_set0_items := _gen_items_for_set(lib, 0, 0)
	var base_suit0_2 := EquipmentRules.suit_effects(lib, 0, 2)
	var set0_members: Array = []
	for member in lib.tables[13].rows[0].values.slice(4):
		if int(member[0]) == 2: set0_members.append(int(member[1]))
	var base_active_ids := EquipmentRules.active_suit_effects(lib, [ { "id" : set0_members[0] }, { "id" : set0_members[1] } ])
	var base_active_merged := EquipmentRules.merge_effects(lib, base_active_ids)
	var base_active_stats := EquipmentRules.static_stats(base_active_merged)

	EquipmentLevelRules.ensure_for_level(lib, 200)
	var cycle_ids_first: Array = EquipmentLevelRules.generated_ids(lib)
	var effect_count_first: int = lib.tables[5].rows.size()
	EquipmentLevelRules.ensure_for_level(lib, 70)
	EquipmentLevelRules.ensure_for_level(lib, 200)
	EquipmentLevelRules.ensure_for_cycle(lib, 2)
	check("idempotent: item ids unchanged on repeated ensure", EquipmentLevelRules.generated_ids(lib) == cycle_ids_first, "items=%d" % cycle_ids_first.size())
	check("idempotent: effect rows unchanged on repeated ensure", lib.tables[5].rows.size() == effect_count_first, "effects=%d" % effect_count_first)
	check("table13/21 untouched by cycle effect generation", lib.tables[13].rows.size() == baseline_sets and lib.tables[21].rows.size() == baseline_groups)
	var baseline_effects_unchanged := true
	for index in range(baseline_effects):
		if lib.tables[5].rows[index].values != effect_snapshot[index].values:
			baseline_effects_unchanged = false
			break
	check("baseline table5 rows unchanged", baseline_effects_unchanged)
	var baseline_items_unchanged := true
	for index in range(baseline_items):
		if lib.tables[2].rows[index].values != item_snapshot[index].values or lib.tables[2].rows[index].links != item_snapshot[index].links:
			baseline_items_unchanged = false
			break
	check("baseline table2 rows unchanged", baseline_items_unchanged)
	check("cycle effect copies appended to table5", lib.tables[5].rows.size() > baseline_effects, "before=%d after=%d" % [baseline_effects, lib.tables[5].rows.size()])
	check("baseline suit_effects(cycle=0) remains baseline ids/values", EquipmentRules.suit_effects(lib, 0, 2) == base_suit0_2 and str(lib.tables[5].rows[int(base_suit0_2[0])].values[1]) == str(effect_snapshot[int(base_suit0_2[0])].values[1]))
	var base_active_ids2 := EquipmentRules.active_suit_effects(lib, [ { "id" : set0_members[0] }, { "id" : set0_members[1] } ])
	var base_active_stats2 := EquipmentRules.static_stats(EquipmentRules.merge_effects(lib, base_active_ids2))
	check("baseline active_suit_effects/static_stats unchanged", base_active_ids2 == base_active_ids and base_active_stats2 == base_active_stats)

	# 静态 65 级基线行不被误判为高周期
	var static_65_ok := true
	var static_65_count := 0
	for index in range(baseline_items):
		if int(lib.tables[2].rows[index].values[5]) > 60:
			static_65_count += 1
			if EquipmentLevelRules.row_cycle(lib, index) != 0:
				static_65_ok = false
	check("baseline rows above level 60 (static 65) have row_cycle 0", static_65_ok and static_65_count > 0, "count=%d" % static_65_count)

	var slopes := EquipmentLevelRules.effect_slopes(lib)
	print("effect_slopes=", str(slopes))
	check("effect slopes present and positive", slopes.size() >= 8 and int(slopes.get(1, 0)) > 0 and int(slopes.get(3, 0)) > 0 and int(slopes.get(9, 0)) > 0, str(slopes))

	# ---- 全量扫描：每个套装 2/3/4 档、周期 1..3 ----
	var attr_monotonic_ok := true
	var attr_desc_ok := true
	var attr_merge_ok := true
	var attr_power_ok := true
	var dur_monotonic_ok := true
	var dur_fields_ok := true
	var dur_desc_ok := true
	var dur_merge_ok := true
	var mech_unchanged_ok := true
	var pair_len_ok := true
	var attr_refs := 0
	var dur_refs := 0
	var mech_refs := 0
	var reflect_refs := 0
	var attr_worst := ""
	var dur_worst := ""
	for set_id in range(lib.tables[13].rows.size()):
		for pieces in range(2, 5):
			var base_ids := _baseline_effect_ids(lib, set_id, pieces)
			if base_ids.is_empty(): continue
			var prev_ids: Array = base_ids.duplicate()
			for cycle in range(1, 4):
				var cyc_ids: Array = EquipmentRules.suit_effects(lib, set_id, pieces, cycle)
				if cyc_ids.size() != base_ids.size():
					pair_len_ok = false
					continue
				for index in range(base_ids.size()):
					var src_id := int(base_ids[index])
					var cyc_id := int(cyc_ids[index])
					var prev_id := int(prev_ids[index])
					var sv: Array = lib.tables[5].rows[src_id].values
					var cv: Array = lib.tables[5].rows[cyc_id].values
					var pv: Array = lib.tables[5].rows[prev_id].values
					var effect_type := int(sv[4])
					if _is_attr(effect_type):
						attr_refs += 1
						if int(cv[5]) <= int(pv[5]):
							attr_monotonic_ok = false
							attr_worst = "set=%d p=%d c=%d type=%d %d->%d" % [set_id, pieces, cycle, effect_type, int(pv[5]), int(cv[5])]
						if str(cv[1]).find(str(int(cv[5]))) < 0:
							attr_desc_ok = false
						var prev_text := str(lib.tables[5].rows[prev_id].values[1])
						if str(cv[1]) == prev_text:
							attr_desc_ok = false
						var merged_attr := EquipmentRules.merge_effects(lib, [ cyc_id ])
						if not merged_attr.has(effect_type) or int(merged_attr[effect_type].numbers.y) != int(cv[5]):
							attr_merge_ok = false
						if int(sv[14]) > 0 and int(cv[14]) <= int(sv[14]):
							attr_power_ok = false
					elif _is_duration_control(effect_type) and int(sv[6]) > 0:
						dur_refs += 1
						if int(cv[6]) <= int(pv[6]):
							dur_monotonic_ok = false
							dur_worst = "set=%d p=%d c=%d type=%d %d->%d" % [set_id, pieces, cycle, effect_type, int(pv[6]), int(cv[6])]
						if int(cv[3]) != int(sv[3]) or int(cv[5]) != int(sv[5]) or int(cv[7]) != int(sv[7]) or int(cv[8]) != int(sv[8]):
							dur_fields_ok = false
						var new_seconds := int(cv[6]) / 40
						if str(cv[1]).find("持续%d秒" % new_seconds) < 0:
							dur_desc_ok = false
						var merged_dur := EquipmentRules.merge_effects(lib, [ cyc_id ])
						if not merged_dur.has(effect_type) or int(merged_dur[effect_type].numbers.z) != int(cv[6]) or int(merged_dur[effect_type].numbers.x) != int(cv[3]) or int(merged_dur[effect_type].numbers.w) != int(cv[7]):
							dur_merge_ok = false
					else:
						mech_refs += 1
						if effect_type == 14:
							reflect_refs += 1
						if cyc_id != src_id or cv != sv:
							mech_unchanged_ok = false
				prev_ids = cyc_ids
	check("cycle effect id count matches baseline for every set/pieces", pair_len_ok)
	check("attribute suit effects strictly increase every cycle (cycle1>base, 2>1, 3>2)", attr_monotonic_ok, attr_worst)
	check("attribute descriptions updated in sync with new value", attr_desc_ok, "refs=%d" % attr_refs)
	check("attribute merged numbers.y equals new value (battle path)", attr_merge_ok)
	check("attribute v14 power increases with value", attr_power_ok)
	check("duration control effects strictly increase every cycle", dur_monotonic_ok, dur_worst)
	check("duration control chance/strength/interval/v5 unchanged", dur_fields_ok, "refs=%d" % dur_refs)
	check("duration descriptions updated to 持续N秒", dur_desc_ok)
	check("duration merged numbers.z equals new duration (battle path)", dur_merge_ok)
	check("non-attribute/non-duration mechanisms reuse baseline rows unchanged (incl reflect ratio)", mech_unchanged_ok, "mech_refs=%d reflect_refs=%d" % [mech_refs, reflect_refs])
	check("reflect (type14) rows present and kept unchanged", reflect_refs > 0, "refs=%d" % reflect_refs)

	# ---- 跨档位：61-70 档属性效果 > 51-60 档同类同品质上限 ----
	var max_5160: Dictionary = {}
	for set_id in range(lib.tables[13].rows.size()):
		var level := _set_max_level(lib, set_id)
		if level < 51 or level > 60: continue
		var qkind := _set_quality_kind(lib, set_id)
		for pieces in range(2, 5):
			for eid in _baseline_effect_ids(lib, set_id, pieces):
				var ev: Array = lib.tables[5].rows[int(eid)].values
				var type := int(ev[4])
				if not _is_attr(type): continue
				var key := "%d:%d" % [type, qkind]
				max_5160[key] = maxi(int(max_5160.get(key, 0)), int(ev[5]))
	var min_6170: Dictionary = {}
	var band_sets: Dictionary = {}
	for row in lib.tables[2].rows:
		if int(row.get("level_rule_cycle", 0)) != 1: continue
		var target_level := int(row.values[5])
		if target_level < 61 or target_level > 70: continue
		var link: Array = row.values[30]
		if int(link[0]) != 13 or int(link[1]) < 0: continue
		band_sets[int(link[1])] = true
	for set_id in band_sets:
		var qkind := _set_quality_kind(lib, int(set_id))
		for pieces in range(2, 5):
			for eid in EquipmentRules.suit_effects(lib, int(set_id), pieces, 1):
				var ev: Array = lib.tables[5].rows[int(eid)].values
				var type := int(ev[4])
				if not _is_attr(type): continue
				var key := "%d:%d" % [type, qkind]
				min_6170[key] = mini(int(min_6170.get(key, 999999999)), int(ev[5]))
	var band_ok := true
	var band_detail := ""
	var band_checked := 0
	for key in min_6170:
		if max_5160.has(key):
			band_checked += 1
			if int(min_6170[key]) <= int(max_5160[key]):
				band_ok = false
				band_detail += "%s min7=%d max6=%d; " % [key, int(min_6170[key]), int(max_5160[key])]
	check("band 61-70 attribute suit bonus exceeds band 51-60 max for same type/quality", band_ok and band_checked >= 8, "checked=%d %s" % [band_checked, band_detail])
	print("band 61-70 mins=", str(min_6170))
	print("band 51-60 maxs=", str(max_5160))

	# ---- 2/3/4 件累加 + 显示=实战（套装 6，60级神将四件套，cycle 1） ----
	var suit_id := 6
	var gen_items := _gen_items_for_set(lib, suit_id, 1)
	check("chosen high-cycle set has 4 armor pieces", gen_items.size() == 4, "count=%d" % gen_items.size())
	if gen_items.size() == 4:
		var id_items := []
		for gid in gen_items:
			id_items.append({ "id" : int(gid), "uid" : 5000 + int(gid) })
		var one := EquipmentRules.active_suit_effects(lib, [ id_items[0] ])
		var two := EquipmentRules.active_suit_effects(lib, id_items.slice(0, 2))
		var three := EquipmentRules.active_suit_effects(lib, id_items.slice(0, 3))
		var four := EquipmentRules.active_suit_effects(lib, id_items)
		var tier2 := EquipmentRules.suit_effects(lib, suit_id, 2, 1)
		var tier3 := EquipmentRules.suit_effects(lib, suit_id, 3, 1)
		var tier4 := EquipmentRules.suit_effects(lib, suit_id, 4, 1)
		check("1 piece gives no suit effect", one.is_empty())
		check("2 pieces activate tier2 cycle ids", two == tier2, "%d/%d" % [two.size(), tier2.size()])
		var exp3: Array = []
		exp3.append_array(tier2)
		exp3.append_array(tier3)
		check("3 pieces stack tier2+tier3 cycle ids", three == exp3, "%d/%d" % [three.size(), exp3.size()])
		var exp4: Array = []
		exp4.append_array(exp3)
		exp4.append_array(tier4)
		check("4 pieces stack tier2+tier3+tier4 cycle ids", four == exp4, "%d/%d" % [four.size(), exp4.size()])
		var merged4 := EquipmentRules.merge_effects(lib, four)
		var stats4 := EquipmentRules.static_stats(merged4)
		# 逐 type 累加期望（v9=1 相加）
		var expect_stats: Dictionary = {}
		for eid in four:
			var ev: Array = lib.tables[5].rows[int(eid)].values
			var type := int(ev[4])
			if not _is_attr(type): continue
			var stat_key := str(EquipmentRules.STATIC_EFFECT_STATS[type])
			expect_stats[stat_key] = int(expect_stats.get(stat_key, 0)) + int(ev[5])
		var stats_ok := true
		for stat_key in expect_stats:
			if int(stats4.get(stat_key, 0)) != int(expect_stats[stat_key]):
				stats_ok = false
		check("4-piece merged static_stats equals sum of cycle tier values", stats_ok, str(stats4))
		# 图鉴/详情显示 = 实战表5数值
		var profile := ProfileService.new_hero(lib, int(lib.row(2, int(gen_items[0])).values[8]), "测试")
		var wiki_items: Array = []
		var equipped: Dictionary = {}
		for index in range(gen_items.size()):
			var item := _make_item(lib, int(gen_items[index]), 6000 + index)
			wiki_items.append(item)
			var slot := int(lib.row(2, int(gen_items[index])).values[11])
			equipped[str(slot)] = int(item.uid)
		profile["equipment"] = wiki_items
		profile["equipped"] = equipped
		var wiki: LegacyEquipmentWiki = _TestWiki.new()
		root.add_child(wiki)
		wiki.configure(lib, wiki_items[0], profile, Vector2i(710, 900))
		var display_ok := true
		var display_detail := ""
		var check_ids: Array = []
		check_ids.append_array(tier2)
		check_ids.append_array(tier3)
		check_ids.append_array(tier4)
		for eid in check_ids:
			var label_key := ""
			if tier2.has(eid): label_key = "suit_effect_2_%d" % int(eid)
			elif tier3.has(eid): label_key = "suit_effect_3_%d" % int(eid)
			else: label_key = "suit_effect_4_%d" % int(eid)
			if not wiki.labels.has(label_key):
				display_ok = false
				display_detail += "missing:%s " % label_key
				continue
			var shown := str(wiki.labels[label_key].text)
			var expected := str(lib.tables[5].rows[int(eid)].values[1])
			if shown != expected:
				display_ok = false
				display_detail += "%s shown=%s want=%s; " % [label_key, shown, expected]
			var ev: Array = lib.tables[5].rows[int(eid)].values
			var type := int(ev[4])
			if _is_attr(type) and shown.find(str(int(ev[5]))) < 0:
				display_ok = false
				display_detail += "no new value in %s; " % label_key
		check("wiki/item detail displays cycle effect text/numbers identical to battle table5", display_ok, display_detail)
		# 显示使用新值而非基线旧值
		var base_text_used := false
		for eid in tier2:
			if _is_attr(int(lib.tables[5].rows[int(eid)].values[4])):
				var src_info := EquipmentLevelRules.effect_generated_info(lib, int(eid))
				var src_id := int(src_info.get("source", -1))
				if src_id >= 0 and wiki.labels.has("suit_effect_2_%d" % int(eid)):
					if str(wiki.labels["suit_effect_2_%d" % int(eid)].text) == str(effect_snapshot[src_id].values[1]):
						base_text_used = true
		check("wiki display does not reuse baseline fixed text for high cycle", not base_text_used)
		wiki.queue_free()

	# ---- 持续机制实战链路：套装 0（北冥寒骨 30级，2件含中毒 332，基础400tick=10s） ----
	var s0_gen := _gen_items_for_set(lib, 0, 1)
	check("set0 cycle1 has 4 generated armor pieces", s0_gen.size() == 4, "count=%d" % s0_gen.size())
	if s0_gen.size() == 4:
		var s0_pair := [ { "id" : int(s0_gen[0]) }, { "id" : int(s0_gen[1]) } ]
		var s0_eff := EquipmentRules.active_suit_effects(lib, s0_pair)
		var s0_merged := EquipmentRules.merge_effects(lib, s0_eff)
		var poison_eff := -1
		for eid in s0_eff:
			if int(lib.tables[5].rows[int(eid)].values[4]) == 21:
				poison_eff = int(eid)
		check("cycle1 set0 activates poison effect row", poison_eff >= 0, str(s0_eff))
		if poison_eff >= 0:
			var pv: Array = lib.tables[5].rows[poison_eff].values
			check("poison cycle1 duration 400+40=440 ticks (11s) and percent-HP description", int(pv[6]) == 440 and str(pv[1]).find("持续11秒") >= 0 and str(pv[1]).find("每秒损失1%最大生命值") >= 0, "dur=%d desc=%s" % [int(pv[6]), str(pv[1])])
			var stats: Dictionary = {}
			CombatControlRules.configure_stats(stats, s0_merged)
			var matched := false
			for attack: Vector4i in stats.control_attacks:
				if attack.x == 21 and attack.y == 10 and attack.z == 0 and attack.w == 440:
					matched = true
			check("battle control_attacks carries cycle1 poison duration 440 with legacy fixed strength cleared", matched, str(stats.control_attacks))
			var checkpoint_ok := CombatControlRules.valid_checkpoint({ "21" : [ 440 , 0 , 40 , -2 ] }, {}, 0)
			check("save checkpoint accepts extended duration 440 ticks", checkpoint_ok)
		# cycle2: 480 ticks (12s)
		var s0_gen2 := _gen_items_for_set(lib, 0, 2)
		check("set0 cycle2 has 4 generated armor pieces", s0_gen2.size() == 4, "count=%d" % s0_gen2.size())
		if s0_gen2.size() == 4:
			var s0_eff2 := EquipmentRules.active_suit_effects(lib, [ { "id" : int(s0_gen2[0]) }, { "id" : int(s0_gen2[1]) } ])
			var poison_eff2 := -1
			for eid in s0_eff2:
				if int(lib.tables[5].rows[int(eid)].values[4]) == 21:
					poison_eff2 = int(eid)
			check("cycle2 set0 poison duration 480 ticks (12s)", poison_eff2 >= 0 and int(lib.tables[5].rows[poison_eff2].values[6]) == 480 and str(lib.tables[5].rows[poison_eff2].values[1]).find("持续12秒") >= 0)
		# 基线 30 级原件仍为 400 / 10s
		var base_set0_ids := _gen_items_for_set(lib, 0, 0)
		var base_pair_eff := EquipmentRules.active_suit_effects(lib, [ { "id" : int(base_set0_ids[0]) }, { "id" : int(base_set0_ids[1]) } ])
		var base_poison := -1
		for eid in base_pair_eff:
			if int(lib.tables[5].rows[int(eid)].values[4]) == 21:
				base_poison = int(eid)
		check("baseline set0 poison remains 400 ticks (10s)", base_poison >= 0 and int(lib.tables[5].rows[base_poison].values[6]) == 400 and str(lib.tables[5].rows[base_poison].values[1]).find("持续10秒") >= 0)

	# ---- 反伤比例保持原值（定位一个含 type14 的套装/档位验证实战合并值） ----
	var reflect_found := false
	var reflect_ok := true
	for set_id in range(lib.tables[13].rows.size()):
		for pieces in range(2, 5):
			var base_ids := _baseline_effect_ids(lib, set_id, pieces)
			var has_reflect := false
			var reflect_row_id := -1
			for eid in base_ids:
				if int(lib.tables[5].rows[int(eid)].values[4]) == 14:
					has_reflect = true
					reflect_row_id = int(eid)
			if not has_reflect: continue
			var cyc_ids := EquipmentRules.suit_effects(lib, set_id, pieces, 1)
			var cyc_reflect := -1
			for eid in cyc_ids:
				if int(lib.tables[5].rows[int(eid)].values[4]) == 14:
					cyc_reflect = int(eid)
			if cyc_reflect < 0 or cyc_reflect != reflect_row_id:
				reflect_ok = false
			else:
				var rv: Array = lib.tables[5].rows[cyc_reflect].values
				var sv: Array = lib.tables[5].rows[reflect_row_id].values
				if int(rv[5]) != int(sv[5]) or str(rv[1]) != str(sv[1]):
					reflect_ok = false
				var rm := EquipmentRules.merge_effects(lib, [ cyc_reflect ])
				if int(rm[14].numbers.y) != int(sv[5]) or int(rm[14].numbers.x) != int(sv[3]):
					reflect_ok = false
			reflect_found = true
			break
		if reflect_found: break
	check("reflect ratio/chance kept unchanged at cycle1 and in merge_effects", reflect_found and reflect_ok)

	# ---- 旧存档基线道具解析不变 ----
	var lib_save := LegacyLibrary.new()
	lib_save.load_tables()
	var old_state := {
		"level" : 30,
		"equipment" : [ { "id" : int(set0_members[0]), "uid" : 7001 }, { "id" : int(set0_members[1]), "uid" : 7002 } ],
		"storage_equipment" : [],
		"pouch_equipment" : [],
		"menu_script" : { "reserve" : { "equipment" : [] } }
	}
	EquipmentLevelRules.ensure_for_state(lib_save, old_state)
	var old_eff := EquipmentRules.active_suit_effects(lib_save, old_state.equipment)
	check("old save (level30) baseline suit effects unchanged", old_eff == base_active_ids and EquipmentRules.static_stats(EquipmentRules.merge_effects(lib_save, old_eff)) == base_active_stats)

	print("suit cycle counts attr_refs=%d dur_refs=%d mech_refs=%d generated_effect_rows=%d" % [attr_refs, dur_refs, mech_refs, lib.tables[5].rows.size() - baseline_effects])
	print("EQUIPMENT_SUIT_CYCLE_EFFECTS_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)