class_name LegacyControlLayout
extends Control
signal saved ( layout : Dictionary )
signal cancelled
var preview : LegacyHUD
var stick : TouchControls
var layout : Dictionary
var handles : Dictionary = { }
var _drag : String = ""
var _finger : int = -1
var _offset : Vector2
var _previous : Dictionary
var _hint : Label
func open ( content : LegacyLibrary , profile : Dictionary ) -> void :
 size = Vector2 ( 1280 , 720 )
 z_index = 100
 mouse_filter = Control . MOUSE_FILTER_STOP
 var shade = ColorRect . new ( )
 shade . color = Color ( "172330" )
 shade . size = size
 add_child ( shade )
 layout = profile . settings . get ( "control_layout" , { } ) . duplicate ( true )
 preview = LegacyHUD . new ( )
 preview . configure ( content )
 preview . combat_enabled = false
 add_child ( preview )
 preview . rebuild ( false , profile )
 preview . soul_button = preview . form . image ( 34 )
 preview . apply_control_layout ( layout )
 for child in preview . get_children ( ) : child . hide ( )
 for button in preview . layout_buttons ( ) . values ( ) :
  button . reparent ( preview , false )
  button . show ( )
 stick = TouchControls . new ( )
 add_child ( stick )
 stick . set_process_input ( false )
 stick . apply_layout ( layout )
 for key in ControlLayoutRules . NAMES :
  var extent = Vector2 ( 140 , 140 ) if key == "joystick" else preview . layout_buttons ( ) [ key ] . size
  var handle = Panel . new ( )
  handle . z_index = 50
  handle . size = extent
  handle . mouse_filter = Control . MOUSE_FILTER_IGNORE
  var style = StyleBoxFlat . new ( )
  style . bg_color = Color ( 0.1 , 0.65 , 0.7 , 0.13 )
  style . border_color = Color ( "65d9db" )
  style . set_border_width_all ( 2 )
  style . set_corner_radius_all ( 12 )
  handle . add_theme_stylebox_override ( "panel" , style )
  add_child ( handle )
  var caption = ProfilePageSkin . label ( handle , ControlLayoutRules . NAMES [ key ] , Rect2 ( 0 , extent . y - 25 , extent . x , 24 ) , 18 , Color . WHITE )
  caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  handles [ key ] = handle
 ProfilePageSkin . heading ( self , "自定义按键" , Rect2 ( 465 , 22 , 350 , 40 ) , 30 )
 _hint = ProfilePageSkin . label ( self , "拖动按键调整位置；技能两栏共用位置。" , Rect2 ( 315 , 66 , 650 , 26 ) , 18 , Color ( "f8d58a" ) )
 _hint . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 _action ( content , "取消" , Vector2 ( 30 , 34 ) , func ( ) : cancelled . emit ( ) )
 _action ( content , "恢复默认" , Vector2 ( 830 , 92 ) , reset_layout )
 _action ( content , "保存布局" , Vector2 ( 1060 , 34 ) , func ( ) : saved . emit ( layout . duplicate ( true ) ) )
 _refresh ( )
func _action ( content : LegacyLibrary , title : String , point : Vector2 , callback : Callable ) -> void :
 var button = LegacyUIButton . new ( )
 button . configure ( content , content . read_json ( "ui/forms.json" ) . forms [ 61 ] . widgets [ 8 ] )
 button . position = point
 button . pressed . connect ( callback )
 add_child ( button )
 ProfilePageSkin . skin_button ( button , title , true )
func reset_layout ( ) -> void :
 layout . clear ( )
 _refresh ( )
 _hint . text = "已恢复默认位置，点击保存后生效。"
func _refresh ( ) -> void :
 preview . apply_control_layout ( layout )
 stick . apply_layout ( layout )
 var buttons = preview . layout_buttons ( )
 for key in handles :
  var center = stick . anchor if key == "joystick" else buttons [ key ] . position + buttons [ key ] . size * 0.5
  handles [ key ] . position = center - handles [ key ] . size * 0.5
func move_button ( key : String , point : Vector2 ) -> void :
 var extent : Vector2 = handles [ key ] . size
 var center = point . clamp ( Vector2 ( extent . x * 0.5 , maxf ( 180 , extent . y * 0.5 ) ) , Vector2 ( 1280 , 720 ) - extent * 0.5 )
 layout [ key ] = [ center . x , center . y ]
 _refresh ( )
func _input ( event : InputEvent ) -> void :
 if event is InputEventScreenTouch :
  var point = get_global_transform_with_canvas ( ) . affine_inverse ( ) * event . position
  if event . pressed and _finger < 0 :
   for key in handles :
    if not handles [ key ] . get_rect ( ) . has_point ( point ) : continue
    _drag = key
    _finger = event . index
    _offset = handles [ key ] . get_rect ( ) . get_center ( ) - point
    _previous = layout . duplicate ( true )
    get_viewport ( ) . set_input_as_handled ( )
    break
  elif not event . pressed and event . index == _finger :
   if not event . canceled : move_button ( _drag , point + _offset )
   var overlap = false
   for key in handles :
    if key != _drag and handles [ key ] . get_rect ( ) . grow ( -10 ) . intersects ( handles [ _drag ] . get_rect ( ) . grow ( -10 ) ) : overlap = true
   if overlap or event . canceled :
    layout = _previous
    _refresh ( )
   _hint . text = "按键重叠，请换个位置。" if overlap else "布局已调整，点击保存后生效。"
   _finger = -1
   _drag = ""
   get_viewport ( ) . set_input_as_handled ( )
 elif event is InputEventScreenDrag and event . index == _finger :
  move_button ( _drag , get_global_transform_with_canvas ( ) . affine_inverse ( ) * event . position + _offset )
  get_viewport ( ) . set_input_as_handled ( )
