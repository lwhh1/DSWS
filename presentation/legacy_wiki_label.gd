class_name LegacyWikiLabel
extends Label
const LINE_HEIGHTS = { 18 : 27 , 20 : 30 , 22 : 33 , 24 : 35 , 25 : 37 , 30 : 44 }
var legacy_font_size : int
func configure ( value : String , font_size : int , color : Color , width : float ) -> void :
 legacy_font_size = font_size
 var font : Font = load ( LegacyLibrary . ROOT + "font.ttf" )
 add_theme_font_override ( "font" , font )
 add_theme_font_size_override ( "font_size" , font_size )
 add_theme_color_override ( "font_color" , color )
 add_theme_color_override ( "font_outline_color" , Color . BLACK )
 add_theme_constant_override ( "outline_size" , 1 )
 add_theme_constant_override ( "line_spacing" , int ( LINE_HEIGHTS [ font_size ] ) - int ( font . get_height ( font_size ) ) )
 mouse_filter = Control . MOUSE_FILTER_IGNORE
 size . x = width
 text = value
func measure ( ) -> float :
 custom_minimum_size . y = int ( LINE_HEIGHTS [ legacy_font_size ] ) * maxi ( 1 , get_line_count ( ) )
 size . y = custom_minimum_size . y
 return size . y
