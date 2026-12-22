extends SceneTree

## 击杀经验即时入账验收测试（正常版 / 低难度版同内容）。
## 覆盖：
##   - 纯逻辑 XpFlowRules.apply_earned：入账、跨级、技能点、截断；
##   - 纯逻辑 XpFlowRules.migrate_pending_xp：旧 pending_xp 一次性幂等迁移；
##   - 真实 Main 接线：信号触发即入账并刷新 HUD 经验条/等级/战力；
##   - 清房 / 离开结算 / 回城不再重复加经验；
##   - 跨级立即升级、技能点增加、存活满血 / 死亡保持 0 血；
##   - 检查点落盘后重载，xp / 等级 / 技能点一致且不重复；
##   - 旧存档遗留 pending_xp 迁移幂等；试玩存档不迁移；
##   - 经验公式沿用 GroundLootRules.experience（20×怪物等级 + 武器加成）不变。

var failed := 0
var passed := 0
var _tmp_dirs: Array[String] = []

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

## 替换 HUD，避免无头环境构建完整 UI；记录最后一次刷新的 profile，用于断言即时刷新。
class StubHud:
	var last_profile: Dictionary = {}
	func refresh(profile: Dictionary, _stats: Dictionary, _is_town: bool) -> void:
		last_profile = profile.duplicate(true)
	func refresh_activity_clock(_ticks: int) -> void:
		pass

## 判定用桩：模拟 fighter 的 Boss / loot_type 标记，喂给 StageRules.is_boss_xp_target。
class _StubFighter:
	var boss_actor: bool = false
	var loot_type: int = 0

func _cleanup_dirs() -> void:
	for path in _tmp_dirs:
		var dir := DirAccess.open(path)
		if dir != null:
			for file in dir.get_files():
				dir.remove(file)

func _build_state(lib: LegacyLibrary, level: int, xp: int) -> Dictionary:
	var state := ProfileService.new_hero(lib, 2, "测试")
	state.erase("active_stage")
	state["level"] = level
	state["xp"] = xp
	state["active_stage"] = {"id": 13, "quest_id": 0}
	state["settings"]["sound"] = false
	return state

func _harness(lib: LegacyLibrary, state: Dictionary) -> Node2D:
	var dir := "user://xp_immediate_%d" % Time.get_ticks_usec()
	_tmp_dirs.append(dir)
	var saves := SaveStore.new(dir)
	saves.commit(state)
	var arena := CombatArena.new()
	get_root().add_child(arena)
	arena.load_room(lib, 4, state)
	var main_script := load("res://presentation/main.gd")
	var main := Node2D.new()
	main.set_script(main_script)
	main.content = lib
	main.saves = saves
	main.world = arena
	main.hero = arena.hero
	main.active_stage = state.active_stage.duplicate(true)
	main.current_scene = 4
	main.current_map = 0
	main.legacy_hud = StubHud.new()
	main.notice_label = Label.new()
	main._hud_ready = true
	return main

func _hero_record(combat: Dictionary, hero_id: int) -> Dictionary:
	for record in combat.get("fighters", []):
		if int(record.get("id", -1)) == hero_id:
			return record
	return {}

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()
	var hero := int(ProfileService.new_hero(lib, 2, "测试").hero)

	# ---------- 纯逻辑：apply_earned ----------
	print("== unit: apply_earned basic 500 + 400 ==")
	var s1 := _build_state(lib, 20, 500)
	var r1 := XpFlowRules.apply_earned(lib, s1, 400)
	check("apply_earned books 400 xp -> xp 900", int(s1.xp) == 900, "xp=%d" % int(s1.xp))
	check("apply_earned gained reports 400", int(r1.gained) == 400, "gained=%d" % int(r1.gained))
	check("apply_earned state carries level/skill_points", int(s1.level) >= 1 and int(s1.skill_points) >= 0,
		"level=%d sp=%d" % [int(s1.level), int(s1.skill_points)])

	print("== unit: apply_earned crosses one level, awards one skill point ==")
	var t2 := Progression.threshold(lib, hero, 2)
	var s2 := _build_state(lib, 2, t2 - 10)
	var sp_before2 := int(s2.skill_points)
	var r2 := XpFlowRules.apply_earned(lib, s2, 20)
	check("crosses 2 -> 3", int(s2.level) == 3, "level=%d" % int(s2.level))
	check("levels reported 1", int(r2.levels) == 1, "levels=%d" % int(r2.levels))
	check("skill_points +1", int(s2.skill_points) == sp_before2 + 1, "sp=%d before=%d" % [int(s2.skill_points), sp_before2])

	print("== unit: apply_earned multi-level jump awards one point per level ==")
	var t3 := Progression.threshold(lib, hero, 2) + Progression.threshold(lib, hero, 3) + Progression.threshold(lib, hero, 4)
	var s3 := _build_state(lib, 2, 0)
	var sp_before3 := int(s3.skill_points)
	var r3 := XpFlowRules.apply_earned(lib, s3, t3 + 1)
	check("multi-jump reaches at least level 5", int(s3.level) >= 5, "level=%d" % int(s3.level))
	check("skill_points equals levels gained", int(s3.skill_points) - sp_before3 == int(r3.levels),
		"sp_gain=%d levels=%d" % [int(s3.skill_points) - sp_before3, int(r3.levels)])

	print("== unit: apply_earned ignores zero / negative ==")
	var s4 := _build_state(lib, 2, 100)
	XpFlowRules.apply_earned(lib, s4, 0)
	check("zero amount keeps xp", int(s4.xp) == 100, "xp=%d" % int(s4.xp))
	XpFlowRules.apply_earned(lib, s4, -50)
	check("negative amount keeps xp", int(s4.xp) == 100, "xp=%d" % int(s4.xp))

	# ---------- 纯逻辑：旧 pending_xp 迁移 ----------
	print("== unit: migrate_pending_xp merges once and erases key ==")
	var m1 := _build_state(lib, 5, 100)
	m1["pending_xp"] = 200
	var rm1 := XpFlowRules.migrate_pending_xp(lib, m1)
	check("migrated 200 into xp", int(m1.xp) == 300, "xp=%d" % int(m1.xp))
	check("pending_xp key erased", not m1.has("pending_xp"))
	check("reports migrated 200", int(rm1.migrated) == 200, "migrated=%d" % int(rm1.migrated))
	var rm1b := XpFlowRules.migrate_pending_xp(lib, m1)
	check("second migrate adds nothing", int(m1.xp) == 300 and int(rm1b.migrated) == 0, "xp=%d" % int(m1.xp))

	print("== unit: migrate_pending_xp with no legacy key is a no-op ==")
	var m2 := _build_state(lib, 5, 100)
	var rm2 := XpFlowRules.migrate_pending_xp(lib, m2)
	check("no pending keeps xp", int(m2.xp) == 100, "xp=%d" % int(m2.xp))
	check("reports migrated 0", int(rm2.migrated) == 0)

	# ---------- 真实 Main 接线：信号即时入账 ----------
	print("== integration: kill event books 400 xp immediately and refreshes HUD ==")
	var i1 := _build_state(lib, 20, 500)
	var main1 := _harness(lib, i1)
	var hud1: StubHud = main1.legacy_hud
	main1._on_experience_earned(400)
	check("xp becomes 900 right after kill", int(main1.saves.state.xp) == 900, "xp=%d" % int(main1.saves.state.xp))
	check("HUD refreshed with 900 xp", int(hud1.last_profile.get("xp", -1)) == 900, "hud_xp=%d" % int(hud1.last_profile.get("xp", -1)))
	check("arena profile points at live state", main1.world.profile == main1.saves.state)

	print("== integration: room-clear checkpoint does not re-add xp ==")
	var xp_before_clear := int(main1.saves.state.xp)
	var sp_before_clear := int(main1.saves.state.skill_points)
	main1._on_room_cleared()
	check("xp unchanged after room-clear", int(main1.saves.state.xp) == xp_before_clear, "xp=%d" % int(main1.saves.state.xp))
	check("skill_points unchanged after room-clear", int(main1.saves.state.skill_points) == sp_before_clear)

	print("== integration: exit settlement does not re-add pending xp ==")
	var next_exit: Dictionary = main1.saves.state.duplicate(true)
	main1._prepare_exit_settlement(next_exit)
	check("exit settlement keeps xp (no pending top-up)", int(next_exit.xp) == xp_before_clear, "xp=%d" % int(next_exit.xp))

	print("== integration: consecutive kills book once each, no duplicate ==")
	var i1b := _build_state(lib, 20, 500)
	var main1b := _harness(lib, i1b)
	main1b._on_experience_earned(200)
	check("first kill books 200 -> 700", int(main1b.saves.state.xp) == 700, "xp=%d" % int(main1b.saves.state.xp))
	main1b._on_experience_earned(200)
	check("second kill books 200 -> 900 (no double)", int(main1b.saves.state.xp) == 900, "xp=%d" % int(main1b.saves.state.xp))
	main1b._on_experience_earned(0)
	check("zero-amount kill keeps 900", int(main1b.saves.state.xp) == 900, "xp=%d" % int(main1b.saves.state.xp))

	print("== integration: cross-level kill levels immediately, awards point, full heals alive hero ==")
	var t_lvl := Progression.threshold(lib, hero, 2)
	var i4 := _build_state(lib, 2, t_lvl - 10)
	var main4 := _harness(lib, i4)
	var hero4: CombatFighter = main4.hero
	var injured4 := maxi(1, int(hero4.stats.max_hp) - 50)
	hero4.stats.hp = injured4
	var sp_before4 := int(main4.saves.state.skill_points)
	main4._on_experience_earned(20)
	check("leveled up to 3", int(main4.saves.state.level) == 3, "level=%d" % int(main4.saves.state.level))
	check("skill_points +1", int(main4.saves.state.skill_points) == sp_before4 + 1, "sp=%d" % int(main4.saves.state.skill_points))
	check("alive hero full-healed to max_hp", int(hero4.stats.hp) == int(hero4.stats.max_hp),
		"hp=%d max=%d" % [int(hero4.stats.hp), int(hero4.stats.max_hp)])
	check("HUD shows new level", int(main4.legacy_hud.last_profile.get("level", -1)) == 3)

	print("== integration: dead hero levels up but stays at 0 hp ==")
	var i5 := _build_state(lib, 2, t_lvl - 10)
	var main5 := _harness(lib, i5)
	var hero5: CombatFighter = main5.hero
	hero5.dead = true
	hero5.stats.hp = 0
	main5._on_experience_earned(20)
	check("dead hero still leveled up", int(main5.saves.state.level) == 3, "level=%d" % int(main5.saves.state.level))
	check("dead hero runtime hp stays 0", int(hero5.stats.hp) == 0, "hp=%d" % int(hero5.stats.hp))

	print("== integration: checkpoint commit then reload keeps xp / level / skill_points, no duplicate ==")
	var i6 := _build_state(lib, 20, 500)
	var main6 := _harness(lib, i6)
	main6._on_experience_earned(400)
	check("kill booked xp 900 before checkpoint", int(main6.saves.state.xp) == 900, "xp=%d" % int(main6.saves.state.xp))
	var committed: bool = main6._save_position()
	check("checkpoint commits", committed, main6.saves.last_error)
	var saved_xp := int(main6.saves.state.xp)
	var saved_level := int(main6.saves.state.level)
	var saved_sp := int(main6.saves.state.skill_points)
	var reload := SaveStore.new(_tmp_dirs[-1])
	var reopened := reload.open(false)
	check("reload opens from disk", reopened, reload.last_error)
	check("reloaded xp matches memory", int(reload.state.xp) == saved_xp, "xp=%d" % int(reload.state.xp))
	check("reloaded level matches", int(reload.state.level) == saved_level)
	check("reloaded skill_points match", int(reload.state.skill_points) == saved_sp)
	check("reloaded save has no pending_xp key", not reload.state.has("pending_xp"))

	print("== integration: main-level legacy pending_xp migrates once, idempotent, persisted ==")
	var i7 := _build_state(lib, 5, 100)
	i7["pending_xp"] = 200
	var main7 := _harness(lib, i7)
	main7._migrate_legacy_pending_xp()
	check("merged legacy 200 -> xp 300", int(main7.saves.state.xp) == 300, "xp=%d" % int(main7.saves.state.xp))
	check("in-memory pending_xp erased", not main7.saves.state.has("pending_xp"))
	var reload7 := SaveStore.new(_tmp_dirs[-1])
	reload7.open(false)
	check("disk save pending_xp erased", not reload7.state.has("pending_xp"))
	check("disk save keeps migrated xp 300", int(reload7.state.xp) == 300, "xp=%d" % int(reload7.state.xp))
	var xp_before_re7 := int(main7.saves.state.xp)
	main7._migrate_legacy_pending_xp()
	check("second migration does not double-add", int(main7.saves.state.xp) == xp_before_re7, "xp=%d" % int(main7.saves.state.xp))

	print("== integration: deferred migration refresh after HUD ready syncs hero.stats / full heal ==")
	var t_mig := Progression.threshold(lib, hero, 2)
	var i9 := _build_state(lib, 2, t_mig - 10)
	i9["pending_xp"] = 200
	var main9 := _harness(lib, i9)
	main9._hud_ready = false
	var hero9: CombatFighter = main9.hero
	main9._migrate_legacy_pending_xp()
	check("migration flagged leveled", main9._migrate_leveled)
	check("state level already settled to 3", int(main9.saves.state.level) == 3, "level=%d" % int(main9.saves.state.level))
	check("hero.stats still pre-migration level before ready", int(hero9.stats.level) == 2, "stats_level=%d" % int(hero9.stats.level))
	main9._hud_ready = true
	main9._flush_migration_refresh()
	check("hero.stats.level synced to 3 after ready", int(hero9.stats.level) == 3, "stats_level=%d" % int(hero9.stats.level))
	var expected_max9 := int(CombatRules.hero_stats(lib, main9.saves.state).max_hp)
	check("hero.stats.max_hp matches migrated state", int(hero9.stats.max_hp) == expected_max9, "max=%d expected=%d" % [int(hero9.stats.max_hp), expected_max9])
	check("deferred migration full-healed alive hero", int(hero9.stats.hp) == expected_max9, "hp=%d" % int(hero9.stats.hp))
	check("HUD shows migrated level 3", int(main9.legacy_hud.last_profile.get("level", -1)) == 3)
	check("flush consumed leveled flag", not main9._migrate_leveled)
	var xp_before9 := int(main9.saves.state.xp)
	main9._migrate_legacy_pending_xp()
	check("second migration does not double-add", int(main9.saves.state.xp) == xp_before9, "xp=%d" % int(main9.saves.state.xp))

	print("== integration: deferred migration on dead hero stays at 0 hp ==")
	var i10 := _build_state(lib, 2, t_mig - 10)
	i10["pending_xp"] = 200
	var main10 := _harness(lib, i10)
	main10._hud_ready = false
	var hero10: CombatFighter = main10.hero
	hero10.dead = true
	hero10.stats.hp = 0
	main10._migrate_legacy_pending_xp()
	check("dead migration flagged leveled", main10._migrate_leveled)
	main10._hud_ready = true
	main10._flush_migration_refresh()
	check("dead hero still leveled to 3", int(main10.saves.state.level) == 3, "level=%d" % int(main10.saves.state.level))
	check("dead hero runtime hp stays 0 after ready refresh", int(hero10.stats.hp) == 0, "hp=%d" % int(hero10.stats.hp))

	print("== integration: trial store skips legacy pending migration ==")
	var trial_state := _build_state(lib, 5, 100)
	trial_state["pending_xp"] = 200
	var trial := TrialSaveStore.new(trial_state)
	var main8 := _harness(lib, _build_state(lib, 5, 100))
	main8.saves = trial
	main8._migrate_legacy_pending_xp()
	check("trial keeps pending_xp untouched", trial.state.has("pending_xp") and int(trial.state.xp) == 100,
		"xp=%d pending=%s" % [int(trial.state.xp), str(trial.state.has("pending_xp"))])

	print("== rule: StageRules.is_boss_xp_target excludes true Boss but keeps elites ==")
	var reg_f := _StubFighter.new()
	reg_f.boss_actor = false
	reg_f.loot_type = 0
	var reg_row := ["20级虎妖", 0, 20, [-1, -1]]
	check("regular enemy not boss xp target", not StageRules.is_boss_xp_target(reg_f, reg_row))
	var elite_f := _StubFighter.new()
	elite_f.boss_actor = false
	elite_f.loot_type = 0
	var elite_row := ["30级虎妖精英", 0, 30, [-1, -1]]
	check("elite not boss xp target (gets xp)", not StageRules.is_boss_xp_target(elite_f, elite_row), "name=30级虎妖精英 id87")
	var elite_boss_f := _StubFighter.new()
	elite_boss_f.boss_actor = true
	elite_boss_f.loot_type = 0
	check("elite flagged boss still not excluded (name guard)", not StageRules.is_boss_xp_target(elite_boss_f, elite_row), "name=30级虎妖精英")
	var boss_f := _StubFighter.new()
	boss_f.boss_actor = true
	boss_f.loot_type = 0
	var boss_row := ["30级白晶晶", 0, 30, [89, 12]]
	check("true boss (boss_actor) excluded", StageRules.is_boss_xp_target(boss_f, boss_row), "name=30级白晶晶 id85")
	var boss_loot_f := _StubFighter.new()
	boss_loot_f.boss_actor = false
	boss_loot_f.loot_type = 2
	var boss_loot_row := ["10级龙王", 0, 10, [89, 12]]
	check("true boss (loot_type 2) excluded", StageRules.is_boss_xp_target(boss_loot_f, boss_loot_row), "name=10级龙王 id97")

	print("== arena: true boss kill emits no experience; regular enemy emits once ==")
	var arena_xp := CombatArena.new()
	get_root().add_child(arena_xp)
	arena_xp.load_room(lib, 4, _build_state(lib, 20, 500))
	var arena_xp_events: Array[int] = []
	arena_xp.experience_earned.connect(func(amount: int): arena_xp_events.append(amount))
	var boss_victim: CombatFighter = null
	var regular_victim: CombatFighter = null
	for f in arena_xp.fighters:
		if f.hero_controlled:
			continue
		if f.boss_actor or int(f.loot_type) == 2:
			boss_victim = f
		elif int(f.loot_type) in [0, 1] and not f.breakable_prop:
			regular_victim = f
	if boss_victim != null:
		arena_xp.fighter_died(boss_victim, arena_xp.hero, 0.0, false)
		check("true boss kill emits 0 xp events", arena_xp_events.is_empty(), "events=%d" % arena_xp_events.size())
	else:
		check("boss victim present in room", false, "no boss row loaded")
	if regular_victim != null:
		arena_xp.fighter_died(regular_victim, arena_xp.hero, 0.0, false)
		check("regular enemy emits one xp event", arena_xp_events.size() == 1, "events=%d" % arena_xp_events.size())
		check("regular enemy xp >= 0", arena_xp_events[0] >= 0, "xp=%d" % arena_xp_events[0])
	else:
		check("regular victim present in room", false, "no regular row loaded")

	print("== formula: GroundLootRules.experience stays 20 x monster level + weapon bonus ==")
	var enemy20 := ["20级虎妖", 0, 20, [-1, -1]]
	check("level 20 regular base 400", GroundLootRules.experience(enemy20, 20, 0) == 400, "xp=%d" % GroundLootRules.experience(enemy20, 20, 0))
	check("level 20 regular + bonus 30 -> 430", GroundLootRules.experience(enemy20, 20, 30) == 430, "xp=%d" % GroundLootRules.experience(enemy20, 20, 30))
	var enemy5 := [0, 0, 5, 0, 0]
	check("level 5 enemy base 100 + bonus 7", GroundLootRules.experience(enemy5, 20, 7) == 107,
		"xp=%d" % GroundLootRules.experience(enemy5, 20, 7))
	var enemy1 := [0, 0, 1, 0, 0]
	check("level 1 enemy base 20", GroundLootRules.experience(enemy1, 20, 0) == 20)

	print("== scenario kinds: boss rush / money stage constants preserved ==")
	check("BossRushRules.KIND preserved", BossRushRules.KIND == "boss_rush")
	check("MoneyStageRules.KIND preserved", MoneyStageRules.KIND == "money")

	_cleanup_dirs()
	print("XP_IMMEDIATE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
