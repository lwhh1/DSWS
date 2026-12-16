class_name ImperialPageSkin
extends RefCounted
const ART = "res://assets/ui_art/imperial/"
const GOLD = Color ( "f3d69c" )
const INK = Color ( "efe6d0" )
const MUTED = Color ( "9db3b5" )
const ROSE = Color ( "f1bad6" )
static var styles : Dictionary = { }
static func style ( file : String ) -> StyleBoxTexture :
 if styles . has ( file ) : return styles [ file ]
 var result = StyleBoxTexture . new ( )
 result . texture = load ( ART + file + ".svg" )
 for side in [ SIDE_LEFT , SIDE_RIGHT ] : result . set_texture_margin ( side , 30 )
 for side in [ SIDE_TOP , SIDE_BOTTOM ] : result . set_texture_margin ( side , 12 )
 for side in [ SIDE_LEFT , SIDE_RIGHT ] : result . set_content_margin ( side , 18 )
 if file == "button-close" :
  for side in [ SIDE_LEFT , SIDE_RIGHT , SIDE_TOP , SIDE_BOTTOM ] :
   result . set_texture_margin ( side , 8 )
   result . set_content_margin ( side , 7 )
 for side in [ SIDE_TOP , SIDE_BOTTOM ] : result . set_content_margin ( side , 4 )
 styles [ file ] = result
 return result
static func picture ( parent : Control , file : String , area : Rect2 , layer : int = 0 ) -> TextureRect :
 var result = TextureRect . new ( )
 result . texture = load ( ART + file )
 result . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 result . stretch_mode = TextureRect . STRETCH_SCALE
 result . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 result . mouse_filter = Control . MOUSE_FILTER_IGNORE
 result . position = area . position
 result . size = area . size
 result . z_index = layer
 parent . add_child ( result )
 return result
static func label ( parent : Node , text : String , area : Rect2 , font_size : int = 20 ,
  color : Color = INK , centered : bool = false ) -> Label :
 var result = ProfilePageSkin . label ( parent , text , area , font_size , color )
 result . z_index = 20
 if centered : result . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 return result
static func title ( parent : Node , text : String , area : Rect2 , font_size : int = 34 ,
  centered : bool = false ) -> Label :
 var result = label ( parent , text , area , font_size , GOLD , centered )
 ArtTypography . heading ( result , font_size )
 return result
static func shell ( parent : Control , heading : String , subtitle : String ) -> void :
 var shade = ColorRect . new ( )
 shade . color = Color ( "07101a" )
 shade . size = Vector2 ( 1280 , 720 )
 shade . mouse_filter = Control . MOUSE_FILTER_STOP
 parent . add_child ( shade )
 picture ( parent , "backplate.png" , Rect2 ( 20 , 10 , 1240 , 700 ) , 1 )
 title ( parent , heading , Rect2 ( 88 , 40 , 370 , 49 ) )
 label ( parent , subtitle , Rect2 ( 91 , 87 , 430 , 22 ) , 16 , Color ( "bec8bd" ) )
static func decorate_button ( button : Button , primary : bool = false , toggle : bool = false ) -> void :
 if button is LegacyUIButton and is_instance_valid ( button . art ) :
  button . art . hide ( )
  button . feedback = false
 button . theme = ProfilePageSkin . theme ( )
 button . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 button . add_theme_font_size_override ( "font_size" , 21 )
 for state in [ "normal" , "hover" , "pressed" , "hover_pressed" , "disabled" ] :
  var file = "button-disabled"
  if state != "disabled" :
   var base = "button-gold" if primary or ( toggle and state in [ "pressed" , "hover_pressed" ] ) else "button-jade"
   file = base + ( "-hover" if state == "hover" else ( "-pressed" if state == "pressed" and not toggle else "" ) )
  if button . text == "×" : file = "button-close"
  button . add_theme_stylebox_override ( state , style ( file ) )
  var color = Color ( "281b10" ) if primary or ( toggle and state in [ "pressed" , "hover_pressed" ] ) else GOLD
  button . add_theme_color_override ( "font_" + state + "_color" , MUTED if state == "disabled" else color )
 button . add_theme_color_override ( "font_color" , Color ( "281b10" ) if primary else GOLD )
 button . add_theme_stylebox_override ( "focus" , StyleBoxEmpty . new ( ) )
 ArtTypography . menu ( button , 21 )
static func button ( parent : Node , caption : String , area : Rect2 , action : Callable ,
  primary : bool = false , toggle : bool = false ) -> Button :
 var result = Button . new ( )
 result . text = caption
 result . position = area . position
 result . size = area . size
 result . focus_mode = Control . FOCUS_NONE
 result . toggle_mode = toggle
 result . z_index = 30
 decorate_button ( result , primary , toggle )
 LegacyFeedback . connect_button ( result )
 result . pressed . connect ( action )
 parent . add_child ( result )
 return result
static func rule ( parent : Node , area : Rect2 , color : Color = Color ( "746444" ) ) -> ColorRect :
 var result = ColorRect . new ( )
 result . position = area . position
 result . size = area . size
 result . color = color
 result . mouse_filter = Control . MOUSE_FILTER_IGNORE
 result . z_index = 10
 parent . add_child ( result )
 return result
static func section ( parent : Node , text : String , area : Rect2 ) -> void :
 title ( parent , text , area , 24 )
 rule ( parent , Rect2 ( area . position + Vector2 ( 0 , area . size . y + 2 ) , Vector2 ( area . size . x , 1 ) ) )
static func check_icon ( box : CheckBox ) -> void :
 box . theme = Theme . new ( )
 for state in [ "checked" , "checked_disabled" ] : box . add_theme_icon_override ( state , load ( ART + "check-on.svg" ) )
 for state in [ "unchecked" , "unchecked_disabled" ] : box . add_theme_icon_override ( state , load ( ART + "check-off.svg" ) )
 for state in [ "normal" , "hover" , "pressed" , "hover_pressed" , "disabled" , "focus" ] :
  box . add_theme_stylebox_override ( state , StyleBoxEmpty . new ( ) )
 box . add_theme_constant_override ( "h_separation" , 0 )
 box . custom_minimum_size = Vector2 ( 32 , 32 )
static func seal ( parent : Control , area : Rect2 , text : String = "" ) -> TextureRect :
 var result = picture ( parent , "seal.svg" , area , 10 )
 if not text . is_empty ( ) : title ( result , text , Rect2 ( Vector2 . ZERO , area . size ) , int ( area . size . y * 0.35 ) , true ) . z_index = 1
 return result
static func panel ( parent : Control , area : Rect2 , layer : int = 4 ) -> Panel :
 var result = Panel . new ( )
 result . position = area . position
 result . size = area . size
 result . mouse_filter = Control . MOUSE_FILTER_IGNORE
 result . z_index = layer
 result . add_theme_stylebox_override ( "panel" , style ( "affix-normal" ) )
 parent . add_child ( result )
 return result
static func equipment_frame ( parent : Control , heading : String , subtitle : String , equipment_heading : String ) -> void :
 shell ( parent , heading , subtitle )
 picture ( parent , "card.png" , Rect2 ( 66 , 181 , 244 , 385 ) , 3 )
 picture ( parent , "card.png" , Rect2 ( 894 , 181 , 318 , 385 ) , 3 )
 title ( parent , equipment_heading , Rect2 ( 84 , 232 , 208 , 33 ) , 23 , true )
 seal ( parent , Rect2 ( 111 , 268 , 152 , 152 ) )
 panel ( parent , Rect2 ( 76 , 576 , 1128 , 99 ) )
 label ( parent , "拖动浏览" , Rect2 ( 934 , 526 , 70 , 24 ) , 14 , MUTED )
static func equipment_navigation ( side : LegacyForm , selected : String , action : Callable ) -> void :
 var keys = [ "strengthen" , "mount" , "refine" , "reforge" ]
 for index in keys . size ( ) :
  var key : String = keys [ index ]
  side . nodes [ 4 + index ] = button ( side , [ "装备强化" , "宝石镶嵌" , "装备精炼" , "装备重铸" ] [ index ] , Rect2 ( 79 + 150 * index , 131 , 138 , 38 ) , func ( ) :
   if key != selected : action . call ( key ) , key == selected )
static func inventory_geometry ( form : LegacyForm ) -> void :
 form . widgets = form . widgets . duplicate ( true )
 form . widgets [ 2 ] . merge ( { "x" : 914 , "y" : 246 , "width" : 278 , "height" : 272 } , true )
 form . widgets [ 13 ] . merge ( { "x" : 917 , "y" : 249 } , true )
 form . widgets [ 18 ] . merge ( { "x" : 1009 , "y" : 249 } , true )
 form . widgets [ 15 ] . merge ( { "x" : 917 , "y" : 341 } , true )
 form . widgets [ 35 ] . merge ( { "width" : 84 , "height" : 84 } , true )
static func equipment_tabs ( parent : Control , captions : Array , action : Callable ) -> Array [ Button ] :
 var result : Array [ Button ] = [ ]
 for index in 2 :
  result . append ( button ( parent , captions [ index ] , Rect2 ( 913 + 140 * index , 204 , 136 , 38 ) , func ( ) : action . call ( index ) , false , true ) )
 return result
static func item_slot ( cell : LegacyUIButton , medallion : bool = false ) -> void :
 if is_instance_valid ( cell . art ) : cell . art . hide ( )
 for state in [ "normal" , "hover" , "pressed" , "disabled" ] :
  cell . add_theme_stylebox_override ( state , StyleBoxEmpty . new ( ) if medallion else style ( "slot" ) )
 cell . add_theme_stylebox_override ( "focus" , StyleBoxEmpty . new ( ) )
static func fitted_text ( label_node : Label , text : String , area : Rect2 , preferred_size : int = 18 ) -> void :
 label_node . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 label_node . position = area . position
 var font = label_node . get_theme_font ( "font" )
 var font_size = preferred_size
 while font_size > 16 and font . get_multiline_string_size ( text , HORIZONTAL_ALIGNMENT_LEFT , area . size . x , font_size ) . y > area . size . y :
  font_size -= 1
 label_node . add_theme_font_size_override ( "font_size" , font_size )
 label_node . text = text
 label_node . size = area . size
