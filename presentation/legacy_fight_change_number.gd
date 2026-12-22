class_name LegacyFightChangeNumber
extends Control

# ---- 时间轴常量：全部来自原版反汇编立即数 ----
const POP_SECONDS := 0.1            # 0x3dcccccd
const POP_SCALE := 1.2              # 0x3f99999a（立即数；与节点/窗口尺寸比的换算未定）
const HOLD_SECONDS := 0.5           # 0x3f000000
const SETTLE_SECONDS := 0.05        # 0x3d4ccccd
const SETTLE_SCALE := 1.0           # 0x3f800000
const EXIT_SECONDS := 1.0           # 0x3f800000
const EXIT_SCALE := 0.01            # 0x3c23d70a
const EXIT_MOVE := Vector2(0, -20)  # 原版 MoveBy(0, 20)（0x41a00000），Cocos y 向上 → Godot y 向下取负
const INITIAL_SCALE := 0.8          # 0x3f4ccccd

# ---- 显示参数（原版字号/方框尺寸/锚点均未定，以下为设计值，可调）----
const FONT_PATH := "res://assets/legacy/fonts/NumDamage.fnt"   # 候选字体（绑定未定）
const FONT_SIZE := 32
const BOX_SIZE := Vector2(160, 48)

var _label: Label
var _tween: Tween

# 工厂：parent 为 main.gd 的 _fight_fx_root；anchor_global 为锚点画布坐标
static func spawn(parent: Control, anchor_global: Vector2, delta: int) -> LegacyFightChangeNumber:
	if delta == 0 or parent == null:
		return null
	var node := LegacyFightChangeNumber.new()
	parent.add_child(node)
	node.position = parent.get_global_transform_with_canvas().affine_inverse() * anchor_global
	node.configure(delta)
	return node

func configure(delta: int) -> void:
	# 文本：正号/负号与数字同在 Label 文本内（原版 GameManager.c:5164-5165）
	var text := ("+%d" % delta) if delta > 0 else ("-%d" % (-delta))
	# 颜色：涨黄 RGB(252,255,0)（原版 5232-5234）；跌红 RGB(255,0,0)（原版 5222-5224）
	var color := Color8(252, 255, 0) if delta > 0 else Color8(255, 0, 0)

	_label = Label.new()
	# 字体缺失/加载失败时安全降级为默认字体，不报错、不崩（headless/无 assets 场景）
	var font: Font = load(FONT_PATH)
	if font != null:
		_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", color)
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.size = BOX_SIZE
	_label.position = -BOX_SIZE * 0.5
	_label.pivot_offset = BOX_SIZE * 0.5
	add_child(_label)
	_label.scale = Vector2.ONE * INITIAL_SCALE

	# 段 1-3：弹出 → 停顿 → 定住（顺序执行）
	_tween = create_tween()
	_tween.tween_property(_label, "scale", Vector2.ONE * POP_SCALE, POP_SECONDS)
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_property(_label, "scale", Vector2.ONE * SETTLE_SCALE, SETTLE_SECONDS)
	_tween.finished.connect(_start_exit)

# 段 4：淡出 + 收缩 + 上移 三者并行（原版 Spawn）；结束后自清理（原版 CallFunc）
func _start_exit() -> void:
	if not is_instance_valid(_label):
		return
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_label, "modulate:a", 0.0, EXIT_SECONDS)
	_tween.tween_property(_label, "scale", Vector2.ONE * EXIT_SCALE, EXIT_SECONDS)
	_tween.tween_property(_label, "position", _label.position + EXIT_MOVE, EXIT_SECONDS)
	_tween.finished.connect(queue_free)

func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
