class_name LegacyPopup
extends Control
var body : Label
var panel : Control
func open ( message : String ) -> void :
 size = Vector2 ( 1280 , 720 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 panel = Control . new ( )
 panel . position = Vector2 ( 440 , 260 )
 panel . size = Vector2 ( 400 , 200 )
 panel . pivot_offset = panel . size * 0.5
 panel . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( panel )
 var background = NinePatchRect . new ( )
 background . texture = load ( LegacyLibrary . UI_ART_ROOT + "hud/k.png" )
 background . size = panel . size
 var margins = background . texture . get_size ( ) / 3.0
 background . patch_margin_left = int ( margins . x )
 background . patch_margin_right = int ( margins . x )
 background . patch_margin_top = int ( margins . y )
 background . patch_margin_bottom = int ( margins . y )
 background . mouse_filter = Control . MOUSE_FILTER_IGNORE
 panel . add_child ( background )
 body = Label . new ( )
 body . position = Vector2 ( 50 , 50 )
 body . size = Vector2 ( 300 , 100 )
 body . text = message
 body . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 body . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 body . vertical_alignment = VERTICAL_ALIGNMENT_TOP
 body . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
 body . add_theme_font_size_override ( "font_size" , 25 )
 body . add_theme_color_override ( "font_color" , Color . WHITE )
 body . mouse_filter = Control . MOUSE_FILTER_IGNORE
 panel . add_child ( body )
func _ready ( ) -> void :
 panel . scale = Vector2 . ZERO
 var tween = create_tween ( )
 tween . tween_property ( panel , "scale" , Vector2 . ONE * 1.05 , 0.06 )
 tween . tween_property ( panel , "scale" , Vector2 . ONE * 0.95 , 0.08 )
 tween . tween_property ( panel , "scale" , Vector2 . ONE , 0.08 )
 get_tree ( ) . create_timer ( 1.0 ) . timeout . connect ( queue_free )
