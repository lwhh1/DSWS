extends SceneTree

## 【独立验收 · 线程C】高周期套装效果递增（口径1）
## 不复制既有测试断言，独立回查：
##  A. 属性数值类 types 1-9：cycle1 > 基线，cycle2 > cycle1，cycle3 > cycle2，严格递增；
##     61-70 档同类型同品质加成 > 51-60 档；描述/合并数值与实战一致。
##  B. 机制类减益/控制（21-28、39）：每周期 +40 tick（+1 秒），高周期时长 > 低周期；
##     概率/强度/间隔字段不改；时长描述同步；实战 control timer 携带新时长。
##  C. 反伤 type14：比例/概率保持基线不变，复用原行。
##  D. 2/3/4 件累加：active_suit_effects 分层激活，merge_effects/static_stats 逐 type 求和。
##  E. 基线表5/表2 行不被改写；幂等。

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

const ATTR := [1, 2, 3, 4, 5, 6, 7, 8, 9]
const DURATION := [21, 22, 23, 24, 25, 26, 27, 28, 39]

func _baseline_ids(lib: LegacyLibrary, set_id: int, pieces: int) -> Array:
	var row: Dictionary = lib.tables[13].rows[set_id]
	var link: Array = row.values[pieces - 1]
	if int(link[0]) != 21 or int(link[1]) < 0:
		return []
	var out: Array = []
	for gl in lib.tables[21].rows[int(link[1])].links:
		if int(gl[0]) == 5 and int(gl[1]) >= 0:
			out.append(int(gl[1]))
	return out

func _quality_kind(lib: LegacyLibrary, set_id: int) -> int:
	var row: Dictionary = lib.tables[13].rows[set_id]
	for member in row.values.slice(4):
		if int(member[0]) != 2:
			continue
		var item: Dictionary = lib.row(2, int(member[1]))
		if item.is_empty():
			continue
		var q := int(item.values[2])
		return q if q == 6 or q == 7 else 5
	return 5

func _max_level(lib: LegacyLibrary, set_id: int) -> int:
	var row: Dictionary = lib.tables[13].rows[set_id]
	var m := 0
	for member in row.values.slice(4):
		if int(member[0]) != 2:
			continue
		var item: Dictionary = lib.row(2, int(member[1]))
		if item.is_empty():
			continue
		m = maxi(m, int(item.values[5]))
	return m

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
	var base_t5: int = lib.tables[5].rows.size()
	var base_t2: int = lib.tables[2].rows.size()
	var snap5: Array = []
	var snap2: Array = []
	for row in lib.tables[5].rows:
		snap5.append(row.duplicate(true))
	for row in lib.tables[2].rows:
		snap2.append(row.duplicate(true))

	EquipmentLevelRules.ensure_for_level(lib, 200)
	EquipmentLevelRules.ensure_for_cycle(lib, 3)

	# E. 基线行未被改写
	var t5_unchanged := true
	for i in range(base_t5):
		if lib.tables[5].rows[i].values != snap5[i].values:
			t5_unchanged = false
			break
	var t2_unchanged := true
	for i in range(base_t2):
		if lib.tables[2].rows[i].values != snap2[i].values or lib.tables[2].rows[i].links != snap2[i].links:
			t2_unchanged = false
			break
	check("baseline table5 rows untouched after cycle generation", t5_unchanged)
	check("baseline table2 rows untouched after cycle generation", t2_unchanged)

	var attr_ok := true
	var attr_desc_ok := true
	var attr_merge_ok := true
	var dur_ok := true
	var dur_field_ok := true
	var dur_desc_ok := true
	var dur_merge_ok := true
	var mech_ok := true
	var len_ok := true
	var attr_refs := 0
	var dur_refs := 0
	var mech_refs := 0
	var reflect_refs := 0
	var worst := ""

	for set_id in range(lib.tables[13].rows.size()):
		for pieces in range(2, 5):
			var base_ids := _baseline_ids(lib, set_id, pieces)
			if base_ids.is_empty():
				continue
			var prev: Array = base_ids.duplicate()
			for cycle in range(1, 4):
				var cyc: Array = EquipmentRules.suit_effects(lib, set_id, pieces, cycle)
				if cyc.size() != base_ids.size():
					len_ok = false
					continue
				for idx in range(base_ids.size()):
					var src_id := int(base_ids[idx])
					var cyc_id := int(cyc[idx])
					var prev_id := int(prev[idx])
					var sv: Array = lib.tables[5].rows[src_id].values
					var cv: Array = lib.tables[5].rows[cyc_id].values
					var pv: Array = lib.tables[5].rows[prev_id].values
					var t := int(sv[4])
					if t in ATTR:
						attr_refs += 1
						if int(cv[5]) <= int(pv[5]):
							attr_ok = false
							worst = "attr set=%d p=%d c=%d type=%d %d->%d" % [set_id, pieces, cycle, t, int(pv[5]), int(cv[5])]
						if str(cv[1]).find(str(int(cv[5]))) < 0:
							attr_desc_ok = false
						var merged := EquipmentRules.merge_effects(lib, [cyc_id])
						if not merged.has(t) or int(merged[t].numbers.y) != int(cv[5]):
							attr_merge_ok = false
					elif t in DURATION:
						dur_refs += 1
						if int(sv[6]) <= 0:
							continue
						if int(cv[6]) <= int(pv[6]):
							dur_ok = false
							worst = "dur set=%d p=%d c=%d type=%d %d->%d" % [set_id, pieces, cycle, t, int(pv[6]), int(cv[6])]
						if int(cv[3]) != int(sv[3]) or int(cv[5]) != int(sv[5]) or int(cv[7]) != int(sv[7]) or int(cv[8]) != int(sv[8]):
							dur_field_ok = false
						var new_sec := int(cv[6]) / 40
						if str(cv[1]).find("持续%d秒" % new_sec) < 0:
							dur_desc_ok = false
						var dm := EquipmentRules.merge_effects(lib, [cyc_id])
						if not dm.has(t) or int(dm[t].numbers.z) != int(cv[6]):
							dur_merge_ok = false
					else:
						mech_refs += 1
						if t == 14:
							reflect_refs += 1
						if cyc_id != src_id or cv != sv:
							mech_ok = false
				prev = cyc

	check("cycle effect count matches baseline for every set/pieces", len_ok)
	check("attribute types 1-9 strictly increase cycle1>base>cycle2>cycle3", attr_ok, worst)
	check("attribute description carries new value", attr_desc_ok, "refs=%d" % attr_refs)
	check("attribute merged numbers.y equals new value (battle path)", attr_merge_ok)
	check("duration control strictly increases every cycle", dur_ok, worst)
	check("duration chance/strength/interval unchanged", dur_field_ok, "refs=%d" % dur_refs)
	check("duration description synced to 持续N秒", dur_desc_ok)
	check("duration merged numbers.z equals new duration", dur_merge_ok)
	check("non-attr/non-duration mechanisms reuse baseline row unchanged", mech_ok, "mech=%d reflect=%d" % [mech_refs, reflect_refs])
	check("reflect type14 rows present and kept unchanged", reflect_refs > 0, "refs=%d" % reflect_refs)

	# A. 跨档位：61-70 cycle1 同类同品质 > 51-60 基线最大值
	var max5160: Dictionary = {}
	for set_id in range(lib.tables[13].rows.size()):
		var lv := _max_level(lib, set_id)
		if lv < 51 or lv > 60:
			continue
		var qk := _quality_kind(lib, set_id)
		for pieces in range(2, 5):
			for eid in _baseline_ids(lib, set_id, pieces):
				var ev: Array = lib.tables[5].rows[int(eid)].values
				if int(ev[4]) not in ATTR:
					continue
				var key := "%d:%d" % [int(ev[4]), qk]
				max5160[key] = maxi(int(max5160.get(key, 0)), int(ev[5]))
	var min6170: Dictionary = {}
	var band_sets: Dictionary = {}
	for row in lib.tables[2].rows:
		if int(row.get("level_rule_cycle", 0)) != 1:
			continue
		var lv := int(row.values[5])
		if lv < 61 or lv > 70:
			continue
		var link: Array = row.values[30]
		if int(link[0]) != 13 or int(link[1]) < 0:
			continue
		band_sets[int(link[1])] = true
	for set_id in band_sets:
		var qk := _quality_kind(lib, int(set_id))
		for pieces in range(2, 5):
			for eid in EquipmentRules.suit_effects(lib, int(set_id), pieces, 1):
				var ev: Array = lib.tables[5].rows[int(eid)].values
				if int(ev[4]) not in ATTR:
					continue
				var key := "%d:%d" % [int(ev[4]), qk]
				min6170[key] = mini(int(min6170.get(key, 999999999)), int(ev[5]))
	var band_ok := true
	var band_detail := ""
	var band_checked := 0
	for key in min6170:
		if max5160.has(key):
			band_checked += 1
			if int(min6170[key]) <= int(max5160[key]):
				band_ok = false
				band_detail += "%s min7=%d max6=%d; " % [key, int(min6170[key]), int(max5160[key])]
	check("band 61-70 attribute bonus exceeds 51-60 max for same type/quality", band_ok and band_checked >= 8, "checked=%d %s" % [band_checked, band_detail])

	# D. 2/3/4 件累加（取一个 cycle1 四件套装）
	var suit_id := -1
	for sid in band_sets:
		if _gen_pieces(lib, int(sid), 1).size() == 4:
			suit_id = int(sid)
			break
	check("found a cycle1 4-piece set for stacking check", suit_id >= 0)
	var t2: Array = []
	var t3: Array = []
	var t4: Array = []
	if suit_id >= 0:
		var pieces := _gen_pieces(lib, suit_id, 1)
		var id_items: Array = []
		for gid in pieces:
			id_items.append({ "id": int(gid), "uid": 6000 + int(gid) })
		var one := EquipmentRules.active_suit_effects(lib, [id_items[0]])
		var two := EquipmentRules.active_suit_effects(lib, id_items.slice(0, 2))
		var three := EquipmentRules.active_suit_effects(lib, id_items.slice(0, 3))
		var four := EquipmentRules.active_suit_effects(lib, id_items)
		t2 = EquipmentRules.suit_effects(lib, suit_id, 2, 1)
		t3 = EquipmentRules.suit_effects(lib, suit_id, 3, 1)
		t4 = EquipmentRules.suit_effects(lib, suit_id, 4, 1)
		var exp3: Array = t2.duplicate()
		exp3.append_array(t3)
		var exp4: Array = exp3.duplicate()
		exp4.append_array(t4)
		check("1 piece activates no suit effect", one.is_empty())
		check("2 pieces activate tier2 cycle ids", two == t2, "%d/%d" % [two.size(), t2.size()])
		check("3 pieces stack tier2+tier3 cycle ids", three == exp3, "%d/%d" % [three.size(), exp3.size()])
		check("4 pieces stack tier2+tier3+tier4 cycle ids", four == exp4, "%d/%d" % [four.size(), exp4.size()])
		var merged4 := EquipmentRules.merge_effects(lib, four)
		var stats4 := EquipmentRules.static_stats(merged4)
		var expect: Dictionary = {}
		for eid in four:
			var ev: Array = lib.tables[5].rows[int(eid)].values
			if int(ev[4]) not in ATTR:
				continue
			var sk := str(EquipmentRules.STATIC_EFFECT_STATS[int(ev[4])])
			expect[sk] = int(expect.get(sk, 0)) + int(ev[5])
		var sum_ok := true
		for sk in expect:
			if int(stats4.get(sk, 0)) != int(expect[sk]):
				sum_ok = false
		check("4-piece merged static_stats equals sum of cycle tier values", sum_ok, str(stats4))

	# B/C 实战链路：cycle1 套装中毒/控制时长进入 control_attacks，存档校验接受新时长
	var s0 := _gen_pieces(lib, 0, 1)
	check("set0 cycle1 generated 4 armor pieces", s0.size() == 4)
	if s0.size() == 4:
		var eff := EquipmentRules.active_suit_effects(lib, [{ "id": int(s0[0]) }, { "id": int(s0[1]) }])
		var merged := EquipmentRules.merge_effects(lib, eff)
		var poison := -1
		for eid in eff:
			if int(lib.tables[5].rows[int(eid)].values[4]) == 21:
				poison = int(eid)
		check("cycle1 set0 activates poison row", poison >= 0, str(eff))
		if poison >= 0:
			var pv: Array = lib.tables[5].rows[poison].values
			check("cycle1 poison duration = base+40 tick and desc synced",
				int(pv[6]) == 440 and str(pv[1]).find("持续11秒") >= 0 and str(pv[1]).find("每秒损失1%最大生命值") >= 0,
				"dur=%d desc=%s" % [int(pv[6]), str(pv[1])])
			var stats: Dictionary = {}
			CombatControlRules.configure_stats(stats, merged)
			var matched := false
			for atk: Vector4i in stats.control_attacks:
				if atk.x == 21 and atk.w == 440:
					matched = true
			check("battle control_attacks carries cycle1 poison duration 440", matched, str(stats.control_attacks))
			var cp_ok := CombatControlRules.valid_checkpoint({ "21": [440, 0, 40, -2] }, {}, 0)
			check("save checkpoint accepts extended poison duration 440", cp_ok)
		var s0c2 := _gen_pieces(lib, 0, 2)
		if s0c2.size() == 4:
			var eff2 := EquipmentRules.active_suit_effects(lib, [{ "id": int(s0c2[0]) }, { "id": int(s0c2[1]) }])
			var poison2 := -1
			for eid in eff2:
				if int(lib.tables[5].rows[int(eid)].values[4]) == 21:
					poison2 = int(eid)
			check("cycle2 set0 poison duration 480 (12s)", poison2 >= 0 and int(lib.tables[5].rows[poison2].values[6]) == 480
				and str(lib.tables[5].rows[poison2].values[1]).find("持续12秒") >= 0)
		var base0 := _gen_pieces(lib, 0, 0)
		if base0.size() == 4:
			var base_eff := EquipmentRules.active_suit_effects(lib, [{ "id": int(base0[0]) }, { "id": int(base0[1]) }])
			var base_poison := -1
			for eid in base_eff:
				if int(lib.tables[5].rows[int(eid)].values[4]) == 21:
					base_poison = int(eid)
			check("baseline set0 poison remains 400 tick (10s)", base_poison >= 0 and int(lib.tables[5].rows[base_poison].values[6]) == 400
				and str(lib.tables[5].rows[base_poison].values[1]).find("持续10秒") >= 0)

	# 显示=实战：wiki 标签文本与表5描述一致
	if suit_id >= 0:
		var pieces2 := _gen_pieces(lib, suit_id, 1)
		var rng := RandomNumberGenerator.new()
		var wiki_items: Array = []
		var equipped: Dictionary = {}
		for idx in range(pieces2.size()):
			rng.seed = 7000 + idx
			var item := EquipmentRules.create(lib, int(pieces2[idx]), 8000 + idx, rng)
			wiki_items.append(item)
			var slot := int(lib.row(2, int(pieces2[idx])).values[11])
			equipped[str(slot)] = int(item.uid)
		var profile := ProfileService.new_hero(lib, int(lib.row(2, int(pieces2[0])).values[8]), "测试")
		profile["equipment"] = wiki_items
		profile["equipped"] = equipped
		var wiki: LegacyEquipmentWiki = _TestWiki.new()
		root.add_child(wiki)
		wiki.configure(lib, wiki_items[0], profile, Vector2i(710, 900))
		var disp_ok := true
		var disp_detail := ""
		var check_ids: Array = []
		check_ids.append_array(t2)
		check_ids.append_array(t3)
		check_ids.append_array(t4)
		for eid in check_ids:
			var label_key := ""
			if t2.has(eid):
				label_key = "suit_effect_2_%d" % int(eid)
			elif t3.has(eid):
				label_key = "suit_effect_3_%d" % int(eid)
			else:
				label_key = "suit_effect_4_%d" % int(eid)
			if not wiki.labels.has(label_key):
				disp_ok = false
				disp_detail += "missing:%s " % label_key
				continue
			var shown := str(wiki.labels[label_key].text)
			var expected := str(lib.tables[5].rows[int(eid)].values[1])
			if shown != expected:
				disp_ok = false
				disp_detail += "%s shown=%s want=%s; " % [label_key, shown, expected]
		check("wiki/item detail displays cycle text identical to battle table5", disp_ok, disp_detail)
		wiki.queue_free()

	print("CYCLE_INDEPENDENT attr_refs=%d dur_refs=%d mech_refs=%d" % [attr_refs, dur_refs, mech_refs])
	print("ROUND4_INDEPENDENT_CYCLE_EFFECTS passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
