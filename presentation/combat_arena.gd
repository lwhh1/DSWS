class_name CombatArena
extends Node2D
const TICK_RATE = 40
const TICK_SECONDS = 1.0 / TICK_RATE
const MELEE_IMPACT_SOUND = 57
const CONTROL_ART_PER_FRAME = 6
const DENSE_FIGHTER_COUNT = 40
const DENSE_WARM_BUDGET_USEC = 2800
const DROP_ART_PER_FRAME = 8
const CROWDED_COIN_PICKUP_TICKS = TICK_RATE / 4
signal experience_earned ( amount : int )
var daily_kills : Dictionary = { }
signal hero_defeated
signal room_cleared
signal melee_feedback_requested ( point : Vector2 , ground_y : float , amount : int , critical : bool , screen_critical : bool )
signal projectile_feedback_requested ( point : Vector2 , ground_y : float , amount : int , critical : bool , screen_critical : bool )
signal critical_death_requested ( fighter : CombatFighter , pose : Vector2i , height : float , velocity : Vector2 )
signal enemy_hit ( fighter : CombatFighter )
signal combat_sound_requested ( id : int )
signal message ( text : String )
var content : LegacyLibrary
var map_view = LegacyMap . new ( )
var actors = Node2D . new ( )
var hero : CombatFighter
var soul : CombatSoul
var fighters : Array [ CombatFighter ] = [ ]
var decorations : Array [ LegacyActor ] = [ ]
var _phantom_art : Array [ LegacyActor ] = [ ]
var script_actors : Dictionary = { }
var _town_npcs : Dictionary = { }
var side_quest_icons : Dictionary = { }
var projectiles : Array [ CombatProjectile ] = [ ]
var shadows : Array [ CombatShadow ] = [ ]
var _shadow_attack_pose = Vector2i ( -1 , -1 )
var ground_drops : Array [ LegacyGroundDrop ] = [ ]
var pending_drop_art : Array [ LegacyGroundDrop ] = [ ]
var _drop_log_tick : int = -1
var _drop_logs_this_tick : int = 0
var claim_ground_drops : Callable
var death_drop_pool : Callable
var _manual_ground_pick : LegacyGroundDrop
var _next_auto_claim : int = 0
var _crowded_coin_due : int = -1
var _auto_pickup_due : int = -1
var random = RandomNumberGenerator . new ( )
var scene_id : int = 0
var map_id : int = 0
var scene : Dictionary
var ground : Vector2
var remaining : int = 0
var cleared : bool = false
var victory_ticks : int = -1
var money_ticks : int = -1
var _money_wave : Array [ Dictionary ] = [ ]
var god_fight_ticks : int = -1
var max_combo : int = 0
var hits_received : int = 0
var _combo : int = 0
var _combo_left : int = 0
var _settlement_enabled : bool = false
var _bosses_remaining : int = 0
var _bosses_registered : int = 0
var exits : Array [ Dictionary ] = [ ]
var skill_ids : Array [ int ] = [ ]
var profile : Dictionary :
 set ( value ) :
  profile = value
  _refresh_skill_links ( )
var _skill_links : Dictionary = { }
var skill_link_revision : int = 0
var ticks : int = 0
var room_start_tick : int = 0
var hit_count : int = 0
var control_proc_counts : Dictionary = { }
var boss_control_proc_count : int
var last_room_profile : Dictionary = { }
var camera_shake_offset : Vector2i
var _pending_shake_offset : Vector2i
var _shake : Vector3i
var _opening_profile : Variant
var _training_activations : Dictionary = { }
var _room_has_soul : bool
var _spawn_slots : Array = [ ]
var _spawn_elapsed : int
var _spawned : int
var _spawn_total : int
var _spawn_amount : int
var _spawn_speed : int
var spawn_gate : SpawnGate
var camera_center : Vector2 = Vector2 . ZERO
var camera_view_size : Vector2 = SpawnGate . VIEW_SIZE
var camera_zoom : Vector2 = Vector2 . ONE
var ui_busy : bool = false
var _enemy_stat_percent : int
var _group_index : Dictionary = { }
var _group_index_dirty : bool
var _use_group_index : bool
var pending_control_art : Dictionary = { }
var batched_control_art : bool = false
func _init ( ) -> void :
 add_child ( map_view )
 add_child ( actors )
 actors . y_sort_enabled = true
 random . randomize ( )
static func room_resource_paths ( library : LegacyLibrary , id : int , state : Dictionary , restore_checkpoint : bool ,
  full_battle : bool = false ) -> Dictionary :
 var paths : Dictionary = { }
 var room : Dictionary = BossRushRules . room ( library , id , state )
 var room_art : String = room . get ( "artwork_path" , library . room_art_path ( id ) )
 if room_art . is_empty ( ) :
  for graphic in library . map_graphics ( library . read_json ( "maps/%d.json" % id ) ) :
   paths [ LegacyLibrary . ROOT + "graphics/map/%d.png" % int ( graphic ) ] = true
 else : paths [ room_art ] = true
 var definitions : Array = library . read_json ( "scenes/config.json" ) . object_types
 var role = int ( state . hero )
 var hero_animation = int ( library . row ( 3 , role ) . values [ 19 ] [ 0 ] )
 var suits = EquipmentService . appearance ( library , state )
 var stats = CombatRules . hero_stats ( library , state )
 var common : Array = library . row ( 0 , 0 ) . values
 library . collect_action_art ( paths , int ( common [ 2 ] [ 0 ] ) , int ( common [ 2 ] [ 1 ] ) , false , { } , 0 )
 library . collect_action_art ( paths , hero_animation , 0 , false , { } , 0 )
 library . collect_action_art ( paths , hero_animation , 0 , false , suits )
 if int ( room . flags ) == 4 :
  library . collect_action_art ( paths , int ( common [ 18 ] [ 0 ] ) , 2 )
  var boss_circle : Array = common [ 17 ]
  library . collect_action_art ( paths , int ( boss_circle [ 0 ] ) , int ( boss_circle [ 1 ] ) )
  var deployed_soul = SoulService . linked_row ( library , int ( state . get ( "active_soul" , -1 ) ) )
  if not deployed_soul . is_empty ( ) and int ( deployed_soul [ 30 ] [ 0 ] ) == 144 :
   library . collect_action_art ( paths , 144 , 17 )
   library . collect_action_sounds ( paths , 144 , 17 )
   LegacyGroundDrop . collect_room_art ( library , paths , room , state )
  if not deployed_soul . is_empty ( ) :
   _collect_bullet_art ( library , paths , [ int ( deployed_soul [ 33 ] [ 1 ] ) ] )
  if full_battle :
   LegacyGroundDrop . collect_room_art ( library , paths , room , state )
   library . collect_battle_animation ( paths , hero_animation , suits )
   _collect_bullet_art ( library , paths , ProjectileRules . emitted_ids ( hero_animation , true ) )
   for column in [ 3 , 4 , 5 , 6 , 7 ] :
    var reference : Array = common [ column ]
    library . collect_action_art ( paths , int ( reference [ 0 ] ) , int ( reference [ 1 ] ) )
   if not EquipmentService . running_lights ( library , state ) . is_empty ( ) :
    paths [ LegacyLibrary . ROOT + "equipment_light_normal.png" ] = true
   if not deployed_soul . is_empty ( ) :
    var body = int ( deployed_soul [ 30 ] [ 0 ] )
    library . collect_battle_animation ( paths , int ( deployed_soul [ 2 ] [ 0 ] ) )
    library . collect_battle_animation ( paths , body )
    _collect_bullet_art ( library , paths , ProjectileRules . SOUL_PROJECTILES . get ( body , [ ] ) + [ int ( deployed_soul [ 32 ] [ 1 ] ) ] )
    var recovery : Array = library . row ( 5 , CombatSoul . RECOVERY_ROW ) . values [ 10 ]
    library . collect_action_art ( paths , int ( recovery [ 0 ] ) , int ( recovery [ 1 ] ) )
  else :
   var opening_attacks = [ 10 , 11 , 15 , 16 , 17 ]
   if role == 2 : opening_attacks . append_array ( [ 18 , 39 ] )
   if role == 3 : opening_attacks . append ( 14 )
   for action in opening_attacks :
    library . collect_action_art ( paths , hero_animation , action , false , suits )
    library . collect_action_sounds ( paths , hero_animation , action )
   for key in 9 :
    var skill = SkillRules . assigned_row ( library , state , key )
    if skill < 0 : continue
    var values : Array = library . row ( 6 , skill ) . values
    if int ( values [ 5 ] ) == 2 : continue
    var action = int ( values [ 12 ] [ 1 ] )
    library . collect_action_art ( paths , hero_animation , action , false , suits )
    library . collect_action_sounds ( paths , hero_animation , action )
 for effect : Vector4i in stats . control_attacks + stats . recovery_effects :
  library . collect_action_art ( paths , CombatControlRules . EFFECT_ANIMATION , int ( CombatControlRules . ACTIONS . get ( effect . x , -1 ) ) )
 if int ( room . flags ) == 4 :
  if role == 2 :
   var shield = CombatControlRules . art_reference ( library , CombatControlRules . ICE_SHIELD )
   library . collect_action_art ( paths , shield . x , shield . y )
   library . collect_action_art ( paths , CombatControlRules . EFFECT_ANIMATION , CombatControlRules . ACTIONS [ CombatControlRules . FREEZE ] )
  if state . get ( "active_stage" , { } ) . get ( "kind" ) == MoneyStageRules . KIND :
   library . collect_action_art ( paths , 39 , 0 )
 if full_battle :
  for action in CombatControlRules . ACTIONS . values ( ) :
   library . collect_action_art ( paths , CombatControlRules . EFFECT_ANIMATION , int ( action ) )
  library . collect_action_art ( paths , CombatControlRules . EFFECT_ANIMATION , 14 )
  for column in [ 4 , 5 , 6 , 7 ] :
   var coin : Array = common [ column ]
   library . collect_action_art ( paths , int ( coin [ 0 ] ) , int ( coin [ 1 ] ) )
 var actor_animations = { -1 : hero_animation }
 var prepared : Dictionary = { }
 for actor in room . actors :
  var values : Array = actor . values
  var type = int ( values [ 0 ] )
  var definition : Array = definitions [ type ]
  var animation = int ( values [ 6 ] )
  var enemy = int ( definition [ 4 ] ) == 4 and int ( values [ 14 ] ) >= 0
  if enemy :
   actor_animations [ int ( actor . id ) ] = animation
   var icon : Array = library . row ( 4 , int ( values [ 14 ] ) ) . values [ 3 ]
   if int ( icon [ 0 ] ) >= 0 : library . collect_action_art ( paths , int ( icon [ 0 ] ) , int ( icon [ 1 ] ) , false , { } , 0 )
  var action = int ( values [ 7 ] )
  if animation < 0 or int ( definition [ 4 ] ) == 3 or ( not enemy and ( int ( definition [ 1 ] ) != 0 or type in [ 27 , 28 , 31 ] ) ) : continue
  var pair = Vector2i ( animation , -1 if full_battle and enemy else action )
  if prepared . has ( pair ) : continue
  prepared [ pair ] = true
  if full_battle and enemy :
   library . collect_battle_animation ( paths , animation )
  else :
   library . collect_action_art ( paths , animation , 0 )
   library . collect_action_art ( paths , animation , action )
  if enemy :
   if not full_battle :
    for opening_action in [ 4 , 8 , 15 ] :
     library . collect_action_art ( paths , animation , opening_action )
   _collect_bullet_art ( library , paths , ProjectileRules . emitted_ids ( animation , false ) )
 if id in ScriptService . PROLOGUE_SCENES or id == ScriptService . ENDING_SCENE :
  var scripts : Array = library . read_json ( "logic/scripts.json" ) [ id ] . scripts
  for script in scripts :
   for block in script :
    for command in block . commands :
     var opcode = int ( command . opcode )
     if opcode not in [ 3 , 5 ] : continue
     var args : Array = command . args
     var actor : Array = room . actors [ int ( args [ 0 ] ) ] . values
     var animation = hero_animation if int ( definitions [ int ( actor [ 0 ] ) ] [ 4 ] ) == 3 else int ( actor [ 6 ] )
     var action = int ( args [ 1 ] ) if opcode == 5 else ( int ( args [ 4 ] ) if int ( args [ 4 ] ) > 0 else int ( actor [ 7 ] ) )
     if animation < 0 : continue
     library . collect_action_art ( paths , animation , action , false , suits if animation == hero_animation else { } )
     library . collect_action_sounds ( paths , animation , action , false )
 if restore_checkpoint :
  var combat : Dictionary = state . get ( "combat" , { } )
  var soul_checkpoint : Dictionary = combat . get ( "soul" , { } )
  var soul_row = SoulService . linked_row ( library , int ( state . get ( "active_soul" , -1 ) ) )
  if not soul_row . is_empty ( ) and int ( room . flags ) == 4 :
   var sprite : Array = soul_row [ 2 ]
   library . collect_action_art ( paths , int ( sprite [ 0 ] ) , int ( sprite [ 1 ] ) )
   if not soul_checkpoint . is_empty ( ) :
    library . collect_action_art ( paths , int ( sprite [ 0 ] ) , int ( soul_checkpoint . spirit [ 3 ] ) )
    if int ( soul_checkpoint . phase ) == CombatSoul . Phase . ACTIVE :
     var body : Array = soul_row [ 30 ]
     actor_animations [ -1 ] = int ( body [ 0 ] )
     library . collect_action_art ( paths , int ( body [ 0 ] ) , int ( body [ 1 ] ) )
  var seen : Dictionary = { }
  var restored_controls : Dictionary = { }
  for item in combat . get ( "fighters" , [ ] ) :
   var editor_id = int ( item . id )
   var source = StageRules . spawn_source_id ( editor_id )
   var animation = int ( actor_animations . get ( source , -1 ) )
   var action = int ( item . action )
   var key = Vector2i ( animation , action )
   if animation >= 0 and not seen . has ( key ) :
    seen [ key ] = true
    library . collect_action_art ( paths , animation , action , false , suits if editor_id == -1 and animation == hero_animation else { } )
   for type in item . get ( "controls" , { } ) :
    restored_controls [ int ( type ) ] = true
  for type in restored_controls :
   var effect = CombatControlRules . art_reference ( library , type )
   library . collect_action_art ( paths , effect . x , effect . y )
 LegacyHUD . collect_opening_art ( library , paths , state , int ( room . flags ) != 4 )
 if id == 2 :
  for region in library . read_json ( "logic/stages.json" ) . regions :
   var actor : Array = room . actors [ int ( region . world_actor ) ] . values
   library . collect_action_art ( paths , int ( actor [ 6 ] ) , 0 , false , { } , 0 )
   library . collect_action_art ( paths , int ( actor [ 6 ] ) , int ( actor [ 7 ] ) + ( 1 if QuestRules . status ( state , int ( region . quest_id ) ) != 0 else 0 ) )
  var widgets : Array = library . read_json ( "ui/forms.json" ) . forms [ 34 ] . widgets
  for widget in widgets . slice ( 1 ) :
   library . collect_action_art ( paths , int ( widget . animation ) , int ( widget . action ) , true )
 return paths
static func _collect_bullet_art ( library : LegacyLibrary , paths : Dictionary , bullets : Array ) -> void :
 for bullet in bullets :
  if int ( bullet ) < 0 : continue
  var references : Array = library . row ( 7 , int ( bullet ) ) . values
  for phase in range ( 1 , 4 ) :
   var reference : Array = references [ phase ]
   if ProjectileRules . has_action ( reference ) :
    library . collect_action_art ( paths , int ( reference [ 0 ] ) , int ( reference [ 1 ] ) )
    library . collect_action_sounds ( paths , int ( reference [ 0 ] ) , int ( reference [ 1 ] ) )
func load_room ( library : LegacyLibrary , id : int , state : Dictionary , entry : Vector2 = Vector2 ( -1 , -1 ) , prepared_art : Dictionary = { } ) -> void :
 var started = Time . get_ticks_usec ( )
 var previous_scene = scene_id
 var loads_before = library . loading_totals . duplicate ( )
 var sections : Dictionary = { }
 _clear_pending_drop_art ( )
 for child in actors . get_children ( ) :
  child . free ( )
 soul = null
 fighters . clear ( )
 _group_index . clear ( )
 _group_index_dirty = true
 pending_control_art . clear ( )
 _drop_log_tick = -1
 _crowded_coin_due = -1
 _auto_pickup_due = -1
 batched_control_art = false
 _use_group_index = false
 control_proc_counts . clear ( )
 boss_control_proc_count = 0
 _training_activations . clear ( )
 decorations . clear ( )
 _phantom_art . clear ( )
 script_actors . clear ( )
 _town_npcs . clear ( )
 side_quest_icons . clear ( )
 projectiles . clear ( )
 shadows . clear ( )
 ground_drops . clear ( )
 _manual_ground_pick = null
 _next_auto_claim = 0
 _shake = Vector3i . ZERO
 _pending_shake_offset = Vector2i . ZERO
 camera_shake_offset = Vector2i . ZERO
 exits . clear ( )
 _money_wave . clear ( )
 skill_ids . clear ( )
 _reset_skill_links ( )
 map_view . clear ( )
 var checkpoint = Time . get_ticks_usec ( )
 sections . release_actors_ms = ( checkpoint - started ) / 1000.0
 var next_scene : Dictionary = BossRushRules . room ( library , id , state )
 var definitions : Array = library . read_json ( "scenes/config.json" ) . object_types
 var role : Dictionary = library . row ( 3 , int ( state . hero ) )
 var hero_animation = int ( role . values [ 19 ] [ 0 ] )
 var appearance = EquipmentService . appearance ( library , state )
 var cache : Dictionary = { }
 if content == library or not prepared_art . is_empty ( ) :
  cache = library . retain_room_cache ( id , next_scene , definitions , hero_animation , appearance )
 elif content != null :
  content . release_scene_cache ( )
 library . adopt_room_atlases ( prepared_art )
 if prepared_art . has ( LegacyLibrary . ROOT + "particles/goodBlueEffect.png" ) :
  LegacyGroundDrop . collect_room_art ( library , { } , next_scene , state , true )
 sections . prepare_cache_ms = ( Time . get_ticks_usec ( ) - checkpoint ) / 1000.0
 checkpoint = Time . get_ticks_usec ( )
 content = library
 profile = state
 daily_kills = { }
 scene_id = id
 room_start_tick = ticks
 scene = next_scene
 sections . scene_content_ms = ( Time . get_ticks_usec ( ) - checkpoint ) / 1000.0
 checkpoint = Time . get_ticks_usec ( )
 map_id = id
 map_view . configure ( content , map_id , id != 2 , next_scene )
 ground = map_view . ground_limits ( )
 sections . map_ms = ( Time . get_ticks_usec ( ) - checkpoint ) / 1000.0
 checkpoint = Time . get_ticks_usec ( )
 remaining = 0
 cleared = false
 victory_ticks = -1
 _bosses_remaining = 0
 _bosses_registered = 0
 var stage : Dictionary = state . get ( "active_stage" , { } )
 _enemy_stat_percent = StageRules . difficulty_percent ( content , stage , id )
 _settlement_enabled = not state . has ( "trial_skill_ids" ) and SettlementRules . stage_has_room ( content , stage , id )
 money_ticks = MoneyStageRules . duration ( content , stage ) if _settlement_enabled and stage . get ( "kind" ) == MoneyStageRules . KIND else -1
 god_fight_ticks = GodFightRules . duration ( content , stage ) if _settlement_enabled and stage . get ( "kind" ) == GodFightRules . KIND else -1
 restore_level_stats ( [ ] )
 hero = CombatFighter . new ( )
 hero . position = entry if entry . x >= 0 else Vector2 ( 160 , ground . x + 40 )
 actors . add_child ( hero )
 hero . setup ( self , hero_animation , content . ai_machine ( int ( role . values [ 21 ] ) ) , CombatRules . hero_stats ( content , state ) , true )
 hero . refresh_gear_recovery ( )
 hero . apply_equipment ( state )
 fighters . append ( hero )
 sections . hero_ms = ( Time . get_ticks_usec ( ) - checkpoint ) / 1000.0
 checkpoint = Time . get_ticks_usec ( )
 for link in role . links :
  if int ( link [ 0 ] ) == 6 :
   skill_ids . append ( int ( link [ 1 ] ) )
 if state . has ( "trial_skill_ids" ) :
  skill_ids . assign ( state . trial_skill_ids )
 var prologue = id in ScriptService . PROLOGUE_SCENES
 var ending = id == ScriptService . ENDING_SCENE
 var fragment = int ( state . get ( "active_soul" , -1 ) )
 _room_has_soul = int ( scene . flags ) == 4 and fragment >= 0 and not SoulService . linked_row ( content , fragment ) . is_empty ( )
 var queued = StageRules . spawn_slots ( content , stage , scene , id )
 _spawn_slots = queued . values ( )
 _spawn_elapsed = 0
 _spawned = 0
 var options : Array = stage . get ( "spawn_options" , [ 1 , 1 ] )
 _spawn_amount = int ( options [ 0 ] )
 _spawn_speed = int ( options [ 1 ] )
 _spawn_total = _spawn_slots . size ( ) * _spawn_amount
 remaining += _spawn_total
 if _spawn_total > 0 : _warm_spawn_art ( )
 spawn_gate = SpawnGate . create ( content , id , scene , state , stage )
 var controls : Array = hero . stats . control_attacks
 if not controls . is_empty ( ) and int ( scene . flags ) == 4 :
  var effects = content . animation ( CombatControlRules . EFFECT_ANIMATION )
  for control : Vector4i in controls :
   content . warm_action_atlases ( effects , int ( CombatControlRules . ACTIONS . get ( control . x , -1 ) ) )
 var room_spawn = hero . position
 for actor in scene . actors :
  var v : Array = actor . values
  var type = int ( v [ 0 ] )
  var definition : Array = definitions [ type ]
  var node : LegacyActor
  if int ( definition [ 4 ] ) == 3 :
   room_spawn = Vector2 ( v [ 8 ] , v [ 9 ] )
   if entry . x < 0 :
    hero . position = room_spawn
   if prologue or ending : script_actors [ int ( actor . id ) ] = hero
   continue
  if int ( definition [ 4 ] ) == 4 and int ( v [ 14 ] ) >= 0 :
   if queued . has ( int ( actor . id ) ) : continue
   var gate_excluded = spawn_gate != null and spawn_gate . has_enemy ( int ( actor . id ) ) and spawn_gate . is_clear_excluded ( int ( actor . id ) )
   var enemy = _add_enemy ( actor , definition , 0 , false , gate_excluded )
   if spawn_gate != null and spawn_gate . has_enemy ( int ( actor . id ) ) :
    if gate_excluded : enemy . set_meta ( "counts_for_clear" , false )
    enemy . waiting_for_activation = true
    enemy . hide ( )
   if enemy . get_meta ( "counts_for_clear" ) :
    remaining += 1
    if money_ticks > 0 : _money_wave . append ( { "actor" : actor , "definition" : definition } )
   node = enemy
  elif type == 44 :
   var exit_position = Vector2 ( v [ 8 ] , v [ 9 ] )
   node = _add_decoration ( int ( v [ 6 ] ) , int ( v [ 7 ] ) , exit_position )
   exits . append ( { "position" : exit_position , "script" : int ( v [ 5 ] ) , "actor" : int ( actor . id ) , "art" : node ,
    "rectangle" : Rect2 ( v [ 10 ] , v [ 11 ] , v [ 12 ] - v [ 10 ] , v [ 13 ] - v [ 11 ] ) } )
   if BossRushRules . active ( state ) : exits [ -1 ] . rush_exit = true
   if node != null and int ( scene . flags ) == 4 : node . hide ( )
  elif int ( definition [ 1 ] ) == 0 and int ( v [ 6 ] ) >= 0 and not type in [ 27 , 28 , 31 ] :
   node = _add_decoration ( int ( v [ 6 ] ) , int ( v [ 7 ] ) , Vector2 ( v [ 8 ] , v [ 9 ] ) )
   if node != null and int ( scene . flags ) == 1 and int ( definition [ 4 ] ) == 24 :
    _town_npcs [ int ( actor . id ) ] = node
  if node != null and ( prologue or ( ending and int ( actor . id ) == 34 ) ) :
   script_actors [ int ( actor . id ) ] = node
   node . visible = ( int ( v [ 2 ] ) & 8 ) != 0
   node . scale . x = -1 if ( int ( v [ 2 ] ) & 1 ) != 0 else 1
   if node is CombatFighter : node . play ( int ( v [ 7 ] ) )
 if id in ScriptService . TRAINING_GUIDES :
  _prepare_training_activations ( )
 hero . position = constrain_position ( hero . position )
 hero . origin = hero . position
 hero . reset_physics_interpolation ( )
 if spawn_gate != null :
  camera_center = hero . position
  spawn_gate . begin_entry ( hero . position )
 if money_ticks >= 0 and exits . is_empty ( ) :
  var point = constrain_position ( room_spawn + Vector2 ( 440 , 0 ) )
  var portal = _add_decoration ( 39 , 0 , point )
  portal . hide ( )
  exits . append ( { "position" : point , "script" : -1 , "actor" : -1 , "art" : portal ,
   "rectangle" : Rect2 ( point - Vector2 ( 100 , 34 ) , Vector2 ( 200 , 68 ) ) , "money_exit" : true } )
 if _room_has_soul :
  soul = CombatSoul . new ( )
  soul . bind ( self , fragment )
  actors . add_child ( soul )
 sections . actors_ms = ( Time . get_ticks_usec ( ) - checkpoint ) / 1000.0
 var loads : Dictionary = { }
 for key in loads_before : loads [ key ] = int ( library . loading_totals [ key ] ) - int ( loads_before [ key ] )
 last_room_profile = { "scene" : id , "previous_scene" : previous_scene , "total_ms" : ( Time . get_ticks_usec ( ) - started ) / 1000.0 ,
  "sections" : sections , "loads" : loads , "cache" : cache , "fighters" : fighters . size ( ) , "decorations" : decorations . size ( ) ,
  "map_commands" : map_view . commands . size ( ) , "map_draw_items" : map_view . get_child_count ( ) if map_view . partition_terrain else 1 }
 print ( "DSXY_ROOM_LOAD " + JSON . stringify ( last_room_profile ) )
 print ( "DSXY_ROOM scene=%d map=%d enemies=%d actors=%d" % [ scene_id , map_id , remaining , fighters . size ( ) ] )
func _warm_spawn_art ( ) -> void :
 var warmed : Dictionary = { }
 for actor in _spawn_slots :
  var values : Array = actor . values
  var animation = int ( values [ 6 ] )
  if warmed . has ( animation ) : continue
  warmed [ animation ] = true
  var record = content . animation ( animation )
  content . warm_action_atlases ( record , 0 )
  content . warm_action_atlases ( record , int ( values [ 7 ] ) )
func is_dense_encounter ( ) -> bool :
 return _spawn_total > DENSE_FIGHTER_COUNT or fighters . size ( ) > DENSE_FIGHTER_COUNT
func warm_dense_frames ( tree : SceneTree ) -> int :
 var actions : Dictionary = { }
 var definitions : Array = content . read_json ( "scenes/config.json" ) . object_types
 for actor in _spawn_slots :
  var values : Array = actor . values
  actions [ Vector2i ( int ( values [ 6 ] ) , int ( values [ 7 ] ) ) ] = true
  var row : Array = content . row ( 4 , int ( values [ 14 ] ) ) . values
  var machine = StageRules . enemy_machine ( content , definitions [ int ( values [ 0 ] ) ] , row )
  for state in machine . get ( "states" , [ ] ) :
   for block in state . blocks :
    for command in block . actions :
     if int ( command . type ) == 1 : actions [ Vector2i ( int ( values [ 6 ] ) , int ( command . args [ 0 ] [ 1 ] ) ) ] = true
 for fighter in fighters :
  actions [ Vector2i ( fighter . animation_id , fighter . action ) ] = true
  if not fighter . hero_controlled and fighter . boss_actor :
   for action in [ 10 , 11 , 14 , 15 , 16 , 17 , 18 ] : actions [ Vector2i ( fighter . animation_id , action ) ] = true
 for effect : Vector4i in hero . stats . control_attacks :
  actions [ CombatControlRules . art_reference ( content , effect . x ) ] = true
 for action in hero . record . action_lengths . size ( ) :
  actions [ Vector2i ( hero . animation_id , action ) ] = true
 var owners : Dictionary = { hero . animation_id : true }
 for actor in _spawn_slots : owners [ int ( actor . values [ 6 ] ) ] = true
 for fighter in fighters : owners [ fighter . animation_id ] = true
 for owner : int in owners :
  for bullet in ProjectileRules . emitted_ids ( owner , owner == hero . animation_id ) :
   var references : Array = content . row ( 7 , int ( bullet ) ) . values
   for phase in range ( 1 , 4 ) :
    if ProjectileRules . has_action ( references [ phase ] ) :
     actions [ Vector2i ( int ( references [ phase ] [ 0 ] ) , int ( references [ phase ] [ 1 ] ) ) ] = true
 for action in CombatControlRules . ACTIONS . values ( ) :
  actions [ Vector2i ( CombatControlRules . EFFECT_ANIMATION , int ( action ) ) ] = true
 var frames : Dictionary = { }
 var deadline = Time . get_ticks_usec ( ) + DENSE_WARM_BUDGET_USEC
 for pair : Vector2i in actions :
  if pair . x < 0 or pair . y < 0 : continue
  var record = content . animation ( pair . x )
  var count = LegacyLibrary . action_frame_count ( record , pair . y , true )
  if count == 0 : continue
  var offset = int ( record . action_offsets [ pair . y ] ) / 2
  for index in range ( offset , offset + count ) :
   var frame = int ( record . timeline [ index ] [ 1 ] )
   var key = Vector2i ( pair . x , frame )
   if frames . has ( key ) : continue
   frames [ key ] = true
   if pair . x == hero . animation_id and not hero . suits . is_empty ( ) :
    if not hero . _suit_frames . has ( frame ) :
     hero . _suit_frames [ frame ] = content . frame_commands ( pair . x , frame , false , hero . suits )
   else : content . frame_commands ( pair . x , frame )
   if tree != null and Time . get_ticks_usec ( ) >= deadline :
    await tree . process_frame
    deadline = Time . get_ticks_usec ( ) + DENSE_WARM_BUDGET_USEC
 LegacyGroundDrop . collect_room_art ( content , { } , scene , profile , true )
 return frames . size ( )
func _add_enemy ( actor : Dictionary , definition : Array , copy : int = 0 , restoring : bool = false , clear_excluded : bool = false ) -> CombatFighter :
 var values : Array = actor . values
 var row = content . row ( 4 , int ( values [ 14 ] ) )
 var enemy_row : Array = row . values
 var machine = StageRules . enemy_machine ( content , definition , enemy_row )
 var enemy = CombatFighter . new ( )
 enemy . breakable_prop = str ( machine . get ( "name" , "" ) ) == "dJiutanzi"
 enemy . editor_id = StageRules . spawn_id ( int ( actor . id ) , copy )
 enemy . data_id = int ( values [ 14 ] )
 enemy . position = Vector2 ( values [ 8 ] , values [ 9 ] )
 if copy > 0 :
  var offset = float ( ( copy + 1 ) / 2 ) * 45.0 * ( -1 if copy % 2 == 1 else 1 )
  enemy . position = constrain_position ( enemy . position + Vector2 ( offset , 0 ) )
 enemy . scale . x = -1
 enemy . loot_type = int ( values [ 22 ] )
 enemy . boss_actor = StageRules . boss_actor ( values , enemy_row )
 var stats = CombatRules . enemy_stats ( enemy_row )
 if not row . links . is_empty ( ) :
  var effects : Array = [ ]
  for link in row . links :
   if int ( link [ 0 ] ) == 5 : effects . append ( int ( link [ 1 ] ) )
  CombatControlRules . configure_stats ( stats , EquipmentRules . merge_effects ( content , effects ) )
 if _enemy_stat_percent != 100 and ( enemy . loot_type == 2 or StageRules . regular_enemy ( machine , enemy . loot_type ) ) :
  for stat in [ "hp" , "max_hp" , "attack" , "defense" ] :
   stats [ stat ] = int ( stats [ stat ] ) * _enemy_stat_percent / 100
 if BossRushRules . active ( profile ) : stats = BossRushRules . boss_stats ( content , profile . active_stage )
 enemy . defer_frame_art = _spawn_total > DENSE_FIGHTER_COUNT
 enemy . setup ( self , int ( values [ 6 ] ) , machine , stats , false )
 if BossRushRules . active ( profile ) : enemy . refresh_gear_recovery ( )
 if int ( scene . flags ) == 4 and enemy . boss_actor : enemy . add_boss_circle ( content . row ( 0 , 0 ) . values [ 17 ] )
 enemy . visible = not restoring
 actors . add_child ( enemy )
 enemy . hit_coin_base = int ( enemy_row [ 27 ] )
 var registered = _settlement_enabled and enemy . loot_type == 2 and not clear_excluded
 if registered :
  _bosses_registered += 1
  _bosses_remaining += 1
 if int ( enemy_row [ 30 ] [ 1 ] ) >= 0 :
  enemy . blood_remaining = int ( enemy_row [ 32 ] )
 if _room_has_soul : enemy . soul_remaining = int ( enemy_row [ 34 ] )
 enemy . set_meta ( "counts_for_clear" , ( not clear_excluded ) and ( enemy . boss_actor or str ( machine . get ( "name" , "" ) ) . begins_with ( "e" ) ) )
 if clear_excluded : enemy . set_meta ( "spawn_excluded" , true )
 fighters . append ( enemy )
 invalidate_fighter_groups ( )
 return enemy
func _advance_spawns ( elapsed : int , limit : int = -1 , restoring : bool = false ) -> void :
 _spawn_elapsed = elapsed
 if _spawned == _spawn_total or StageRules . spawn_due ( _spawned , _spawn_amount , _spawn_speed ) > elapsed : return
 var definitions : Array = content . read_json ( "scenes/config.json" ) . object_types
 var end = _spawn_total if limit < 0 else mini ( _spawned + limit , _spawn_total )
 while _spawned < end and StageRules . spawn_due ( _spawned , _spawn_amount , _spawn_speed ) <= elapsed :
  var actor : Dictionary = _spawn_slots [ _spawned / _spawn_amount ]
  _add_enemy ( actor , definitions [ int ( actor . values [ 0 ] ) ] , _spawned % _spawn_amount , restoring )
  _spawned += 1
func _prepare_training_activations ( ) -> void :
 var by_id : Dictionary = { }
 for fighter in fighters :
  by_id [ fighter . editor_id ] = fighter
 for actor in scene . actors :
  var values : Array = actor . values
  if values . size ( ) <= 21 or int ( values [ 18 ] ) != 3 or not by_id . has ( int ( actor . id ) ) :
   continue
  var parent : CombatFighter = by_id . get ( int ( values [ 20 ] ) )
  if parent == null : continue
  var fighter : CombatFighter = by_id [ int ( actor . id ) ]
  fighter . waiting_for_activation = true
  fighter . hide ( )
  _training_activations [ fighter ] = [ parent , int ( values [ 21 ] ) ]
func _activate_training_fighters ( restoring : bool = false ) -> void :
 for fighter : CombatFighter in _training_activations . keys ( ) :
  var condition : Array = _training_activations [ fighter ]
  var parent : CombatFighter = condition [ 0 ]
  if int ( parent . stats . hp ) > int ( condition [ 1 ] ) and not ( restoring and ( fighter . age > 0 or fighter . dead ) ) :
   continue
  fighter . waiting_for_activation = false
  fighter . show ( )
  _training_activations . erase ( fighter )
func _add_decoration ( animation : int , action_id : int , point : Vector2 ) -> LegacyActor :
 var record = content . animation ( animation )
 if record . action_lengths . is_empty ( ) :
  return null
 var decoration = LegacyActor . new ( )
 actors . add_child ( decoration )
 decoration . configure ( content , animation )
 decoration . play ( action_id )
 decoration . position = point
 decorations . append ( decoration )
 return decoration
func refresh_side_quest_icons ( markers : Dictionary ) -> void :
 for actor in side_quest_icons :
  side_quest_icons [ actor ] . visible = markers . has ( actor )
 for actor in markers :
  var npc : LegacyActor = _town_npcs . get ( actor )
  if npc == null : continue
  var reference : Array = content . row ( 0 , 0 ) . values [ int ( markers [ actor ] ) ]
  var marker : LegacyActor = side_quest_icons . get ( actor )
  if marker == null :
   marker = LegacyActor . new ( )
   marker . name = "SideQuestMarker"
   marker . configure ( content , int ( reference [ 0 ] ) , true , -1 )
   marker . z_index = 1
   var box : Array = npc . record . body_boxes [ int ( npc . record . frame_box_indices [ npc . frame_id ] [ 0 ] ) ]
   marker . position = Vector2 ( 0 , minf ( float ( box [ 1 ] ) , float ( box [ 3 ] ) ) - 8.0 )
   npc . add_child ( marker )
   side_quest_icons [ actor ] = marker
  marker . play ( int ( reference [ 1 ] ) )
  marker . show ( )
func _refresh_exits ( ) -> void :
 if int ( scene . flags ) != 4 : return
 var available = exits_available ( )
 for portal in exits :
  if is_instance_valid ( portal . art ) : portal . art . visible = available and _exit_released ( portal )
func _exit_released ( portal : Dictionary ) -> bool :
 if spawn_gate == null : return true
 return spawn_gate . is_exit_released ( int ( portal . get ( "actor" , -1 ) ) )
func set_camera_view ( view_size : Vector2 , zoom : Vector2 ) -> void :
 if view_size . x > 0.0 and view_size . y > 0.0 and is_finite ( view_size . x ) and is_finite ( view_size . y ) :
  camera_view_size = view_size
 else :
  camera_view_size = SpawnGate . VIEW_SIZE
 if zoom . x > 1e-6 and zoom . y > 1e-6 and is_finite ( zoom . x ) and is_finite ( zoom . y ) :
  camera_zoom = zoom
 else :
  camera_zoom = Vector2 . ONE
func camera_world_rect ( ) -> Rect2 :
 var view_size = camera_view_size
 if view_size . x <= 0.0 or view_size . y <= 0.0 or not is_finite ( view_size . x ) or not is_finite ( view_size . y ) :
  view_size = SpawnGate . VIEW_SIZE
 var zoom = camera_zoom
 if zoom . x <= 1e-6 or zoom . y <= 1e-6 or not is_finite ( zoom . x ) or not is_finite ( zoom . y ) :
  zoom = Vector2 . ONE
 var half = view_size / ( zoom * 2.0 )
 return Rect2 ( camera_center - half , view_size / zoom )
func _step_spawn_gate ( ) -> void :
 if spawn_gate == null : return
 var by_actor : Dictionary = { }
 var hp : Dictionary = { }
 var dead : Dictionary = { }
 for fighter in fighters :
  if fighter . hero_controlled : continue
  by_actor [ fighter . editor_id ] = fighter
  hp [ fighter . editor_id ] = int ( fighter . stats . hp )
  dead [ fighter . editor_id ] = fighter . dead
 var camera_rect = camera_world_rect ( )
 var events : Dictionary = spawn_gate . evaluate ( hero . position , camera_rect , hp , dead , ui_busy )
 for id in events . show :
  var shown = by_actor . get ( id , null )
  if shown != null and shown . waiting_for_activation :
   shown . waiting_for_activation = false
   shown . show ( )
 for id in events . hide :
  var hidden_fighter = by_actor . get ( id , null )
  if hidden_fighter != null and not hidden_fighter . waiting_for_activation and not hidden_fighter . dead :
   hidden_fighter . waiting_for_activation = true
   hidden_fighter . hide ( )
 if bool ( events . changed ) : _refresh_exits ( )
func exits_available ( ) -> bool :
 if not cleared or ( remaining != 0 and money_ticks != 0 ) : return false
 return not _has_live_boss ( )
func _has_live_boss ( ) -> bool :
 for fighter in fighters :
  if not fighter . hero_controlled and fighter . boss_actor and not fighter . dead and not bool ( fighter . get_meta ( "spawn_excluded" , false ) ) : return true
 return false
func _respawn_money_wave ( ) -> void :
 for index in range ( projectiles . size ( ) - 1 , -1 , -1 ) :
  var projectile = projectiles [ index ]
  if projectile . owner_fighter . hero_controlled : continue
  projectiles . remove_at ( index )
  projectile . free ( )
 if is_instance_valid ( soul ) : soul . finish_wave_motes ( )
 for index in range ( fighters . size ( ) - 1 , 0 , -1 ) :
  var fighter = fighters [ index ]
  if not fighter . dead or not fighter . get_meta ( "counts_for_clear" , false ) : continue
  fighters . remove_at ( index )
  fighter . free ( )
 for spawn in _money_wave :
  _add_enemy ( spawn . actor , spawn . definition )
  remaining += 1
var dense_tick_sections_usec : Vector4i
func tick ( direction : Vector2 , opening_profile : Variant = null , trace_dense : bool = false ) -> void :
 var started = Time . get_ticks_usec ( ) if trace_dense else 0
 if trace_dense : dense_tick_sections_usec = Vector4i . ZERO
 if god_fight_timed_out ( ) : return
 ticks += 1
 if victory_ticks > 0 : victory_ticks -= 1
 if money_ticks > 0 :
  money_ticks -= 1
  if money_ticks == 0 :
   victory_ticks = SettlementRules . VICTORY_TICKS
   cleared = true
   _shake = Vector3i . ZERO
   _pending_shake_offset = Vector2i . ZERO
   camera_shake_offset = Vector2i . ZERO
   _refresh_exits ( )
   room_cleared . emit ( )
 if money_ticks == 0 :
  if not ground_drops . is_empty ( ) : _step_ground_drops ( )
  advance_settlement_art ( BattleVisualRules . victory_animation_step ( victory_ticks ) ,
   direction , victory_ticks == 0 )
  return
 if god_fight_ticks > 0 :
  god_fight_ticks -= 1
  if god_fight_timed_out ( ) : return
 if _spawned < _spawn_total :
  _advance_spawns ( _spawn_elapsed + 1 )
  if _spawned == _spawn_total and _bosses_registered > 0 and _bosses_remaining == 0 :
   _finish_boss_victory ( )
 if spawn_gate != null : _step_spawn_gate ( )
 var animation_step = BattleVisualRules . victory_animation_step ( victory_ticks )
 if _combo_left > 0 :
  _combo_left -= 1
  if _combo_left == 0 : _combo = 0
 if not _skill_links . is_empty ( ) :
  for key in _skill_links . keys ( ) :
   var expires = int ( _skill_links [ key ] . expires )
   if expires > 0 and ticks >= expires : _remove_skill_link ( key , "expired" )
 hero . keys . advance ( )
 hero . joy = direction
 _step_camera_shake ( )
 _shadow_attack_pose = Vector2i ( -1 , -1 )
 var live_projectiles = projectiles . size ( )
 var live_shadows = shadows . size ( )
 var live_motes = soul . motes . size ( ) if is_instance_valid ( soul ) else 0
 var cinematic_actors = not script_actors . is_empty ( )
 var measuring = opening_profile != null
 var fighter_timing : Variant = { } if measuring else null
 var section_started = 0
 var longest_fighter_usec = 0
 _use_group_index = true
 if measuring :
  _opening_profile = opening_profile
  section_started = Time . get_ticks_usec ( )
  opening_profile . before_fighters_usec = section_started - int ( opening_profile . start_usec )
 var fighters_started = Time . get_ticks_usec ( ) if trace_dense else 0
 for fighter in fighters :
  if fighter . waiting_for_activation or ( cinematic_actors and not fighter . visible ) : continue
  if fighter . age == 0 and not fighter . hero_controlled and absf ( fighter . position . x - hero . position . x ) > 1250 :
   continue
  if measuring : fighter_timing . clear ( )
  var fighter_started = Time . get_ticks_usec ( ) if measuring else 0
  fighter . tick ( TICK_SECONDS , fighter_timing , animation_step )
  if measuring :
   var elapsed = Time . get_ticks_usec ( ) - fighter_started
   if elapsed > longest_fighter_usec :
    longest_fighter_usec = elapsed
    opening_profile . slowest_fighter = { "id" : fighter . editor_id , "animation" : fighter . animation_id ,
     "action" : fighter . action , "frame" : fighter . frame_id , "usec" : elapsed , "sections" : fighter_timing . duplicate ( ) }
 if measuring :
  _opening_profile = null
  var now = Time . get_ticks_usec ( )
  opening_profile . fighters_usec = now - section_started
  section_started = now
 var extras_started = Time . get_ticks_usec ( ) if trace_dense else 0
 if live_projectiles > 0 : _step_projectiles ( live_projectiles , animation_step )
 if live_shadows > 0 : _step_shadows ( live_shadows )
 if not _phantom_art . is_empty ( ) : _step_phantom_art ( animation_step )
 _use_group_index = false
 if not ground_drops . is_empty ( ) : _step_ground_drops ( )
 if is_instance_valid ( soul ) : soul . step ( animation_step , live_motes )
 if not _training_activations . is_empty ( ) : _activate_training_fighters ( )
 if measuring :
  var now = Time . get_ticks_usec ( )
  opening_profile . projectiles_usec = now - section_started
  section_started = now
 var decorations_started = Time . get_ticks_usec ( ) if trace_dense else 0
 for decoration in decorations :
  if decoration . visible and absf ( decoration . position . x - hero . position . x ) < 850 :
   decoration . advance ( 1.0 )
 for marker : LegacyActor in side_quest_icons . values ( ) :
  if marker . visible : marker . advance ( animation_step )
 if measuring :
  var now = Time . get_ticks_usec ( )
  opening_profile . decorations_usec = now - section_started
  section_started = now
 if not cleared and money_ticks < 0 and remaining == 0 :
  cleared = true
  _refresh_exits ( )
  room_cleared . emit ( )
 elif money_ticks > 0 and remaining == 0 and not hero . dead and not _money_wave . is_empty ( ) :
  _respawn_money_wave ( )
 if measuring :
  opening_profile . finish_usec = Time . get_ticks_usec ( ) - section_started
 if trace_dense :
  dense_tick_sections_usec = Vector4i ( fighters_started - started , extras_started - fighters_started ,
   decorations_started - extras_started , Time . get_ticks_usec ( ) - decorations_started )
func advance_settlement_art ( step : float = 1.0 , direction : Vector2 = Vector2 . ZERO , can_walk : bool = false ) -> void :
 if not _phantom_art . is_empty ( ) : _step_phantom_art ( step )
 if is_instance_valid ( soul ) : soul . advance_settlement_art ( step )
 if can_walk and not hero . dead :
  hero . walk_after_settlement ( direction )
 else :
  hero . advance_settlement_art ( step )
 for index in range ( 1 , fighters . size ( ) ) :
  var fighter = fighters [ index ]
  if fighter . visible and not fighter . waiting_for_activation : fighter . advance_settlement_art ( step )
 for decoration in decorations :
  if decoration . visible and absf ( decoration . position . x - hero . position . x ) < 850 :
   decoration . advance ( step )
func constrain_position ( point : Vector2 , from : Vector2 = Vector2 . INF ) -> Vector2 :
 var x = clampf ( point . x , 32 , map_view . pixel_size . x - 32 )
 if not map_view . uses_tile_collision : return Vector2 ( x , clampf ( point . y , ground . x , ground . y ) )
 if from == Vector2 . INF : return map_view . walkable_position ( Vector2 ( x , point . y ) )
 if from == point : return point
 return map_view . move_on_tiles ( from , Vector2 ( x , clampf ( point . y , 0 , map_view . pixel_size . y - 1 ) ) )
func flash_near_hero ( fighter : CombatFighter , radius : int , behind : int ) -> void :
 if not is_instance_valid ( hero ) or hero . dead : return
 var center = hero . position
 var point = center
 if behind != 0 :
  point . x -= float ( behind ) * hero . scale . x
  var available = constrain_position ( point , center )
  if absf ( available . x - center . x ) < behind * 0.5 :
   point . x = center . x + float ( behind ) * hero . scale . x
 elif radius > 0 :
  var low_x = constrain_position ( center - Vector2 ( radius , 0 ) , center ) . x
  var high_x = constrain_position ( center + Vector2 ( radius , 0 ) , center ) . x
  var low_y = constrain_position ( center - Vector2 ( 0 , radius ) , center ) . y
  var high_y = constrain_position ( center + Vector2 ( 0 , radius ) , center ) . y
  point = Vector2 ( EquipmentRules . roll_value ( int ( low_x ) , int ( high_x ) , random ) ,
   EquipmentRules . roll_value ( int ( low_y ) , int ( high_y ) , random ) )
 fighter . position = constrain_position ( point , center )
 fighter . scale . x = 1 if center . x >= fighter . position . x else -1
 fighter . reset_physics_interpolation ( )
 fighter . target = hero
func god_fight_timed_out ( ) -> bool :
 return god_fight_ticks == 0 and victory_ticks < 0
func invalidate_fighter_groups ( ) -> void :
 _group_index_dirty = true
func _fighters_in_group ( group : int ) -> Array :
 if not _use_group_index : return fighters
 if _group_index_dirty :
  _group_index . clear ( )
  for fighter in fighters :
   var team : int = fighter . group_id
   if not _group_index . has ( team ) : _group_index [ team ] = [ ]
   _group_index [ team ] . append ( fighter )
  _group_index_dirty = false
 return _group_index . get ( group , [ ] )
func nearest_target ( source : CombatFighter , groups : Array ) -> CombatFighter :
 var nearest : CombatFighter
 var shortest = INF
 var candidates = _fighters_in_group ( int ( groups [ 0 ] ) ) if groups . size ( ) == 1 else fighters
 if _use_group_index and groups . size ( ) == 1 and candidates . size ( ) == 1 :
  var only : CombatFighter = candidates [ 0 ]
  return only if only != source and only . is_combat_active ( ) else null
 for candidate : CombatFighter in candidates :
  if candidate == source or not candidate . is_combat_active ( ) or not CombatRules . has_id ( groups , candidate . group_id ) :
   continue
  var distance = candidate . position . distance_squared_to ( source . position )
  if distance < shortest :
   shortest = distance
   nearest = candidate
 return nearest
func projectile_target ( point : Vector2 , group : int ) -> CombatFighter :
 var nearest : CombatFighter
 var shortest = int ( map_view . pixel_size . x )
 for candidate : CombatFighter in _fighters_in_group ( group ) :
  if not candidate . is_combat_active ( ) or candidate . group_id != group : continue
  var distance = int ( candidate . position . distance_to ( point ) )
  if distance < shortest :
   shortest = distance
   nearest = candidate
 return nearest
func process_frame ( source : CombatFighter , frame : Dictionary ) -> void :
 if source . dead or money_ticks == 0 :
  return
 var event : Dictionary = frame . data
 var displacement = int ( event . flags [ 2 ] )
 if displacement > 127 :
  displacement -= 256
 if displacement != 0 :
  source . position = constrain_position ( source . position + Vector2 ( displacement * source . scale . x , 0 ) , source . position )
 request_frame_shake ( event )
 var id = ProjectileRules . parameter ( event , 2 , -1 )
 var soul_in_battle = soul_active ( )
 var hero_transforming = soul_entering ( )
 var transformed = source . hero_controlled and soul_in_battle
 var key_frame = ProjectileRules . is_key_frame ( event )
 if key_frame :
  var sound = int ( event . flags [ 6 ] )
  if sound != 254 : combat_sound_requested . emit ( sound )
  if transformed : soul . apply_frame_effect ( event )
  var recovery_id = ProjectileRules . parameter ( event , 19 , -1 )
  if recovery_id >= 0 and not ( transformed and recovery_id == CombatSoul . RECOVERY_ROW ) :
   _apply_frame_status ( content . row ( 5 , recovery_id ) . values , source , source )
  if source . active_skill >= 0 and not transformed and ProjectileRules . parameter ( event , 18 ) != 0 :
   for link in content . row ( 6 , source . active_skill ) . links :
    if int ( link [ 0 ] ) == 5 : _apply_frame_status ( content . row ( 5 , int ( link [ 1 ] ) ) . values , source , source )
   apply_player_skill_effect ( source , source . active_skill , true )
  if source == hero and source . animation_id == CombatShadow . MONKEY_ANIMATION and not hero_transforming :
   var lifetime = ProjectileRules . parameter ( event , 14 )
   if lifetime > 0 :
    var shadow = _add_shadow ( CombatShadow . parameters ( event ) )
    print ( "DSXY_SHADOW_START " + JSON . stringify ( { "tick" : ticks , "row" : source . active_skill ,
     "lifetime" : shadow . remaining , "delay" : ProjectileRules . parameter ( event , 16 , 6 ) ,
     "damage_percent" : shadow . damage_percent } ) )
   if not shadows . is_empty ( ) : _shadow_attack_pose = Vector2i ( frame . action , frame . cursor )
  if not source . hero_controlled :
   source . start_self_jump ( ProjectileRules . parameter ( event , 12 ) )
 if id >= 0 and key_frame :
  var emitted : Array = ProjectileRules . SOUL_PROJECTILES . get ( source . animation_id , [ ] ) if transformed else ProjectileRules . emitted_ids ( source . animation_id , source . hero_controlled )
  if id in emitted :
   _spawn_projectile ( source , id , event )
 if source . attack_groups . is_empty ( ) or not key_frame :
  return
 var box_index = int ( source . record . frame_box_indices [ int ( frame . frame ) ] [ 1 ] )
 var attack_rect = source . box_rect ( source . record . attack_boxes [ box_index ] )
 var pull_speed = ProjectileRules . parameter ( event , 0 )
 var pull_box = _frame_zone ( event , 0 , source . position , source . scale . x ) if pull_speed != 0 else Rect2 ( )
 var pull_anchor = _frame_zone ( event , 1 , source . position , source . scale . x ) . position if pull_speed != 0 else source . position
 var can_hit = attack_rect . has_area ( )
 var can_pull = pull_box . has_area ( )
 if not can_hit and not can_pull :
  return
 var pull_x = ProjectileRules . parameter ( event , 1 )
 var percent = ProjectileRules . parameter ( event , 8 , 100 )
 var status = _frame_status ( event )
 var skill_percent = 0
 var skill_flat = 0
 if not transformed and source . active_skill >= 0 :
  var skill : Array = content . row ( 6 , source . active_skill ) . values
  skill_percent = int ( skill [ 33 ] )
  skill_flat = int ( skill [ 34 ] )
 var soul_bonus = int ( soul . effects . damage ) if transformed else 0
 var fox_energy = source . hero_controlled and not transformed and source . animation_id == 24 and CombatFighter . FOX_BASIC_ENERGY . has ( int ( frame . action ) )
 var resource_on_hit = 0
 if fox_energy :
  if not source . basic_energy_awarded : resource_on_hit = int ( CombatFighter . FOX_BASIC_ENERGY [ int ( frame . action ) ] )
 elif source . hero_controlled and not transformed :
  resource_on_hit = ProjectileRules . parameter ( event , 5 )
 var critical_bonus = source . control_strength ( CombatControlRules . CRITICAL_DAMAGE )
 var played_impact = not source . hero_controlled
 var indexed = _use_group_index and source . attack_groups . size ( ) == 1
 var candidates = _fighters_in_group ( int ( source . attack_groups [ 0 ] ) ) if indexed else fighters
 for target : CombatFighter in candidates :
  if target == source or not target . is_combat_active ( ) or ( not indexed and not CombatRules . has_id ( source . attack_groups , target . group_id ) ) or ( hero_transforming and target . hero_controlled ) :
   continue
  var soul_hit = transformed or ( target . hero_controlled and soul_in_battle )
  var body = target . body_rect ( )
  if not body . has_area ( ) : continue
  var hit = can_hit and attack_rect . intersects ( body , true )
  var pull = can_pull and pull_box . intersects ( body , true )
  if not hit and not pull : continue
  var armored = target . has_super_armor ( )
  if pull and not armored :
   _pull_toward ( target , pull_anchor , pull_speed )
  if not hit : continue
  var mark = Vector2 ( body . get_center ( ) . x , body . position . y - 30.0 )
  var ground_y = target . position . y
  if not ProjectileRules . plane_matches ( event , source . position . y , ground_y , 35 ) : continue
  if not armored and pull_x != 0 : target . pending_impact . x += - pull_x if target . position . x >= source . position . x else pull_x
  var can_miss = not source . airborne and not ( target . group_id == 1 and target . airborne )
  var dodge = target . effective_dodge ( )
  var accuracy = int ( source . stats . hit ) - dodge
  if can_miss and ( soul_hit or accuracy <= 10000 ) and _hit_misses ( int ( source . stats . hit ) , dodge , target , "melee" ) :
   melee_feedback_requested . emit ( mark , ground_y , 0 , false , false )
   continue
  if soul_hit :
   var flowing_claws = transformed and soul . active_skill == 54 and int ( frame . action ) == 17 and int ( event . flags [ 1 ] ) == 2
   if not flowing_claws : source . set_frame_extension ( int ( event . flags [ 1 ] ) )
   target . set_frame_extension ( int ( event . flags [ 1 ] ) )
  var immune = target . frame_parameter ( 6 ) != 0
  if target . hit_coin_base > 0 and int ( event . flags [ 0 ] ) != 0 and not armored and not immune :
   var coins = GroundLootRules . hit_coin_drop ( target . hit_coin_base , random )
   combat_sound_requested . emit ( 5003 )
   for index in coins . x :
    _spawn_ground_drop ( { "kind" : GroundLootRules . COINS , "amount" : coins . y } , target , source , target . elevation , target . airborne )
  var luwu_opening_hit = not source . hero_controlled and source . animation_id == 139 and int ( frame . action ) == 14 and int ( event . flags [ 0 ] ) == 3
  if immune : continue
  if int ( event . flags [ 3 ] ) != 1 and not luwu_opening_hit :
   if not armored : target . receive_melee_frame ( 0 , event , source , true )
   if not status . is_empty ( ) : _apply_frame_status ( status , target , source )
   continue
  var measuring = _opening_profile != null and not _opening_profile . has ( "melee_hit" )
  var damage_started = Time . get_ticks_usec ( ) if measuring else 0
  var hp_before = int ( target . stats . hp ) if measuring else 0
  var weakness = Vector2i ( source . control_strength ( CombatControlRules . WEAK_ATTACK ) , target . control_strength ( CombatControlRules . WEAK_DEFENSE ) )
  var attacker = source . damage_stats ( )
  var defender = target . damage_stats ( )
  var result = CombatRules . roll_damage ( attacker , defender , percent , random , skill_percent , skill_flat , false , soul_bonus , weakness , critical_bonus )
  var amount = target . apply_ice_shield_reduction ( int ( result . amount ) , random )
  _apply_damage_exchange ( source , target , amount )
  _record_level_hit ( source , target , amount )
  var was_airborne = target . airborne
  var fatal_fx = source . hero_controlled and bool ( result . critical ) and amount >= int ( target . stats . hp ) and target . critical_death_eligible ( )
  var pose = Vector2i ( target . action , target . cursor ) if fatal_fx else Vector2i . ZERO
  var height = target . elevation
  amount = target . receive_melee_frame ( amount , event , source , not armored )
  _trace_skill_damage ( source , target , attacker , defender , amount , "melee" )
  if amount > 0 and not played_impact :
   played_impact = true
   combat_sound_requested . emit ( MELEE_IMPACT_SOUND )
  if amount > 0 and resource_on_hit > 0 :
   if fox_energy : source . basic_energy_awarded = true
   var before = int ( source . stats . resource )
   source . stats . resource = mini ( int ( source . stats . max_resource ) , before + resource_on_hit )
   if int ( source . stats . resource ) > before :
    print ( "DSXY_ATTACK_RESOURCE scene=%d role=%d action=%d gain=%d resource=%d" % [
     scene_id , int ( profile . hero ) , int ( frame . action ) , int ( source . stats . resource ) - before , int ( source . stats . resource ) ] )
   resource_on_hit = 0
  if amount > 0 : _apply_hit_effects ( source , target , source . position . x , source . scale . x , was_airborne )
  if not status . is_empty ( ) : _apply_frame_status ( status , target , source )
  if fatal_fx and target . dead : _critical_death ( target , pose , height , source . position . x , event )
  hit_count += 1
  var critical = bool ( result . critical )
  var screen_critical = source . hero_controlled and critical
  var feedback_started = Time . get_ticks_usec ( ) if measuring else 0
  melee_feedback_requested . emit ( mark , ground_y , amount , critical , screen_critical )
  if measuring :
   _opening_profile . melee_hit = { "source" : source . editor_id , "target" : target . editor_id , "action" : int ( frame . action ) ,
    "frame" : int ( frame . frame ) , "amount" : amount , "critical" : critical , "screen_critical" : screen_critical ,
    "hp_delta" : int ( target . stats . hp ) - hp_before , "point" : [ mark . x , mark . y ] , "ground_y" : ground_y ,
    "damage_usec" : feedback_started - damage_started , "feedback_usec" : Time . get_ticks_usec ( ) - feedback_started }
func _frame_zone ( event : Dictionary , kind : int , origin : Vector2 , facing : float ) -> Rect2 :
 for zone in event . rectangles :
  if int ( zone [ 0 ] ) != kind : continue
  var x = float ( zone [ 1 ] ) if facing > 0.0 else - float ( zone [ 1 ] + zone [ 3 ] )
  return Rect2 ( origin + Vector2 ( x , zone [ 2 ] ) , Vector2 ( zone [ 3 ] , zone [ 4 ] ) )
 return Rect2 ( origin , Vector2 . ZERO )
func _pull_toward ( target : CombatFighter , anchor : Vector2 , speed : int ) -> void :
 var offset = anchor - target . position - target . pending_impact
 if offset . length_squared ( ) <= float ( speed ) * speed :
  target . pending_impact += offset
  return
 var angle = ( Vector2 ( atan2 ( offset . x , offset . y ) * 180.0 / ProjectileRules . ANGLE_DIVISOR , 0 ) * ProjectileRules . DEGREE ) . x
 target . pending_impact += Vector2 ( sin ( angle ) * speed , cos ( angle ) * speed )
func _frame_status ( event : Dictionary ) -> Array :
 var row = ProjectileRules . parameter ( event , 17 , -1 )
 return content . row ( 5 , row ) . values if row >= 0 else [ ]
func _apply_frame_status ( values : Array , target : CombatFighter , source : CombatFighter ) -> void :
 if target . dead or ( target . hero_controlled and soul_entering ( ) ) : return
 var type = int ( values [ 4 ] )
 if not CombatControlRules . MAX_DURATION . has ( type ) : return
 target . apply_control ( type , int ( values [ 6 ] ) , int ( values [ 7 ] ) , false , batched_control_art and fighters . size ( ) > 40 , int ( values [ 8 ] ) , source . editor_id )
func apply_player_skill_effect ( source : CombatFighter , row : int , buff_frame : bool ) -> void :
 if source != hero or source . dead or soul_active ( ) or soul_entering ( ) : return
 var values : Array = content . row ( 6 , row ) . values
 var type = PlayerSkillEffects . type_for ( values )
 if type < 0 or PlayerSkillEffects . at_buff_frame ( type ) != buff_frame : return
 if int ( profile . hero ) != int ( PlayerSkillEffects . EFFECTS [ type ] . role ) : return
 var rank = int ( values [ 2 ] )
 var steps = PlayerSkillEffects . duration ( type , rank )
 if source . apply_control ( type , steps , rank ) :
  message . emit ( "%s生效" % str ( values [ 0 ] ) )
  print ( "DSXY_PLAYER_SKILL_EFFECT " + JSON . stringify ( { "row" : row , "type" : type , "rank" : rank , "steps" : steps , "tick" : ticks } ) )
func _hit_misses ( hit : int , dodge : int , target : CombatFighter , route : String ) -> bool :
 var roll = EquipmentRules . roll_value ( 0 , 10000 , random )
 var missed = CombatRules . projectile_misses ( hit , dodge , roll )
 if target . hero_controlled and dodge != int ( target . stats . dodge ) :
  print ( "DSXY_SKILL_DODGE " + JSON . stringify ( { "tick" : ticks , "route" : route , "roll" : roll , "hit" : hit ,
   "base" : int ( target . stats . dodge ) , "effective" : dodge , "missed" : missed } ) )
 return missed
func _trace_skill_damage ( source : CombatFighter , target : CombatFighter , attacker : Dictionary ,
  defender : Dictionary , amount : int , route : String ) -> void :
 if ( not source . hero_controlled or int ( attacker . attack ) == int ( source . stats . attack ) ) and ( not target . hero_controlled or int ( defender . defense ) == int ( target . stats . defense ) ) : return
 print ( "DSXY_SKILL_DAMAGE " + JSON . stringify ( { "tick" : ticks , "route" : route , "source" : source . editor_id ,
  "target" : target . editor_id , "attack_base" : int ( source . stats . attack ) , "attack" : int ( attacker . attack ) ,
  "defense_base" : int ( target . stats . defense ) , "defense" : int ( defender . defense ) , "amount" : amount , "hp_after" : int ( target . stats . hp ) } ) )
func try_phantom_counter ( owner : CombatFighter , attacker : CombatFighter ) -> void :
 if owner . animation_id != CombatShadow . MONKEY_ANIMATION or soul_active ( ) or cleared or money_ticks == 0 : return
 var chance = owner . skill_bonus ( PlayerSkillEffects . PHANTOM , "chance" )
 if chance == 0 or owner . has_control ( PlayerSkillEffects . PHANTOM_LOCKOUT ) : return
 var targets : Array [ CombatFighter ] = [ ]
 for target : CombatFighter in _fighters_in_group ( 1 ) :
  var gap = ( owner . position - target . position ) . abs ( )
  if not target . is_combat_active ( ) or not target . visible or target . breakable_prop or target . frame_parameter ( 6 ) != 0 : continue
  if gap . x > PlayerSkillEffects . PHANTOM_RANGE . x or gap . y > PlayerSkillEffects . PHANTOM_RANGE . y : continue
  if absf ( owner . elevation - target . elevation ) > 120.0 or not target . body_rect ( ) . has_area ( ) : continue
  targets . append ( target )
 if targets . is_empty ( ) : return
 var roll = EquipmentRules . roll_value ( 0 , 100 , random )
 if roll >= chance : return
 owner . apply_control ( PlayerSkillEffects . PHANTOM_LOCKOUT , PlayerSkillEffects . PHANTOM_INTERVAL , 0 )
 _show_phantom_counter ( owner )
 var offense = owner . damage_stats ( ) . duplicate ( )
 offense . critical = -1
 var hits : Array [ Dictionary ] = [ ]
 for target in targets :
  var body = target . body_rect ( )
  var weakness = Vector2i ( owner . control_strength ( CombatControlRules . WEAK_ATTACK ) , target . control_strength ( CombatControlRules . WEAK_DEFENSE ) )
  var result = CombatRules . roll_damage ( offense , target . damage_stats ( ) , PlayerSkillEffects . PHANTOM_DAMAGE ,
   random , 0 , 0 , false , 0 , weakness )
  var before = int ( target . stats . hp )
  var amount = target . receive_damage ( target . apply_ice_shield_reduction ( int ( result . amount ) , random ) , { } , false , owner )
  _record_level_hit ( owner , target , amount )
  hit_count += 1
  melee_feedback_requested . emit ( Vector2 ( body . get_center ( ) . x , body . position . y - 30.0 ) , target . position . y , amount , false , false )
  hits . append ( { "target" : target . editor_id , "amount" : amount , "hp_delta" : before - int ( target . stats . hp ) } )
 print ( "DSXY_PHANTOM_COUNTER " + JSON . stringify ( { "tick" : ticks , "attacker" : attacker . editor_id , "roll" : roll , "chance" : chance , "hits" : hits } ) )
func _show_phantom_counter ( owner : CombatFighter ) -> void :
 for facing in [ -1 , 1 ] :
  var art = LegacyActor . new ( )
  art . configure ( content , CombatShadow . MONKEY_ANIMATION , false , -1 )
  art . apply_suits ( owner . suits )
  art . position = owner . position + Vector2 ( 55 * facing , -1 )
  art . elevation = owner . elevation + 1.0
  art . scale . x = facing
  art . modulate = Color ( 0.1 , 0.07 , 0.21 , 0.72 )
  actors . add_child ( art )
  art . play ( 37 , false )
  _phantom_art . append ( art )
 combat_sound_requested . emit ( MELEE_IMPACT_SOUND )
func _step_phantom_art ( step : float ) -> void :
 for art in _phantom_art : art . advance ( step * 2.0 )
 if _phantom_art [ 0 ] . playing : return
 for art in _phantom_art : art . free ( )
 _phantom_art . clear ( )
func _add_shadow ( settings : Vector3i ) -> CombatShadow :
 var shadow = CombatShadow . new ( )
 shadow . configure_shadow ( hero , settings )
 actors . add_child ( shadow )
 shadows . append ( shadow )
 return shadow
func _step_shadows ( count : int ) -> void :
 var index = 0
 while index < count :
  var shadow = shadows [ index ]
  if shadow . remaining <= 0 or hero . dead or hero . animation_id != CombatShadow . MONKEY_ANIMATION or soul_entering ( ) :
   shadows . remove_at ( index )
   shadow . free ( )
   count -= 1
   continue
  var event = shadow . replay ( hero , _shadow_attack_pose )
  if not event . is_empty ( ) : _strike_with_shadow ( shadow , event )
  index += 1
func _strike_with_shadow ( shadow : CombatShadow , event : Dictionary ) -> void :
 var point = Vector2 ( shadow . pose . ground [ 0 ] , shadow . pose . ground [ 1 ] )
 var box_index = int ( shadow . record . frame_box_indices [ shadow . frame_id ] [ 1 ] )
 var attack = CombatRules . world_box ( shadow . record . attack_boxes [ box_index ] ,
  point + Vector2 ( 0 , shadow . pose . height ) , shadow . scale . x )
 if not attack . has_area ( ) : return
 var percent = ProjectileRules . parameter ( event , 8 , 100 )
 for target in fighters :
  if not target . is_combat_active ( ) or not CombatRules . has_id ( shadow . pose . groups , target . group_id ) : continue
  var body = target . body_rect ( )
  if not body . has_area ( ) or not attack . intersects ( body , true ) : continue
  if not ProjectileRules . plane_matches ( event , point . y , target . position . y , 35 ) : continue
  var mark = Vector2 ( body . get_center ( ) . x , body . position . y - 30.0 )
  var ground_y = target . position . y
  var accuracy = int ( shadow . attack_stats . hit )
  var dodge = target . effective_dodge ( )
  var can_miss = not ( target . group_id == 1 and target . airborne )
  if can_miss and accuracy - dodge <= 10000 and CombatRules . projectile_misses ( accuracy , dodge , EquipmentRules . roll_value ( 0 , 10000 , random ) ) :
   melee_feedback_requested . emit ( mark , ground_y , 0 , false , false )
   continue
  if target . frame_parameter ( 6 ) != 0 : continue
  var reacts = not target . has_super_armor ( )
  if int ( event . flags [ 3 ] ) != 1 :
   if reacts : target . receive_melee_frame ( 0 , event , hero , true , point . x )
   continue
  var weakness = Vector2i ( 0 , target . control_strength ( CombatControlRules . WEAK_DEFENSE ) )
  var result = CombatRules . roll_damage ( shadow . attack_stats , target . damage_stats ( ) , percent , random , 0 , 0 , false , 0 , weakness , 0 , shadow . damage_percent )
  var before = int ( target . stats . hp )
  var damage = target . apply_ice_shield_reduction ( int ( result . amount ) , random )
  var amount = target . receive_melee_frame ( damage , event , hero , reacts , point . x )
  _record_level_hit ( hero , target , amount )
  hit_count += 1
  melee_feedback_requested . emit ( mark , ground_y , amount , bool ( result . critical ) , bool ( result . critical ) )
  print ( "DSXY_SHADOW_HIT " + JSON . stringify ( { "tick" : ticks , "action" : shadow . action , "frame" : shadow . frame_id ,
   "target" : target . editor_id , "amount" : amount , "hp_delta" : before - int ( target . stats . hp ) } ) )
func _spawn_projectile ( source : CombatFighter , id : int , event : Dictionary ) -> void :
 var values : Array = content . row ( 7 , id ) . values
 var body_height = source . body_rect ( ) . get_center ( ) . y - source . position . y
 var anchor = ProjectileRules . anchor ( event , source . position , source . scale . x , body_height )
 var point = hero . position if int ( values [ 18 ] ) == 1 else Vector2 ( anchor . x , anchor . y )
 var available : Variant = map_view . projectile_spawn_position ( source . position , point , int ( values [ 23 ] ) == 1 )
 if available == null : return
 var delay = ProjectileRules . parameter ( event , 13 ) * 2
 var sequence = 1
 for active in projectiles : sequence = maxi ( sequence , active . serial + 1 )
 var projectile = CombatProjectile . new ( )
 var heading_seed = int ( random . randi ( ) >> 1 ) if int ( values [ 4 ] ) == ProjectileRules . HOMING else 0
 projectile . configure ( content , id , sequence , source , Vector3 ( available . x , available . y , anchor . z ) , delay if delay > 0 else -1 , heading_seed )
 actors . add_child ( projectile )
 projectiles . append ( projectile )
 var skill = soul . active_skill if source . hero_controlled and soul_active ( ) else source . active_skill
 print ( "DSXY_PROJECTILE_SPAWN " + JSON . stringify ( { "id" : id , "tick" : ticks , "skill" : skill ,
  "x" : available . x , "y" : available . y , "height" : anchor . z , "facing" : source . scale . x ,
  "serial" : projectile . serial , "delay" : delay , "source" : source . editor_id , "target_group" : projectile . target_group } ) )
func _step_projectiles ( count : int , animation_step : float ) -> void :
 var index = 0
 while index < count :
  var projectile = projectiles [ index ]
  if projectile . step ( self , animation_step ) :
   index += 1
  else :
   print ( "DSXY_PROJECTILE_END " + JSON . stringify ( { "id" : projectile . id , "tick" : ticks , "serial" : projectile . serial ,
    "source" : projectile . owner_fighter . editor_id } ) )
   projectiles . remove_at ( index )
   projectile . free ( )
   count -= 1
func projectile_hit_frame ( projectile : CombatProjectile , attack_rect : Rect2 , event : Dictionary , frame : int ) -> bool :
 var source : CombatFighter = projectile . owner_fighter
 var soul_in_battle : bool = soul_active ( )
 var hero_transforming : bool = soul_entering ( )
 var transformed : bool = source . hero_controlled and not source . dead and soul_in_battle
 var skill : int = source . active_skill if not source . dead and not transformed else -1
 var skill_percent : int = 0
 var skill_flat : int = 0
 if skill >= 0 :
  var values : Array = content . row ( 6 , skill ) . values
  skill_percent = int ( values [ 33 ] )
  skill_flat = int ( values [ 34 ] )
 var soul_bonus : int = int ( soul . effects . damage ) if transformed else 0
 var attacker : Dictionary = projectile . attack_stats . duplicate ( )
 attacker . damage_effects = source . stats . get ( "damage_effects" , { } )
 var percent : int = ProjectileRules . parameter ( event , 8 )
 var status : Array = _frame_status ( event )
 var critical_bonus : int = source . control_strength ( CombatControlRules . CRITICAL_DAMAGE )
 var pull_speed : int = ProjectileRules . parameter ( event , 0 )
 var pull_box : Rect2 = _frame_zone ( event , 0 , projectile . position , projectile . art_facing ( ) ) if pull_speed != 0 else Rect2 ( )
 var can_pull : bool = pull_box . has_area ( )
 var can_hit : bool = attack_rect . has_area ( )
 var pull_anchor : Vector2 = _frame_zone ( event , 1 , projectile . position , projectile . art_facing ( ) ) . position if can_pull else projectile . position
 if can_pull and projectile . id == ProjectileRules . TAISHANG_FURNACE_ID :
  pull_anchor . y -= 16.0
 var pull_x : int = ProjectileRules . parameter ( event , 1 )
 var overlap : bool = false
 var played_impact : bool = not source . hero_controlled or int ( event . flags [ 6 ] ) != 254
 var log_hits : bool = not batched_control_art or fighters . size ( ) <= 40
 var crowd_hits : int = 0
 var plane_y : float = projectile . position . y
 var plane_top : float = NAN
 var plane_bottom : float = 0.0
 var default_plane_range : int = int ( projectile . _values [ 17 ] )
 var plane_distance : int = ProjectileRules . parameter ( event , 3 , default_plane_range if default_plane_range != 0 else 50 )
 for zone in event . rectangles :
  if int ( zone [ 0 ] ) == 3 :
   plane_top = plane_y + float ( zone [ 2 ] )
   plane_bottom = plane_top + float ( zone [ 4 ] )
   break
 for target : CombatFighter in _fighters_in_group ( projectile . target_group ) :
  if target == source or not target . is_combat_active ( ) or target . group_id != projectile . target_group or ( hero_transforming and target . hero_controlled ) : continue
  var target_y : float = target . position . y
  var same_plane : bool = can_hit and ( ( target_y >= plane_top and target_y <= plane_bottom ) if not is_nan ( plane_top ) else ( plane_distance == 0 or absi ( int ( plane_y - target_y ) ) <= plane_distance ) )
  if not same_plane and not can_pull : continue
  var body : Rect2 = target . body_rect ( )
  if not body . has_area ( ) : continue
  if can_pull and pull_box . intersects ( body , true ) and not target . has_super_armor ( ) :
   _pull_toward ( target , pull_anchor , pull_speed )
  if not same_plane or not attack_rect . intersects ( body , true ) : continue
  overlap = true
  if pull_x != 0 and not target . has_super_armor ( ) : target . pending_impact . x += pull_x if target . position . x > projectile . position . x else - pull_x
  var mark : Vector2 = Vector2 ( body . get_center ( ) . x , body . position . y - 30.0 )
  var ground_y : float = target . position . y
  var soul_hit : bool = transformed or ( target . hero_controlled and soul_in_battle )
  if not ( target . airborne and ( not soul_hit or target . group_id == 1 ) ) and _hit_misses ( int ( attacker . hit ) , target . effective_dodge ( ) , target , "projectile" ) :
   projectile_feedback_requested . emit ( mark , ground_y , 0 , false , false )
   continue
  if soul_hit :
   projectile . set_frame_extension ( int ( event . flags [ 1 ] ) )
   target . set_frame_extension ( int ( event . flags [ 1 ] ) )
  if target . frame_parameter ( 6 ) != 0 : continue
  if int ( event . flags [ 3 ] ) != 1 :
   target . receive_projectile_damage ( 0 , event , projectile . position . x , source )
   if not status . is_empty ( ) : _apply_frame_status ( status , target , source )
   continue
  var weakness : Vector2i = Vector2i ( source . control_strength ( CombatControlRules . WEAK_ATTACK ) , target . control_strength ( CombatControlRules . WEAK_DEFENSE ) )
  var defender : Dictionary = target . damage_stats ( )
  var result : Dictionary = CombatRules . roll_damage ( attacker , defender , percent , random , skill_percent , skill_flat , true , soul_bonus , weakness , critical_bonus )
  var amount : int = target . apply_ice_shield_reduction ( int ( result . amount ) , random )
  _apply_damage_exchange ( source , target , amount , true )
  _record_level_hit ( source , target , amount )
  var was_airborne : bool = target . airborne
  var fatal_fx : bool = source . hero_controlled and bool ( result . critical ) and amount >= int ( target . stats . hp ) and target . critical_death_eligible ( )
  var pose : Vector2i = Vector2i ( target . action , target . cursor ) if fatal_fx else Vector2i . ZERO
  var height : float = target . elevation
  amount = target . receive_projectile_damage ( amount , event , projectile . position . x , source )
  _trace_skill_damage ( source , target , attacker , defender , amount , "projectile" )
  if amount > 0 and not played_impact :
   played_impact = true
   combat_sound_requested . emit ( MELEE_IMPACT_SOUND )
  if amount > 0 : _apply_hit_effects ( source , target , source . position . x , source . scale . x , was_airborne )
  if not status . is_empty ( ) : _apply_frame_status ( status , target , source )
  if fatal_fx and target . dead : _critical_death ( target , pose , height , projectile . position . x , event )
  hit_count += 1
  projectile_feedback_requested . emit ( mark , ground_y , amount , bool ( result . critical ) , source . hero_controlled and bool ( result . critical ) )
  if log_hits or target . boss_actor :
   print ( "DSXY_PROJECTILE_HIT " + JSON . stringify ( { "id" : projectile . id , "tick" : ticks , "frame" : frame , "target" : target . editor_id ,
    "amount" : amount , "hp" : target . stats . hp , "frame_percent" : percent , "active_skill" : soul . active_skill if transformed else skill , "airborne" : target . airborne ,
    "serial" : projectile . serial , "critical" : result . critical , "source" : source . editor_id } ) )
  else : crowd_hits += 1
 if crowd_hits > 0 and source . hero_controlled :
  print ( "DSXY_PROJECTILE_CROWD_HIT id=%d frame=%d tick=%d hits=%d" % [ projectile . id , frame , ticks , crowd_hits ] )
 return overlap
func _critical_death ( fighter : CombatFighter , pose : Vector2i , height : float , source_x : float , event : Dictionary ) -> void :
 var x = absi ( ProjectileRules . signed_flag ( int ( event . flags [ 4 ] ) ) )
 var y = absi ( ProjectileRules . signed_flag ( int ( event . flags [ 5 ] ) ) )
 var direction = -1.0 if fighter . position . x < source_x else 1.0
 critical_death_requested . emit ( fighter , pose , height , Vector2 ( maxi ( 5 , x ) * direction , maxi ( 8 , y ) ) )
func _apply_damage_exchange ( source : CombatFighter , target : CombatFighter , amount : int , projectile : bool = false ) -> void :
 var reflected = CombatRules . proc_value ( target . stats . get ( "damage_effects" , { } ) , 14 , random ) * amount / 100
 if reflected > 0 : apply_control_pulse ( source , 14 , reflected , target . editor_id )
 var steal = CombatRules . proc_value ( source . stats . get ( "damage_effects" , { } ) , 16 , random )
 if projectile and steal != 0 : steal = int ( Vector2 ( steal * amount , 0 ) . x / 100.0 )
 if steal > 0 : _restore_hp ( source , steal , true )
func _apply_hit_effects ( source : CombatFighter , target : CombatFighter , from_x : float , facing : float , was_airborne : bool ) -> void :
 if target . dead : return
 var modifiers : Dictionary = source . stats . get ( "damage_effects" , { } )
 if not modifiers . is_empty ( ) :
  var extra = CombatRules . proc_value ( modifiers , 10 , random )
  if was_airborne : extra += CombatRules . proc_value ( modifiers , 11 , random )
  if signf ( target . scale . x ) == signf ( facing ) and ( target . position . x - from_x ) * facing > 0 :
   extra += CombatRules . proc_value ( modifiers , 12 , random )
  if extra > 0 : apply_control_pulse ( target , 10 , extra , source . editor_id )
 var controls : Array = source . stats . get ( "control_attacks" , [ ] )
 if not controls . is_empty ( ) : _apply_hit_controls ( controls , target , source )
func _apply_hit_controls ( effects : Array , target : CombatFighter , source : CombatFighter ) -> void :
 if target . dead : return
 var resistance : Dictionary = target . stats . get ( "control_resists" , { } )
 var intervals : Dictionary = source . stats . get ( "control_intervals" , { } )
 for effect : Vector4i in effects :
  var steps = CombatControlRules . duration ( effect , resistance . get ( effect . x , Vector2i . ZERO ) , EquipmentRules . roll_value ( 0 , 100 , random ) )
  if steps > 0 and target . apply_control ( effect . x , steps , effect . z , false , batched_control_art and fighters . size ( ) > 40 ,
    int ( intervals . get ( effect . x , 0 ) ) , source . editor_id ) :
   if source . hero_controlled :
    control_proc_counts [ effect . x ] = int ( control_proc_counts . get ( effect . x , 0 ) ) + 1
    if target . loot_type == 2 : boss_control_proc_count += 1
func apply_control_pulse ( target : CombatFighter , type : int , amount : int , source_id : int ) -> void :
 if type == CombatControlRules . POISON or type == CombatControlRules . BURN :
  amount = CombatControlRules . periodic_damage ( type , int ( target . stats . max_hp ) )
 if amount <= 0 : return
 match type :
  CombatControlRules . HEAL : _restore_hp ( target , amount , false )
  CombatControlRules . RESTORE_RESOURCE :
   target . stats . resource = mini ( int ( target . stats . max_resource ) , int ( target . stats . resource ) + amount )
  _ :
   var attacker : CombatFighter
   if source_id == -1 :
    attacker = hero
   elif source_id >= 0 :
    for fighter in fighters :
     if fighter . editor_id == source_id :
      attacker = fighter
      break
   var body = target . body_rect ( )
   var dealt = target . receive_damage ( amount , { } , false , attacker )
   if dealt > 0 :
    projectile_feedback_requested . emit ( Vector2 ( body . get_center ( ) . x , body . position . y - 30 ) , target . position . y , dealt , false , false )
func apply_ice_shield_frame ( event : Dictionary , owner : CombatFighter , art : LegacyActor ) -> void :
 if owner . dead or money_ticks == 0 or remaining == 0 or not ProjectileRules . is_key_frame ( event ) : return
 var values = _frame_status ( event )
 if values . is_empty ( ) or int ( values [ 4 ] ) != CombatControlRules . FREEZE : return
 var box : Array = art . record . attack_boxes [ int ( art . record . frame_box_indices [ art . frame_id ] [ 1 ] ) ]
 var attack = owner . box_rect ( box )
 attack . position . y += art . position . y - owner . elevation
 if not attack . has_area ( ) : return
 for target : CombatFighter in _fighters_in_group ( 1 ) :
  if target . group_id != 1 or not target . is_combat_active ( ) or not target . visible or not attack . intersects ( target . body_rect ( ) , true ) : continue
  if not ProjectileRules . plane_matches ( event , owner . position . y , target . position . y , 35 ) : continue
  _apply_frame_status ( values , target , owner )
func _restore_hp ( fighter : CombatFighter , amount : int , instant_art : bool ) -> void :
 var actual = fighter . heal ( amount )
 if actual > 0 : show_heal_feedback ( fighter , actual , instant_art )
func show_heal_feedback ( fighter : CombatFighter , amount : int , instant_art : bool ) -> void :
 var body = fighter . body_rect ( )
 var feedback = LegacyDamageFeedback . new ( )
 feedback . configure ( Vector2 ( body . get_center ( ) . x , body . position . y - 30 ) , fighter . position . y , amount , false , Color8 ( 0 , 255 , 0 ) , "+" )
 actors . add_child ( feedback )
 if not instant_art : return
 var art = fighter . heal_art
 if not is_instance_valid ( art ) :
  art = LegacyActor . new ( )
  art . configure ( content , CombatControlRules . EFFECT_ANIMATION , false , -1 )
  fighter . add_child ( art )
  art . action_finished . connect ( art . hide )
  fighter . heal_art = art
 art . position = Vector2 ( 0 , body . get_center ( ) . y - fighter . position . y )
 art . show ( )
 art . play ( 14 , false , true )
 combat_sound_requested . emit ( CombatControlRules . HEAL_SOUND )
func queue_control_art ( target : CombatFighter , type : int ) -> void :
 var pending : Dictionary = pending_control_art . get ( target , { } )
 pending [ type ] = true
 pending_control_art [ target ] = pending
func flush_control_art ( deadline_usec : int = 0 ) -> void :
 var remaining_budget = CONTROL_ART_PER_FRAME
 for fighter : CombatFighter in pending_control_art . keys ( ) :
  if not is_instance_valid ( fighter ) :
   pending_control_art . erase ( fighter )
   continue
  var pending : Dictionary = pending_control_art [ fighter ]
  for type in pending . keys ( ) :
   fighter . show_control_art ( int ( type ) )
   pending . erase ( type )
   remaining_budget -= 1
   if remaining_budget == 0 or ( deadline_usec > 0 and Time . get_ticks_usec ( ) >= deadline_usec ) : break
  if pending . is_empty ( ) : pending_control_art . erase ( fighter )
  if remaining_budget == 0 or ( deadline_usec > 0 and Time . get_ticks_usec ( ) >= deadline_usec ) : break
func encounter_timing ( ) -> Dictionary :
 return { "fighters" : fighters . size ( ) , "spawned" : _spawned , "planned" : _spawn_total , "spawn_elapsed" : _spawn_elapsed ,
  "remaining" : remaining , "bosses_remaining" : _bosses_remaining , "control_procs" : control_proc_counts ,
  "boss_control_procs" : boss_control_proc_count }
func request_frame_shake ( event : Dictionary ) -> void :
 var duration = ProjectileRules . parameter ( event , 11 , -1 )
 if duration < 0 or not ProjectileRules . is_key_frame ( event ) : return
 _shake = Vector3i ( ProjectileRules . parameter ( event , 9 ) , ProjectileRules . parameter ( event , 10 ) , duration )
 print ( "DSXY_CAMERA_SHAKE " + JSON . stringify ( { "tick" : ticks , "x" : _shake . x , "y" : _shake . y , "steps" : duration } ) )
func _step_camera_shake ( ) -> void :
 camera_shake_offset = _pending_shake_offset
 if _shake . z <= 0 :
  _pending_shake_offset = Vector2i . ZERO
  return
 _pending_shake_offset = Vector2i ( BattleVisualRules . shake_axis ( _shake . x , int ( random . randi ( ) >> 1 ) ) ,
  BattleVisualRules . shake_axis ( _shake . y , int ( random . randi ( ) >> 1 ) ) )
 _shake . z -= 1
func break_scene_prop ( fighter : CombatFighter ) -> void :
 if not fighter . visible : return
 var fragments = LegacyPropFragments . new ( )
 fragments . configure ( fighter )
 actors . add_child ( fragments )
 fighter . hide ( )
 combat_sound_requested . emit ( LegacyPropFragments . SOUND )
func fighter_died ( fighter : CombatFighter , attacker : CombatFighter , height : float , was_airborne : bool ) -> void :
 if fighter . hero_controlled :
  hero_defeated . emit ( )
  return
 if fighter . get_meta ( "counts_for_clear" , false ) :
  remaining -= 1
 if _settlement_enabled and fighter . loot_type == 2 :
  _bosses_remaining -= 1
 if _settlement_enabled and fighter . boss_actor and _bosses_registered > 0 and _bosses_remaining == 0 and _spawned == _spawn_total :
  _finish_boss_victory ( )
 for item in fighter . carried_loot :
  _spawn_ground_drop ( item , fighter , fighter , height , was_airborne )
 fighter . carried_loot . clear ( )
 if attacker == null :
  return
 if attacker . group_id == 2 and fighter . group_id == 1 and not fighter . breakable_prop and not profile . has ( "trial_skill_ids" ) :
  var day = SigninRules . local_day ( )
  if int ( daily_kills . get ( "day" , 0 ) ) != day : daily_kills = { "day" : day , "bosses" : 0 , "enemies" : 0 }
  daily_kills . enemies = mini ( 500 , int ( daily_kills . enemies ) + 1 )
  if fighter . boss_actor : daily_kills . bosses = mini ( 20 , int ( daily_kills . bosses ) + 1 )
 var enemy : Array = content . row ( 4 , fighter . data_id ) . values
 var effects : Dictionary = attacker . stats . get ( "damage_effects" , { } )
 if BossRushRules . active ( profile ) : enemy = BossRushRules . loot_enemy ( content , profile . active_stage , enemy )
 var is_boss_target : bool = StageRules . is_boss_xp_target ( fighter , enemy )
 if attacker . hero_controlled :
  if not is_boss_target :
   experience_earned . emit ( GroundLootRules . kill_experience ( enemy , int ( attacker . stats . level ) , CombatRules . proc_value ( effects , 17 , random ) ) )
  var healing = CombatRules . proc_value ( effects , 18 , random )
  if healing > 0 : _restore_hp ( attacker , healing , true )
 var coins = GroundLootRules . coin_drop ( enemy , fighter . loot_type == 2 , random , CombatRules . proc_value ( effects , 19 , random ) )
 if coins . y > 0 :
  combat_sound_requested . emit ( 5003 )
  for i in coins . x :
   _spawn_ground_drop ( { "kind" : GroundLootRules . COINS , "amount" : coins . y } , fighter , attacker , height , was_airborne )
 if fighter . loot_type == 2 and not BossRushRules . active ( profile ) :
  var force_id = int ( death_drop_pool . call ( profile , fighter . editor_id ) ) if death_drop_pool . is_valid ( ) else int ( profile . get ( "system_vars" , { } ) . get ( "80" , -1 ) )
  if force_id >= 0 : _drop_goods ( force_id , fighter , attacker , height , was_airborne , true , int ( enemy [ 2 ] ) )
 var drop_chance = int ( enemy [ 18 ] ) + CombatRules . proc_value ( effects , 20 , random )
 if BossRushRules . active ( profile ) or ( GroundLootRules . roll ( random , 101 ) < drop_chance and int ( enemy [ 19 ] [ 1 ] ) >= 0 ) :
  _drop_goods ( int ( enemy [ 19 ] [ 1 ] ) , fighter , attacker , height , was_airborne , false , int ( enemy [ 2 ] ) )
func _finish_boss_victory ( ) -> void :
 if _has_live_boss ( ) : return
 victory_ticks = SettlementRules . VICTORY_TICKS
 if god_fight_ticks > 0 : god_fight_ticks = 0
 _defeat_regulars_after_boss ( )
func _defeat_regulars_after_boss ( ) -> void :
 for enemy in fighters :
  if not enemy . hero_controlled and not enemy . boss_actor and not enemy . dead and enemy . loot_type in [ 0 , 1 ] and enemy . get_meta ( "counts_for_clear" , false ) :
   enemy . receive_damage ( int ( enemy . stats . hp ) , { } , false )
func _record_level_hit ( source : CombatFighter , target : CombatFighter , amount : int ) -> void :
 if not _settlement_enabled or amount <= 0 :
  return
 if target . hero_controlled :
  hits_received += 1
 elif source . hero_controlled :
  _combo += 1
  max_combo = maxi ( max_combo , _combo )
  _combo_left = SettlementRules . COMBO_WINDOW
func restore_level_stats ( values : Array ) -> void :
 _combo = int ( values [ 0 ] ) if values . size ( ) == 4 else 0
 _combo_left = int ( values [ 1 ] ) if values . size ( ) == 4 else 0
 max_combo = int ( values [ 2 ] ) if values . size ( ) == 4 else 0
 hits_received = int ( values [ 3 ] ) if values . size ( ) == 4 else 0
func _drop_goods ( row_id : int , fighter : CombatFighter , attacker : CombatFighter ,
  height : float , was_airborne : bool , forced : bool , level : int = 0 ) -> void :
 if row_id >= content . tables [ 17 ] . rows . size ( ) :
  return
 var row = content . row ( 17 , row_id )
 if BossRushRules . active ( profile ) :
  var round_bosses : Array = profile . active_stage . rounds [ int ( profile . active_stage . round ) ]
  var boss = int ( round_bosses [ clampi ( fighter . editor_id - 100 , 0 , round_bosses . size ( ) - 1 ) ] )
  ## Boss 连战 Boss 等级 = 角色/出战等级 stage.attributes.level；掉落按该等级下一档计算。
  row = BossRushRules . loot_pool ( content , profile . active_stage , row_id , -1 , boss )
 var count = GroundLootRules . draw_count ( row , random )
 var boss_rush = BossRushRules . active ( profile )
 var owned = BossRushRules . owned_item_ids ( profile ) if boss_rush else { }
 for i in count :
  var item = BossRushRules . select_good ( content , profile . active_stage , row , int ( profile . hero ) , i > 0 , random , owned ) if boss_rush else GroundLootRules . select_good ( content , row , int ( profile . hero ) , i > 0 and not forced , random , forced , level )
  if not item . is_empty ( ) :
   if boss_rush and int ( item . table ) == 2 : owned [ int ( item . item ) ] = true
   _spawn_ground_drop ( item , fighter , attacker , height , was_airborne , row_id )
func try_drop_blood ( fighter : CombatFighter , attacker : CombatFighter ) -> void :
 var enemy : Array = content . row ( 4 , fighter . data_id ) . values
 var interval = int ( enemy [ 31 ] )
 var percentage = int ( 100.0 * int ( fighter . stats . hp ) / int ( fighter . stats . max_hp ) )
 if interval <= 0 or fighter . blood_threshold - percentage < interval :
  return
 fighter . blood_threshold -= ( ( fighter . blood_threshold - percentage ) / interval ) * interval
 var remaining_drops = fighter . blood_remaining
 fighter . blood_remaining = 0
 for i in remaining_drops :
  if GroundLootRules . roll ( random , 101 ) < int ( enemy [ 29 ] ) :
   var item_id = int ( enemy [ 30 ] [ 1 ] )
   var amount = int ( content . row ( 1 , item_id ) . values [ 32 ] )
   _spawn_ground_drop ( { "kind" : GroundLootRules . HEAL , "item" : item_id , "amount" : amount } ,
    fighter , attacker , fighter . elevation , fighter . airborne )
func try_drop_souls ( fighter : CombatFighter ) -> void :
 var enemy : Array = content . row ( 4 , fighter . data_id ) . values
 var interval = int ( enemy [ 33 ] )
 if interval <= 0 : return
 var percentage = PackedFloat32Array ( [ float ( fighter . stats . hp ) , float ( fighter . stats . max_hp ) ] )
 percentage [ 0 ] *= 100.0
 percentage [ 0 ] /= percentage [ 1 ]
 var crossed = ( fighter . soul_threshold - int ( percentage [ 0 ] ) ) / interval
 if crossed <= 0 : return
 var count = mini ( crossed , fighter . soul_remaining )
 fighter . soul_threshold -= crossed * interval
 fighter . soul_remaining -= count
 if is_instance_valid ( soul ) and not soul_active ( ) : soul . spawn_motes ( fighter , count )
func _spawn_ground_drop ( item : Dictionary , source : CombatFighter , attacker : CombatFighter ,
  height : float , was_airborne : bool , pool : int = -1 ) -> void :
 var drop = LegacyGroundDrop . new ( )
 var dense = batched_control_art and ( fighters . size ( ) > 40 or ( soul_active ( ) and soul . active_skill == 54 ) )
 if not dense : actors . add_child ( drop )
 drop . setup ( content , item , dense )
 var vertical : int
 var horizontal : int
 var coin = str ( item . kind ) == GroundLootRules . COINS
 if source . loot_type == 2 :
  vertical = - GroundLootRules . roll ( random , 6 if coin else 5 , 15 if coin else 14 )
  horizontal = GroundLootRules . roll ( random , 31 if coin else 21 ) - ( 15 if coin else 10 )
 else :
  vertical = - GroundLootRules . roll ( random , 3 if was_airborne else 5 , 14 if was_airborne else 10 )
  horizontal = GroundLootRules . roll ( random , 3 , 5 if was_airborne else 3 )
  if attacker . position . x > source . position . x : horizontal = - horizontal
 var depth = GroundLootRules . roll ( random , 3 ) - 1
 drop . launch ( constrain_position ( source . position ) , vertical , horizontal , depth , height )
 ground_drops . append ( drop )
 if dense : pending_drop_art . append ( drop )
 if str ( item . kind ) == GroundLootRules . GOOD : combat_sound_requested . emit ( 5004 )
 if dense and pool < 0 :
  if _drop_log_tick != ticks :
   _drop_log_tick = ticks
   _drop_logs_this_tick = 0
  if _drop_logs_this_tick >= 6 : return
  _drop_logs_this_tick += 1
 print ( "DSXY_GROUND_DROP " + JSON . stringify ( { "scene" : scene_id , "actor" : source . editor_id ,
  "enemy" : source . data_id , "pool" : pool , "item" : item , "position" : [ drop . position . x , drop . position . y ] } ) )
func flush_drop_art ( deadline_usec : int ) -> void :
 for _index in mini ( pending_drop_art . size ( ) , DROP_ART_PER_FRAME ) :
  var drop : Variant = pending_drop_art . pop_front ( )
  if is_instance_valid ( drop ) :
   actors . add_child ( drop )
   drop . prepare_art ( )
  if Time . get_ticks_usec ( ) >= deadline_usec : break
func _clear_pending_drop_art ( ) -> void :
 for drop in pending_drop_art :
  if is_instance_valid ( drop ) : drop . free ( )
 pending_drop_art . clear ( )
func _exit_tree ( ) -> void :
 _clear_pending_drop_art ( )
func nearest_ground_good ( point : Vector2 , radius : float ) -> LegacyGroundDrop :
 var best_distance = minf ( radius * radius , 999999.0 )
 var best : LegacyGroundDrop
 for drop in ground_drops :
  if str ( drop . drop . kind ) != GroundLootRules . GOOD :
   continue
  var distance = point . distance_squared_to ( drop . position )
  if distance < best_distance :
   best_distance = distance
   best = drop
 return best
func request_ground_pickup ( fighter : CombatFighter , radius : float ) -> void :
 var drop = nearest_ground_good ( fighter . position , radius )
 if drop == null :
  return
 if fighter . hero_controlled :
  _manual_ground_pick = drop
 else :
  fighter . carried_loot . append ( drop . drop )
  ground_drops . erase ( drop )
  drop . free ( )
func auto_pickup_enabled ( ) -> bool :
 return not hero . dead and not profile . get ( "active_stage" , { } ) . is_empty ( ) and bool ( profile . get ( "settings" , { } ) . get ( "auto_pickup" , false ) )
func _step_ground_drops ( ) -> void :
 var bounds = Rect2 ( Vector2 ( 32 , ground . x ) , Vector2 ( map_view . pixel_size . x - 64 , ground . y - ground . x ) )
 var candidates : Array [ LegacyGroundDrop ] = [ ]
 var manual_pick = _manual_ground_pick
 if is_instance_valid ( manual_pick ) and not hero . dead :
  candidates . append ( manual_pick )
 _manual_ground_pick = null
 var automatic = auto_pickup_enabled ( )
 var automatic_due = _auto_pickup_due >= 0 and ticks >= _auto_pickup_due
 if not automatic : _auto_pickup_due = -1
 var crowded = not automatic and batched_control_art and fighters . size ( ) > 40 and ground_drops . size ( ) > 8
 crowded = crowded and not hero . dead and ticks >= _next_auto_claim and claim_ground_drops . is_valid ( )
 var coin_due = _crowded_coin_due >= 0 and ticks >= _crowded_coin_due
 for drop in ground_drops :
  var previous = drop . position
  var picked_up = drop . step ( bounds , hero . position )
  if automatic :
   if not drop . floating and ticks >= _next_auto_claim and _auto_pickup_due < 0 :
    _auto_pickup_due = ticks + CROWDED_COIN_PICKUP_TICKS
   picked_up = not drop . floating and automatic_due
  var reachable = constrain_position ( drop . position , previous )
  if not is_equal_approx ( reachable . x , drop . position . x ) : drop . planar_speed . x = - drop . planar_speed . x / 3.0
  if not is_equal_approx ( reachable . y , drop . position . y ) : drop . planar_speed . y = - drop . planar_speed . y / 2.1
  drop . position = reachable
  if picked_up and not hero . dead and ticks >= _next_auto_claim and drop != manual_pick :
   if crowded and _crowded_coin_due < 0 and str ( drop . drop . kind ) == GroundLootRules . COINS :
    _crowded_coin_due = ticks + CROWDED_COIN_PICKUP_TICKS
    coin_due = false
   if crowded and not coin_due and str ( drop . drop . kind ) == GroundLootRules . COINS : continue
   candidates . append ( drop )
 if coin_due or not crowded : _crowded_coin_due = -1
 if automatic_due : _auto_pickup_due = -1
 if candidates . is_empty ( ) or not claim_ground_drops . is_valid ( ) :
  return
 pickup_ground_drops ( candidates )
func pickup_ground_drops ( candidates : Array ) -> void :
 if candidates . is_empty ( ) or not claim_ground_drops . is_valid ( ) : return
 var claimed : Array = claim_ground_drops . call ( candidates )
 for drop in claimed :
  ground_drops . erase ( drop )
  drop . free ( )
 if claimed . size ( ) != candidates . size ( ) :
  _next_auto_claim = ticks + TICK_RATE
  for drop in candidates :
   if is_instance_valid ( drop ) and str ( drop . drop . kind ) == GroundLootRules . GOOD :
    drop . rebound ( -8 )
func press_key ( key : int ) -> void :
 if not hero . dead :
  hero . keys . set_state ( key , 1 )
  if key == 0 : hero . buffer_attack_press ( )
  _trace_input ( "down" , key )
func release_key ( key : int ) -> void :
 if not hero . dead :
  hero . keys . set_state ( key , 2 )
  _trace_input ( "up" , key )
func cancel_key ( key : int ) -> void :
 if not is_instance_valid ( hero ) : return
 hero . keys . cancel ( key )
 if key == 0 : hero . clear_attack_buffer ( )
 _trace_input ( "cancel" , key )
func reset_keys ( ) -> void :
 if is_instance_valid ( hero ) :
  hero . keys . clear ( )
  hero . clear_attack_buffer ( )
func soul_active ( ) -> bool :
 return is_instance_valid ( soul ) and soul . phase == CombatSoul . Phase . ACTIVE
func soul_entering ( ) -> bool :
 return is_instance_valid ( soul ) and soul . phase == CombatSoul . Phase . ENTERING
func repel_transform_enemies ( ) -> void :
 for enemy : CombatFighter in _fighters_in_group ( 1 ) :
  if enemy . group_id != 1 or not enemy . is_combat_active ( ) or not enemy . visible or enemy . breakable_prop : continue
  var offset = enemy . position - hero . position
  if absf ( offset . x ) > 210.0 or absf ( offset . y ) > 35.0 : continue
  var direction = signf ( offset . x ) if offset . x != 0.0 else hero . scale . x
  enemy . pending_impact . x += direction * 120.0
func _trace_input ( edge : String , key : int ) -> void :
 print ( "DSXY_COMBAT_INPUT " + JSON . stringify ( { "edge" : edge , "key" : key , "tick" : ticks ,
  "ai" : hero . brain . current , "elapsed" : hero . brain . elapsed , "action" : hero . action ,
  "active" : hero . active_skill , "hp" : hero . stats . hp , "resource" : hero . stats . resource } ) )
func trace_input_tick ( edges : Array , previous_group : String ) -> void :
 print ( "DSXY_COMBAT_INPUT_TICK " + JSON . stringify ( { "edges" : edges , "tick" : ticks ,
  "before" : previous_group , "after" : hero . brain . current , "elapsed" : hero . brain . elapsed ,
  "action" : hero . action , "active" : hero . active_skill , "hp" : hero . stats . hp , "resource" : hero . stats . resource } ) )
func start_skill_cooldown ( fighter : CombatFighter , row : int , duration : int ) -> void :
 var index = int ( content . row ( 6 , row ) . values [ 4 ] )
 fighter . skill_cooldowns [ index ] = { "row" : row , "ready_at" : ticks + duration + 1 }
func skill_cooldown_updates ( fighter : CombatFighter , index : int ) -> int :
 var timer : Variant = fighter . skill_cooldowns . get ( index )
 return maxi ( 0 , int ( timer . ready_at ) - ticks ) if timer != null else 0
func skill_cooldown ( fighter : CombatFighter , row : int ) -> float :
 var index = int ( content . row ( 6 , row ) . values [ 4 ] )
 return maxi ( 0 , skill_cooldown_updates ( fighter , index ) - 1 ) * TICK_SECONDS
func linked_skill_row ( key : int , base_row : int ) -> int :
 var link : Variant = _skill_links . get ( key )
 return int ( link . row ) if link != null else base_row
func skill_link_percent ( key : int ) -> int :
 var link : Variant = _skill_links . get ( key )
 if link == null : return -1
 return int ( float ( int ( link . expires ) - ticks ) * 100.0 / int ( link . window ) ) if int ( link . window ) > 0 else 0
func _bind_skill_link ( key : int , parent : int , child : int , row : int , window : int , remaining_updates : int ) -> void :
 _skill_links [ key ] = { "parent" : parent , "child" : child , "row" : row , "window" : window ,
  "expires" : ticks + remaining_updates if window > 0 else 0 }
 skill_link_revision += 1
func _remove_skill_link ( key : int , reason : String ) -> void :
 var link : Dictionary = _skill_links [ key ]
 _skill_links . erase ( key )
 skill_link_revision += 1
 print ( "DSXY_SKILL_LINK " + JSON . stringify ( { "key" : key , "parent" : link . parent , "child" : link . child ,
  "reason" : reason , "tick" : ticks , "window" : link . window } ) )
func _reset_skill_links ( ) -> void :
 if _skill_links . is_empty ( ) : return
 _skill_links . clear ( )
 skill_link_revision += 1
func _skill_link_record ( key : int , link : Dictionary ) -> Dictionary :
 return { "key" : key , "parent" : link . parent , "child" : link . child ,
  "remaining" : maxi ( 0 , int ( link . expires ) - ticks ) }
func _refresh_skill_links ( ) -> void :
 for key in _skill_links . keys ( ) :
  var link : Dictionary = _skill_links [ key ]
  var resolved = SkillRules . saved_link ( content , profile , _skill_link_record ( key , link ) )
  if resolved . is_empty ( ) : _remove_skill_link ( key , "reconfigured" )
  elif int ( resolved . row ) != int ( link . row ) :
   link . row = int ( resolved . row )
   skill_link_revision += 1
func use_skill ( fighter : CombatFighter , index : int ) -> void :
 if not fighter . hero_controlled or fighter . dead :
  return
 if soul_active ( ) :
  soul . cast ( index )
  return
 var skill_id = linked_skill_row ( index , SkillRules . assigned_row ( content , profile , index ) )
 if skill_id < 0 :
  print ( "DSXY_SKILL_REJECTED " + JSON . stringify ( { "key" : index , "row" : skill_id , "reason" : "empty" , "tick" : ticks } ) )
  return
 var v : Array = content . row ( 6 , skill_id ) . values
 var target_index = int ( v [ 4 ] )
 var cooldown_updates = skill_cooldown_updates ( fighter , target_index )
 if cooldown_updates > 0 :
  print ( "DSXY_SKILL_REJECTED " + JSON . stringify ( { "key" : index , "row" : skill_id , "reason" : "cooldown" , "remaining" : ( cooldown_updates - 1 ) * TICK_SECONDS , "tick" : ticks } ) )
  return
 var resource_cost = SkillRules . resource_cost ( content , skill_id )
 if int ( fighter . stats . resource ) < resource_cost :
  print ( "DSXY_SKILL_REJECTED " + JSON . stringify ( { "key" : index , "row" : skill_id , "reason" : "resource" , "resource" : fighter . stats . resource , "cost" : resource_cost , "tick" : ticks } ) )
  message . emit ( "%s不足" % str ( v [ 30 ] ) )
  return
 if fighter . active_skill >= 0 and not SkillRules . can_interrupt ( content , fighter . active_skill , target_index ) :
  print ( "DSXY_SKILL_REJECTED " + JSON . stringify ( { "key" : index , "row" : skill_id , "reason" : "active_skill" , "active" : fighter . active_skill , "tick" : ticks } ) )
  return
 fighter . stats . resource = clampi ( int ( fighter . stats . resource ) - resource_cost + int ( v [ 40 ] ) , 0 , int ( fighter . stats . max_resource ) )
 start_skill_cooldown ( fighter , skill_id , int ( v [ 13 ] ) )
 fighter . active_skill = skill_id
 if int ( v [ 5 ] ) == 2 :
  fighter . finished_action = false
  fighter . brain . change ( str ( v [ 32 ] ) )
 else :
  fighter . brain . change ( "skill" )
  fighter . play_ai ( int ( v [ 12 ] [ 1 ] ) , false )
  fighter . attack_groups = [ 1 ]
 if _skill_links . has ( index ) :
  _remove_skill_link ( index , "cast" )
 elif index < 8 and int ( v [ 28 ] ) >= 0 :
  var child = SkillRules . followup ( content , profile , v )
  if not child . is_empty ( ) :
   var window = int ( v [ 25 ] )
   _bind_skill_link ( index , target_index , int ( child . index ) , int ( child . row ) , window , window )
   print ( "DSXY_SKILL_LINK " + JSON . stringify ( { "key" : index , "parent" : target_index , "child" : child . index ,
    "reason" : "bound" , "tick" : ticks , "window" : window } ) )
 print ( "DSXY_SKILL_USED " + JSON . stringify ( { "key" : index , "row" : skill_id , "index" : target_index , "resource" : fighter . stats . resource , "cooldown" : int ( v [ 13 ] ) * TICK_SECONDS } ) )
func next_exit ( ) -> Dictionary :
 if hero . dead or not exits_available ( ) :
  return { }
 for exit in exits :
  if ( int ( exit . script ) >= 0 or exit . get ( "money_exit" , false ) ) and _exit_released ( exit ) and exit . rectangle . has_point ( hero . position ) :
   return exit
 return { }
func carry_hero_to_next_room ( previous : Dictionary , mote_power : int ) -> void :
 var saved : Dictionary = previous . fighters [ 0 ]
 if bool ( saved . dead ) : return
 hero . stats . hp = clampi ( int ( saved . hp ) , 1 , int ( hero . stats . max_hp ) )
 hero . stats . resource = clampi ( int ( saved . resource ) , 0 , int ( hero . stats . max_resource ) )
 if is_instance_valid ( soul ) : soul . carry_to_next_room ( previous . get ( "soul" , { } ) , saved , mote_power )
 var effects : Dictionary = saved . get ( "controls" , { } ) . duplicate ( true )
 for timer in effects . values ( ) :
  if timer . size ( ) == 4 and int ( timer [ 3 ] ) >= 0 : timer [ 3 ] = -2
 hero . restore_controls ( effects )
 if effects . has ( str ( CombatControlRules . STUN ) ) and not soul_entering ( ) and hero . brain . change ( "stun" ) :
  hero . brain . tick ( )
  hero . pending_frames . clear ( )
 _restore_skill_cooldowns ( hero , saved )
 _restore_skill_links ( previous . get ( "skill_links" , [ ] ) )
func snapshot ( excluded_drops : Array = [ ] , hero_hp : int = -1 ) -> Dictionary :
 var records : Array = [ ]
 for fighter in fighters :
  var record = { "id" : fighter . editor_id , "position" : [ fighter . position . x , fighter . position . y ] ,
   "facing" : fighter . scale . x , "hp" : fighter . stats . hp , "resource" : fighter . stats . resource ,
   "dead" : fighter . dead , "death_time" : fighter . death_time , "age" : fighter . age ,
   "state" : fighter . brain . current , "previous" : fighter . brain . previous , "elapsed" : fighter . brain . elapsed ,
   "entered" : fighter . brain . entered , "context" : fighter . brain . data . duplicate ( true ) ,
   "action" : fighter . action , "cursor" : fighter . cursor , "ticks_left" : fighter . ticks_left ,
   "playing" : fighter . playing , "looped" : fighter . looped , "finished" : fighter . finished_action ,
   "attack_groups" : fighter . attack_groups . duplicate ( ) , "active_skill" : fighter . active_skill ,
   "cooldowns" : { } }
  if fighter . hero_controlled and hero_hp >= 0 : record . hp = hero_hp
  if fighter . basic_energy_awarded : record . basic_energy_awarded = true
  if fighter . protection_hits > 0 or fighter . phase_ticks > 0 : record . protection = fighter . protection_checkpoint ( )
  var controls = fighter . control_checkpoint ( )
  if not controls . is_empty ( ) : record . controls = controls
  if fighter . frame_extension > 0 : record . frame_extension = fighter . frame_extension
  if not fighter . carried_loot . is_empty ( ) : record . carried_loot = fighter . carried_loot . duplicate ( true )
  if fighter . loot_pickup_wait > 0 : record . loot_pickup_wait = fighter . loot_pickup_wait
  if fighter . blood_remaining > 0 or fighter . blood_threshold < 100 :
   record . blood_drop = [ fighter . blood_threshold , fighter . blood_remaining ]
  if fighter . soul_threshold != 100 :
   record . soul_drop = [ fighter . soul_threshold , fighter . soul_remaining ]
  var at_zero : Array [ int ] = [ ]
  for timer in fighter . skill_cooldowns . values ( ) :
   var updates_left = int ( timer . ready_at ) - ticks
   if updates_left <= 0 : continue
   var row = int ( timer . row )
   record . cooldowns [ row ] = ( updates_left - 1 ) * TICK_SECONDS
   if updates_left == 1 : at_zero . append ( row )
  if not at_zero . is_empty ( ) : record . cooldowns_at_zero = at_zero
  if fighter . airborne :
   record . air = [ fighter . elevation , fighter . air_motion . x , fighter . air_motion . y , fighter . air_motion . z ]
  if fighter . pending_impact != Vector2 . ZERO :
   record . impact = [ fighter . pending_impact . x , fighter . pending_impact . y ]
  if fighter . group_id != ( 2 if fighter . hero_controlled else 1 ) : record . group = fighter . group_id
  records . append ( record )
 var saved = { "scene" : scene_id , "cleared" : cleared , "fighters" : records , "rng_state" : str ( random . state ) }
 if not daily_kills . is_empty ( ) : saved . daily_kills = daily_kills . duplicate ( )
 if _spawn_total > 0 : saved . spawn_elapsed = _spawn_elapsed
 if spawn_gate != null : saved . spawn_gate = spawn_gate . snapshot ( )
 if is_instance_valid ( soul ) : saved . soul = soul . checkpoint ( )
 if money_ticks >= 0 : saved . money_ticks = money_ticks
 if god_fight_ticks >= 0 : saved . god_fight_ticks = god_fight_ticks
 if victory_ticks >= 0 : saved . victory_ticks = victory_ticks
 if max_combo > 0 or hits_received > 0 or victory_ticks >= 0 : saved . level_stats = [ _combo , _combo_left , max_combo , hits_received ]
 if _shake . z > 0 or _pending_shake_offset != Vector2i . ZERO or camera_shake_offset != Vector2i . ZERO :
  saved . camera_shake = [ _shake . x , _shake . y , _shake . z , _pending_shake_offset . x , _pending_shake_offset . y ,
   camera_shake_offset . x , camera_shake_offset . y ]
 if not projectiles . is_empty ( ) :
  var bullets : Array = [ ]
  for projectile in projectiles : bullets . append ( projectile . snapshot ( ) )
  saved . projectiles = bullets
 if not shadows . is_empty ( ) and not hero . dead and hero . animation_id == CombatShadow . MONKEY_ANIMATION and not soul_entering ( ) :
  var replays : Array = [ ]
  for shadow in shadows : replays . append ( shadow . checkpoint ( ) )
  saved . shadows = replays
 if not ground_drops . is_empty ( ) :
  var items : Array = [ ]
  for drop in ground_drops :
   if not excluded_drops . has ( drop ) : items . append ( drop . checkpoint ( ) )
  if not items . is_empty ( ) : saved . ground_drops = items
 if not _skill_links . is_empty ( ) :
  var links : Array = [ ]
  for key in _skill_links : links . append ( _skill_link_record ( key , _skill_links [ key ] ) )
  saved . skill_links = links
 return saved
func restore ( saved : Dictionary , tree : SceneTree = null ) -> void :
 if int ( saved . get ( "scene" , -1 ) ) != scene_id :
  return
 daily_kills = saved . get ( "daily_kills" , { } ) . duplicate ( )
 var started = Time . get_ticks_usec ( )
 var first_restored_spawn = fighters . size ( )
 if _spawned < _spawn_total :
  var elapsed = int ( saved . get ( "spawn_elapsed" , 0 ) )
  _spawn_elapsed = elapsed
  while _spawned < _spawn_total and StageRules . spawn_due ( _spawned , _spawn_amount , _spawn_speed ) <= elapsed :
   _advance_spawns ( elapsed , 4 if tree != null else -1 , tree != null )
   if tree != null and Time . get_ticks_usec ( ) - started >= 6000 :
    await tree . process_frame
    started = Time . get_ticks_usec ( )
 if is_instance_valid ( soul ) : soul . restore_checkpoint ( saved . get ( "soul" , { } ) )
 var by_id : Dictionary = { }
 for record in saved . get ( "fighters" , [ ] ) :
  by_id [ int ( record . id ) ] = record
 remaining = _spawn_total - _spawned
 _bosses_remaining = 0
 victory_ticks = -1
 var cinematic_placement = not script_actors . is_empty ( ) and profile . has ( "scene_playback" )
 for index in fighters . size ( ) :
  var fighter = fighters [ index ]
  if by_id . has ( fighter . editor_id ) :
   var item : Dictionary = by_id [ fighter . editor_id ]
   var point = Vector2 ( item . position [ 0 ] , item . position [ 1 ] )
   fighter . position = point . clamp ( Vector2 . ZERO , map_view . pixel_size ) if cinematic_placement else constrain_position ( point )
   fighter . scale . x = float ( item . facing )
   fighter . group_id = int ( item . get ( "group" , 2 if fighter . hero_controlled else 1 ) )
   fighter . stats . hp = clampi ( int ( item . hp ) , 0 , int ( fighter . stats . max_hp ) )
   fighter . stats . resource = clampi ( int ( item . resource ) , 0 , int ( fighter . stats . max_resource ) )
   if fighter . breakable_prop and fighter . dead and not bool ( item . dead ) : fighter . show ( )
   fighter . dead = bool ( item . dead )
   var impact : Array = item . get ( "impact" , [ 0 , 0 ] )
   fighter . pending_impact = Vector2 ( impact [ 0 ] , impact [ 1 ] )
   fighter . clear_airborne ( )
   var air : Variant = item . get ( "air" )
   if not fighter . dead and ProjectileRules . valid_air ( air ) :
    fighter . airborne = true
    fighter . elevation = float ( air [ 0 ] )
    fighter . air_motion = Vector3 ( air [ 1 ] , air [ 2 ] , air [ 3 ] )
   fighter . death_time = float ( item . death_time )
   fighter . age = int ( item . age )
   fighter . restore_protection ( item . get ( "protection" , [ 0 , 0 , 0 ] ) )
   fighter . brain . change ( str ( item . state ) )
   fighter . brain . previous = str ( item . previous )
   fighter . brain . elapsed = int ( item . elapsed )
   fighter . brain . entered = bool ( item . entered )
   fighter . restore_controls ( item . get ( "controls" , { } ) , tree != null and is_dense_encounter ( ) )
   fighter . brain . data = item . context . duplicate ( true )
   if fighter . hero_controlled and _spawn_total > 0 :
    content . warm_action_atlases ( fighter . record , int ( item . action ) , fighter . suits )
   fighter . restore_animation ( int ( item . action ) , int ( item . cursor ) , bool ( item . looped ) )
   fighter . basic_energy_awarded = bool ( item . get ( "basic_energy_awarded" , false ) )
   fighter . frame_extension = int ( item . get ( "frame_extension" , 0 ) )
   fighter . ticks_left = float ( item . ticks_left )
   fighter . playing = bool ( item . playing )
   fighter . finished_action = bool ( item . finished )
   if int ( fighter . record . action_lengths [ fighter . action ] ) == 0 and not fighter . playing and not fighter . finished_action and LegacyLibrary . action_frame_count ( fighter . record , fighter . action , true ) > 0 :
    fighter . playing = true
    var first = int ( fighter . record . action_offsets [ fighter . action ] ) / 2
    fighter . ticks_left = maxf ( 1.0 , float ( ( int ( fighter . record . timeline [ first ] [ 0 ] ) >> 10 ) & 31 ) * 2.0 )
   fighter . attack_groups = item . attack_groups . duplicate ( )
   fighter . carried_loot . assign ( item . get ( "carried_loot" , [ ] ) )
   fighter . loot_pickup_wait = int ( item . get ( "loot_pickup_wait" , 0 ) )
   if item . has ( "blood_drop" ) :
    fighter . blood_threshold = int ( item . blood_drop [ 0 ] )
    fighter . blood_remaining = int ( item . blood_drop [ 1 ] )
   if item . has ( "soul_drop" ) :
    fighter . soul_threshold = int ( item . soul_drop [ 0 ] )
    fighter . soul_remaining = int ( item . soul_drop [ 1 ] )
   elif fighter . soul_threshold != 100 :
    fighter . soul_threshold = 100
    fighter . soul_remaining = int ( content . row ( 4 , fighter . data_id ) . values [ 34 ] )
   fighter . active_skill = int ( item . active_skill )
   _restore_skill_cooldowns ( fighter , item )
   fighter . pending_frames . clear ( )
   fighter . refresh_ground_shadow ( )
   fighter . refresh_health_display ( )
   fighter . update_boss_circle ( )
   fighter . keys . clear ( )
   fighter . clear_attack_buffer ( )
  if not fighter . dead and fighter . get_meta ( "counts_for_clear" , false ) :
   remaining += 1
  if _settlement_enabled and not fighter . dead and fighter . loot_type == 2 and not bool ( fighter . get_meta ( "spawn_excluded" , false ) ) :
   _bosses_remaining += 1
  if fighter . breakable_prop and fighter . dead : fighter . hide ( )
  elif tree != null and index >= first_restored_spawn : fighter . show ( )
  if tree != null and Time . get_ticks_usec ( ) - started >= 6000 :
   await tree . process_frame
   started = Time . get_ticks_usec ( )
 if not _training_activations . is_empty ( ) : _activate_training_fighters ( true )
 cleared = bool ( saved . get ( "cleared" , false ) )
 random . state = int ( saved . get ( "rng_state" , str ( random . state ) ) )
 var level_stats : Variant = saved . get ( "level_stats" , [ ] )
 restore_level_stats ( level_stats if level_stats is Array else [ ] )
 var shake : Variant = saved . get ( "camera_shake" )
 if BattleVisualRules . valid_camera_shake ( shake ) :
  _shake = Vector3i ( shake [ 0 ] , shake [ 1 ] , shake [ 2 ] )
  _pending_shake_offset = Vector2i ( shake [ 3 ] , shake [ 4 ] )
  camera_shake_offset = Vector2i ( shake [ 5 ] , shake [ 6 ] )
 else :
  _shake = Vector3i . ZERO
  _pending_shake_offset = Vector2i . ZERO
  camera_shake_offset = Vector2i . ZERO
 _restore_projectiles ( saved . get ( "projectiles" , [ ] ) )
 _restore_shadows ( saved . get ( "shadows" , [ ] ) )
 _restore_ground_drops ( saved . get ( "ground_drops" , [ ] ) )
 if god_fight_ticks >= 0 : god_fight_ticks = int ( saved . get ( "god_fight_ticks" , god_fight_ticks ) )
 if money_ticks >= 0 :
  money_ticks = int ( saved . get ( "money_ticks" , money_ticks ) )
  if money_ticks == 0 : victory_ticks = int ( saved . get ( "victory_ticks" , 0 ) )
 elif _bosses_registered > 0 and _bosses_remaining == 0 and _spawned == _spawn_total and not hero . dead and not _has_live_boss ( ) :
  victory_ticks = clampi ( int ( saved . get ( "victory_ticks" , 0 ) ) , 0 , SettlementRules . VICTORY_TICKS )
  _defeat_regulars_after_boss ( )
 if spawn_gate != null :
  spawn_gate . restore_state ( saved . get ( "spawn_gate" , SpawnGate . default_snapshot ( ) ) )
  spawn_gate . set_entry_anchor ( hero . position )
  _step_spawn_gate ( )
 _refresh_exits ( )
 _restore_skill_links ( saved . get ( "skill_links" , [ ] ) )
func _restore_shadows ( saved : Variant ) -> void :
 for shadow in shadows : shadow . free ( )
 shadows . clear ( )
 if hero . dead or soul_entering ( ) or not CombatShadow . valid_collection ( content , saved , hero . animation_id ) or saved . is_empty ( ) : return
 var settings = CombatShadow . authored_parameters ( content )
 for item in saved :
  var shadow = _add_shadow ( settings )
  shadow . restore_checkpoint ( item )
func _restore_skill_links ( links : Variant ) -> void :
 _reset_skill_links ( )
 if not links is Array : return
 for link in links :
  var resolved = SkillRules . saved_link ( content , profile , link )
  if resolved . is_empty ( ) or _skill_links . has ( int ( link . key ) ) : continue
  _bind_skill_link ( int ( link . key ) , int ( link . parent ) , int ( link . child ) , int ( resolved . row ) , int ( resolved . window ) , int ( link . remaining ) )
func _restore_ground_drops ( value : Variant ) -> void :
 for drop in ground_drops : drop . free ( )
 ground_drops . clear ( )
 pending_drop_art . clear ( )
 _crowded_coin_due = -1
 _auto_pickup_due = -1
 _manual_ground_pick = null
 _next_auto_claim = 0
 var stage : Dictionary = profile . get ( "active_stage" , { } )
 var limit = MoneyStageRules . drop_checkpoint_limit ( content , stage ) if money_ticks >= 0 else GroundLootRules . MAX_CHECKPOINT_DROPS
 if not GroundLootRules . valid_checkpoint ( content , value , limit ) :
  return
 for item in value :
  var drop = LegacyGroundDrop . new ( )
  actors . add_child ( drop )
  drop . restore_checkpoint ( content , item )
  drop . position = constrain_position ( drop . position )
  ground_drops . append ( drop )
func _restore_projectiles ( value : Variant ) -> void :
 for projectile in projectiles : projectile . free ( )
 projectiles . clear ( )
 if not value is Array or value . is_empty ( ) : return
 var owners : Dictionary = { }
 var animations : Dictionary = { }
 for fighter in fighters :
  owners [ fighter . editor_id ] = fighter
  animations [ fighter . editor_id ] = fighter . animation_id
 var soul_animation = -1
 if is_instance_valid ( soul ) :
  animations [ hero . editor_id ] = int ( content . row ( 3 , int ( profile . hero ) ) . values [ 19 ] [ 0 ] )
  soul_animation = int ( soul . row [ 30 ] [ 0 ] )
 if not ProjectileRules . valid_collection ( content , value , animations , soul_animation ) : return
 var sequence = 0
 for item in value : sequence = maxi ( sequence , int ( item . get ( "serial" , 0 ) ) )
 for item in value :
  if not item . has ( "serial" ) : sequence += 1
  var projectile = CombatProjectile . new ( )
  var source : CombatFighter = owners [ int ( item . get ( "source" , -1 ) ) ]
  projectile . configure ( content , int ( item . id ) , int ( item . get ( "serial" , sequence ) ) , source ,
   Vector3 ( item . position [ 0 ] , item . position [ 1 ] , item . height ) , int ( item . get ( "delay" , -1 ) ) )
  projectile . restore_frame ( item )
  actors . add_child ( projectile )
  projectiles . append ( projectile )
func _restore_skill_cooldowns ( fighter : CombatFighter , item : Dictionary ) -> void :
 fighter . skill_cooldowns . clear ( )
 var at_zero : Array [ int ] = [ ]
 for row in item . get ( "cooldowns_at_zero" , [ ] ) : at_zero . append ( int ( row ) )
 for key in item . cooldowns :
  var row = int ( str ( key ) )
  if row < 0 or row >= content . tables [ 6 ] . rows . size ( ) : continue
  var index = int ( content . row ( 6 , row ) . values [ 4 ] )
  var duration = ceili ( maxf ( 0 , float ( item . cooldowns [ key ] ) * TICK_RATE - 1e-08 ) )
  if duration == 0 and not at_zero . has ( row ) : continue
  if duration + 1 > skill_cooldown_updates ( fighter , index ) :
   start_skill_cooldown ( fighter , row , duration )
