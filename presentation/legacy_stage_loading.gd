class_name LegacyStageLoading
extends Control
const TILE_SIZE = 16
const TILES_PER_ROW = 4
const RENDER_BATCH = TILES_PER_ROW * TILES_PER_ROW
var _background : TextureRect
var _shade : ColorRect
var _caption : Label
var _bar : ProgressBar
var _percentage : Label
var _status : Label
func open ( stage_name : String ) -> void :
 name = "StageLoading"
 size = GameDisplay . DESIGN_SIZE
 z_index = 1500
 mouse_filter = MOUSE_FILTER_IGNORE
 _background = ProfilePageSkin . artwork ( self , "stage-loading" , Rect2 ( Vector2 . ZERO , size ) , true )
 _shade = ColorRect . new ( )
 _shade . color = Color ( 0.01 , 0.02 , 0.05 , 0.14 )
 _shade . mouse_filter = MOUSE_FILTER_STOP
 add_child ( _shade )
 ProfilePageSkin . artwork ( self , "dialogue" , Rect2 ( 274 , 448 , 732 , 208 ) )
 _caption = ProfilePageSkin . heading ( self , stage_name , Rect2 ( 398 , 425 , 484 , 70 ) , 37 )
 _caption . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 _caption . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
 _status = ProfilePageSkin . label ( self , "" , Rect2 ( 321 , 526 , 518 , 40 ) , 23 , ProfilePageSkin . INK )
 _percentage = ProfilePageSkin . label ( self , "" , Rect2 ( 841 , 519 , 117 , 52 ) , 32 , ProfilePageSkin . GOLD )
 _percentage . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 _bar = ProgressBar . new ( )
 _bar . position = Vector2 ( 321 , 581 )
 _bar . size = Vector2 ( 637 , 14 )
 _bar . max_value = 1
 _bar . step = 0
 _bar . show_percentage = false
 _bar . mouse_filter = MOUSE_FILTER_IGNORE
 _bar . add_theme_stylebox_override ( "background" , _bar_style ( Color ( "071022" ) , Color ( "778398" ) ) )
 var fill = StyleBoxTexture . new ( )
 fill . texture = load ( ProfilePageSkin . ART + "loading-fill.png" )
 fill . set_texture_margin ( SIDE_LEFT , 7 )
 fill . set_texture_margin ( SIDE_RIGHT , 7 )
 _bar . add_theme_stylebox_override ( "fill" , fill )
 add_child ( _bar )
 set_progress ( 0.0 , "正在准备关卡" )
func _ready ( ) -> void :
 GameDisplay . keep_covered ( _background )
 GameDisplay . keep_covered ( _shade )
func _bar_style ( fill : Color , edge : Color ) -> StyleBoxFlat :
 var style = StyleBoxFlat . new ( )
 style . bg_color = fill
 style . border_color = edge
 style . set_border_width_all ( 1 )
 style . set_corner_radius_all ( 5 )
 return style
func set_progress ( value : float , status : String ) -> void :
 _bar . value = value
 _status . text = status
 _percentage . text = "%d%%" % roundi ( value * 100.0 )
func assets_read ( done : int , total : int ) -> void :
 set_progress ( 0.12 + 0.61 * float ( done ) / maxi ( 1 , total ) , "读取场景、角色与特效" )
func render_atlases ( art : Dictionary ) -> int :
 var textures : Array [ Texture2D ] = [ ]
 for resource in art . values ( ) :
  if resource is Texture2D : textures . append ( resource )
 if textures . is_empty ( ) or DisplayServer . get_name ( ) == "headless" : return 0
 var target = SubViewport . new ( )
 target . size = Vector2i . ONE * TILE_SIZE * TILES_PER_ROW
 target . disable_3d = true
 target . render_target_update_mode = SubViewport . UPDATE_DISABLED
 add_child ( target )
 var tiles : Array [ Sprite2D ] = [ ]
 for index in RENDER_BATCH :
  var tile = Sprite2D . new ( )
  @warning_ignore ( "integer_division" )
  var grid_position = Vector2 ( index % TILES_PER_ROW , index / TILES_PER_ROW )
  tile . position = ( grid_position + Vector2 ( 0.5 , 0.5 ) ) * TILE_SIZE
  target . add_child ( tile )
  tiles . append ( tile )
 for start in range ( 0 , textures . size ( ) , RENDER_BATCH ) :
  for index in RENDER_BATCH :
   var tile = tiles [ index ]
   var source = start + index
   tile . visible = source < textures . size ( )
   if not tile . visible : continue
   tile . texture = textures [ source ]
   tile . scale = Vector2 . ONE * TILE_SIZE / tile . texture . get_size ( )
  target . render_target_update_mode = SubViewport . UPDATE_ONCE
  await RenderingServer . frame_post_draw
  set_progress ( 0.73 + 0.21 * float ( mini ( start + RENDER_BATCH , textures . size ( ) ) ) / textures . size ( ) , "预绘制人物与战斗特效" )
  await get_tree ( ) . process_frame
 target . queue_free ( )
 return textures . size ( )
