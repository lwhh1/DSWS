class_name LegacyFirstGift
extends LegacyForm
signal closed
signal purchase_requested ( offer_id : String )
var previews : Array [ LegacyActor ] = [ ]
var buy_buttons : Array [ LegacyUIButton ] = [ ]
func open ( content : LegacyLibrary , profile : Dictionary , purchases : PurchaseService ) -> void :
 configure ( content , 56 )
 widgets = widgets . duplicate ( true )
 widgets [ 3 ] . merge ( { "x" : 58 , "y" : 148 , "width" : 1164 , "height" : 245 } , true )
 widgets [ 4 ] . merge ( { "x" : 58 , "y" : 408 , "width" : 1164 , "height" : 245 } , true )
 widgets [ 10 ] . merge ( { "x" : 311 , "y" : 167 , "width" : 580 , "height" : 38 } , true )
 widgets [ 11 ] . merge ( { "x" : 111 , "y" : 254 , "width" : 155 , "height" : 152 } , true )
 widgets [ 12 ] . merge ( { "x" : 321 , "y" : 225 , "width" : 75 , "height" : 75 } , true )
 widgets [ 13 ] . merge ( { "x" : 411 , "y" : 225 , "width" : 75 , "height" : 75 } , true )
 widgets [ 17 ] . merge ( { "x" : 987 , "y" : 300 , "width" : 198 , "height" : 49 } , true )
 widgets [ 21 ] . merge ( { "x" : 1172 , "y" : 46 , "width" : 58 , "height" : 52 } , true )
 widgets [ 22 ] . merge ( { "x" : 310 , "y" : 212 , "width" : 620 , "height" : 104 } , true )
 widgets [ 23 ] . merge ( { "x" : 313 , "y" : 324 , "width" : 589 , "height" : 44 } , true )
 widgets [ 24 ] . merge ( { "x" : 313 , "y" : 584 , "width" : 589 , "height" : 44 } , true )
 widgets [ 25 ] . merge ( { "x" : 335 , "y" : 280 , "width" : 55 , "height" : 25 } , true )
 widgets [ 26 ] . merge ( { "x" : 987 , "y" : 248 , "width" : 198 , "height" : 42 } , true )
 ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 29 , 26 , 1222 , 661 ) ) . z_index = 1
 nodes [ 5 ] = ProfilePageSkin . heading ( self , "进阶礼包" , Rect2 ( 412 , 56 , 456 , 65 ) , 38 )
 button ( 21 , func ( ) : closed . emit ( ) )
 label ( 23 , "本职业神器与套装 · 附赠 10000 铜钱" , 22 )
 label ( 24 , "本职业神器与进阶套装 · 附赠 30000 铜钱" , 22 )
 for index in library . tables [ 36 ] . rows . size ( ) :
  var offset = block ( 3 + index ) . position - block ( 3 ) . position
  var values : Array = library . row ( 36 , index ) . values
  ProfilePageSkin . inset ( self , block ( 3 + index ) , int ( widgets [ 3 + index ] . layer ) )
  ProfilePageSkin . artwork ( self , "gift-2" , Rect2 ( Vector2 ( 73 , 161 ) + offset , Vector2 ( 219 , 219 ) ) , true ) . z_index = 6
  ProfilePageSkin . heading ( self , "套装预览" , Rect2 ( Vector2 ( 104 , 338 ) + offset , Vector2 ( 157 , 31 ) ) , 17 , 101 )
  var offer = "36:%d" % index
  var buy = button ( 17 , func ( ) : purchase_requested . emit ( offer ) )
  buy . position += offset
  ProfilePageSkin . skin_button ( buy , "兑换礼包" , true )
  buy_buttons . append ( buy )
  var price = label ( 26 , "%d 元宝" % purchases . unit_price ( offer ) , 22 , HORIZONTAL_ALIGNMENT_CENTER )
  price . position += offset
  price . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
  var hero = int ( profile . hero )
  var title_column : int = { 0 : 0 , 1 : 14 , 2 : 20 , 3 : 27 } [ hero ]
  var name_label = label ( 10 , str ( values [ title_column ] ) , 27 )
  name_label . add_theme_font_override ( "font" , load ( ProfilePageSkin . DISPLAY_FONT ) )
  name_label . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
  name_label . position += offset
  var preview = LegacyActor . new ( )
  preview . configure ( library , int ( library . row ( 3 , hero ) . values [ 19 ] [ 0 ] ) )
  preview . play ( 10 )
  preview . position = block ( 11 ) . get_center ( ) + offset
  preview . scale = Vector2 . ONE * 0.74
  preview . z_index = 100
  var parts : Dictionary = { }
  var rewards = purchases . rewards_for ( offer , hero )
  for reward in rewards :
   if int ( reward . table ) == 2 :
    var equipment : Array = library . row ( 2 , int ( reward . item ) ) . values
    parts [ int ( equipment [ 9 ] ) ] = int ( equipment [ 10 ] )
  preview . apply_suits ( parts )
  add_child ( preview )
  previews . append ( preview )
  _reward_row ( rewards , offset )
 print ( "DSXY_GIFT_LAYOUT " + JSON . stringify ( { "form" : form_id , "purchase" : geometry ( 17 ) , "close" : geometry ( 21 ) } ) )
func _reward_row ( rewards : Array , offset : Vector2 ) -> void :
 var scroll = ScrollContainer . new ( )
 scroll . position = block ( 22 ) . position + offset
 scroll . size = block ( 22 ) . size
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . z_index = 22
 add_child ( scroll )
 var list = Control . new ( )
 list . mouse_filter = Control . MOUSE_FILTER_PASS
 var step = block ( 13 ) . position - block ( 12 ) . position
 list . custom_minimum_size = Vector2 ( maxf ( scroll . size . x , 10 + rewards . size ( ) * step . x ) , scroll . size . y )
 scroll . add_child ( list )
 for index in rewards . size ( ) :
  var reward : Dictionary = rewards [ index ]
  var quality = item_quality ( int ( reward . table ) , int ( reward . item ) )
  var point = step * index - block ( 22 ) . position
  var frame = image ( 12 , false , quality )
  frame . position += point
  frame . reparent ( list , false )
  var icon = item_icon ( int ( reward . table ) , int ( reward . item ) , block ( 12 ) . get_center ( ) + point , list )
  if icon != null : icon . scale *= 0.87
  if quality in [ 4 , 5 ] :
   var glow = image ( 15 if quality == 4 else 14 , true )
   glow . position = frame . position + ( frame . size - glow . size ) * 0.5
   glow . scale = Vector2 . ONE * 0.88
   glow . pivot_offset = glow . size * 0.5
   glow . reparent ( list , false )
  if int ( reward . quantity ) > 1 :
   var quantity = label ( 25 , str ( int ( reward . quantity ) ) , 20 , HORIZONTAL_ALIGNMENT_RIGHT )
   quantity . position += point
   quantity . z_index = 100
   quantity . reparent ( list , false )
func _process ( delta : float ) -> void :
 for preview in previews : preview . advance ( delta * 60.0 )
