class_name GameDisplay
extends RefCounted
const DESIGN_SIZE = Vector2 ( 1280 , 720 )
static func view_rect ( viewport : Viewport ) -> Rect2 :
 if DisplayServer . get_name ( ) == "headless" and viewport is Window and viewport . size == Vector2i ( 64 , 64 ) :
  return Rect2 ( Vector2 . ZERO , DESIGN_SIZE )
 return viewport . get_visible_rect ( )
static func safe_rect ( viewport : Viewport ) -> Rect2 :
 var view = view_rect ( viewport )
 if OS . has_feature ( "android" ) or OS . has_feature ( "ios" ) :
  var physical = Rect2 ( DisplayServer . get_display_safe_area ( ) )
  var safe = ( viewport . get_screen_transform ( ) . affine_inverse ( ) * physical ) . intersection ( view )
  if safe . size . x >= DESIGN_SIZE . x * 0.75 and safe . size . y >= DESIGN_SIZE . y * 0.75 : return safe
 return view
static func fit_interface ( control : Control ) -> void :
 var safe = safe_rect ( control . get_viewport ( ) )
 var factor = minf ( 1.0 , minf ( safe . size . x / DESIGN_SIZE . x , safe . size . y / DESIGN_SIZE . y ) )
 control . size = DESIGN_SIZE
 control . scale = Vector2 . ONE * factor
 control . position = safe . get_center ( ) - DESIGN_SIZE * factor * 0.5
static func visible_in ( control : CanvasItem ) -> Rect2 :
 return control . get_global_transform_with_canvas ( ) . affine_inverse ( ) * view_rect ( control . get_viewport ( ) )
static func cover_view ( control : Control ) -> void :
 var parent = control . get_parent ( ) as CanvasItem
 if parent == null : return
 var area = visible_in ( parent )
 control . position = area . position
 control . size = area . size
static func keep_covered ( control : Control ) -> void :
 var attach = func ( ) :
  var viewport = control . get_viewport ( )
  var layout = func ( ) :
   if is_instance_valid ( control ) and control . is_inside_tree ( ) : cover_view ( control )
  viewport . size_changed . connect ( layout , CONNECT_DEFERRED )
  control . tree_exiting . connect ( func ( ) : viewport . size_changed . disconnect ( layout ) , CONNECT_ONE_SHOT )
  layout . call ( )
 if control . is_inside_tree ( ) : attach . call ( )
 else : control . ready . connect ( attach , CONNECT_ONE_SHOT )