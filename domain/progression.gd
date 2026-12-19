class_name Progression
extends RefCounted
## 原版 88 级上限对应的曲线边界；1~87 级升级（含 87→88）严格保留原多项式。
const ORIGINAL_MAX_LEVEL = 88
## 89 级起每级所需经验的来源：原 87→88 的单级经验增量。
const FLAT_STEP_SOURCE_LEVEL = 87
## 防溢出安全等级上限（不是原版 88 级截断；正常游玩不可达）。
const MAX_LEVEL = 1000000
## 与 SaveValidator 安全整数上限一致，防止经验入账溢出存档校验。
const SAFE_XP_CAP = 9007199254740990
static func _curve_threshold ( content : LegacyLibrary , hero_id : int , level : int ) -> int :
 var values : Array = content . row ( 3 , hero_id ) . values
 var total = int ( values [ 22 ] )
 for column in range ( 23 , 27 ) :
  total = total * level + int ( values [ column ] )
 return total
static func flat_step ( content : LegacyLibrary , hero_id : int ) -> int :
 return _curve_threshold ( content , hero_id , FLAT_STEP_SOURCE_LEVEL ) - _curve_threshold ( content , hero_id , FLAT_STEP_SOURCE_LEVEL - 1 )
static func threshold ( content : LegacyLibrary , hero_id : int , level : int ) -> int :
 if level >= ORIGINAL_MAX_LEVEL :
  var base_level = ORIGINAL_MAX_LEVEL - 1
  var bounded = clampi ( level , ORIGINAL_MAX_LEVEL , MAX_LEVEL )
  return _curve_threshold ( content , hero_id , base_level ) + flat_step ( content , hero_id ) * ( bounded - base_level )
 return _curve_threshold ( content , hero_id , level )
static func add_xp ( state : Dictionary , amount : int ) -> int :
 var current = clampi ( int ( state . get ( "xp" , 0 ) ) , 0 , SAFE_XP_CAP )
 var addition = clampi ( amount , 0 , SAFE_XP_CAP - current )
 state . xp = current + addition
 return current + addition
static func settle ( content : LegacyLibrary , next_state : Dictionary ) -> int :
 var hero_id = int ( next_state . hero )
 var previous = clampi ( int ( next_state . level ) , 1 , MAX_LEVEL )
 var level = previous
 var xp = int ( next_state . xp )
 var flat_level = ORIGINAL_MAX_LEVEL - 1
 while level < flat_level and level < MAX_LEVEL and xp >= _curve_threshold ( content , hero_id , level ) :
  level += 1
 if level >= flat_level and level < MAX_LEVEL :
  var base = _curve_threshold ( content , hero_id , flat_level )
  var step = flat_step ( content , hero_id )
  if step > 0 and xp >= base :
   var target = flat_level + 1 + ( xp - base ) / step
   level = mini ( MAX_LEVEL , maxi ( level , target ) )
 next_state . level = level
 next_state . skill_points = int ( next_state . get ( "skill_points" , 0 ) ) + maxi ( 0 , level - previous )
 return level - previous
static func bar ( content : LegacyLibrary , state : Dictionary ) -> Vector2i :
 var level = clampi ( int ( state . level ) , 1 , MAX_LEVEL )
 var previous = threshold ( content , int ( state . hero ) , level - 1 ) if level > 1 else 0
 var target = threshold ( content , int ( state . hero ) , level )
 var capacity = maxi ( 1 , target - previous )
 return Vector2i ( clampi ( int ( state . xp ) - previous , 0 , capacity ) , capacity )
