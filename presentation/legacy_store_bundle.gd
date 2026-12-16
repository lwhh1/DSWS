class_name LegacyStoreBundle
extends LegacyForm
signal closed
signal purchase_requested ( offer : String , preview_seed : int )
var offer : String
var preview_seed : int
var reward_cells : Array [ LegacyUIButton ] = [ ]
var purchase_button : LegacyUIButton
var detail : LegacyItemDetail
var _profile : Dictionary
func open ( content : LegacyLibrary , profile : Dictionary , purchases : PurchaseService ) -> void :
 configure ( content , 46 )
 widgets = widgets . duplicate ( true )
 widgets [ 2 ] . merge ( { "x" : 776 , "y" : 570 , "width" : 219 , "height" : 53 } , true )
 widgets [ 3 ] . merge ( { "x" : 306 , "y" : 178 , "width" : 424 , "height" : 428 } , true )
 widgets [ 4 ] . merge ( { "x" : 306 , "y" : 178 , "width" : 424 , "height" : 84 } , true )
 widgets [ 5 ] . y = 274
 widgets [ 6 ] . merge ( { "x" : 323 , "y" : 184 , "width" : 73 , "height" : 73 } , true )
 widgets [ 8 ] . merge ( { "x" : 412 , "y" : 190 , "width" : 292 , "height" : 64 } , true )
 widgets [ 12 ] . merge ( { "x" : 753 , "y" : 504 , "width" : 262 , "height" : 50 } , true )
 widgets [ 13 ] . merge ( { "x" : 995 , "y" : 77 , "width" : 54 , "height" : 54 } , true )
 mouse_filter = Control . MOUSE_FILTER_STOP
 z_index = 50
 _profile = profile
 offer = PurchaseService . COLLECTOR_GIFT
 preview_seed = hash ( [ int ( profile . hero ) , int ( profile . next_item_id ) , offer ] )
 var values : Array = library . row ( 26 , 6 ) . values
 add_original_backdrop ( )
 ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 261 , 68 , 798 , 586 ) )
 ProfilePageSkin . heading ( self , str ( values [ 0 ] ) , Rect2 ( 438 , 91 , 444 , 62 ) , 34 )
 ProfilePageSkin . artwork ( self , "product-card" , Rect2 ( 747 , 178 , 276 , 301 ) )
 ProfilePageSkin . artwork ( self , "gift-0" , Rect2 ( 753 , 184 , 264 , 288 ) , true )
 var price = label ( 12 , "%d 元宝" % purchases . unit_price ( offer ) , 25 , HORIZONTAL_ALIGNMENT_CENTER )
 price . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
 purchase_button = button ( 2 , func ( ) : purchase_requested . emit ( offer , preview_seed ) )
 ProfilePageSkin . skin_button ( purchase_button , "兑换礼包" , true )
 button ( 13 , func ( ) : closed . emit ( ) )
 print ( "DSXY_GIFT_LAYOUT " + JSON . stringify ( { "form" : form_id , "purchase" : geometry ( 2 ) , "close" : geometry ( 13 ) ,
  "first_reward" : geometry ( 6 ) , "reward_pitch" : block ( 5 ) . position . y - block ( 4 ) . position . y } ) )
 _build_rewards ( purchases . rewards_for ( offer , int ( profile . hero ) , preview_seed ) )
func _build_rewards ( rewards : Array [ Dictionary ] ) -> void :
 var viewport = block ( 3 )
 var scroll = ScrollContainer . new ( )
 scroll . position = viewport . position
 scroll . size = viewport . size
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . scroll_deadzone = 8
 scroll . z_index = int ( widgets [ 3 ] . layer )
 add_child ( scroll )
 var list = Control . new ( )
 list . mouse_filter = Control . MOUSE_FILTER_PASS
 var step = block ( 5 ) . position . y - block ( 4 ) . position . y
 list . custom_minimum_size = Vector2 ( viewport . size . x , block ( 4 ) . size . y + 4 + step * ( rewards . size ( ) - 1 ) )
 scroll . add_child ( list )
 var random = RandomNumberGenerator . new ( )
 random . seed = preview_seed
 var uid = int ( _profile . next_item_id )
 for index in rewards . size ( ) :
  var reward = rewards [ index ]
  var table = int ( reward . table )
  var item = int ( reward . item )
  if table == 2 :
   reward . instance = EquipmentRules . create ( library , item , uid , random )
   uid += 1
  var offset = Vector2 ( 0 , index * step ) - viewport . position
  ProfilePageSkin . inset ( list , Rect2 ( 2 , index * step + 2 , viewport . size . x - 4 , block ( 4 ) . size . y ) )
  var frame = image ( 6 , false , item_quality ( table , item ) )
  frame . name = "BundleReward%d" % index
  frame . position += offset
  frame . mouse_filter = Control . MOUSE_FILTER_PASS
  LegacyFeedback . connect_button ( frame )
  frame . pressed . connect ( _show_detail . bind ( reward ) )
  frame . reparent ( list , false )
  reward_cells . append ( frame )
  item_icon ( table , item , frame . size * 0.5 , frame )
  var title = label ( 8 , str ( reward . name ) , 22 , HORIZONTAL_ALIGNMENT_LEFT )
  title . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
  title . position += offset
  title . reparent ( list , false )
func _show_detail ( reward : Dictionary ) -> void :
 if is_instance_valid ( detail ) : return
 detail = LegacyItemDetail . new ( )
 detail . open ( library , reward , _profile , null , true )
 detail . place_at_original_center ( )
 detail . mouse_filter = Control . MOUSE_FILTER_STOP
 detail . closed . connect ( func ( ) : detail . queue_free ( ) )
 add_child ( detail )
