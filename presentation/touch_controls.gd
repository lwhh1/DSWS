class_name TouchControls
extends Control
const RING_MOVE_SECONDS = 0.2
var direction : Vector2 = Vector2 . ZERO
var finger : int = -1
var fixed_joystick : bool = true :
 set ( value ) :
  fixed_joystick = value
  queue_redraw ( )
var anchor : Vector2 = Vector2 ( 164 , 550 )
var home_anchor : Vector2 = Vector2 ( 164 , 550 )
var custom_anchor : bool = false
var knob : Vector2 = Vector2 . ZERO
var enabled : bool = true :
 set ( value ) :
  enabled = value
  if not enabled : reset ( )
  queue_redraw ( )
var back : Texture2D
var mid : Texture2D
var _ring_progress : float = 0.0
var _ring_tween : Tween
func _ready ( ) -> void :
 back = load ( LegacyLibrary . UI_ART_ROOT + "hud/joy_back.png" )
 mid = load ( LegacyLibrary . UI_ART_ROOT + "hud/joy_mid.png" )
 mouse_filter = Control . MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset ( Control . PRESET_FULL_RECT )
func _input ( event : InputEvent ) -> void :
 if not enabled :
  return
 if event is InputEventScreenTouch :
  var point = get_global_transform_with_canvas ( ) . affine_inverse ( ) * event . position
  var in_area = point . distance_to ( home_anchor ) <= 110 if fixed_joystick and custom_anchor else point . x >= 0 and point . x < 320 and point . y > 390 and point . y <= size . y
  if event . pressed and finger < 0 and in_area :
   finger = event . index
   if not fixed_joystick : anchor = point
   _animate_ring ( 1.0 )
   _update_stick ( point )
  elif event . index == finger and not event . pressed :
   reset ( true )
 elif event is InputEventScreenDrag and event . index == finger :
  _update_stick ( get_global_transform_with_canvas ( ) . affine_inverse ( ) * event . position )
func _update_stick ( point : Vector2 ) -> void :
 knob = ( point - anchor ) . limit_length ( 66.0 )
 direction = knob / 66.0
 queue_redraw ( )
func reset ( animate_release : bool = false ) -> void :
 finger = -1
 anchor = home_anchor
 knob = Vector2 . ZERO
 direction = Vector2 . ZERO
 if animate_release and fixed_joystick :
  _animate_ring ( 0.0 )
 else :
  if _ring_tween != null : _ring_tween . kill ( )
  _ring_tween = null
  _set_ring_progress ( 0.0 )
func _animate_ring ( target : float ) -> void :
 if _ring_tween != null : _ring_tween . kill ( )
 _ring_tween = create_tween ( )
 _ring_tween . tween_method ( _set_ring_progress , _ring_progress , target , RING_MOVE_SECONDS )
func apply_layout ( layout : Dictionary ) -> void :
 custom_anchor = layout . has ( "joystick" )
 home_anchor = ControlLayoutRules . center ( layout , "joystick" , Vector2 ( 164 , 550 ) , Vector2 ( 140 , 140 ) )
 reset ( )
func _set_ring_progress ( value : float ) -> void :
 _ring_progress = value
 queue_redraw ( )
func _draw ( ) -> void :
 if not enabled or ( not fixed_joystick and finger < 0 ) :
  return
 if back != null :
  draw_set_transform ( anchor , PI * ( 1.0 - _ring_progress ) , Vector2 . ONE * lerpf ( 0.5 , 1.0 , _ring_progress ) )
  draw_texture_rect ( back , Rect2 ( - back . get_size ( ) * 0.25 , back . get_size ( ) * 0.5 ) , false )
  draw_set_transform ( Vector2 . ZERO )
 if mid != null : draw_texture_rect ( mid , Rect2 ( anchor + knob - mid . get_size ( ) * 0.25 , mid . get_size ( ) * 0.5 ) , false )
