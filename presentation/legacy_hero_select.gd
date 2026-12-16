class_name LegacyHeroSelect
extends LegacyForm
signal closed
signal create_requested ( hero : int , hero_name : String )
var selected : int = 1
var portraits : Array [ LegacySpinePortrait ] = [ ]
var cards : Array [ LegacyHeroCard ] = [ ]
var name_edit = LineEdit . new ( )
var description = Control . new ( )
var start_button : LegacyUIButton
var popup : LegacyPopup
var names : Dictionary
var _keyboard_offset : float = 0
func open ( content : LegacyLibrary ) -> void :
 configure ( content , 1 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 names = library . read_json ( "ui/hero_names.json" )
 for id in [ 1 , 3 , 2 , 4 , 6 , 19 ] : image ( id , id in [ 2 , 4 ] )
 construction_section ( "frame" )
 var portrait_block = block ( 5 )
 for hero in 4 :
  var portrait = LegacySpinePortrait . new ( )
  portrait . configure ( library , hero )
  portrait . position = Vector2 ( portrait_block . position . x , portrait_block . end . y - ( 370 if hero == 2 else 310 ) )
  portrait . z_index = int ( widgets [ 5 ] . layer )
  portrait . visible = false
  add_child ( portrait )
  portraits . append ( portrait )
 construction_section ( "portraits" )
 for id in [ 9 , 10 , 11 , 12 ] :
  var hero = id - 9
  var card = LegacyHeroCard . new ( )
  card . configure ( library , widgets [ id ] , true )
  card . feedback = false
  LegacyFeedback . connect_button ( card )
  card . pressed . connect ( func ( ) : select ( hero ) )
  add_child ( card )
  cards . append ( card )
 construction_section ( "profession_cards" )
 image ( 14 , false , 1 )
 button ( 15 , request_close )
 button ( 20 , _random_name )
 start_button = button ( 13 , _start )
 construction_section ( "buttons" )
 name_edit . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
 name_edit . add_theme_font_size_override ( "font_size" , 24 )
 name_edit . add_theme_color_override ( "font_color" , Color . WHITE )
 name_edit . add_theme_stylebox_override ( "normal" , StyleBoxEmpty . new ( ) )
 name_edit . add_theme_stylebox_override ( "focus" , StyleBoxEmpty . new ( ) )
 construction_section ( "name_theme" )
 name_edit . z_index = int ( widgets [ 21 ] . layer )
 name_edit . virtual_keyboard_enabled = true
 name_edit . virtual_keyboard_show_on_focus = true
 name_edit . virtual_keyboard_type = LineEdit . KEYBOARD_TYPE_DEFAULT
 name_edit . keep_editing_on_text_submit = false
 name_edit . text_submitted . connect ( func ( _text : String ) :
  name_edit . release_focus ( )
  DisplayServer . virtual_keyboard_hide ( )
  _start ( ) )
 add_child ( name_edit )
 name_edit . focus_entered . connect ( func ( ) : set_process ( true ) )
 name_edit . focus_exited . connect ( _reset_keyboard_pan )
 construction_section ( "name_attach" )
 description . position = block ( 17 ) . position
 description . size = block ( 17 ) . size
 description . z_index = int ( widgets [ 17 ] . layer )
 description . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( description )
 select ( 1 )
 construction_section ( "description" )
func _ready ( ) -> void :
 construction_section ( "attach_before_name" )
 name_edit . position = block ( 21 ) . position
 name_edit . size = block ( 21 ) . size
 name_edit . max_length = 7
 name_edit . alignment = HORIZONTAL_ALIGNMENT_LEFT
 construction_section ( "name_geometry" )
 _random_name ( )
 construction_section ( "name_edit" )
 super . _ready ( )
 set_process ( false )
func _process ( _delta : float ) -> void :
 var height = DisplayServer . virtual_keyboard_get_height ( ) if DisplayServer . has_feature ( DisplayServer . FEATURE_VIRTUAL_KEYBOARD ) else 0
 var offset : float = 0
 if height > 0 and name_edit . has_focus ( ) :
  var screen_transform = name_edit . get_screen_transform ( )
  var scale_y = screen_transform . get_scale ( ) . y
  var original_bottom = ( screen_transform * Vector2 ( 0 , name_edit . size . y ) ) . y + _keyboard_offset * scale_y
  offset = maxf ( 0 , ( original_bottom + 8 - DisplayServer . window_get_size ( ) . y + height ) / scale_y )
 if not is_equal_approx ( offset , _keyboard_offset ) :
  _keyboard_offset = offset
  position . y = - offset
  print ( "DSXY_NAME_KEYBOARD offset=%.3f height=%d" % [ offset , height ] )
func _reset_keyboard_pan ( ) -> void :
 _keyboard_offset = 0
 position . y = 0
 set_process ( false )
func select ( hero : int ) -> void :
 if not HeroUnlockStore . valid_hero ( hero ) : return
 if name_edit . has_focus ( ) :
  name_edit . release_focus ( )
  DisplayServer . virtual_keyboard_hide ( )
 selected = hero
 for index in 4 :
  cards [ index ] . selected = index == hero
  portraits [ index ] . visible = index == hero
  if index == hero : portraits [ index ] . pose ( portraits [ index ] . elapsed )
 nodes [ 14 ] . art . show_sequence ( int ( widgets [ 14 ] . action ) , hero )
 _set_description ( str ( library . row ( 3 , hero ) . values [ 37 ] ) )
 print ( "DSXY_HERO_SELECT hero=%d unlocked=true" % hero )
func _random_name ( ) -> void :
 if name_edit . has_focus ( ) :
  name_edit . release_focus ( )
  DisplayServer . virtual_keyboard_hide ( )
 name_edit . text = str ( names . surnames . pick_random ( ) ) + str ( names . names . pick_random ( ) )
func _set_description ( source : String ) -> void :
 for child in description . get_children ( ) : child . free ( )
 var tokens = RegEx . new ( )
 tokens . compile ( "\\[text<font-size:(\\d+);font-color:0x([0-9a-fA-F]+);>([^\\]]*)\\]" )
 var y : float = 0
 for token in tokens . search_all ( source ) :
  if selected in [ 0 , 2 ] and "通关" in token . get_string ( 3 ) and "解锁" in token . get_string ( 3 ) : continue
  var line = LegacyWikiLabel . new ( )
  line . configure ( token . get_string ( 3 ) , int ( token . get_string ( 1 ) ) , Color ( "#" + token . get_string ( 2 ) ) , description . size . x )
  line . autowrap_mode = TextServer . AUTOWRAP_ARBITRARY
  line . position . y = y
  description . add_child ( line )
  y += line . measure ( )
func _start ( ) -> void :
 if not HeroUnlockStore . valid_hero ( selected ) : return
 if name_edit . text . strip_edges ( ) . is_empty ( ) :
  show_message ( "请输入角色名字。" )
  return
 create_requested . emit ( selected , name_edit . text )
func show_message ( message : String ) -> void :
 if is_instance_valid ( popup ) : popup . queue_free ( )
 popup = LegacyPopup . new ( )
 popup . open ( message )
 popup . z_index = 500
 add_child ( popup )
func request_close ( ) -> void :
 if is_instance_valid ( popup ) : popup . queue_free ( )
 elif name_edit . has_focus ( ) : name_edit . release_focus ( ) ; DisplayServer . virtual_keyboard_hide ( )
 else : closed . emit ( )
