class_name LegacyForm
extends Control
var library : LegacyLibrary
var form_id : int
var widgets : Array
var nodes : Dictionary = { }
static var number_font : FontFile
var _construction_started : int = 0
var _construction_mark : int = 0
var _construction_loads : Dictionary = { }
var construction_sections : Array [ Dictionary ] = [ ]
var construction_profile : Dictionary = { }
var construction_components : Dictionary = { }
class VisualTweenLoop extends Node :
 var tween : Tween
 var period : float
 func _init ( animation : Tween , duration : float ) -> void :
  tween = animation
  period = duration
 func _process ( delta : float ) -> void :
  if is_finite ( delta ) and delta >= 0.0 :
   tween . custom_step ( fposmod ( delta , period ) if delta > period else delta )
func visual_tween_loop ( period : float ) -> Tween :
 var tween = create_tween ( ) . set_loops ( )
 tween . pause ( )
 add_child ( VisualTweenLoop . new ( tween , period ) )
 return tween
func configure ( content : LegacyLibrary , id : int ) -> void :
 _construction_started = Time . get_ticks_usec ( )
 _construction_mark = _construction_started
 _construction_loads = content . loading_totals . duplicate ( )
 construction_sections . clear ( )
 construction_profile . clear ( )
 construction_components . clear ( )
 library = content
 form_id = id
 widgets = library . read_json ( "ui/forms.json" ) . forms [ id ] . widgets
 size = Vector2 ( 1280 , 720 )
 mouse_filter = Control . MOUSE_FILTER_IGNORE
func _ready ( ) -> void :
 if _construction_started > 0 :
  _capture_construction ( )
  PresentationTiming . observe ( self , get_script ( ) . get_global_name ( ) , _construction_started , form_id , construction_profile )
func _capture_construction ( ) -> void :
 construction_section ( "attach" )
 var loads : Dictionary = { }
 for key in _construction_loads : loads [ key ] = library . loading_totals [ key ] - _construction_loads [ key ]
 construction_profile = { "sections" : construction_sections . duplicate ( true ) , "loads" : loads , "components" : construction_components }
func construction_section ( label : String ) -> void :
 if _construction_mark == 0 or not construction_profile . is_empty ( ) : return
 var now = Time . get_ticks_usec ( )
 construction_sections . append ( { "name" : label , "ms" : snappedf ( ( now - _construction_mark ) / 1000.0 , 0.001 ) } )
 _construction_mark = now
func block ( id : int ) -> Rect2 :
 var w : Dictionary = widgets [ id ]
 return Rect2 ( w . x , w . y , w . width , w . height )
func geometry ( id : int ) -> Array :
 var rect = block ( id )
 return [ rect . position . x , rect . position . y , rect . size . x , rect . size . y ]
static func loading_cover ( parent : Control , text : String ) -> ColorRect :
 var cover = ColorRect . new ( )
 cover . color = Color ( 0.02 , 0.035 , 0.065 , 0.85 )
 cover . size = Vector2 ( 1280 , 720 )
 cover . z_index = 1500
 cover . mouse_filter = Control . MOUSE_FILTER_STOP
 parent . add_child ( cover )
 var caption = ProfilePageSkin . label ( cover , text , Rect2 ( 400 , 324 , 480 , 72 ) , 26 , ProfilePageSkin . GOLD )
 caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 var relayout = func ( ) :
  if not is_instance_valid ( cover ) : return
  GameDisplay . cover_view ( cover )
  caption . position = ( cover . size - caption . size ) * 0.5
 var viewport = parent . get_viewport ( )
 viewport . size_changed . connect ( relayout )
 cover . tree_exiting . connect ( func ( ) : viewport . size_changed . disconnect ( relayout ) , CONNECT_ONE_SHOT )
 relayout . call ( )
 return cover
func add_original_backdrop ( ) -> ColorRect :
 var backdrop = ColorRect . new ( )
 backdrop . size = size
 backdrop . color = Color8 ( 33 , 33 , 33 , 0 )
 backdrop . mouse_filter = Control . MOUSE_FILTER_IGNORE
 backdrop . ready . connect ( func ( ) : backdrop . create_tween ( ) . tween_property ( backdrop , "color:a" , 200.0 / 255.0 , 0.1 ) , CONNECT_ONE_SHOT )
 add_child ( backdrop )
 GameDisplay . keep_covered ( backdrop )
 return backdrop
func image ( id : int , animated : bool = false , sequence : int = 0 ) -> LegacyUIButton :
 var node = LegacyUIButton . new ( )
 node . name = "Form%d_Widget%d" % [ form_id , id ]
 node . configure ( library , widgets [ id ] , animated , sequence )
 node . mouse_filter = Control . MOUSE_FILTER_IGNORE
 node . feedback = false
 add_child ( node )
 nodes [ id ] = node
 ArtTypography . decorate_form_image ( node , form_id , id )
 return node
func button ( id : int , action : Callable , animated : bool = false , multi : bool = false ) -> LegacyUIButton :
 var node = image ( id , animated )
 node . feedback = true
 node . multi_touch = multi
 node . mouse_filter = Control . MOUSE_FILTER_IGNORE if multi else Control . MOUSE_FILTER_STOP
 if not multi : LegacyFeedback . connect_button ( node )
 node . pressed . connect ( action )
 return node
func label ( id : int , text : String , font_size : int = 22 , alignment : HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT ) -> Label :
 var started = Time . get_ticks_usec ( )
 var rect = block ( id )
 var node = Label . new ( )
 node . position = rect . position
 node . size = rect . size
 node . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 node . horizontal_alignment = alignment
 node . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
 node . add_theme_font_size_override ( "font_size" , font_size )
 node . add_theme_color_override ( "font_color" , ProfilePageSkin . INK )
 node . add_theme_color_override ( "font_shadow_color" , Color ( "070e19" ) )
 node . add_theme_constant_override ( "shadow_offset_x" , 1 )
 node . add_theme_constant_override ( "shadow_offset_y" , 1 )
 node . mouse_filter = Control . MOUSE_FILTER_IGNORE
 node . z_index = int ( widgets [ id ] . layer )
 add_child ( node )
 node . text = text
 nodes [ id ] = node
 if construction_profile . is_empty ( ) :
  if not construction_components . has ( "label_configure_usec" ) : construction_components . label_configure_usec = { }
  var metrics : Dictionary = construction_components . label_configure_usec
  metrics [ font_size ] = int ( metrics . get ( font_size , 0 ) ) + Time . get_ticks_usec ( ) - started
 return node
func bitmap_label ( id : int , text : String ) -> Label :
 if number_font == null :
  number_font = load ( LegacyLibrary . ROOT + "fonts/NumDamage.fnt" ) . duplicate ( )
  number_font . fixed_size_scale_mode = TextServer . FIXED_SIZE_SCALE_ENABLED
 var node = label ( id , "" , int ( block ( id ) . size . y ) , HORIZONTAL_ALIGNMENT_CENTER )
 node . add_theme_font_override ( "font" , number_font )
 node . add_theme_color_override ( "font_shadow_color" , Color . TRANSPARENT )
 node . text = text
 return node
func item_icon ( table : int , item : int , point : Vector2 , parent : Node = self ) -> LegacyActor :
 var column : int = { 1 : 4 , 2 : 7 , 6 : 11 , 14 : 2 } . get ( table , -1 )
 if column < 0 : return null
 var reference : Array = library . row ( table , item ) . values [ column ]
 if int ( reference [ 0 ] ) < 0 : return null
 var icon = LegacyActor . new ( )
 icon . skill_icon = table == 6
 icon . configure ( library , int ( reference [ 0 ] ) , false , -1 )
 icon . show_sequence ( int ( reference [ 1 ] ) , 0 )
 EquipmentIconStyle . apply ( icon , library , table , item )
 icon . position = point
 icon . z_index = 20
 parent . add_child ( icon )
 return icon
func item_quality ( table : int , item : int ) -> int :
 var column : int = { 1 : 5 , 2 : 2 , 14 : 7 } . get ( table , -1 )
 return int ( library . row ( table , item ) . values [ column ] ) if column >= 0 else 0
