class_name LegacyOptions
extends LegacyForm
signal closed
signal help_requested
signal exit_requested
signal saves_requested
signal setting_changed ( key : String , enabled : bool )
signal layout_requested
const KEYS = ProfileCatalog . FRONTEND_KEYS
var settings : Dictionary
var marks : Dictionary = { }
var toggles : Dictionary = { }
var help : LegacyHelp
func open ( content : LegacyLibrary , state : Dictionary , trial : bool = false , show_save_entry : bool = true ) -> void :
 configure ( content , 38 )
 widgets = widgets . duplicate ( true )
 widgets [ 1 ] . height = 542
 for spec in [ [ 12 , 402 ] , [ 11 , 655 ] ] :
  widgets [ spec [ 0 ] ] . merge ( { "x" : spec [ 1 ] , "y" : 518 , "width" : 220 , "height" : 52 } , true )
 settings = state . settings . duplicate ( )
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 add_original_backdrop ( )
 nodes [ 2 ] = ProfilePageSkin . page_heading ( self , 1 , strings . GT_GAME_OPTION , Rect2 ( 447 , 149 , 386 , 56 ) , 33 )
 var captions = [ strings . GT_SOUND_OPT , strings . GT_MUSIC_OPT , strings . GT_JOYSTICK_OPT , strings . GT_VIBRATE_OPT , "自动拾取" ]
 for index in KEYS . size ( ) :
  var key : String = KEYS [ index ]
  var area = Rect2 ( Vector2 ( 390 , 216 + 56 * index ) , Vector2 ( 493 , 50 ) )
  ProfilePageSkin . inset ( self , area , 2 )
  var caption = ProfilePageSkin . label ( self , captions [ index ] , Rect2 ( Vector2 ( 423 , area . position . y + 7 ) , Vector2 ( 340 , 38 ) ) , 25 )
  caption . z_index = 3
  var toggle = button ( 3 , func ( ) : setting_changed . emit ( key , not bool ( settings . get ( key , key not in [ "vibration" , "auto_pickup" ] ) ) ) )
  var shift = Vector2 ( 815 , area . position . y + 8 ) - toggle . position
  toggle . position += shift
  toggle . feedback = false
  toggles [ key ] = toggle
  var mark = image ( 13 )
  mark . scale = Vector2 . ONE * 0.62
  mark . position = toggle . position + ( toggle . size - mark . size * mark . scale ) * 0.5
  mark . visible = bool ( settings . get ( key , key not in [ "vibration" , "auto_pickup" ] ) )
  marks [ key ] = mark
 ProfilePageSkin . skin_button ( button ( 11 , func ( ) : exit_requested . emit ( ) ) , "退出游戏" )
 ProfilePageSkin . skin_button ( button ( 12 , func ( ) : help_requested . emit ( ) ) , "操作说明" )
 button ( 14 , func ( ) : closed . emit ( ) )
 var layout_button = LegacyUIButton . new ( )
 layout_button . configure ( content , library . read_json ( "ui/forms.json" ) . forms [ 61 ] . widgets [ 8 ] )
 layout_button . custom_minimum_size = Vector2 ( 220 , 52 )
 layout_button . size = layout_button . custom_minimum_size
 layout_button . position = Vector2 ( 402 if show_save_entry else 530 , 587 )
 add_child ( layout_button )
 ProfilePageSkin . skin_button ( layout_button , "自定义按键" )
 layout_button . pressed . connect ( func ( ) : layout_requested . emit ( ) )
 if not show_save_entry : return
 var transfer = LegacyUIButton . new ( )
 transfer . configure ( content , library . read_json ( "ui/forms.json" ) . forms [ 61 ] . widgets [ 8 ] )
 transfer . custom_minimum_size = Vector2 ( 220 , 52 )
 transfer . size = transfer . custom_minimum_size
 transfer . position = Vector2 ( 655 , 587 )
 LegacyFeedback . connect_button ( transfer )
 transfer . pressed . connect ( func ( ) : saves_requested . emit ( ) )
 add_child ( transfer )
 ProfilePageSkin . skin_button ( transfer , "结束试玩" if trial else "存档管理" )
func open_help ( ) -> void :
 if is_instance_valid ( help ) : return
 help = LegacyHelp . new ( )
 help . open ( library )
 help . mouse_filter = Control . MOUSE_FILTER_STOP
 help . z_index = 50
 help . closed . connect ( close_help )
 add_child ( help )
func close_help ( ) -> bool :
 if not is_instance_valid ( help ) : return false
 help . hide ( )
 help . queue_free ( )
 help = null
 return true
func accept_setting ( key : String , enabled : bool ) -> void :
 settings [ key ] = enabled
 marks [ key ] . visible = enabled
