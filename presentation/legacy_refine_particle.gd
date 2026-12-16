class_name LegacyRefineParticle
extends Node2D
static var _additive_material : CanvasItemMaterial
var preset : Dictionary
var texture : Texture2D
var particles : Array [ Dictionary ] = [ ]
var random = RandomNumberGenerator . new ( )
var elapsed : float = 0.0
var emission : float = 0.0
var gravity : Vector2
var rate : float
var _start_color : Color = Color . TRANSPARENT
var _cull_offscreen : bool = false
func configure ( library : LegacyLibrary , effect : String = "silverflash" , start_color : Color = Color . TRANSPARENT ) -> void :
 preset = library . read_json ( "particles/" + effect + ".json" )
 _start_color = start_color
 texture = library . particle_texture ( str ( preset . textureFileName ) )
 gravity = Vector2 ( float ( preset . gravityx ) , - float ( preset . gravityy ) )
 rate = float ( preset . get ( "emissionRate" , float ( preset . maxParticles ) / float ( preset . particleLifespan ) ) )
 if int ( preset . blendFuncDestination ) == 1 :
  if _additive_material == null :
   _additive_material = CanvasItemMaterial . new ( )
   _additive_material . blend_mode = CanvasItemMaterial . BLEND_MODE_ADD
  material = _additive_material
 if effect == "goodBlueEffect" :
  _cull_offscreen = true
 random . randomize ( )
func _process ( delta : float ) -> void :
 if _cull_offscreen :
  if not is_visible_in_tree ( ) : return
  var screen = get_global_transform_with_canvas ( ) . origin
  if not get_viewport_rect ( ) . grow ( 280.0 ) . has_point ( screen ) : return
 for index in range ( particles . size ( ) - 1 , -1 , -1 ) :
  var particle = particles [ index ]
  particle . age += delta
  if particle . age >= particle . life : particles . remove_at ( index )
  else :
   particle . velocity += gravity * delta
   particle . position += particle . velocity * delta
 var duration = float ( preset . duration )
 if particles . size ( ) < int ( preset . maxParticles ) :
  emission += ( delta if duration < 0 else maxf ( 0.0 , minf ( delta , duration - elapsed ) ) ) * rate
 elapsed += delta
 while emission >= 1.0 and particles . size ( ) < int ( preset . maxParticles ) :
  emission -= 1.0
  var angle = deg_to_rad ( _vary ( "angle" , "angleVariance" ) )
  particles . append ( { "age" : 0.0 , "life" : maxf ( 0.01 , _vary ( "particleLifespan" , "particleLifespanVariance" ) ) ,
   "position" : Vector2 ( _vary ( "sourcePositionx" , "sourcePositionVariancex" ) , - _vary ( "sourcePositiony" , "sourcePositionVariancey" ) ) ,
   "velocity" : Vector2 ( cos ( angle ) , - sin ( angle ) ) * _vary ( "speed" , "speedVariance" ) ,
   "rotation_start" : deg_to_rad ( _vary ( "rotationStart" , "rotationStartVariance" ) ) , "rotation_end" : deg_to_rad ( _vary ( "rotationEnd" , "rotationEndVariance" ) ) ,
   "size_start" : maxf ( 0 , _vary ( "startParticleSize" , "startParticleSizeVariance" ) ) , "size_end" : maxf ( 0 , _vary ( "finishParticleSize" , "finishParticleSizeVariance" ) ) ,
   "tint_start" : _tint ( "start" ) , "tint_end" : _tint ( "finish" ) } )
 queue_redraw ( )
 if duration >= 0 and elapsed >= duration and particles . is_empty ( ) : queue_free ( )
func _vary ( value : String , variance : String ) -> float :
 return float ( preset [ value ] ) + random . randf_range ( -1.0 , 1.0 ) * float ( preset [ variance ] )
func _tint ( prefix : String ) -> Color :
 var alpha = clampf ( _vary ( prefix + "ColorAlpha" , prefix + "ColorVarianceAlpha" ) , 0 , 1 )
 if prefix == "start" and _start_color . a > 0.0 :
  return Color (
   clampf ( _start_color . r + random . randf_range ( -1.0 , 1.0 ) * float ( preset . startColorVarianceRed ) , 0 , 1 ) ,
   clampf ( _start_color . g + random . randf_range ( -1.0 , 1.0 ) * float ( preset . startColorVarianceGreen ) , 0 , 1 ) ,
   clampf ( _start_color . b + random . randf_range ( -1.0 , 1.0 ) * float ( preset . startColorVarianceBlue ) , 0 , 1 ) ,
   alpha )
 var result = Color ( 1 , 1 , 1 , alpha )
 var channels = [ "Red" , "Green" , "Blue" ]
 for index in channels . size ( ) :
  var field : String = prefix + "Color" + channels [ index ]
  var variance : String = prefix + "ColorVariance" + channels [ index ]
  result [ index ] = clampf ( _vary ( field , variance ) if float ( preset [ variance ] ) > 0 else float ( preset [ field ] ) , 0 , 1 )
 return result
func _draw ( ) -> void :
 if texture == null : return
 for particle in particles :
  var t = float ( particle . age ) / float ( particle . life )
  var extent = lerpf ( particle . size_start , particle . size_end , t )
  draw_set_transform ( particle . position , lerpf ( particle . rotation_start , particle . rotation_end , t ) )
  draw_texture_rect ( texture , Rect2 ( Vector2 ( - extent , - extent ) * 0.5 , Vector2 ( extent , extent ) ) , false , particle . tint_start . lerp ( particle . tint_end , t ) )
 draw_set_transform ( Vector2 . ZERO )
