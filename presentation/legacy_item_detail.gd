class_name LegacyItemDetail
extends LegacyForm
signal closed
signal operation_requested ( operation : String , entry : Dictionary )
var entry : Dictionary
var operations : Dictionary = { }
var description : RichTextLabel
var item_wiki : LegacySundryWiki
var equipment_wiki : LegacyEquipmentWiki
func open ( content : LegacyLibrary , selected : Dictionary , profile : Dictionary , service : EquipmentService , read_only : bool = false , context_actions : Array = [ ] ) -> void :
 configure ( content , 10 )
 entry = selected
 z_index = 300
 image ( 65 ) . mouse_filter = Control . MOUSE_FILTER_STOP
 button ( 72 , func ( ) : closed . emit ( ) )
 construction_section ( "frame" )
 if int ( entry . table ) == 1 :
  item_wiki = LegacySundryWiki . new ( )
  item_wiki . configure ( library , int ( entry . item ) , block ( 71 ) . size )
  item_wiki . position = block ( 71 ) . position
  item_wiki . z_index = int ( widgets [ 71 ] . layer )
  add_child ( item_wiki )
  if not read_only :
   if InventoryService . can_compose_gem ( library , int ( entry . item ) ) :
    _add_operations ( [ [ 68 , "compose" ] ] )
   elif InventoryService . can_sell_item ( library , int ( entry . item ) ) :
    _add_operations ( [ [ 69 , "sell" ] ] )
  _add_operations ( context_actions )
  move_child ( nodes [ 72 ] , get_child_count ( ) - 1 )
  return
 if int ( entry . table ) == 2 :
  equipment_wiki = LegacyEquipmentWiki . new ( )
  var instance : Dictionary = entry . instance if entry . has ( "instance" ) else service . instance ( int ( entry . uid ) , str ( entry . get ( "container" , "bag" ) ) )
  equipment_wiki . configure ( library , instance , profile , block ( 71 ) . size )
  construction_components [ "wiki" ] = equipment_wiki . construction_metrics
  construction_section ( "equipment_wiki" )
  equipment_wiki . position = block ( 71 ) . position
  equipment_wiki . z_index = int ( widgets [ 71 ] . layer )
  add_child ( equipment_wiki )
  if not read_only :
   _add_operations ( [ [ 67 , "unequip" ] ] if service . is_equipped ( int ( entry . uid ) ) else [ [ 66 , "equip" ] , [ 69 , "sell" ] , [ 70 , "resolve" ] ] )
  _add_operations ( context_actions )
  move_child ( nodes [ 72 ] , get_child_count ( ) - 1 )
  return
 description = RichTextLabel . new ( )
 description . position = block ( 71 ) . position
 description . size = block ( 71 ) . size
 description . z_index = int ( widgets [ 71 ] . layer )
 description . bbcode_enabled = true
 description . get_v_scroll_bar ( ) . modulate . a = 0
 description . add_theme_font_override ( "normal_font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
 description . add_theme_font_size_override ( "normal_font_size" , 24 )
 add_child ( description )
 var values : Array = library . row ( int ( entry . table ) , int ( entry . item ) ) . values
 var lines : PackedStringArray = [ str ( values [ 0 ] ) ]
 if values . size ( ) > 1 and values [ 1 ] is String : lines . append ( LegacyWiki . text ( str ( values [ 1 ] ) ) )
 lines . append ( "数量: %d" % int ( entry . quantity ) )
 description . text = "\n" . join ( lines )
 move_child ( nodes [ 72 ] , get_child_count ( ) - 1 )
func place_at_original_center ( ) -> void :
 var anchor : Dictionary = library . read_json ( "ui/forms.json" ) . forms [ 47 ] . widgets [ 8 ]
 var offset = Vector2 ( anchor . x , anchor . y ) - block ( 65 ) . position
 for child : Control in get_children ( ) :
  child . position += offset
func _add_operations ( actions : Array ) -> void :
 for index in actions . size ( ) :
  var action : String = actions [ index ] [ 1 ]
  var node = button ( int ( actions [ index ] [ 0 ] ) , func ( ) : operation_requested . emit ( action , entry ) )
  node . position = Vector2 ( block ( 65 ) . position . x + block ( 65 ) . size . x / actions . size ( ) * ( index + 0.5 ) - node . size . x * 0.5 , block ( 66 ) . position . y )
  operations [ action ] = node
