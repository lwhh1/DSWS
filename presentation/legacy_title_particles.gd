class_name LegacyTitleParticles
extends Node2D
var definition : Dictionary
var texture : Texture2D
var positions = PackedVector2Array ( )
var velocities = PackedVector2Array ( )
var lifetimes = PackedFloat32Array ( )
var remaining = PackedFloat32Array ( )
var sizes = PackedFloat32Array ( )
var count : int = 0
var accumulator : float = 0
var random = RandomNumberGenerator . new ( )
func configure ( content : LegacyLibrary ) -> void :
 definition = content . read_json ( "ui/title_particles.json" )
 texture = load ( LegacyLibrary . ROOT + "ui/title_particle.png" )
 var capacity = int ( definition . maxParticles )
 positions . resize ( capacity )
 velocities . resize ( capacity )
 lifetimes . resize ( capacity )
 remaining . resize ( capacity )
 sizes . resize ( capacity )
 var blending = CanvasItemMaterial . new ( )
 blending . blend_mode = CanvasItemMaterial . BLEND_MODE_ADD
 material = blending
 random . randomize ( )
func _sample ( key : String , variation : String ) -> float :
 return float ( definition [ key ] ) + random . randf_range ( -1 , 1 ) * float ( definition [ variation ] )
func _process ( delta : float ) -> void :
 if not is_visible_in_tree ( ) or not is_finite ( delta ) or delta < 0.0 : return
 var lifespan = float ( definition . particleLifespan )
 var interval = lifespan / float ( definition . maxParticles )
 if delta >= lifespan + float ( definition . particleLifespanVariance ) :
  count = 0
  accumulator = fposmod ( accumulator + fposmod ( delta , interval ) , interval )
  queue_redraw ( )
  return
 accumulator += delta
 while count < positions . size ( ) and accumulator > interval :
  lifetimes [ count ] = maxf ( 0.01 , _sample ( "particleLifespan" , "particleLifespanVariance" ) )
  remaining [ count ] = lifetimes [ count ]
  positions [ count ] = Vector2 ( random . randf_range ( -1 , 1 ) * float ( definition . sourcePositionVariancex ) , - random . randf_range ( -1 , 1 ) * float ( definition . sourcePositionVariancey ) )
  var angle = deg_to_rad ( _sample ( "angle" , "angleVariance" ) )
  velocities [ count ] = Vector2 ( cos ( angle ) , - sin ( angle ) ) * _sample ( "speed" , "speedVariance" )
  sizes [ count ] = maxf ( 0 , _sample ( "startParticleSize" , "startParticleSizeVariance" ) )
  count += 1
  accumulator -= interval
 var index = 0
 while index < count :
  remaining [ index ] -= delta
  if remaining [ index ] <= 0 :
   count -= 1
   positions [ index ] = positions [ count ]
   velocities [ index ] = velocities [ count ]
   remaining [ index ] = remaining [ count ]
   lifetimes [ index ] = lifetimes [ count ]
   sizes [ index ] = sizes [ count ]
   continue
  var radial = positions [ index ] . normalized ( )
  var tangent = Vector2 ( radial . y , - radial . x )
  velocities [ index ] += ( Vector2 ( float ( definition . gravityx ) , - float ( definition . gravityy ) ) + tangent * float ( definition . tangentialAcceleration ) ) * delta
  positions [ index ] += velocities [ index ] * delta
  index += 1
 queue_redraw ( )
func _draw ( ) -> void :
 for index in count :
  var fraction = remaining [ index ] / lifetimes [ index ]
  var extent = lerpf ( float ( definition . finishParticleSize ) , sizes [ index ] , fraction )
  var color = Color ( float ( definition . startColorRed ) , float ( definition . startColorGreen ) , float ( definition . startColorBlue ) , float ( definition . startColorAlpha ) * fraction )
  draw_texture_rect ( texture , Rect2 ( positions [ index ] - Vector2 . ONE * extent * 0.5 , Vector2 . ONE * extent ) , false , color )
