class_name LegacyHelp
extends LegacyForm
signal closed
const TEXT_WRAP_INSET = 20.0
var categories : Array [ LegacyUIButton ] = [ ]
var description = ScrollContainer . new ( )
var description_page = Control . new ( )
var _line_breaks = RegEx . new ( )
func open ( content : LegacyLibrary ) -> void :
 configure ( content , 59 )
 image ( 1 )
 button ( 4 , func ( ) : closed . emit ( ) )
 description . position = block ( 3 ) . position
 description . size = block ( 3 ) . size
 description . z_index = 3
 description . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 description . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 description_page . mouse_filter = Control . MOUSE_FILTER_PASS
 description . add_child ( description_page )
 add_child ( description )
 _line_breaks . compile ( "\\[absLF\\s*\\]|\\[LF<height:(\\d+)>\\]" )
 var scroll = ScrollContainer . new ( )
 scroll . position = block ( 5 ) . position
 scroll . size = block ( 5 ) . size
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . z_index = 5
 add_child ( scroll )
 var items = Control . new ( )
 items . mouse_filter = Control . MOUSE_FILTER_PASS
 var rows : Array = library . tables [ 37 ] . rows
 items . custom_minimum_size = Vector2 ( block ( 5 ) . size . x , rows . size ( ) * ( block ( 2 ) . size . y + 10 ) )
 scroll . add_child ( items )
 for index in rows . size ( ) :
  var row : Dictionary = rows [ rows . size ( ) - 1 - index ]
  var item = button ( 2 , _select . bind ( index ) )
  item . feedback = false
  item . mouse_filter = Control . MOUSE_FILTER_PASS
  item . position = Vector2 ( block ( 2 ) . position . x - block ( 5 ) . position . x , index * ( block ( 2 ) . size . y + 10 ) )
  item . reparent ( items , false )
  categories . append ( item )
  var title = label ( 2 , str ( row . values [ 1 ] ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
  title . position = Vector2 ( 0 , 3 )
  title . reparent ( item , false )
  ArtTypography . heading ( title , 22 )
func _ready ( ) -> void :
 _select ( 0 )
 super . _ready ( )
func _select ( index : int ) -> void :
 for i in categories . size ( ) : categories [ i ] . art . visible = i == index
 var rows : Array = library . tables [ 37 ] . rows
 var row : Dictionary = rows [ rows . size ( ) - 1 - index ]
 var source : String = row . values [ 0 ]
 if int ( row . id ) == 0 :
  source += "[LF<height:10>][靠近掉落物，按普攻键拾取。][absLF ]"
 for child in description_page . get_children ( ) : child . free ( )
 var cursor = 0
 var y : float = 1.0
 for token in _line_breaks . search_all ( source ) :
  y = _add_paragraph ( source . substr ( cursor , token . get_start ( ) - cursor ) , y )
  y += token . get_string ( 1 ) . to_int ( )
  cursor = token . get_end ( )
 y = _add_paragraph ( source . substr ( cursor ) , y )
 description_page . custom_minimum_size = Vector2 ( description . size . x , y )
 description . scroll_vertical = 0
func _add_paragraph ( source : String , y : float ) -> float :
 if source . is_empty ( ) : return y
 var paragraph = LegacyWikiLabel . new ( )
 paragraph . autowrap_mode = TextServer . AUTOWRAP_ARBITRARY
 paragraph . configure ( LegacyWiki . text ( source ) , 20 , Color . WHITE , description . size . x - TEXT_WRAP_INSET )
 paragraph . position = Vector2 ( 1 , y )
 description_page . add_child ( paragraph )
 return y + paragraph . measure ( )
