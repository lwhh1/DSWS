class_name LegacyMap
extends Node2D
const TERRAIN_COLUMNS_PER_BATCH = 8
const ART_MARGIN = Vector2 ( 64 , 32 )
class DrawBatch extends Node2D :
 var commands : Array
 func _draw ( ) -> void :
  LegacyMap . paint ( self , commands )
var data : Dictionary
var content : LegacyLibrary
var commands : Array = [ ]
var pixel_size : Vector2
var artwork_path : String = ""
var use_redrawn_art : bool = true
var uses_tile_collision : bool = false
var _projectile_edges : Dictionary = { }
var _walkable_columns : Dictionary = { }
var partition_terrain : bool = true
func clear ( ) -> void :
 for batch in get_children ( ) :
  batch . free ( )
 commands . clear ( )
 artwork_path = ""
 _projectile_edges . clear ( )
 _walkable_columns . clear ( )
 uses_tile_collision = false
 queue_redraw ( )
func configure ( library : LegacyLibrary , id : int , build_draw_commands : bool = true , scene_overrides : Dictionary = { } ) -> void :
 clear ( )
 content = library
 data = scene_overrides . get ( "map_data" , library . read_json ( "maps/%d.json" % id ) )
 var tw = int ( data . tile_width )
 var th = int ( data . tile_height )
 var width = int ( data . width )
 pixel_size = Vector2 ( width * tw , int ( data . height ) * th )
 if not build_draw_commands : return
 if use_redrawn_art : artwork_path = str ( scene_overrides . get ( "artwork_path" , library . room_art_path ( id ) ) )
 if not artwork_path . is_empty ( ) :
  var texture = library . map_art_texture ( artwork_path )
  var destination = Rect2 ( Vector2 . ZERO , Vector2 ( pixel_size . x , 720.0 ) ) if id == 2 else Rect2 ( - ART_MARGIN , pixel_size + ART_MARGIN * 2.0 )
  commands . append ( [ texture , Rect2 ( Vector2 . ZERO , texture . get_size ( ) ) , Transform2D . IDENTITY , destination ] )
  if partition_terrain : _add_batch ( commands )
  return
 var tile_set : Dictionary = library . read_json ( "maps/tilesets.json" ) [ int ( data . tileset_id ) ]
 var sprite_set : Dictionary = library . read_json ( "maps/spritesets.json" ) [ int ( data . spriteset_id ) ]
 var tile_templates : Dictionary = { }
 for layer in data . layers :
  var layer_start = commands . size ( )
  if int ( layer . type ) == 0 :
   var columns : Array [ Array ] = [ ]
   if partition_terrain :
    for bucket in ceili ( float ( width ) / TERRAIN_COLUMNS_PER_BATCH ) :
     columns . append ( [ ] )
   var fits_cells = true
   for i in layer . tiles . size ( ) :
    var tile = int ( layer . tiles [ i ] )
    if tile < 0 :
     continue
    var template = tile_templates . get ( tile )
    if template == null :
     var variant : Array = tile_set . alternate [ tile ]
     var handle : Array = tile_set . handles [ int ( variant [ 0 ] ) ]
     template = _map_command ( int ( handle [ 0 ] ) , int ( handle [ 1 ] ) , int ( variant [ 1 ] ) , Vector2 . ZERO )
     tile_templates [ tile ] = template
    var transform : Transform2D = template [ 2 ]
    var extent = transform . origin * 2.0
    var column = i % width
    transform . origin += Vector2 ( column * tw , i / width * th )
    var command = [ template [ 0 ] , template [ 1 ] , transform ]
    commands . append ( command )
    if partition_terrain :
     fits_cells = fits_cells and extent . x <= tw and extent . y <= th
     columns [ column / TERRAIN_COLUMNS_PER_BATCH ] . append ( command )
   if partition_terrain :
    if fits_cells :
     for column_batch in columns : _add_batch ( column_batch )
    else :
     _add_batch ( commands . slice ( layer_start ) )
  else :
   for vertex in layer . vertices :
    for part in sprite_set . boxes [ int ( vertex [ 2 ] ) ] :
     var handle : Array = sprite_set . handles [ int ( part [ 0 ] ) ]
     commands . append ( _map_command ( int ( handle [ 0 ] ) , int ( handle [ 1 ] ) , int ( part [ 1 ] ) ,
      Vector2 ( vertex [ 1 ] * tw + part [ 2 ] , vertex [ 0 ] * th + part [ 3 ] ) ) )
   if partition_terrain :
    _add_batch ( commands . slice ( layer_start ) )
func _map_command ( graphic : int , module_id : int , flag : int , point : Vector2 ) -> Array :
 var m = content . module ( "map" , graphic , module_id )
 var region : Rect2 = m [ 1 ]
 var angle = [ 0 , 270 , 180 , 90 , 0 , 180 , 90 , 270 ] [ flag & 7 ]
 var size_rotated = region . size if angle % 180 == 0 else Vector2 ( region . size . y , region . size . x )
 var transform = Transform2D ( deg_to_rad ( angle ) , Vector2 ( -1 if flag >= 4 else 1 , 1 ) , 0.0 , point + size_rotated * 0.5 )
 return [ m [ 0 ] , region , transform ]
func _add_batch ( batch_commands : Array ) -> void :
 if batch_commands . is_empty ( ) : return
 var batch = DrawBatch . new ( )
 batch . commands = batch_commands
 add_child ( batch )
func _draw ( ) -> void :
 if not partition_terrain :
  paint ( self , commands , false )
static func paint ( target : CanvasItem , batch_commands : Array , fold_translations : bool = true ) -> void :
 var has_transform = false
 for command in batch_commands :
  var region : Rect2 = command [ 1 ]
  var transform : Transform2D = command [ 2 ]
  var destination : Rect2 = command [ 3 ] if command . size ( ) > 3 else Rect2 ( - region . size * 0.5 , region . size )
  if fold_translations and transform . x == Vector2 . RIGHT and transform . y == Vector2 . DOWN :
   if has_transform :
    target . draw_set_transform_matrix ( Transform2D . IDENTITY )
    has_transform = false
   destination . position += transform . origin
  else :
   target . draw_set_transform_matrix ( transform )
   has_transform = true
  target . draw_texture_rect_region ( command [ 0 ] , destination , region )
 if has_transform : target . draw_set_transform_matrix ( Transform2D . IDENTITY )
func ground_limits ( ) -> Vector2 :
 var width = int ( data . width )
 var rows : Array [ int ] = [ ]
 var first = -1
 var last = -1
 for y in int ( data . height ) :
  var solid = 0
  for x in width :
   if int ( data . collision [ y * width + x ] ) != 0 :
    solid += 1
  if solid > 0 :
   if first < 0 : first = y
   last = y
   if solid < width : uses_tile_collision = true
  if solid > width / 2 :
   rows . append ( y )
 if uses_tile_collision and last > first + 1 :
  return Vector2 ( ( first + 1 ) * int ( data . tile_height ) , last * int ( data . tile_height ) - 2 )
 if rows . size ( ) >= 2 :
  return Vector2 ( ( rows [ 0 ] + 1 ) * int ( data . tile_height ) , rows [ -1 ] * int ( data . tile_height ) - 2 )
 return Vector2 ( pixel_size . y * 0.6 , pixel_size . y - 32 )
func walkable_position ( point : Vector2 ) -> Vector2 :
 var column = int ( point . x / int ( data . tile_width ) )
 var tile_height = int ( data . tile_height )
 if not _walkable_columns . has ( column ) :
  var first = -1
  var last = -1
  for row in int ( data . height ) :
   if not _solid_tile ( column , row ) : continue
   if first < 0 : first = row
   last = row
  _walkable_columns [ column ] = Vector2i ( first , last )
 var bounds : Vector2i = _walkable_columns [ column ]
 var y = clampf ( point . y , 0 , pixel_size . y - 1 )
 if bounds . x < 0 or bounds . y <= bounds . x + 1 : return Vector2 ( point . x , y )
 var row = int ( y / tile_height )
 if row > bounds . x and row < bounds . y and not _solid_tile ( column , row ) : return Vector2 ( point . x , y )
 var distance = INF
 var nearest = y
 for candidate_row in range ( bounds . x + 1 , bounds . y ) :
  if _solid_tile ( column , candidate_row ) : continue
  var candidate = clampf ( y , candidate_row * tile_height , ( candidate_row + 1 ) * tile_height - 1 )
  var delta = absf ( y - candidate )
  if delta < distance :
   distance = delta
   nearest = candidate
 return Vector2 ( point . x , nearest )
func move_on_tiles ( from : Vector2 , to : Vector2 ) -> Vector2 :
 var x = _position_along_tiles ( from . x , to . x , int ( from . y / int ( data . tile_height ) ) , true )
 var y = _position_along_tiles ( from . y , to . y , int ( x / int ( data . tile_width ) ) , false )
 return Vector2 ( x , y )
func _position_along_tiles ( from : float , to : float , cross : int , horizontal : bool ) -> float :
 var tile_size = int ( data . tile_width if horizontal else data . tile_height )
 var first = int ( from / tile_size )
 var last = int ( to / tile_size )
 if first == last :
  return from if horizontal and _solid_tile ( first , cross ) else to
 var step = 1 if last > first else -1
 for index in range ( first , last + step , step ) :
  var tile = Vector2i ( index , cross ) if horizontal else Vector2i ( cross , index )
  if _solid_tile ( tile . x , tile . y ) :
   return index * tile_size - 1 if step > 0 else ( index + 1 ) * tile_size + 1
 return to
func projectile_spawn_position ( owner : Vector2 , point : Vector2 , adjust : bool ) -> Variant :
 var tile_size = Vector2 ( data . tile_width , data . tile_height )
 var start = Vector2i ( owner / tile_size )
 var target = Vector2i ( point / tile_size )
 var bounds = Vector2i ( data . width , data . height )
 var toward_owner = 1 if target . x <= start . x else -1
 var first_x = clampi ( target . x , -1 , bounds . x )
 var last_x = clampi ( start . x , -1 , bounds . x )
 for x in range ( first_x , last_x + toward_owner , toward_owner ) :
  if not _solid_tile ( x , target . y ) : continue
  var available = point . x
  if target . x != start . x : available = x * tile_size . x - 1 if toward_owner == 1 else ( x + 1 ) * tile_size . x + 1
  if available != -1.0 :
   if not adjust : return null
   point . x = available
  break
 if start . y != target . y :
  target . x = int ( point . x / tile_size . x )
  toward_owner = 1 if target . y < start . y else -1
  var first_y = clampi ( target . y , -1 , bounds . y )
  var last_y = clampi ( start . y , -1 , bounds . y )
  for y in range ( first_y , last_y + toward_owner , toward_owner ) :
   if not _solid_tile ( target . x , y ) : continue
   var available = y * tile_size . y - 1 if toward_owner == 1 else ( y + 1 ) * tile_size . y + 1
   if available != -1.0 :
    if not adjust : return null
    point . y = available
   break
 return point
func projectile_left_plane ( point : Vector2 , heading : int ) -> bool :
 if heading == 0 or heading == 180 : return false
 var x = int ( point . x / int ( data . tile_width ) )
 if not _projectile_edges . has ( x ) : _projectile_edges [ x ] = _projectile_column_edges ( x )
 var edges : Vector2i = _projectile_edges [ x ]
 if heading < 180 : return point . y + 5.0 < float ( edges . x )
 var probe = point . y - 5.0
 return probe >= float ( edges . x ) and probe > float ( edges . y )
func _projectile_column_edges ( x : int ) -> Vector2i :
 var height = int ( data . height )
 var tile_height = int ( data . tile_height )
 var top = -1
 var bottom = height - 1
 for y in height :
  if not _solid_tile ( x , y ) : continue
  if top > 0 :
   bottom = y
  elif y == height - 1 or not _solid_tile ( x , y + 1 ) :
   top = y
 return Vector2i ( top * tile_height , ( bottom - 1 ) * tile_height )
func _solid_tile ( x : int , y : int ) -> bool :
 var width = int ( data . width )
 if x < 0 or x >= width or y < 0 or y >= int ( data . height ) : return false
 return ( int ( data . collision [ y * width + x ] ) & 127 ) > 0
