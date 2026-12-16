class_name LegacyQuests
extends LegacyForm
signal closed
signal travel_requested ( quest_id : int )
signal claim_requested ( quest_id : int )
signal daily_requested
var daily_button : Button
var profile : Dictionary
var quests : Array
var selected : Dictionary = { }
var category : int = 0
var rows : Array [ LegacyUIButton ] = [ ]
var list : Control
var reward_nodes : Array [ Node ] = [ ]
var description : Label
var travel : LegacyUIButton
var awards : Control
const CLAIM_ACTION = 42
func open ( content : LegacyLibrary , state : Dictionary ) -> void :
 configure ( content , 23 )
 profile = state
 quests = library . read_json ( "logic/quests.json" ) . missions
 ProfilePageSkin . page_heading ( self , 1 , "任务" , Rect2 ( 469 , 58 , 342 , 55 ) , 31 )
 button ( 3 , func ( ) : closed . emit ( ) )
 button ( 6 , func ( ) : _select_category ( 0 ) ) . feedback = false
 button ( 7 , func ( ) : _select_category ( 1 ) ) . feedback = false
 for index in 2 :
  var tab : LegacyUIButton = nodes [ 6 + index ]
  tab . custom_minimum_size = Vector2 ( 144 , 44 )
  tab . size = tab . custom_minimum_size
  tab . position = Vector2 ( 225 + 154 * index , 119 )
  tab . toggle_mode = true
  ProfilePageSkin . skin_button ( tab , "主线任务" if index == 0 else "支线任务" )
  ProfilePageSkin . emphasize_toggle ( tab )
 daily_button = ProfilePageSkin . button ( self , "日常任务" , Rect2 ( 533 , 119 , 144 , 44 ) , func ( ) : daily_requested . emit ( ) )
 daily_button . z_index = 30
 ProfilePageSkin . skin_button ( daily_button , "日常任务" , true )
 description = label ( 16 , "" , 24 )
 description . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 description . vertical_alignment = VERTICAL_ALIGNMENT_TOP
 description . add_theme_color_override ( "font_color" , ProfilePageSkin . INK )
 travel = button ( 30 , func ( ) :
  if selected . is_empty ( ) : return
  var id = int ( selected . id )
  if QuestRules . can_claim ( profile , id ) : claim_requested . emit ( id )
  else : travel_requested . emit ( id ) )
 var scroll = ScrollContainer . new ( )
 scroll . position = block ( 29 ) . position
 scroll . size = block ( 29 ) . size
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . z_index = 8
 add_child ( scroll )
 list = Control . new ( )
 list . mouse_filter = Control . MOUSE_FILTER_PASS
 scroll . add_child ( list )
 var award_scroll = ScrollContainer . new ( )
 award_scroll . position = block ( 34 ) . position
 award_scroll . size = block ( 34 ) . size
 award_scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 award_scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 award_scroll . z_index = 19
 add_child ( award_scroll )
 awards = Control . new ( )
 awards . mouse_filter = Control . MOUSE_FILTER_PASS
 award_scroll . add_child ( awards )
 _select_category ( 0 )
func refresh_profile ( state : Dictionary ) -> void :
 profile = state
 _select_category ( category , int ( selected . get ( "id" , -1 ) ) )
func _select_category ( id : int , keep_quest : int = -1 ) -> void :
 category = id
 nodes [ 6 ] . art . show_sequence ( int ( widgets [ 6 ] . action ) , 0 if id == 0 else 1 )
 nodes [ 7 ] . art . show_sequence ( int ( widgets [ 7 ] . action ) , 0 if id == 1 else 1 )
 nodes [ 6 ] . set_pressed_no_signal ( id == 0 )
 nodes [ 7 ] . set_pressed_no_signal ( id == 1 )
 for child in list . get_children ( ) :
  list . remove_child ( child )
  child . queue_free ( )
 rows . clear ( )
 selected = { }
 var entries = quests . filter ( func ( q ) :
  var quest_id = int ( q . id )
  var status = QuestRules . status ( profile , quest_id )
  return int ( q . type ) == category and ( ( status > 0 and status < 100 ) or QuestRules . can_claim ( profile , quest_id ) ) )
 var selection = 0
 list . custom_minimum_size = Vector2 ( block ( 29 ) . size . x , 16 + entries . size ( ) * 58 )
 for index in entries . size ( ) :
  var quest : Dictionary = entries [ index ]
  if int ( quest . id ) == keep_quest : selection = index
  var data : Dictionary = widgets [ 4 ] . duplicate ( )
  data . x = 1
  data . y = 16 + index * 58
  var row = LegacyUIButton . new ( )
  row . configure ( library , data )
  row . mouse_filter = Control . MOUSE_FILTER_PASS
  row . feedback = false
  row . art . hide ( )
  row . set_meta ( "quest_id" , int ( quest . id ) )
  LegacyFeedback . connect_button ( row )
  row . pressed . connect ( func ( ) : _select ( quest , index ) )
  list . add_child ( row )
  rows . append ( row )
  var title = Label . new ( )
  title . text = str ( quest . name )
  title . position = Vector2 ( 6 , 3 )
  title . size = Vector2 ( 193 , 33 )
  title . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
  title . add_theme_font_size_override ( "font_size" , 24 )
  title . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  title . mouse_filter = Control . MOUSE_FILTER_IGNORE
  row . add_child ( title )
  var status_label = Label . new ( )
  var status = QuestRules . status ( profile , int ( quest . id ) )
  var claimable = QuestRules . can_claim ( profile , int ( quest . id ) )
  var strings : Dictionary = library . read_json ( "ui/strings.json" )
  status_label . text = "可领取" if claimable else ( strings . GT_CANGET if status == 2 else strings . GT_UNFINISHED )
  status_label . position = block ( 10 ) . position - block ( 4 ) . position
  status_label . size = block ( 10 ) . size
  status_label . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  status_label . add_theme_font_size_override ( "font_size" , 30 )
  status_label . add_theme_color_override ( "font_color" , Color8 ( 14 , 214 , 0 ) if claimable or status == 2 else Color . RED )
  status_label . mouse_filter = Control . MOUSE_FILTER_IGNORE
  row . add_child ( status_label )
 if not entries . is_empty ( ) : _select ( entries [ selection ] , selection )
 else :
  _clear_rewards ( )
  description . text = ""
  travel . visible = false
func guide_row ( id : int ) -> LegacyUIButton :
 for row in rows :
  if int ( row . get_meta ( "quest_id" ) ) == id : return row
 return null
func _clear_rewards ( ) -> void :
 for node in reward_nodes :
  node . get_parent ( ) . remove_child ( node )
  node . queue_free ( )
 reward_nodes . clear ( )
 awards . custom_minimum_size = block ( 34 ) . size
func _select ( quest : Dictionary , index : int ) -> void :
 selected = quest
 for i in rows . size ( ) : rows [ i ] . art . visible = i == index
 description . text = str ( quest . description )
 if int ( quest . id ) == 102 or int ( quest . id ) == QuestRules . story_route_quest ( profile ) :
  description . text = QuestRules . story_route_description ( int ( quest . id ) )
 travel . visible = true
 var claimable = QuestRules . can_claim ( profile , int ( quest . id ) )
 travel . set_visual_action ( CLAIM_ACTION if claimable else int ( widgets [ 30 ] . action ) )
 _clear_rewards ( )
 var rewards = QuestRules . rewards ( library , int ( quest . id ) , int ( profile . hero ) )
 var item_index = 0
 for reward in rewards :
  if reward . kind in [ "xp" , "coins" ] :
   var xp = reward . kind == "xp"
   reward_nodes . append ( image ( 36 if xp else 35 ) )
   reward_nodes . append ( label ( 26 if xp else 28 , "经验" if xp else "铜钱" , 24 ) )
   reward_nodes . append ( label ( 25 if xp else 27 , str ( int ( reward . quantity ) ) , 24 ) )
  else :
   var step = block ( 32 ) . position - block ( 31 ) . position
   var offset = step * item_index - block ( 34 ) . position
   var frame = image ( 31 )
   frame . position += offset
   frame . reparent ( awards , false )
   reward_nodes . append ( frame )
   var icon = item_icon ( int ( reward . table ) , int ( reward . item ) , block ( 31 ) . get_center ( ) + offset , awards )
   if icon != null : reward_nodes . append ( icon )
   var quantity = label ( 37 , str ( int ( reward . quantity ) ) , 20 , HORIZONTAL_ALIGNMENT_RIGHT )
   quantity . position += offset
   quantity . reparent ( awards , false )
   reward_nodes . append ( quantity )
   item_index += 1
   awards . custom_minimum_size . x = maxf ( block ( 34 ) . size . x , frame . position . x + frame . size . x )
