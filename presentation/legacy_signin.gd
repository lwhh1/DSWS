class_name LegacySignin
extends LegacyForm
signal closed
signal claim_requested ( index : int )
var profile : Dictionary
var preview_seed : int
var claims : Array [ LegacyUIButton ] = [ ]
var claimed_marks : Array [ LegacyUIButton ] = [ ]
var scroll : ScrollContainer
var result : LegacyResolveResult
var detail : LegacyItemDetail
func open ( content : LegacyLibrary , state : Dictionary ) -> void :
 configure ( content , 81 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 profile = state
 preview_seed = hash ( [ int ( profile . hero ) , int ( profile . next_item_id ) ] )
 ProfilePageSkin . page_heading ( self , 1 , "每日签到" , Rect2 ( 469 , 58 , 342 , 53 ) , 30 )
 var viewport = block ( 14 )
 var pitch = block ( 3 ) . position . y - block ( 2 ) . position . y
 scroll = ScrollContainer . new ( )
 scroll . position = viewport . position
 scroll . size = viewport . size
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . scroll_deadzone = 8
 scroll . z_index = int ( widgets [ 14 ] . layer )
 add_child ( scroll )
 var items = Control . new ( )
 items . mouse_filter = Control . MOUSE_FILTER_PASS
 var row_count : int = library . tables [ SigninRules . TABLE ] . rows . size ( )
 items . custom_minimum_size = Vector2 ( viewport . size . x , row_count * pitch )
 scroll . add_child ( items )
 var origin = Vector2 ( viewport . position . x , block ( 2 ) . end . y - pitch )
 for index in row_count :
  _add_row ( items , Vector2 ( 0 , index * pitch ) - origin , index )
 button ( 12 , func ( ) : closed . emit ( ) )
 refresh ( state )
 var clock = Timer . new ( )
 clock . autostart = true
 clock . timeout . connect ( _refresh_claims )
 add_child ( clock )
func _add_row ( items : Control , offset : Vector2 , index : int ) -> void :
 for id in [ 2 , 4 ] :
  var part = image ( id )
  part . position += offset
  part . reparent ( items , false )
 var number = label ( 13 , str ( index + 1 ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
 number . position += offset
 number . reparent ( items , false )
 var claim = button ( 7 , func ( ) : claim_requested . emit ( index ) )
 ProfilePageSkin . skin_button ( claim , "领取" , true )
 claim . name = "SigninClaim%d" % index
 claim . mouse_filter = Control . MOUSE_FILTER_PASS
 claim . position += offset
 claim . reparent ( items , false )
 claims . append ( claim )
 var mark = image ( 6 )
 mark . position += offset
 mark . reparent ( items , false )
 claimed_marks . append ( mark )
 var stride = block ( 9 ) . position - block ( 8 ) . position
 var rewards = SigninRules . rewards ( library , index , int ( profile . hero ) )
 for item_index in rewards . size ( ) :
  _add_reward ( items , offset + stride * item_index , rewards [ item_index ] )
func _add_reward ( items : Control , offset : Vector2 , reward : Dictionary ) -> void :
 var table = int ( reward . table )
 var item = int ( reward . item )
 var frame = image ( 8 , false , item_quality ( table , item ) )
 frame . mouse_filter = Control . MOUSE_FILTER_PASS
 LegacyFeedback . connect_button ( frame )
 frame . pressed . connect ( _show_detail . bind ( reward ) )
 frame . position += offset
 frame . reparent ( items , false )
 item_icon ( table , item , frame . size * 0.5 , frame )
 if int ( reward . quantity ) > 1 :
  var count = label ( 8 , str ( int ( reward . quantity ) ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
  count . position = frame . size * 0.25
  count . z_index = 21
  count . reparent ( frame , false )
func refresh ( state : Dictionary ) -> void :
 profile = state
 _refresh_claims ( )
func _refresh_claims ( ) -> void :
 var count = int ( profile . get ( "signin" , { } ) . get ( "claimed" , 0 ) )
 var available = SigninRules . claimable ( library , profile , SigninRules . local_day ( ) )
 for index in claims . size ( ) :
  claims [ index ] . visible = index == available
  claimed_marks [ index ] . visible = index < count
func present ( rewards : Array ) -> void :
 _close_detail ( )
 result = LegacyResolveResult . new ( )
 result . open_pay_result ( library , rewards )
 result . reward_selected . connect ( _show_detail )
 add_child ( result )
func _show_detail ( reward : Dictionary ) -> void :
 _close_detail ( )
 var entry = reward . duplicate ( )
 if int ( entry . table ) == 2 and not entry . has ( "instance" ) :
  var random = RandomNumberGenerator . new ( )
  random . seed = preview_seed
  entry . instance = EquipmentRules . create ( library , int ( entry . item ) , int ( profile . next_item_id ) , random )
 detail = LegacyItemDetail . new ( )
 detail . open ( library , entry , profile , null , true )
 detail . place_at_original_center ( )
 detail . closed . connect ( _close_detail )
 if is_instance_valid ( result ) : result . add_child ( detail )
 else : add_child ( detail )
func _close_detail ( ) -> void :
 if not is_instance_valid ( detail ) : return
 detail . hide ( )
 detail . queue_free ( )
 detail = null
