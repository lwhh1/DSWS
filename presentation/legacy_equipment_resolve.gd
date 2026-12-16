class_name LegacyEquipmentResolve
extends LegacyForm
signal closed
signal confirmed
var rewards : Array = [ ]
var material_cells : Array [ LegacyUIButton ] = [ ]
var material_names : Array [ Label ] = [ ]
var material_quantities : Array [ Label ] = [ ]
func open ( content : LegacyLibrary , plan : Array ) -> void :
 configure ( content , 49 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 z_index = 500
 rewards = plan . duplicate ( true )
 image ( 1 )
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 ArtTypography . heading ( label ( 12 , strings . GT_RESOLVE_GET , 32 , HORIZONTAL_ALIGNMENT_CENTER ) , 32 )
 for index in rewards . size ( ) :
  var reward : Dictionary = rewards [ index ]
  var cell = image ( 2 )
  cell . position . x = block ( 1 ) . position . x + ( index + 0.5 ) * block ( 1 ) . size . x / rewards . size ( ) - cell . size . x * 0.5
  var icon = item_icon ( int ( reward . table ) , int ( reward . item ) , cell . position + cell . size * 0.5 )
  if icon != null : icon . z_index = cell . z_index + 1
  var caption = label ( 8 , str ( library . row ( int ( reward . table ) , int ( reward . item ) ) . values [ 0 ] ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
  caption . position = cell . position + block ( 8 ) . position - block ( 4 ) . position
  var quantity = label ( 15 , str ( int ( reward . quantity ) ) , 20 , HORIZONTAL_ALIGNMENT_RIGHT )
  quantity . position = cell . position + block ( 15 ) . position - block ( 4 ) . position
  material_cells . append ( cell )
  material_names . append ( caption )
  material_quantities . append ( quantity )
 button ( 9 , func ( ) : confirmed . emit ( ) )
 button ( 14 , func ( ) : closed . emit ( ) )
