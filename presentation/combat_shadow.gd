class_name CombatShadow
extends LegacyActor
const MONKEY_ANIMATION = 23
const SUMMON_ACTION = 50
const SUMMON_CURSOR = 15
const MAX_CHECKPOINT_SHADOWS = 8
var remaining : int
var damage_percent : int
var attack_stats : Dictionary = { }
var pose : Dictionary = { }
var _delay : int
var _history : Array [ Dictionary ] = [ ]
static func parameters ( event : Dictionary ) -> Vector3i :
 return Vector3i ( ProjectileRules . parameter ( event , 14 ) , ProjectileRules . parameter ( event , 16 , 6 ) ,
  ProjectileRules . parameter ( event , 15 ) )
static func authored_parameters ( content : LegacyLibrary ) -> Vector3i :
 var animation = content . animation ( MONKEY_ANIMATION )
 var offset = int ( animation . action_offsets [ SUMMON_ACTION ] ) / 2
 return parameters ( animation . timeline_event_data [ offset + SUMMON_CURSOR ] )
func configure_shadow ( source : CombatFighter , settings : Vector3i ) -> void :
 remaining = settings . x
 _delay = settings . y
 damage_percent = settings . z
 for stat in ProjectileRules . ATTACK_STATS : attack_stats [ stat ] = int ( source . stats [ stat ] )
 allow_empty_action_frame = true
 defer_frame_art = true
 configure ( source . library , MONKEY_ANIMATION , false , -1 )
 apply_suits ( source . suits )
 modulate = Color ( 0 , 0 , 0 , 120.0 / 255.0 )
 hide ( )
func replay ( source : CombatFighter , attacking_pose : Vector2i ) -> Dictionary :
 remaining -= 1
 var shown_cursor = clampi ( source . cursor , 0 , maxi ( 0 , source . playable_frames - 1 ) )
 var groups : Array = [ ]
 if attacking_pose == Vector2i ( source . action , shown_cursor ) :
  groups = source . attack_groups . duplicate ( )
 _history . append ( { "ground" : [ source . position . x , source . position . y ] , "height" : source . elevation ,
  "facing" : source . scale . x , "action" : source . action , "cursor" : shown_cursor , "groups" : groups } )
 if _history . size ( ) <= _delay : return { }
 var next : Dictionary = _history . pop_front ( )
 next . facing = source . scale . x
 show_pose ( next )
 return current_frame_event ( ) if not pose . groups . is_empty ( ) else { }
func show_pose ( next : Dictionary ) -> void :
 pose = next
 position = Vector2 ( pose . ground [ 0 ] , pose . ground [ 1 ] - 1 )
 elevation = float ( pose . height ) + 1.0
 scale . x = float ( pose . facing )
 if action != int ( pose . action ) or cursor != int ( pose . cursor ) :
  restore_animation ( int ( pose . action ) , int ( pose . cursor ) , false )
 show ( )
func checkpoint ( ) -> Dictionary :
 return { "remaining" : remaining , "stats" : attack_stats . duplicate ( ) , "pose" : pose . duplicate ( true ) ,
  "history" : _history . duplicate ( true ) }
func restore_checkpoint ( saved : Dictionary ) -> void :
 remaining = int ( saved . remaining )
 attack_stats = saved . stats . duplicate ( )
 _history . assign ( saved . history . duplicate ( true ) )
 if not saved . pose . is_empty ( ) : show_pose ( saved . pose . duplicate ( true ) )
static func valid_collection ( content : LegacyLibrary , records : Variant , role_animation : int ) -> bool :
 if not records is Array or records . size ( ) > MAX_CHECKPOINT_SHADOWS : return false
 if records . is_empty ( ) : return true
 if role_animation != MONKEY_ANIMATION : return false
 var animation = content . animation ( MONKEY_ANIMATION )
 var settings = authored_parameters ( content )
 for item in records :
  if not item is Dictionary or not SaveValidator . integer ( item . get ( "remaining" ) , 0 , settings . x ) : return false
  if not item . get ( "stats" ) is Dictionary or item . stats . size ( ) != ProjectileRules . ATTACK_STATS . size ( ) : return false
  for stat in ProjectileRules . ATTACK_STATS :
   if not SaveValidator . integer ( item . stats . get ( stat ) , -9007199254740990.0 ) : return false
  if not item . get ( "pose" ) is Dictionary or not item . get ( "history" ) is Array : return false
  var age = settings . x - int ( item . remaining )
  if item . history . size ( ) != mini ( age , settings . y ) or item . pose . is_empty ( ) != ( age <= settings . y ) : return false
  if not item . pose . is_empty ( ) and not _valid_pose ( animation , item . pose ) : return false
  for sample in item . history :
   if not _valid_pose ( animation , sample ) : return false
 return true
static func _valid_pose ( animation : Dictionary , sample : Variant ) -> bool :
 if not sample is Dictionary or not SaveValidator . pair ( sample . get ( "ground" ) ) : return false
 if not SaveValidator . number ( sample . get ( "height" ) , -8192 , 1 ) : return false
 if not SaveValidator . number ( sample . get ( "facing" ) , -1 , 1 ) or absf ( float ( sample . facing ) ) != 1.0 : return false
 if not SaveValidator . integer ( sample . get ( "action" ) , 0 , animation . action_lengths . size ( ) - 1 ) : return false
 if not SaveValidator . integer ( sample . get ( "cursor" ) , 0 , LegacyLibrary . action_frame_count ( animation , int ( sample . action ) , true ) - 1 ) : return false
 if not sample . get ( "groups" ) is Array or sample . groups . size ( ) > 4 : return false
 for group in sample . groups :
  if not SaveValidator . integer ( group , 1 , 4 ) : return false
 return true
