class_name LegacyGemCompose
extends LegacyForm
signal closed
signal confirmed
var plan : Dictionary
var available_label : Label
var required_label : Label
var accept_button : LegacyUIButton
var cancel_button : LegacyUIButton
var submitted : bool = false
func open ( content : LegacyLibrary , preview : Dictionary ) -> void :
 configure ( content , 35 )
 plan = preview . duplicate ( true )
 mouse_filter = Control . MOUSE_FILTER_STOP
 z_index = 500
 image ( 1 )
 image ( 4 , true )
 ArtTypography . heading ( label ( 10 , library . read_json ( "ui/strings.json" ) . GT_COMPOSE_GET , 32 , HORIZONTAL_ALIGNMENT_CENTER ) , 32 )
 for pair in [ [ 2 , 5 , int ( plan . item ) ] , [ 3 , 6 , int ( plan . result ) ] ] :
  var quality = item_quality ( 1 , pair [ 2 ] )
  var cell = image ( pair [ 0 ] , false , quality )
  var art = item_icon ( 1 , pair [ 2 ] , cell . position + cell . size * 0.5 )
  if art != null : art . z_index = cell . z_index + 1
  var caption = label ( pair [ 1 ] , str ( library . row ( 1 , pair [ 2 ] ) . values [ 0 ] ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
  caption . add_theme_color_override ( "font_color" , LegacySundryWiki . QUALITY_COLORS [ quality ] )
 available_label = label ( 13 , "%d/" % int ( plan . available ) , 20 , HORIZONTAL_ALIGNMENT_RIGHT )
 available_label . add_theme_color_override ( "font_color" , Color ( "0ed600" ) if plan . available >= plan . required else Color . RED )
 required_label = label ( 14 , str ( int ( plan . required ) ) , 20 , HORIZONTAL_ALIGNMENT_LEFT )
 var measured = available_label . get_theme_font ( "font" ) . get_string_size ( available_label . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , 20 ) . x
 if measured > available_label . size . x :
  available_label . position . x -= measured - available_label . size . x
  available_label . size . x = measured
 accept_button = button ( 7 , func ( ) :
  if submitted : return
  submitted = true
  accept_button . disabled = true
  confirmed . emit ( ) )
 cancel_button = button ( 12 , func ( ) : closed . emit ( ) )
func _ready ( ) -> void :
 super . _ready ( )
 print ( "DSXY_GEM_COMPOSE " + JSON . stringify ( plan ) )
