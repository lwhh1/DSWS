class_name ProfileRenameDialog
extends Control
signal confirmed ( value : String )
signal cancelled
var name_edit : LineEdit
var error_label : Label
var accept_button : Button
var cancel_button : Button
var form : Control
var _initial_name : String
var _slot : int
func open ( current_name : String , slot : int ) -> void :
 _initial_name = current_name
 _slot = slot
func _ready ( ) -> void :
 size = Vector2 ( 1280 , 720 )
 z_index = 200
 mouse_filter = Control . MOUSE_FILTER_STOP
 var shade = ColorRect . new ( )
 shade . color = Color ( 0.01 , 0.03 , 0.06 , 0.78 )
 shade . size = size
 shade . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( shade )
 GameDisplay . keep_covered ( shade )
 form = Control . new ( )
 form . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( form )
 ProfilePageSkin . artwork ( form , "panel" , Rect2 ( 330 , 166 , 620 , 366 ) )
 ProfilePageSkin . heading ( form , "修改名字" , Rect2 ( 410 , 191 , 460 , 58 ) , 32 )
 var caption = ProfilePageSkin . label ( form , "存档 %d · 输入 1—7 个字" % _slot , Rect2 ( 394 , 257 , 492 , 30 ) , 20 , ProfilePageSkin . MUTED )
 caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 name_edit = LineEdit . new ( )
 name_edit . name = "ProfileRenameInput"
 name_edit . theme = ProfilePageSkin . theme ( )
 name_edit . add_theme_font_size_override ( "font_size" , 26 )
 name_edit . add_theme_color_override ( "font_color" , ProfilePageSkin . INK )
 name_edit . add_theme_color_override ( "caret_color" , ProfilePageSkin . GOLD )
 var input_box = StyleBoxFlat . new ( )
 input_box . bg_color = Color ( "091827" )
 input_box . border_color = Color ( "9c8657" )
 input_box . set_border_width_all ( 2 )
 input_box . set_corner_radius_all ( 5 )
 input_box . content_margin_left = 16
 input_box . content_margin_right = 16
 name_edit . add_theme_stylebox_override ( "normal" , input_box )
 var focus_box = input_box . duplicate ( )
 focus_box . bg_color = Color . TRANSPARENT
 focus_box . border_color = ProfilePageSkin . GOLD
 name_edit . add_theme_stylebox_override ( "focus" , focus_box )
 form . add_child ( name_edit )
 name_edit . position = Vector2 ( 394 , 300 )
 name_edit . size = Vector2 ( 492 , 58 )
 name_edit . max_length = 7
 name_edit . placeholder_text = "请输入名字"
 name_edit . text = _initial_name
 name_edit . alignment = HORIZONTAL_ALIGNMENT_CENTER
 name_edit . virtual_keyboard_enabled = true
 name_edit . virtual_keyboard_show_on_focus = true
 name_edit . virtual_keyboard_type = LineEdit . KEYBOARD_TYPE_DEFAULT
 name_edit . keep_editing_on_text_submit = false
 name_edit . text_submitted . connect ( func ( _text : String ) :
  name_edit . release_focus ( )
  DisplayServer . virtual_keyboard_hide ( )
  _submit ( ) )
 name_edit . text_changed . connect ( func ( _text : String ) : error_label . text = "" )
 error_label = ProfilePageSkin . label ( form , "" , Rect2 ( 394 , 365 , 492 , 56 ) , 18 , Color ( "ffb4a1" ) )
 error_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 error_label . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 cancel_button = ProfilePageSkin . button ( form , "取消" , Rect2 ( 420 , 436 , 190 , 56 ) , func ( ) : cancelled . emit ( ) )
 accept_button = ProfilePageSkin . button ( form , "保存名字" , Rect2 ( 670 , 436 , 190 , 56 ) , _submit )
 ProfilePageSkin . skin_button ( accept_button , "保存名字" , true )
 set_process ( DisplayServer . has_feature ( DisplayServer . FEATURE_VIRTUAL_KEYBOARD ) )
 print ( "DSXY_PROFILE_RENAME_OPEN " + JSON . stringify ( { "slot" : _slot , "input" : [ 640 , 329 ] , "save" : [ 765 , 464 ] , "cancel" : [ 515 , 464 ] } ) )
static func validate_name ( value : String ) -> String :
 var clean = value . strip_edges ( )
 if clean . is_empty ( ) : return "名字不能为空。"
 if clean . length ( ) > 7 : return "名字最多 7 个字。"
 for character in value :
  var code = character . unicode_at ( 0 )
  if code < 32 or ( code >= 127 and code <= 159 ) or code in [ 8232 , 8233 ] :
   return "名字不能包含换行或控制字符。"
 return ""
func _submit ( ) -> void :
 var error = validate_name ( name_edit . text )
 if not error . is_empty ( ) :
  show_error ( error )
  return
 name_edit . release_focus ( )
 _hide_keyboard ( )
 confirmed . emit ( name_edit . text )
func show_error ( message : String ) -> void :
 error_label . text = message
func _process ( _delta : float ) -> void :
 if not is_instance_valid ( name_edit ) : return
 var keyboard = DisplayServer . virtual_keyboard_get_height ( )
 var offset : float = 0
 if keyboard > 0 and name_edit . has_focus ( ) :
  var transform = get_screen_transform ( )
  var bottom = ( transform * Vector2 ( 0 , 492 ) ) . y
  var keyboard_top = DisplayServer . window_get_size ( ) . y - keyboard
  offset = clampf ( ( bottom - keyboard_top + 12 ) / maxf ( 0.01 , transform . y . length ( ) ) , 0 , 154 )
 form . position . y = - offset
func dismiss ( ) -> void :
 if is_instance_valid ( name_edit ) : name_edit . release_focus ( )
 _hide_keyboard ( )
 hide ( )
 queue_free ( )
func _exit_tree ( ) -> void :
 _hide_keyboard ( )
func _hide_keyboard ( ) -> void :
 if DisplayServer . has_feature ( DisplayServer . FEATURE_VIRTUAL_KEYBOARD ) :
  DisplayServer . virtual_keyboard_hide ( )
