class_name ProfilePageSkin
extends RefCounted
const ART = LegacyLibrary . UI_ART_ROOT
const CONTROLS = ART + "controls/"
const DISPLAY_FONT = "res://assets/startup/body_font.ttf"
const INK = Color ( "f3ebd8" )
const GOLD = Color ( "ffdb96" )
const MUTED = Color ( "a7b5c9" )
static var _theme : Theme
static var _records : Array [ StyleBoxTexture ] = [ ]
static var _primary_states : Dictionary = { }
static func artwork ( parent : Control , file : String , area : Rect2 , cover : bool = false ) -> TextureRect :
 var view = TextureRect . new ( )
 view . texture = load ( ART + file + ".png" )
 view . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 view . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect . STRETCH_SCALE
 view . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 view . mouse_filter = Control . MOUSE_FILTER_IGNORE
 view . position = area . position
 view . size = area . size
 parent . add_child ( view )
 return view
static func theme ( ) -> Theme :
 if _theme != null : return _theme
 _theme = Theme . new ( )
 _theme . default_font = load ( LegacyLibrary . ROOT + "font.ttf" )
 _theme . default_font_size = 20
 for state in [ "normal" , "hover" , "pressed" , "disabled" ] :
  _theme . set_stylebox ( state , "Button" , control_style ( "jade-" + state ) )
 _theme . set_stylebox ( "hover_pressed" , "Button" , _theme . get_stylebox ( "pressed" , "Button" ) )
 var focus = control_style ( "jade-hover" )
 focus . modulate_color . a = 0.35
 _theme . set_stylebox ( "focus" , "Button" , focus )
 for key in [ "font_color" , "font_hover_color" , "font_pressed_color" , "font_hover_pressed_color" ] :
  _theme . set_color ( key , "Button" , INK )
 _theme . set_color ( "font_disabled_color" , "Button" , Color ( "8c9bad" ) )
 _theme . set_color ( "font_color" , "Label" , INK )
 return _theme
static func control_style ( file : String ) -> StyleBoxTexture :
 var box = StyleBoxTexture . new ( )
 box . texture = load ( CONTROLS + file + ".png" )
 for side in [ SIDE_LEFT , SIDE_RIGHT ] :
  box . set_content_margin ( side , 9 )
 for side in [ SIDE_TOP , SIDE_BOTTOM ] :
  box . set_content_margin ( side , 4 )
 return box
static func _primary_style ( state : String ) -> StyleBoxTexture :
 if not _primary_states . has ( state ) : _primary_states [ state ] = control_style ( "gilt-" + state )
 return _primary_states [ state ]
static func emphasize_toggle ( button : Button ) -> void :
 for state in [ "pressed" , "hover_pressed" ] :
  button . add_theme_stylebox_override ( state , _primary_style ( "normal" ) )
  button . add_theme_color_override ( "font_" + state + "_color" , Color ( "21170e" ) )
static func skin_button ( result : Button , caption : String , primary : bool = false ) -> Button :
 if result is LegacyUIButton and is_instance_valid ( result . art ) :
  result . art . hide ( )
  result . feedback = false
  for child in result . get_children ( ) :
   if child is Label and child . get_meta ( "art_title" , false ) : child . hide ( )
 result . theme = theme ( )
 result . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 result . text = caption
 result . add_theme_font_size_override ( "font_size" , 20 )
 if primary :
  for state in [ "normal" , "hover" , "pressed" ] :
   result . add_theme_stylebox_override ( state , _primary_style ( state ) )
  result . add_theme_stylebox_override ( "hover_pressed" , _primary_style ( "pressed" ) )
  for state in [ "font_color" , "font_hover_color" , "font_pressed_color" , "font_hover_pressed_color" ] :
   result . add_theme_color_override ( state , Color ( "21170e" ) )
 ArtTypography . menu ( result , 20 )
 return result
static func record ( selected : bool ) -> StyleBoxTexture :
 if _records . is_empty ( ) :
  for path in [ "record.png" , "record_selected.png" ] :
   var box = StyleBoxTexture . new ( )
   box . texture = load ( ART + path )
   for side in [ SIDE_LEFT , SIDE_RIGHT , SIDE_TOP , SIDE_BOTTOM ] : box . set_texture_margin ( side , 10 )
   _records . append ( box )
 return _records [ 1 if selected else 0 ]
static func inset ( parent : Control , area : Rect2 , layer : int = 0 , selected : bool = false ) -> Panel :
 var surface = Panel . new ( )
 surface . position = area . position
 surface . size = area . size
 surface . z_index = layer
 surface . mouse_filter = Control . MOUSE_FILTER_IGNORE
 surface . add_theme_stylebox_override ( "panel" , record ( selected ) )
 parent . add_child ( surface )
 return surface
static func button ( parent : Node , text : String , rect : Rect2 , action : Callable ) -> Button :
 var result = Button . new ( )
 result . theme = theme ( )
 result . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 result . text = text
 result . position = rect . position
 result . size = rect . size
 result . focus_mode = Control . FOCUS_NONE
 LegacyFeedback . connect_button ( result )
 result . pressed . connect ( action )
 parent . add_child ( result )
 ArtTypography . menu ( result , 20 )
 return result
static func label ( parent : Node , text : String , rect : Rect2 , font_size : int = 20 , color : Color = INK ) -> Label :
 var result = Label . new ( )
 result . theme = theme ( )
 result . add_theme_font_size_override ( "font_size" , font_size )
 result . add_theme_color_override ( "font_color" , color )
 result . mouse_filter = Control . MOUSE_FILTER_IGNORE
 parent . add_child ( result )
 result . position = rect . position
 result . size = rect . size
 result . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 result . text = text
 return result
static func heading ( parent : Control , text : String , area : Rect2 , font_size : int = 32 , layer : int = 3 ) -> Label :
 artwork ( parent , "header-rail" , area ) . z_index = layer
 var title = label ( parent , text , area , font_size , GOLD )
 title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 ArtTypography . heading ( title , font_size )
 title . z_index = layer + 1
 return title
static func page_heading ( form : LegacyForm , frame_id : int , text : String , area : Rect2 , font_size : int = 30 ) -> Label :
 var surface = artwork ( form , "panel" , form . block ( frame_id ) )
 surface . z_index = int ( form . widgets [ frame_id ] . layer )
 form . nodes [ frame_id ] = surface
 return heading ( form , text , area , font_size , surface . z_index + 1 )
