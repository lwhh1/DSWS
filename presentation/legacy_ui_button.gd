class_name LegacyUIButton
extends Button
signal touch_released
signal touch_cancelled
var art = LegacyActor . new ( )
static var _empty_button_theme : Theme
var animated : bool = false :
 set ( value ) :
  animated = value
  set_process ( animated or feedback )
var feedback : bool = true :
 set ( value ) :
  feedback = value
  set_process ( animated or feedback )
var animate_pressed_action : bool = true
var multi_touch : bool = false :
 set ( value ) :
  multi_touch = value
  toggle_mode = value
  set_process_input ( value )
var touch_index : int = -1
var touch_enabled : bool = true :
 set ( value ) :
  touch_enabled = value
  if not value : reset_touch ( )
var normal_action : int = 0
var normal_sequence : int = 0
var _display_state : int = -1
static func empty_theme ( ) -> Theme :
 if _empty_button_theme == null :
  _empty_button_theme = Theme . new ( )
  var empty = StyleBoxEmpty . new ( )
  for state in [ "normal" , "hover" , "pressed" , "disabled" , "focus" ] :
   _empty_button_theme . set_stylebox ( state , "Button" , empty )
 return _empty_button_theme
func _ready ( ) -> void :
 set_process ( animated or feedback )
 set_process_input ( multi_touch )
func configure ( library : LegacyLibrary , widget : Dictionary , animate : bool = false , sequence : int = 0 ) -> void :
 position = Vector2 ( widget . x , widget . y )
 size = Vector2 ( widget . width , widget . height )
 custom_minimum_size = size
 z_index = int ( widget . layer )
 focus_mode = Control . FOCUS_NONE
 theme = empty_theme ( )
 animated = animate
 normal_action = int ( widget . action )
 normal_sequence = sequence
 if int ( widget . animation ) >= 0 and normal_action >= 0 :
  add_child ( art )
  art . configure ( library , int ( widget . animation ) , true , -1 )
  if LegacyLibrary . action_frame_count ( art . record , normal_action , false ) <= 0 : art . play ( 0 )
  art . position = size * 0.5
  _refresh_art ( 0 )
 else :
  art . free ( )
  art = null
 resized . connect ( func ( ) :
  if is_instance_valid ( art ) : art . position = size * 0.5 )
 set_process ( animated or feedback )
 set_process_input ( multi_touch )
func _process ( delta : float ) -> void :
 if not is_instance_valid ( art ) or not is_visible_in_tree ( ) : return
 var state = ( 2 if disabled else ( 1 if button_pressed else 0 ) ) if feedback else 0
 if state != _display_state : _refresh_art ( state )
 if animated : art . advance ( delta * 60.0 )
func set_visual_action ( action_id : int ) -> void :
 if normal_action == action_id : return
 normal_action = action_id
 _refresh_art ( maxi ( 0 , _display_state ) )
func _refresh_art ( state : int ) -> void :
 _display_state = state
 if animated :
  var action_id = normal_action + ( 1 if state == 1 and animate_pressed_action else 0 )
  art . play ( action_id )
 else :
  var sequence = normal_sequence if state == 0 else state
  art . show_sequence ( normal_action , sequence )
func _input ( event : InputEvent ) -> void :
 if not multi_touch : return
 if event is InputEventScreenTouch :
  if not event . pressed and event . index == touch_index :
   var released_inside = touch_enabled and not disabled and is_visible_in_tree ( ) and get_global_rect ( ) . has_point ( event . position ) and not event . canceled
   _finish_touch ( released_inside )
  elif event . pressed and touch_enabled and is_visible_in_tree ( ) and not disabled and touch_index < 0 and get_global_rect ( ) . has_point ( event . position ) :
   touch_index = event . index
   set_pressed_no_signal ( true )
   pressed . emit ( )
func reset_touch ( ) -> void :
 _finish_touch ( false )
func _finish_touch ( released : bool ) -> void :
 var was_active = touch_index >= 0
 touch_index = -1
 set_pressed_no_signal ( false )
 if was_active :
  if released : touch_released . emit ( )
  else : touch_cancelled . emit ( )
func _exit_tree ( ) -> void :
 reset_touch ( )
func _notification ( what : int ) -> void :
 if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED :
  reset_touch ( )
 elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree ( ) :
  reset_touch ( )
