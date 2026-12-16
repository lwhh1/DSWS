class_name CombatProtectionBar
extends Control
var target : CombatFighter
var _last = Vector3i ( -1 , -1 , -1 )
func _ready ( ) -> void :
 mouse_filter = Control . MOUSE_FILTER_IGNORE
func _process ( _delta : float ) -> void :
 visible = is_instance_valid ( target ) and not target . dead
 if not visible : return
 var value = Vector3i ( target . protection_hits , target . phase_ticks , target . protection_limit ( ) )
 if value != _last :
  _last = value
  queue_redraw ( )
func _draw ( ) -> void :
 if not is_instance_valid ( target ) : return
 draw_style_box ( _background ( ) , Rect2 ( Vector2 . ZERO , size ) )
 var fraction = float ( target . phase_ticks ) / CombatFighter . PROTECTION_TICKS if target . phase_ticks > 0 else float ( target . protection_hits ) / target . protection_limit ( )
 draw_rect ( Rect2 ( Vector2 . ONE , Vector2 ( maxf ( 0 , ( size . x - 2 ) * fraction ) , size . y - 2 ) ) , Color . WHITE )
func _background ( ) -> StyleBoxFlat :
 var style = StyleBoxFlat . new ( )
 style . bg_color = Color ( 0.04 , 0.07 , 0.12 , 0.85 )
 style . border_color = Color ( 0.8 , 0.86 , 0.94 , 0.8 )
 style . set_border_width_all ( 1 )
 return style
