class_name LegacyDamageFeedback
extends Node2D
const DIGITS = preload ( "res://assets/legacy/fonts/NumDamage.fnt" )
const MISS = preload ( "res://assets/ui_art/hud/miss.png" )
const CRITICAL = preload ( "res://assets/ui_art/hud/crit.png" )
const FONT_SIZE = 60
const DIGIT_ADVANCE = 30.0
const DIGIT_BASELINE = 22.0
var _visual = Node2D . new ( )
var _ground_offset : float
var _elapsed : float
var _peak : float
var _icon : Texture2D
var _text : String
var _color : Color
func configure ( point : Vector2 , ground_y : float , amount : int , critical : bool , normal_color : Color , prefix : String = "" ) -> void :
 position = Vector2 ( point . x , int ( ground_y + 1.0 ) )
 _ground_offset = point . y - position . y
 _visual . position . y = _ground_offset
 _peak = 3.0 if critical or amount == 0 else 2.0
 if amount > 0 :
  _text = prefix + str ( amount )
  _color = Color8 ( 254 , 0 , 0 ) if critical else normal_color
  if critical : _icon = CRITICAL
 else :
  _icon = MISS
 _visual . draw . connect ( _draw_visual )
 add_child ( _visual )
func _draw_visual ( ) -> void :
 if _icon != null : _visual . draw_texture ( _icon , - _icon . get_size ( ) * 0.5 )
 if _text . is_empty ( ) : return
 var point = Vector2 ( - _text . length ( ) * DIGIT_ADVANCE * 0.5 , DIGIT_BASELINE )
 var canvas = _visual . get_canvas_item ( )
 for index in _text . length ( ) :
  DIGITS . draw_char ( canvas , point , _text . unicode_at ( index ) , FONT_SIZE , _color )
  point . x += DIGIT_ADVANCE
func _process ( delta : float ) -> void :
 _elapsed += delta
 if _elapsed >= 1.0 :
  queue_free ( )
  return
 var burst = minf ( _elapsed / 0.05 , 1.0 )
 var rebound = clampf ( ( _elapsed - 0.05 ) / 0.25 , 0.0 , 1.0 )
 var drift = clampf ( ( _elapsed - 0.3 ) / 0.7 , 0.0 , 1.0 )
 _visual . position . y = _ground_offset - 25.0 * burst * ( 1.0 - rebound ) - 70.0 * drift
 _visual . scale = Vector2 . ONE * lerpf ( lerpf ( 1.0 , _peak , burst ) , 0.5 , rebound )
 modulate . a = lerpf ( lerpf ( 255.0 , 254.0 , minf ( _elapsed / 0.3 , 1.0 ) ) , 50.0 , drift ) / 255.0
