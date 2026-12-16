class_name LegacyHeadPlacement
extends RefCounted
const ERLANG_MOVEMENT_OFFSET = Vector2 ( -2.0 , -4.0 )
static var _erlang_movement_frames : Dictionary = { }
static func offset ( animation_id : int , frame_id : int , graphic : int , part : int , record : Dictionary ) -> Vector2 :
 if animation_id != 99 or graphic != 310 or part != 13 : return Vector2 . ZERO
 if _erlang_movement_frames . is_empty ( ) :
  for action in [ 11 , 12 ] :
   var start = int ( record . action_offsets [ action ] ) / 2
   for slot in range ( start , start + int ( record . action_lengths [ action ] ) ) :
    _erlang_movement_frames [ int ( record . timeline [ slot ] [ 1 ] ) ] = true
 return ERLANG_MOVEMENT_OFFSET if _erlang_movement_frames . has ( frame_id ) else Vector2 . ZERO
