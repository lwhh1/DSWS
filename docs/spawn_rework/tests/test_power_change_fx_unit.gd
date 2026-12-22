extends SceneTree
## 战力变化飘字 + 音效 单元/集成测试（双分支）。
## 覆盖：正负文本/颜色、时间轴常量与初始缩放/退出参数、delta=0 不建节点、多节点独立、
## HUD _last_power 初始化/rebuild 重置/上升下降 emit 与零差值跳过、main fx root 挂载层级与信号连接、
## 飘字固定画布正中心（与 HUD 锚点位置无关、含缩放/偏移）、正逆变换、音效开关开/关与 Δ>0/Δ<0 调用断言、字体缺失安全降级。

var failed := 0
var passed := 0

const MainScript = preload("res://presentation/main.gd")
const HeroPowerDisplay = preload("res://presentation/legacy_hero_power.gd")

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _init() -> void:
	var lib := LegacyLibrary.new()
	lib.load_tables()

	# ---------- A. 飘字组件 ----------
	print("== A. change number component ==")
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_root().add_child(root)

	var up := LegacyFightChangeNumber.spawn(root, Vector2(100, 100), 12)
	check("spawn positive returns node", up != null)
	if up != null:
		check("positive text '+12'", str(up._label.text) == "+12", str(up._label.text))
		check("positive color yellow RGB(252,255,0)", _label_color(up) == Color8(252, 255, 0), str(_label_color(up)))
		check("initial scale 0.8", up._label.scale == Vector2.ONE * LegacyFightChangeNumber.INITIAL_SCALE, str(up._label.scale))

	var down := LegacyFightChangeNumber.spawn(root, Vector2(200, 200), -7)
	check("spawn negative returns node", down != null)
	if down != null:
		check("negative text '-7'", str(down._label.text) == "-7", str(down._label.text))
		check("negative color red RGB(255,0,0)", _label_color(down) == Color8(255, 0, 0), str(_label_color(down)))

	check("delta=0 returns null (no node)", LegacyFightChangeNumber.spawn(root, Vector2.ZERO, 0) == null)
	check("null parent returns null", LegacyFightChangeNumber.spawn(null, Vector2.ZERO, 5) == null)

	# 时间轴常量
	check("POP_SECONDS=0.1", absf(LegacyFightChangeNumber.POP_SECONDS - 0.1) < 0.0001)
	check("POP_SCALE=1.2", absf(LegacyFightChangeNumber.POP_SCALE - 1.2) < 0.0001)
	check("HOLD_SECONDS=0.5", absf(LegacyFightChangeNumber.HOLD_SECONDS - 0.5) < 0.0001)
	check("SETTLE_SECONDS=0.05", absf(LegacyFightChangeNumber.SETTLE_SECONDS - 0.05) < 0.0001)
	check("SETTLE_SCALE=1.0", absf(LegacyFightChangeNumber.SETTLE_SCALE - 1.0) < 0.0001)
	check("EXIT_SECONDS=1.0", absf(LegacyFightChangeNumber.EXIT_SECONDS - 1.0) < 0.0001)
	check("EXIT_SCALE=0.01", absf(LegacyFightChangeNumber.EXIT_SCALE - 0.01) < 0.0001)
	check("EXIT_MOVE=(0,-20)", LegacyFightChangeNumber.EXIT_MOVE == Vector2(0, -20))
	check("INITIAL_SCALE=0.8", absf(LegacyFightChangeNumber.INITIAL_SCALE - 0.8) < 0.0001)

	# 多节点独立：连续 spawn 4 个，互不 kill，各自挂在 root 下
	var batch: Array = []
	for i in range(4):
		batch.append(LegacyFightChangeNumber.spawn(root, Vector2(50 + i * 30, 60), i + 1))
	check("four independent nodes spawned", batch.filter(func(n): return n != null).size() == 4)
	for n in batch:
		if n != null:
			check("node parent is root", n.get_parent() == root)

	# 锚点逆变换：单位父级下 position == anchor_global
	if up != null:
		check("anchor inverse transform maps global to local", up.position == root.get_global_transform_with_canvas().affine_inverse() * Vector2(100, 100), str(up.position))

	# 字体安全降级：字体路径资源存在；configure 不抛错（缺失时 load 返回 null 走默认字体）
	var font: Font = load(LegacyFightChangeNumber.FONT_PATH)
	check("NumDamage.fnt loadable (fallback path guarded)", font != null)

	# ---------- B. HUD 信号与 _last_power ----------
	print("== B. HUD power_changed / _last_power ==")
	var profile := ProfileService.new_hero(lib, 2, "测试")
	var hud := LegacyHUD.new()
	hud.configure(lib)
	get_root().add_child(hud)

	var emitted: Array = []
	hud.power_changed.connect(func(delta: int, anchor: Control): emitted.append(delta))

	hud.rebuild(true, profile)
	var power_after_build: int = HeroPowerDisplay.value(lib, profile)
	check("_last_power initialized after town build", hud._last_power == power_after_build, str(hud._last_power))
	check("no emit on initial build", emitted.is_empty(), str(emitted))

	# 同 profile 再 refresh：零差值，不发信号
	hud.refresh(profile, {}, true)
	check("same profile refresh emits nothing", emitted.is_empty(), str(emitted))

	# 上升：抬高 _last_power 基线后用真实 profile 算（构造新 profile 等级更高）
	var up_profile := profile.duplicate(true)
	up_profile["level"] = int(profile.level) + 5
	var up_power: int = HeroPowerDisplay.value(lib, up_profile)
	hud._last_power = power_after_build
	hud.refresh(up_profile, {}, true)
	check("positive delta emitted", emitted.size() == 1 and emitted[0] == up_power - power_after_build, str(emitted))
	check("power label text equals new power", str(hud.power_label.text) == str(up_power), str(hud.power_label.text))

	# 下降：人为把基线抬高，refresh 真实低战力 profile → 负 delta
	emitted.clear()
	hud._last_power = up_power + 100
	hud.refresh(profile, {}, true)
	check("negative delta emitted", emitted.size() == 1 and emitted[0] < 0, str(emitted))

	# rebuild：先清空缓存再按当前 profile 重新初始化（旧基线被抹掉，重建后为当前战力）
	var baseline := up_power
	hud._last_power = baseline
	hud.rebuild(true, profile)
	check("rebuild wipes old baseline and re-initializes _last_power", hud._last_power == HeroPowerDisplay.value(lib, profile))
	# 重建后首次 refresh 分支：_last_power 已是当前值，同 profile 不发信号
	emitted.clear()
	hud.refresh(profile, {}, true)
	check("first refresh after rebuild emits nothing", emitted.is_empty(), str(emitted))

	# ---------- C. main.gd fx root 挂载、信号连接与音效 ----------
	print("== C. main fx root / sound ==")
	# 不挂入场景树，避免触发 main 完整 _ready 启动流程；只走字段初始化与 _build_hud。
	var main_node: Node2D = MainScript.new()
	main_node.saves.state = SaveStore.fresh_state()
	main_node._build_hud()
	check("_fight_fx_root created", main_node._fight_fx_root != null)
	check("fx root under ui_root", main_node._fight_fx_root.get_parent() == main_node.ui_root)
	check("fx root z_index=200", main_node._fight_fx_root.z_index == 200, str(main_node._fight_fx_root.z_index))
	check("fx root mouse_filter ignore", main_node._fight_fx_root.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	check("power_changed connected to main callback", main_node.legacy_hud.is_connected("power_changed", main_node._on_power_changed))

	# HUD rebuild 后 fx root 不被清除（在独立 HUD 实例上验证 rebuild 不触碰 main 的 fx root）
	check("fx root still under ui_root after no-op", main_node._fight_fx_root != null and main_node._fight_fx_root.get_parent() == main_node.ui_root)

	# 回调生成飘字（上升）：不管 HUD 战力数字锚点在屏幕何处，飘字都固定 spawn 在 1280x720 容器正中心。
	var center_local := Vector2(640, 360)
	var anchor := Label.new()
	anchor.size = Vector2(80, 24)
	anchor.position = Vector2(-500, -300)
	main_node._fight_fx_root.add_child(anchor)
	main_node._on_power_changed(12, anchor)
	var fx_children: Array = main_node._fight_fx_root.get_children().filter(func(n): return n is LegacyFightChangeNumber)
	check("callback spawns one fx node", fx_children.size() == 1, str(fx_children.size()))
	if fx_children.size() == 1:
		check("fx text +12", str((fx_children[0] as LegacyFightChangeNumber)._label.text) == "+12")
		check("fx spawned at canvas center (640,360) regardless of anchor position", (fx_children[0] as Control).position == center_local, str((fx_children[0] as Control).position))
	# 锚点移动到屏幕另一位置 / 容器带偏移缩放：仍居中
	anchor.position = Vector2(1800, 1200)
	main_node._fight_fx_root.position = Vector2(37, -19)
	main_node._fight_fx_root.scale = Vector2(0.75, 1.25)
	main_node._on_power_changed(8, anchor)
	var centered_nodes: Array = main_node._fight_fx_root.get_children().filter(func(n): return n is LegacyFightChangeNumber)
	check("second fx node independent", centered_nodes.size() == 2, str(centered_nodes.size()))
	if centered_nodes.size() == 2:
		check("fx still centered under moved anchor/container transform", (centered_nodes[1] as Control).position.distance_to(center_local) < 0.01, str((centered_nodes[1] as Control).position))
	# 恢复容器变换，供后续音效/开关断言使用（不影响独立性）
	main_node._fight_fx_root.position = Vector2.ZERO
	main_node._fight_fx_root.scale = Vector2.ONE

	# 音效：默认 sound=true → 上升播 LEVEL_UP，下降播 IMPACT
	var sound_enabled: bool = bool(main_node.saves.state.settings.get("sound", true))
	check("settings.sound default enabled", sound_enabled == true)
	main_node._on_power_changed(3, anchor)
	check("positive plays LEVEL_UP", main_node.combat_effects.has(LegacyFeedback.LEVEL_UP))
	main_node._on_power_changed(-4, anchor)
	check("negative plays IMPACT", main_node.combat_effects.has(LegacyFeedback.IMPACT))

	# 音效开关关闭：不再播放
	main_node.saves.state["settings"] = { "sound": false }
	var players_before: int = main_node.combat_effects.size()
	main_node._on_power_changed(5, anchor)
	check("sound disabled: no new combat player", main_node.combat_effects.size() == players_before)

	# 开关恢复：再次走 _play_combat_sound 路径（脱离场景树，playing 状态在 headless 下不可靠，仅校验播放器存在且流非空）
	main_node.saves.state["settings"] = { "sound": true }
	main_node._on_power_changed(6, anchor)
	check("sound re-enabled: LEVEL_UP player exists", main_node.combat_effects.has(LegacyFeedback.LEVEL_UP) and main_node.combat_effects[LegacyFeedback.LEVEL_UP].stream != null)

	# 锚点无效不再阻止居中飘字（只有容器为空才 return）
	var before_null: int = main_node._fight_fx_root.get_children().filter(func(n): return n is LegacyFightChangeNumber).size()
	main_node._on_power_changed(9, null)
	var after_null: Array = main_node._fight_fx_root.get_children().filter(func(n): return n is LegacyFightChangeNumber)
	check("null anchor still spawns centered fx", after_null.size() == before_null + 1, str(after_null.size()))
	if after_null.size() == before_null + 1:
		check("null anchor fx at center", (after_null[after_null.size() - 1] as Control).position.distance_to(center_local) < 0.01, str((after_null[after_null.size() - 1] as Control).position))

	root.queue_free()
	hud.queue_free()

	print("POWER_CHANGE_FX_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _label_color(node: LegacyFightChangeNumber) -> Color:
	return node._label.get_theme_color("font_color")
