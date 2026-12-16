class_name LegacySpinePortrait
extends Node2D
const HERO_PATHS = [ "sj" , "lh" , "yh" , "gm" ]
var skeleton : Dictionary
var bones : Array [ Dictionary ] = [ ]
var slots : Array [ Dictionary ] = [ ]
var duration : float = 0
var elapsed : float = 0
var _bone_index : Dictionary = { }
var _textures : Array [ Texture2D ] = [ ]
var _atlas : Dictionary
var _pages : Array
var _animation : Dictionary
func configure ( content : LegacyLibrary , hero : int ) -> void :
 var data : Dictionary = content . read_json ( "spine/%s.json" % HERO_PATHS [ hero ] )
 skeleton = data . skeleton
 _atlas = data . atlas
 _pages = data . pages
 _animation = skeleton . animations . animation
 for page in _pages : _textures . append ( load ( LegacyLibrary . ROOT + str ( page . path ) ) )
 for definition in skeleton . bones :
  var index = bones . size ( )
  _bone_index [ definition . name ] = index
  var channels : Dictionary = _animation . get ( "bones" , { } ) . get ( definition . name , { } )
  var prepared : Dictionary = { }
  for channel in channels :
   prepared [ channel ] = _timeline ( channels [ channel ] )
  bones . append ( { "setup" : definition , "parent" : int ( _bone_index . get ( definition . get ( "parent" , "" ) , -1 ) ) , "timelines" : prepared ,
   "x" : 0.0 , "y" : 0.0 , "rotation" : 0.0 , "scale_x" : 1.0 , "scale_y" : 1.0 , "flip_x" : false , "flip_y" : false , "world" : Transform2D . IDENTITY } )
 var skin : Dictionary = skeleton . skins . default
 for definition in skeleton . slots :
  var items : Dictionary = { }
  var index = slots . size ( )
  for attachment in skin . get ( definition . name , { } ) :
   items [ attachment ] = _attachment ( definition . name , attachment , skin [ definition . name ] [ attachment ] , index )
  var channels : Dictionary = _animation . get ( "slots" , { } ) . get ( definition . name , { } )
  for frames in channels . values ( ) :
   if not frames . is_empty ( ) : duration = maxf ( duration , float ( frames [ -1 ] . get ( "time" , 0 ) ) )
  slots . append ( { "setup" : definition , "bone" : int ( _bone_index [ definition . bone ] ) , "items" : items , "channels" : channels } )
 scale = Vector2 ( 1 , -1 )
 pose ( 0 )
func _timeline ( frames : Array ) -> Array :
 var result : Array = [ ]
 for frame in frames :
  var next : Dictionary = frame . duplicate ( true )
  next [ "samples" ] = curve_samples ( frame . get ( "curve" , null ) )
  result . append ( next )
  duration = maxf ( duration , float ( frame . get ( "time" , 0 ) ) )
 return result
static func curve_samples ( curve : Variant ) -> PackedVector2Array :
 var result = PackedVector2Array ( )
 if not curve is Array : return result
 for index in range ( 1 , 10 ) :
  var t = index / 10.0
  var inverse = 1.0 - t
  result . append ( Vector2 ( 3 * inverse * inverse * t * float ( curve [ 0 ] ) + 3 * inverse * t * t * float ( curve [ 2 ] ) + t * t * t ,
   3 * inverse * inverse * t * float ( curve [ 1 ] ) + 3 * inverse * t * t * float ( curve [ 3 ] ) + t * t * t ) )
 return result
static func curve_percent ( frame : Dictionary , percent : float ) -> float :
 var curve = frame . get ( "curve" )
 if curve is String and curve == "stepped" : return 0
 var samples : PackedVector2Array = frame . get ( "samples" , PackedVector2Array ( ) )
 var previous = Vector2 . ZERO
 for point in samples :
  if point . x >= percent : return lerpf ( previous . y , point . y , ( percent - previous . x ) / ( point . x - previous . x ) )
  previous = point
 if samples . is_empty ( ) : return percent
 return lerpf ( previous . y , 1.0 , ( percent - previous . x ) / ( 1.0 - previous . x ) )
static func _frame_pair ( frames : Array , time : float ) -> Array :
 if frames . is_empty ( ) or time < float ( frames [ 0 ] . get ( "time" , 0 ) ) : return [ ]
 var left = 0
 var right = frames . size ( ) - 1
 while left < right :
  var middle = ( left + right + 1 ) / 2
  if float ( frames [ middle ] . get ( "time" , 0 ) ) <= time : left = middle
  else : right = middle - 1
 if left == frames . size ( ) - 1 : return [ frames [ left ] , frames [ left ] , 0.0 ]
 var first : Dictionary = frames [ left ]
 var second : Dictionary = frames [ left + 1 ]
 var amount = ( time - float ( first . get ( "time" , 0 ) ) ) / ( float ( second . time ) - float ( first . get ( "time" , 0 ) ) )
 return [ first , second , curve_percent ( first , clampf ( amount , 0 , 1 ) ) ]
static func _angle_difference ( value : float ) -> float :
 while value > 180 : value -= 360
 while value < -180 : value += 360
 return value
static func channel_value ( frames : Array , time : float , channel : String ) -> Vector2 :
 var pair = _frame_pair ( frames , time )
 var default = 1.0 if channel == "scale" else 0.0
 if pair . is_empty ( ) : return Vector2 . ONE * default
 var a : Dictionary = pair [ 0 ]
 var b : Dictionary = pair [ 1 ]
 var amount : float = pair [ 2 ]
 if channel == "rotate" :
  var initial = float ( a . get ( "angle" , 0 ) )
  return Vector2 ( initial + _angle_difference ( float ( b . get ( "angle" , 0 ) ) - initial ) * amount , 0 )
 return Vector2 ( lerpf ( float ( a . get ( "x" , default ) ) , float ( b . get ( "x" , default ) ) , amount ) ,
  lerpf ( float ( a . get ( "y" , default ) ) , float ( b . get ( "y" , default ) ) , amount ) )
static func world_transform ( setup : Dictionary , translation : Vector2 , angle : float , scaling : Vector2 , parent : Dictionary = { } ) -> Dictionary :
 var point = Vector2 ( float ( setup . get ( "x" , 0 ) ) , float ( setup . get ( "y" , 0 ) ) ) + translation
 var rotation = float ( setup . get ( "rotation" , 0 ) ) + angle
 var factors = Vector2 ( float ( setup . get ( "scaleX" , 1 ) ) , float ( setup . get ( "scaleY" , 1 ) ) ) * scaling
 var flip_x = bool ( setup . get ( "flipX" , false ) )
 var flip_y = bool ( setup . get ( "flipY" , false ) )
 if not parent . is_empty ( ) :
  point = parent . world * point
  if bool ( setup . get ( "inheritRotation" , true ) ) : rotation += float ( parent . rotation )
  if bool ( setup . get ( "inheritScale" , true ) ) : factors *= Vector2 ( parent . scale_x , parent . scale_y )
  flip_x = flip_x != bool ( parent . flip_x )
  flip_y = flip_y != bool ( parent . flip_y )
 var cosine = cos ( deg_to_rad ( rotation ) )
 var sine = sin ( deg_to_rad ( rotation ) )
 var x_sign = -1.0 if flip_x else 1.0
 var y_sign = -1.0 if flip_y else 1.0
 return { "world" : Transform2D ( Vector2 ( cosine * factors . x * x_sign , sine * factors . x * y_sign ) ,
  Vector2 ( - sine * factors . y * x_sign , cosine * factors . y * y_sign ) , point ) ,
  "rotation" : rotation , "scale_x" : factors . x , "scale_y" : factors . y , "flip_x" : flip_x , "flip_y" : flip_y }
static func region_vertices ( attachment : Dictionary , region : Dictionary ) -> PackedVector2Array :
 var width = float ( attachment . width )
 var height = float ( attachment . height )
 var scaling = Vector2 ( float ( attachment . get ( "scaleX" , 1 ) ) , float ( attachment . get ( "scaleY" , 1 ) ) )
 var relative = Vector2 ( width / float ( region . orig [ 0 ] ) , height / float ( region . orig [ 1 ] ) ) * scaling
 var lower = - Vector2 ( width , height ) * scaling / 2 + Vector2 ( region . offset [ 0 ] , region . offset [ 1 ] ) * relative
 var upper = lower + Vector2 ( region . size [ 0 ] , region . size [ 1 ] ) * relative
 var local = Transform2D ( deg_to_rad ( float ( attachment . get ( "rotation" , 0 ) ) ) , Vector2 ( attachment . get ( "x" , 0 ) , attachment . get ( "y" , 0 ) ) )
 return local * PackedVector2Array ( [ lower , Vector2 ( lower . x , upper . y ) , upper , Vector2 ( upper . x , lower . y ) ] )
static func atlas_uv ( value : Vector2 , region : Dictionary ) -> Vector2 :
 var origin = Vector2 ( region . xy [ 0 ] , region . xy [ 1 ] )
 if region . rotate :
  return origin + Vector2 ( value . y * float ( region . size [ 1 ] ) , ( 1.0 - value . x ) * float ( region . size [ 0 ] ) )
 return origin + value * Vector2 ( region . size [ 0 ] , region . size [ 1 ] )
func _attachment ( slot : String , attachment_name : String , definition : Dictionary , depth : int ) -> Dictionary :
 var region : Dictionary = _atlas [ definition . get ( "path" , attachment_name ) ]
 var polygon = Polygon2D . new ( )
 polygon . texture = _textures [ int ( region . page ) ]
 polygon . color = Color ( str ( definition . get ( "color" , "ffffffff" ) ) )
 polygon . visible = false
 polygon . z_index = 0
 polygon . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR
 polygon . material = LegacyActor . sprite_clarity_material ( )
 var vertices = PackedVector2Array ( )
 var uv = PackedVector2Array ( )
 var triangles : Array [ PackedInt32Array ] = [ ]
 if definition . get ( "type" , "region" ) == "mesh" :
  for index in range ( 0 , definition . vertices . size ( ) , 2 ) :
   vertices . append ( Vector2 ( definition . vertices [ index ] , definition . vertices [ index + 1 ] ) )
   uv . append ( atlas_uv ( Vector2 ( definition . uvs [ index ] , definition . uvs [ index + 1 ] ) , region ) )
  for index in range ( 0 , definition . triangles . size ( ) , 3 ) :
   triangles . append ( PackedInt32Array ( [ int ( definition . triangles [ index ] ) , int ( definition . triangles [ index + 1 ] ) , int ( definition . triangles [ index + 2 ] ) ] ) )
 else :
  vertices = region_vertices ( definition , region )
  for point in [ Vector2 ( 0 , 1 ) , Vector2 ( 0 , 0 ) , Vector2 ( 1 , 0 ) , Vector2 ( 1 , 1 ) ] : uv . append ( atlas_uv ( point , region ) )
  triangles = [ PackedInt32Array ( [ 0 , 1 , 2 ] ) , PackedInt32Array ( [ 2 , 3 , 0 ] ) ]
 polygon . polygon = vertices
 polygon . uv = uv
 polygon . polygons = triangles
 add_child ( polygon )
 var ffd : Array = _animation . get ( "ffd" , { } ) . get ( "default" , { } ) . get ( slot , { } ) . get ( attachment_name , [ ] )
 var frames = _timeline ( ffd )
 for frame in frames :
  var points = vertices . duplicate ( )
  var values : Array = frame . get ( "vertices" , [ ] )
  var offset = int ( frame . get ( "offset" , 0 ) )
  for index in values . size ( ) :
   var component = offset + index
   var point_index = component / 2
   if component % 2 == 0 : points [ point_index ] . x += float ( values [ index ] )
   else : points [ point_index ] . y += float ( values [ index ] )
  frame [ "points" ] = points
 return { "node" : polygon , "vertices" : vertices , "ffd" : frames }
func pose ( time : float ) -> void :
 elapsed = time
 for index in bones . size ( ) :
  var bone = bones [ index ]
  var timelines : Dictionary = bone . timelines
  var translation = channel_value ( timelines . get ( "translate" , [ ] ) , time , "translate" )
  var angle = channel_value ( timelines . get ( "rotate" , [ ] ) , time , "rotate" ) . x
  var scaling = channel_value ( timelines . get ( "scale" , [ ] ) , time , "scale" )
  var parent : Dictionary = bones [ int ( bone . parent ) ] if int ( bone . parent ) >= 0 else { }
  bone . merge ( world_transform ( bone . setup , translation , angle , scaling , parent ) , true )
 for slot in slots :
  var name : String = str ( slot . setup . get ( "attachment" , "" ) )
  for frame in slot . channels . get ( "attachment" , [ ] ) :
   if float ( frame . get ( "time" , 0 ) ) > time : break
   name = str ( frame . get ( "name" , "" ) ) if frame . get ( "name" ) != null else ""
  for key in slot . items :
   var item : Dictionary = slot . items [ key ]
   var polygon : Polygon2D = item . node
   polygon . visible = key == name
   if not polygon . visible : continue
   polygon . transform = bones [ int ( slot . bone ) ] . world
   polygon . modulate = Color ( str ( slot . setup . get ( "color" , "ffffffff" ) ) )
   var pair = _frame_pair ( item . ffd , time )
   if not pair . is_empty ( ) :
    var first : PackedVector2Array = pair [ 0 ] . points
    var second : PackedVector2Array = pair [ 1 ] . points
    var vertices = first . duplicate ( )
    for index in vertices . size ( ) : vertices [ index ] = first [ index ] . lerp ( second [ index ] , pair [ 2 ] )
    polygon . polygon = vertices
   else : polygon . polygon = item . vertices
func _process ( delta : float ) -> void :
 if duration <= 0 : return
 elapsed = fmod ( elapsed + delta , duration )
 if is_visible_in_tree ( ) : pose ( elapsed )
