class_name TouchActionButton
extends Button
var touch_index : int = -1
func _ready ( ) -> void :
 mouse_filter = Control . MOUSE_FILTER_IGNORE
 focus_mode = Control . FOCUS_NONE
func _input ( event : InputEvent ) -> void :
 if not is_visible_in_tree ( ) or disabled :
  return
 if event is InputEventScreenTouch :
  if event . pressed and touch_index < 0 and get_global_rect ( ) . has_point ( event . position ) :
   touch_index = event . index
   set_pressed_no_signal ( true )
   pressed . emit ( )
  elif not event . pressed and event . index == touch_index :
   reset_touch ( )
func reset_touch ( ) -> void :
 touch_index = -1
 set_pressed_no_signal ( false )
func _notification ( what : int ) -> void :
 if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED :
  reset_touch ( )
