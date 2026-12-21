class_name LegacyActor
extends Node2D
signal action_finished
signal frame_event ( event : Dictionary )
const MAX_FRAME_EXTENSION = 7
const EQUIPMENT_LIGHT_SHADER = preload ( "res://presentation/legacy_equipment_light.gdshader" )
const SPRITE_CLARITY_SHADER = preload ( "res://presentation/legacy_sprite_clarity.gdshader" )
static var _sprite_clarity_material : ShaderMaterial
static func sprite_clarity_material ( ) -> ShaderMaterial :
 if _sprite_clarity_material == null :
  _sprite_clarity_material = ShaderMaterial . new ( )
  _sprite_clarity_material . shader = SPRITE_CLARITY_SHADER
 return _sprite_clarity_material
class EquipmentDraw extends Node2D :
 var parts : Array = [ ]
 var first_part : int
 var end_part : int
 func _draw ( ) -> void :
  var snap = get_viewport ( ) . snap_2d_transforms_to_pixel
  for index in range ( first_part , end_part ) :
   var part : Array = parts [ index ]
   var region : Rect2 = part [ 1 ]
   var dimensions : Vector2 = part [ 4 ] if part . size ( ) > 4 else region . size
   var origin = - dimensions * 0.5
   if snap : origin = ( origin + Vector2 ( 0.5 , 0.5 ) ) . floor ( )
   draw_set_transform_matrix ( part [ 2 ] )
   var destination : Rect2 = part [ 5 ] if part . size ( ) > 5 else Rect2 ( origin , dimensions )
   draw_texture_rect_region ( part [ 0 ] , destination , region , part [ 3 ] , false , false )
  draw_set_transform_matrix ( Transform2D . IDENTITY )
static var _clock_jump_reported : bool = false
var library : LegacyLibrary
var animation_id : int = 23
var ui : bool = false
var skill_icon : bool = false
var allow_empty_action_frame : bool = false
var prefetch_action_art : bool = false
var defer_frame_art : bool = false
var record : Dictionary
var action : int = -1
var playable_frames : int = 0
var looped : bool = true
var playing : bool = false
var frame_id : int = -1
var cursor : int = 0
var ticks_left : float = 0.0
var frame_extension : int = 0
var elevation : float = 0.0 :
 set ( value ) :
  elevation = value
  if is_instance_valid ( _equipment_layer ) : _equipment_layer . position . y = value
var commands : Array = [ ]
var hidden_ui_parts : PackedInt32Array = [ ]
var _commands_frame : int = -1
var suits : Dictionary = { }
var _suit_frames : Dictionary = { }
var _equipment_lights : Dictionary = { }
var _equipment_materials : Dictionary = { }
var _equipment_draw_ranges : Dictionary = { }
var _equipment_layer : Node2D
var _equipment_draws : Array [ EquipmentDraw ] = [ ]
static func ground_shadow ( content : LegacyLibrary ) -> LegacyActor :
 var reference : Array = content . row ( 0 , 0 ) . values [ 2 ]
 var shadow = LegacyActor . new ( )
 shadow . configure ( content , int ( reference [ 0 ] ) , false , -1 )
 shadow . show_sequence ( int ( reference [ 1 ] ) , 0 )
 return shadow
func configure ( content : LegacyLibrary , id : int , is_ui : bool = false , initial_action : int = 0 ) -> void :
 library = content
 animation_id = id
 ui = is_ui
 material = sprite_clarity_material ( ) if not ui and not skill_icon else null
 texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR if material != null else CanvasItem . TEXTURE_FILTER_PARENT_NODE
 record = library . animation ( id , ui )
 suits . clear ( )
 _suit_frames . clear ( )
 _set_equipment_lights ( { } )
 frame_id = -1
 _commands_frame = -1
 frame_extension = 0
 action = -1
 play ( initial_action )
func play ( id : int , repeat : bool = true , restart : bool = false ) -> void :
 if id == action and playing and not restart :
  return
 if id < 0 or id >= record . action_lengths . size ( ) :
  return
 action = id
 looped = repeat
 cursor = 0
 playable_frames = LegacyLibrary . action_frame_count ( record , action , allow_empty_action_frame )
 playing = playable_frames > 0
 if playing :
  _enter_frame ( )
  if prefetch_action_art and library . prefetch_enabled :
   library . prefetch_action_atlases ( record , animation_id , action , suits )
func restore_animation ( id : int , sequence : int , repeat : bool ) -> void :
 if id >= 0 and id < record . action_lengths . size ( ) :
  action = id
  playable_frames = LegacyLibrary . action_frame_count ( record , action , allow_empty_action_frame )
  looped = repeat
 cursor = clampi ( sequence , 0 , maxi ( 0 , playable_frames - 1 ) )
 _enter_frame ( )
func _enter_frame ( ) -> void :
 var index = int ( record . action_offsets [ action ] ) / 2 + cursor
 var timeline : Array = record . timeline [ index ]
 ticks_left = maxi ( 1 , ( ( ( int ( timeline [ 0 ] ) >> 10 ) & 31 ) + frame_extension ) * 2 )
 var new_frame = int ( timeline [ 1 ] )
 if new_frame != frame_id :
  frame_id = new_frame
  if not defer_frame_art or not _equipment_lights . is_empty ( ) : _prepare_frame_art ( )
  queue_redraw ( )
 frame_event . emit ( record . timeline_event_data [ index ] )
func apply_suits ( parts : Dictionary ) -> void :
 if suits == parts : return
 suits = parts . duplicate ( )
 _suit_frames . clear ( )
 if frame_id >= 0 :
  _prepare_frame_art ( )
  queue_redraw ( )
  if playing and prefetch_action_art and library . prefetch_enabled :
   library . prefetch_action_atlases ( record , animation_id , action , suits )
func apply_equipment ( profile : Dictionary ) -> void :
 apply_suits ( EquipmentService . appearance ( library , profile ) )
 _set_equipment_lights ( EquipmentService . running_lights ( library , profile ) )
func _set_equipment_lights ( lights : Dictionary ) -> void :
 if _equipment_lights == lights : return
 _equipment_lights = lights
 _equipment_materials . clear ( )
 _equipment_draw_ranges . clear ( )
 if lights . is_empty ( ) :
  _equipment_layer . free ( )
  _equipment_layer = null
  _equipment_draws . clear ( )
 else :
  if not is_instance_valid ( _equipment_layer ) :
   _equipment_layer = Node2D . new ( )
   _equipment_layer . show_behind_parent = true
   _equipment_layer . position . y = elevation
   add_child ( _equipment_layer )
  var normal_map : Texture2D = load ( LegacyLibrary . ROOT + "equipment_light_normal.png" )
  var materials_by_color : Dictionary = { }
  for group in lights :
   var color : Color = lights [ group ]
   if not materials_by_color . has ( color ) :
    var material = ShaderMaterial . new ( )
    material . shader = EQUIPMENT_LIGHT_SHADER
    material . set_shader_parameter ( "normal_map" , normal_map )
    material . set_shader_parameter ( "light_color" , color )
    materials_by_color [ color ] = material
   _equipment_materials [ group ] = materials_by_color [ color ]
  if frame_id >= 0 : _prepare_frame_art ( )
 queue_redraw ( )
func _sync_equipment_draws ( ) -> void :
 if _equipment_lights . is_empty ( ) or frame_id < 0 : return
 if not _equipment_draw_ranges . has ( frame_id ) :
  _equipment_draw_ranges [ frame_id ] = _frame_draw_ranges ( )
 var ranges : Array = _equipment_draw_ranges [ frame_id ]
 while _equipment_draws . size ( ) < ranges . size ( ) :
  var batch = EquipmentDraw . new ( )
  _equipment_layer . add_child ( batch )
  _equipment_draws . append ( batch )
 for index in ranges . size ( ) :
  var batch = _equipment_draws [ index ]
  var region : Array = ranges [ index ]
  batch . parts = commands
  batch . first_part = region [ 0 ]
  batch . end_part = region [ 1 ]
  var draw_material = region [ 2 ] if region [ 2 ] != null else sprite_clarity_material ( )
  if batch . material != draw_material : batch . material = draw_material
  batch . show ( )
  batch . queue_redraw ( )
 for index in range ( ranges . size ( ) , _equipment_draws . size ( ) ) :
  var batch = _equipment_draws [ index ]
  if not batch . visible : continue
  batch . hide ( )
  batch . parts = [ ]
func _frame_draw_ranges ( ) -> Array :
 var ranges : Array = [ ]
 var start = int ( record . part_offsets [ frame_id ] )
 for index in commands . size ( ) :
  var packed = int ( record . parts [ start + index ] [ 0 ] )
  var handle = int ( record . module_handles [ ( packed >> 18 ) & 1023 ] )
  var group = record . graphic_ids . find ( float ( handle >> 16 ) )
  var material = _equipment_materials . get ( group )
  if ranges . is_empty ( ) or ranges . back ( ) [ 2 ] != material :
   ranges . append ( [ index , index + 1 , material ] )
  else :
   ranges . back ( ) [ 1 ] = index + 1
 return ranges
func _prepare_frame_art ( ) -> void :
 commands = _frame_commands ( )
 if ui and not hidden_ui_parts . is_empty ( ) :
  var visible_parts : Array = [ ]
  for index in commands . size ( ) :
   if not index in hidden_ui_parts : visible_parts . append ( commands [ index ] )
  commands = visible_parts
 _commands_frame = frame_id
 _sync_equipment_draws ( )
func hide_ui_parts ( indices : PackedInt32Array ) -> void :
 if not ui : return
 hidden_ui_parts = indices
 _prepare_frame_art ( )
 queue_redraw ( )
func _frame_commands ( ) -> Array :
 if suits . is_empty ( ) : return library . frame_commands ( animation_id , frame_id , ui , { } , skill_icon )
 if not _suit_frames . has ( frame_id ) :
  _suit_frames [ frame_id ] = library . frame_commands ( animation_id , frame_id , ui , suits )
 return _suit_frames [ frame_id ]
func show_sequence ( action_id : int , sequence : int ) -> void :
 if ui and animation_id == 10 and action_id == 19 :
  material = preload ( "res://presentation/red_equipment_glow.tres" ) if sequence == 7 else ( preload ( "res://presentation/pink_equipment_glow.tres" ) if sequence == 6 else null )
  self_modulate = Color . WHITE
  if sequence in [ 6 , 7 ] : sequence = 5
 if action_id < 0 or action_id >= record . action_lengths . size ( ) : return
 var length = int ( record . action_lengths [ action_id ] )
 if length == 0 : return
 action = action_id
 playable_frames = length
 cursor = clampi ( sequence , 0 , length - 1 )
 _enter_frame ( )
 playing = false
func set_frame_extension ( extension : int ) -> void :
 if extension == frame_extension : return
 if playing :
  var index = int ( record . action_offsets [ action ] ) / 2 + cursor
  var base = ( int ( record . timeline [ index ] [ 0 ] ) >> 10 ) & 31
  var difference = maxi ( 1 , ( base + extension ) * 2 ) - maxi ( 1 , ( base + frame_extension ) * 2 )
  ticks_left = maxf ( 0.0 , ticks_left + difference )
 frame_extension = extension
func advance ( ticks : float ) -> void :
 if not playing or not is_finite ( ticks ) or ticks < 0.0 :
  return
 if looped and ticks > ticks_left + 62.0 * playable_frames and not frame_event . has_connections ( ) and not action_finished . has_connections ( ) :
  if ticks > 3600.0 and not _clock_jump_reported :
   _clock_jump_reported = true
   print ( "DSXY_VISUAL_CLOCK_JUMP animation=%d action=%d ticks=%.3f" % [ animation_id , action , ticks ] )
  var start = int ( record . action_offsets [ action ] ) / 2
  var period = 0
  for index in range ( start , start + playable_frames ) :
   period += maxi ( 1 , ( ( int ( record . timeline [ index ] [ 0 ] ) >> 10 ) & 31 ) * 2 )
  ticks = ticks_left + fposmod ( fposmod ( ticks , period ) - ticks_left , period )
 ticks_left -= ticks
 while ticks_left <= 0.0 and playing :
  var overflow = ticks_left
  frame_extension = 0
  cursor += 1
  if cursor >= playable_frames :
   if looped :
    cursor = 0
    if allow_empty_action_frame and int ( record . action_lengths [ action ] ) == 0 : action_finished . emit ( )
   else :
    playing = false
    if allow_empty_action_frame and int ( record . action_lengths [ action ] ) == 0 : cursor = 0
    action_finished . emit ( )
    return
  _enter_frame ( )
  ticks_left += overflow
func current_frame_event ( ) -> Dictionary :
 if action < 0 or playable_frames <= 0 : return { }
 return record . timeline_event_data [ int ( record . action_offsets [ action ] ) / 2 + mini ( cursor , playable_frames - 1 ) ]
func _draw ( ) -> void :
 if not _equipment_lights . is_empty ( ) : return
 if defer_frame_art and _commands_frame != frame_id and frame_id >= 0 : _prepare_frame_art ( )
 var has_transform = false
 for command : Array in commands :
  var region : Rect2 = command [ 1 ]
  var transform : Transform2D = command [ 2 ]
  if elevation != 0.0 : transform . origin . y += elevation
  var dimensions : Vector2 = command [ 4 ] if command . size ( ) > 4 else region . size
  var destination : Rect2 = command [ 5 ] if command . size ( ) > 5 else Rect2 ( - dimensions * 0.5 , dimensions )
  if transform . x == Vector2 . RIGHT and transform . y == Vector2 . DOWN :
   if has_transform :
    draw_set_transform_matrix ( Transform2D . IDENTITY )
    has_transform = false
   destination . position += transform . origin
  else :
   draw_set_transform_matrix ( transform )
   has_transform = true
  draw_texture_rect_region ( command [ 0 ] , destination , region , command [ 3 ] )
 if has_transform : draw_set_transform_matrix ( Transform2D . IDENTITY )
