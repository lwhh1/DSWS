class_name BattleVisualRules
extends RefCounted
const VICTORY_VISUAL_TICKS = 100
const NORMAL_VIEW = Vector3 ( 1.0 , 1.0 , 0.0 )
static func victory_animation_step ( remaining : int ) -> float :
 return 0.5 if remaining > SettlementRules . VICTORY_TICKS - VICTORY_VISUAL_TICKS else 1.0
static func victory_view ( remaining : int ) -> Vector3 :
 if remaining <= SettlementRules . VICTORY_TICKS - VICTORY_VISUAL_TICKS : return NORMAL_VIEW
 var source_elapsed = ( SettlementRules . VICTORY_TICKS - remaining ) * 1.5
 if source_elapsed < 100.0 : return Vector3 ( 1.0 + source_elapsed / 200.0 , 0.0 , 1.0 )
 var fade = ( source_elapsed - 100.0 ) / 50.0
 return Vector3 ( 1.5 - fade * 0.5 , int ( fade * 255.0 ) / 255.0 , int ( 255.0 - fade * 255.0 ) / 255.0 )
static func shake_axis ( amplitude : int , rand31 : int ) -> int :
 return EquipmentRules . scaled_roll ( 0 , amplitude * 2 , rand31 ) - amplitude
static func valid_camera_shake ( value : Variant ) -> bool :
 if not value is Array or value . size ( ) != 7 : return false
 for index in range ( 3 ) :
  if not SaveValidator . integer ( value [ index ] , 0 , 32767 ) : return false
 for index in range ( 3 , 7 ) :
  if not SaveValidator . integer ( value [ index ] , -32767 , 32768 ) : return false
 return true
static func actor_shadow_scale ( width : float , bottom : float , height : float , airborne : bool ) -> float :
 if airborne :
  return 0.01 if height >= 500.0 else ( height / 500.0 + 1.0 ) * width / 74.0
 if bottom <= -300.0 : return 0.01
 return ( 1.0 + minf ( bottom , 0.0 ) / 300.0 ) * width / 74.0
static func projectile_shadow_depth ( ground_y : float , map_height : float ) -> float :
 return map_height - ground_y + 50.0
static func projectile_shadow_scale ( height : float , depth : float ) -> float :
 return height / depth + 1.0 if depth != 0.0 else 0.0
