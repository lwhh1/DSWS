class_name LegacyResolveResult
extends LegacyConfirmation
signal reward_selected ( entry : Dictionary )
var rewards : Array [ Dictionary ] = [ ]
var reward_cells : Array [ LegacyUIButton ] = [ ]
func open_result ( content : LegacyLibrary , granted : Array ) -> void :
 _build ( content , Vector2 ( 400 , 250 ) , 1 , 40 )
 body . text = "[center][color=#fcff00]" + str ( library . read_json ( "ui/strings.json" ) . GT_GET_ITEM ) + "[/color][/center]"
 _art_heading ( )
 var totals : Dictionary = { }
 for reward in granted :
  if reward . kind == "item" :
   var key = "%d:%d" % [ int ( reward . table ) , int ( reward . item ) ]
   if not totals . has ( key ) : totals [ key ] = reward . duplicate ( true )
   else : totals [ key ] . quantity = int ( totals [ key ] . quantity ) + int ( reward . quantity )
 var keys = totals . keys ( )
 keys . sort ( )
 for key in keys :
  _add_reward ( totals [ key ] )
func open_pay_result ( content : LegacyLibrary , granted : Array ) -> void :
 _build ( content , Vector2 ( 400 , 400 ) , 1 , 40 )
 body . text = "[center]" + str ( library . read_json ( "ui/strings.json" ) . GT_GET_ITEM ) + "[/center]"
 _art_heading ( )
 for entry in granted :
  _add_reward ( entry )
func _art_heading ( ) -> void :
 body . modulate . a = 0.0
 ProfilePageSkin . heading ( panel , str ( library . read_json ( "ui/strings.json" ) . GT_GET_ITEM ) , Rect2 ( 20 , 9 , panel . size . x - 40 , 42 ) , 28 )
func _add_reward ( entry : Dictionary ) -> void :
 if int ( entry . quantity ) <= 0 : return
 var widget : Dictionary = library . read_json ( "ui/forms.json" ) . forms [ 10 ] . widgets [ 54 ]
 rewards . append ( entry )
 var cell = LegacyUIButton . new ( )
 cell . configure ( library , widget , false , item_quality ( int ( entry . table ) , int ( entry . item ) ) )
 cell . feedback = false
 LegacyFeedback . connect_button ( cell )
 cell . pressed . connect ( func ( ) : reward_selected . emit ( entry ) )
 panel . add_child ( cell )
 var icon = item_icon ( int ( entry . table ) , int ( entry . item ) , cell . size * 0.5 , cell )
 if icon != null : icon . z_index = 1
 if int ( entry . quantity ) > 1 :
  var count = Label . new ( )
  count . text = str ( int ( entry . quantity ) )
  count . position = Vector2 ( 0 , cell . size . y / 3.0 )
  count . size = cell . size
  count . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  count . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
  count . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
  count . add_theme_font_size_override ( "font_size" , 20 )
  count . mouse_filter = Control . MOUSE_FILTER_IGNORE
  count . z_index = 2
  cell . add_child ( count )
 reward_cells . append ( cell )
func _layout_body ( ) -> void :
 body . position . y = 10
 var wiki_height = body . get_content_height ( ) + 10
 for index in reward_cells . size ( ) :
  var cell = reward_cells [ index ]
  var native_bottom = 40 + accept_button . size . y + ( panel . size . y - accept_button . size . y - wiki_height ) * 0.5 - cell . size . y * 0.5
  cell . position = Vector2 ( panel . size . x / ( reward_cells . size ( ) + 1 ) * ( index + 1 ) - cell . size . x * 0.5 , panel . size . y - native_bottom - cell . size . y )
