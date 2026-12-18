class_name LegacyStore
extends LegacyForm
signal closed
signal purchase_requested ( offer : String , preview_seed : int , quantity : int )
signal claim_yuanbao_requested
enum Tab { BUNDLES , GOODS }
const TAB_WIDGETS = [ 4 , 2 ]
const TAB_CAPTIONS = [ "礼包兑换" , "道具商城" ]
const GIFT_IDS = [ "StoreArtifactGift" , "StoreAdvanceGift" ]
var tab = Tab . GOODS
var tab_buttons : Array [ LegacyUIButton ] = [ ]
var buy_buttons : Array [ Button ] = [ ]
var scroll : ScrollContainer
var gift_preview : LegacyForm
var detail : LegacyItemDetail
var quantity_prompt : LegacyConfirmation
var receipt : LegacyConfirmation
var _profile : Dictionary
var _purchases : PurchaseService
var _cards : LegacyForm
var _heading : Label
var _wallet : Label
var claim_yuanbao_button : Button
func open ( content : LegacyLibrary , profile : Dictionary , purchases : PurchaseService ) -> void :
 configure ( content , 42 )
 widgets = widgets . duplicate ( true )
 widgets [ 2 ] . merge ( { "x" : 238 , "y" : 124 , "width" : 136 , "height" : 42 , "layer" : 5 } , true )
 widgets [ 4 ] . merge ( { "x" : 386 , "y" : 124 , "width" : 136 , "height" : 42 , "layer" : 5 } , true )
 widgets [ 13 ] . merge ( { "x" : 230 , "y" : 174 , "width" : 844 , "height" : 478 } , true )
 mouse_filter = Control . MOUSE_FILTER_STOP
 _profile = profile
 _purchases = purchases
 add_original_backdrop ( )
 ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 162 , 38 , 957 , 644 ) )
 _heading = ProfilePageSkin . heading ( self , "商城" , Rect2 ( 424 , 60 , 432 , 59 ) , 34 )
 _wallet = ProfilePageSkin . label ( self , "" , Rect2 ( 570 , 124 , 495 , 42 ) , 20 , ProfilePageSkin . GOLD )
 _wallet . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 _update_wallet ( )
 claim_yuanbao_button = ProfilePageSkin . button ( self , "领取元宝" , Rect2 ( 184 , 62 , 220 , 44 ) , func ( ) : claim_yuanbao_requested . emit ( ) )
 claim_yuanbao_button . name = "StoreClaimYuanbao"
 ProfilePageSkin . skin_button ( claim_yuanbao_button , "领取元宝" , true )
 claim_yuanbao_button . z_index = 30
 _refresh_claim_yuanbao_button ( )
 button ( 12 , func ( ) : closed . emit ( ) )
 for index in TAB_WIDGETS . size ( ) :
  var choice = button ( TAB_WIDGETS [ index ] , _select_tab . bind ( index ) )
  choice . toggle_mode = true
  ProfilePageSkin . skin_button ( choice , TAB_CAPTIONS [ index ] )
  ProfilePageSkin . emphasize_toggle ( choice )
  tab_buttons . append ( choice )
 var viewport = block ( 13 )
 scroll = ScrollContainer . new ( )
 scroll . position = viewport . position
 scroll . size = viewport . size
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . scroll_deadzone = 8
 scroll . z_index = int ( widgets [ 13 ] . layer )
 add_child ( scroll )
 _select_tab ( Tab . GOODS )
func _select_tab ( index : int ) -> void :
 if is_instance_valid ( _cards ) and tab == index :
  tab_buttons [ index ] . set_pressed_no_signal ( true )
  return
 if is_instance_valid ( _cards ) :
  scroll . remove_child ( _cards )
  _cards . queue_free ( )
 tab = index
 for choice in tab_buttons . size ( ) :
  var active = choice == tab
  tab_buttons [ choice ] . set_pressed_no_signal ( active )
 _heading . text = "道具商城" if tab == Tab . GOODS else "礼包兑换"
 buy_buttons . clear ( )
 _cards = LegacyForm . new ( )
 _cards . configure ( library , 43 if tab == Tab . GOODS else 42 )
 _cards . mouse_filter = Control . MOUSE_FILTER_PASS
 var products : Array [ Dictionary ] = [ ]
 if tab == Tab . GOODS : products = _purchases . offers . filter ( func ( offer ) : return int ( offer . table ) == PurchaseService . SHOP_TABLE )
 var slots = products . size ( ) if tab == Tab . GOODS else GIFT_IDS . size ( )
 if tab == Tab . GOODS :
  var pitch = Vector2 ( 280 , 224 )
  var origin = _cards . block ( 5 ) . position - Vector2 ( 7 , 6 )
  _cards . custom_minimum_size = Vector2 ( scroll . size . x , 224 * ceili ( float ( slots ) / 3.0 ) )
  for index_in_tab in products . size ( ) :
   var offset = Vector2 ( pitch . x * ( index_in_tab % 3 ) , pitch . y * ( index_in_tab / 3 ) ) - origin
   _add_product ( products [ index_in_tab ] , offset )
 else :
  _cards . custom_minimum_size = scroll . size
  var artifact = _purchases . artifact_offer ( int ( _profile . hero ) , int ( _profile . level ) )
  _add_package ( 0 , "神器礼包" , "%d 元宝" % _purchases . unit_price ( artifact ) , _open_relic_gift )
  _add_package ( 1 , "进阶礼包" , "%d / %d 元宝" % [ _purchases . unit_price ( "36:0" ) , _purchases . unit_price ( "36:1" ) ] , _open_advance_gift )
 scroll . add_child ( _cards )
 scroll . scroll_vertical = 0
 print ( "DSXY_STORE_TAB " + JSON . stringify ( { "tab" : tab , "cards" : slots ,
  "gift_tab" : _geometry ( tab_buttons [ Tab . BUNDLES ] ) , "goods_tab" : _geometry ( tab_buttons [ Tab . GOODS ] ) ,
  "primary_cards" : buy_buttons . slice ( 0 , 3 ) . map ( func ( card ) : return _geometry ( card , scroll . position ) ) } ) )
func _geometry ( control : Control , origin : Vector2 = Vector2 . ZERO ) -> Array :
 return [ control . position . x + origin . x , control . position . y + origin . y , control . size . x , control . size . y ]
func _update_wallet ( ) -> void :
 _wallet . text = "铜钱 %d    元宝 %d" % [ int ( _profile . coins ) , int ( _profile . ingots ) ]
 _refresh_claim_yuanbao_button ( )
func refresh_profile ( profile : Dictionary ) -> void :
 _profile = profile
 _update_wallet ( )
func _refresh_claim_yuanbao_button ( ) -> void :
 if not is_instance_valid ( claim_yuanbao_button ) : return
 var status = RewardBoostRules . welfare_yuanbao_status ( _profile , SigninRules . local_day ( ) )
 if bool ( status . can_claim ) :
  claim_yuanbao_button . disabled = false
  claim_yuanbao_button . text = "领取元宝 +%d" % int ( status . amount )
 elif bool ( status . claimed_today ) :
  claim_yuanbao_button . disabled = true
  claim_yuanbao_button . text = "今日已领取"
 else :
  claim_yuanbao_button . disabled = true
  claim_yuanbao_button . text = "元宝已达上限" if bool ( status . cap_reached ) else "领取元宝"
func _add_product ( offer : Dictionary , offset : Vector2 ) -> void :
 var row_id = int ( offer . row )
 var values : Array = library . row ( PurchaseService . SHOP_TABLE , row_id ) . values
 var area = _cards . block ( 5 )
 area . position += offset
 area . size . x = 264
 ProfilePageSkin . artwork ( _cards , "product-card" , area ) . z_index = int ( _cards . widgets [ 5 ] . layer )
 var item = int ( values [ 0 ] [ 1 ] )
 var frame = _cards . image ( 9 , false , item_quality ( 1 , item ) )
 frame . position = area . position + Vector2 ( 90 , 14 )
 frame . mouse_filter = Control . MOUSE_FILTER_PASS
 LegacyFeedback . connect_button ( frame )
 frame . pressed . connect ( _show_product_detail . bind ( str ( offer . id ) ) )
 item_icon ( 1 , item , frame . size * 0.5 , frame )
 var name_label = _cards . label ( 11 , str ( values [ 3 ] ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
 name_label . position = area . position + Vector2 ( 12 , 101 )
 name_label . size . x = 240
 name_label . clip_text = true
 name_label . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
 var buy = _cards . button ( 10 , _open_quantity . bind ( offer , str ( values [ 3 ] ) , int ( values [ 1 ] ) ) )
 buy . name = "StoreBuy%d" % row_id
 buy . position = area . position + Vector2 ( 152 , 157 )
 buy . custom_minimum_size = Vector2 . ZERO
 buy . size = Vector2 ( 92 , 39 )
 ProfilePageSkin . skin_button ( buy , "购买" , true )
 buy . mouse_filter = Control . MOUSE_FILTER_PASS
 buy_buttons . append ( buy )
 var price = _cards . label ( 12 , str ( offer . amount ) , 21 )
 price . position = area . position + Vector2 ( 64 , 155 )
 price . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
 var icon : Array = library . row ( 0 , 0 ) . values [ 10 if offer . currency == "ingots" else 9 ]
 var currency = LegacyActor . new ( )
 currency . name = "StorePriceCurrency%d" % row_id
 currency . configure ( library , int ( icon [ 0 ] ) , true )
 currency . show_sequence ( int ( icon [ 1 ] ) , 0 )
 currency . position = area . position + Vector2 ( 43 , 178 )
 currency . z_index = int ( _cards . widgets [ 12 ] . layer )
 _cards . add_child ( currency )
func _add_package ( index : int , title : String , price : String , action : Callable ) -> void :
 var area = Rect2 ( ( scroll . size . x - 544 ) * 0.5 + index * 280 , 12 , 264 , 405 )
 var card = ProfilePageSkin . button ( _cards , "" , area , action )
 card . name = GIFT_IDS [ index ]
 card . set_meta ( "offer_title" , title )
 card . mouse_filter = Control . MOUSE_FILTER_PASS
 card . add_theme_stylebox_override ( "normal" , ProfilePageSkin . record ( false ) )
 card . add_theme_stylebox_override ( "hover" , ProfilePageSkin . record ( true ) )
 card . add_theme_stylebox_override ( "pressed" , ProfilePageSkin . record ( true ) )
 buy_buttons . append ( card )
 var illustration = ProfilePageSkin . artwork ( card , "gift-%d" % ( index + 1 ) , Rect2 ( 7 , 7 , 250 , 244 ) , true )
 var caption = ProfilePageSkin . label ( card , title , Rect2 ( 12 , 254 , 240 , 51 ) , 27 , ProfilePageSkin . INK )
 caption . add_theme_font_override ( "font" , load ( ProfilePageSkin . DISPLAY_FONT ) )
 caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 var amount = ProfilePageSkin . label ( card , price , Rect2 ( 13 , 307 , 238 , 33 ) , 21 , ProfilePageSkin . GOLD )
 amount . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 var preview = ProfilePageSkin . artwork ( card , "button_normal" , Rect2 ( 53 , 351 , 158 , 41 ) )
 var caption_button = ProfilePageSkin . label ( card , "查看礼包" , Rect2 ( 53 , 351 , 158 , 41 ) , 19 )
 caption_button . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 card . button_down . connect ( func ( ) :
  illustration . modulate = Color ( "b8c9df" )
  preview . modulate = Color ( "b8c9df" ) )
 card . button_up . connect ( func ( ) :
  illustration . modulate = Color . WHITE
  preview . modulate = Color . WHITE )
func _open_quantity ( offer : Dictionary , title : String , units : int ) -> void :
 if is_instance_valid ( quantity_prompt ) : return
 var prompt = LegacyConfirmation . new ( )
 quantity_prompt = prompt
 prompt . open_shop_quantity ( library , title , offer , units )
 prompt . confirmed . connect ( func ( ) : purchase_requested . emit ( str ( offer . id ) , -1 , prompt . purchase_quantity ) )
 add_child ( prompt )
func _open_relic_gift ( ) -> void :
 _open_gift_preview ( LegacyRelicGift . new ( ) )
func _open_advance_gift ( ) -> void :
 _open_gift_preview ( LegacyFirstGift . new ( ) )
func _open_gift_preview ( page : LegacyForm ) -> void :
 if is_instance_valid ( gift_preview ) :
  page . free ( )
  return
 gift_preview = page
 page . open ( library , _profile , _purchases )
 page . add_original_backdrop ( ) . z_index = -1
 page . z_index = 50
 page . mouse_filter = Control . MOUSE_FILTER_STOP
 page . closed . connect ( func ( ) :
  if is_instance_valid ( receipt ) : return
  page . hide ( )
  page . queue_free ( ) )
 page . purchase_requested . connect ( func ( offer ) : purchase_requested . emit ( offer , -1 , 1 ) )
 add_child ( page )
func _show_product_detail ( offer : String ) -> void :
 if is_instance_valid ( detail ) : return
 var reward = _purchases . rewards_for ( offer , int ( _profile . hero ) ) [ 0 ]
 detail = LegacyItemDetail . new ( )
 detail . open ( library , reward , _profile , null , true )
 detail . place_at_original_center ( )
 detail . mouse_filter = Control . MOUSE_FILTER_STOP
 detail . closed . connect ( func ( ) : detail . queue_free ( ) )
 add_child ( detail )
func present_purchase ( profile : Dictionary , summary : String = "" ) -> void :
 _profile = profile
 _update_wallet ( )
 receipt = LegacyConfirmation . new ( )
 receipt . open_success ( library , "GT_PUCHASESUCCESS" )
 if not summary . is_empty ( ) : receipt . body . text = receipt . body . text . replace ( "[/center]" , summary + "[/center]" )
 if is_instance_valid ( gift_preview ) : gift_preview . add_child ( receipt )
 else : add_child ( receipt )
func request_back ( ) -> void :
 for page in [ receipt , quantity_prompt , detail , gift_preview ] :
  if is_instance_valid ( page ) :
   page . queue_free ( )
   return
 closed . emit ( )
