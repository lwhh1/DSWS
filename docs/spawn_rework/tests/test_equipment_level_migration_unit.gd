extends SceneTree
## 旧存档高等级装备迁移单元测试（双分支）。
## 覆盖：高周期物品按新动态行区间重掷 base_stats、保留强化差值、非属性字段原样、幂等标记、
## 确定性一致、基线 1-60 物品不动、五个角色容器 + 共享仓库 helper 与真实开存回路、
## ProfileService.complete 触发迁移并返回 changed。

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
	EquipmentLevelRules.ensure_for_level(lib, 390)
	var gen_ids: Array = EquipmentLevelRules.generated_ids(lib)
	check("generated high-cycle rows present", gen_ids.size() > 0, "count=%d" % gen_ids.size())
	var high_id := _pick_high_id(lib, gen_ids)
	var base_id := _pick_baseline_id(lib)
	check("high-cycle and baseline ids resolved", high_id >= 0 and base_id >= 0 and high_id != base_id,
		"high=%d base=%d" % [high_id, base_id])

	# ---- 1) 单物品迁移：区间 / 差值 / 保留字段 / 标记 ----
	var old := _old_item(lib, high_id, 1001, [5, 0, 0, 3, 0, 0, 2, 0, 0])
	var old_base: Dictionary = old.base_stats.duplicate(true)
	var old_stats: Dictionary = old.stats.duplicate(true)
	var old_gems: Array = old.gems.duplicate()
	var old_rare: Array = old.rare_attributes.duplicate()
	var old_quality: Array = old.strengthen_qualities.duplicate()
	var migrated := EquipmentLevelMigrationRules.migrate_item(lib, old)
	check("high-cycle item migrated", migrated)
	check("marker written", int(old.get("level_stat_version", 0)) == EquipmentLevelMigrationRules.STAT_VERSION)
	check("new base within new row [min,max]", _base_in_range(lib, high_id, old.base_stats))
	check("stats = new base + preserved strengthen delta", _stats_delta_ok(old, old_base, old_stats))
	check("non-stat fields preserved",
		old.gems == old_gems and old.rare_attributes == old_rare and old.strengthen_qualities == old_quality
		and int(old.refine) == 1 and int(old.level) == 0 and int(old.generation_version) == 1)

	# ---- 2) 幂等：二次迁移返回 false，数值不变 ----
	var base_before: Dictionary = old.base_stats.duplicate(true)
	var stats_before: Dictionary = old.stats.duplicate(true)
	var again := EquipmentLevelMigrationRules.migrate_item(lib, old)
	check("second migrate returns false (idempotent)", not again)
	check("idempotent: values unchanged", old.base_stats == base_before and old.stats == stats_before)

	# ---- 3) 确定性：相同旧物品迁移结果一致 ----
	var a := _old_item(lib, high_id, 2002, [4, 0, 1, 0, 2, 0, 0, 1, 0])
	var b := _old_item(lib, high_id, 2002, [4, 0, 1, 0, 2, 0, 0, 1, 0])
	EquipmentLevelMigrationRules.migrate_item(lib, a)
	EquipmentLevelMigrationRules.migrate_item(lib, b)
	check("deterministic: same seed yields same base/stats", a.base_stats == b.base_stats and a.stats == b.stats)

	# ---- 4) 基线 1-60 物品：v6 统一迁移重掷到新公式区间并写 version7，保留强化差值 ----
	var base_item := _old_item(lib, base_id, 3001, [1, 1, 1, 1, 1, 1, 1, 1, 1])
	var base_migrated := EquipmentLevelMigrationRules.migrate_item(lib, base_item)
	var base_delta_ok := true
	for key in EquipmentRules.STAT_KEYS:
		if int(base_item.stats.get(key, 0)) != int(base_item.base_stats.get(key, 0)) + 1:
			base_delta_ok = false
	check("baseline item migrated by v6 unified system", base_migrated
		and int(base_item.get("equipment_stat_system_version", 0)) == 7
		and _base_in_range(lib, base_id, base_item.base_stats) and base_delta_ok)

	# ---- 5) migrate_state 覆盖五个容器 ----
	var state := {
		"level": 390,
		"equipment": [_old_item(lib, high_id, 4001, [2, 0, 0, 0, 1, 0, 0, 0, 0])],
		"storage_equipment": [_old_item(lib, high_id, 4002, [0, 3, 0, 0, 0, 2, 0, 0, 0])],
		"pouch_equipment": [_old_item(lib, high_id, 4003, [0, 0, 4, 0, 0, 0, 1, 0, 0])],
		"waiting_equipment": [_old_item(lib, high_id, 4004, [1, 1, 1, 1, 1, 1, 1, 1, 1])],
		"menu_script": { "reserve": { "equipment": [_old_item(lib, high_id, 4005, [0, 0, 0, 5, 0, 0, 0, 2, 0])] } }
	}
	var state_changed := EquipmentLevelMigrationRules.migrate_state(lib, state)
	check("migrate_state reports change", state_changed)
	check("all five containers migrated & marked", _all_marked(state))
	check("second migrate_state idempotent", not EquipmentLevelMigrationRules.migrate_state(lib, state))

	# ---- 6) 共享仓库 helper：warehouse_uid 保留，幂等 ----
	var wh_snapshot := {
		"storage_equipment": [_old_item(lib, high_id, 5001, [3, 0, 0, 2, 0, 0, 0, 0, 0])],
		"waiting_equipment": [_old_item(lib, high_id, 5002, [0, 2, 0, 0, 1, 0, 0, 0, 0])]
	}
	wh_snapshot.storage_equipment[0]["warehouse_uid"] = 1
	wh_snapshot.waiting_equipment[0]["warehouse_uid"] = 2
	var wh_changed := EquipmentLevelMigrationRules.migrate_warehouse(lib, wh_snapshot)
	check("warehouse helper migrates", wh_changed)
	check("warehouse_uid preserved",
		int(wh_snapshot.storage_equipment[0].warehouse_uid) == 1
		and int(wh_snapshot.waiting_equipment[0].warehouse_uid) == 2)
	check("warehouse helper idempotent", not EquipmentLevelMigrationRules.migrate_warehouse(lib, wh_snapshot))

	# ---- 7) ProfileService.complete 触发迁移并返回 changed ----
	var prof_state := {
		"level": 390, "hero": 1, "intro_received": true, "next_item_id": 6001,
		"equipment": [_old_item(lib, high_id, 6001, [2, 0, 0, 1, 0, 0, 1, 0, 0])],
		"storage_equipment": [], "pouch_equipment": [], "waiting_equipment": []
	}
	var complete_changed := ProfileService.complete(lib, prof_state)
	check("ProfileService.complete triggers migration", complete_changed)
	check("profile equipment marked", int(prof_state.equipment[0].get("level_stat_version", 0)) == 3)
	check("profile equipment base in range", _base_in_range(lib, high_id, prof_state.equipment[0].base_stats))

	# ---- 8) 真实仓库临时目录：commit 前迁移，open 重读一致且不叠加 ----
	_warehouse_round_trip(lib, high_id)

	# ---- 9) 旧 v2 动态行 ID 重映射（真实旧库布局样例，thread_b 实测）----
	# v2 布局：cycle1 2442 行 2634..5075（跳过 88 个撞静态65的模板），cycle2..6 各 2530 行。
	check("legacy template count = 2530",
		EquipmentLevelMigrationRules.legacy_templates(lib).size() == 2530)
	# 防具 c1：old 2689 -> source 69（暗金鱼鳞肩）
	_remap_case(lib, 2689, 69, 1, 8001, [3, 0, 0, 0, 2, 0, 0, 0, 0], true)
	# 红腰 c6：old 16845 -> source 1749（红·血涯七殇腰 Lv390）
	_remap_case(lib, 16845, 1749, 6, 8002, [1, 0, 0, 0, 1, 0, 0, 0, 0], true)
	# 武器 c1 撞静态区间：old 2634 -> source 5；old 2635 -> source 6
	_remap_case(lib, 2634, 5, 1, 8003, [0, 0, 0, 2, 0, 0, 0, 0, 0], false)
	_remap_case(lib, 2635, 6, 1, 8004, [0, 0, 0, 0, 0, 0, 1, 0, 0], false)
	# c1 非静态区间：old 2698 -> cycle1 列表第 64 项 source 78（落日无尽肩）
	_remap_case(lib, 2698, 78, 1, 8005, [0, 2, 0, 0, 0, 0, 0, 0, 0], true)

	# 9d 新 v3 静态 q5/q6 武器（2634..2743）：id 不变、武器特效保留
	var rng := RandomNumberGenerator.new()
	rng.seed = 8101 * 7919 + 2634
	var weapon_item := EquipmentRules.create(lib, 2634, 8101, rng)
	var weapon_effects: Array = weapon_item.weapon_special_effects.duplicate()
	var weapon_id_before := int(weapon_item.id)
	EquipmentLevelMigrationRules.migrate_item(lib, weapon_item)
	check("v3 static weapon id unchanged", int(weapon_item.id) == weapon_id_before)
	check("v3 static weapon effects preserved", weapon_item.weapon_special_effects == weapon_effects)
	check("current layout=4", int(weapon_item.get("equip_row_layout", 0)) == 4)

	# 9e ProfileService.complete 路径：旧 v2 动态 id 先重映射再补缺/迁移（红腰 c6 old 16845）
	var remap_state := {
		"level": 390, "hero": 1, "intro_received": true, "next_item_id": 8201,
		"equipment": [_legacy_item(16845, 8201, [2, 0, 0, 1, 0, 0, 0, 0, 0])],
		"storage_equipment": [], "pouch_equipment": [], "waiting_equipment": []
	}
	var remap_complete := ProfileService.complete(lib, remap_state)
	check("complete remap path reports change", remap_complete)
	var remapped_item: Dictionary = remap_state.equipment[0]
	var remap_info: Dictionary = EquipmentLevelRules.generated_info(lib, int(remapped_item.id))
	check("complete remap: source/cycle match", int(remap_info.get("source", -1)) == 1749
		and int(remap_info.get("cycle", -1)) == 6, "id=%d" % int(remapped_item.id))
	check("complete remap: layout=4 and stat marked",
		int(remapped_item.get("equip_row_layout", 0)) == 4
		and int(remapped_item.get("level_stat_version", 0)) == 3)

	# 9f 共享仓库回路：旧 v2 动态物品 commit → reopen 后已是新动态行
	_warehouse_remap_round_trip(lib, 16845, 1749, 6)

	# 9g v3→v4 布局重映射：v3 动态 id（layout=3, 2744..221103）→ 当前动态行，写 layout=4；幂等；静态/当前布局不动
	check("v3 template count = 2632", EquipmentLevelMigrationRules.v3_templates(lib).size() == 2632,
		str(EquipmentLevelMigrationRules.v3_templates(lib).size()))
	# v3 cycle1 首行 2744 → source 5 cycle 1 → 当前 id 2816
	_remap_v3_case(lib, 2744, 5, 1, 8401, [2, 0, 0, 1, 0, 0, 0, 0, 0])
	# v3 cycle2 首行 5280 → source 0 cycle 2 → 当前 id 5420
	_remap_v3_case(lib, 5280, 0, 2, 8402, [0, 0, 2, 0, 0, 1, 0, 0, 0])
	# v3 cycle3 首行 7912 → source 0 cycle 3 → 当前 id 8124
	var v3_c3 := _legacy_item(7912, 8403, [0, 0, 0, 0, 0, 0, 0, 0, 0])
	v3_c3["equip_row_layout"] = 3
	check("v3 cycle3 id remapped", EquipmentLevelMigrationRules.remap_legacy_row_id(lib, v3_c3))
	var v3_c3_info: Dictionary = EquipmentLevelRules.generated_info(lib, int(v3_c3.id))
	check("v3 cycle3 source/cycle", int(v3_c3_info.get("source", -1)) == 0
		and int(v3_c3_info.get("cycle", -1)) == 3, str(v3_c3_info))
	# 当前布局（layout=4）物品即便 id 落在 v3 旧区间也不动
	var cur_item := {"uid": 8404, "id": 2816, "equip_row_layout": 4}
	check("layout=4 item untouched", not EquipmentLevelMigrationRules.remap_legacy_row_id(lib, cur_item)
		and int(cur_item.id) == 2816)
	# v3 静态 q5/q6 武器行（layout=3, id 2634）属于基线，不动
	var static_v3 := {"uid": 8405, "id": 2634, "equip_row_layout": 3}
	check("layout=3 baseline row untouched", not EquipmentLevelMigrationRules.remap_legacy_row_id(lib, static_v3)
		and int(static_v3.id) == 2634)
	# v3 动态物品经 migrate_item：id 重映射 + 数值迁移一次完成
	var v3_mig := _legacy_item(2744, 8406, [5, 5, 5, 5, 5, 5, 5, 5, 5])
	v3_mig["equip_row_layout"] = 3
	check("v3 item migrate_item", EquipmentLevelMigrationRules.migrate_item(lib, v3_mig))
	check("v3 item migrated id/layout", int(v3_mig.id) == 2816 and int(v3_mig.get("equip_row_layout", 0)) == 4,
		"id=%d" % int(v3_mig.id))
	check("v3 item base in mapped row range", _base_in_range(lib, 2816, v3_mig.base_stats))

	print("EQUIPMENT_LEVEL_MIGRATION_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _pick_high_id(lib: LegacyLibrary, ids: Array) -> int:
	if ids.is_empty(): return -1
	for quality in [7, 6, 4]:
		for raw in ids:
			var row: Dictionary = lib.tables[2].rows[int(raw)]
			if int(row.values[2]) == quality: return int(raw)
	return int(ids[0])

func _pick_baseline_id(lib: LegacyLibrary) -> int:
	var baseline := EquipmentLevelRules.baseline_size(lib)
	for i in range(baseline):
		var row: Dictionary = lib.tables[2].rows[i]
		if int(row.values[5]) <= 60: return i
	return 0

func _old_item(lib: LegacyLibrary, row_id: int, uid: int, deltas: Array) -> Dictionary:
	var row: Dictionary = lib.row(2, row_id)
	var base: Dictionary = {}
	var stats: Dictionary = {}
	for i in range(EquipmentRules.STAT_KEYS.size()):
		var key: String = EquipmentRules.STAT_KEYS[i]
		var lo := int(row.values[12 + i * 2])
		var b := lo
		base[key] = b
		stats[key] = b + int(deltas[i])
	return {
		"uid": uid, "id": row_id, "level": 0, "refine": 1,
		"stats": stats, "base_stats": base, "socket_count": 4,
		"gems": [-1, -1, -1, -1], "rare_attributes": [], "strengthen_qualities": [1],
		"generation_version": 1, "equip_row_layout": 4
	}

func _base_in_range(lib: LegacyLibrary, row_id: int, base: Dictionary) -> bool:
	var row: Dictionary = lib.row(2, row_id)
	for i in range(EquipmentRules.STAT_KEYS.size()):
		var key: String = EquipmentRules.STAT_KEYS[i]
		var lo := int(row.values[12 + i * 2])
		var hi := int(row.values[13 + i * 2])
		var v := int(base.get(key, 0))
		if v < lo or v > hi: return false
	return true

func _stats_delta_ok(item: Dictionary, old_base: Dictionary, old_stats: Dictionary) -> bool:
	for key in EquipmentRules.STAT_KEYS:
		var expect := int(item.base_stats[key]) + (int(old_stats.get(key, 0)) - int(old_base.get(key, 0)))
		if int(item.stats[key]) != expect: return false
	return true

func _dict_int_equal(a: Dictionary, b: Dictionary) -> bool:
	if a.keys() != b.keys(): return false
	for key in a:
		if int(a[key]) != int(b[key]): return false
	return true

func _all_marked(state: Dictionary) -> bool:
	var groups: Array = [
		state.get("equipment", []), state.get("storage_equipment", []),
		state.get("pouch_equipment", []), state.get("waiting_equipment", [])
	]
	var menu: Variant = state.get("menu_script", {})
	if menu is Dictionary:
		var reserve: Variant = menu.get("reserve", {})
		if reserve is Dictionary: groups.append(reserve.get("equipment", []))
	for group in groups:
		for item in group:
			if not item is Dictionary or int(item.get("level_stat_version", 0)) != EquipmentLevelMigrationRules.STAT_VERSION:
				return false
	return true

func _warehouse_round_trip(lib: LegacyLibrary, high_id: int) -> void:
	var dir := ProjectSettings.globalize_path("user://wh_mig_test")
	DirAccess.make_dir_recursive_absolute(dir)
	var existing := DirAccess.open(dir)
	if existing:
		for file_name in existing.get_files():
			existing.remove(file_name)
	var item := _old_item(lib, high_id, 7001, [2, 0, 0, 1, 0, 0, 0, 0, 0])
	item["warehouse_uid"] = 1
	var snapshot := {
		"version": SharedWarehouse.VERSION, "established": true, "bag_unlocked": { "2": 4 },
		"storage_equipment": [item], "waiting_equipment": [],
		"storage_inventory": {}, "waiting_inventory": {}, "next_warehouse_uid": 2, "legacy_sources": {}
	}
	var wh := SharedWarehouse.new(lib, dir)
	var committed := wh.commit(snapshot)
	check("warehouse commit ok", committed, wh.last_error)
	if committed:
		check("committed state migrated", int(wh.state.storage_equipment[0].get("level_stat_version", 0)) == 3)
		var base_after: Dictionary = wh.state.storage_equipment[0].base_stats.duplicate(true)
		var stats_after: Dictionary = wh.state.storage_equipment[0].stats.duplicate(true)
		var wh2 := SharedWarehouse.new(lib, dir)
		var opened := wh2.open()
		check("warehouse reopen ok", opened, wh2.last_error)
		var reopened_base: Dictionary = wh2.state.storage_equipment[0].base_stats
		var reopened_stats: Dictionary = wh2.state.storage_equipment[0].stats
		check("reopen reads migrated values",
			_dict_int_equal(reopened_base, base_after) and _dict_int_equal(reopened_stats, stats_after))
		check("reopen keeps idempotent marker", int(wh2.state.storage_equipment[0].level_stat_version) == 3)

func _legacy_item(old_id: int, uid: int, deltas: Array) -> Dictionary:
	var base: Dictionary = {}
	var stats: Dictionary = {}
	for i in range(EquipmentRules.STAT_KEYS.size()):
		var key: String = EquipmentRules.STAT_KEYS[i]
		base[key] = 0
		stats[key] = int(deltas[i])
	return {
		"uid": uid, "id": old_id, "level": 0, "refine": 1,
		"stats": stats, "base_stats": base, "socket_count": 4,
		"gems": [-1, -1, -1, -1], "rare_attributes": [], "strengthen_qualities": [1],
		"generation_version": 1
	}

func _remap_case(lib: LegacyLibrary, old_id: int, want_source: int, want_cycle: int,
		uid: int, deltas: Array, armor_empty: bool) -> void:
	var item := _legacy_item(old_id, uid, deltas)
	var old_base: Dictionary = item.base_stats.duplicate(true)
	var old_stats: Dictionary = item.stats.duplicate(true)
	var old_gems: Array = item.gems.duplicate()
	var old_rare: Array = item.rare_attributes.duplicate()
	var old_quality: Array = item.strengthen_qualities.duplicate()
	var changed := EquipmentLevelMigrationRules.migrate_item(lib, item)
	var tag := "old%d" % old_id
	check("remap %s: changed" % tag, changed)
	check("remap %s: id rewritten" % tag, int(item.id) != old_id, "old=%d new=%d" % [old_id, int(item.id)])
	var info: Dictionary = EquipmentLevelRules.generated_info(lib, int(item.id))
	check("remap %s: source matches" % tag, int(info.get("source", -1)) == want_source,
		"src=%d want=%d" % [int(info.get("source", -1)), want_source])
	check("remap %s: cycle matches" % tag, int(info.get("cycle", -1)) == want_cycle)
	check("remap %s: not new static weapon row" % tag, int(item.id) < 2634 or int(item.id) > 2743,
		"new=%d" % int(item.id))
	check("remap %s: layout marker=4" % tag, int(item.get("equip_row_layout", 0)) == 4)
	if armor_empty:
		check("remap %s: armor no weapon effects" % tag, item.get("weapon_special_effects", []) == [])
	check("remap %s: base in new row range" % tag, _base_in_range(lib, int(item.id), item.base_stats))
	check("remap %s: stats delta preserved" % tag, _stats_delta_ok(item, old_base, old_stats))
	check("remap %s: non-stat fields preserved" % tag,
		item.gems == old_gems and item.rare_attributes == old_rare and item.strengthen_qualities == old_quality
		and int(item.refine) == 1 and int(item.level) == 0)
	var id_before := int(item.id)
	var base_before: Dictionary = item.base_stats.duplicate(true)
	EquipmentLevelMigrationRules.migrate_item(lib, item)
	check("remap %s: second pass keeps id" % tag, int(item.id) == id_before)
	check("remap %s: second pass keeps values" % tag, item.base_stats == base_before)

func _warehouse_remap_round_trip(lib: LegacyLibrary, old_id: int, want_source: int, want_cycle: int) -> void:
	var dir := ProjectSettings.globalize_path("user://wh_remap_test")
	DirAccess.make_dir_recursive_absolute(dir)
	var existing := DirAccess.open(dir)
	if existing:
		for file_name in existing.get_files():
			existing.remove(file_name)
	var item := _legacy_item(old_id, 8301, [2, 0, 0, 1, 0, 0, 0, 0, 0])
	item["warehouse_uid"] = 1
	var snapshot := {
		"version": SharedWarehouse.VERSION, "established": true, "bag_unlocked": { "2": 4 },
		"storage_equipment": [item], "waiting_equipment": [],
		"storage_inventory": {}, "waiting_inventory": {}, "next_warehouse_uid": 2, "legacy_sources": {}
	}
	var wh := SharedWarehouse.new(lib, dir)
	var committed := wh.commit(snapshot)
	check("warehouse remap commit ok", committed, wh.last_error)
	if committed:
		var stored: Dictionary = wh.state.storage_equipment[0]
		var info: Dictionary = EquipmentLevelRules.generated_info(lib, int(stored.id))
		check("warehouse remap: source/cycle match",
			int(info.get("source", -1)) == want_source and int(info.get("cycle", -1)) == want_cycle)
		check("warehouse remap: layout=4", int(stored.get("equip_row_layout", 0)) == 4)
		var wh2 := SharedWarehouse.new(lib, dir)
		var opened := wh2.open()
		check("warehouse remap reopen ok", opened, wh2.last_error)
		var reopened: Dictionary = wh2.state.storage_equipment[0]
		check("warehouse remap reopen keeps new id", int(reopened.id) == int(stored.id))
		check("warehouse remap reopen keeps layout", int(reopened.get("equip_row_layout", 0)) == 4)

func _remap_v3_case(lib: LegacyLibrary, old_id: int, want_source: int, want_cycle: int,
		uid: int, deltas: Array) -> void:
	var item := _legacy_item(old_id, uid, deltas)
	item["equip_row_layout"] = 3
	var old_base: Dictionary = item.base_stats.duplicate(true)
	var old_stats: Dictionary = item.stats.duplicate(true)
	var changed := EquipmentLevelMigrationRules.migrate_item(lib, item)
	var tag := "v3old%d" % old_id
	check("remap %s: changed" % tag, changed)
	check("remap %s: id rewritten to new range" % tag, int(item.id) >= 2816, "new=%d" % int(item.id))
	var info: Dictionary = EquipmentLevelRules.generated_info(lib, int(item.id))
	check("remap %s: source/cycle match" % tag, int(info.get("source", -1)) == want_source
		and int(info.get("cycle", -1)) == want_cycle, str(info))
	check("remap %s: layout marker=4" % tag, int(item.get("equip_row_layout", 0)) == 4)
	check("remap %s: base in new row range" % tag, _base_in_range(lib, int(item.id), item.base_stats))
	check("remap %s: stats delta preserved" % tag, _stats_delta_ok(item, old_base, old_stats))
	var id_before := int(item.id)
	var base_before: Dictionary = item.base_stats.duplicate(true)
	EquipmentLevelMigrationRules.migrate_item(lib, item)
	check("remap %s: second pass keeps id/values" % tag, int(item.id) == id_before and item.base_stats == base_before)
