class_name PlayerSkillEffects
extends RefCounted
const STEPS_PER_SECOND = 40
const TYPE_OFFSET = 100
const MARCH = TYPE_OFFSET + 15
const FORTIFY = TYPE_OFFSET + 16
const AGILITY = TYPE_OFFSET + 35
const PHANTOM = TYPE_OFFSET + 32
const RAGE = TYPE_OFFSET + 57
const PHANTOM_LOCKOUT = 199
const PHANTOM_INTERVAL = 3 * STEPS_PER_SECOND
const PHANTOM_DAMAGE = 50
const PHANTOM_RANGE = Vector2 ( 170 , 35 )
const EFFECTS = {
 MARCH : { "role" : 0 , "seconds" : 10 , "speed" : Vector2i ( 20 , 5 ) } ,
 FORTIFY : { "role" : 0 , "seconds" : 10 , "defense" : Vector2i ( 20 , 5 ) } ,
 AGILITY : { "role" : 1 , "seconds" : 8 , "speed" : Vector2i ( 15 , 3 ) , "dodge" : Vector2i ( 600 , 150 ) } ,
 PHANTOM : { "role" : 1 , "seconds" : 12 , "chance" : Vector2i ( 20 , 3 ) } ,
 RAGE : { "role" : 3 , "seconds" : 10 , "attack" : Vector2i ( 25 , 5 ) } ,
}
static func type_for ( values : Array ) -> int :
 var type = TYPE_OFFSET + int ( values [ 4 ] )
 return type if EFFECTS . has ( type ) else -1
static func at_buff_frame ( type : int ) -> bool :
 return type in [ AGILITY , PHANTOM ]
static func duration ( type : int , rank : int ) -> int :
 return ( int ( EFFECTS [ type ] . seconds ) + 2 * ( rank - 1 ) ) * STEPS_PER_SECOND
static func bonus ( type : int , rank : int , property : String ) -> int :
 if rank <= 0 : return 0
 var values : Vector2i = EFFECTS [ type ] [ property ]
 return values . x + ( rank - 1 ) * values . y
static func description ( values : Array ) -> String :
 var type = type_for ( values )
 if type < 0 : return ""
 var rank = int ( values [ 2 ] )
 var seconds = duration ( type , rank ) / STEPS_PER_SECOND
 match type :
  MARCH : return "%d秒内移动速度提高%d%%。" % [ seconds , bonus ( type , rank , "speed" ) ]
  FORTIFY : return "%d秒内防御提高%d%%。" % [ seconds , bonus ( type , rank , "defense" ) ]
  AGILITY : return "%d秒内移动速度提高%d%%，闪避值增加%d。" % [ seconds , bonus ( type , rank , "speed" ) , bonus ( type , rank , "dodge" ) ]
  PHANTOM : return "施放后%d秒内，受到敌人直接伤害时有%d%%概率召出幻影，对同层近身敌人造成%d%%攻击伤害。每%d秒最多触发一次。" % [ seconds , bonus ( type , rank , "chance" ) , PHANTOM_DAMAGE , PHANTOM_INTERVAL / STEPS_PER_SECOND ]
  RAGE : return "%d秒内攻击提高%d%%。" % [ seconds , bonus ( type , rank , "attack" ) ]
 return ""
static func valid_timer ( type : int , timer : Variant , role : int ) -> bool :
 if not timer is Array or timer . size ( ) != 2 : return false
 if type == PHANTOM_LOCKOUT :
  return role == 1 and SaveValidator . integer ( timer [ 0 ] , 1 , PHANTOM_INTERVAL ) and SaveValidator . integer ( timer [ 1 ] , 0 , 0 )
 if int ( EFFECTS [ type ] . role ) != role or not SaveValidator . integer ( timer [ 1 ] , 1 , 5 ) : return false
 return SaveValidator . integer ( timer [ 0 ] , 1 , duration ( type , int ( timer [ 1 ] ) ) )
