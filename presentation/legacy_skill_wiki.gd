class_name LegacySkillWiki
extends Control
const BROWN = Color ( "f4cb89" )
const GREEN = Color ( "a6e1bd" )
var labels : Dictionary = { }
var scroll = ScrollContainer . new ( )
var page = Control . new ( )
var _rows : Array [ Dictionary ] = [ ]
var _row : Dictionary = { }
var _row_parent : Control
var _next_gap : float = 0.0
func configure ( library : LegacyLibrary , skill : Dictionary , dimensions : Vector2 ) -> void :
 size = dimensions
 mouse_filter = Control . MOUSE_FILTER_PASS
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 var values : Array = skill . values
 _next_gap = 5
 _segment ( self , "name" , str ( values [ 0 ] ) , 24 , BROWN )
 _next_gap = 15
 if int ( skill . level ) == 0 :
  _segment ( self , "level" , strings . GT_LEFTBRACKETS + strings . GT_UNSTUDY + strings . GT_RIGHTBRACKETS , 20 , ProfilePageSkin . MUTED )
 else :
  _segment ( self , "level_caption" , strings . GT_LEVEL , 20 , BROWN )
  _next_gap = 5
  _segment ( self , "level" , str ( int ( skill . level ) ) , 20 , Color . WHITE )
 _newline ( )
 _next_gap = 5
 _segment ( self , "maximum_caption" , strings . GT_MAXLEVEL , 20 , BROWN )
 _next_gap = 5
 _segment ( self , "maximum" , str ( int ( values [ 3 ] ) ) , 20 , Color . WHITE )
 _newline ( 5 )
 scroll . size = dimensions
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 page . mouse_filter = Control . MOUSE_FILTER_PASS
 scroll . add_child ( page )
 add_child ( scroll )
 _segment ( page , "description" , str ( values [ 1 ] ) , 20 , GREEN , true )
 _newline ( 5 )
 _stats ( library , int ( skill . row ) , strings , "current" )
 var next = int ( values [ 17 ] [ 1 ] )
 if next >= 0 :
  _newline ( 5 )
  _segment ( page , "next_caption" , strings . GT_NEXTLEVEL , 20 , BROWN )
  _newline ( 5 )
  _stats ( library , next , strings , "next" )
func _ready ( ) -> void :
 _layout . call_deferred ( )
func _stats ( library : LegacyLibrary , row : int , strings : Dictionary , prefix : String ) -> void :
 var values : Array = library . row ( 6 , row ) . values
 var effect = PlayerSkillEffects . description ( values )
 _segment ( page , prefix + "_consume_caption" , strings . GT_CONSUME , 20 , Color . WHITE )
 _segment ( page , prefix + "_consume" , str ( SkillRules . resource_cost ( library , row ) ) , 20 , GREEN )
 _segment ( page , prefix + "_resource" , str ( values [ 30 ] ) , 20 , Color . WHITE )
 _newline ( )
 if effect . is_empty ( ) and int ( values [ 15 ] ) > 0 :
  _segment ( page , prefix + "_damage" , "%d%%" % int ( values [ 15 ] ) , 20 , GREEN )
  _segment ( page , prefix + "_damage_caption" , strings . GT_TOTALDAMAGE , 20 , Color . WHITE )
  _newline ( )
 _segment ( page , prefix + "_cooldown" , str ( int ( values [ 13 ] ) / 40 ) , 20 , GREEN )
 _segment ( page , prefix + "_cooldown_caption" , strings . GT_CDTIME , 20 , Color . WHITE )
 _newline ( )
 if not effect . is_empty ( ) :
  _segment ( page , prefix + "_skill_effect" , effect , 20 , Color . WHITE , true )
  _newline ( )
 for link in library . row ( 6 , row ) . links :
  if int ( link [ 0 ] ) == 5 :
   _segment ( page , prefix + "_buff_%d" % int ( link [ 1 ] ) , str ( library . row ( 5 , int ( link [ 1 ] ) ) . values [ 1 ] ) , 20 , Color . WHITE , true )
   _newline ( )
func _segment ( parent : Control , key : String , value : String , font_size : int , color : Color , wrap : bool = false ) -> void :
 var item = LegacyWikiLabel . new ( )
 item . configure ( value , font_size , color , size . x )
 if wrap : item . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 parent . add_child ( item )
 labels [ key ] = item
 if _row . is_empty ( ) :
  _row = { "parent" : parent , "items" : [ ] , "gap" : 0.0 }
  _rows . append ( _row )
 _row . items . append ( { "label" : item , "wrap" : wrap , "gap" : _next_gap } )
 _row_parent = parent
 _next_gap = 0
func _newline ( extra : float = 0 ) -> void :
 if _row . is_empty ( ) :
  _rows . append ( { "parent" : _row_parent , "items" : [ ] , "gap" : extra } )
 else :
  _row . gap = extra
 _row = { }
 _next_gap = 0
func _layout ( ) -> void :
 var header_y : float = 0
 var body_y : float = 0
 for row in _rows :
  var y = header_y if row . parent == self else body_y
  var x : float = 0
  var line_height : float = 0
  for entry in row . items :
   var item : LegacyWikiLabel = entry . label
   x += float ( entry . gap )
   var width = item . get_theme_font ( "font" ) . get_string_size ( item . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , item . legacy_font_size ) . x
   if not entry . wrap and x > 0 and x + width > size . x :
    y += line_height
    x = 0
    line_height = 0
   item . position = Vector2 ( x , y )
   item . size . x = size . x - x if entry . wrap else width
   line_height = maxf ( line_height , item . measure ( ) )
   x += item . size . x
  y += line_height + float ( row . gap )
  if row . parent == self : header_y = y
  else : body_y = y
 scroll . position . y = header_y
 scroll . size = Vector2 ( size . x , size . y - header_y )
 page . custom_minimum_size = Vector2 ( size . x , body_y )
