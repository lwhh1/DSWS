class_name BattleTiming
extends RefCounted
var scene : int = -1
var count : int = 0
var first_tick_usec : int = 0
var totals = Vector3 . ZERO
var maxima = Vector3 . ZERO
var slowest_world : Dictionary = { }
var peak_load_usec : int = 0
var peak_load : Dictionary = { }
const STALL_USEC = 65000
var _previous_draw_usec : int
var _draw_started_usec : int
var _frame_physics_steps : int
var _frame_physics_usec : int
var _frame_fx_usec : int
var _slow_step_usec : int
var _slow_step_world_usec : int
var _slow_step_tick : int
var _slow_step_parts : Vector4i
var _last_stall_usec : int
func frame_step ( tick : int , world_usec : int , total_usec : int , parts : Vector4i ) -> void :
 _frame_physics_steps += 1
 _frame_physics_usec += total_usec
 if total_usec > _slow_step_usec :
  _slow_step_usec = total_usec
  _slow_step_world_usec = world_usec
  _slow_step_tick = tick
  _slow_step_parts = parts
func frame_fx ( usec : int ) -> void :
 _frame_fx_usec += usec
func begin_draw ( active : bool ) -> void :
 _draw_started_usec = Time . get_ticks_usec ( ) if active else 0
func end_draw ( scene_id : int , tick : int ) -> void :
 if _draw_started_usec == 0 :
  _previous_draw_usec = 0
 else :
  var now = Time . get_ticks_usec ( )
  var draw_usec = now - _draw_started_usec
  var gap_usec = now - _previous_draw_usec if _previous_draw_usec > 0 else draw_usec
  if gap_usec >= STALL_USEC and ( gap_usec >= 200000 or now - _last_stall_usec >= 250000 ) :
   _last_stall_usec = now
   print ( "DSXY_BATTLE_STALL " + JSON . stringify ( { "scene" : scene_id , "tick" : tick , "log_usec" : now ,
    "gap_usec" : gap_usec , "draw_usec" : draw_usec , "physics_steps" : _frame_physics_steps ,
    "physics_usec" : _frame_physics_usec , "effects_usec" : _frame_fx_usec ,
    "slow_step_tick" : _slow_step_tick , "slow_step_usec" : _slow_step_usec ,
    "slow_step_world_usec" : _slow_step_world_usec , "world_sections_usec" : {
     "before_fighters" : _slow_step_parts . x , "fighters" : _slow_step_parts . y ,
     "projectiles_and_drops" : _slow_step_parts . z , "decorations_and_finish" : _slow_step_parts . w } } ) )
  _previous_draw_usec = now
 _draw_started_usec = 0
 _frame_physics_steps = 0
 _frame_physics_usec = 0
 _frame_fx_usec = 0
 _slow_step_usec = 0
 _slow_step_world_usec = 0
 _slow_step_tick = 0
 _slow_step_parts = Vector4i . ZERO
func observe ( world : CombatArena , world_usec : int , hud_usec : int , total_usec : int ,
  content_usec : int , texture_usec : int , library : LegacyLibrary ) -> void :
 var scene_id = world . scene_id
 var tick = world . ticks
 if scene_id != scene :
  scene = scene_id
  _reset ( )
 if count == 0 : first_tick_usec = Time . get_ticks_usec ( )
 var sample = Vector3 ( world_usec , hud_usec , total_usec ) / 1000.0
 if sample . x > maxima . x :
  slowest_world = { "tick" : tick , "world_ms" : world_usec / 1000.0 , "content_load_ms" : content_usec / 1000.0 ,
   "texture_load_ms" : texture_usec / 1000.0 , "other_world_ms" : maxi ( 0 , world_usec - content_usec - texture_usec ) / 1000.0 }
 if content_usec + texture_usec > peak_load_usec :
  peak_load_usec = content_usec + texture_usec
  peak_load = { "tick" : tick , "content_load_ms" : content_usec / 1000.0 , "texture_load_ms" : texture_usec / 1000.0 ,
   "last_content" : library . last_content_loaded if content_usec > 0 else "" ,
   "last_texture" : library . last_texture_loaded if texture_usec > 0 else "" }
 totals += sample
 maxima = maxima . max ( sample )
 count += 1
 if count < 300 : return
 var mean = totals / count
 var report = { "scene" : scene , "ticks" : count ,
  "configured_hz" : Engine . physics_ticks_per_second , "span_ms" : ( Time . get_ticks_usec ( ) - first_tick_usec ) / 1000.0 ,
  "slowest_world_tick" : slowest_world , "peak_resource_load" : peak_load ,
  "mean_ms" : { "world" : mean . x , "hud" : mean . y , "physics_callback" : mean . z } ,
  "max_ms" : { "world" : maxima . x , "hud" : maxima . y , "physics_callback" : maxima . z } }
 if world . profile . get ( "active_stage" , { } ) . has ( "spawn_options" ) or not world . control_proc_counts . is_empty ( ) :
  report . encounter = world . encounter_timing ( )
 print ( "DSXY_BATTLE_TIMING " + JSON . stringify ( report ) )
 _reset ( )
func _reset ( ) -> void :
 count = 0
 totals = Vector3 . ZERO
 maxima = Vector3 . ZERO
 slowest_world = { }
 peak_load_usec = 0
 peak_load = { }
