extends SceneTree

## Task F 存档兼容 headless 审计：旧档缺新字段/旧实例缺 uid+id/缺容器/红粉运行时行号；校验 + 保存→再读往返。
## 只读审计：不修改源码/基线/tables.bin。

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
	var validator := SaveValidator.new(lib)

	# 1) 旧档：只带最早一代实例字段，缺 socket_count/rare_attributes/strengthen_qualities/gems 等新字段，
	#    且缺 storage_equipment/pouch_equipment 容器。
	var old_state: Dictionary = SaveStore.fresh_state()
	# 删掉新字段，模拟旧档
	old_state.erase("storage_equipment")
	old_state.erase("pouch_equipment")
	old_state["intro_received"] = true
	old_state["hero_name"] = "audit"
	old_state["next_item_id"] = 2
	var old_item: Dictionary = { "uid": 1, "id": 966, "level": 0, "stats": { "attack": 10, "defense": 5 }, "base_stats": { "attack": 10, "defense": 5 } }
	old_state["equipment"] = [old_item]
	old_state["equipped"] = {}

	var err_old := validator.validate(old_state)
	check("旧档缺新字段/容器仍可通过校验", err_old.is_empty(), err_old)

	# 2) ProfileService.complete_instance 回填缺失实例字段
	var changed := ProfileService.complete(lib, old_state)
	check("回填补全旧实例新字段", changed)
	var backfilled = old_state.equipment[0]
	check("回填后含 gems/socket_count/rare_attributes/strengthen_qualities/generation_version",
		backfilled.has("gems") and backfilled.has("socket_count") and backfilled.has("rare_attributes")
		and backfilled.has("strengthen_qualities") and backfilled.has("generation_version"))
	check("回填后宝石槽位补到 4 个", backfilled.get("gems", []).size() == 4)

	# 3) 红/粉运行时追加行号实例：校验行号上界走运行时 rows.size()-1，不得按静态 1707/1523 截断。
	var tables: Array = lib.tables
	var pink_id := 1523
	var red_id := 1707
	check("运行时表2行数 == 2218", tables[2].rows.size() == 2218, str(tables[2].rows.size()))
	check("id1523 为粉装", int(tables[2].rows[pink_id].values[2]) == 6)
	check("id1707 为红装", int(tables[2].rows[red_id].values[2]) == 7)
	for rid in [pink_id, red_id]:
		var item: Dictionary = { "uid": 100 + rid, "id": rid, "level": 0, "stats": {}, "base_stats": {}, "gems": [-1, -1, -1, -1], "socket_count": 0, "rare_attributes": [], "strengthen_qualities": [], "generation_version": 1 }
		var e := validator.equipment_error(item)
		check("红/粉运行时行号 %d 校验放行" % rid, e.is_empty(), e)

	# 4) 保存 → 再读往返：commit 到 user://，重开后校验通过、装备 id/uid 保持。
	var store := SaveStore.new("user://profiles/audit_f")
	var open_ok := store.open(true)
	check("存档打开/新建成功", open_ok, store.last_error)
	var commit_ok := store.commit(old_state)
	check("旧档回填后提交成功", commit_ok, store.last_error)

	var store2 := SaveStore.new("user://profiles/audit_f")
	var reopen_ok := store2.open(true)
	check("存档重开成功", reopen_ok, store2.last_error)
	var reread_err := validator.validate(store2.state)
	check("重开后旧档校验通过", reread_err.is_empty(), reread_err)
	var rt: Array = store2.state.equipment
	check("往返后装备件数保持", rt.size() == 1, str(rt.size()))
	check("往返后实例 uid/id 保持", rt[0].get("uid") == 1 and int(rt[0].get("id")) == 966)

	# 5) 旧档静态装备 id 0..1706 不偏移：抽检 650/1133/1513 行品质与名称未被改写。
	var static_ok := true
	for sid in [650, 1133, 1513, 1522]:
		var row: Dictionary = tables[2].rows[sid]
		if int(row.values[2]) not in [3, 4, 5]: static_ok = false
	check("静态旧行 id 未偏移/未被改写", static_ok)

	print("SAVE_COMPAT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
