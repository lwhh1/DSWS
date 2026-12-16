class_name LegacyStagePicker
extends LegacyForm
const HeroPowerDisplay = preload ( "res://presentation/legacy_hero_power.gd" )
signal stage_chosen ( stage : Dictionary )
signal closed
signal stage_info_changed ( opened : bool )
signal stage_previewed ( stage : Dictionary )
signal settings_changed ( options : Dictionary )
var profile : Dictionary
var stages : Array
var selected : int = -1
var cards : Array [ LegacyUIButton ] = [ ]
var mission_markers : Array [ LegacyActor ] = [ ]
var enter_button : LegacyUIButton
var drop_scroll = ScrollContainer . new ( )
var drops = Control . new ( )
var stage_info : LegacyStageInfo
func open ( library_value : LegacyLibrary , state : Dictionary , entries : Array ) -> void :
 configure ( library_value , 15 )
 profile = state
 stages = entries
 ProfilePageSkin . page_heading ( self , 1 , "选择关卡" , Rect2 ( 469 , 56 , 342 , 55 ) , 31 )
 button ( 2 , func ( ) : closed . emit ( ) )
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 var power_caption = label ( 5 , strings . GT_CURRENT_POWER , 20 , HORIZONTAL_ALIGNMENT_CENTER )
 var power_value = label ( 8 , str ( HeroPowerDisplay . value ( library , profile ) ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
 for power_text in [ power_caption , power_value ] :
  power_text . position . y += 2
  power_text . add_theme_color_override ( "font_color" , Color . hex ( 3837031679 ) )
 image ( 15 )
 enter_button = button ( 16 , _enter )
 ProfilePageSkin . skin_button ( enter_button , "查看关卡" , true )
 enter_button . disabled = true
 var drop_rect = block ( 25 )
 drop_scroll . position = drop_rect . position
 drop_scroll . size = drop_rect . size
 drop_scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 drop_scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 drop_scroll . scroll_deadzone = 8
 drop_scroll . z_index = int ( widgets [ 25 ] . layer )
 add_child ( drop_scroll )
 drops . mouse_filter = Control . MOUSE_FILTER_PASS
 drop_scroll . add_child ( drops )
 var scroll = ScrollContainer . new ( )
 var viewport_rect = block ( 23 )
 scroll . position = viewport_rect . position
 scroll . size = viewport_rect . size
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . z_index = 9
 add_child ( scroll )
 var grid = Control . new ( )
 grid . mouse_filter = Control . MOUSE_FILTER_PASS
 grid . custom_minimum_size = Vector2 ( viewport_rect . size . x , 13 + ceilf ( stages . size ( ) / 3.0 ) * 135 )
 scroll . add_child ( grid )
 var main_mission : Array = library . row ( 0 , 0 ) . values [ 8 ]
 for index in stages . size ( ) :
  var stage : Dictionary = stages [ index ]
  var slot : Dictionary = widgets [ 9 ] . duplicate ( )
  slot . x = 21 + ( index % 3 ) * 248
  slot . y = 14 + ( index / 3 ) * 135
  var card = LegacyUIButton . new ( )
  card . configure ( library , slot )
  card . mouse_filter = Control . MOUSE_FILTER_PASS
  card . feedback = false
  LegacyFeedback . connect_button ( card )
  card . pressed . connect ( func ( ) : _select ( index ) )
  grid . add_child ( card )
  cards . append ( card )
  var row = library . row ( 19 , int ( stage . id ) )
  var illustration = LegacyActor . new ( )
  illustration . configure ( library , int ( row . values [ 4 ] [ 0 ] ) , true )
  var is_open = QuestRules . stage_open ( profile , stage )
  illustration . show_sequence ( int ( row . values [ 4 ] [ 1 ] ) , 0 if is_open else 1 )
  illustration . position = card . size * 0.5
  card . add_child ( illustration )
  if int ( row . values [ 7 ] ) == 1 :
   var badge_box : Dictionary = widgets [ 30 ] . duplicate ( )
   badge_box . x = 0
   badge_box . y = card . size . y - 70.0 - float ( badge_box . height )
   var challenge = LegacyUIButton . new ( )
   challenge . name = "ChallengeMarker"
   challenge . configure ( library , badge_box , true )
   challenge . feedback = false
   challenge . mouse_filter = Control . MOUSE_FILTER_IGNORE
   card . add_child ( challenge )
  var caption = Label . new ( )
  caption . position = Vector2 ( 65 , card . size . y - 10 - 28 )
  caption . size = Vector2 ( 136 , 28 )
  caption . text = str ( stage . name )
  caption . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
  caption . add_theme_font_size_override ( "font_size" , 20 )
  caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  caption . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  caption . mouse_filter = Control . MOUSE_FILTER_IGNORE
  card . add_child ( caption )
  if not is_open :
   caption . modulate = Color . html ( "555555" )
  elif selected < 0 :
   selected = index
  if int ( stage . quest_id ) == QuestRules . story_route_quest ( profile ) : selected = index
  if is_open and QuestRules . active_main ( library , profile , int ( stage . quest_id ) ) :
   var mission = LegacyActor . new ( )
   mission . name = "MainMission"
   mission . configure ( library , int ( main_mission [ 0 ] ) , true , int ( main_mission [ 1 ] ) )
   mission . position = card . size * 0.5 + Vector2 ( 0 , 30 )
   card . add_child ( mission )
   mission_markers . append ( mission )
 set_process ( not mission_markers . is_empty ( ) )
 if selected >= 0 : _select ( selected )
 if selected >= 0 and int ( stages [ selected ] . quest_id ) == QuestRules . story_route_quest ( profile ) :
  scroll . set_deferred ( "scroll_vertical" , int ( cards [ selected ] . position . y ) )
func _process ( delta : float ) -> void :
 for mission in mission_markers : mission . advance ( delta * 60.0 )
func _select ( index : int ) -> void :
 selected = index
 for i in cards . size ( ) : cards [ i ] . art . show_sequence ( 2 , 1 if i == selected else 0 )
 enter_button . disabled = not QuestRules . stage_open ( profile , stages [ index ] )
 for child in drops . get_children ( ) :
  drops . remove_child ( child )
  child . queue_free ( )
 var row = library . row ( 19 , int ( stages [ index ] . id ) )
 var data : Dictionary = widgets [ 18 ] . duplicate ( )
 var viewport_rect = block ( 25 )
 var stride = block ( 19 ) . position . x - block ( 18 ) . position . x
 data . x -= viewport_rect . position . x
 data . y -= viewport_rect . position . y + 4
 for link in row . links :
  if int ( link [ 0 ] ) != 2 : continue
  var item = int ( link [ 1 ] )
  var frame = LegacyUIButton . new ( )
  frame . name = "Drop%d" % item
  frame . configure ( library , data , false , item_quality ( 2 , item ) )
  frame . mouse_filter = Control . MOUSE_FILTER_IGNORE
  frame . feedback = false
  drops . add_child ( frame )
  item_icon ( 2 , item , frame . size * 0.5 , frame )
  data . x += stride
 drops . custom_minimum_size = Vector2 ( maxf ( viewport_rect . size . x , data . x ) , viewport_rect . size . y )
 drop_scroll . scroll_horizontal = 0
func _enter ( ) -> void :
 if selected < 0 or is_instance_valid ( stage_info ) or not QuestRules . stage_open ( profile , stages [ selected ] ) : return
 var stage : Dictionary = stages [ selected ]
 stage_info = LegacyStageInfo . new ( )
 stage_info . open ( library , stage , int ( profile . hero ) , StageRules . shared_options ( profile ) )
 add_child ( stage_info )
 stage_info . settings_changed . connect ( func ( options ) : settings_changed . emit ( options ) )
 stage_info . cancelled . connect ( close_stage_info )
 stage_info . confirmed . connect ( func ( chosen ) :
  close_stage_info ( )
  stage_chosen . emit ( chosen ) )
 stage_info_changed . emit ( true )
 stage_previewed . emit ( stage )
func close_stage_info ( ) -> bool :
 if not is_instance_valid ( stage_info ) : return false
 stage_info . hide ( )
 stage_info . queue_free ( )
 stage_info = null
 stage_info_changed . emit ( false )
 return true
