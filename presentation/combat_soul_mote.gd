class_name CombatSoulMote
extends Node2D
var source_id : int
var power : int
var _art = LegacyActor . new ( )
var _shadow : LegacyActor
var _flight_speed : int
var _height_speed : int
var _plane_range : int
var _heading : int
var _facing : float
var _height : float
var _shadow_depth : float
func configure ( content : LegacyLibrary , values : Array , source : CombatFighter , spirit_box : Rect2 ,
  random : RandomNumberGenerator , saved : Dictionary = { } ) -> void :
 source_id = source . editor_id
 power = int ( content . row ( 4 , source . data_id ) . values [ 24 ] )
 var pitch = ( Vector2 ( float ( values [ 8 ] ) / 10.0 , 0 ) * ProjectileRules . DEGREE ) . x
 var speed = float ( values [ 6 ] ) / 10.0
 _flight_speed = int ( Vector2 ( cos ( pitch ) * speed , 0 ) . x )
 _height_speed = absi ( int ( sin ( pitch ) * speed ) )
 _plane_range = int ( values [ 17 ] )
 _art . configure ( content , int ( values [ 2 ] [ 0 ] ) , false , int ( values [ 2 ] [ 1 ] ) )
 if int ( values [ 22 ] ) != 1 :
  _shadow = LegacyActor . ground_shadow ( content )
  add_child ( _shadow )
 add_child ( _art )
 if saved . is_empty ( ) :
  position = source . position
  _height = source . body_rect ( ) . get_center ( ) . y - source . position . y
  _shadow_depth = maxf ( - _height , int ( spirit_box . size . y * 0.5 ) ) + 50.0
  _facing = source . scale . x
  var unit = Vector2 ( float ( random . randi ( ) >> 1 ) / 2147483648.0 , 0 )
  _heading = int ( ( unit * 181.0 - Vector2 ( 90 , 0 ) ) . x )
 else :
  position = Vector2 ( saved . position [ 0 ] , saved . position [ 1 ] )
  _height = float ( saved . height )
  _shadow_depth = float ( saved . depth )
  _facing = float ( saved . facing )
  _heading = int ( saved . heading )
  _art . show_sequence ( _art . action , int ( saved . cursor ) )
  _art . ticks_left = float ( saved . ticks_left )
  _art . playing = true
 _refresh_art ( )
func step ( target : Vector2 , body : Rect2 , random : RandomNumberGenerator , animation_step : float ) -> bool :
 var turn = EquipmentRules . roll_value ( 25 , 30 , random )
 _heading = ProjectileRules . homing_angle ( _heading , target - position , turn , 25 )
 var radians = ( Vector2 ( _heading , 0 ) * ProjectileRules . DEGREE ) . x
 position += Vector2 ( cos ( radians ) , - sin ( radians ) ) * _flight_speed
 var target_height = body . get_center ( ) . y - target . y
 _height = target_height if absi ( int ( _height - target_height ) ) <= _height_speed else move_toward ( _height , target_height , _height_speed )
 _refresh_art ( )
 var index = int ( _art . record . frame_box_indices [ _art . frame_id ] [ 1 ] )
 var attack = CombatRules . world_box ( _art . record . attack_boxes [ index ] , position + Vector2 ( 0 , _height ) , _facing )
 if attack . has_area ( ) and body . has_area ( ) and attack . intersects ( body , true ) and ProjectileRules . plane_matches ( _art . current_frame_event ( ) , position . y , target . y , _plane_range ) :
  return true
 _art . advance ( animation_step )
 return false
func _refresh_art ( ) -> void :
 var angle = deg_to_rad ( 180 - _heading if _facing < 0 else - _heading )
 _art . transform = Transform2D ( angle , Vector2 ( _facing , 1 ) , 0.0 , Vector2 ( 0 , _height ) )
 if _shadow != null :
  var size = BattleVisualRules . projectile_shadow_scale ( _height , _shadow_depth )
  _shadow . visible = size != 0.0
  if size != 0.0 : _shadow . scale = Vector2 . ONE * size
func checkpoint ( ) -> Dictionary :
 return { "source" : source_id , "position" : [ position . x , position . y ] , "height" : _height , "depth" : _shadow_depth ,
  "facing" : _facing , "heading" : _heading , "cursor" : _art . cursor , "ticks_left" : _art . ticks_left }
