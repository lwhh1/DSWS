class_name LegacyRelicGift
extends LegacyForm
signal closed
signal purchase_requested ( offer_id : String )
var offer_id : String
var preview = LegacyActor . new ( )
var reward_scroll : ScrollContainer
func open ( content : LegacyLibrary , profile : Dictionary , purchases : PurchaseService ) -> void :
 configure ( content , 64 )
 widgets = widgets . duplicate ( true )
 widgets [ 6 ] . merge ( { "x" : 603 , "y" : 190 , "width" : 593 , "height" : 53 } , true )
 widgets [ 9 ] . merge ( { "x" : 598 , "y" : 563 , "width" : 284 , "height" : 47 } , true )
 widgets [ 11 ] . merge ( { "x" : 610 , "y" : 447 , "width" : 80 , "height" : 80 } , true )
 widgets [ 12 ] . x = 754
 widgets [ 15 ] . merge ( { "x" : 598 , "y" : 432 , "width" : 593 , "height" : 111 } , true )
 widgets [ 16 ] . merge ( { "x" : 624 , "y" : 503 , "width" : 60 , "height" : 27 } , true )
 widgets [ 17 ] . merge ( { "x" : 1172 , "y" : 46 , "width" : 58 , "height" : 52 } , true )
 widgets [ 19 ] . merge ( { "x" : 944 , "y" : 563 , "width" : 237 , "height" : 53 } , true )
 widgets [ 23 ] . merge ( { "x" : 705 , "y" : 276 , "width" : 357 , "height" : 172 } , true )
 offer_id = purchases . artifact_offer ( int ( profile . hero ) , int ( profile . level ) )
 var values : Array = library . row ( 42 , int ( offer_id . get_slice ( ":" , 1 ) ) ) . values
 ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 29 , 26 , 1222 , 661 ) ) . z_index = 1
 nodes [ 22 ] = ProfilePageSkin . heading ( self , "神器兑换" , Rect2 ( 412 , 56 , 456 , 65 ) , 38 )
 ProfilePageSkin . inset ( self , Rect2 ( 64 , 152 , 481 , 470 ) , 2 )
 ProfilePageSkin . artwork ( self , "gift-1" , Rect2 ( 74 , 162 , 461 , 450 ) , true ) . z_index = 3
 ProfilePageSkin . inset ( self , Rect2 ( 578 , 152 , 629 , 470 ) , 2 )
 var name_label = label ( 6 , str ( values [ 0 ] ) , 28 , HORIZONTAL_ALIGNMENT_CENTER )
 name_label . add_theme_font_override ( "font" , load ( ProfilePageSkin . DISPLAY_FONT ) )
 name_label . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
 label ( 9 , "%d 元宝" % purchases . unit_price ( offer_id ) , 26 , HORIZONTAL_ALIGNMENT_LEFT ) . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
 button ( 17 , func ( ) : closed . emit ( ) )
 ProfilePageSkin . skin_button ( button ( 19 , func ( ) : purchase_requested . emit ( offer_id ) ) , "兑换礼包" , true )
 preview . configure ( library , int ( library . row ( 3 , int ( profile . hero ) ) . values [ 19 ] [ 0 ] ) )
 preview . play ( 10 )
 preview . position = block ( 23 ) . get_center ( )
 preview . scale = Vector2 . ONE * 0.88
 preview . z_index = int ( widgets [ 23 ] . layer )
 var parts : Dictionary = { }
 var rewards = purchases . rewards_for ( offer_id , int ( profile . hero ) )
 for reward in rewards :
  if int ( reward . table ) == 2 :
   var equipment : Array = library . row ( 2 , int ( reward . item ) ) . values
   parts [ int ( equipment [ 9 ] ) ] = int ( equipment [ 10 ] )
 preview . apply_suits ( parts )
 add_child ( preview )
 _reward_row ( rewards )
 print ( "DSXY_GIFT_LAYOUT " + JSON . stringify ( { "form" : form_id , "purchase" : geometry ( 19 ) , "close" : geometry ( 17 ) } ) )
func _reward_row ( rewards : Array ) -> void :
 reward_scroll = ScrollContainer . new ( )
 reward_scroll . position = block ( 15 ) . position
 reward_scroll . size = block ( 15 ) . size
 reward_scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 reward_scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 reward_scroll . z_index = int ( widgets [ 15 ] . layer )
 add_child ( reward_scroll )
 var list = Control . new ( )
 list . mouse_filter = Control . MOUSE_FILTER_PASS
 var step = Vector2 ( block ( 12 ) . position . x - block ( 11 ) . position . x , 0 )
 var span = block ( 11 ) . end . x - block ( 15 ) . position . x + step . x * maxi ( 0 , rewards . size ( ) - 1 ) + 12
 list . custom_minimum_size = Vector2 ( maxf ( reward_scroll . size . x , span ) , reward_scroll . size . y )
 reward_scroll . add_child ( list )
 var caption = ProfilePageSkin . label ( self , "随礼包获得" , Rect2 ( 605 , 390 , 300 , 34 ) , 21 , ProfilePageSkin . GOLD )
 caption . z_index = reward_scroll . z_index
 for index in rewards . size ( ) :
  var reward : Dictionary = rewards [ index ]
  var quality = item_quality ( int ( reward . table ) , int ( reward . item ) )
  var offset = step * index - block ( 15 ) . position
  var cell = Control . new ( )
  cell . position = block ( 11 ) . position + offset
  cell . size = block ( 11 ) . size
  cell . mouse_filter = Control . MOUSE_FILTER_IGNORE
  list . add_child ( cell )
  var frame = image ( 11 , false , quality )
  frame . position = Vector2 . ZERO
  frame . reparent ( cell , false )
  item_icon ( int ( reward . table ) , int ( reward . item ) , cell . size * 0.5 , cell )
  if quality in [ 4 , 5 ] :
   var glow = image ( 14 if quality == 4 else 13 , true )
   glow . position = ( cell . size - glow . size ) * 0.5
   glow . reparent ( cell , false )
  if int ( reward . quantity ) > 1 :
   var quantity = label ( 16 , str ( int ( reward . quantity ) ) , 20 , HORIZONTAL_ALIGNMENT_RIGHT )
   quantity . position += offset
   quantity . z_index = 100
   quantity . reparent ( list , false )
func _process ( delta : float ) -> void : preview . advance ( delta * 60.0 )
