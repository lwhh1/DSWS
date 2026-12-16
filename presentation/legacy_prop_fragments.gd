class_name LegacyPropFragments
extends Node2D
const SOUND = 5002
const DURATION = 0.64
var parts : Array
var _velocities = PackedVector2Array ( )
var _elapsed : float
func configure ( prop : CombatFighter ) -> void :
 parts = prop . library . frame_commands ( prop . animation_id , prop . frame_id )
 position = prop . position
 scale . x = prop . scale . x
 for index in parts . size ( ) :
  var pose : Transform2D = parts [ index ] [ 2 ]
  var direction = signf ( pose . origin . x ) if absf ( pose . origin . x ) > 4.0 else ( -1.0 if index % 2 == 0 else 1.0 )
  _velocities . append ( Vector2 ( direction * ( 85.0 + ( index * 37 ) % 110 ) , -125.0 - ( index * 67 ) % 135 ) )
func _process ( delta : float ) -> void :
 _elapsed += delta
 if _elapsed >= DURATION :
  queue_free ( )
  return
 modulate . a = 1.0 - smoothstep ( 0.25 , DURATION , _elapsed )
 queue_redraw ( )
func _draw ( ) -> void :
 for index in parts . size ( ) :
  var part : Array = parts [ index ]
  var pose : Transform2D = part [ 2 ]
  var velocity = _velocities [ index ]
  var spin = _elapsed * signf ( velocity . x ) * ( 3.0 + index % 5 )
  var transform = pose . rotated_local ( spin )
  transform . origin = pose . origin + velocity * _elapsed + Vector2 ( 0.0 , 460.0 * _elapsed * _elapsed )
  draw_set_transform_matrix ( transform )
  var region : Rect2 = part [ 1 ]
  var size : Vector2 = part [ 4 ] if part . size ( ) > 4 else region . size
  var destination : Rect2 = part [ 5 ] if part . size ( ) > 5 else Rect2 ( - size * 0.5 , size )
  draw_texture_rect_region ( part [ 0 ] , destination , region , part [ 3 ] )
