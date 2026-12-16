class_name LegacyWorldMap
extends LegacyForm
signal region_chosen ( region : Dictionary )
signal action_requested ( action : String )
signal closed
var scroll : ScrollContainer
var terrain : Control
var edge_widgets : Dictionary = { }
var markers : Dictionary = { }
var map_actors : Array [ LegacyActor ] = [ ]
var entries : Array = [ ]
var reward_exclamation : LegacyUIButton
var _reward_profile : Dictionary
func open ( content : LegacyLibrary , profile : Dictionary ) -> void :
 configure ( content , 34 )
 entries = library . read_json ( "logic/stages.json" ) . regions
 scroll = ScrollContainer . new ( )
 scroll . size = size
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . mouse_filter = Control . MOUSE_FILTER_STOP
 add_child ( scroll )
 var stage = Control . new ( )
 terrain = stage
 stage . custom_minimum_size = Vector2 ( 2560 , 720 )
 stage . mouse_filter = Control . MOUSE_FILTER_PASS
 scroll . add_child ( stage )
 var map = LegacyMap . new ( )
 var terrain_started = Time . get_ticks_usec ( )
 var textures_before = int ( library . loading_totals . textures )
 map . configure ( library , 2 )
 library . retain_world_map_art ( )
 construction_components [ "terrain" ] = { "commands" : map . commands . size ( ) , "draw_items" : map . get_child_count ( ) ,
  "texture_loads" : int ( library . loading_totals . textures ) - textures_before ,
  "build_ms" : ( Time . get_ticks_usec ( ) - terrain_started ) / 1000.0 }
 map . position . y = 0
 stage . add_child ( map )
 var world : Dictionary = library . read_json ( "scenes/2.json" )
 var main_mission : Array = library . row ( 0 , 0 ) . values [ 8 ]
 var focus_x = 640.0
 var focus_quest = -1
 for region in entries :
  var values : Array = world . actors [ int ( region . world_actor ) ] . values
  var unlocked = QuestRules . status ( profile , int ( region . quest_id ) ) != 0
  var art = LegacyActor . new ( )
  art . configure ( library , int ( values [ 6 ] ) )
  art . play ( int ( values [ 7 ] ) + ( 1 if unlocked else 0 ) )
  var bounds = Rect2 ( )
  var first = true
  for command in art . commands :
   var dimensions : Vector2 = command [ 4 ] if command . size ( ) > 4 else command [ 1 ] . size
   var box = Rect2 ( - dimensions * 0.5 , dimensions )
   var transformed : Rect2 = command [ 2 ] * box
   bounds = transformed if first else bounds . merge ( transformed )
   first = false
  var marker = Button . new ( )
  marker . mouse_filter = Control . MOUSE_FILTER_PASS
  marker . position = Vector2 ( values [ 8 ] , values [ 9 ] ) + bounds . position + map . position
  marker . size = bounds . size
  marker . focus_mode = Control . FOCUS_NONE
  marker . disabled = not unlocked
  for state in [ "normal" , "hover" , "pressed" , "disabled" , "focus" ] :
   marker . add_theme_stylebox_override ( state , StyleBoxEmpty . new ( ) )
  LegacyFeedback . connect_button ( marker )
  marker . pressed . connect ( func ( ) : region_chosen . emit ( region ) )
  stage . add_child ( marker )
  art . position = - bounds . position
  marker . add_child ( art )
  map_actors . append ( art )
  markers [ int ( region . id ) ] = marker
  if unlocked and region . stages . any ( func ( route ) : return QuestRules . active_main ( library , profile , int ( route . quest_id ) ) ) :
   var mission = LegacyActor . new ( )
   mission . name = "MainMission"
   mission . configure ( library , int ( main_mission [ 0 ] ) , true , int ( main_mission [ 1 ] ) )
   mission . position = art . position
   marker . add_child ( mission )
   map_actors . append ( mission )
  if unlocked and int ( region . kind ) == 0 and int ( region . quest_id ) > focus_quest :
   focus_quest = int ( region . quest_id )
   focus_x = float ( values [ 8 ] )
 for id in [ 1 , 4 , 6 , 10 , 11 ] : image ( id )
 image ( 7 , true )
 image ( 12 , true )
 var actions = { 5 : "coins_gift" , 8 : "shop" , 9 : "rewards" , 13 : "quests" , 14 : "system" }
 for id in actions :
  var animated = id in [ 5 , 8 ]
  var control = button ( id , func ( ) : action_requested . emit ( actions [ id ] ) , animated )
  if animated : control . animate_pressed_action = false
 var hint : Dictionary = library . read_json ( "ui/forms.json" ) . forms [ 31 ] . widgets [ 77 ] . duplicate ( )
 hint . x = nodes [ 9 ] . size . x - float ( hint . width ) * 0.5
 hint . y = - float ( hint . height ) * 0.4
 reward_exclamation = LegacyUIButton . new ( )
 reward_exclamation . configure ( library , hint , true )
 reward_exclamation . feedback = false
 reward_exclamation . mouse_filter = Control . MOUSE_FILTER_IGNORE
 nodes [ 9 ] . add_child ( reward_exclamation )
 refresh_rewards ( profile )
 button ( 15 , func ( ) : _pan ( -640 ) )
 button ( 16 , func ( ) : _pan ( 640 ) )
 for id in nodes : edge_widgets [ id ] = nodes [ id ] . position
 _set_initial_scroll . call_deferred ( focus_x )
func refresh_rewards ( profile : Dictionary ) -> void :
 if is_same ( profile , _reward_profile ) : return
 _reward_profile = profile
 var available = RewardRules . has_available ( library , profile )
 nodes [ 7 ] . visible = available
 reward_exclamation . visible = available
func _ready ( ) -> void :
 super . _ready ( )
 _layout_map ( )
 get_viewport ( ) . size_changed . connect ( _layout_map , CONNECT_DEFERRED )
func _layout_map ( ) -> void :
 var view = GameDisplay . visible_in ( self )
 var center = scroll . scroll_horizontal + scroll . size . x * 0.5
 var zoom = maxf ( view . size . y / 720.0 , view . size . x / 2560.0 )
 scroll . position = view . position
 scroll . scale = Vector2 . ONE * zoom
 scroll . size = view . size / zoom
 scroll . scroll_horizontal = roundi ( clampf ( center - scroll . size . x * 0.5 , 0.0 , _scroll_limit ( ) ) )
 var safe = get_global_transform_with_canvas ( ) . affine_inverse ( ) * GameDisplay . safe_rect ( get_viewport ( ) )
 for id in edge_widgets :
  var point : Vector2 = edge_widgets [ id ]
  point . x += safe . end . x - 1280.0 if point . x > 640.0 else safe . position . x
  nodes [ id ] . position = point
func _scroll_limit ( ) -> float :
 return maxf ( 0.0 , terrain . custom_minimum_size . x - scroll . size . x )
func _set_initial_scroll ( focus_x : float ) -> void :
 scroll . scroll_horizontal = roundi ( clampf ( focus_x - scroll . size . x * 0.5 , 0.0 , _scroll_limit ( ) ) )
func _pan ( amount : int ) -> void :
 var target = clampi ( scroll . scroll_horizontal + amount , 0 , roundi ( _scroll_limit ( ) ) )
 create_tween ( ) . tween_property ( scroll , "scroll_horizontal" , target , 0.22 )
func _process ( delta : float ) -> void :
 for actor in map_actors : actor . advance ( delta * 60.0 )
