class_name CombatProjectile
extends Node2D
var id : int
var serial : int
var owner_fighter : CombatFighter
var target_group : int
var attack_stats : Dictionary = { }
var _content : LegacyLibrary
var _values : Array
var _art = LegacyActor . new ( )
var _shadow : LegacyActor
var _shadow_depth : float
var _phase : int
var _lifetime : int
var _facing : float
var _art_facing : float
var _height : float
var _motion : Vector3
var _heading : int
var _gravity : float
var _homing : bool
var _homing_left : int
var _homing_speed : float
var _homing_rise : int
var _terrain_alpha : int = -1
var _delay : int
var _move_ticks : int
var _collision_step : int
var _collision_frequency : int
func configure ( library : LegacyLibrary , bullet_id : int , sequence : int , source : CombatFighter , point : Vector3 ,
  delay : int = -1 , heading_seed : int = 0 ) -> void :
 _content = library
 id = bullet_id
 serial = sequence
 owner_fighter = source
 target_group = ProjectileRules . target_group ( source . group_id )
 _values = library . row ( 7 , id ) . values
 _lifetime = int ( _values [ 11 ] )
 _collision_frequency = maxi ( 1 , int ( _values [ 21 ] ) )
 _homing = int ( _values [ 4 ] ) == ProjectileRules . HOMING
 _gravity = Vector2 ( float ( _values [ 10 ] ) * 0.1 , 0 ) . x
 position = Vector2 ( point . x , point . y )
 _height = point . z
 _delay = delay
 visible = _delay < 0
 _set_facing ( source . scale . x , heading_seed )
 var stats = source . damage_stats ( )
 for key in ProjectileRules . ATTACK_STATS : attack_stats [ key ] = int ( stats [ key ] )
 _art . allow_empty_action_frame = true
 add_child ( _art )
 var first = ProjectileRules . BIRTH if ProjectileRules . has_action ( _values [ 1 ] ) else ProjectileRules . FLIGHT
 _play_phase ( first )
 if int ( _values [ 22 ] ) != 1 :
  _shadow_depth = _initial_shadow_depth ( source . arena )
  _shadow = LegacyActor . ground_shadow ( library )
  add_child ( _shadow )
  _update_shadow_scale ( )
func _update_shadow_scale ( ) -> void :
 if _shadow == null : return
 var size = BattleVisualRules . projectile_shadow_scale ( _height , _shadow_depth )
 _shadow . visible = size != 0.0
 if size != 0.0 : _shadow . scale = Vector2 . ONE * size
func _initial_shadow_depth ( battle : CombatArena ) -> float :
 if _homing :
  var extent = - _height
  for fighter in battle . fighters :
   if fighter . group_id == target_group and not fighter . waiting_for_activation :
    extent = maxf ( extent , int ( fighter . body_rect ( ) . size . y * 0.5 ) )
  return extent + 50.0
 if _gravity > 0.0 :
  var arc = Vector2 ( _motion . z , - _height )
  while arc . x < 0.0 :
   arc . x += _gravity
   arc . y -= arc . x
  return arc . y + 50.0
 return BattleVisualRules . projectile_shadow_depth ( position . y , battle . map_view . pixel_size . y )
func _set_facing ( facing : float , heading_seed : int = 0 ) -> void :
 _facing = facing
 _art_facing = 1.0 if int ( _values [ 20 ] ) == 1 else facing
 _motion = ProjectileRules . motion ( _values , facing )
 _heading = _projected_heading ( )
 if _homing :
  var angle = Vector2 ( float ( heading_seed ) / 2147483648.0 , 0 ) * 181.0 - Vector2 ( 90 , 0 )
  _heading = int ( angle . x ) + ( 180 if facing < 0 else 0 )
  _homing_left = int ( _values [ 5 ] )
  var pitch = ( Vector2 ( float ( _values [ 8 ] ) * 0.1 , 0 ) * ProjectileRules . DEGREE ) . x
  var speed = float ( _values [ 6 ] ) * 0.1
  _homing_speed = Vector2 ( cos ( pitch ) * speed , 0 ) . x
  _homing_rise = absi ( int ( sin ( pitch ) * speed ) )
  _motion . z = _homing_rise
  _set_homing_direction ( )
func _projected_heading ( ) -> int :
 if _motion == Vector3 . ZERO : return 0 if _facing > 0 else 180
 return posmod ( int ( ProjectileRules . motion_angle ( Vector2 ( _motion . x , _motion . y + _motion . z ) ) ) , 360 )
func _set_homing_direction ( ) -> void :
 var radians = ( Vector2 ( _heading , 0 ) * ProjectileRules . DEGREE ) . x
 _motion . x = cos ( radians ) * _homing_speed
 _motion . y = - sin ( radians ) * _homing_speed
func _art_angle ( ) -> float :
 if _motion == Vector3 . ZERO : return 0.0
 return deg_to_rad ( 180 - _heading if _facing < 0 else - _heading )
func matches_plane ( event : Dictionary , target_y : float ) -> bool :
 return ProjectileRules . plane_matches ( event , position . y , target_y , int ( _values [ 17 ] ) )
func art_facing ( ) -> float :
 return _art_facing
func _play_phase ( phase : int ) -> void :
 _phase = phase
 var reference : Array = _values [ phase + 1 ]
 if _art . library == null or _art . animation_id != int ( reference [ 0 ] ) :
  _art . configure ( _content , int ( reference [ 0 ] ) , false , -1 )
 var repeat = phase == ProjectileRules . FLIGHT and _lifetime != ProjectileRules . ANIMATION_LIFETIME
 _art . play ( int ( reference [ 1 ] ) , repeat , true )
 var rotated = phase == ProjectileRules . FLIGHT or ( phase == ProjectileRules . DEATH and int ( _values [ 24 ] ) == 1 )
 var angle = _art_angle ( ) if rotated else 0.0
 _art . transform = Transform2D ( angle , Vector2 ( _art_facing , 1 ) , 0.0 , Vector2 ( 0 , _height ) )
func _move_flight ( battle : CombatArena ) -> void :
 var previous_height = _height
 var previous_heading = _heading
 if _homing :
  if _homing_left > 0 :
   _homing_left -= 1
   var target = battle . projectile_target ( position , target_group )
   if target != null :
    _heading = ProjectileRules . homing_angle ( _heading , target . position - position , EquipmentRules . roll_value ( 5 , 10 , battle . random ) )
    _set_homing_direction ( )
    _motion . z += _homing_rise
    var goal = target . body_rect ( ) . get_center ( ) . y - target . position . y
    _height = goal if absi ( int ( _height - goal ) ) <= _motion . z else move_toward ( _height , goal , _motion . z )
  position += Vector2 ( _motion . x , _motion . y )
 else :
  _motion . z += _gravity
  var next = Vector3 ( position . x , position . y , _height ) + _motion
  position = Vector2 ( next . x , next . y )
  _height = next . z
  if _gravity != 0.0 : _heading = _projected_heading ( )
 if _heading != previous_heading :
  _art . transform = Transform2D ( _art_angle ( ) , Vector2 ( _art_facing , 1 ) , 0.0 , Vector2 ( 0 , _height ) )
 elif _height != previous_height :
  _art . position . y = _height
 if _height != previous_height : _update_shadow_scale ( )
func step ( battle : CombatArena , animation_step : float = 1.0 ) -> bool :
 if _delay > 0 :
  _delay -= 1
  if _delay == 0 and int ( _values [ 18 ] ) == 1 : position = battle . hero . position
  return true
 if _delay == 0 :
  _delay = -1
  visible = true
 if _phase == ProjectileRules . DEATH and _shadow != null : _shadow . hide ( )
 var collision_enabled = true
 if _phase == ProjectileRules . FLIGHT :
  if _motion != Vector3 . ZERO or _homing or _gravity != 0.0 : _move_flight ( battle )
  if _terrain_alpha > 0 :
   _terrain_alpha -= 10
   if _terrain_alpha < 0 : return false
   _art . modulate . a = _terrain_alpha / 255.0
   collision_enabled = false
  elif not _homing and int ( _values [ 23 ] ) != 1 and battle . map_view . projectile_left_plane ( position , _heading ) :
   _terrain_alpha = 255
 var overlap = false
 var index = int ( _art . record . action_offsets [ _art . action ] ) / 2 + _art . cursor
 var duration = maxi ( 1 , ( ( ( int ( _art . record . timeline [ index ] [ 0 ] ) >> 10 ) & 31 ) + _art . frame_extension ) * 2 )
 if _art . ticks_left == duration :
  var event = _art . current_frame_event ( )
  battle . request_frame_shake ( event )
  var sound = int ( event . flags [ 6 ] )
  if sound != 254 : battle . combat_sound_requested . emit ( sound )
  if collision_enabled and _phase != ProjectileRules . BIRTH and ProjectileRules . is_key_frame ( event ) :
   _collision_step += 1
   if _collision_step == _collision_frequency :
    _collision_step = 0
    var box_index = int ( _art . record . frame_box_indices [ _art . frame_id ] [ 1 ] )
    var rect = _world_box ( _art . record . attack_boxes [ box_index ] )
    if rect . has_area ( ) or ProjectileRules . parameter ( event , 0 ) != 0 :
     overlap = battle . projectile_hit_frame ( self , rect , event , _art . cursor )
 if _phase == ProjectileRules . FLIGHT :
  if ( overlap and int ( _values [ 12 ] ) == 1 ) or _height > 0.0 :
   _height = minf ( 0.0 , _height )
   return _begin_death ( )
  match _lifetime :
   ProjectileRules . MAP_LIFETIME :
    if _outside_map ( battle . map_view . pixel_size ) : return false
   ProjectileRules . TIMED_LIFETIME :
    _move_ticks += 1
    if _move_ticks > int ( _values [ 13 ] ) : return _begin_death ( )
 _art . advance ( animation_step )
 if _art . playing : return true
 if _phase != ProjectileRules . BIRTH : return false
 _play_phase ( ProjectileRules . FLIGHT )
 return true
func _world_box ( box : Array ) -> Rect2 :
 return CombatRules . world_box ( box , position + Vector2 ( 0 , _height ) , _art_facing )
func set_frame_extension ( extension : int ) -> void :
 _art . set_frame_extension ( extension )
func _outside_map ( bounds : Vector2 ) -> bool :
 var box_index = int ( _art . record . frame_box_indices [ _art . frame_id ] [ 0 ] )
 var body = _world_box ( _art . record . body_boxes [ box_index ] )
 return body . end . x < 0 or body . end . y < 0 or body . position . x > bounds . x or body . position . y > bounds . y
func _begin_death ( ) -> bool :
 if not ProjectileRules . has_action ( _values [ 3 ] ) : return false
 _play_phase ( ProjectileRules . DEATH )
 return true
func snapshot ( ) -> Dictionary :
 var saved = { "id" : id , "serial" : serial , "position" : [ position . x , position . y ] , "height" : _height , "facing" : _facing ,
  "phase" : _phase , "cursor" : _art . cursor , "ticks_left" : _art . ticks_left , "stats" : attack_stats . duplicate ( ) ,
  "delay" : _delay , "move_ticks" : _move_ticks , "collision_step" : _collision_step }
 if not owner_fighter . hero_controlled : saved . source = owner_fighter . editor_id
 if target_group != ( 1 if owner_fighter . hero_controlled else 2 ) : saved . target_group = target_group
 if _homing or _gravity != 0.0 : saved . flight = [ _heading , _homing_left , _motion . z ]
 if _terrain_alpha > 0 : saved . terrain_alpha = _terrain_alpha
 if _shadow != null : saved . shadow_depth = _shadow_depth
 if _art . frame_extension > 0 : saved . frame_extension = _art . frame_extension
 return saved
func restore_frame ( item : Dictionary ) -> void :
 _set_facing ( float ( item . facing ) )
 target_group = int ( item . get ( "target_group" , 1 if owner_fighter . hero_controlled else 2 ) )
 if item . has ( "flight" ) :
  _heading = int ( item . flight [ 0 ] )
  _homing_left = int ( item . flight [ 1 ] )
  _motion . z = float ( item . flight [ 2 ] )
  if _homing : _set_homing_direction ( )
 _terrain_alpha = int ( item . get ( "terrain_alpha" , -1 ) )
 _move_ticks = int ( item . get ( "move_ticks" , 0 ) )
 _collision_step = int ( item . get ( "collision_step" , 0 ) )
 attack_stats = item . stats . duplicate ( )
 _play_phase ( int ( item . phase ) )
 if _terrain_alpha > 0 : _art . modulate . a = _terrain_alpha / 255.0
 _art . cursor = int ( item . cursor )
 _art . frame_extension = int ( item . get ( "frame_extension" , 0 ) )
 _art . _enter_frame ( )
 var entered_death = _phase == ProjectileRules . DEATH and ( _art . cursor > 0 or float ( item . ticks_left ) < _art . ticks_left )
 _art . ticks_left = float ( item . ticks_left )
 if _shadow != null :
  _shadow_depth = float ( item . get ( "shadow_depth" , _shadow_depth ) )
  _update_shadow_scale ( )
  if entered_death : _shadow . hide ( )
