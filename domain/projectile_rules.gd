class_name ProjectileRules
extends RefCounted
const HERO_PROJECTILES = {
 22 : [ 11 , 58 , 59 , 60 ] ,
 23 : [ 43 , 44 , 45 , 50 , 51 , 52 , 53 ] ,
 24 : [ 1 , 4 , 8 , 37 , 38 , 39 , 40 , 41 , 42 , 80 , 81 ] ,
 146 : [ 70 ] ,
}
const ENEMY_PROJECTILES = {
 26 : [ 0 , 19 ] ,
 29 : [ 22 , 23 , 24 , 25 , 77 ] ,
 31 : [ 15 , 16 , 17 , 18 ] ,
 35 : [ 26 , 27 , 28 , 29 , 30 , 75 ] ,
 37 : [ 12 , 14 ] ,
 38 : [ 13 ] ,
 50 : [ 20 ] ,
 55 : [ 31 , 32 , 33 ] ,
 56 : [ 36 ] ,
 66 : [ 46 , 47 ] ,
 67 : [ 48 , 49 ] ,
 71 : [ 54 , 55 , 56 ] ,
 72 : [ 57 ] ,
 93 : [ 61 , 62 , 63 , 74 ] ,
 95 : [ 65 ] ,
 96 : [ 66 , 67 , 68 , 69 ] ,
 99 : [ 71 , 72 , 73 , 78 , 79 ] ,
 100 : [ 70 ] ,
 101 : [ 76 ] ,
 130 : [ 82 ] ,
 133 : [ 93 , 94 ] ,
 134 : [ 95 ] ,
 138 : [ 83 , 84 ] ,
 143 : [ 87 , 89 ] ,
 144 : [ 91 , 92 ] ,
}
const SOUL_PROJECTILES = { 29 : [ 22 , 24 , 25 , 77 ] , 35 : [ 75 ] , 93 : [ 61 , 62 , 74 ] , 99 : [ 73 , 78 , 79 ] , 144 : [ 91 ] }
const TAISHANG_FURNACE_ID = 91
const MAP_LIFETIME = 0
const TIMED_LIFETIME = 1
const ANIMATION_LIFETIME = 2
const BIRTH = 0
const FLIGHT = 1
const DEATH = 2
const MAX_CHECKPOINT_PROJECTILES = 4096
const ATTACK_STATS = [ "attack" , "attack_percent" , "critical" , "hit" , "level" ]
const HOMING = 1
const DEGREE = 0.01745329238474369
const ANGLE_DIVISOR = 3.140000104904175
static func emitted_ids ( animation : int , hero : bool ) -> Array :
 return HERO_PROJECTILES . get ( animation , [ ] ) if hero else ENEMY_PROJECTILES . get ( animation , [ ] )
static func target_group ( owner_group : int ) -> int :
 match owner_group :
  -1 : return 3
  1 : return 2
 return 1
static func parameter ( event : Dictionary , id : int , fallback : int = 0 ) -> int :
 var indexed : Variant = event . get ( "runtime_parameters" )
 if indexed != null : return indexed . get ( id , fallback )
 for entry in event . parameters :
  if int ( entry [ 0 ] ) == id : return int ( entry [ 1 ] )
 return fallback
static func is_key_frame ( event : Dictionary ) -> bool :
 if event . has ( "runtime_key_frame" ) : return event . runtime_key_frame
 for i in 6 :
  if int ( event . flags [ i ] ) != 0 : return true
 return false
static func signed_flag ( value : int ) -> int :
 return value - 256 if value > 127 else value
static func anchor ( event : Dictionary , owner_position : Vector2 , facing : float , body_height : float = 0.0 ) -> Vector3 :
 var center : Variant = null
 var ground_offset = 0.0
 for zone in event . rectangles :
  if int ( zone [ 0 ] ) == 2 :
   center = Vector2 ( ( float ( zone [ 1 ] ) + float ( zone [ 3 ] ) * 0.5 ) * facing , float ( zone [ 2 ] ) + float ( zone [ 4 ] ) * 0.5 )
  elif int ( zone [ 0 ] ) == 5 :
   ground_offset = float ( zone [ 2 ] ) + float ( zone [ 4 ] ) * 0.5
 if center == null : return Vector3 ( owner_position . x , owner_position . y , body_height )
 return Vector3 ( owner_position . x + center . x , owner_position . y + ground_offset , minf ( 0.0 , center . y - ground_offset ) )
static func motion ( values : Array , facing : float ) -> Vector3 :
 var speed = float ( values [ 6 ] ) * 0.1
 if speed == 0.0 : return Vector3 . ZERO
 var angle = float ( values [ 9 ] ) * 0.1
 if ( facing < 0 and angle < 90.0 ) or ( facing > 0 and angle > 90.0 ) : angle = 180.0 - angle
 var radians = Vector2 ( float ( values [ 8 ] ) * 0.1 , angle ) * DEGREE
 var ground_speed = Vector2 ( cos ( radians . x ) * speed , 0 ) . x
 return Vector3 ( cos ( radians . y ) * ground_speed , - sin ( radians . y ) * ground_speed , - sin ( radians . x ) * speed )
static func plane_matches ( event : Dictionary , bullet_y : float , target_y : float , default_range : int ) -> bool :
 for zone in event . rectangles :
  if int ( zone [ 0 ] ) == 3 :
   var top = bullet_y + float ( zone [ 2 ] )
   return target_y >= top and target_y <= top + float ( zone [ 4 ] )
 var distance = parameter ( event , 3 , default_range if default_range != 0 else 50 )
 return distance == 0 or absi ( int ( bullet_y - target_y ) ) <= distance
static func motion_angle ( direction : Vector2 ) -> float :
 var raw = Vector2 ( atan2 ( - direction . x , - direction . y ) * 180.0 / ANGLE_DIVISOR , 0 )
 return ( raw + Vector2 ( 90 , 0 ) ) . x
static func homing_angle ( current : int , direction : Vector2 , turn : int , snap_threshold : int = 5 ) -> int :
 var angle = motion_angle ( direction )
 if angle < 0.0 : angle = ( Vector2 ( angle , 0 ) + Vector2 ( 360 , 0 ) ) . x
 var difference = int ( ( Vector2 ( angle , 0 ) - Vector2 ( current , 0 ) ) . x )
 if absi ( difference ) < snap_threshold : return posmod ( int ( angle ) , 360 )
 var sign_of_turn = signi ( difference )
 if absi ( difference ) > 180 : sign_of_turn = - sign_of_turn
 return posmod ( current + sign_of_turn * turn , 360 )
static func has_action ( reference : Array ) -> bool :
 return int ( reference [ 0 ] ) >= 0 and int ( reference [ 1 ] ) >= 0
static func valid_collection ( library : LegacyLibrary , items : Variant , owner_animations : Dictionary , soul_animation : int = -1 ) -> bool :
 if not items is Array or items . size ( ) > MAX_CHECKPOINT_PROJECTILES : return false
 var seen : Dictionary = { }
 for item in items :
  if not item is Dictionary or not SaveValidator . integer ( item . get ( "source" , -1 ) , -1 ) : return false
  var owner = int ( item . get ( "source" , -1 ) )
  if not owner_animations . has ( owner ) or ( owner >= 0 and not item . has ( "serial" ) ) : return false
  var allowed = emitted_ids ( int ( owner_animations [ owner ] ) , owner == -1 )
  if owner == -1 and soul_animation >= 0 : allowed = allowed + SOUL_PROJECTILES . get ( soul_animation , [ ] )
  if not _valid_snapshot ( library , item , allowed ) : return false
  var serial = int ( item . get ( "serial" , - int ( item . id ) ) )
  if seen . has ( serial ) : return false
  seen [ serial ] = true
 return true
static func _valid_snapshot ( library : LegacyLibrary , item : Variant , allowed : Array ) -> bool :
 if not item is Dictionary or not SaveValidator . integer ( item . get ( "id" ) ) or not int ( item . id ) in allowed : return false
 if not SaveValidator . pair ( item . get ( "position" ) ) or not SaveValidator . number ( item . get ( "facing" ) , -1 , 1 ) or absf ( float ( item . facing ) ) != 1.0 : return false
 if not SaveValidator . integer ( item . get ( "phase" ) , BIRTH , DEATH ) : return false
 var values : Array = library . row ( 7 , int ( item . id ) ) . values
 if item . has ( "target_group" ) and not SaveValidator . integer ( item . target_group , 1 , 3 ) : return false
 var homing = int ( values [ 4 ] ) == HOMING
 var moving_height = homing or int ( values [ 10 ] ) != 0
 if moving_height :
  var flight : Variant = item . get ( "flight" )
  if not flight is Array or flight . size ( ) != 3 : return false
  if not SaveValidator . integer ( flight [ 0 ] , -90 if homing else 0 , 359 ) or not SaveValidator . integer ( flight [ 1 ] , 0 , int ( values [ 5 ] ) ) : return false
  if not SaveValidator . number ( flight [ 2 ] , -8192 , 8192 ) : return false
 elif item . has ( "flight" ) :
  return false
 if item . has ( "terrain_alpha" ) and ( int ( values [ 23 ] ) == 1 or not SaveValidator . integer ( item . terrain_alpha , 5 , 255 )
   or ( 255 - int ( item . terrain_alpha ) ) % 10 != 0 ) : return false
 if item . has ( "shadow_depth" ) and ( int ( values [ 22 ] ) == 1 or not SaveValidator . number ( item . shadow_depth , -8192 , 8192 ) ) :
  return false
 if item . has ( "serial" ) :
  if not SaveValidator . integer ( item . serial , 1 ) or not SaveValidator . number ( item . get ( "height" ) , -8192 , 0 ) : return false
  if not SaveValidator . integer ( item . get ( "delay" ) , -1 , 20 ) : return false
  var lifetime = int ( values [ 13 ] ) + 1 if int ( values [ 11 ] ) == TIMED_LIFETIME else 0
  if not SaveValidator . integer ( item . get ( "move_ticks" ) , 0 , lifetime ) : return false
  if not SaveValidator . integer ( item . get ( "collision_step" ) , 0 , maxi ( 0 , int ( values [ 21 ] ) - 1 ) ) : return false
 elif not int ( item . id ) in [ 11 , 60 ] or not SaveValidator . number ( item . get ( "height" ) , -10 , 0 ) or int ( item . phase ) > FLIGHT :
  return false
 if int ( item . phase ) == DEATH and int ( values [ 11 ] ) != TIMED_LIFETIME and int ( values [ 12 ] ) != 1 and int ( values [ 10 ] ) <= 0 and int ( values [ 8 ] ) >= 0 : return false
 if not item . get ( "stats" ) is Dictionary or item . stats . size ( ) != ATTACK_STATS . size ( ) : return false
 for key in ATTACK_STATS :
  if not SaveValidator . integer ( item . stats . get ( key ) , -9007199254740990.0 ) : return false
 var reference : Array = values [ int ( item . phase ) + 1 ]
 if not has_action ( reference ) : return false
 var animation = library . animation ( int ( reference [ 0 ] ) )
 var action = int ( reference [ 1 ] )
 if not SaveValidator . integer ( item . get ( "cursor" ) , 0 , LegacyLibrary . action_frame_count ( animation , action , true ) - 1 ) : return false
 if not SaveValidator . integer ( item . get ( "frame_extension" , 0 ) , 0 , LegacyActor . MAX_FRAME_EXTENSION ) : return false
 var index = int ( animation . action_offsets [ action ] ) / 2 + int ( item . cursor )
 var duration = maxi ( 1 , ( ( ( int ( animation . timeline [ index ] [ 0 ] ) >> 10 ) & 31 ) + int ( item . get ( "frame_extension" , 0 ) ) ) * 2 )
 return SaveValidator . integer ( item . get ( "ticks_left" ) , 1 , duration )
static func valid_air ( value : Variant ) -> bool :
 if not value is Array or value . size ( ) != 4 : return false
 return SaveValidator . number ( value [ 0 ] , -8192 , 1 ) and SaveValidator . number ( value [ 1 ] , -8192 , 8192 ) and SaveValidator . number ( value [ 2 ] , 0 , 8192 ) and SaveValidator . number ( value [ 3 ] , -8192 , 8192 )
