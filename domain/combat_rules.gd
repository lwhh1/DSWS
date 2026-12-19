class_name CombatRules
extends RefCounted
const HERO_LEVEL_ATTACK_GAIN = 20
const HERO_LEVEL_DEFENSE_GAIN = 5
const HERO_LEVEL_HP_GROWTH_DIVISOR = 50
static func compare_ai ( left : float , operation : int , right : float ) -> bool :
 match operation :
  1 : return left == right
  2 : return left != right
  3 : return left > right
  4 : return left >= right
  5 : return left < right
  6 : return left <= right
  7 : return right != 0 and int ( left ) % int ( right ) == 0
 return false
static func has_id ( values : Array , expected : int ) -> bool :
 for value in values :
  if int ( value ) == expected :
   return true
 return false
static func enemy_stats ( values : Array ) -> Dictionary :
 return { "hp" : int ( values [ 12 ] ) , "max_hp" : int ( values [ 12 ] ) , "attack" : int ( values [ 13 ] ) ,
  "defense" : int ( values [ 14 ] ) , "hit" : int ( values [ 15 ] ) , "dodge" : int ( values [ 16 ] ) ,
  "critical" : int ( values [ 17 ] ) , "level" : int ( values [ 2 ] ) , "attack_percent" : 0 ,
  "resource" : 0 , "max_resource" : 0 , "speed_percent" : 100 }
## 人物升级 HP 成长固定为原每级成长 ÷50（先乘等级再整除，向下取整；原 4 行成长 350/300/270/290，1 级增量 7/6/5/5；非整除按累计向下取整）。
static func hero_level_hp_growth ( growth_per_level : int , level : int ) -> int :
 @warning_ignore ( "integer_division" )
 return maxi ( 0 , growth_per_level ) * maxi ( 0 , level ) / HERO_LEVEL_HP_GROWTH_DIVISOR
static func hero_base_max_hp ( row : Array , level : int ) -> int :
 return int ( row [ 2 ] ) + hero_level_hp_growth ( int ( row [ 3 ] ) , level )
## 人物升级攻击/防御：英雄表 v[29]/v[31] 基础值为 0，原成长列 v[30]/v[32] 实测 4 行均为 0；
## 按“每级 +20 攻击 / +5 防御”以固定常量替换成长列（不与原表成长叠加）。
static func hero_base_attack ( row : Array , level : int ) -> int :
 return int ( row [ 29 ] ) + HERO_LEVEL_ATTACK_GAIN * maxi ( 0 , level )
static func hero_base_defense ( row : Array , level : int ) -> int :
 return int ( row [ 31 ] ) + HERO_LEVEL_DEFENSE_GAIN * maxi ( 0 , level )
static func hero_stats ( library : LegacyLibrary , state : Dictionary ) -> Dictionary :
 var v : Array = library . row ( 3 , int ( state . hero ) ) . values
 var level = int ( state . level )
 var stats = { "max_hp" : hero_base_max_hp ( v , level ) ,
  "attack" : hero_base_attack ( v , level ) , "defense" : hero_base_defense ( v , level ) ,
  "hit" : int ( v [ 8 ] ) + int ( v [ 9 ] ) * level , "dodge" : int ( v [ 10 ] ) + int ( v [ 11 ] ) * level ,
  "critical" : int ( v [ 12 ] ) + int ( v [ 13 ] ) * level , "level" : level ,
  "attack_percent" : int ( v [ 0 ] ) + int ( v [ 1 ] ) * level ,
  "defense_percent" : int ( v [ 4 ] ) + int ( v [ 5 ] ) * level ,
  "max_resource" : int ( v [ 6 ] ) + int ( v [ 7 ] ) * level , "speed_percent" : int ( v [ 28 ] ) }
 var equipped_items : Array = [ ]
 var equipped_uids : Dictionary = { }
 for uid in state . equipped . values ( ) : equipped_uids [ int ( uid ) ] = true
 for item in state . equipment :
  if not equipped_uids . has ( int ( item . uid ) ) :
   continue
  equipped_items . append ( item )
  var rolled : Dictionary = item . get ( "stats" , { } )
  for name in rolled :
   stats [ name ] = int ( stats . get ( name , 0 ) ) + int ( rolled [ name ] )
  var mounted = EquipmentRules . mounted_stats ( library , item )
  for name in mounted :
   stats [ name ] = int ( stats . get ( name , 0 ) ) + int ( mounted [ name ] )
 var effects = EquipmentRules . equipped_effects ( library , equipped_items )
 var rare_stats = EquipmentRules . static_stats ( effects )
 for name in rare_stats :
  stats [ name ] = int ( stats . get ( name , 0 ) ) + int ( rare_stats [ name ] )
 var fragment = int ( state . get ( "active_soul" , -1 ) )
 var soul_level = SoulService . level ( state , fragment )
 if soul_level >= 0 :
  var soul_row = SoulService . linked_row ( library , fragment )
  if not soul_row . is_empty ( ) :
   var soul_stats = SoulService . properties ( soul_row , soul_level )
   for property in soul_stats :
    var name : String = EquipmentRules . STAT_KEYS [ int ( property ) - 13 ]
    stats [ name ] = int ( stats [ name ] ) + int ( soul_stats [ property ] )
 stats . damage_effects = EquipmentRules . damage_effects ( effects )
 CombatControlRules . configure_stats ( stats , effects )
 stats . max_hp = health_limit ( int ( stats . max_hp ) , int ( stats . defense_percent ) )
 stats . hp = stats . max_hp
 stats . resource = stats . max_resource
 return stats
static func health_limit ( raw_hp : int , bone : int ) -> int :
 var values = PackedFloat32Array ( [ raw_hp , bone ] )
 values [ 1 ] /= 2500.0
 values [ 1 ] += 1.0
 values [ 0 ] *= values [ 1 ]
 return int ( values [ 0 ] )
static func roll_equipment ( values : Array , random : RandomNumberGenerator ) -> Dictionary :
 return EquipmentRules . roll_base ( values , random )
static func roll_damage ( attacker : Dictionary , defender : Dictionary , frame_percent : int ,
  random : RandomNumberGenerator , skill_percent : int = 0 , skill_flat : int = 0 ,
  projectile : bool = false , soul_bonus : int = 0 , weakness : Vector2i = Vector2i . ZERO ,
  critical_bonus : int = 0 , shadow_percent : int = 0 ) -> Dictionary :
 var critical_roll = EquipmentRules . roll_value ( 0 , 10000 , random )
 var rolls : Dictionary = { }
 if critical_roll <= int ( attacker . critical ) and attacker . get ( "damage_effects" , { } ) . has ( "15" ) :
  rolls [ "15" ] = EquipmentRules . roll_value ( 0 , 100 , random )
 var spread_roll = float ( int ( random . randi ( ) >> 1 ) ) / 2147483648.0
 if defender . get ( "damage_effects" , { } ) . has ( "13" ) :
  rolls [ "13" ] = EquipmentRules . roll_value ( 0 , 100 , random )
 return damage ( attacker , defender , frame_percent , critical_roll , spread_roll , skill_percent , skill_flat , rolls ,
  projectile , soul_bonus , weakness , critical_bonus , shadow_percent )
static func proc_value ( effects : Dictionary , type : int , random : RandomNumberGenerator ) -> int :
 if effects . is_empty ( ) : return 0
 var effect : Dictionary = effects . get ( str ( type ) , { } )
 if effect . is_empty ( ) or EquipmentRules . roll_value ( 0 , 100 , random ) >= int ( effect . chance ) : return 0
 return int ( effect . value )
static func projectile_misses ( hit : int , dodge : int , roll : int ) -> bool :
 return hit - dodge <= roll
static func damage ( attacker : Dictionary , defender : Dictionary , frame_percent : int ,
  critical_roll : int , spread_roll : float , skill_percent : int = 0 , skill_flat : int = 0 ,
  trigger_rolls : Dictionary = { } , projectile : bool = false , soul_bonus : int = 0 ,
  weakness : Vector2i = Vector2i . ZERO , critical_bonus : int = 0 , shadow_percent : int = 0 ) -> Dictionary :
 var numbers : Vector4 = Vector4 ( maxf ( 0 , float ( defender . defense ) ) , maxf ( 1 , float ( attacker . level ) ) ,
  float ( attacker . attack ) , float ( attacker . attack_percent ) )
 if weakness != Vector2i . ZERO :
  var changes : Vector2 = Vector2 ( numbers . z * weakness . x , numbers . x * weakness . y )
  changes . x /= 100.0
  changes . y /= 100.0
  numbers . z -= changes . x
  numbers . x -= changes . y
 numbers . w /= 2500.0
 numbers . w += 1.0
 numbers . y *= 200.0
 numbers . y += numbers . x
 numbers . x /= numbers . y
 numbers . x = 1.0 - numbers . x
 numbers . z = numbers . z + numbers . w if projectile else numbers . z * numbers . w
 numbers . z *= numbers . x
 var value = int ( numbers . z )
 var critical = critical_roll <= int ( attacker . critical )
 var triggered : Array [ int ] = [ ]
 if critical :
  var extra : Dictionary = attacker . get ( "damage_effects" , { } ) . get ( "15" , { } )
  numbers . x = critical_bonus
  if not extra . is_empty ( ) and trigger_rolls . has ( "15" ) and int ( trigger_rolls [ "15" ] ) < int ( extra . chance ) :
   numbers . x += int ( extra . value )
   triggered . append ( 15 )
  numbers . x /= 100.0
  numbers . x += 1.25
  numbers . y = value
  numbers . y *= numbers . x
  value = int ( numbers . y )
 numbers . x = value
 numbers . x *= 5.0
 numbers . x /= 100.0
 var spread = int ( numbers . x )
 numbers . y = spread * 2 + 1
 numbers . x = spread_roll
 numbers . x *= numbers . y
 value += int ( numbers . x ) - spread
 var percent = frame_percent + skill_percent if frame_percent > 0 else 100 + skill_percent
 if percent > 0 :
  var product = ( value * percent ) & 4294967295
  if product > 2147483647 : product -= 4294967296
  numbers . x = product
  numbers . x /= 100.0
  value = int ( numbers . x )
 if skill_flat > 0 : value += skill_flat
 if shadow_percent > 0 : value = value * shadow_percent / 100
 if soul_bonus > 0 :
  numbers . x = soul_bonus
  numbers . x /= 100.0
  numbers . y = value
  numbers . x *= numbers . y
  numbers . y += numbers . x
  value = int ( numbers . y )
 var reduction : Dictionary = defender . get ( "damage_effects" , { } ) . get ( "13" , { } )
 if not reduction . is_empty ( ) and trigger_rolls . has ( "13" ) and int ( trigger_rolls [ "13" ] ) < int ( reduction . chance ) :
  value -= int ( reduction . value )
  triggered . append ( 13 )
 return { "amount" : maxi ( 1 , value ) , "critical" : critical , "triggered_effects" : triggered }
static func world_box ( box : Array , origin : Vector2 , facing : float ) -> Rect2 :
 var first = Vector2 ( float ( box [ 0 ] ) * facing , float ( box [ 1 ] ) ) + origin
 var second = Vector2 ( float ( box [ 2 ] ) * facing , float ( box [ 3 ] ) ) + origin
 return Rect2 ( first , second - first ) . abs ( )
