class_name LegacyTutorial
extends Control
signal step_finished ( index : int )
signal step_shown ( guide : int , step : int )
signal touches_cancelled
var guide_id : int
var steps : Array
var index : int = -1
var target : Rect2
var remaining_frames : int = 0
var _credit : float = 0.0
var _frame : int = 0
var _last_touch_frame : int = -6
var _pending : bool = false
var _touches : Dictionary = { }
var _bubble = Control . new ( )
var _bubble_art = NinePatchRect . new ( )
var _label : LegacyWikiLabel
var _marker = LegacyActor . new ( )
var _motion : Tween
var _started_usec : int
var _menu : bool = false
var _button : BaseButton
var _use_control_rect : bool = false
func open ( library : LegacyLibrary , id : int , start : int , menu : bool = false ) -> void :
 guide_id = id
 steps = library . read_json ( "teach/steps.json" ) [ str ( id ) ] . duplicate ( true )
 if menu and id == 3 :
  steps [ 3 ] . text = "点击“幸运符”，切换至幸运符包裹"
  steps [ 7 ] . rect = [ 92 , 480 , 192 , 40 ]
 elif menu and id == 5 :
  steps [ 8 ] . rect = [ 340 , 222 , 530 , 250 ]
 _menu = menu
 _started_usec = Time . get_ticks_usec ( )
 size = Vector2 ( 1280 , 720 )
 mouse_filter = Control . MOUSE_FILTER_IGNORE
 z_index = 550 if menu else 110
 if menu and id == 14 : z_index = 750
 _bubble_art . texture = load ( LegacyLibrary . UI_ART_ROOT + "hud/k.png" )
 var margin = int ( _bubble_art . texture . get_width ( ) / 3.0 )
 for side in [ SIDE_LEFT , SIDE_TOP , SIDE_RIGHT , SIDE_BOTTOM ] : _bubble_art . set_patch_margin ( side , margin )
 _bubble_art . mouse_filter = Control . MOUSE_FILTER_IGNORE
 _bubble . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( _bubble )
 _bubble . add_child ( _bubble_art )
 var cursor : Array = library . row ( 0 , 0 ) . values [ 38 ]
 _marker . configure ( library , int ( cursor [ 0 ] ) )
 _marker . play ( int ( cursor [ 1 ] ) )
 _marker . position = Vector2 ( 640 , 360 )
 _marker . z_index = 1
 add_child ( _marker )
 var particles = LegacyRefineParticle . new ( )
 particles . configure ( library , "goodBlueEffect" )
 particles . z_index = -1
 particles . show_behind_parent = true
 _marker . add_child ( particles )
 index = start
func _ready ( ) -> void :
 get_viewport ( ) . size_changed . connect ( _move_target_after_resize )
 if not _menu : show_step ( index )
func _target_rect ( ) -> Rect2 :
 var rect : Array = steps [ index ] . rect
 var guide_rect = get_global_transform_with_canvas ( ) * Rect2 ( rect [ 0 ] , rect [ 1 ] , rect [ 2 ] , rect [ 3 ] )
 if not is_instance_valid ( _button ) : return guide_rect
 var hit = _button . get_global_transform_with_canvas ( ) * Rect2 ( Vector2 . ZERO , _button . size )
 return hit if _use_control_rect or not guide_rect . intersects ( hit ) else guide_rect . intersection ( hit )
func _move_target_after_resize ( ) -> void :
 if _label == null : return
 target = _target_rect ( )
 if _motion != null : _motion . kill ( )
 _marker . position = get_global_transform_with_canvas ( ) . affine_inverse ( ) * target . get_center ( )
func show_step ( step : int , button : BaseButton = null , use_control_rect : bool = false ) -> void :
 var started = _started_usec if _started_usec > 0 else Time . get_ticks_usec ( )
 _started_usec = 0
 index = step
 if not _touches . is_empty ( ) :
  _touches . clear ( )
  touches_cancelled . emit ( )
 _pending = false
 _credit = 0.0
 var data : Dictionary = steps [ index ]
 var rect : Array = data . rect
 if is_instance_valid ( _button ) and _button . pressed . is_connected ( _finish_step ) :
  _button . pressed . disconnect ( _finish_step )
 _button = button
 _use_control_rect = use_control_rect
 target = _target_rect ( )
 if button != null :
  button . pressed . connect ( _finish_step )
 var local_target = get_global_transform_with_canvas ( ) . affine_inverse ( ) * target
 remaining_frames = int ( data . wait )
 if is_instance_valid ( _label ) : _label . free ( )
 _label = LegacyWikiLabel . new ( )
 var text_width = float ( data . width )
 var font_size = int ( data . font_size )
 _label . configure ( str ( data . text ) , font_size , Color . html ( str ( data . color ) ) , text_width )
 var natural_width = ceilf ( _label . get_theme_font ( "font" ) . get_string_size ( _label . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size ) . x )
 text_width = natural_width if natural_width <= text_width else text_width - 10.0
 _label . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 _label . size . x = text_width
 _label . position = Vector2 ( 13 , 15 )
 _bubble . add_child ( _label )
 _bubble . size = Vector2 ( text_width + 26.0 , _label . measure ( ) + 30.0 )
 _bubble_art . size = _bubble . size . max ( _bubble_art . get_minimum_size ( ) )
 _bubble_art . scale = _bubble . size / _bubble_art . size
 _bubble . position = Vector2 ( data . pos [ 0 ] , data . pos [ 1 ] ) - _bubble . size * 0.5
 if _menu and guide_id == 14 and _bubble . get_rect ( ) . intersects ( local_target ) :
  var below = local_target . end . y + 12.0
  if below + _bubble . size . y <= size . y - 8.0 :
   _bubble . position . y = below
  else :
   _bubble . position . y = maxf ( 8.0 , local_target . position . y - _bubble . size . y - 12.0 )
 if _motion != null : _motion . kill ( )
 _motion = create_tween ( )
 _motion . tween_property ( _marker , "position" , local_target . get_center ( ) , 1.0 ) . set_trans ( Tween . TRANS_SINE ) . set_ease ( Tween . EASE_OUT )
 var layout = { "guide" : guide_id , "step" : index , "frames" : remaining_frames , "rect" : rect ,
  "target" : [ target . position . x , target . position . y , target . size . x , target . size . y ] , "text" : str ( data . text ) ,
  "bubble" : [ _bubble . position . x , _bubble . position . y , _bubble . size . x , _bubble . size . y ] }
 PresentationTiming . observe ( _label , "LegacyTutorial" , started , -1 , layout )
 step_shown . emit ( guide_id , index )
func retry_step ( ) -> void :
 _pending = false
 if int ( steps [ index ] . wait ) > 0 : remaining_frames = 30
func is_step_pending ( ) -> bool :
 return _pending
func _process ( delta : float ) -> void :
 _marker . advance ( delta * 60.0 )
 _credit += delta * 60.0
 var frames = int ( _credit )
 _credit -= frames
 _frame += frames
 if remaining_frames > 0 and frames > 0 :
  remaining_frames = maxi ( 0 , remaining_frames - frames )
  if remaining_frames == 0 : _finish_step ( )
func _input ( event : InputEvent ) -> void :
 if _menu and ( _pending or not is_instance_valid ( _button ) ) :
  get_viewport ( ) . set_input_as_handled ( )
  return
 if event is InputEventScreenTouch :
  var inside = target . has_point ( event . position )
  if event . pressed :
   if inside : _touches [ event . index ] = true
   else : get_viewport ( ) . set_input_as_handled ( )
  elif _touches . erase ( event . index ) :
   if not inside :
    _touches . clear ( )
    get_viewport ( ) . set_input_as_handled ( )
    touches_cancelled . emit ( )
   elif not _menu and not event . canceled and int ( steps [ index ] . wait ) == 0 and _frame - _last_touch_frame > 5 :
    _last_touch_frame = _frame
    _finish_step ( )
  else : get_viewport ( ) . set_input_as_handled ( )
 elif event is InputEventScreenDrag and ( _menu or not _touches . has ( event . index ) ) :
  get_viewport ( ) . set_input_as_handled ( )
 elif event is InputEventMouseButton and not target . has_point ( event . position ) :
  if not _menu or event . pressed or not is_instance_valid ( _button ) or not _button . button_pressed :
   get_viewport ( ) . set_input_as_handled ( )
func _notification ( what : int ) -> void :
 if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT :
  _touches . clear ( )
func _finish_step ( ) -> void :
 if _pending : return
 _pending = true
 step_finished . emit . call_deferred ( index )
