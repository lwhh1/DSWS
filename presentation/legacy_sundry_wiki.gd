class_name LegacySundryWiki
extends ScrollContainer
const QUALITY_COLORS = [ Color . WHITE , Color ( "0096ff" ) , Color ( "b272ea" ) , Color ( "f4a701" ) , Color ( "fcff00" ) , Color ( "0ed600" ) , Color ( "ff8dcc" ) , Color ( "ff4848" ) ]
const TYPE_STRINGS = { 0 : "GT_STRENGTHENSTONE" , 1 : "GT_JEWEL" , 3 : "GT_RESTOREGOOD" , 4 : "GT_CHEST" , 5 : "GT_LUCKYGOOD" , 6 : "GT_REFINEGOOD" , 7 : "GT_COPPER" , 8 : "GT_GOLD" , 9 : "GT_DEMONTOWERTICKET" , 10 : "GT_EXPBALL" }
var page = Control . new ( )
var labels : Dictionary = { }
var title_background : TextureRect
var separators : Array [ TextureRect ] = [ ]
var icon : LegacyActor
var quality_frame : LegacyActor
var content_height : float
var _width : float
var _font : Font
var _icon_size : Vector2
func configure ( library : LegacyLibrary , item_id : int , dimensions : Vector2 ) -> void :
 size = dimensions
 _width = dimensions . x
 _font = load ( LegacyLibrary . ROOT + "font.ttf" )
 horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 page . mouse_filter = Control . MOUSE_FILTER_PASS
 add_child ( page )
 var values : Array = library . row ( 1 , item_id ) . values
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 var quality = clampi ( int ( values [ 5 ] ) , 0 , QUALITY_COLORS . size ( ) - 1 )
 var color : Color = QUALITY_COLORS [ quality ]
 title_background = _image ( "biaotidi.png" , 0 )
 title_background . z_index = -1
 var title = _text ( "name" , str ( values [ 0 ] ) , 30 , color , 0 )
 title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 icon = LegacyActor . new ( )
 icon . configure ( library , int ( values [ 4 ] [ 0 ] ) )
 icon . show_sequence ( int ( values [ 4 ] [ 1 ] ) , 0 )
 var box : Array = icon . record . body_boxes [ int ( icon . record . frame_box_indices [ icon . frame_id ] [ 0 ] ) ]
 _icon_size = Vector2 ( float ( box [ 2 ] ) - float ( box [ 0 ] ) , float ( box [ 3 ] ) - float ( box [ 1 ] ) )
 icon . z_index = 1
 page . add_child ( icon )
 quality_frame = LegacyActor . new ( )
 quality_frame . configure ( library , 10 , true )
 quality_frame . show_sequence ( 19 , quality )
 page . add_child ( quality_frame )
 _text ( "category" , strings . get ( TYPE_STRINGS . get ( int ( values [ 6 ] ) , "GT_NOTHING" ) , "" ) , 24 , color , 40 + _icon_size . x )
 _text ( "price_caption" , strings . GT_SELLPRICE , 20 , Color . WHITE , 10 )
 _text ( "price" , str ( int ( values [ 2 ] ) ) , 20 , Color . WHITE , 0 )
 separators . append ( _image ( "xian.png" , 0 ) )
 _text ( "way_caption" , strings . GT_WAYTOGET , 24 , Color . WHITE , 10 )
 _text ( "way" , str ( values [ 31 ] ) , 24 , Color . WHITE , 10 )
 separators . append ( _image ( "xian.png" , 0 ) )
 _text ( "description" , str ( values [ 1 ] ) , 24 , Color ( "e4b474" ) , 10 )
func _ready ( ) -> void :
 _layout . call_deferred ( )
func _layout ( ) -> void :
 for label in labels . values ( ) : label . measure ( )
 var title_height = maxf ( labels . name . size . y , title_background . size . y )
 labels . name . position . y = ( title_height - labels . name . size . y ) * 0.5
 title_background . position . y = ( title_height - title_background . size . y ) * 0.5
 var y = title_height + 10
 icon . position = Vector2 ( 20 + _icon_size . x * 0.5 , y + _icon_size . y * 0.5 )
 quality_frame . position = icon . position
 labels . category . position . y = y + ( _icon_size . y - labels . category . size . y ) * 0.5
 y += _icon_size . y + 20
 labels . price_caption . size . x = labels . price_caption . get_minimum_size ( ) . x
 labels . price_caption . position . y = y
 labels . price . position = Vector2 ( 20 + labels . price_caption . size . x , y )
 labels . price . size . x = _width - labels . price . position . x
 y += maxf ( labels . price_caption . size . y , labels . price . size . y ) + 10
 separators [ 0 ] . position . y = y
 y += separators [ 0 ] . size . y + 10
 labels . way_caption . position . y = y
 y += labels . way_caption . size . y
 labels . way . position . y = y
 y += labels . way . size . y + 120
 separators [ 1 ] . position . y = y
 y += separators [ 1 ] . size . y + 10
 labels . description . position . y = y
 content_height = y + labels . description . size . y + 20
 page . custom_minimum_size = Vector2 ( _width , content_height )
func _text ( key : String , value : String , font_size : int , color : Color , x : float ) -> Label :
 var label = LegacyWikiLabel . new ( )
 label . configure ( value , font_size , color , _width - x )
 label . position . x = x
 if _font . get_string_size ( value , HORIZONTAL_ALIGNMENT_LEFT , -1 , font_size ) . x > _width :
  label . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 label . size = Vector2 ( _width - x , 0 )
 page . add_child ( label )
 label . size . y = label . get_minimum_size ( ) . y
 labels [ key ] = label
 return label
func _image ( filename : String , y : float ) -> TextureRect :
 var texture : Texture2D = load ( LegacyLibrary . UI_ART_ROOT + "hud/" + filename )
 var node = TextureRect . new ( )
 node . texture = texture
 node . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 node . stretch_mode = TextureRect . STRETCH_SCALE
 node . position = Vector2 ( 0 , y )
 node . size = Vector2 ( _width , texture . get_height ( ) )
 node . mouse_filter = Control . MOUSE_FILTER_IGNORE
 page . add_child ( node )
 return node
