extends Node2D
const FLOW_SHADER = preload ( "res://assets/startup/SunMoonTitle.gdshader" )
const FIRE_SHADER = preload ( "res://assets/startup/SunMoonTitleFire.gdshader" )
const RADIANCE_SHADER = preload ( "res://assets/startup/SunMoonTitleRadiance.gdshader" )
const NOISE = preload ( "res://assets/startup/fluid_noise.tres" )
const WISPS = preload ( "res://assets/startup/fluid_wisps.png" )
const TEXTURES : = {
 "sun" : preload ( "res://assets/startup/sun.png" ) ,
 "moon" : preload ( "res://assets/startup/moon.png" ) ,
 "letters" : preload ( "res://assets/startup/letters.png" ) ,
 "sun_contour" : preload ( "res://assets/startup/sun_contour.png" ) ,
 "moon_contour" : preload ( "res://assets/startup/moon_contour.png" ) ,
 "moon_radiance" : preload ( "res://assets/startup/moon_radiance.png" ) ,
}
const SOURCE_SIZE : = Vector2 ( 1672.0 , 940.0 )
const SUN_CENTER : = Vector2 ( 194.0 , 444.0 )
const MOON_CENTER : = Vector2 ( 1478.0 , 444.0 )
var sun_root : Node2D
var moon_root : Node2D
var sun : Sprite2D
var moon : Sprite2D
var logo : Sprite2D
var _materials : Array [ ShaderMaterial ] = [ ]
var _elapsed : = 0.0
func _ready ( ) -> void :
 texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 sun_root = _make_orb ( "sun" , false )
 moon_root = _make_orb ( "moon" , true )
 sun = sun_root . get_node ( "Disc" )
 moon = moon_root . get_node ( "Disc" )
 logo = _sprite ( "letters" , self )
 set_logo ( logo . texture )
func set_logo ( texture : Texture2D , gold_only : bool = false ) -> void :
 if logo . material != null :
  _materials . erase ( logo . material )
 logo . texture = texture
 logo . name = "TitleArtwork"
 var ink : = ShaderMaterial . new ( )
 ink . shader = FLOW_SHADER
 ink . set_shader_parameter ( "layer_kind" , 3 )
 ink . set_shader_parameter ( "gold_title" , gold_only )
 logo . material = ink
 _materials . append ( ink )
func _sprite ( asset : String , parent : Node ) -> Sprite2D :
 var sprite : = Sprite2D . new ( )
 sprite . texture = TEXTURES [ asset ]
 parent . add_child ( sprite )
 return sprite
func _make_orb ( asset : String , cold : bool ) -> Node2D :
 var orb : = Node2D . new ( )
 orb . name = "Moon" if cold else "Sun"
 add_child ( orb )
 if cold :
  var halo : = _sprite ( asset , orb )
  var light : = ShaderMaterial . new ( )
  light . shader = RADIANCE_SHADER
  light . set_shader_parameter ( "radiance_bands" , TEXTURES [ "moon_radiance" ] )
  light . set_shader_parameter ( "flow_noise" , NOISE )
  light . set_shader_parameter ( "canvas_size" , Vector2 ( 512 , 512 ) )
  light . set_shader_parameter ( "lunar_orb" , true )
  light . set_meta ( "fast_flow" , true )
  halo . material = light
  _materials . append ( light )
 var flame : = _sprite ( asset + "_contour" , orb )
 var fire : = ShaderMaterial . new ( )
 fire . shader = FIRE_SHADER
 fire . set_shader_parameter ( "flame_sheet" , WISPS )
 fire . set_shader_parameter ( "flow_noise" , NOISE )
 fire . set_shader_parameter ( "contour_field" , flame . texture )
 fire . set_shader_parameter ( "field_size" , flame . texture . get_size ( ) )
 fire . set_shader_parameter ( "intensity" , 1.2 if cold else 1.4 )
 fire . set_shader_parameter ( "left_only" , false )
 fire . set_shader_parameter ( "cold" , 1.0 if cold else 0.0 )
 fire . set_meta ( "fast_flow" , true )
 flame . material = fire
 _materials . append ( fire )
 var disc : = _sprite ( asset , orb )
 disc . name = "Disc"
 var surface : = ShaderMaterial . new ( )
 surface . shader = FLOW_SHADER
 surface . set_shader_parameter ( "layer_kind" , 2 )
 if cold :
  surface . set_shader_parameter ( "light_color" , Color ( 0.45 , 0.82 , 1.0 ) )
 disc . material = surface
 _materials . append ( surface )
 return orb
func arrange ( safe : Rect2 , artwork : Rect2 ) -> void :
 var art_scale : = artwork . size . y / SOURCE_SIZE . y
 var diameter : = 186.0 * art_scale
 sun_root . position = artwork . position + SUN_CENTER * art_scale
 moon_root . position = artwork . position + MOON_CENTER * art_scale
 sun_root . scale = Vector2 . ONE * diameter / 381.0
 moon_root . scale = Vector2 . ONE * diameter / 427.0
 logo . position = Vector2 ( safe . get_center ( ) . x , safe . position . y + 66.0 )
 logo . scale = Vector2 . ONE * 0.49
func _process ( delta : float ) -> void :
 set_elapsed ( _elapsed + delta )
func set_elapsed ( seconds : float ) -> void :
 _elapsed = fposmod ( seconds , 12.0 )
 sun . rotation = _elapsed * TAU / 6.0
 moon . rotation = - _elapsed * TAU / 12.0
 for mat in _materials :
  mat . set_shader_parameter ( "elapsed" , _elapsed * 2.0 if mat . get_meta ( "fast_flow" , false ) else _elapsed )
