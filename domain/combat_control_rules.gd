class_name CombatControlRules
extends RefCounted
const POISON = 21
const STUN = 22
const FREEZE = 23
const BURN = 24
const WEAK_DEFENSE = 25
const WEAK_ATTACK = 26
const SLOW = 27
const CONFUSION = 28
const HEAL = 37
const RESTORE_RESOURCE = 38
const ROOT = 39
const SUPER_ARMOR = 43
const CRITICAL_DAMAGE = 44
const ICE_SHIELD = 45
const ICE_SHIELD_ROW = 389
const RESISTANCE = { POISON : 29 , STUN : 30 , FREEZE : 31 , BURN : 32 , WEAK_DEFENSE : 33 , WEAK_ATTACK : 34 , SLOW : 35 , CONFUSION : 36 , ROOT : 40 }
const EFFECT_ANIMATION = 94
const ACTIONS = { POISON : 7 , STUN : 8 , FREEZE : 4 , BURN : 2 , WEAK_DEFENSE : 9 , WEAK_ATTACK : 11 , SLOW : 13 , HEAL : 19 , RESTORE_RESOURCE : 19 , ROOT : 12 , CRITICAL_DAMAGE : 18 }
const SOUNDS = { STUN : 5016 , FREEZE : 5017 , POISON : 5018 , BURN : 5019 }
const HEAL_SOUND = 5020
const MAX_DURATION = { POISON : 400 , STUN : 280 , FREEZE : 280 , BURN : 600 , WEAK_DEFENSE : 800 , WEAK_ATTACK : 800 ,
 SLOW : 640 , CONFUSION : 400 , HEAL : 24000 , RESTORE_RESOURCE : 24000 , ROOT : 400 , SUPER_ARMOR : 880 , CRITICAL_DAMAGE : 1200 , ICE_SHIELD : 900 }
const MAX_STRENGTH = { POISON : 500 , BURN : 1000 , WEAK_DEFENSE : 55 , WEAK_ATTACK : 55 , SLOW : 50 , HEAL : 2000 , RESTORE_RESOURCE : 40 , CRITICAL_DAMAGE : 50 }
const PULSE_INTERVALS = { POISON : [ 40 ] , BURN : [ 120 ] , HEAL : [ 80 , 120 , 160 , 200 ] , RESTORE_RESOURCE : [ 80 , 120 , 160 , 200 ] }
static func art_reference ( library : LegacyLibrary , type : int ) -> Vector2i :
 if type == ICE_SHIELD :
  var source : Array = library . row ( 5 , ICE_SHIELD_ROW ) . values [ 10 ]
  return Vector2i ( source [ 0 ] , source [ 1 ] )
 return Vector2i ( EFFECT_ANIMATION , int ( ACTIONS . get ( type , -1 ) ) )
static func configure_stats ( stats : Dictionary , merged : Dictionary ) -> void :
 var attacks : Array [ Vector4i ] = [ ]
 var resists : Dictionary = { }
 var strengths : Dictionary = { }
 var intervals : Dictionary = { }
 var recovery : Array [ Vector4i ] = [ ]
 for type in RESISTANCE :
  if merged . has ( type ) :
   var effect : Vector4i = merged [ type ] . numbers
   if effect . x > 0 : attacks . append ( Vector4i ( type , effect . x , effect . w , effect . z ) )
   if int ( merged [ type ] . interval ) > 0 : intervals [ type ] = merged [ type ] . interval
  if merged . has ( RESISTANCE [ type ] ) :
   var resist : Vector4i = merged [ RESISTANCE [ type ] ] . numbers
   resists [ type ] = Vector2i ( resist . x , resist . z )
   if resist . w > 0 : strengths [ type ] = resist . w
 for type in [ HEAL , RESTORE_RESOURCE ] :
  if merged . has ( type ) :
   var effect : Vector4i = merged [ type ] . numbers
   recovery . append ( Vector4i ( type , effect . z , effect . w , int ( merged [ type ] . interval ) ) )
 stats . control_attacks = attacks
 stats . control_resists = resists
 stats . control_strength_resists = strengths
 stats . control_intervals = intervals
 stats . recovery_effects = recovery
static func duration ( effect : Vector4i , resist : Vector2i , roll : int ) -> int :
 return maxi ( 0 , effect . w - resist . y ) if roll < effect . y - resist . x else 0
static func valid_checkpoint ( value : Variant , sources : Dictionary , role : int = -1 ) -> bool :
 if not value is Dictionary or value . is_empty ( ) or value . size ( ) > MAX_DURATION . size ( ) + PlayerSkillEffects . EFFECTS . size ( ) + 1 : return false
 for key in value :
  if not key is String or not key . is_valid_int ( ) : return false
  var type = int ( key )
  if str ( type ) != key : return false
  var timer : Variant = value [ key ]
  if PlayerSkillEffects . EFFECTS . has ( type ) or type == PlayerSkillEffects . PHANTOM_LOCKOUT :
   if not PlayerSkillEffects . valid_timer ( type , timer , role ) : return false
   continue
  if not MAX_DURATION . has ( type ) : return false
  var periodic = PULSE_INTERVALS . has ( type )
  if not timer is Array or timer . size ( ) != ( 4 if periodic else 2 ) or not SaveValidator . integer ( timer [ 0 ] , 1 , MAX_DURATION [ type ] ) :
   return false
  if not SaveValidator . integer ( timer [ 1 ] , 0 , int ( MAX_STRENGTH . get ( type , 0 ) ) ) : return false
  if periodic and ( not SaveValidator . integer ( timer [ 2 ] , 1 ) or int ( timer [ 2 ] ) not in PULSE_INTERVALS [ type ]
    or not SaveValidator . integer ( timer [ 3 ] , -2 ) or ( int ( timer [ 3 ] ) != -2 and not sources . has ( int ( timer [ 3 ] ) ) ) ) :
   return false
 return true
