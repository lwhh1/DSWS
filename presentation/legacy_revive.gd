class_name LegacyRevive
extends LegacyForm
signal revive_requested
signal decline_requested
func open ( content : LegacyLibrary , profile : Dictionary ) -> void :
 configure ( content , 50 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 image ( 1 )
 ArtTypography . heading ( label ( 4 , strings . GT_HERORELIVE , 30 , HORIZONTAL_ALIGNMENT_CENTER ) , 30 )
 label ( 5 , strings . GT_RELIVEREWARD , 24 , HORIZONTAL_ALIGNMENT_CENTER )
 var rewards = ReviveRules . rewards ( library )
 for index in rewards . size ( ) :
  var good : Dictionary = rewards [ index ]
  image ( 8 + index )
  item_icon ( int ( good . table ) , int ( good . item ) , block ( 8 + index ) . get_center ( ) )
  label ( 11 + index , str ( good . quantity ) , 22 , HORIZONTAL_ALIGNMENT_RIGHT ) . z_index = 25
 image ( 7 )
 button ( 2 , revive_requested . emit )
 button ( 3 , decline_requested . emit )
 var cost = ReviveRules . price ( library , profile )
 bitmap_label ( 6 , str ( cost ) )
 construction_components [ "price" ] = cost
 construction_components [ "revive_count" ] = int ( profile . get ( "revive_count" , 0 ) )
