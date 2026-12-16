class_name LegacyRewards
extends LegacyForm
signal closed
signal claim_requested ( row_id : int )
const TAB_BUTTONS = [ 6 , 7 , 8 ]
const TAB_BACKGROUNDS = [ 5 , 3 , 4 ]
var profile : Dictionary
var scroll : ScrollContainer
var rows : Control
var selected : LegacyUIButton
var progress_caption : Label
var category : int = -1
var preview_seed : int
var row_buttons : Dictionary = { }
var detail : LegacyItemDetail
var receipt : LegacyConfirmation
func open ( content : LegacyLibrary , state : Dictionary ) -> void :
 configure ( content , 39 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 profile = state
 preview_seed = hash ( [ int ( profile . hero ) , int ( profile . next_item_id ) ] )
 ProfilePageSkin . page_heading ( self , 1 , "奖励" , Rect2 ( 469 , 57 , 342 , 48 ) , 30 )
 selected = image ( 2 )
 for id in TAB_BACKGROUNDS : image ( id )
 for tab in TAB_BUTTONS . size ( ) : button ( TAB_BUTTONS [ tab ] , _select . bind ( tab ) )
 var progress : LegacyUIButton = nodes [ 7 ]
 progress . feedback = false
 progress_caption = progress . get_node ( "ArtCaption" )
 var viewport = block ( 9 )
 scroll = ScrollContainer . new ( )
 scroll . position = viewport . position
 scroll . size = viewport . size
 scroll . z_index = int ( widgets [ 9 ] . layer )
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . scroll_deadzone = 8
 add_child ( scroll )
 _select ( 0 )
 button ( 23 , func ( ) : closed . emit ( ) )
func _select ( tab : int ) -> void :
 if tab == category : return
 category = tab
 _close_detail ( )
 for index in TAB_BUTTONS . size ( ) :
  var button_node : LegacyUIButton = nodes [ TAB_BUTTONS [ index ] ]
  button_node . normal_sequence = 1 if index == tab else 0
  button_node . art . show_sequence ( button_node . normal_action , button_node . normal_sequence )
  button_node . get_node ( "ArtCaption" ) . modulate = Color . WHITE if index == tab else Color ( 1 , 1 , 1 , 0.6 )
 progress_caption . modulate = Color . WHITE if tab == 1 else Color ( 1 , 1 , 1 , 0.6 )
 selected . position = block ( 2 ) . position + block ( TAB_BACKGROUNDS [ tab ] ) . position - block ( 3 ) . position
 if is_instance_valid ( rows ) :
  scroll . remove_child ( rows )
  rows . queue_free ( )
 rows = Control . new ( )
 rows . mouse_filter = Control . MOUSE_FILTER_PASS
 row_buttons . clear ( )
 var row_index = 0
 var pitch = block ( 12 ) . position . y - block ( 11 ) . position . y
 var top = block ( 12 ) . position . y + pitch - block ( 9 ) . end . y
 for row in library . tables [ RewardRules . TABLE ] . rows :
  if int ( row . values [ 1 ] ) != tab : continue
  var offset = Vector2 ( - scroll . position . x , top + row_index * pitch - block ( 10 ) . position . y )
  _add_row ( row , offset )
  row_index += 1
 rows . custom_minimum_size = Vector2 ( scroll . size . x , row_index * pitch )
 scroll . add_child ( rows )
 scroll . set_deferred ( "scroll_vertical" , 0 )
 refresh ( profile )
func _add_row ( row : Dictionary , offset : Vector2 ) -> void :
 var row_id = int ( row . id )
 var background = image ( 10 )
 background . position += offset
 background . reparent ( rows , false )
 var title = label ( 17 , RewardRules . title ( row . values , row_id ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
 title . name = "RewardTitle%d" % row_id
 title . position += offset
 title . reparent ( rows , false )
 var available = button ( 18 , func ( ) : claim_requested . emit ( row_id ) )
 available . name = "RewardClaim%d" % row_id
 available . mouse_filter = Control . MOUSE_FILTER_PASS
 row_buttons [ row_id ] = [ image ( 19 ) , available , image ( 20 ) ]
 for state_button in row_buttons [ row_id ] :
  state_button . position += offset
  state_button . reparent ( rows , false )
 var stride = block ( 14 ) . position - block ( 13 ) . position
 var rewards = RewardRules . rewards ( library , row_id , int ( profile . hero ) )
 for index in rewards . size ( ) : _add_item ( rewards [ index ] , offset + stride * index , row_id )
func _add_item ( reward : Dictionary , offset : Vector2 , row_id : int ) -> void :
 var table = int ( reward . table )
 var item = int ( reward . item )
 var cell = image ( 13 , false , item_quality ( table , item ) )
 cell . mouse_filter = Control . MOUSE_FILTER_PASS
 LegacyFeedback . connect_button ( cell )
 cell . pressed . connect ( _show_detail . bind ( reward , row_id ) )
 cell . position += offset
 cell . reparent ( rows , false )
 item_icon ( table , item , cell . size * 0.5 , cell )
 if int ( reward . quantity ) > 1 :
  var amount = label ( 25 , str ( int ( reward . quantity ) ) , 20 , HORIZONTAL_ALIGNMENT_RIGHT )
  amount . position -= block ( 13 ) . position
  amount . reparent ( cell , false )
func refresh ( state : Dictionary ) -> void :
 profile = state
 for row_id in row_buttons :
  var status = RewardRules . status ( library . row ( RewardRules . TABLE , row_id ) . values , row_id , profile )
  for index in row_buttons [ row_id ] . size ( ) : row_buttons [ row_id ] [ index ] . visible = index == status
func present_success ( ) -> void :
 _close_detail ( )
 receipt = LegacyConfirmation . new ( )
 receipt . open_success ( library , "GT_RECEIVESUCCESS" )
 add_child ( receipt )
func claim_seed ( row_id : int ) -> int :
 return hash ( [ preview_seed , row_id ] )
func request_back ( ) -> void :
 if is_instance_valid ( receipt ) : receipt . queue_free ( )
 elif is_instance_valid ( detail ) : _close_detail ( )
 else : closed . emit ( )
func _show_detail ( reward : Dictionary , row_id : int ) -> void :
 _close_detail ( )
 var entry = reward . duplicate ( )
 if int ( entry . table ) == 2 :
  var random = RandomNumberGenerator . new ( )
  random . seed = claim_seed ( row_id )
  entry . instance = EquipmentRules . create ( library , int ( entry . item ) , int ( profile . next_item_id ) , random )
 detail = LegacyItemDetail . new ( )
 detail . open ( library , entry , profile , null , true )
 detail . place_at_original_center ( )
 detail . closed . connect ( _close_detail )
 add_child ( detail )
func _close_detail ( ) -> void :
 if not is_instance_valid ( detail ) : return
 detail . hide ( )
 detail . queue_free ( )
 detail = null
