class_name CombatSoul
extends LegacyActor
enum Phase { CHARGING , IGNITING , READY , ENTERING , ACTIVE , RETURNING }
const RECOVERY_ROW = 188
var arena : CombatArena
var fragment : int
var row : Array
var effects : Dictionary
var phase : Phase = Phase . CHARGING
var charge : int = 0
var capacity : int
var duration : int
var remaining : int = 0
var health : int = 0
var max_health : int
var active_skill : int = -1
var _cast_started_tick : int = -1
var _cast_started_hits : int = 0
var motes : Array [ CombatSoulMote ] = [ ]
var _skill_rows = PackedInt32Array ( [ -1 , -1 , -1 , -1 ] )
var _cooldowns : Dictionary = { }
var _mote_values : Array
var _recovery_values : Array
var _recovery_left : int = 0
var _recovery_art : LegacyActor
var _transform_art : LegacyActor
var _follow_ticks : int = 0
var _following : bool = false
func bind ( battle : CombatArena , fragment_id : int ) -> void :
 arena = battle
 fragment = fragment_id
 row = SoulService . linked_row ( battle . content , fragment )
 _mote_values = battle . content . row ( 7 , int ( row [ 32 ] [ 1 ] ) ) . values
 effects = SoulService . evolution_effects ( row , SoulService . stars ( battle . profile , fragment ) )
 capacity = int ( row [ 4 ] )
 duration = RewardBoostRules . scale_soul_duration ( int ( row [ 5 ] ) + int ( effects . duration ) )
 max_health = SoulService . battle_health ( row , SoulService . level ( battle . profile , fragment ) , int ( battle . hero . stats . defense_percent ) )
 var level = SoulService . level ( battle . profile , fragment )
 for index in _skill_rows . size ( ) :
  var link : Array = row [ 14 + index * 2 ]
  if int ( link [ 0 ] ) == 12 and int ( link [ 1 ] ) >= 0 and level >= int ( battle . content . row ( 12 , int ( link [ 1 ] ) ) . values [ 3 ] ) :
   _skill_rows [ index ] = int ( link [ 1 ] )
 position = battle . hero . position
 configure ( battle . content , int ( row [ 2 ] [ 0 ] ) , false , int ( row [ 2 ] [ 1 ] ) )
 if effects . full_charge : fill_charge ( )
 if library . prefetch_enabled :
  var id = int ( row [ 30 ] [ 0 ] )
  library . prefetch_action_atlases ( library . animation ( id ) , id , int ( row [ 30 ] [ 1 ] ) , { } )
func fill_charge ( ) -> void :
 if phase in [ Phase . CHARGING , Phase . IGNITING , Phase . READY , Phase . RETURNING ] : charge = capacity
func collect ( value : int ) -> void :
 if visible and charge < capacity : charge = mini ( capacity , charge + value )
func spawn_motes ( source : CombatFighter , count : int ) -> void :
 var body = _spirit_box ( )
 for _mote in count :
  _add_mote ( source , body )
func finish_wave_motes ( ) -> void :
 for mote in motes :
  collect ( mote . power )
  mote . free ( )
 motes . clear ( )
func _add_mote ( source : CombatFighter , body : Rect2 , saved : Dictionary = { } ) -> void :
 var mote = CombatSoulMote . new ( )
 mote . configure ( library , _mote_values , source , body , arena . random , saved )
 arena . actors . add_child ( mote )
 motes . append ( mote )
func _spirit_box ( ) -> Rect2 :
 var index = int ( record . frame_box_indices [ frame_id ] [ 0 ] )
 return CombatRules . world_box ( record . body_boxes [ index ] , position , scale . x )
func _step_motes ( count : int , animation_step : float ) -> void :
 var body = _spirit_box ( )
 var index = 0
 while index < count :
  var mote = motes [ index ]
  if mote . step ( position , body , arena . random , animation_step ) :
   collect ( mote . power )
   motes . remove_at ( index )
   mote . free ( )
   count -= 1
  else :
   index += 1
func start_transform ( ) -> bool :
 if phase != Phase . READY or arena . hero . dead : return false
 var hero = arena . hero
 if not hero . brain . change ( "change1" ) : return false
 hero . active_skill = -1
 hero . finished_action = false
 hero . attack_groups . clear ( )
 hero . keys . clear ( )
 hero . clear_attack_buffer ( )
 hero . pending_impact = Vector2 . ZERO
 hero . clear_airborne ( )
 phase = Phase . ENTERING
 charge = 0
 max_health = SoulService . battle_health ( row , SoulService . level ( arena . profile , fragment ) , int ( hero . stats . defense_percent ) )
 health = max_health
 return true
func step ( animation_step : float , live_motes : int ) -> void :
 if arena . hero . dead :
  hide ( )
  _stop_transform_art ( )
  return
 if is_instance_valid ( _transform_art ) and _transform_art . playing :
  _transform_art . position . y = arena . hero . elevation
  _transform_art . advance ( animation_step )
 if phase != Phase . ACTIVE and not visible : show ( )
 if visible :
  _follow_hero ( )
  advance ( animation_step )
 if live_motes > 0 : _step_motes ( live_motes , animation_step )
 match phase :
  Phase . CHARGING :
   if charge >= capacity :
    phase = Phase . IGNITING
    play ( 2 , false , true )
  Phase . IGNITING :
   if not playing :
    phase = Phase . READY
    play ( 3 , true , true )
  Phase . ENTERING :
   if arena . hero . finished_action :
    _apply_body ( true )
    phase = Phase . ACTIVE
    remaining = duration
    hide ( )
    _play_transform_art ( )
    arena . repel_transform_enemies ( )
  Phase . ACTIVE :
   if active_skill >= 0 and arena . hero . finished_action :
    if active_skill == 54 and _cast_started_tick >= 0 :
     print ( "DSXY_SOUL_SKILL_FINISHED " + JSON . stringify ( { "skill" : active_skill , "ticks" : arena . ticks - _cast_started_tick ,
      "hits" : arena . hit_count - _cast_started_hits , "scene" : arena . scene_id } ) )
    _cast_started_tick = -1
    active_skill = -1
    arena . hero . brain . change ( "stand" )
   remaining -= 1
   if remaining < 0 : _return_to_hero ( )
  Phase . RETURNING :
   if arena . hero . finished_action :
    arena . hero . brain . change ( "stand" )
    phase = Phase . CHARGING
    play ( int ( row [ 2 ] [ 1 ] ) , true , true )
func advance_settlement_art ( animation_step : float ) -> void :
 if arena . hero . dead : return
 if arena . hero . brain . entered and arena . hero . brain . current in [ "change1" , "change2" ] :
  arena . hero . brain . tick ( )
 if phase == Phase . ENTERING and arena . hero . finished_action :
  _apply_body ( true )
  phase = Phase . ACTIVE
  remaining = duration
  hide ( )
 elif phase == Phase . RETURNING and arena . hero . finished_action :
  arena . hero . brain . change ( "stand" )
  phase = Phase . CHARGING
  play ( int ( row [ 2 ] [ 1 ] ) , true , true )
 if visible : advance ( animation_step )
func _follow_hero ( ) -> void :
 var point = arena . hero . position
 if _following :
  if position . distance_squared_to ( point ) > 10000.0 :
   position = arena . constrain_position ( position . move_toward ( point , 8.0 ) )
   if not is_equal_approx ( position . x , point . x ) : scale . x = 1.0 if position . x < point . x else -1.0
  else :
   _following = false
   _follow_ticks = 0
 else :
  _follow_ticks = mini ( 15 , _follow_ticks + 1 )
  if _follow_ticks >= 15 and position . distance_squared_to ( point ) > 10000.0 : _following = true
func _apply_body ( transformed : bool ) -> void :
 var hero = arena . hero
 _clear_recovery_art ( )
 if transformed :
  hero . change_body ( int ( row [ 30 ] [ 0 ] ) , int ( row [ 31 ] ) , int ( row [ 30 ] [ 1 ] ) )
 else :
  var role : Array = library . row ( 3 , int ( arena . profile . hero ) ) . values
  hero . change_body ( int ( role [ 19 ] [ 0 ] ) , int ( role [ 21 ] ) , int ( role [ 19 ] [ 1 ] ) )
  hero . apply_equipment ( arena . profile )
func _return_to_hero ( ) -> void :
 _stop_transform_art ( )
 arena . hero . clear_attack_buffer ( )
 _apply_body ( false )
 arena . hero . brain . change ( "change2" )
 phase = Phase . RETURNING
 remaining = 0
 health = 0
 active_skill = -1
 _cooldowns . clear ( )
 show ( )
func _play_transform_art ( ) -> void :
 var hero = arena . hero
 var reference : Array = library . row ( 7 , int ( row [ 33 ] [ 1 ] ) ) . values [ 2 ]
 if not is_instance_valid ( _transform_art ) :
  _transform_art = LegacyActor . new ( )
  _transform_art . name = "SoulTransformEffect"
  _transform_art . z_index = 2
  _transform_art . configure ( library , int ( reference [ 0 ] ) , false , -1 )
  _transform_art . frame_event . connect ( _on_transform_frame )
  _transform_art . action_finished . connect ( _transform_art . hide )
  hero . add_child ( _transform_art )
 _transform_art . position . y = hero . elevation
 _transform_art . show ( )
 _transform_art . play ( int ( reference [ 1 ] ) , false , true )
func _on_transform_frame ( event : Dictionary ) -> void :
 var sound = int ( event . flags [ 6 ] )
 if sound != 254 and ProjectileRules . is_key_frame ( event ) :
  arena . combat_sound_requested . emit ( sound )
func _stop_transform_art ( ) -> void :
 if not is_instance_valid ( _transform_art ) or not _transform_art . visible : return
 _transform_art . playing = false
 _transform_art . hide ( )
func skill_at ( index : int ) -> int :
 return int ( _skill_rows [ index ] ) if index >= 0 and index < _skill_rows . size ( ) else -1
func cooldown_updates ( skill : int ) -> int :
 return maxi ( 0 , int ( _cooldowns . get ( skill , 0 ) ) - arena . ticks )
func cast ( index : int ) -> void :
 var skill = skill_at ( index )
 if skill < 0 or cooldown_updates ( skill ) > 0 or active_skill >= 0 : return
 var values : Array = library . row ( 12 , skill ) . values
 active_skill = skill
 _cast_started_tick = arena . ticks
 _cast_started_hits = arena . hit_count
 _cooldowns [ skill ] = arena . ticks + int ( values [ 5 ] ) + 1
 arena . hero . brain . change ( "skill" )
 arena . hero . play_ai ( int ( values [ 2 ] [ 1 ] ) , false )
 arena . hero . attack_groups = [ 1 ]
 print ( "DSXY_SOUL_SKILL " + JSON . stringify ( { "fragment" : fragment , "skill" : skill , "action" : int ( values [ 2 ] [ 1 ] ) , "tick" : arena . ticks } ) )
func apply_frame_effect ( event : Dictionary ) -> void :
 if ProjectileRules . parameter ( event , 19 , -1 ) != RECOVERY_ROW : return
 if _recovery_values . is_empty ( ) : _recovery_values = library . row ( 5 , RECOVERY_ROW ) . values
 _recovery_left = int ( _recovery_values [ 6 ] )
func step_recovery ( animation_step : float ) -> void :
 if _recovery_left <= 0 : return
 var hero = arena . hero
 if _recovery_left % int ( _recovery_values [ 8 ] ) == 0 :
  var amount = int ( _recovery_values [ 7 ] )
  hero . stats . hp = mini ( int ( hero . stats . max_hp ) , int ( hero . stats . hp ) + amount )
  var body = hero . body_rect ( )
  var feedback = LegacyDamageFeedback . new ( )
  feedback . configure ( Vector2 ( body . get_center ( ) . x , body . position . y - 30.0 ) , hero . position . y , amount , false , Color8 ( 0 , 255 , 0 ) , "+" )
  arena . actors . add_child ( feedback )
 _recovery_left -= 1
 if _recovery_left == 0 :
  _clear_recovery_art ( )
  return
 if not is_instance_valid ( _recovery_art ) : _create_recovery_art ( )
 _recovery_art . position . y = hero . body_rect ( ) . get_center ( ) . y - hero . position . y
 _recovery_art . advance ( animation_step )
func _create_recovery_art ( ) -> void :
 var reference : Array = _recovery_values [ 10 ]
 _recovery_art = LegacyActor . new ( )
 _recovery_art . configure ( library , int ( reference [ 0 ] ) , false , int ( reference [ 1 ] ) )
 var hero = arena . hero
 _recovery_art . position . y = hero . body_rect ( ) . get_center ( ) . y - hero . position . y
 hero . add_child ( _recovery_art )
func _clear_recovery_art ( ) -> void :
 if is_instance_valid ( _recovery_art ) : _recovery_art . free ( )
 _recovery_art = null
func take_damage ( amount : int ) -> int :
 var value = PackedFloat32Array ( [ amount , float ( effects . reduction ) / 100.0 ] )
 value [ 1 ] *= value [ 0 ]
 value [ 0 ] -= value [ 1 ]
 var reduced = maxi ( 1 , int ( value [ 0 ] ) )
 health = maxi ( 0 , health - reduced )
 if health == 0 : remaining = 0
 return reduced
func checkpoint ( ) -> Dictionary :
 var cooldowns : Dictionary = { }
 for skill in _cooldowns :
  var updates = cooldown_updates ( int ( skill ) )
  if updates > 0 : cooldowns [ str ( int ( skill ) ) ] = updates
 var saved = { "fragment" : fragment , "phase" : phase , "charge" : charge , "remaining" : remaining , "duration_multiplier" : RewardBoostRules . DOUHUN_DURATION_MULTIPLIER , "health" : health , "max_health" : max_health ,
  "spirit" : [ position . x , position . y , scale . x , action , cursor , ticks_left , playing , looped ] ,
  "follow" : [ _following , _follow_ticks ] , "skill" : active_skill , "cooldowns" : cooldowns }
 if not motes . is_empty ( ) :
  var flight : Array [ Dictionary ] = [ ]
  for mote in motes : flight . append ( mote . checkpoint ( ) )
  saved . motes = flight
 if _recovery_left > 0 :
  saved . recovery = { "remaining" : _recovery_left }
  if is_instance_valid ( _recovery_art ) :
   saved . recovery . frame = [ _recovery_art . cursor , _recovery_art . ticks_left ]
 return saved
func carry_to_next_room ( saved : Dictionary , fighter : Dictionary , mote_power : int ) -> void :
 if int ( saved . get ( "fragment" , -1 ) ) != fragment : return
 var carried = saved . duplicate ( true )
 carried . charge = mini ( capacity , int ( carried . charge ) + mote_power )
 carried . erase ( "motes" )
 carried . skill = -1
 carried . follow = [ false , 0 ]
 carried . spirit [ 0 ] = arena . hero . position . x
 carried . spirit [ 1 ] = arena . hero . position . y
 restore_checkpoint ( carried )
 if phase != Phase . ENTERING and phase != Phase . RETURNING : return
 var hero = arena . hero
 var transition = "change1" if phase == Phase . ENTERING else "change2"
 if not hero . brain . change ( transition ) or str ( fighter . state ) != transition : return
 hero . brain . entered = bool ( fighter . entered )
 hero . brain . elapsed = int ( fighter . elapsed )
 hero . restore_animation ( int ( fighter . action ) , int ( fighter . cursor ) , bool ( fighter . looped ) )
 hero . ticks_left = float ( fighter . ticks_left )
 hero . playing = bool ( fighter . playing )
 hero . finished_action = bool ( fighter . finished )
 hero . pending_frames . clear ( )
func restore_checkpoint ( saved : Dictionary ) -> void :
 _stop_transform_art ( )
 for mote in motes : mote . free ( )
 motes . clear ( )
 _recovery_left = 0
 _clear_recovery_art ( )
 if saved . is_empty ( ) or int ( saved . get ( "fragment" , -1 ) ) != fragment : return
 phase = int ( saved . phase ) as Phase
 charge = int ( saved . charge )
 remaining = mini ( duration , RewardBoostRules . rescale_soul_remaining ( int ( saved . remaining ) , float ( saved . get ( "duration_multiplier" , 1.0 ) ) ) )
 health = int ( saved . health )
 max_health = int ( saved . max_health )
 active_skill = int ( saved . get ( "skill" , -1 ) )
 _cooldowns . clear ( )
 for skill in saved . get ( "cooldowns" , { } ) :
  _cooldowns [ int ( skill ) ] = arena . ticks + int ( saved . cooldowns [ skill ] )
 var spirit : Array = saved . spirit
 position = Vector2 ( spirit [ 0 ] , spirit [ 1 ] )
 scale . x = float ( spirit [ 2 ] )
 show_sequence ( int ( spirit [ 3 ] ) , int ( spirit [ 4 ] ) )
 ticks_left = float ( spirit [ 5 ] )
 playing = bool ( spirit [ 6 ] )
 looped = bool ( spirit [ 7 ] )
 _following = bool ( saved . follow [ 0 ] )
 _follow_ticks = int ( saved . follow [ 1 ] )
 visible = phase != Phase . ACTIVE
 if phase == Phase . ACTIVE : _apply_body ( true )
 elif arena . hero . animation_id != int ( library . row ( 3 , int ( arena . profile . hero ) ) . values [ 19 ] [ 0 ] ) : _apply_body ( false )
 var recovery : Dictionary = saved . get ( "recovery" , { } )
 if not recovery . is_empty ( ) :
  _recovery_values = library . row ( 5 , RECOVERY_ROW ) . values
  _recovery_left = int ( recovery . remaining )
  if recovery . has ( "frame" ) :
   _create_recovery_art ( )
   _recovery_art . show_sequence ( _recovery_art . action , int ( recovery . frame [ 0 ] ) )
   _recovery_art . ticks_left = float ( recovery . frame [ 1 ] )
   _recovery_art . playing = true
 var flight : Array = saved . get ( "motes" , [ ] )
 if flight . is_empty ( ) : return
 var sources : Dictionary = { }
 for fighter in arena . fighters : sources [ fighter . editor_id ] = fighter
 var body = _spirit_box ( )
 for mote in flight :
  var source : CombatFighter = sources . get ( int ( mote . source ) )
  if source != null : _add_mote ( source , body , mote )
