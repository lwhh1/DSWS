class_name LegacyLottery
extends LegacyForm
signal draw_requested ( currency : String , count : int , repeat : bool )
signal result_confirmed
signal result_ready
signal closed
const CHOICES = [ [ 2 , 7 , "coins" , 1 ] , [ 3 , 10 , "coins" , 10 ] , [ 4 , 11 , "ingots" , 1 ] , [ 6 , 12 , "ingots" , 10 ] ]
var profile : Dictionary
var record : Dictionary
var result_form : LegacyForm
var opening : LegacyForm
var detail : LegacyForm
var close_button : LegacyUIButton
var confirm_button : LegacyUIButton
var repeat_button : LegacyUIButton
var cards : Array [ LegacyUIButton ] = [ ]
func open ( content : LegacyLibrary , state : Dictionary ) -> void :
 configure ( content , 45 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 image ( 1 )
 for choice in CHOICES :
  button ( int ( choice [ 0 ] ) , _request_draw . bind ( str ( choice [ 2 ] ) , int ( choice [ 3 ] ) , false ) )
  label ( int ( choice [ 1 ] ) , "" , 20 , HORIZONTAL_ALIGNMENT_CENTER )
 close_button = button ( 5 , func ( ) : closed . emit ( ) )
 for id in [ 8 , 9 ] : label ( id , "" , 20 ) . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 _refresh_offers ( state )
func _refresh_offers ( state : Dictionary ) -> void :
 profile = state
 var coins = LotteryRules . offer ( library , profile , "coins" )
 var ingots = LotteryRules . offer ( library , profile , "ingots" )
 for choice in CHOICES :
  var offer = coins if choice [ 2 ] == "coins" else ingots
  nodes [ int ( choice [ 1 ] ) ] . text = str ( LotteryRules . price ( offer , int ( choice [ 3 ] ) ) )
 nodes [ 9 ] . text = str ( coins . values [ 5 ] )
 nodes [ 8 ] . text = str ( ingots . values [ 5 ] )
func _request_draw ( currency : String , count : int , repeat : bool ) -> void :
 if not is_instance_valid ( opening ) and not is_instance_valid ( detail ) : draw_requested . emit ( currency , count , repeat )
func present ( state : Dictionary , animate : bool ) -> void :
 var retry = is_instance_valid ( result_form )
 _clear_result ( )
 _refresh_offers ( state )
 record = profile . lottery_result
 _set_entry_visible ( false )
 if not animate :
  _show_result ( )
  return
 var ten = int ( record . count ) == 10
 opening = LegacyForm . new ( )
 opening . configure ( library , 48 if retry and ten else 47 )
 opening . z_index = 10
 add_child ( opening )
 if retry : opening . image ( 1 )
 var box = opening . image ( 29 if retry and ten else 11 , true )
 box . art . action_finished . connect ( _show_result , CONNECT_ONE_SHOT )
 box . art . play ( box . normal_action , false , true )
 if not box . art . playing : _show_result ( )
func _show_result ( ) -> void :
 if is_instance_valid ( opening ) :
  opening . hide ( )
  opening . queue_free ( )
  opening = null
 var ten = int ( record . count ) == 10
 var coins = str ( record . currency ) == "coins"
 result_form = LegacyForm . new ( )
 result_form . configure ( library , 48 if ten else 47 )
 result_form . z_index = 10
 add_child ( result_form )
 result_form . image ( 1 )
 if not ten : result_form . image ( 2 , true )
 var again = 22 if coins else 23
 if not ten : again = 4 if coins else 5
 repeat_button = result_form . button ( again , _request_draw . bind ( str ( record . currency ) , int ( record . count ) , true ) )
 confirm_button = result_form . button ( 24 if ten else 6 , func ( ) : result_confirmed . emit ( ) )
 var offer = LotteryRules . offer ( library , profile , str ( record . currency ) )
 result_form . label ( 25 if ten else 7 , str ( LotteryRules . price ( offer , int ( record . count ) ) ) , 20 ,
  HORIZONTAL_ALIGNMENT_CENTER if ten else HORIZONTAL_ALIGNMENT_RIGHT )
 for index in record . rewards . size ( ) : _reward_card ( index , ten )
 print ( "DSXY_LOTTERY_RESULT " + JSON . stringify ( { "form" : result_form . form_id , "row" : record . row , "currency" : record . currency ,
  "count" : record . count , "cost" : record . cost , "confirm" : [ confirm_button . get_global_rect ( ) . get_center ( ) . x , confirm_button . get_global_rect ( ) . get_center ( ) . y ] } ) )
 result_ready . emit ( )
func _reward_card ( index : int , ten : bool ) -> void :
 var reward : Dictionary = record . rewards [ index ]
 var template = 16 if ten else 3
 var quality = result_form . item_quality ( int ( reward . table ) , int ( reward . item ) )
 var card = result_form . image ( template , false , quality )
 card . name = "LotteryReward%d" % ( index + 1 )
 if ten :
  var origin = result_form . block ( 16 ) . position
  var column = result_form . block ( 18 ) . position . x - origin . x
  var row = result_form . block ( 17 ) . position . y - origin . y
  card . position = origin + Vector2 ( ( index % 5 ) * column , ( index / 5 ) * row )
  var glow = result_form . image ( 6 , true )
  glow . position = card . position + Vector2 ( 0 , ( card . size . y - glow . size . y ) * 0.5 )
 card . mouse_filter = Control . MOUSE_FILTER_STOP
 LegacyFeedback . connect_button ( card )
 card . pressed . connect ( _show_detail . bind ( index ) )
 result_form . item_icon ( int ( reward . table ) , int ( reward . item ) , card . size * 0.5 , card )
 cards . append ( card )
func _show_detail ( index : int ) -> void :
 if is_instance_valid ( detail ) : return
 var reward : Dictionary = record . rewards [ index ]
 var ten = int ( record . count ) == 10
 var wiki : Control
 var bounds = result_form . block ( 27 if ten else 9 )
 if int ( reward . table ) == 2 :
  var equipment : Array = profile . equipment + profile . get ( "pouch_equipment" , [ ] )
  var found = equipment . find_custom ( func ( item ) : return int ( item . uid ) == int ( reward . uid ) )
  if found < 0 : return
  var page = LegacyEquipmentWiki . new ( )
  page . configure ( library , equipment [ found ] , profile , bounds . size )
  wiki = page
 else :
  var page = LegacySundryWiki . new ( )
  page . configure ( library , int ( reward . item ) , bounds . size )
  wiki = page
 detail = LegacyForm . new ( )
 detail . configure ( library , result_form . form_id )
 detail . mouse_filter = Control . MOUSE_FILTER_STOP
 detail . z_index = 50
 detail . image ( 26 if ten else 8 )
 wiki . position = bounds . position
 wiki . z_index = int ( detail . widgets [ 27 if ten else 9 ] . layer )
 detail . add_child ( wiki )
 detail . button ( 28 if ten else 10 , _close_detail )
 add_child ( detail )
func _close_detail ( ) -> void :
 if not is_instance_valid ( detail ) : return
 detail . hide ( )
 detail . queue_free ( )
 detail = null
func acknowledge ( state : Dictionary ) -> void :
 _clear_result ( )
 record = { }
 _refresh_offers ( state )
 _set_entry_visible ( true )
func _clear_result ( ) -> void :
 _close_detail ( )
 if is_instance_valid ( result_form ) :
  result_form . hide ( )
  result_form . queue_free ( )
  result_form = null
 confirm_button = null
 repeat_button = null
 cards . clear ( )
func _set_entry_visible ( value : bool ) -> void :
 for choice in CHOICES :
  nodes [ int ( choice [ 0 ] ) ] . visible = value
  nodes [ int ( choice [ 1 ] ) ] . visible = value
 close_button . visible = value
func request_back ( ) -> void :
 if is_instance_valid ( opening ) : return
 if is_instance_valid ( detail ) : _close_detail ( )
 elif is_instance_valid ( result_form ) : result_confirmed . emit ( )
 else : closed . emit ( )
