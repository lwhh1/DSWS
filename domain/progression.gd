class_name Progression
extends RefCounted
const MAX_LEVEL = 88
static func threshold ( content : LegacyLibrary , hero_id : int , level : int ) -> int :
 var values : Array = content . row ( 3 , hero_id ) . values
 var total = int ( values [ 22 ] )
 for column in range ( 23 , 27 ) :
  total = total * level + int ( values [ column ] )
 return total
static func settle ( content : LegacyLibrary , next_state : Dictionary ) -> int :
 var hero_id = int ( next_state . hero )
 var previous = int ( next_state . level )
 var level = previous
 while level < MAX_LEVEL and int ( next_state . xp ) >= threshold ( content , hero_id , level ) :
  level += 1
 next_state . level = level
 next_state . skill_points = int ( next_state . get ( "skill_points" , 0 ) ) + level - previous
 return level - previous
static func bar ( content : LegacyLibrary , state : Dictionary ) -> Vector2i :
 var level = int ( state . level )
 var previous = threshold ( content , int ( state . hero ) , level - 1 ) if level > 1 else 0
 var target = threshold ( content , int ( state . hero ) , level )
 var capacity = maxi ( 1 , target - previous )
 return Vector2i ( capacity if level >= MAX_LEVEL else clampi ( int ( state . xp ) - previous , 0 , capacity ) , capacity )
