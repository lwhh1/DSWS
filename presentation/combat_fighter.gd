class_name CombatFighter
extends LegacyActor
const ATTACK_BUFFER_TICKS = 10
const FOX_BASIC_ENERGY = { 15 : 20 , 16 : 20 , 17 : 20 , 18 : 50 }
const ENCOUNTER_ATTACKS = {
 26 : { 17 : 18 } , 32 : { 17 : 18 } , 34 : { 16 : 21 , 17 : 15 } , 37 : { 18 : 14 } , 38 : { 16 : 14 , 18 : 15 } ,
 51 : { 18 : 16 } , 54 : { 16 : 15 , 17 : 15 } , 55 : { 18 : 16 } , 56 : { 17 : 16 } , 66 : { 17 : 16 , 18 : 16 } , 69 : { 13 : 14 } ,
 95 : { 18 : 15 } , 96 : { 18 : 17 } , 97 : { 17 : 18 } , 101 : { 37 : 16 } ,
 133 : { 18 : 16 } , 134 : { 18 : 15 } , 138 : { 18 : 14 } , 139 : { 44 : 16 , 46 : 18 } ,
 143 : { 17 : 47 , 18 : 15 , 42 : 45 , 43 : 46 , 44 : 48 } }
class HealthDisplay extends Node2D :
 var fraction : float = 1.0
 func _draw ( ) -> void :
  draw_rect ( Rect2 ( -40 , -160 , 80 , 7 ) , Color ( 0.1 , 0.1 , 0.1 , 0.8 ) )
  draw_rect ( Rect2 ( -40 , -160 , 80 * fraction , 7 ) , Color ( 0.78 , 0.18 , 0.15 ) )
var arena : CombatArena
var brain : LegacyAI = LegacyAI . new ( )
var stats : Dictionary = { }
var hero_controlled : bool = false
var group_id : int = 1 :
 set ( value ) :
  if group_id == value : return
  group_id = value
  if is_instance_valid ( arena ) : arena . invalidate_fighter_groups ( )
var editor_id : int = -1
var data_id : int = -1
var dead : bool = false
var waiting_for_activation : bool = false
var age : int = 0
var death_time : float = 0.0
var target : CombatFighter
var step_motion : Vector2 = Vector2 . ZERO
var pending_impact : Vector2 = Vector2 . ZERO
var origin : Vector2
var keys : LegacyKeyState = LegacyKeyState . new ( )
var _attack_press_until : int = -1
var joy : Vector2 = Vector2 . ZERO
var attack_groups : Array = [ ]
var pending_frames : Array [ Dictionary ] = [ ]
var damage_flash : float = 0.0
var active_skill : int = -1
var basic_energy_awarded : bool = false
var airborne : bool = false
var air_motion : Vector3 = Vector3 . ZERO
var skill_cooldowns : Dictionary = { }
var finished_action : bool = false
var _health_display : HealthDisplay
var loot_type : int = 0
var boss_actor : bool = false
var breakable_prop : bool = false
var hit_coin_base : int = 0
var carried_loot : Array [ Dictionary ] = [ ]
var loot_pickup_wait : int = 0
var blood_threshold : int = 100
var blood_remaining : int = 0
var soul_threshold : int = 100
var soul_remaining : int = 0
var _ground_shadow : LegacyActor
var boss_circle : LegacyActor
var _shadow_frame : int = -2
var _shadow_height : float
var _shadow_airborne : bool
var _controls : Dictionary = { }
var _control_art : Dictionary = { }
var _next_control_step : int
var heal_art : LegacyActor
var _searched_group : int = -2
var _searched_target : CombatFighter
var _searched_distance : float
var _last_constrained_position : Vector2 = Vector2 . INF
var _body_frame : int = -2
var _body_origin : Vector2 = Vector2 . INF
var _body_facing : float
var _body_rect : Rect2
var _parameter_action : int = -2
var _parameter_cursor : int = -2
var _parameter_index : Dictionary = { }
const PROTECTION_TICKS = 120
var protection_hits : int = 0
var protection_reset_ticks : int = 0
var phase_ticks : int = 0
func protection_limit ( ) -> int :
 return 25 if hero_controlled else 50
func protection_checkpoint ( ) -> Array :
 return [ protection_hits , protection_reset_ticks , phase_ticks ]
func restore_protection ( value : Array ) -> void :
 protection_hits = int ( value [ 0 ] )
 protection_reset_ticks = int ( value [ 1 ] )
 phase_ticks = int ( value [ 2 ] )
 modulate . a = 0.35 if phase_ticks > 0 else 1.0
 arena . invalidate_fighter_groups ( )
func _advance_protection ( ) -> void :
 if phase_ticks > 0 :
  phase_ticks -= 1
  modulate . a = 0.35 if phase_ticks > 0 else 1.0
  if phase_ticks == 0 : arena . invalidate_fighter_groups ( )
 elif protection_reset_ticks > 0 :
  protection_reset_ticks -= 1
  if protection_reset_ticks == 0 : protection_hits = 0
func _record_protection_hit ( ) -> void :
 if not hero_controlled and not boss_actor : return
 protection_hits += 1
 protection_reset_ticks = PROTECTION_TICKS
 if protection_hits < protection_limit ( ) : return
 protection_hits = 0
 protection_reset_ticks = 0
 phase_ticks = PROTECTION_TICKS
 for type in CombatControlRules . RESISTANCE :
  if _controls . has ( type ) : _remove_control ( type )
 _interrupt_skill ( )
 clear_airborne ( )
 pending_impact = Vector2 . ZERO
 brain . change ( "stand" )
 modulate . a = 0.35
 arena . invalidate_fighter_groups ( )
func is_combat_active ( ) -> bool :
 return not dead and not waiting_for_activation and phase_ticks == 0
func critical_death_eligible ( ) -> bool :
 return group_id == 1 and not boss_actor and visible and bool ( get_meta ( "counts_for_clear" , false ) )
func configure ( content : LegacyLibrary , id : int , is_ui : bool = false , initial_action : int = 0 ) -> void :
 _body_frame = -2
 _parameter_action = -2
 _parameter_cursor = -2
 _parameter_index = { }
 super . configure ( content , id , is_ui , initial_action )
func setup ( battle : CombatArena , animation : int , machine : Dictionary , initial : Dictionary , is_hero : bool ) -> void :
 arena = battle
 stats = initial . duplicate ( true )
 hero_controlled = is_hero
 group_id = 2 if is_hero else 1
 if is_hero :
  physics_interpolation_mode = Node . PHYSICS_INTERPOLATION_MODE_ON
  brain . attack_press_accepted = _consume_attack_press
 allow_empty_action_frame = true
 configure ( battle . content , animation )
 frame_event . connect ( _record_frame )
 action_finished . connect ( func ( ) : finished_action = true )
 if not machine . is_empty ( ) :
  brain . configure ( machine , self , battle . random )
 else :
  play ( 10 )
 prefetch_action_art = true
 origin = position
 if group_id != -1 :
  _ground_shadow = LegacyActor . ground_shadow ( library )
  _ground_shadow . show_behind_parent = true
  add_child ( _ground_shadow )
  refresh_ground_shadow ( )
 if not hero_controlled :
  _health_display = HealthDisplay . new ( )
  _health_display . hide ( )
  add_child ( _health_display )
func _record_frame ( event : Dictionary ) -> void :
 if dead or ( not hero_controlled and event . parameters . is_empty ( ) and not ProjectileRules . is_key_frame ( event ) ) :
  return
 pending_frames . append ( { "data" : event , "frame" : frame_id , "action" : action , "cursor" : cursor } )
func buffer_attack_press ( ) -> void :
 _attack_press_until = age + ATTACK_BUFFER_TICKS
func clear_attack_buffer ( ) -> void :
 _attack_press_until = -1
func _consume_attack_press ( ) -> void :
 clear_attack_buffer ( )
 keys . consume_press ( 0 )
func change_body ( animation : int , ai_id : int , initial_action : int ) -> void :
 keys . clear ( )
 active_skill = -1
 basic_energy_awarded = false
 attack_groups . clear ( )
 pending_frames . clear ( )
 finished_action = false
 configure ( library , animation , false , initial_action )
 brain . states . clear ( )
 brain . configure ( library . ai_machine ( ai_id ) , self , arena . random )
 refresh_ground_shadow ( )
func tick ( delta : float , timing : Variant = null , animation_step : float = 1.0 ) -> void :
 age += 1
 step_motion = Vector2 . ZERO
 if dead :
  if not breakable_prop : _advance_death_art ( delta , animation_step )
  return
 _advance_protection ( )
 var started = Time . get_ticks_usec ( ) if timing != null else 0
 if _next_control_step > 0 and age >= _next_control_step : _advance_controls ( )
 if dead : return
 var controlled : bool = _next_control_step > 0
 var frozen : bool = controlled and _controls . has ( CombatControlRules . FREEZE )
 var rooted : bool = controlled and _controls . has ( CombatControlRules . ROOT )
 var stunned : bool = controlled and _controls . has ( CombatControlRules . STUN )
 var transforming : bool = hero_controlled and arena . soul_entering ( )
 var locked : bool = ( frozen or rooted or stunned ) and not transforming
 if hero_controlled and is_instance_valid ( arena . soul ) : arena . soul . step_recovery ( animation_step )
 if loot_pickup_wait > 0 : loot_pickup_wait -= 1
 if airborne :
  if transforming : clear_airborne ( )
  elif not rooted : _advance_airborne ( frozen or stunned )
 if active_skill >= 0 : _finish_active_skill ( )
 var input_edges : Array = keys . pending_edges ( ) if hero_controlled else [ ]
 var input_group : String = brain . current if hero_controlled else ""
 if not locked :
  _searched_group = -2
  brain . tick ( )
  if controlled and not airborne :
   var slow : int = control_strength ( CombatControlRules . SLOW )
   if slow > 0 : step_motion *= ( 100.0 - slow ) / 100.0
   if _controls . has ( CombatControlRules . CONFUSION ) : step_motion = - step_motion
 var previous_position : Vector2 = position
 var pushed : bool = pending_impact != Vector2 . ZERO
 var requested_position : Vector2 = previous_position + step_motion + pending_impact
 pending_impact = Vector2 . ZERO
 if requested_position != _last_constrained_position or previous_position != _last_constrained_position :
  _last_constrained_position = arena . constrain_position ( requested_position , previous_position )
  if _last_constrained_position != previous_position : position = _last_constrained_position
 if hero_controlled and not pushed and step_motion != Vector2 . ZERO and arena . ticks % 8 == 0 :
  var boost = move_scale ( )
  if boost > 1.0 :
   var actual = position - previous_position
   print ( "DSXY_SKILL_MOVEMENT " + JSON . stringify ( { "tick" : arena . ticks , "scale" : boost ,
    "base" : [ step_motion . x / boost , step_motion . y / boost ] , "actual" : [ actual . x , actual . y ] } ) )
 if timing != null :
  var now = Time . get_ticks_usec ( )
  timing . ai_and_motion_usec = now - started
  started = now
 if not locked : advance ( animation_step )
 if timing != null :
  var now = Time . get_ticks_usec ( )
  timing . advance_usec = now - started
  started = now
 if not locked :
  while not pending_frames . is_empty ( ) and not dead :
   arena . process_frame ( self , pending_frames . pop_front ( ) )
 if timing != null :
  var now = Time . get_ticks_usec ( )
  timing . frame_events_usec = now - started
  started = now
 refresh_ground_shadow ( )
 if controlled : _step_control_art ( animation_step )
 if is_instance_valid ( heal_art ) and heal_art . playing : heal_art . advance ( animation_step )
 if not input_edges . is_empty ( ) : arena . trace_input_tick ( input_edges , input_group )
 if damage_flash > 0 :
  damage_flash -= delta
  var tint : Color = Color ( 1 , 0.55 , 0.45 ) if damage_flash > 0 else Color . WHITE
  tint . a = 0.35 if phase_ticks > 0 else 1.0
  if modulate != tint : modulate = tint
 if boss_circle != null :
  boss_circle . advance ( animation_step )
  update_boss_circle ( )
 if timing != null :
  timing . finish_usec = Time . get_ticks_usec ( ) - started
func _advance_death_art ( delta : float , animation_step : float ) -> void :
 death_time += delta
 advance ( animation_step )
 refresh_ground_shadow ( )
 if death_time > 1.5 :
  var opacity = maxf ( 0.0 , 1.0 - ( death_time - 1.5 ) * 2.0 )
  if modulate . a != opacity : modulate . a = opacity
func advance_settlement_art ( animation_step : float ) -> void :
 if dead :
  if not breakable_prop and modulate . a > 0.0 : _advance_death_art ( CombatArena . TICK_SECONDS , animation_step )
 else :
  if looped or not playing :
   var idle = _settlement_idle_action ( )
   if action != idle or not playing :
    if brain . states . has ( "stand" ) and brain . current != "stand" : brain . change ( "stand" )
    play_ai ( idle , true )
   if airborne :
    clear_airborne ( )
  advance ( animation_step )
  refresh_ground_shadow ( )
  if damage_flash > 0.0 :
   damage_flash = 0.0
   modulate = Color . WHITE
  if boss_circle != null :
   boss_circle . advance ( animation_step )
   update_boss_circle ( )
 pending_frames . clear ( )
func _settlement_idle_action ( ) -> int :
 if animation_id == 22 and brain . data . get ( "weapon_mode" , 0 ) == 1 : return 44
 for block in brain . states . get ( "stand" , [ ] ) :
  for command in block [ 1 ] :
   if int ( command [ 0 ] ) == 1 :
    var idle = int ( command [ 1 ] [ 0 ] [ 1 ] )
    if LegacyLibrary . action_frame_count ( record , idle ) > 0 : return idle
 return action
func walk_after_settlement ( direction : Vector2 ) -> void :
 if brain . current not in [ "stand" , "walk" , "run" , "rundouble" ] : brain . change ( "stand" )
 keys . clear ( )
 clear_attack_buffer ( )
 brain . data [ "stun" ] = 0
 brain . data [ "moveToPos" ] = -1
 active_skill = -1
 joy = direction
 step_motion = Vector2 . ZERO
 brain . tick ( )
 if step_motion != Vector2 . ZERO : position = arena . constrain_position ( position + step_motion , position )
 advance ( 1.0 )
 refresh_ground_shadow ( )
 pending_frames . clear ( )
func apply_control ( type : int , duration : int , value : int , restoring : bool = false , defer_art : bool = false ,
  interval : int = 0 , source_id : int = -2 ) -> bool :
 if phase_ticks > 0 and not restoring and CombatControlRules . RESISTANCE . has ( type ) : return false
 var current : Vector4i = _controls . get ( type , Vector4i . ZERO )
 if current . x > age and current . y > value : return false
 var timer = Vector4i ( age + duration , value , interval , source_id )
 _controls [ type ] = timer
 _schedule_control ( timer )
 if type == CombatControlRules . STUN :
  brain . data [ "stun" ] = 1
  if current . x == 0 and not restoring :
   _interrupt_skill ( )
   attack_groups . clear ( )
   pending_frames . clear ( )
   if brain . change ( "stun" ) : brain . tick ( )
   else : brain . change ( "stand" )
 if current . x == 0 and ( CombatControlRules . ACTIONS . has ( type ) or type == CombatControlRules . ICE_SHIELD ) :
  var art : LegacyActor = _control_art . get ( type )
  if defer_art and art == null : arena . queue_control_art ( self , type )
  else : show_control_art ( type )
  if not restoring and CombatControlRules . SOUNDS . has ( type ) :
   arena . combat_sound_requested . emit ( int ( CombatControlRules . SOUNDS [ type ] ) )
 return true
func refresh_gear_recovery ( previous : Array = [ ] ) -> void :
 var equipped : Array = stats . get ( "recovery_effects" , [ ] )
 if equipped == previous : return
 for effect : Vector4i in previous :
  var timer : Vector4i = _controls . get ( effect . x , Vector4i . ZERO )
  if timer . x > 0 and timer . w == -2 and not equipped . any ( func ( active ) : return active . x == effect . x ) :
   _remove_control ( effect . x )
 if dead : return
 for effect : Vector4i in equipped :
  if previous . has ( effect ) : continue
  apply_control ( effect . x , effect . y , effect . z , false , false , effect . w )
func control_strength ( type : int ) -> int :
 var timer : Vector4i = _controls . get ( type , Vector4i . ZERO )
 if timer . x == 0 : return 0
 return maxi ( 0 , timer . y - int ( stats . get ( "control_strength_resists" , { } ) . get ( type , 0 ) ) )
func has_control ( type : int ) -> bool :
 return _controls . has ( type )
func skill_bonus ( type : int , property : String ) -> int :
 if not _controls . has ( type ) : return 0
 var timer : Vector4i = _controls . get ( type , Vector4i . ZERO )
 return PlayerSkillEffects . bonus ( type , timer . y , property )
func move_scale ( ) -> float :
 if _controls . is_empty ( ) : return 1.0
 return 1.0 + ( skill_bonus ( PlayerSkillEffects . MARCH , "speed" ) + skill_bonus ( PlayerSkillEffects . AGILITY , "speed" ) ) / 100.0
func effective_dodge ( ) -> int :
 if not _controls . has ( PlayerSkillEffects . AGILITY ) : return int ( stats . dodge )
 return int ( stats . dodge ) + skill_bonus ( PlayerSkillEffects . AGILITY , "dodge" )
func damage_stats ( ) -> Dictionary :
 if not _controls . has ( PlayerSkillEffects . RAGE ) and not _controls . has ( PlayerSkillEffects . FORTIFY ) : return stats
 var offense = skill_bonus ( PlayerSkillEffects . RAGE , "attack" )
 var guard = skill_bonus ( PlayerSkillEffects . FORTIFY , "defense" )
 if offense + guard == 0 : return stats
 var result = stats . duplicate ( )
 result . attack = int ( stats . attack ) * ( 100 + offense ) / 100
 result . defense = int ( stats . defense ) * ( 100 + guard ) / 100
 return result
func apply_ice_shield_reduction ( amount : int , random : RandomNumberGenerator ) -> int :
 if not _controls . has ( CombatControlRules . ICE_SHIELD ) : return amount
 var shield : Array = library . row ( 5 , CombatControlRules . ICE_SHIELD_ROW ) . values
 if EquipmentRules . roll_value ( 0 , 100 , random ) >= int ( shield [ 3 ] ) : return amount
 return maxi ( 1 , amount - int ( shield [ 5 ] ) )
func heal ( amount : int ) -> int :
 if dead or amount <= 0 : return 0
 var previous = int ( stats . hp )
 stats . hp = mini ( int ( stats . max_hp ) , previous + amount )
 if int ( stats . hp ) > previous and not hero_controlled : refresh_health_display ( )
 return int ( stats . hp ) - previous
func show_control_art ( type : int ) -> void :
 if not _controls . has ( type ) : return
 var reference = CombatControlRules . art_reference ( library , type )
 if reference . y < 0 : return
 var art : LegacyActor = _control_art . get ( type )
 if art == null :
  art = LegacyActor . new ( )
  art . configure ( library , reference . x , false , -1 )
  _control_art [ type ] = art
  add_child ( art )
 _place_control_art ( type , art , body_rect ( ) )
 art . show ( )
 art . play ( reference . y , true , true )
 if type == CombatControlRules . ICE_SHIELD :
  var pulse = arena . apply_ice_shield_frame . bind ( self , art )
  if not art . frame_event . is_connected ( pulse ) : art . frame_event . connect ( pulse )
func _schedule_control ( timer : Vector4i ) -> void :
 var next = timer . x
 if timer . z > 0 and timer . x > age :
  next = mini ( next , age + 1 + ( timer . x - age ) % timer . z )
 _next_control_step = next if _next_control_step == 0 else mini ( _next_control_step , next )
func _remove_control ( type : int ) -> void :
 _controls . erase ( type )
 if _control_art . has ( type ) : _control_art [ type ] . hide ( )
 if type == CombatControlRules . STUN : brain . data [ "stun" ] = 0
func _advance_controls ( ) -> void :
 _next_control_step = 0
 for type in _controls . keys ( ) :
  var timer : Vector4i = _controls [ type ]
  if timer . z > 0 and ( timer . x - age + 1 ) % timer . z == 0 :
   arena . apply_control_pulse ( self , type , control_strength ( type ) , timer . w )
   if dead : return
  if timer . x <= age :
   _remove_control ( type )
  else :
   _schedule_control ( timer )
func _step_control_art ( animation_step : float ) -> void :
 var body = body_rect ( )
 for type in _controls :
  var art : LegacyActor = _control_art . get ( type )
  if art == null : continue
  _place_control_art ( type , art , body )
  art . advance ( animation_step )
func _place_control_art ( type : int , art : LegacyActor , body : Rect2 ) -> void :
 var y = body . position . y - position . y
 match type :
  CombatControlRules . SLOW , CombatControlRules . POISON , CombatControlRules . BURN , CombatControlRules . WEAK_DEFENSE , CombatControlRules . HEAL , CombatControlRules . RESTORE_RESOURCE , CombatControlRules . ICE_SHIELD :
   y += body . size . y * 0.5
  CombatControlRules . FREEZE : y = elevation
 if art . position . y != y : art . position . y = y
func control_checkpoint ( ) -> Dictionary :
 var saved : Dictionary = { }
 for type in _controls :
  var timer : Vector4i = _controls [ type ]
  var remaining = timer . x - age
  if remaining <= 0 : continue
  saved [ str ( type ) ] = [ remaining , timer . y , timer . z , timer . w ] if timer . z > 0 else [ remaining , timer . y ]
 return saved
func restore_controls ( saved : Dictionary , defer_art : bool = false ) -> void :
 if _controls . has ( CombatControlRules . STUN ) : _remove_control ( CombatControlRules . STUN )
 for art : LegacyActor in _control_art . values ( ) : art . hide ( )
 _controls . clear ( )
 _next_control_step = 0
 for type in saved :
  var timer : Array = saved [ type ]
  var periodic = timer . size ( ) == 4
  apply_control ( int ( type ) , int ( timer [ 0 ] ) , int ( timer [ 1 ] ) , true , defer_art and int ( type ) != CombatControlRules . ICE_SHIELD ,
   int ( timer [ 2 ] ) if periodic else 0 , int ( timer [ 3 ] ) if periodic else -2 )
func _clear_controls ( ) -> void :
 restore_controls ( { } )
func _finish_active_skill ( ) -> void :
 var values : Array = library . row ( 6 , active_skill ) . values
 if int ( values [ 5 ] ) == 2 :
  if brain . current == str ( values [ 32 ] ) : active_skill = -1
 elif finished_action :
  if hero_controlled : arena . apply_player_skill_effect ( self , active_skill , false )
  active_skill = -1
  brain . change ( "stand" )
func play_ai ( action_id : int , repeat : bool ) -> void :
 finished_action = false
 basic_energy_awarded = false
 attack_groups = [ ]
 pending_frames . clear ( )
 play ( action_id , repeat , true )
func property_value ( id : int ) -> float :
 match id :
  0 : return float ( stats . hp )
  1 : return float ( stats . max_hp )
  2 : return float ( stats . resource )
  3 : return float ( stats . max_resource )
  4 : return float ( damage_stats ( ) . attack )
  5 : return float ( damage_stats ( ) . defense )
  8 : return float ( stats . hit )
  9 : return float ( effective_dodge ( ) )
  10 : return float ( stats . critical )
  12 : return float ( stats . level )
  13 : return float ( stats . attack_percent )
  15 : return float ( brain . data . get ( "weapon_mode" , 0 ) )
  16 : return float ( stats . speed_percent ) * move_scale ( )
 return 0
func _target_distance ( groups : Array ) -> float :
 var group = int ( groups [ 0 ] ) if groups . size ( ) == 1 else -2
 if group != -2 and group == _searched_group :
  target = _searched_target
  return _searched_distance
 target = arena . nearest_target ( self , groups )
 var distance = position . distance_to ( target . position ) if target != null else INF
 if group != -2 :
  _searched_group = group
  _searched_target = target
  _searched_distance = distance
 return distance
func ai_condition ( type : int , a : Array ) -> bool :
 match type :
  4 : return finished_action if int ( a [ 0 ] ) == 2 else false
  6 :
   var moving = joy . length_squared ( ) > 0.01
   if int ( a [ 1 ] ) != ( 3 if moving else 2 ) : return false
   return not moving or int ( a [ 2 ] ) == 0 or CombatRules . compare_ai ( joy . length ( ) * 100.0 , int ( a [ 2 ] ) , float ( a [ 3 ] ) )
  7 :
   if int ( a [ 0 ] ) == 0 and int ( a [ 1 ] ) == 1 and hero_controlled and _attack_press_until >= age : return true
   return keys . test_state ( int ( a [ 0 ] ) , int ( a [ 1 ] ) )
  9 , 14 :
   var distance = _target_distance ( a [ 0 ] )
   if target == null : return false
   return distance <= float ( a [ 1 ] ) if type == 9 else CombatRules . compare_ai ( distance , int ( a [ 1 ] ) , float ( a [ 2 ] ) )
  10 : return target != null and absf ( target . position . y - position . y ) <= float ( a [ 0 ] )
  11 : return CombatRules . compare_ai ( property_value ( int ( a [ 0 ] ) ) , int ( a [ 1 ] ) , float ( a [ 2 ] ) )
  12 : return CombatRules . compare_ai ( property_value ( int ( a [ 0 ] ) ) * 100.0 / maxf ( 1 , property_value ( int ( a [ 1 ] ) ) ) , int ( a [ 2 ] ) , float ( a [ 3 ] ) )
  13 :
   _target_distance ( a [ 0 ] )
   return target != null and body_rect ( ) . intersects ( target . body_rect ( ) )
  15 : return loot_pickup_wait == 0 and arena . nearest_ground_good ( position , float ( a [ 0 ] ) ) != null
  16 : return CombatRules . compare_ai ( age , int ( a [ 0 ] ) , float ( a [ 1 ] ) )
  18 :
   var distance = _target_distance ( [ 2 if group_id == 1 else 1 ] )
   return target != null and CombatRules . compare_ai ( distance , int ( a [ -2 ] ) , float ( a [ -1 ] ) )
  19 : return active_skill >= 0 and int ( library . row ( 6 , active_skill ) . values [ 4 ] ) == int ( a [ 0 ] )
 return false
func ai_action ( type : int , a : Array ) -> void :
 match type :
  1 :
   var body_change = hero_controlled and brain . current in [ "change1" , "change2" ]
   var action_id = int ( a [ 0 ] [ 1 ] )
   var repeat = ( int ( a [ 1 ] ) & 4 ) == 0 and not body_change
   var restart_finished_cast = false
   if boss_actor and not hero_controlled :
    action_id = encounter_action ( action_id , brain . current )
    if animation_id == 93 and brain . current == "skill1" : brain . data [ "addHp" ] = 1
    restart_finished_cast = not playing and ( action_id != int ( a [ 0 ] [ 1 ] ) or ( brain . entered and not repeat and finished_action ) )
   if hero_controlled or action_id != action or restart_finished_cast :
    play_ai ( action_id , repeat )
   else : looped = repeat
  2 : attack_groups = a [ 0 ] . duplicate ( )
  4 , 5 , 18 :
   var speed = 8.0 if type == 4 else 4.0
   if type == 18 :
    speed = ( float ( stats . speed_percent ) if int ( a [ 1 ] ) == 0 else float ( a [ 1 ] ) ) / 10.0
   var motion = joy . normalized ( ) * speed
   step_motion += Vector2 ( int ( motion . x ) , int ( motion . y ) ) * move_scale ( )
   _face_joy ( )
  6 : _face_joy ( )
  8 :
   if target != null :
    var direction = ( target . position - position ) . normalized ( )
    if int ( a [ 0 ] ) == 1 :
     direction = - direction
    step_motion = direction * float ( a [ 2 ] )
    if absf ( target . position . x - position . x ) > 1 :
     _set_facing ( target . position . x - position . x )
  9 :
   if target != null :
    _set_facing ( target . position . x - position . x )
  10 :
   if absf ( position . x - origin . x ) > float ( a [ 1 ] ) :
    scale . x *= -1
   step_motion . x = scale . x * float ( a [ 0 ] )
  11 : step_motion = position . direction_to ( Vector2 ( a [ 0 ] , a [ 1 ] ) ) * float ( a [ 2 ] )
  12 : group_id = int ( a [ 0 ] )
  13 : arena . use_skill ( self , int ( brain . data . get ( "skillIndex" , 0 ) ) )
  14 :
   if int ( a [ 0 ] ) == 2 :
    stats . resource = clampi ( int ( stats . resource ) + int ( a [ 1 ] ) , 0 , int ( stats . max_resource ) )
   elif int ( a [ 0 ] ) == 15 :
    brain . data [ "weapon_mode" ] = int ( a [ 1 ] )
  16 : modulate . a = clampf ( float ( a [ 0 ] ) / 255.0 , 0 , 1 )
  17 : arena . flash_near_hero ( self , int ( a [ 0 ] ) , int ( a [ 1 ] ) )
  19 :
   var good : LegacyGroundDrop = arena . nearest_ground_good ( position , float ( a [ 0 ] ) )
   if good != null :
    step_motion = position . direction_to ( good . position ) * float ( a [ 1 ] )
    if absf ( good . position . x - position . x ) > 1.0 :
     _set_facing ( good . position . x - position . x )
  20 : arena . request_ground_pickup ( self , float ( a [ 0 ] ) )
  21 : brain . change ( str ( a [ 0 ] ) )
func encounter_action ( requested : int , state : String ) -> int :
 var correction : Dictionary = ENCOUNTER_ATTACKS . get ( animation_id , { } )
 if correction . has ( requested ) : return int ( correction [ requested ] )
 if LegacyLibrary . action_frame_count ( record , requested ) > 0 : return requested
 if animation_id == 130 and requested == 21 :
  return 14 if state == "def_atk" else 7
 match requested :
  7 , 21 , 27 , 28 :
   return 7 if requested == 21 and LegacyLibrary . action_frame_count ( record , 7 ) > 0 else 10
  38 :
   if animation_id == 29 : return 10
 return requested
func _face_joy ( ) -> void :
 if absf ( joy . x ) > 0.1 :
  _set_facing ( joy . x )
func _set_facing ( horizontal : float ) -> void :
 var facing = 1.0 if horizontal > 0.0 else -1.0
 if scale . x != facing : scale . x = facing
func add_boss_circle ( reference : Array ) -> void :
 boss_circle = LegacyActor . new ( )
 boss_circle . configure ( library , int ( reference [ 0 ] ) , false , int ( reference [ 1 ] ) )
 boss_circle . show_behind_parent = true
 add_child ( boss_circle )
 move_child ( boss_circle , 0 )
 update_boss_circle ( )
func update_boss_circle ( ) -> void :
 if boss_circle == null : return
 var box : Array = record . body_boxes [ int ( record . frame_box_indices [ frame_id ] [ 0 ] ) ] if frame_id >= 0 else [ ]
 var width = absf ( float ( box [ 2 ] ) - float ( box [ 0 ] ) ) if not box . is_empty ( ) else 0.0
 var shown = not dead and width > 0.0
 if boss_circle . visible != shown : boss_circle . visible = shown
 if not boss_circle . visible : return
 var center_x = ( float ( box [ 0 ] ) + float ( box [ 2 ] ) ) * 0.5
 if boss_circle . position . x != center_x : boss_circle . position . x = center_x
 var area : Array = boss_circle . record . body_boxes [ int ( boss_circle . record . frame_box_indices [ boss_circle . frame_id ] [ 0 ] ) ]
 var size = Vector2 . ONE * ( width / maxf ( 1.0 , float ( area [ 2 ] ) - float ( area [ 0 ] ) ) + 0.2 )
 if boss_circle . scale != size : boss_circle . scale = size
func body_rect ( ) -> Rect2 :
 if frame_id < 0 :
  return Rect2 ( )
 var body_origin : Vector2 = position + Vector2 ( 0 , elevation )
 var facing : float = scale . x
 if _body_frame == frame_id and _body_origin == body_origin and _body_facing == facing : return _body_rect
 _body_frame = frame_id
 _body_origin = body_origin
 _body_facing = facing
 _body_rect = CombatRules . world_box ( record . body_boxes [ int ( record . frame_box_indices [ frame_id ] [ 0 ] ) ] , body_origin , facing )
 return _body_rect
func refresh_ground_shadow ( ) -> void :
 if _ground_shadow == null or frame_id < 0 : return
 if frame_id == _shadow_frame and elevation == _shadow_height and airborne == _shadow_airborne : return
 _shadow_frame = frame_id
 _shadow_height = elevation
 _shadow_airborne = airborne
 var box : Array = record . body_boxes [ int ( record . frame_box_indices [ frame_id ] [ 0 ] ) ]
 var width = float ( box [ 2 ] ) - float ( box [ 0 ] )
 var size = BattleVisualRules . actor_shadow_scale ( width , float ( box [ 3 ] ) + elevation , elevation , airborne )
 var center_x = ( float ( box [ 0 ] ) + float ( box [ 2 ] ) ) * 0.5
 if _ground_shadow . position . x != center_x : _ground_shadow . position . x = center_x
 _ground_shadow . visible = size != 0.0
 if size != 0.0 :
  var next_scale = Vector2 . ONE * size
  if _ground_shadow . scale != next_scale : _ground_shadow . scale = next_scale
func refresh_health_display ( ) -> void :
 if _health_display == null : return
 var visible_health = not dead and int ( stats . hp ) < int ( stats . max_hp )
 _health_display . visible = visible_health
 if not visible_health : return
 var fraction = float ( stats . hp ) / maxf ( 1.0 , float ( stats . max_hp ) )
 if fraction != _health_display . fraction :
  _health_display . fraction = fraction
  _health_display . queue_redraw ( )
func box_rect ( box : Array ) -> Rect2 :
 return CombatRules . world_box ( box , position + Vector2 ( 0 , elevation ) , scale . x )
func receive_damage ( amount : int , event : Dictionary , react : bool = true , attacker : CombatFighter = null ) -> int :
 if dead or phase_ticks > 0 or ( hero_controlled and arena . soul_entering ( ) ) :
  return 0
 if hero_controlled and arena . soul_active ( ) :
  amount = arena . soul . take_damage ( amount )
  react = react and not has_super_armor ( )
 else :
  stats . hp = maxi ( 0 , int ( stats . hp ) - amount )
 if blood_remaining > 0 and attacker != null :
  arena . try_drop_blood ( self , attacker )
 if soul_remaining > 0 and attacker != null :
  arena . try_drop_souls ( self )
 damage_flash = 0.12
 if int ( stats . hp ) == 0 :
  if breakable_prop : arena . break_scene_prop ( self )
  dead = true
  protection_hits = 0
  protection_reset_ticks = 0
  phase_ticks = 0
  if boss_circle != null : boss_circle . hide ( )
  clear_attack_buffer ( )
  if not _controls . is_empty ( ) : _clear_controls ( )
  if is_instance_valid ( heal_art ) : heal_art . hide ( )
  pending_impact = Vector2 . ZERO
  var death_height = elevation
  var was_airborne = airborne
  clear_airborne ( )
  brain . change ( "die1" )
  brain . tick ( )
  if action == 10 :
   play_ai ( 28 , false )
  arena . fighter_died ( self , attacker , death_height , was_airborne )
 elif react and int ( event . flags [ 0 ] ) in [ 1 , 2 , 3 ] :
  _react_to_melee ( int ( event . flags [ 0 ] ) )
 if hero_controlled and not dead and amount > 0 and attacker != null and attacker . group_id == 1 and not event . is_empty ( ) :
  arena . try_phantom_counter ( self , attacker )
 if not hero_controlled : refresh_health_display ( )
 if amount > 0 and attacker != null and boss_actor : arena . enemy_hit . emit ( self )
 if amount > 0 and not dead and attacker != null : _record_protection_hit ( )
 return amount
func enter_reborn ( ) -> void :
 stats . hp = stats . max_hp
 stats . resource = stats . max_resource
 dead = false
 death_time = 0.0
 active_skill = -1
 damage_flash = 0.0
 restore_protection ( [ 0 , 0 , 0 ] )
 if not _controls . is_empty ( ) : _clear_controls ( )
 modulate = Color . WHITE
 clear_airborne ( )
 pending_impact = Vector2 . ZERO
 keys . clear ( )
 clear_attack_buffer ( )
 attack_groups . clear ( )
 pending_frames . clear ( )
 brain . change ( "reborn" )
 refresh_gear_recovery ( )
 refresh_ground_shadow ( )
 refresh_health_display ( )
func frame_parameter ( id : int ) -> int :
 if _parameter_action != action or _parameter_cursor != cursor :
  _parameter_action = action
  _parameter_cursor = cursor
  var event : Dictionary = current_frame_event ( )
  _parameter_index = event . get ( "runtime_parameters" , { } )
  if not event . is_empty ( ) and not event . has ( "runtime_parameters" ) :
   for entry : Array in event . parameters :
    var key : int = int ( entry [ 0 ] )
    if not _parameter_index . has ( key ) : _parameter_index [ key ] = int ( entry [ 1 ] )
 return int ( _parameter_index . get ( id , 0 ) )
func has_super_armor ( ) -> bool :
 return frame_parameter ( 7 ) != 0 or _controls . has ( CombatControlRules . SUPER_ARMOR ) or ( hero_controlled and arena . soul_active ( ) and arena . soul . effects . endure )
func start_self_jump ( vertical : int ) -> void :
 if vertical == 0 : return
 if vertical > 0 : vertical = int ( float ( vertical ) * 6.8 )
 air_motion . x = vertical * 1.4
 air_motion . y = 0
 airborne = true
func receive_projectile_damage ( amount : int , event : Dictionary , source_x : float , attacker : CombatFighter = null ) -> int :
 if phase_ticks > 0 : return 0
 var reacts = int ( event . flags [ 0 ] ) != 0 and not has_super_armor ( )
 var launch = reacts and ( airborne or int ( event . flags [ 0 ] ) == 3 ) and LegacyLibrary . action_frame_count ( record , 4 , true ) > 0
 var dealt = 0
 if amount > 0 : dealt = receive_damage ( amount , event , reacts and not launch , attacker )
 elif reacts and not launch : _react_to_melee ( int ( event . flags [ 0 ] ) )
 if not dead and phase_ticks == 0 and launch : _launch_from_frame ( event , source_x )
 return dealt
func receive_melee_frame ( amount : int , event : Dictionary , attacker : CombatFighter , reacts : bool , source_x : float = INF ) -> int :
 if phase_ticks > 0 : return 0
 var hurt = int ( event . flags [ 0 ] )
 var launch = reacts and ( hurt == 3 or ( hurt != 0 and airborne ) ) and LegacyLibrary . action_frame_count ( record , 4 , true ) > 0
 var dealt = receive_damage ( amount , event , reacts and not launch , attacker ) if amount > 0 else 0
 if not dead and phase_ticks == 0 and reacts :
  if launch : _launch_from_frame ( event , attacker . position . x if source_x == INF else source_x )
  elif amount == 0 and hurt != 0 : _react_to_melee ( hurt )
 return dealt
func _react_to_melee ( hurt : int ) -> void :
 if _controls . has ( CombatControlRules . ROOT ) : _remove_control ( CombatControlRules . ROOT )
 _interrupt_skill ( )
 if hurt in [ 1 , 2 , 3 ] : brain . change ( "hurt2" if hurt == 2 else "hurt1" )
func _interrupt_skill ( ) -> void :
 active_skill = -1
 if hero_controlled and arena . soul_active ( ) : arena . soul . active_skill = -1
func _launch_from_frame ( event : Dictionary , source_x : float ) -> void :
 if _controls . has ( CombatControlRules . ROOT ) : _remove_control ( CombatControlRules . ROOT )
 var vertical = ProjectileRules . signed_flag ( int ( event . flags [ 5 ] ) )
 if vertical > 0 : vertical = int ( float ( vertical ) * 6.8 )
 var horizontal = ProjectileRules . signed_flag ( int ( event . flags [ 4 ] ) ) * ( -1 if position . x < source_x else 1 )
 air_motion = Vector3 ( vertical * 1.4 , 0.0 , air_motion . z + horizontal * 1.5 )
 _interrupt_skill ( )
 if not airborne : brain . change ( "hurt_floating" )
 play_ai ( 5 if airborne else 4 , false )
 airborne = true
 refresh_ground_shadow ( )
func clear_airborne ( ) -> void :
 if elevation != 0.0 : queue_redraw ( )
 airborne = false
 elevation = 0.0
 air_motion = Vector3 . ZERO
func _advance_airborne ( frozen : bool = false ) -> void :
 if elevation > 0.0 :
  if absf ( air_motion . x ) < 25.0 :
   clear_airborne ( )
   if not brain . change ( "land" ) : brain . change ( "stand" )
   return
  elevation = 0.0
  air_motion = Vector3 ( - air_motion . x / 12.0 , 0.0 , air_motion . z / 3.0 )
  if not frozen : play_ai ( 3 , false )
 var next = Vector2 ( elevation + air_motion . x , air_motion . y + 0.01 )
 elevation = minf ( next . x , 1.0 )
 air_motion . x += next . y
 air_motion . y += 0.1
 var bounds = body_rect ( )
 if bounds . position . x + air_motion . z < 0.0 or bounds . end . x + air_motion . z > arena . map_view . pixel_size . x :
  air_motion . z = - air_motion . z
 step_motion . x = air_motion . z
 if finished_action and not frozen : play_ai ( 3 if air_motion . x < 0.0 else 2 , false )
 queue_redraw ( )
