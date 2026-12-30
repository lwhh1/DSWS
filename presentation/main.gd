extends Node2D
signal profile_browser_requested
signal trial_exit_requested
signal exit_requested
signal startup_completed
const HUD_REFRESH_TICKS = CombatArena . TICK_RATE / 10
const CROWD_FEEDBACK_PER_FRAME = 16
const CROWD_ART_BUDGET_USEC = 2800
const CROWD_STARTUP_STEPS_PER_FRAME = 2
const CROWD_STEPS_PER_FRAME = 3
const COMMON_COMBAT_AUDIO = {
 CombatArena . MELEE_IMPACT_SOUND : preload ( "res://assets/legacy/sound/hit3.mp3" ) ,
 LegacyPropFragments . SOUND : preload ( "res://assets/legacy/audio/dismembered.mp3" ) ,
 LegacyFeedback . CHEST : LegacyFeedback . CHEST_STREAM ,
 LegacyFeedback . CURRENCY : preload ( "res://assets/legacy/audio/getgold.mp3" ) ,
 5004 : preload ( "res://assets/legacy/audio/dropequip.mp3" ) ,
 LegacyFeedback . ITEM : preload ( "res://assets/legacy/audio/takeitem.mp3" ) ,
 LegacyFeedback . BUTTON : LegacyFeedback . BUTTON_STREAM ,
 LegacyFeedback . LEVEL_UP : preload ( "res://assets/legacy/audio/jinglian.mp3" ) ,
 LegacyFeedback . IMPACT : preload ( "res://assets/legacy/audio/za.mp3" ) ,
 LegacyFeedback . JEWEL : preload ( "res://assets/legacy/audio/jewel.mp3" ) ,
 5016 : preload ( "res://assets/legacy/eff/yun.wav" ) ,
 5017 : preload ( "res://assets/legacy/eff/ice.wav" ) ,
 5018 : preload ( "res://assets/legacy/eff/posion.mp3" ) ,
 5019 : preload ( "res://assets/legacy/eff/fire.mp3" ) ,
 5020 : preload ( "res://assets/legacy/eff/blood.mp3" ) ,
 LegacyCriticalDeath . FLY_SOUND : preload ( "res://assets/legacy/soundAdd/flyout.mp3" ) ,
 LegacyCriticalDeath . CRACK_SOUND : preload ( "res://assets/legacy/soundAdd/brokeScreen.mp3" ) }
const QUEST_ARRIVAL_DISTANCE = 12.0
const EXIT_COUNTDOWN_TICKS = 2 * CombatArena . TICK_RATE
var content = LegacyLibrary . new ( )
var saves = SaveStore . new ( ProfileCatalog . active_directory ( ) )
var activation : GameLicense
var purchases : PurchaseService
var equipment_service : EquipmentService
var world = CombatArena . new ( )
var _crowd_damage_feedback : Array = [ ]
var map_view = world . map_view
var hero : CombatFighter
var camera = Camera2D . new ( )
var _victory_cover : ColorRect
var _victory_view = BattleVisualRules . NORMAL_VIEW
var _revive_effect : LegacyActor
var canvas = CanvasLayer . new ( )
var _critical_effect = LegacyActor . new ( )
var _critical_death = LegacyCriticalDeath . new ( )
var ui_root = Control . new ( )
var _screen_input_block : Control
var _prologue_cover : ColorRect
var controls = TouchControls . new ( )
var balance_label : Label
var name_label : Label
var notice_label : Label
var overlay : Control
var _trial_license_panel : GameActivationPage
var attack_button : Button
var notice_time : float = 0.0
var _quest_notice_before : Dictionary = { }
var busy_action : bool = false
var session_transaction : int = 0
var ground : Vector2
var font : Font
var current_map : int = 0
var menu_open : bool = false :
 set ( value ) :
  menu_open = value
  if is_instance_valid ( legacy_hud ) : legacy_hud . combat_enabled = not value
  if value and is_instance_valid ( world ) :
   world . reset_keys ( )
   _reset_stage_exit ( )
var health_label : Label
var current_scene : int = 1
var active_stage : Dictionary = { }
var _hud_ready : bool = false
var _migrate_leveled : bool = false
var hud_tick : int = 0
var script_service : ScriptService
var purchase_popup : LegacyPopup
var story_active : bool = false
var _prologue : LegacyPrologue
var _prologue_commit_delay : float = 0.0
var _opening_skip : LegacyForm
var _training_guide : LegacyTutorial
var _soul_guide : LegacyTutorial
var _soul_guide_retry_at : int = 0
var _menu_guide : LegacyTutorial
var music = AudioStreamPlayer . new ( )
var ui_effect = AudioStreamPlayer . new ( )
var _interface_button_audio = AudioStreamPlayer . new ( )
var combat_effects : Dictionary = { }
var _combat_audio_pending : Dictionary = { }
var _combat_audio_reported : Dictionary = { }
var _room_audio : Dictionary = { }
var _crowd_critical_pending : bool = false
var playing_music : int = -1
var navigation_target = Vector2 ( -1 , -1 )
var legacy_hud = LegacyHUD . new ( )
var _fight_fx_root : Control
var world_map_view : LegacyWorldMap
var save_page : LegacySavePage
var trial_return_store : SaveStore
var trial_return_overlay : Control
var trial_return_page : LegacySavePage
var startup_profile : Dictionary = { }
var startup_art : Dictionary = { }
var startup_requested_usec : int
var profile_opened : bool = false
var _startup_mark : int = 0
var _battle_timing = BattleTiming . new ( )
var _trace_battle_frames : bool = OS . has_feature ( "android" )
var _default_physics_steps : int = 0
var _preparing_room : bool = false
var _initializing : bool = true
var _stage_preview_id : int = -1
var _stage_preview_pending : bool = false
var _stage_preview_art : Dictionary = { }
var _exit_actor : int = -2
var _exit_ticks : int = 0
var _exit_number : Label
var _exit_pop : Tween
func _startup_stage ( name : String ) -> void :
 var now = Time . get_ticks_usec ( )
 startup_profile [ name ] = snappedf ( ( now - _startup_mark ) / 1000.0 , 0.001 )
 _startup_mark = now
func _ready ( ) -> void :
 var startup_started = Time . get_ticks_usec ( )
 _startup_mark = startup_started
 content . profile_loading = true
 font = load ( LegacyLibrary . ROOT + "font.ttf" )
 content . load_tables ( )
 _startup_stage ( "font_tables_ms" )
 if not profile_opened and not saves . open ( ) :
  push_error ( saves . last_error )
  startup_completed . emit ( )
  return
 if not ProfileService . prepare ( content , saves ) :
  push_error ( saves . last_error )
  startup_completed . emit ( )
  return
 if OS . has_feature ( "android" ) :
  Engine . max_fps = clampi ( int ( saves . state . settings . get ( "frame_limit" , 60 ) ) , 1 , 240 )
  DisplayServer . window_set_vsync_mode ( DisplayServer . VSYNC_ENABLED )
 _startup_stage ( "save_profile_ms" )
 LegacySettlement . prefetch_resume ( content , saves . state . get ( "settlement" , { } ) )
 _startup_stage ( "settlement_prefetch_ms" )
 purchases = PurchaseService . new ( content , saves )
 equipment_service = EquipmentService . new ( content , saves )
 script_service = ScriptService . new ( content )
 _startup_stage ( "services_ms" )
 add_child ( music )
 music . volume_db = -12.0
 add_child ( ui_effect )
 ui_effect . max_polyphony = 4
 _interface_button_audio . stream = LegacyFeedback . BUTTON_STREAM
 _interface_button_audio . max_polyphony = 2
 add_child ( _interface_button_audio )
 physics_interpolation_mode = Node . PHYSICS_INTERPOLATION_MODE_OFF
 add_child ( world )
 camera . physics_interpolation_mode = Node . PHYSICS_INTERPOLATION_MODE_ON
 camera . process_callback = Camera2D . CAMERA2D_PROCESS_PHYSICS
 world . add_child ( camera )
 _victory_cover = ColorRect . new ( )
 _victory_cover . size = Vector2 ( 1280 , 720 )
 _victory_cover . mouse_filter = Control . MOUSE_FILTER_IGNORE
 _victory_cover . hide ( )
 world . add_child ( _victory_cover )
 world . move_child ( _victory_cover , 1 )
 current_scene = int ( saves . state . get ( "scene_id" , 1 ) )
 script_service . bind_scene ( current_scene )
 var checkpoint : Dictionary = saves . state . get ( "combat" , { } )
 var restore_tree = get_tree ( ) if not startup_art . is_empty ( ) else null
 var dense_restore = restore_tree != null and checkpoint . get ( "fighters" , [ ] ) . size ( ) > 40
 if dense_restore : await restore_tree . process_frame
 world . load_room ( content , current_scene , saves . state , Vector2 ( saves . state . position [ 0 ] , saves . state . position [ 1 ] ) , startup_art )
 active_stage = saves . state . get ( "active_stage" , { } )
 hero = world . hero
 _migrate_legacy_pending_xp ( )
 world . set_camera_view ( GameDisplay . view_rect ( get_viewport ( ) ) . size , Vector2 . ONE * _screen_zoom ( ) )
 var restore_started = Time . get_ticks_usec ( )
 if dense_restore :
  _place_room_camera ( )
  await restore_tree . process_frame
 elif restore_tree != null :
  world . hide ( )
 await world . restore ( checkpoint , restore_tree )
 world . batched_control_art = OS . has_feature ( "android" )
 startup_profile [ "restore_ms" ] = ( Time . get_ticks_usec ( ) - restore_started ) / 1000.0
 _place_room_camera ( )
 _update_victory_view ( )
 _startup_stage ( "room_ms" )
 current_map = world . map_id
 world . experience_earned . connect ( _on_experience_earned )
 world . claim_ground_drops = _claim_ground_drops
 world . death_drop_pool = script_service . death_drop_pool
 world . hero_defeated . connect ( func ( ) : _on_defeat . call_deferred ( ) )
 world . room_cleared . connect ( _on_room_cleared )
 world . message . connect ( _notice )
 world . melee_feedback_requested . connect ( _show_damage_feedback . bind ( false ) )
 world . projectile_feedback_requested . connect ( _show_damage_feedback . bind ( true ) )
 world . critical_death_requested . connect ( _queue_critical_death )
 world . enemy_hit . connect ( legacy_hud . focus_boss )
 world . combat_sound_requested . connect ( _queue_combat_sound if OS . has_feature ( "android" ) else _play_combat_sound )
 if dense_restore : await restore_tree . process_frame
 add_child ( canvas )
 _critical_effect . configure ( content , int ( content . row ( 0 , 0 ) . values [ 18 ] [ 0 ] ) , false , -1 )
 _critical_effect . position = Vector2 ( 640 , 360 )
 _critical_effect . action_finished . connect ( _critical_effect . hide )
 _critical_effect . hide ( )
 canvas . add_child ( _critical_effect )
 canvas . add_child ( _critical_death )
 _critical_death . sound_requested . connect ( _play_combat_sound )
 canvas . add_child ( ui_root )
 ui_root . mouse_filter = Control . MOUSE_FILTER_IGNORE
 var theme = Theme . new ( )
 theme . default_font = font
 theme . default_font_size = 22
 ui_root . theme = theme
 _build_hud ( )
 _prologue_cover = ColorRect . new ( )
 _prologue_cover . mouse_filter = Control . MOUSE_FILTER_IGNORE
 _prologue_cover . z_index = 90
 ui_root . add_child ( _prologue_cover )
 _prologue = LegacyPrologue . new ( world , _prologue_cover )
 _prologue . sound_requested . connect ( _play_story_sound . bind ( "animation" ) )
 _layout_screen ( )
 get_viewport ( ) . size_changed . connect ( _layout_screen )
 controls . fixed_joystick = bool ( saves . state . settings . get ( "fixed_joystick" , true ) )
 controls . apply_layout ( saves . state . settings . get ( "control_layout" , { } ) )
 if dense_restore and int ( world . scene . flags ) == 4 :
  legacy_hud . combat_enabled = false
  await legacy_hud . rebuild ( false , saves . state , restore_tree )
 _update_balance ( )
 _hud_ready = true
 _flush_migration_refresh ( )
 _update_primary_view ( )
 _restore_prologue ( )
 _startup_stage ( "hud_ms" )
 _play_scene_music ( )
 _startup_stage ( "music_ms" )
 _keep_prepared_audio ( startup_art )
 if dense_restore : await _prepare_dense_battle ( restore_tree )
 startup_art = { }
 _initializing = false
 if OS . has_feature ( "android" ) :
  _initializing = true
  _enable_battle_after_draw ( )
  RenderingServer . frame_pre_draw . connect ( _begin_battle_draw )
  RenderingServer . frame_post_draw . connect ( _end_battle_draw )
 _resume_story . call_deferred ( )
 get_tree ( ) . auto_accept_quit = false
 get_tree ( ) . quit_on_go_back = false
 content . profile_loading = false
 startup_profile [ "total_ready_ms" ] = snappedf ( ( Time . get_ticks_usec ( ) - startup_started ) / 1000.0 , 0.001 )
 startup_profile [ "ticks_msec_at_ready" ] = Time . get_ticks_msec ( )
 startup_profile [ "content_loads" ] = content . loading_profile . duplicate ( true )
 var summary = startup_profile . duplicate ( )
 summary . erase ( "content_loads" )
 for entry in content . loading_profile : print ( "DSXY_CONTENT_LOAD " + JSON . stringify ( entry ) )
 print ( "DSXY_STARTUP " + JSON . stringify ( summary ) )
 print ( "DSXY_READY map=%d hero=%d offers=%d save_revision=%d" % [ current_map , int ( saves . state . hero ) , purchases . offers . size ( ) , saves . revision ] )
 PresentationTiming . observe ( self , "startup" , startup_requested_usec if startup_requested_usec > 0 else startup_started )
 startup_completed . emit ( )
func _enable_battle_after_draw ( ) -> void :
 await get_tree ( ) . process_frame
 await RenderingServer . frame_post_draw
 _initializing = false
 _update_physics_step_limit ( )
func _prepare_dense_battle ( tree : SceneTree ) -> void :
 var started = Time . get_ticks_usec ( )
 while not world . pending_control_art . is_empty ( ) :
  world . flush_control_art ( Time . get_ticks_usec ( ) + CROWD_ART_BUDGET_USEC )
  if not world . pending_control_art . is_empty ( ) : await tree . process_frame
 for handle in [ CombatArena . MELEE_IMPACT_SOUND , LegacyCriticalDeath . FLY_SOUND , LegacyCriticalDeath . CRACK_SOUND ] :
  _prepare_combat_sound ( handle )
 var frames = await world . warm_dense_frames ( tree )
 print ( "DSXY_CROWD_PREPARED " + JSON . stringify ( { "scene" : world . scene_id , "frames" : frames ,
  "elapsed_ms" : ( Time . get_ticks_usec ( ) - started ) / 1000.0 } ) )
func _update_physics_step_limit ( ) -> void :
 if not OS . has_feature ( "android" ) : return
 if _default_physics_steps == 0 : _default_physics_steps = Engine . max_physics_steps_per_frame
 var limit = _physics_step_limit ( _default_physics_steps )
 if Engine . max_physics_steps_per_frame != limit : Engine . max_physics_steps_per_frame = limit
func _physics_step_limit ( default_steps : int ) -> int :
 if menu_open or not world . is_dense_encounter ( ) : return default_steps
 var opening = world . ticks - world . room_start_tick < 40
 return mini ( default_steps , CROWD_STARTUP_STEPS_PER_FRAME if opening else CROWD_STEPS_PER_FRAME )
func _exit_tree ( ) -> void :
 if _default_physics_steps > 0 : Engine . max_physics_steps_per_frame = _default_physics_steps
func _label ( text : String , size : int = 22 ) -> Label :
 var label = Label . new ( )
 label . text = text
 label . add_theme_font_size_override ( "font_size" , size )
 label . add_theme_color_override ( "font_color" , Color ( 0.97 , 0.91 , 0.76 ) )
 return label
func _build_hud ( ) -> void :
 legacy_hud . configure ( content )
 ui_root . add_child ( legacy_hud )
 _fight_fx_root = Control . new ( )
 _fight_fx_root . size = Vector2 ( 1280 , 720 )
 _fight_fx_root . mouse_filter = Control . MOUSE_FILTER_IGNORE
 _fight_fx_root . z_index = 200
 ui_root . add_child ( _fight_fx_root )
 legacy_hud . power_changed . connect ( _on_power_changed )
 legacy_hud . action_requested . connect ( _on_hud_action )
 legacy_hud . combat_key . connect ( func ( key : int ) :
  if not menu_open and not _preparing_room : world . press_key ( key ) )
 legacy_hud . combat_key_released . connect ( func ( key : int ) :
  if not menu_open : world . release_key ( key ) )
 legacy_hud . combat_key_cancelled . connect ( world . cancel_key )
 ui_root . add_child ( controls )
 notice_label = _label ( "" , 24 )
 notice_label . z_index = 500
 notice_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 notice_label . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 notice_label . position = Vector2 ( 240 , 104 )
 notice_label . size = Vector2 ( 800 , 96 )
 notice_label . mouse_filter = Control . MOUSE_FILTER_IGNORE
 notice_label . add_theme_color_override ( "font_shadow_color" , Color . BLACK )
 notice_label . add_theme_constant_override ( "shadow_offset_x" , 2 )
 notice_label . add_theme_constant_override ( "shadow_offset_y" , 2 )
 ui_root . add_child ( notice_label )
func _on_hud_action ( action : String ) -> void :
 if _initializing or _preparing_room or is_instance_valid ( _trial_license_panel ) : return
 match action :
  "inventory" : _show_inventory ( "bag" )
  "storage" : _show_inventory ( "storage" )
  "sundries" : _show_inventory ( "pouch" )
  "skills" : _show_skills ( )
  "souls" : _show_souls ( )
  "soul_transform" :
   if not menu_open and is_instance_valid ( world . soul ) : world . soul . start_transform ( )
  "enhance" : _show_strengthen ( )
  "quests" : _show_quests ( )
  "story_route" :
   var route = QuestRules . story_route_quest ( saves . state )
   if route >= 0 : _travel_quest ( route )
  "rewards" : _show_rewards ( )
  "notice" : _show_notice ( )
  "god_fight" : _show_god_fight ( )
  "money_stage" : _show_money_entry ( )
  "lottery" : _show_lottery ( )
  "signin" : _show_signin ( )
  "coins_gift" : _show_coins_gift ( )
  "ingots_gift" : _show_ingots_gift ( )
  "system" : _show_menu ( )
  "retreat" : _show_retreat_prompt ( )
  "shop" : _show_shop ( )
  _ : print ( "DSXY_UI_PENDING " + action )
func _dense_battle_frame ( ) -> bool :
 return _trace_battle_frames and not _initializing and not _preparing_room and not menu_open and not active_stage . is_empty ( ) and world . fighters . size ( ) > 40
func _begin_battle_draw ( ) -> void :
 _battle_timing . begin_draw ( _dense_battle_frame ( ) )
func _end_battle_draw ( ) -> void :
 _battle_timing . end_draw ( world . scene_id , world . ticks )
func _process ( delta : float ) -> void :
 if _initializing or _preparing_room : return
 var has_crowd_art = not world . pending_drop_art . is_empty ( ) or not world . pending_control_art . is_empty ( ) or not _crowd_damage_feedback . is_empty ( ) or _critical_death . has_pending ( )
 var effects_started = Time . get_ticks_usec ( ) if has_crowd_art or _dense_battle_frame ( ) else 0
 var art_deadline = effects_started + CROWD_ART_BUDGET_USEC if has_crowd_art else 0
 for handle : int in _combat_audio_pending :
  _play_combat_sound ( handle )
 _combat_audio_pending . clear ( )
 if _crowd_critical_pending :
  _crowd_critical_pending = false
  _critical_effect . play ( 2 , false , true )
  _critical_effect . show ( )
 _critical_death . flush ( current_scene , art_deadline )
 if not world . pending_control_art . is_empty ( ) : world . flush_control_art ( art_deadline )
 if not world . pending_drop_art . is_empty ( ) : world . flush_drop_art ( art_deadline )
 for index in mini ( _crowd_damage_feedback . size ( ) , CROWD_FEEDBACK_PER_FRAME ) :
  var feedback : Array = _crowd_damage_feedback . pop_front ( )
  _add_damage_marker ( feedback [ 0 ] , feedback [ 1 ] , feedback [ 2 ] , feedback [ 3 ] , feedback [ 4 ] )
  if Time . get_ticks_usec ( ) >= art_deadline : break
 if effects_started > 0 and _trace_battle_frames : _battle_timing . frame_fx ( Time . get_ticks_usec ( ) - effects_started )
 if _prologue == null or not _prologue . active :
  if _crowd_damage_feedback . is_empty ( ) and world . pending_control_art . is_empty ( ) and world . pending_drop_art . is_empty ( ) : set_process ( false )
  return
 if _prologue_commit_delay > 0.0 :
  _prologue_commit_delay -= delta
  return
 var status = _prologue . advance ( delta )
 _update_prologue_view ( )
 if status == LegacyPrologue . DIALOGUE : _resume_story ( )
 if status == LegacyPrologue . COMPLETE : _complete_prologue ( )
func _queue_critical_death ( fighter : CombatFighter , pose : Vector2i , height : float , velocity : Vector2 ) -> void :
 _critical_death . enqueue ( fighter , pose , height , velocity )
 set_process ( true )
func _physics_process ( delta : float ) -> void :
 if _initializing or _preparing_room :
  return
 _update_physics_step_limit ( )
 if _critical_effect . visible : _critical_effect . advance ( 1.0 )
 if is_instance_valid ( _revive_effect ) : _revive_effect . advance ( 1.0 )
 var tick_started = Time . get_ticks_usec ( )
 var world_usec = 0
 var content_usec = 0
 var texture_usec = 0
 var opening_profile : Variant = null
 var trace_dense = _dense_battle_frame ( )
 if not menu_open :
  var direction = Vector2 . ZERO
  if not is_instance_valid ( _training_guide ) and not is_instance_valid ( _menu_guide ) and not saves . state . has ( "soul_guide_step" ) :
   direction = controls . direction
   var keyboard = Vector2 ( float ( Input . is_physical_key_pressed ( KEY_D ) ) - float ( Input . is_physical_key_pressed ( KEY_A ) ) , float ( Input . is_physical_key_pressed ( KEY_S ) ) - float ( Input . is_physical_key_pressed ( KEY_W ) ) )
   if keyboard != Vector2 . ZERO :
    direction = keyboard . normalized ( )
   if direction == Vector2 . ZERO and navigation_target . x >= 0 :
    var difference = navigation_target - hero . position
    if difference . length ( ) < QUEST_ARRIVAL_DISTANCE :
     navigation_target = Vector2 ( -1 , -1 )
    else :
     direction = difference . normalized ( )
   elif direction != Vector2 . ZERO :
    navigation_target = Vector2 ( -1 , -1 )
  var content_before = int ( content . loading_totals . content_usec )
  var textures_before = int ( content . loading_totals . texture_usec )
  var world_started = Time . get_ticks_usec ( )
  if world . ticks - world . room_start_tick < 40 and not active_stage . is_empty ( ) and OS . has_feature ( "android" ) :
   opening_profile = { "start_usec" : world_started }
  world . camera_center = camera . position
  world . set_camera_view ( GameDisplay . view_rect ( get_viewport ( ) ) . size , camera . zoom )
  world . ui_busy = menu_open or ( overlay != null and is_instance_valid ( overlay ) )
  world . tick ( direction , opening_profile , trace_dense )
  world_usec = Time . get_ticks_usec ( ) - world_started
  if not world . pending_control_art . is_empty ( ) or not world . pending_drop_art . is_empty ( ) : set_process ( true )
  content_usec = int ( content . loading_totals . content_usec ) - content_before
  texture_usec = int ( content . loading_totals . texture_usec ) - textures_before
  if world . god_fight_timed_out ( ) : _show_god_fight_timeout ( )
  elif hud_tick % HUD_REFRESH_TICKS == 0 :
   _process_scripts . call_deferred ( )
 elif overlay is LegacySettlement or world . god_fight_timed_out ( ) :
  world . advance_settlement_art ( )
 _tick_stage_exit ( )
 var camera_target = _hero_camera_target ( )
 if _prologue . follow_id < 0 and camera . position != camera_target : camera . position = camera_target
 var offset = _camera_shake ( )
 if camera . offset != offset :
  var starting_shake = camera . offset == Vector2 . ZERO and offset != Vector2 . ZERO
  camera . offset = offset
  if starting_shake :
   print ( "DSXY_CAMERA_SHAKE_RENDER " + JSON . stringify ( { "tick" : world . ticks , "x" : camera . offset . x , "y" : camera . offset . y } ) )
 _update_victory_view ( )
 hud_tick += 1
 var hud_started = Time . get_ticks_usec ( )
 if hud_tick % HUD_REFRESH_TICKS == 0 :
  _update_balance ( )
 legacy_hud . refresh_skill_state ( world )
 var activity_ticks = maxi ( world . money_ticks , world . god_fight_ticks )
 if activity_ticks >= 0 : legacy_hud . refresh_activity_clock ( activity_ticks )
 if saves . state . has ( "soul_guide_step" ) : _sync_soul_guide ( )
 var hud_usec = Time . get_ticks_usec ( ) - hud_started
 if notice_time > 0 :
  notice_time -= delta
  if notice_time <= 0 :
   notice_label . text = ""
 if not menu_open and not active_stage . is_empty ( ) :
  var callback_usec = Time . get_ticks_usec ( ) - tick_started
  if trace_dense : _battle_timing . frame_step ( world . ticks , world_usec , callback_usec , world . dense_tick_sections_usec )
  _battle_timing . observe ( world , world_usec , hud_usec , callback_usec ,
   content_usec , texture_usec , content )
 if opening_profile != null and ( world_usec >= 50000 or opening_profile . has ( "melee_hit" ) ) :
  opening_profile . merge ( { "scene" : world . scene_id , "tick" : world . ticks , "world_usec" : world_usec ,
   "content_usec" : content_usec , "texture_usec" : texture_usec , "log_usec" : Time . get_ticks_usec ( ) } )
  var prefix = "DSXY_OPENING_SLOW " if world_usec >= 50000 else "DSXY_OPENING_HIT "
  print ( prefix + JSON . stringify ( opening_profile ) )
func _screen_zoom ( ) -> float :
 var available = map_view . pixel_size
 if available . x <= 0.0 or available . y <= 0.0 : return 1.0
 var view = GameDisplay . view_rect ( get_viewport ( ) ) . size
 var margin = Vector2 . ZERO if map_view . artwork_path . is_empty ( ) else LegacyMap . ART_MARGIN * 2.0 - Vector2 ( 16 , 16 )
 var ratios = view / ( available + margin )
 return maxf ( 1.0 , maxf ( ratios . x , ratios . y ) )
func _camera_half_extent ( ) -> Vector2 :
 return GameDisplay . view_rect ( get_viewport ( ) ) . size * 0.5 / _screen_zoom ( )
func _camera_shake ( ) -> Vector2 :
 var shake = Vector2 ( world . camera_shake_offset )
 if map_view . artwork_path . is_empty ( ) : return shake
 var half = _camera_half_extent ( )
 var lower = half - camera . position - LegacyMap . ART_MARGIN
 var upper = map_view . pixel_size + LegacyMap . ART_MARGIN - half - camera . position
 return shake . clamp ( lower , upper )
func _layout_screen ( ) -> void :
 GameDisplay . fit_interface ( ui_root )
 var view = GameDisplay . visible_in ( ui_root )
 _critical_effect . position = GameDisplay . view_rect ( get_viewport ( ) ) . get_center ( )
 _prologue_cover . position = view . position
 _prologue_cover . size = view . size
 if is_instance_valid ( _screen_input_block ) :
  _screen_input_block . position = view . position
  _screen_input_block . size = view . size
 camera . zoom = Vector2 . ONE * _screen_zoom ( ) * _victory_view . x
 if is_instance_valid ( hero ) : _place_room_camera ( )
func _hero_camera_target ( ) -> Vector2 :
 var half = _camera_half_extent ( ) . min ( map_view . pixel_size * 0.5 )
 var y = half . y if world . scene_id in ScriptService . TRAINING_GUIDES else hero . position . y - 200.0
 return Vector2 ( hero . position . x , y ) . clamp ( half , map_view . pixel_size - half )
func _place_room_camera ( ) -> void :
 camera . zoom = Vector2 . ONE * _screen_zoom ( ) * _victory_view . x
 camera . position = _hero_camera_target ( )
 camera . offset = _camera_shake ( )
 hero . reset_physics_interpolation ( )
 camera . reset_physics_interpolation ( )
 camera . force_update_scroll ( )
func _update_victory_view ( ) -> void :
 var view = BattleVisualRules . victory_view ( world . victory_ticks )
 if view != _victory_view :
  var changed_phase = view == BattleVisualRules . NORMAL_VIEW or _victory_view == BattleVisualRules . NORMAL_VIEW or ( _victory_view . y == 0.0 and view . y > 0.0 )
  camera . zoom = Vector2 . ONE * _screen_zoom ( ) * view . x
  world . self_modulate = Color ( view . y , view . y , view . y )
  _victory_cover . color = Color ( 1 , 1 , 1 , view . z )
  _victory_cover . visible = view . z > 0.0
  _victory_view = view
  if changed_phase :
   print ( "DSXY_VICTORY_VIEW " + JSON . stringify ( { "scene" : world . scene_id , "remaining" : world . victory_ticks ,
    "zoom" : camera . zoom . x , "tone" : world . self_modulate . r , "cover" : _victory_cover . color . a ,
    "animation_step" : BattleVisualRules . victory_animation_step ( world . victory_ticks ) } ) )
 if _victory_cover . visible :
  _victory_cover . size = GameDisplay . view_rect ( get_viewport ( ) ) . size / camera . zoom + Vector2 ( 2 , 2 )
  _victory_cover . position = camera . get_screen_center_position ( ) - _victory_cover . size * 0.5
func _attack ( action : int ) -> void :
 if menu_open or _preparing_room :
  return
 var key = int ( { 15 : 0 , 33 : 1 , 12 : 9 } . get ( action , 0 ) )
 world . press_key ( key )
 world . release_key ( key )
func _update_balance ( ) -> void :
 legacy_hud . refresh ( saves . state , hero . stats , int ( world . scene . flags ) != 4 )
 legacy_hud . refresh_activity_clock ( maxi ( world . money_ticks , world . god_fight_ticks ) )
 if is_instance_valid ( world_map_view ) : world_map_view . refresh_rewards ( saves . state )
func _on_power_changed ( delta : int , anchor : Control ) -> void :
 # 飘字固定生成在 1280x720 画布正中心（更醒目）；保留 anchor 参数仅为信号签名兼容，不再作为定位依据。
 if _fight_fx_root == null :
  return
 var center_global : Vector2 = _fight_fx_root . get_global_transform_with_canvas ( ) * ( _fight_fx_root . size * 0.5 )
 LegacyFightChangeNumber . spawn ( _fight_fx_root , center_global , delta )
 # 音效：上升复用升级音 LEVEL_UP；下降复用打击音 IMPACT；_play_combat_sound 内部尊重 settings.sound 开关，复音 4 不卡声。
 if delta > 0 :
  _play_combat_sound ( LegacyFeedback . LEVEL_UP )
 elif delta < 0 :
  _play_combat_sound ( LegacyFeedback . IMPACT )
func _notice ( message : String ) -> void :
 _quest_notice_before = { }
 notice_label . text = message
 notice_time = 4.0
 print ( "DSXY_NOTICE " + message )
func _close_panel ( ) -> void :
 if _stage_preview_id >= 0 and not _preparing_room :
  content . cancel_atlas_prefetch ( )
  _stage_preview_id = -1
  _stage_preview_pending = false
  _stage_preview_art . clear ( )
 world . visible = current_scene != 2
 if is_instance_valid ( purchase_popup ) :
  purchase_popup . hide ( )
  purchase_popup . queue_free ( )
  purchase_popup = null
 if is_instance_valid ( overlay ) :
  overlay . hide ( )
  overlay . queue_free ( )
  overlay = null
 menu_open = is_instance_valid ( world_map_view )
 controls . enabled = not menu_open and not is_instance_valid ( _menu_guide )
func _legacy_panel ( form_id : int ) -> LegacyForm :
 _close_panel ( )
 menu_open = true
 controls . reset ( )
 controls . enabled = false
 overlay = Control . new ( )
 overlay . size = Vector2 ( 1280 , 720 )
 overlay . mouse_filter = Control . MOUSE_FILTER_STOP
 overlay . z_index = 100
 ui_root . add_child ( overlay )
 _screen_input_block = Control . new ( )
 var view = GameDisplay . visible_in ( overlay )
 _screen_input_block . position = view . position
 _screen_input_block . size = view . size
 _screen_input_block . mouse_filter = Control . MOUSE_FILTER_STOP
 overlay . add_child ( _screen_input_block , false , Node . INTERNAL_MODE_FRONT )
 var form = LegacyForm . new ( )
 form . configure ( content , form_id )
 overlay . add_child ( form )
 return form
func _item_icon ( parent : Node , table : int , item : int , point : Vector2 ) -> LegacyActor :
 var column : int = { 1 : 4 , 2 : 7 , 6 : 11 , 14 : 2 } . get ( table , -1 )
 if column < 0 : return null
 var reference : Array = content . row ( table , item ) . values [ column ]
 if int ( reference [ 0 ] ) < 0 : return null
 var icon = LegacyActor . new ( )
 icon . configure ( content , int ( reference [ 0 ] ) )
 icon . show_sequence ( int ( reference [ 1 ] ) , 0 )
 EquipmentIconStyle . apply ( icon , content , table , item )
 icon . position = point
 icon . z_index = 20
 parent . add_child ( icon )
 return icon
func _show_coins_gift ( return_action : Callable = Callable ( ) ) -> void :
 if not return_action . is_valid ( ) :
  _show_coin_gift_entry ( )
  return
 var offer_id = PurchaseService . COIN_GIFT
 var form = _legacy_panel ( 83 )
 form . add_original_backdrop ( )
 ProfilePageSkin . page_heading ( form , 1 , "铜钱礼包" , Rect2 ( 471 , 152 , 338 , 58 ) , 32 )
 var close : Callable = _close_panel if not return_action . is_valid ( ) else return_action
 form . button ( 2 , close )
 ProfilePageSkin . skin_button ( form . button ( 12 , func ( ) : _buy ( offer_id ) ) , "兑换礼包" , true )
 form . label ( 14 , "%d 元宝" % purchases . unit_price ( offer_id ) , 20 , HORIZONTAL_ALIGNMENT_CENTER ) . add_theme_color_override ( "font_color" , ProfilePageSkin . GOLD )
 var rewards = purchases . rewards_for ( offer_id , int ( saves . state . hero ) )
 var reward_cell = form . block ( 3 )
 var pitch = form . block ( 4 ) . position . x - reward_cell . position . x
 var row_width = reward_cell . size . x + pitch * maxi ( 0 , rewards . size ( ) - 1 )
 var row_origin = Vector2 ( form . block ( 1 ) . get_center ( ) . x - row_width * 0.5 , 268 )
 for index in rewards . size ( ) :
  var reward : Dictionary = rewards [ index ]
  var quality = form . item_quality ( int ( reward . table ) , int ( reward . item ) )
  var cell_origin = row_origin + Vector2 ( pitch * index , 0 )
  var offset = cell_origin - reward_cell . position
  ProfilePageSkin . inset ( form , Rect2 ( cell_origin - Vector2 ( 10 , 12 ) , Vector2 ( reward_cell . size . x + 20 , 132 ) ) , 2 )
  form . image ( 3 , false , quality ) . position += offset
  _item_icon ( form , int ( reward . table ) , int ( reward . item ) , cell_origin + reward_cell . size * 0.5 )
  if quality in [ 4 , 5 ] : form . image ( 5 if quality == 4 else 6 , true ) . position += offset
  var quantity = form . label ( 7 , str ( reward . quantity ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
  quantity . position += offset
  quantity . z_index = 25
  var reward_name = form . label ( 8 , str ( reward . name ) , 20 , HORIZONTAL_ALIGNMENT_CENTER )
  reward_name . position += offset
  reward_name . add_theme_color_override ( "font_color" , LegacySundryWiki . QUALITY_COLORS [ quality ] )
func _coin_gift_summary ( offer_id : String ) -> String :
 var rewards = purchases . rewards_for ( offer_id , int ( saves . state . hero ) )
 var coins = 0
 var ingots = 0
 var xp = 0
 var others : PackedStringArray = [ ]
 for reward in rewards :
  match str ( reward . kind ) :
   "coins" : coins += int ( reward . quantity )
   "ingots" : ingots += int ( reward . quantity )
   "xp" : xp += int ( reward . quantity )
   _ : others . append ( "%s × %d" % [ str ( reward . name ) , int ( reward . quantity ) ] )
 var parts : PackedStringArray = [ ]
 if coins > 0 : parts . append ( "铜钱 +%d" % coins )
 if ingots > 0 : parts . append ( "元宝 +%d" % ingots )
 if xp > 0 : parts . append ( "经验 +%d" % xp )
 if not others . is_empty ( ) : parts . append ( "    " . join ( others ) )
 return "    " . join ( parts ) if not parts . is_empty ( ) else "礼包内容"
func _show_coin_gift_entry ( ) -> void :
 var offer_id = PurchaseService . COIN_GIFT
 _legacy_panel ( 61 ) . queue_free ( )
 var prompt = LegacyConfirmation . new ( )
 prompt . name = "CoinGiftEntryPrompt"
 prompt . open_coin_gift_intro ( content , purchases . unit_price ( offer_id ) , _coin_gift_summary ( offer_id ) )
 overlay . add_child ( prompt )
 prompt . confirmed . connect ( _show_coin_gift_quantity_prompt )
 prompt . cancelled . connect ( _close_panel )
func _show_coin_gift_quantity_prompt ( ) -> void :
 if not is_instance_valid ( overlay ) : return
 var offer_id = PurchaseService . COIN_GIFT
 var prompt = LegacyConfirmation . new ( )
 prompt . name = "CoinGiftQuantityPrompt"
 prompt . open_shop_quantity ( content , "购买铜钱礼包" , { "currency" : "ingots" , "amount" : purchases . unit_price ( offer_id ) } ,
  1 , "个礼包" , "每份：" + _coin_gift_summary ( offer_id ) , int ( saves . state . get ( "ingots" , 0 ) ) )
 overlay . add_child ( prompt )
 prompt . confirmed . connect ( func ( ) :
  var quantity = prompt . purchase_quantity
  if quantity < 1 : return
  _close_panel ( )
  _buy ( offer_id , quantity ) )
 prompt . cancelled . connect ( _close_panel )
func _show_ingots_gift ( ) -> void :
 if not RewardBoostRules . WELFARE_YUANBAO_GRANT_ENABLED : return
 _legacy_panel ( 61 ) . queue_free ( )
 var prompt = LegacyConfirmation . new ( )
 prompt . name = "YuanbaoGrantPrompt"
 prompt . open_yuanbao_grant ( content , RewardBoostRules . WELFARE_YUANBAO_MAX_GRANT , int ( saves . state . get ( "ingots" , 0 ) ) )
 overlay . add_child ( prompt )
 prompt . confirmed . connect ( func ( ) :
  var amount = prompt . grant_amount
  if amount < 1 : return
  _close_panel ( )
  _grant_welfare_yuanbao_amount ( amount ) )
 prompt . cancelled . connect ( _close_panel )
func _grant_welfare_yuanbao_amount ( amount : int ) -> void :
 if saves is TrialSaveStore : return
 var next = saves . state . duplicate ( true )
 var result = RewardBoostRules . grant_welfare_yuanbao ( next , amount )
 if not bool ( result . get ( "ok" , false ) ) :
  _show_popup ( str ( result . get ( "message" , "领取失败。" ) ) )
  return
 if not saves . commit ( _position_checkpoint ( next ) ) :
  _show_popup ( saves . last_error )
  return
 world . profile = saves . state
 _update_balance ( )
 _play_combat_sound ( LegacyFeedback . CURRENCY )
 _show_popup ( "元宝到账：+%d元宝" % int ( result . amount ) )
 print ( "DSXY_WELFARE_YUANBAO_GRANT " + JSON . stringify ( { "amount" : int ( result . amount ) ,
  "balance" : int ( result . balance ) , "unlimited" : true , "revision" : saves . revision } ) )
func _show_shop ( ) -> LegacyStore :
 _legacy_panel ( 42 ) . queue_free ( )
 var store = LegacyStore . new ( )
 store . open ( content , saves . state , purchases )
 store . closed . connect ( _close_panel )
 store . purchase_requested . connect ( _buy_from_store . bind ( store ) )
 overlay . add_child ( store )
 return store
func _buy_from_store ( offer : String , preview_seed : int , quantity : int , store : LegacyStore ) -> void :
 if not is_instance_valid ( overlay ) or store . get_parent ( ) != overlay or is_instance_valid ( store . receipt ) or is_instance_valid ( purchase_popup ) : return
 var result = _commit_purchase ( offer , preview_seed , quantity )
 if result . ok : store . present_purchase ( saves . state , _purchase_experience_text ( result ) )
 else : _show_popup ( str ( result . message ) )
func _buy ( id : String , quantity : int = 1 ) -> void :
 if is_instance_valid ( purchase_popup ) : return
 var result = _commit_purchase ( id , -1 , quantity )
 var strings : Dictionary = content . read_json ( "ui/strings.json" )
 _show_popup ( str ( strings . GT_PUCHASESUCCESS ) + _purchase_experience_text ( result ) if result . ok else str ( result . message ) )
func _purchase_experience_text ( result : Dictionary ) -> String :
 var experience = int ( result . get ( "experience_gained" , 0 ) )
 if experience <= 0 : return ""
 var levels = int ( result . get ( "levels_gained" , 0 ) )
 return "\n获得经验 %d%s" % [ experience , "，升至 %d 级" % int ( saves . state . level ) if levels > 0 else "" ]
func _commit_purchase ( id : String , preview_seed : int = -1 , quantity : int = 1 ) -> Dictionary :
 session_transaction += 1
 var transaction_id = "%d-%d-%d" % [ Time . get_unix_time_from_system ( ) , Time . get_ticks_usec ( ) , session_transaction ]
 var result = purchases . buy ( id , transaction_id , preview_seed , func ( next : Dictionary ) :
  var stats = CombatRules . hero_stats ( content , next )
  var missing_hp = int ( hero . stats . max_hp ) - int ( hero . stats . hp )
  var missing_resource = int ( hero . stats . max_resource ) - int ( hero . stats . resource )
  var hp = 0 if hero . dead else maxi ( 1 , int ( stats . max_hp ) - missing_hp )
  _position_checkpoint ( next , [ ] , hp )
  next . combat . fighters [ 0 ] . resource = maxi ( 0 , int ( stats . max_resource ) - missing_resource ) , quantity )
 _update_balance ( )
 _refresh_hero_stats ( )
 if overlay is LegacySettlement : overlay . profile = saves . state
 if is_instance_valid ( overlay ) :
  for child in overlay . get_children ( ) :
   if child is LegacyInventory : child . refresh ( saves . state )
 if result . ok and not result . get ( "duplicate" , false ) :
  _play_reward_sounds ( result . rewards , id , int ( result . levels_gained ) )
 print ( "DSXY_PURCHASE " + JSON . stringify ( { "id" : id , "quantity" : quantity , "ok" : result . ok , "revision" : saves . revision } ) )
 return result
func _show_popup ( message : String ) -> void :
 if is_instance_valid ( purchase_popup ) :
  purchase_popup . hide ( )
  purchase_popup . queue_free ( )
 purchase_popup = LegacyPopup . new ( )
 purchase_popup . open ( message )
 purchase_popup . z_index = 600
 ui_root . add_child ( purchase_popup )
 print ( "DSXY_POPUP " + message )
func _show_inventory ( location : String = "bag" ) -> LegacyInventory :
 if _block_rush_equipment ( ) : return null
 _legacy_panel ( 10 ) . queue_free ( )
 world . hide ( )
 var inventory = LegacyInventory . new ( )
 inventory . resolve_lesson = is_instance_valid ( _menu_guide ) and _menu_guide . guide_id == 14
 inventory . open ( content , saves . state , equipment_service , location )
 overlay . add_child ( inventory )
 inventory . closed . connect ( _close_panel )
 inventory . sound_requested . connect ( _play_ui_sound )
 inventory . profile_changed . connect ( func ( ) :
  _refresh_hero_stats ( )
  _update_balance ( ) )
 return inventory
func _show_skills ( ) -> LegacySkills :
 _legacy_panel ( 16 ) . queue_free ( )
 var skills = LegacySkills . new ( )
 skills . open ( content , saves )
 overlay . add_child ( skills )
 skills . closed . connect ( _close_panel )
 skills . message_requested . connect ( _menu_message )
 skills . profile_changed . connect ( func ( ) :
  _refresh_hero_stats ( )
  _update_balance ( ) )
 return skills
func _show_souls ( ) -> LegacySouls :
 _legacy_panel ( 11 ) . queue_free ( )
 var souls = LegacySouls . new ( )
 souls . lesson = is_instance_valid ( _menu_guide ) and _menu_guide . guide_id == 6
 souls . checkpoint = _soul_position_checkpoint
 souls . open ( content , SoulService . new ( content , saves ) )
 overlay . add_child ( souls )
 souls . closed . connect ( _close_panel )
 souls . message_requested . connect ( _menu_message )
 souls . sound_requested . connect ( _play_ui_sound )
 souls . profile_changed . connect ( func ( ) :
  _refresh_hero_stats ( true )
  _update_balance ( ) )
 return souls
func _soul_position_checkpoint ( next : Dictionary ) -> void :
 var maximum = int ( CombatRules . hero_stats ( content , next ) . max_hp )
 _position_checkpoint ( next , [ ] , mini ( int ( hero . stats . hp ) , maximum ) )
func _menu_message ( message : String ) -> void :
 if is_instance_valid ( _menu_guide ) : _notice ( message )
 else : _show_popup ( message )
func _show_strengthen ( ) -> LegacyStrengthen :
 if _block_rush_equipment ( ) : return null
 _legacy_panel ( 3 ) . queue_free ( )
 var strengthen = LegacyStrengthen . new ( )
 strengthen . lesson_uid = int ( saves . state . get ( "menu_script" , { } ) . get ( "equipment_uid" , -1 ) )
 strengthen . open ( content , saves . state , equipment_service )
 overlay . add_child ( strengthen )
 strengthen . closed . connect ( _close_panel )
 strengthen . message_requested . connect ( _menu_message )
 strengthen . profile_changed . connect ( func ( ) :
  _refresh_hero_stats ( )
  _update_balance ( ) )
 strengthen . sound_requested . connect ( _play_ui_sound )
 strengthen . page_requested . connect ( _show_equipment_page )
 strengthen . action_requested . connect ( func ( action : String , category : int ) :
  if action == "sort" and not strengthen . busy : _sort_inventory ( strengthen , category )
  elif action != "sort" : print ( "DSXY_UI_PENDING strengthen_" + action ) )
 return strengthen
func _show_equipment_page ( page : String ) -> void :
 if page == "strengthen" : _show_strengthen ( )
 elif page == "mount" : _show_inlay ( )
 elif page == "refine" : _show_refine ( )
 elif page == "reforge" : _show_reforge ( )
 else : print ( "DSXY_UI_PENDING " + page )
func _show_reforge ( ) -> LegacyReforge :
 if _block_rush_equipment ( ) : return null
 _legacy_panel ( 3 ) . queue_free ( )
 var page = LegacyReforge . new ( )
 page . open ( content , saves . state , equipment_service )
 page . operation_checkpoint = _soul_position_checkpoint
 overlay . add_child ( page )
 page . closed . connect ( _close_panel )
 page . message_requested . connect ( _menu_message )
 page . profile_changed . connect ( func ( ) :
  _refresh_hero_stats ( true )
  _update_balance ( ) )
 page . sound_requested . connect ( _play_ui_sound )
 page . page_requested . connect ( _show_equipment_page )
 page . action_requested . connect ( func ( action : String , category : int ) :
  if action == "sort" and not page . busy : _sort_inventory ( page , category ) )
 return page
func _show_refine ( ) -> LegacyRefine :
 if _block_rush_equipment ( ) : return null
 _legacy_panel ( 27 ) . queue_free ( )
 var refine = LegacyRefine . new ( )
 refine . lesson_uid = int ( saves . state . get ( "menu_script" , { } ) . get ( "equipment_uid" , -1 ) )
 refine . open ( content , saves . state , equipment_service )
 overlay . add_child ( refine )
 refine . closed . connect ( _close_panel )
 refine . message_requested . connect ( _menu_message )
 refine . profile_changed . connect ( func ( ) :
  _refresh_hero_stats ( )
  _update_balance ( ) )
 refine . sound_requested . connect ( _play_ui_sound )
 refine . page_requested . connect ( _show_equipment_page )
 refine . action_requested . connect ( func ( action : String , category : int ) :
  if action == "sort" and not refine . busy : _sort_inventory ( refine , category ) )
 return refine
func _show_inlay ( ) -> LegacyInlay :
 if _block_rush_equipment ( ) : return null
 _legacy_panel ( 32 ) . queue_free ( )
 var inlay = LegacyInlay . new ( )
 inlay . lesson_uid = int ( saves . state . get ( "menu_script" , { } ) . get ( "equipment_uid" , -1 ) )
 inlay . open ( content , saves . state , equipment_service )
 overlay . add_child ( inlay )
 inlay . closed . connect ( _close_panel )
 inlay . message_requested . connect ( _menu_message )
 inlay . profile_changed . connect ( func ( ) :
  _refresh_hero_stats ( )
  _update_balance ( ) )
 inlay . sound_requested . connect ( _play_ui_sound )
 inlay . page_requested . connect ( _show_equipment_page )
 inlay . action_requested . connect ( func ( action : String , category : int ) :
  if action == "sort" and not inlay . busy : _sort_inventory ( inlay , category ) )
 return inlay
func _block_rush_equipment ( ) -> bool :
 if not BossRushRules . active ( saves . state ) : return false
 _notice ( BossRushRules . LOCK_MESSAGE )
 return true
func _sort_inventory ( page : LegacyForm , category : int ) -> void :
 var result = InventoryService . new ( content , saves ) . sort_package ( category )
 if result . ok : page . refresh ( saves . state )
 else : _show_popup ( result . message )
 print ( "DSXY_INVENTORY_SORT " + JSON . stringify ( { "ok" : result . ok , "category" : category , "changed" : result . get ( "changed" , false ) , "revision" : saves . revision } ) )
func _toggle_equipment ( uid : int ) -> void :
 var result = equipment_service . toggle ( uid )
 _refresh_hero_stats ( )
 _show_inventory ( )
 if not result . ok : _notice ( result . message )
func _show_menu ( ) -> LegacyOptions :
 _legacy_panel ( 38 ) . queue_free ( )
 var options = LegacyOptions . new ( )
 options . open ( content , saves . state , saves is TrialSaveStore )
 overlay . add_child ( options )
 options . closed . connect ( _close_panel )
 options . help_requested . connect ( options . open_help )
 options . layout_requested . connect ( _show_control_layout )
 options . saves_requested . connect ( _show_saves )
 options . exit_requested . connect ( func ( ) :
  if saves is TrialSaveStore : _finish_trial ( )
  elif _save_position ( ) : _exit_application ( )
  else : _notice ( saves . last_error ) )
 options . setting_changed . connect ( func ( key : String , enabled : bool ) :
  var next = saves . state . duplicate ( true )
  next . settings [ key ] = enabled
  if not saves . commit ( next ) :
   _notice ( saves . last_error )
   return
  options . accept_setting ( key , enabled )
  if key == "auto_pickup" : world . profile . settings . auto_pickup = enabled
  if key == "music" : _play_scene_music ( )
  if key == "sound" and not enabled :
   ui_effect . stop ( )
   _interface_button_audio . stop ( )
   _stop_combat_sounds ( )
  if key == "fixed_joystick" : controls . fixed_joystick = enabled )
 return options
func _show_control_layout ( ) -> void :
 _close_panel ( )
 var page = LegacyControlLayout . new ( )
 page . open ( content , saves . state )
 overlay = page
 menu_open = true
 controls . enabled = false
 legacy_hud . reset_combat_input ( )
 world . reset_keys ( )
 page . cancelled . connect ( _show_menu )
 page . saved . connect ( func ( layout : Dictionary ) :
  var next = _position_checkpoint ( saves . state . duplicate ( true ) )
  next . settings . control_layout = layout
  if not saves . commit ( next ) :
   _notice ( saves . last_error )
   return
  legacy_hud . apply_control_layout ( layout )
  controls . apply_layout ( layout )
  _notice ( "按键布局已保存" )
  _show_menu ( ) )
 ui_root . add_child ( page )
func play_interface_button ( ) -> void :
 if bool ( saves . state . settings . get ( "sound" , true ) ) : _interface_button_audio . play ( )
func _play_ui_sound ( handle : int ) -> void :
 var enabled = bool ( saves . state . settings . get ( "sound" , true ) )
 if enabled :
  var stream : AudioStream = COMMON_COMBAT_AUDIO . get ( handle )
  if handle == LegacyFeedback . SOUL_UNLOCK : stream = LegacyFeedback . SOUL_UNLOCK_STREAM
  if stream == null : return
  if ui_effect . stream != stream : ui_effect . stream = stream
  ui_effect . play ( )
 else : ui_effect . stop ( )
 print ( "DSXY_UI_SOUND " + JSON . stringify ( { "handle" : handle , "enabled" : enabled , "playing" : ui_effect . playing } ) )
func _queue_combat_sound ( handle : int ) -> void :
 if bool ( saves . state . settings . get ( "sound" , true ) ) :
  _combat_audio_pending [ handle ] = true
  set_process ( true )
func _prepare_combat_sound ( handle : int ) -> AudioStreamPlayer :
 if not combat_effects . has ( handle ) :
  var stream : AudioStream = COMMON_COMBAT_AUDIO . get ( handle )
  if stream == null :
   var relative : String = "audio/jiesuan.mp3" if handle == 5007 else ""
   if relative . is_empty ( ) :
    var names : Array = content . read_json ( "logic/sound_effects.json" )
    if handle < 0 or handle >= names . size ( ) : return null
    relative = "sound/" + str ( names [ handle ] )
   var path = LegacyLibrary . ROOT + relative
   stream = _room_audio . get ( path )
   if stream == null : stream = load ( path )
  var player = AudioStreamPlayer . new ( )
  player . stream = stream
  player . max_polyphony = 4
  add_child ( player )
  combat_effects [ handle ] = player
 return combat_effects [ handle ]
func _play_combat_sound ( handle : int ) -> void :
 if not bool ( saves . state . settings . get ( "sound" , true ) ) : return
 var player = _prepare_combat_sound ( handle )
 if player == null : return
 player . play ( )
 if OS . has_feature ( "android" ) and not _combat_audio_reported . has ( handle ) :
  _combat_audio_reported [ handle ] = true
  var active : AudioStreamPlayer = combat_effects [ handle ]
  print ( "DSXY_COMBAT_AUDIO " + JSON . stringify ( { "handle" : handle , "path" : active . stream . resource_path ,
   "playing" : active . playing , "scene" : current_scene , "tick" : world . ticks } ) )
func _stop_combat_sounds ( ) -> void :
 _combat_audio_pending . clear ( )
 _combat_audio_reported . clear ( )
 for player in combat_effects . values ( ) : player . stop ( )
func _play_reward_sounds ( rewards : Array , source : String , levels_gained : int = 0 ) -> void :
 var handles = LegacyFeedback . reward_cues ( content , rewards , levels_gained )
 for handle in handles : _play_combat_sound ( handle )
 print ( "DSXY_REWARD_AUDIO " + JSON . stringify ( { "source" : source , "handles" : handles ,
  "enabled" : bool ( saves . state . settings . get ( "sound" , true ) ) } ) )
func _keep_prepared_audio ( art : Dictionary ) -> void :
 _room_audio . clear ( )
 for path in art :
  if art [ path ] is AudioStream : _room_audio [ path ] = art [ path ]
func release_audio ( ) -> void :
 music . stop ( )
 music . stream = null
 ui_effect . stop ( )
 ui_effect . stream = null
 _interface_button_audio . stop ( )
 for player in combat_effects . values ( ) :
  player . stop ( )
  player . stream = null
func _show_saves ( ) -> void :
 if saves is TrialSaveStore :
  _finish_trial ( )
  return
 if not _save_position ( ) :
  _notice ( saves . last_error )
  return
 if profile_browser_requested . has_connections ( ) :
  controls . reset ( )
  profile_browser_requested . emit ( )
  return
 _legacy_panel ( 7 ) . queue_free ( )
 save_page = LegacySavePage . new ( )
 save_page . open ( content , saves )
 overlay . add_child ( save_page )
 save_page . closed . connect ( _show_menu )
 save_page . profile_requested . connect ( func ( store : SaveStore ) : _apply_profile ( store , false ) )
 save_page . profile_imported . connect ( func ( store : SaveStore ) :
  if store == saves : _apply_profile ( store , true ) )
func _begin_trial ( hero_id : int ) -> void :
 if saves is TrialSaveStore or not is_instance_valid ( save_page ) : return
 var trial = ProfileService . trial ( content , hero_id )
 if trial . is_empty ( ) : return
 if not _save_position ( ) :
  save_page . hero_select . show_message ( saves . last_error )
  return
 trial . settings = saves . state . settings . duplicate ( true )
 trial_return_store = saves
 trial_return_overlay = overlay
 trial_return_page = save_page
 overlay . hide ( )
 overlay = null
 save_page = null
 _apply_profile ( TrialSaveStore . new ( trial ) , false )
 print ( "DSXY_HERO_TRIAL started=%d persistent_slot=%s" % [ hero_id , trial_return_store . directory . get_file ( ) ] )
func _finish_trial ( ) -> void :
 if not saves is TrialSaveStore : return
 if trial_return_store == null :
  trial_exit_requested . emit ( )
  return
 _close_panel ( )
 _apply_profile ( trial_return_store , true )
 overlay = trial_return_overlay
 save_page = trial_return_page
 overlay . show ( )
 menu_open = true
 controls . enabled = false
 trial_return_store = null
 trial_return_overlay = null
 trial_return_page = null
 print ( "DSXY_HERO_TRIAL restored=%d" % int ( saves . state . hero ) )
func _apply_profile ( store : SaveStore , keep_page : bool ) -> void :
 _reset_stage_exit ( )
 _critical_death . clear ( )
 _clear_training_guide ( )
 _clear_soul_guide ( )
 _clear_menu_guide ( )
 controls . reset ( )
 _crowd_damage_feedback . clear ( )
 _crowd_critical_pending = false
 _stop_combat_sounds ( )
 _critical_effect . hide ( )
 if not keep_page : _close_panel ( )
 saves = store
 purchases = PurchaseService . new ( content , saves )
 equipment_service = EquipmentService . new ( content , saves )
 current_scene = int ( saves . state . get ( "scene_id" , 1 ) )
 current_map = int ( saves . state . map_id )
 active_stage = saves . state . get ( "active_stage" , { } )
 script_service . bind_scene ( current_scene )
 world . load_room ( content , current_scene , saves . state , Vector2 ( saves . state . position [ 0 ] , saves . state . position [ 1 ] ) )
 world . set_camera_view ( GameDisplay . view_rect ( get_viewport ( ) ) . size , Vector2 . ONE * _screen_zoom ( ) )
 world . restore ( saves . state . get ( "combat" , { } ) )
 world . batched_control_art = OS . has_feature ( "android" )
 hero = world . hero
 _migrate_legacy_pending_xp ( )
 navigation_target = Vector2 ( -1 , -1 )
 _place_room_camera ( )
 _update_victory_view ( )
 story_active = false
 if is_instance_valid ( world_map_view ) :
  world_map_view . hide ( )
  world_map_view . queue_free ( )
  world_map_view = null
 controls . fixed_joystick = bool ( saves . state . settings . get ( "fixed_joystick" , true ) )
 controls . apply_layout ( saves . state . settings . get ( "control_layout" , { } ) )
 _update_balance ( )
 _hud_ready = true
 _flush_migration_refresh ( )
 _update_primary_view ( )
 _restore_prologue ( )
 _play_scene_music ( )
 if not keep_page : _resume_story . call_deferred ( )
 print ( "DSXY_SAVE_APPLIED hero=%d revision=%d scene=%d" % [ int ( saves . state . hero ) , saves . revision , current_scene ] )
func _show_help ( ) -> void :
 _show_menu ( ) . open_help ( )
func _save_position ( ) -> bool :
 if saves . state . is_empty ( ) :
  return false
 return saves . commit ( _position_checkpoint ( saves . state . duplicate ( true ) ) )
func _position_checkpoint ( next_state : Dictionary , excluded_drops : Array = [ ] , hero_hp : int = -1 ) -> Dictionary :
 _checkpoint_daily ( next_state )
 next_state . map_id = current_map
 next_state . scene_id = current_scene
 next_state . position = [ hero . position . x , hero . position . y ]
 next_state . active_stage = active_stage
 next_state . combat = world . snapshot ( excluded_drops , hero_hp )
 return next_state
func _patch_combat_hero_hp ( combat : Dictionary , hp : int ) -> void :
 if combat . is_empty ( ) : return
 var hero_id = world . hero . editor_id if is_instance_valid ( world . hero ) else -1
 for record in combat . get ( "fighters" , [ ] ) :
  if int ( record . get ( "id" , -1 ) ) == hero_id :
   record . hp = hp
   return
func _checkpoint_daily ( next : Dictionary ) -> void :
 if saves is TrialSaveStore : return
 var previous : Dictionary = next . get ( "combat" , { } )
 DailyQuestRules . merge_kills ( next , world . daily_kills , previous . get ( "daily_kills" , { } ) if int ( previous . get ( "scene" , -1 ) ) == world . scene_id else { } , SigninRules . local_day ( ) )
 if not next . has ( "combat" ) : next . combat = { }
 next . combat = next . combat . duplicate ( true )
 next . combat . scene = world . scene_id
 next . combat . daily_kills = world . daily_kills . duplicate ( )
func _claim_ground_drops ( candidates : Array ) -> Array :
 var next = saves . state . duplicate ( true )
 var accepted : Array = [ ]
 var rewards : Array = [ ]
 var hp = int ( hero . stats . hp )
 var bag_full = false
 var pickup_sounds : Dictionary = { }
 var healing = 0
 for node in candidates :
  var item : Dictionary = node . drop
  match str ( item . kind ) :
   GroundLootRules . COINS :
    next . coins = int ( next . coins ) + int ( item . amount )
    pickup_sounds [ 5003 ] = true
   GroundLootRules . HEAL :
    var maximum = int ( hero . stats . max_hp )
    var amount = maximum * int ( item . amount ) / 100
    hp = mini ( maximum , hp + amount )
    healing += amount
   GroundLootRules . GOOD :
    var reward = QuestRules . reward ( content , int ( item . table ) , int ( item . item ) )
    InventoryService . migrate ( content , next )
    if not InventoryService . can_pick_up ( content , next , reward ) :
     bag_full = true
     continue
    PurchaseService . grant ( next , [ reward ] , content , int ( item . seed ) )
    pickup_sounds [ 5005 ] = true
  accepted . append ( node )
  rewards . append ( item )
 if bag_full :
  hero . loot_pickup_wait = 100
  _notice ( "背包已满，物品留在地面" )
 if accepted . is_empty ( ) :
  return [ ]
 var gained = Progression . settle ( content , next )
 if active_stage . get ( "kind" ) == MoneyStageRules . KIND :
  next . money_coins = int ( next . get ( "money_coins" , 0 ) ) + int ( next . coins ) - int ( saves . state . coins )
 var full_heal = gained > 0 and not hero . dead
 var snapshot_hp = hp
 if full_heal :
  snapshot_hp = int ( CombatRules . hero_stats ( content , next ) . max_hp )
 var started = Time . get_ticks_usec ( )
 if not saves . commit ( _position_checkpoint ( next , accepted , snapshot_hp ) ) :
  _notice ( saves . last_error )
  return [ ]
 var commit_usec = Time . get_ticks_usec ( ) - started
 hero . stats . hp = snapshot_hp
 hero . queue_redraw ( )
 world . profile = saves . state
 if gained > 0 : _refresh_hero_stats ( false , full_heal )
 _update_balance ( )
 for handle in pickup_sounds : _play_combat_sound ( int ( handle ) )
 if healing > 0 : world . show_heal_feedback ( hero , healing , true )
 print ( "DSXY_GROUND_PICKUP " + JSON . stringify ( { "scene" : current_scene , "items" : rewards , "revision" : saves . revision ,
  "heal_number" : healing , "hp" : hp , "commit_usec" : commit_usec } ) )
 return accepted
func _refresh_hero_stats ( keep_current_hp : bool = false , full_heal : bool = false ) -> void :
 var current_hp = int ( hero . stats . hp )
 var missing_hp = int ( hero . stats . max_hp ) - current_hp
 var missing_resource = int ( hero . stats . max_resource ) - int ( hero . stats . resource )
 var previous_recovery : Array = hero . stats . recovery_effects
 hero . stats = CombatRules . hero_stats ( content , saves . state )
 if hero . dead : hero . stats . hp = 0
 elif full_heal : hero . stats . hp = int ( hero . stats . max_hp )
 elif keep_current_hp : hero . stats . hp = mini ( current_hp , int ( hero . stats . max_hp ) )
 else : hero . stats . hp = maxi ( 1 , int ( hero . stats . max_hp ) - missing_hp )
 hero . stats . resource = maxi ( 0 , int ( hero . stats . max_resource ) - missing_resource )
 hero . refresh_gear_recovery ( previous_recovery )
 if not world . soul_active ( ) : hero . apply_equipment ( saves . state )
 world . profile = saves . state
## 击杀经验即时入账：信号触发即把该次经验并入角色状态、结算跨级/技能点，并立刻刷新 HUD 经验条/等级/战力与血量。
func _on_experience_earned ( amount : int ) -> void :
 if amount <= 0 or saves . state . is_empty ( ) : return
 var result = XpFlowRules . apply_earned ( content , saves . state , amount )
 world . profile = saves . state
 var leveled : bool = int ( result . levels ) > 0
 var full_heal = leveled and not hero . dead
 _refresh_hero_stats ( false , full_heal )
 _update_balance ( )
 if leveled : _play_combat_sound ( LegacyFeedback . LEVEL_UP )
## 旧存档遗留 pending_xp 一次性幂等迁移：并入后清除键并落盘；重复加载/二次调用不会重复加经验。
func _migrate_legacy_pending_xp ( ) -> void :
 if saves is TrialSaveStore : return
 if not saves . state . has ( "pending_xp" ) : return
 var result = XpFlowRules . migrate_pending_xp ( content , saves . state )
 _migrate_leveled = int ( result . levels ) > 0
 if _hud_ready and is_instance_valid ( hero ) :
  _flush_migration_refresh ( )
 saves . commit ( saves . state . duplicate ( true ) )
## HUD 就绪后补做迁移升级带来的 hero.stats / 血量 / HUD 刷新；未就绪则等就绪回调再刷。
func _flush_migration_refresh ( ) -> void :
 if not _hud_ready or not is_instance_valid ( hero ) : return
 _refresh_hero_stats ( false , _migrate_leveled and not hero . dead )
 _update_balance ( )
 _migrate_leveled = false
func _show_world_map ( ) -> void :
 if current_scene == 2 :
  _close_panel ( )
 else :
  _open_room ( 2 )
func _update_primary_view ( ) -> void :
 var on_map = current_scene == 2
 world . visible = not on_map
 legacy_hud . visible = not on_map
 controls . visible = not on_map
 if not on_map and int ( world . scene . flags ) == 1 :
  world . refresh_side_quest_icons ( script_service . npc_markers ( saves . state ) )
 if on_map and not is_instance_valid ( world_map_view ) :
  world_map_view = LegacyWorldMap . new ( )
  world_map_view . open ( content , saves . state )
  ui_root . add_child ( world_map_view )
  world_map_view . action_requested . connect ( _on_hud_action )
  world_map_view . region_chosen . connect ( _choose_world_region )
  world_map_view . closed . connect ( _return_to_town )
 elif not on_map and is_instance_valid ( world_map_view ) :
  world_map_view . hide ( )
  world_map_view . queue_free ( )
  world_map_view = null
 menu_open = on_map or is_instance_valid ( overlay )
 controls . enabled = not menu_open
func _choose_world_region ( region : Dictionary ) -> void :
 if QuestRules . status ( saves . state , int ( region . quest_id ) ) == 0 :
  return
 match int ( region . kind ) :
  0 : _show_stages ( int ( region . id ) , true )
  1 :
   var next = saves . state . duplicate ( true )
   next . active_stage = { }
   var entry : Dictionary = region . entry
   if _open_room ( int ( entry . scene ) , Vector2 ( entry . tile [ 0 ] * 32 , entry . tile [ 1 ] * 32 ) , next ) :
    hero . scale . x = 1 if int ( entry . facing ) == 1 else -1
  2 : _start_stage ( content . read_json ( "logic/stages.json" ) . tower )
func _show_stages ( region_id : int = -1 , from_map : bool = false ) -> LegacyStagePicker :
 var catalog : Dictionary = content . read_json ( "logic/stages.json" )
 var selected_region : Dictionary = { }
 if region_id < 0 :
  var best_quest = -1
  for region in catalog . regions :
   for stage in region . stages :
    if QuestRules . stage_open ( saves . state , stage ) and int ( stage . quest_id ) > best_quest :
     best_quest = int ( stage . quest_id )
     selected_region = region
  var route = QuestRules . story_route_quest ( saves . state )
  if route >= 0 :
   for region in catalog . regions :
    if region . stages . any ( func ( stage ) : return int ( stage . quest_id ) == route ) : selected_region = region
 else :
  for region in catalog . regions :
   if int ( region . id ) == region_id : selected_region = region
 if selected_region . is_empty ( ) :
  selected_region = catalog . regions . filter ( func ( region ) : return int ( region . id ) == 1 ) [ 0 ]
 _legacy_panel ( 15 ) . queue_free ( )
 var picker = LegacyStagePicker . new ( )
 picker . open ( content , saves . state , selected_region . stages )
 overlay . add_child ( picker )
 picker . closed . connect ( _show_world_map if from_map else _close_panel )
 picker . stage_chosen . connect ( _start_stage )
 picker . stage_previewed . connect ( _preview_stage )
 picker . settings_changed . connect ( func ( options ) :
  var next = saves . state . duplicate ( true )
  next . settings . stage_options = options . duplicate ( )
  if saves . commit ( next ) :
   picker . profile = saves . state
   world . profile = saves . state
  else :
   if is_instance_valid ( picker . stage_info ) : picker . stage_info . set_options ( StageRules . shared_options ( saves . state ) )
   _notice ( saves . last_error ) )
 picker . stage_info_changed . connect ( _stage_info_guide )
 if from_map and int ( selected_region . id ) == 1 and _first_map_guide_due ( ) :
  _begin_first_map_guide ( )
 return picker
func _stage_info_guide ( opened : bool ) -> void :
 if not _menu_departure_allowed ( 9 , 1 ) : return
 _menu_guide . visible = not opened
 _menu_guide . set_process_input ( not opened )
func _preview_stage ( stage : Dictionary ) -> void :
 if not content . prefetch_enabled : return
 var id = int ( stage . entry_scene )
 if id == _stage_preview_id : return
 content . cancel_atlas_prefetch ( )
 var generation = content . room_request_generation ( )
 _stage_preview_id = id
 _stage_preview_art . clear ( )
 _stage_preview_pending = true
 await get_tree ( ) . process_frame
 if generation != content . room_request_generation ( ) : return
 var paths = CombatArena . room_resource_paths ( content , id , saves . state , false )
 var art = await content . prepare_room_resources ( paths , get_tree ( ) , id , generation )
 if generation != content . room_request_generation ( ) : return
 _stage_preview_art = art
 _stage_preview_pending = false
func _first_map_guide_due ( ) -> bool :
 return current_scene == 2 and saves . state . has ( "hero_name" ) and not saves . state . has ( "menu_script" ) and QuestRules . status ( saves . state , 1 ) == 1 and not bool ( saves . state . get ( "intro_received" , false ) ) and int ( saves . state . get ( "system_vars" , { } ) . get ( "0" , 0 ) ) < 25
func _begin_first_map_guide ( ) -> void :
 var next = saves . state . duplicate ( true )
 QuestRules . mark_stage_selection ( next )
 var chosen = script_service . eligible ( next , Vector2 ( -1 , -1 ) , false , [ ] , -1 , 7 )
 if chosen . is_empty ( ) : return
 _commit_script_result ( script_service . plan ( next , chosen , world . random . randi ( ) ) )
func _show_money_entry ( ) -> void :
 if menu_open or ( saves . state . has ( "menu_script" ) and not _menu_departure_allowed ( 13 , 0 ) ) : return
 if not MoneyStageRules . is_unlocked ( saves . state ) :
  _show_popup ( str ( content . read_json ( "ui/strings.json" ) . GT_NOTOPEN ) )
  return
 if MoneyStageRules . free_entries ( saves . state ) > 0 :
  _enter_money_stage ( )
  return
 var row = MoneyStageRules . selected_row ( content , int ( saves . state . level ) )
 _legacy_panel ( 61 ) . queue_free ( )
 var prompt = LegacyConfirmation . new ( )
 prompt . open_money_entry ( content , str ( content . row ( 45 , row ) . values [ 4 ] ) )
 overlay . add_child ( prompt )
 prompt . confirmed . connect ( _enter_money_stage )
 prompt . cancelled . connect ( _close_panel )
func _show_god_fight ( ) -> LegacyGodFight :
 if int ( world . scene . flags ) != 1 : return null
 if _god_fight_requires_license ( ) :
  _show_trial_license ( "进入斗神前请校验游戏密钥。" , func ( ) :
   if _menu_departure_allowed ( 12 , 1 ) : _focus_menu_step ( _menu_guide , 1 )
   else : _show_god_fight ( ) )
  return null
 var started = Time . get_ticks_usec ( )
 _close_panel ( )
 var page = LegacyGodFight . new ( )
 page . open ( content , int ( saves . state . level ) )
 page . z_index = 100
 overlay = page
 menu_open = true
 controls . reset ( )
 controls . enabled = false
 page . mode_chosen . connect ( _enter_god_fight . bind ( page ) )
 page . closed . connect ( _close_panel )
 ui_root . add_child ( page )
 PresentationTiming . observe ( page , "LegacyGodFight" , started , 44 )
 return page
func _god_fight_requires_license ( ) -> bool :
 return false
func _enter_god_fight ( mode : int , page : LegacyGodFight ) -> void :
 if overlay != page or _preparing_room : return
 if _god_fight_requires_license ( ) :
  _show_trial_license ( "进入斗神前请联网校验游戏密钥。" , _enter_god_fight . bind ( mode , page ) )
  return
 var lesson = _menu_departure_allowed ( 12 , 1 )
 if saves . state . has ( "menu_script" ) and ( not lesson or mode != 0 ) : return
 var rng_state = world . random . state
 var result = BossRushRules . entry_plan ( content , saves . state , current_scene , mode - 3 , world . random ) if mode >= 3 else GodFightRules . entry_plan ( content , saves . state , current_scene , mode , world . random )
 if not result . ok :
  if lesson and result . reason == "coins" and int ( saves . state . ingots ) < purchases . unit_price ( PurchaseService . COIN_GIFT ) :
   if _continue_menu_script ( true ) :
    _close_panel ( )
    _show_popup ( "铜钱不足，可稍后挑战斗神模式。" )
  elif result . reason == "coins" :
   _clear_menu_guide ( )
   _show_coins_gift ( _return_to_god_fight )
  elif result . reason == "ingots" :
   _show_popup ( str ( content . read_json ( "ui/strings.json" ) . GT_GOLD_NOT_ENOUGH ) )
  elif result . reason == "level" :
   _show_popup ( str ( content . read_json ( "ui/strings.json" ) . GT_HERO_LV_NOT_ENOUGH ) )
  return
 var next : Dictionary = result . state
 var stage : Dictionary = next . active_stage
 if not await _load_challenge_room ( int ( stage . entry_scene ) , Vector2 ( -1 , -1 ) , next , 0 , stage ) :
  world . random . state = rng_state
  return
 print ( "DSXY_GOD_FIGHT_ENTRY " + JSON . stringify ( { "scene" : current_scene , "row" : stage . id , "map_row" : stage . map_row ,
  "coins" : saves . state . coins , "ticks" : world . god_fight_ticks } ) )
func _return_to_god_fight ( ) -> void :
 if saves . state . has ( "menu_script" ) :
  _close_panel ( )
  _resume_menu_guide ( )
 else : _show_god_fight ( )
func _show_god_fight_timeout ( ) -> void :
 if int ( saves . state . get ( "combat" , { } ) . get ( "god_fight_ticks" , 0 ) ) > 0 :
  if saves . commit ( _position_checkpoint ( saves . state . duplicate ( true ) ) ) : world . profile = saves . state
  else : _notice ( saves . last_error )
 var page = _legacy_panel ( 55 )
 page . image ( 1 )
 page . button ( 2 , _return_to_town . bind ( true ) )
func _enter_money_stage ( ) -> void :
 if _preparing_room : return
 var result = MoneyStageRules . entry_plan ( content , saves . state , current_scene )
 if not result . ok :
  _close_panel ( )
  var strings : Dictionary = content . read_json ( "ui/strings.json" )
  match str ( result . reason ) :
   "ingots" : _show_popup ( str ( strings . GT_GOLD_NOT_ENOUGH ) )
   "coins" : _show_popup ( str ( strings . GT_MONEY_NOT_ENOUGH ) )
   "level" : _show_popup ( str ( strings . GT_HERO_LV_NOT_ENOUGH ) )
   _ : _show_popup ( str ( strings . GT_NOTOPEN ) )
  return
 var stage : Dictionary = result . state . active_stage
 if await _load_challenge_room ( int ( stage . entry_scene ) , Vector2 ( -1 , -1 ) , result . state , 0 , stage ) :
  print ( "DSXY_MONEY_ENTRY " + JSON . stringify ( { "scene" : current_scene , "tier" : stage . id ,
   "free_entries" : MoneyStageRules . free_entries ( saves . state ) , "ingots" : saves . state . ingots , "ticks" : world . money_ticks } ) )
func _show_notice ( ) -> LegacyNotice :
 if int ( world . scene . flags ) != 1 : return null
 _close_panel ( )
 var page = LegacyNotice . new ( )
 page . open ( content )
 page . z_index = 100
 overlay = page
 menu_open = true
 controls . reset ( )
 controls . enabled = false
 page . closed . connect ( _close_panel )
 ui_root . add_child ( page )
 return page
func _show_rewards ( ) -> LegacyRewards :
 if int ( world . scene . flags ) != 1 and current_scene != 2 : return null
 _close_panel ( )
 var page = LegacyRewards . new ( )
 page . open ( content , saves . state )
 page . z_index = 100
 overlay = page
 menu_open = true
 controls . reset ( )
 controls . enabled = false
 page . claim_requested . connect ( _claim_reward . bind ( page ) )
 page . closed . connect ( _close_panel )
 ui_root . add_child ( page )
 return page
func _claim_reward ( row_id : int , page : LegacyRewards ) -> void :
 if overlay != page or is_instance_valid ( page . receipt ) : return
 var result = RewardRules . plan_claim ( content , saves . state , row_id , page . claim_seed ( row_id ) )
 if result . is_empty ( ) : return
 var levels = int ( result . state . level ) - int ( saves . state . level )
 if not saves . commit ( _position_checkpoint ( result . state ) ) :
  _show_popup ( saves . last_error )
  return
 _refresh_hero_stats ( )
 _update_balance ( )
 page . refresh ( saves . state )
 page . present_success ( )
 _play_reward_sounds ( result . rewards , "reward:%d" % row_id , levels )
 print ( "DSXY_REWARD_COMMIT " + JSON . stringify ( { "row" : row_id , "revision" : saves . revision } ) )
func _show_signin ( ) -> LegacySignin :
 if int ( world . scene . flags ) != 1 : return null
 _close_panel ( )
 var page = LegacySignin . new ( )
 page . open ( content , saves . state )
 page . z_index = 100
 overlay = page
 menu_open = true
 controls . reset ( )
 controls . enabled = false
 page . claim_requested . connect ( _claim_signin . bind ( page ) )
 page . closed . connect ( _close_panel )
 ui_root . add_child ( page )
 return page
func _claim_signin ( index : int , page : LegacySignin ) -> void :
 if overlay != page or is_instance_valid ( page . result ) : return
 var result = SigninRules . plan_claim ( content , saves . state , index , SigninRules . local_day ( ) , page . preview_seed )
 if result . is_empty ( ) :
  page . refresh ( saves . state )
  return
 var levels = int ( result . state . level ) - int ( saves . state . level )
 if not saves . commit ( _position_checkpoint ( result . state ) ) :
  _show_popup ( saves . last_error )
  return
 _refresh_hero_stats ( )
 _update_balance ( )
 page . refresh ( saves . state )
 page . present ( result . rewards )
 _play_reward_sounds ( result . rewards , "signin:%d" % index , levels )
 print ( "DSXY_SIGNIN_COMMIT " + JSON . stringify ( { "row" : index , "claimed" : saves . state . signin . claimed ,
  "day" : saves . state . signin . last_day , "revision" : saves . revision } ) )
func _show_lottery ( ) -> LegacyLottery :
 if int ( world . scene . flags ) != 1 or not MoneyStageRules . is_unlocked ( saves . state ) :
  _show_popup ( str ( content . read_json ( "ui/strings.json" ) . GT_NOTOPEN ) )
  return null
 _close_panel ( )
 var page = LegacyLottery . new ( )
 page . open ( content , saves . state )
 page . z_index = 100
 overlay = page
 menu_open = true
 controls . reset ( )
 controls . enabled = false
 page . draw_requested . connect ( _lottery_draw . bind ( page ) )
 page . result_confirmed . connect ( _lottery_acknowledge . bind ( page ) )
 page . closed . connect ( _close_panel )
 ui_root . add_child ( page )
 if saves . state . has ( "lottery_result" ) : page . present ( saves . state , false )
 return page
func _lottery_draw ( currency : String , count : int , repeat : bool , page : LegacyLottery ) -> void :
 if overlay != page or is_instance_valid ( page . opening ) : return
 var lesson = _menu_departure_allowed ( 18 , 1 )
 if saves . state . has ( "menu_script" ) and ( not lesson or currency != "coins" or count != 10 or repeat ) : return
 var random_before = world . random . state
 var result = LotteryRules . draw ( content , saves . state , currency , count , world . random , repeat )
 if not result . ok :
  if result . reason == "coins" :
   _clear_menu_guide ( )
   _show_coins_gift ( _return_to_lottery )
  elif result . reason == "ingots" :
   _show_popup ( str ( content . read_json ( "ui/strings.json" ) . GT_GOLD_NOT_ENOUGH ) )
  elif result . reason == "pool" : _show_popup ( "聚宝奖池暂不可用" )
  return
 var next = _position_checkpoint ( result . state )
 if lesson : _advance_menu_checkpoint ( next , saves . state . menu_script )
 if not saves . commit ( next ) :
  world . random . state = random_before
  _show_popup ( saves . last_error )
  return
 world . profile = saves . state
 _update_balance ( )
 _play_reward_sounds ( next . lottery_result . rewards , "lottery" )
 page . present ( saves . state , true )
 print ( "DSXY_LOTTERY_COMMIT " + JSON . stringify ( { "row" : next . lottery_result . row , "currency" : currency ,
  "count" : count , "cost" : next . lottery_result . cost , "revision" : saves . revision , "repeat" : repeat } ) )
func _lottery_acknowledge ( page : LegacyLottery ) -> void :
 if overlay != page or page . record . is_empty ( ) or page . record != saves . state . get ( "lottery_result" , { } ) : return
 var next = _position_checkpoint ( saves . state . duplicate ( true ) )
 next . erase ( "lottery_result" )
 if _menu_departure_allowed ( 18 , 2 ) : _advance_menu_checkpoint ( next , saves . state . menu_script )
 if not saves . commit ( next ) :
  _show_popup ( saves . last_error )
  return
 world . profile = saves . state
 page . acknowledge ( saves . state )
func _return_to_lottery ( ) -> void :
 if saves . state . has ( "menu_script" ) :
  _close_panel ( )
  _resume_menu_guide ( )
 else :
  _show_lottery ( )
func _start_stage ( stage : Dictionary ) -> void :
 if _preparing_room or is_instance_valid ( _trial_license_panel ) : return
 if int ( stage . id ) == 0 and _first_map_guide_due ( ) :
  _begin_first_map_guide ( )
  return
 if saves . state . has ( "menu_script" ) and not _menu_departure_allowed ( 9 , 1 ) : return
 if is_instance_valid ( _menu_guide ) and int ( stage . id ) != 0 : return
 var plan = StageRules . entry_plan ( content , saves . state , stage )
 if not plan . ok :
  _notice ( plan . message )
  return
 if activation != null and activation . requires_activation_for_stage ( stage ) :
  _show_trial_license ( "挑战「%s」前请校验游戏密钥。" % str ( stage . name ) , _start_stage . bind ( stage . duplicate ( true ) ) )
  return
 var id = int ( stage . entry_scene )
 var facing = 1 if int ( stage . facing ) == 1 else -1
 if await _load_challenge_room ( id , Vector2 ( stage . entry_tile [ 0 ] * 32 , stage . entry_tile [ 1 ] * 32 ) , plan . state , facing , stage ) :
  _notice ( str ( stage . name ) )
func _show_trial_license ( guidance : String , proceed : Callable ) -> void :
 if is_instance_valid ( _trial_license_panel ) : return
 var started = Time . get_ticks_usec ( )
 var panel = GameActivationPage . new ( )
 var previous_menu = menu_open
 var previous_controls = controls . enabled
 var guide = _menu_guide
 var guide_input = is_instance_valid ( guide ) and guide . is_processing_input ( )
 if guide_input : guide . set_process_input ( false )
 menu_open = true
 controls . enabled = false
 _trial_license_panel = panel
 panel . open ( activation , guidance )
 panel . z_index = 800
 ui_root . add_child ( panel )
 var close = func ( ) :
  panel . hide ( )
  panel . queue_free ( )
  _trial_license_panel = null
  menu_open = previous_menu
  controls . enabled = previous_controls
  if is_instance_valid ( guide ) : guide . set_process_input ( guide_input )
 panel . dismissed . connect ( close )
 panel . validated . connect ( func ( ) :
  close . call ( )
  proceed . call_deferred ( ) )
 PresentationTiming . observe ( panel , "GameTrialLicense" , started )
func _load_challenge_room ( id : int , entry : Vector2 , prepared : Dictionary , facing : int , stage : Dictionary ) -> bool :
 if _preparing_room : return false
 if DisplayServer . get_name ( ) == "headless" :
  return _open_room ( id , entry , prepared , facing )
 var requested = Time . get_ticks_usec ( )
 _preparing_room = true
 controls . reset ( )
 controls . enabled = false
 legacy_hud . reset_combat_input ( )
 world . reset_keys ( )
 var cover = LegacyStageLoading . new ( )
 cover . open ( str ( stage . name ) )
 ui_root . add_child ( cover )
 await RenderingServer . frame_post_draw
 var art : Dictionary = { }
 if _stage_preview_id == id :
  while _stage_preview_pending : await get_tree ( ) . process_frame
  art = _stage_preview_art
 _stage_preview_art = { }
 _stage_preview_id = -1
 _stage_preview_pending = false
 content . cancel_atlas_prefetch ( )
 var state = saves . state if prepared . is_empty ( ) else prepared
 var paths = CombatArena . room_resource_paths ( content , id , state , false , true )
 var requested_assets = paths . size ( )
 for path in art . keys ( ) :
  if paths . has ( path ) : paths . erase ( path )
  else : art . erase ( path )
 var more = await content . prepare_room_resources ( paths , get_tree ( ) , id , content . room_request_generation ( ) , cover . assets_read )
 art . merge ( more )
 var warmed = await cover . render_atlases ( art )
 cover . set_progress ( 0.96 , "正在布置战场" )
 await RenderingServer . frame_post_draw
 var opened = _open_room ( id , entry , prepared , facing , art )
 if opened and OS . has_feature ( "android" ) and world . is_dense_encounter ( ) :
  await _prepare_dense_battle ( get_tree ( ) )
 cover . set_progress ( 1.0 , "关卡已就绪" if opened else "返回原场景" )
 await RenderingServer . frame_post_draw
 cover . hide ( )
 cover . queue_free ( )
 _preparing_room = false
 controls . enabled = not menu_open and not is_instance_valid ( _menu_guide )
 _update_physics_step_limit ( )
 if opened :
  print ( "DSXY_STAGE_LOADING " + JSON . stringify ( { "scene" : id , "requested" : requested_assets ,
   "ready" : art . size ( ) , "warmed" : warmed , "elapsed_ms" : ( Time . get_ticks_usec ( ) - requested ) / 1000.0 } ) )
  PresentationTiming . observe ( world . hero , "stage_entry" , requested )
 else : _resume_story ( )
 return opened
func _open_room ( id : int , entry : Vector2 = Vector2 ( -1 , -1 ) , prepared : Dictionary = { } , facing : int = 0 , art : Dictionary = { } ) -> bool :
 var load_started = Time . get_ticks_usec ( )
 _reset_stage_exit ( )
 _critical_death . clear ( )
 var previous_combat = world . snapshot ( )
 var previous_scene = current_scene
 var carry_battle = prepared . is_empty ( ) and id != previous_scene and int ( world . scene . flags ) == 4 and not active_stage . is_empty ( ) and int ( saves . state . get ( "pending_transition" , { } ) . get ( "scene" , -1 ) ) == id
 var rush_advance = BossRushRules . active ( prepared ) and active_stage . get ( "kind" ) == BossRushRules . KIND and int ( prepared . active_stage . round ) == int ( active_stage . round ) + 1
 carry_battle = carry_battle or rush_advance
 var mote_power = 0
 if carry_battle and is_instance_valid ( world . soul ) and world . soul . visible :
  for mote in world . soul . motes : mote_power += mote . power
 var leaving_guide = _menu_guide . guide_id if is_instance_valid ( _menu_guide ) else -1
 _clear_training_guide ( )
 _clear_soul_guide ( )
 _clear_menu_guide ( )
 _close_panel ( )
 controls . reset ( )
 _crowd_damage_feedback . clear ( )
 _crowd_critical_pending = false
 _stop_combat_sounds ( )
 _critical_effect . hide ( )
 var next = ( saves . state if prepared . is_empty ( ) else prepared ) . duplicate ( true )
 if prepared . is_empty ( ) :
  next . active_stage = active_stage
 if id != previous_scene or not prepared . is_empty ( ) :
  if not next . get ( "settlement" , { } ) . get ( "departed" , false ) or next . settlement . closed :
   next . erase ( "settlement" )
 if id != previous_scene and ( next . get ( "active_stage" , { } ) . is_empty ( ) or id in StageRules . TOWNS or id in [ 0 , 1 , 2 , 335 , 336 ] ) :
  next . erase ( "revive_count" )
 QuestRules . enter_room ( content , next , id )
 _checkpoint_daily ( next )
 if rush_advance : DailyQuestRules . add ( next , "clears" , 1 , SigninRules . local_day ( ) )
 if active_stage . get ( "kind" ) == "tower" and world . cleared and id != previous_scene and int ( saves . state . get ( "pending_transition" , { } ) . get ( "scene" , -1 ) ) == id :
  DailyQuestRules . add ( next , "clears" , 1 , SigninRules . local_day ( ) )
 var prepare_ms = ( Time . get_ticks_usec ( ) - load_started ) / 1000.0
 world . load_room ( content , id , next , entry , art )
 world . batched_control_art = OS . has_feature ( "android" )
 _keep_prepared_audio ( art )
 if facing != 0 : world . hero . scale . x = facing
 if ( prepared . is_empty ( ) and not active_stage . is_empty ( ) ) or rush_advance :
  world . restore_level_stats ( previous_combat . get ( "level_stats" , [ ] ) )
 if carry_battle and int ( world . scene . flags ) == 4 :
  world . carry_hero_to_next_room ( previous_combat , mote_power )
 var commit_started = Time . get_ticks_usec ( )
 next . map_id = world . map_id
 next . position = [ world . hero . position . x , world . hero . position . y ]
 if id in StageRules . TOWNS :
  next . last_town = id
 next . combat = world . snapshot ( )
 if not saves . commit ( next ) :
  world . load_room ( content , previous_scene , saves . state )
  world . set_camera_view ( GameDisplay . view_rect ( get_viewport ( ) ) . size , Vector2 . ONE * _screen_zoom ( ) )
  world . restore ( previous_combat )
  world . batched_control_art = OS . has_feature ( "android" )
  hero = world . hero
  _place_room_camera ( )
  _restore_prologue ( )
  _resume_story . call_deferred ( )
  _notice ( saves . last_error )
  return false
 var commit_ms = ( Time . get_ticks_usec ( ) - commit_started ) / 1000.0
 var finish_started = Time . get_ticks_usec ( )
 current_scene = id
 script_service . bind_scene ( id )
 hero = world . hero
 current_map = world . map_id
 active_stage = next . active_stage
 navigation_target = Vector2 ( -1 , -1 )
 _place_room_camera ( )
 _update_victory_view ( )
 _update_balance ( )
 _update_primary_view ( )
 legacy_hud . refresh_skill_state ( world )
 _restore_prologue ( )
 _play_scene_music ( )
 var construction = world . last_room_profile . duplicate ( true )
 construction . prepare_ms = prepare_ms
 construction . commit_ms = commit_ms
 construction . finish_ms = ( Time . get_ticks_usec ( ) - finish_started ) / 1000.0
 var visible_room : CanvasItem = world_map_view if id == 2 else world . hero
 PresentationTiming . observe ( visible_room , "room_%d" % id , load_started , -1 , construction )
 if leaving_guide >= 0 : print ( "DSXY_MENU_GUIDE_DONE scene=%d guide=%d" % [ previous_scene , leaving_guide ] )
 return true
func _show_retreat_prompt ( ) -> void :
 if menu_open : return
 var started = Time . get_ticks_usec ( )
 _legacy_panel ( 61 ) . queue_free ( )
 var prompt = LegacyConfirmation . new ( )
 prompt . open_retreat ( content )
 overlay . add_child ( prompt )
 prompt . confirmed . connect ( func ( ) :
  _close_panel ( )
  _return_to_town ( ) )
 prompt . cancelled . connect ( _close_panel )
 PresentationTiming . observe ( prompt , "LegacyRetreatPrompt" , started , 61 )
func _return_to_town ( from_defeat : bool = false , from_portal : bool = false ) -> void :
 if saves is TrialSaveStore :
  _finish_trial ( )
  return
 if not from_defeat and active_stage . get ( "kind" ) not in [ MoneyStageRules . KIND , BossRushRules . KIND ] and not bool ( saves . state . get ( "system_vars" , { } ) . get ( "92" , 1 ) ) : return
 var destination = int ( active_stage . get ( "return_scene" , saves . state . get ( "last_town" , 3 if QuestRules . status ( saves . state , 64 ) == 100 else 1 ) ) )
 var next = saves . state . duplicate ( true )
 if from_portal : _prepare_exit_settlement ( next )
 next . active_stage = { }
 next . erase ( "revive_count" )
 if _open_room ( destination , Vector2 ( -1 , -1 ) , next ) : _maybe_show_settlement ( )
func _on_room_cleared ( ) -> void :
 if active_stage . is_empty ( ) :
  return
 var next = saves . state . duplicate ( true )
 _checkpoint_daily ( next )
 next . scene_id = current_scene
 next . map_id = current_map
 next . position = [ hero . position . x , hero . position . y ]
 next . active_stage = active_stage
 # 经验已在击杀瞬间即时入账并结算升级；此处仅持久化清房检查点，不再重复加经验。
 next . combat = world . snapshot ( )
 if saves . commit ( next ) :
  _update_balance ( )
  _refresh_hero_stats ( )
  if world . victory_ticks < 0 : _notice ( "敌人已清除，前往传送阵" )
 else :
  _notice ( saves . last_error )
func _process_scripts ( ) -> void :
 if _preparing_room or menu_open or hero . dead : return
 if BossRushRules . active ( saves . state ) : return
 if is_instance_valid ( _training_guide ) :
  if _training_guide . guide_id == 0 and _training_guide . is_step_pending ( ) :
   _finish_training_step ( _training_guide . index , _training_guide )
  return
 if is_instance_valid ( _menu_guide ) or saves . state . has ( "soul_guide_step" ) :
  return
 var pending_story = not saves . state . get ( "pending_story" , [ ] ) . is_empty ( ) or not saves . state . get ( "pending_transition" , { } ) . is_empty ( )
 if pending_story or saves . state . has ( "scene_playback" ) or saves . state . has ( "menu_script" ) :
  _resume_story ( )
  if pending_story or _prologue . active or saves . state . has ( "menu_script" ) :
   _maybe_show_settlement ( )
   return
 var dead : Array = [ ]
 for actor in world . fighters :
  if actor . dead :
   dead . append ( actor . editor_id )
 var selected = script_service . eligible ( saves . state , hero . position , world . cleared , dead , -1 , -1 ,
  int ( world . scene . flags ) != 4 and world . victory_ticks < 0 )
 if selected . is_empty ( ) :
  _maybe_show_settlement ( )
  return
 var result = script_service . plan ( saves . state , selected , world . random . randi ( ) )
 if _commit_script_result ( result ) : _maybe_show_settlement ( )
func _tick_stage_exit ( ) -> void :
 if menu_open or story_active or hero . dead or int ( world . scene . flags ) != 4 or world . victory_ticks > 0 :
  _reset_stage_exit ( )
  return
 var portal = world . next_exit ( )
 if portal . is_empty ( ) :
  _reset_stage_exit ( )
  return
 var selected : Dictionary = { }
 if not portal . get ( "money_exit" , false ) and not portal . get ( "rush_exit" , false ) :
  selected = script_service . eligible ( saves . state , hero . position , true , [ ] , -1 , int ( portal . script ) , true , true )
  if selected . is_empty ( ) or int ( selected . binding . actor ) != int ( portal . actor ) :
   _reset_stage_exit ( )
   return
 if _exit_actor != int ( portal . actor ) :
  _exit_actor = int ( portal . actor )
  _exit_ticks = EXIT_COUNTDOWN_TICKS
  _show_exit_number ( EXIT_COUNTDOWN_TICKS / CombatArena . TICK_RATE )
  return
 if _exit_ticks <= 0 : return
 _exit_ticks -= 1
 if _exit_ticks == 0 :
  if is_instance_valid ( _exit_number ) : _exit_number . hide ( )
  _finish_stage_exit . call_deferred ( current_scene , portal , selected )
 elif _exit_ticks % CombatArena . TICK_RATE == 0 :
  _show_exit_number ( _exit_ticks / CombatArena . TICK_RATE )
func _finish_stage_exit ( scene : int , portal : Dictionary , selected : Dictionary ) -> void :
 if scene != current_scene or menu_open or hero . dead or world . next_exit ( ) != portal :
  _reset_stage_exit ( )
  return
 _reset_stage_exit ( )
 if world . auto_pickup_enabled ( ) :
  saves . last_error = ""
  world . pickup_ground_drops ( world . ground_drops . duplicate ( ) )
  if not saves . last_error . is_empty ( ) : return
 if portal . get ( "rush_exit" , false ) :
  if BossRushRules . final_round ( active_stage ) :
   _return_to_town ( false , true )
  else :
   var next = saves . state . duplicate ( true )
   next . active_stage . round = int ( active_stage . round ) + 1
   await _load_challenge_room ( BossRushRules . SCENE , Vector2 ( -1 , -1 ) , next , 0 , next . active_stage )
 elif portal . get ( "money_exit" , false ) :
  _return_to_town ( false , true )
 else :
  _commit_script_result ( script_service . plan ( saves . state , selected , world . random . randi ( ) ) )
func _reset_stage_exit ( ) -> void :
 if _exit_actor == -2 : return
 _exit_actor = -2
 _exit_ticks = 0
 if is_instance_valid ( _exit_number ) : _exit_number . hide ( )
func _show_exit_number ( number : int ) -> void :
 if not is_instance_valid ( _exit_number ) :
  _exit_number = Label . new ( )
  _exit_number . mouse_filter = Control . MOUSE_FILTER_IGNORE
  _exit_number . position = Vector2 ( 560 , 212 )
  _exit_number . size = Vector2 ( 160 , 100 )
  _exit_number . pivot_offset = _exit_number . size * 0.5
  _exit_number . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  _exit_number . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  _exit_number . add_theme_font_override ( "font" , LegacyDamageFeedback . DIGITS )
  _exit_number . add_theme_font_size_override ( "font_size" , 60 )
  _exit_number . z_index = 95
  ui_root . add_child ( _exit_number )
 if _exit_pop != null : _exit_pop . kill ( )
 _exit_number . text = str ( number )
 _exit_number . scale = Vector2 . ONE * 1.6
 _exit_number . show ( )
 _exit_pop = create_tween ( )
 _exit_pop . tween_property ( _exit_number , "scale" , Vector2 . ONE , 0.22 ) . set_trans ( Tween . TRANS_BACK ) . set_ease ( Tween . EASE_OUT )
 print ( "DSXY_EXIT_COUNTDOWN scene=%d actor=%d number=%d" % [ current_scene , _exit_actor , number ] )
func _commit_script_result ( result : Dictionary ) -> bool :
 var next : Dictionary = result . state
 _checkpoint_daily ( next )
 var completion_notice = QuestRules . completion_notice ( content , saves . state , next )
 var notice_before = _quest_notice_before if notice_time > 0 and not _quest_notice_before . is_empty ( ) else { "quests" : saves . state . get ( "quests" , { } ) . duplicate ( ) }
 var levels = int ( next . level ) - int ( saves . state . level )
 next . combat = world . snapshot ( )
 var fill_soul = is_instance_valid ( world . soul ) and result . effects . any ( func ( effect ) :
  return effect . type == "system_variable" and int ( effect . id ) == 71 and int ( effect . value ) > 0 )
 if fill_soul and world . soul . phase in [ CombatSoul . Phase . CHARGING , CombatSoul . Phase . IGNITING , CombatSoul . Phase . READY , CombatSoul . Phase . RETURNING ] :
  next . combat . soul . charge = world . soul . capacity
 next . position = [ hero . position . x , hero . position . y ]
 if not saves . commit ( next ) :
  _notice ( saves . last_error )
  return false
 if fill_soul : world . soul . fill_charge ( )
 _clear_menu_guide ( )
 _update_balance ( )
 _refresh_hero_stats ( )
 if int ( world . scene . flags ) == 1 :
  world . refresh_side_quest_icons ( script_service . npc_markers ( saves . state ) )
 print ( "DSXY_SCRIPT " + JSON . stringify ( { "scene" : result . scene , "actor" : result . actor , "script" : result . script , "block" : result . block , "rewards" : result . rewards . size ( ) , "unsupported" : result . unsupported } ) )
 for effect in result . effects :
  if effect . type == "music" :
   _play_music ( int ( effect . id ) )
  elif effect . type == "hero_unlock" and not saves is TrialSaveStore :
   var account = HeroUnlockStore . new ( saves . directory . get_base_dir ( ) )
   var synced = account . open ( [ saves ] )
   print ( "DSXY_CAMPAIGN_HERO_UNLOCK " + JSON . stringify ( { "hero" : effect . hero , "account_synced" : synced } ) )
  elif effect . type == "scene_command" :
   print ( "DSXY_SCENE_COMMAND " + JSON . stringify ( effect ) )
 if not result . rewards . is_empty ( ) :
  _play_reward_sounds ( result . rewards , "script:%d:%d" % [ result . scene , result . script ] , levels )
 if not completion_notice . is_empty ( ) :
  _notice ( QuestRules . completion_notice ( content , notice_before , saves . state ) )
  _quest_notice_before = notice_before
 elif not result . rewards . is_empty ( ) :
  _notice ( "任务奖励已保存" )
 _resume_story ( )
 return true
func _prepare_exit_settlement ( next : Dictionary ) -> void :
 _checkpoint_daily ( next )
 if not next . get ( "settlement" , { } ) . is_empty ( ) or not world . exits_available ( ) or world . victory_ticks != 0 or not SettlementRules . available ( content , active_stage ) : return
 # 经验已在击杀瞬间即时入账；离开/传送结算不再补加经验。
 next . settlement = SettlementRules . begin ( int ( active_stage . id ) , current_scene , int ( hero . stats . hp ) , int ( hero . stats . max_hp ) ,
  world . max_combo , world . hits_received , world . random . state , str ( active_stage . get ( "kind" , "" ) ) )
 next . settlement . departed = true
 if active_stage . get ( "kind" ) in [ GodFightRules . KIND , BossRushRules . KIND ] :
  next . settlement . origin_stage = active_stage . duplicate ( true )
 if active_stage . get ( "kind" ) == MoneyStageRules . KIND : next . settlement . coins_earned = int ( next . get ( "money_coins" , 0 ) )
 SettlementRules . grant_blessing ( next , active_stage )
 DailyQuestRules . add ( next , "clears" , 1 , SigninRules . local_day ( ) )
func _maybe_show_settlement ( ) -> void :
 if is_instance_valid ( overlay ) or story_active or hero . dead : return
 var record : Dictionary = saves . state . get ( "settlement" , { } )
 if record . is_empty ( ) or bool ( record . closed ) : return
 if not record . get ( "departed" , false ) and ( world . victory_ticks != 0 or not world . cleared ) : return
 var page = LegacySettlement . new ( )
 overlay = page
 menu_open = true
 controls . reset ( )
 controls . enabled = false
 page . open ( content , record , saves . state )
 page . action_requested . connect ( _settlement_action )
 page . sound_requested . connect ( _play_combat_sound )
 page . finished . connect ( _finish_settlement )
 ui_root . add_child ( page )
 _play_combat_sound ( 5007 )
 print ( "DSXY_SETTLEMENT_READY " + JSON . stringify ( { "scene" : current_scene , "stage" : record . stage ,
  "hp_percent" : record . hp_percent , "combo" : record . combo , "hits" : record . hits , "opened" : record . opened . size ( ) ,
  "blessing" : int ( record . get ( "blessing" , 0 ) ) } ) )
func _settlement_action ( command : String , slot : int = -1 ) -> void :
 if not overlay is LegacySettlement : return
 var page : LegacySettlement = overlay
 var result = SettlementRules . plan ( content , saves . state , command , slot )
 if not result . ok :
  if result . get ( "confirm" , false ) :
   page . confirm_all ( )
  elif result . get ( "insufficient" , false ) :
   _show_popup ( str ( content . read_json ( "ui/strings.json" ) . GT_GOLD_NOT_ENOUGH ) )
  else :
   _show_popup ( str ( result . message ) )
  return
 var next = _position_checkpoint ( result . state )
 next . combat . rng_state = next . settlement . rng_state
 var gained = Progression . settle ( content , next )
 var full_heal = gained > 0 and not hero . dead
 if full_heal :
  _patch_combat_hero_hp ( next . combat , int ( CombatRules . hero_stats ( content , next ) . max_hp ) )
 if not saves . commit ( next ) :
  _show_popup ( saves . last_error )
  return
 world . random . state = int ( next . settlement . rng_state )
 world . profile = saves . state
 if gained > 0 : _refresh_hero_stats ( false , full_heal )
 _update_balance ( )
 print ( "DSXY_SETTLEMENT_COMMIT " + JSON . stringify ( { "scene" : current_scene , "command" : command , "slots" : result . slots ,
  "cost" : result . cost , "awarded" : result . awarded , "revision" : saves . revision } ) )
 page . show_awards ( saves . state . settlement , result . slots , result . awarded )
 if gained > 0 : _play_combat_sound ( LegacyFeedback . LEVEL_UP )
func _finish_settlement ( ) -> void :
 _close_panel ( )
 _resume_story ( )
 if not menu_open and not story_active and not _prologue . active : _process_scripts ( )
func _restore_prologue ( ) -> void :
 _prologue . reset ( )
 set_process ( false )
 _prologue_commit_delay = 0.0
 for record in saves . state . get ( "scene_playback" , [ ] ) :
  _prologue . restore_prefix ( script_service . playback_commands ( record ) , int ( record [ 2 ] ) )
 _update_prologue_view ( )
 _refresh_opening_skip ( )
func _refresh_opening_skip ( ) -> void :
 var shown = _prologue . active and current_scene in ScriptService . OPENING_SCENES and int ( saves . state . get ( "system_vars" , { } ) . get ( "97" , 0 ) ) <= 0
 if shown and not is_instance_valid ( _opening_skip ) :
  _opening_skip = LegacyForm . new ( )
  _opening_skip . configure ( content , 61 )
  _opening_skip . z_index = 200
  _opening_skip . button ( 12 , _skip_opening )
  ui_root . add_child ( _opening_skip )
 if not is_instance_valid ( _opening_skip ) : return
 _opening_skip . visible = shown
 if shown : ui_root . move_child ( _opening_skip , -1 )
func _skip_opening ( ) -> void :
 if not _prologue . active or current_scene not in ScriptService . OPENING_SCENES : return
 var next = _position_checkpoint ( saves . state . duplicate ( true ) )
 if next . get ( "pending_transition" , { } ) . is_empty ( ) : return
 var record : Array = next . scene_playback [ -1 ]
 record [ 2 ] = script_service . playback_commands ( record ) . size ( )
 next . pending_story . clear ( )
 if not saves . commit ( next ) :
  _notice ( saves . last_error )
  return
 _restore_prologue ( )
 story_active = false
 _close_panel ( )
 _resume_story ( )
func _update_prologue_view ( ) -> void :
 var interpolation = Node . PHYSICS_INTERPOLATION_MODE_OFF if _prologue . active else Node . PHYSICS_INTERPOLATION_MODE_ON
 if hero . physics_interpolation_mode != interpolation :
  hero . physics_interpolation_mode = interpolation
  camera . physics_interpolation_mode = interpolation
  hero . reset_physics_interpolation ( )
  camera . reset_physics_interpolation ( )
 legacy_hud . visible = current_scene != 2 and _prologue . hud_visible
 controls . visible = current_scene != 2 and _prologue . hud_visible
 notice_label . visible = _prologue . hud_visible
 if _prologue . follow_id >= 0 :
  var target = _prologue . camera_target ( _camera_half_extent ( ) )
  if camera . position != target :
   camera . position = target
   camera . force_update_scroll ( )
func _lock_prologue ( ) -> void :
 story_active = true
 menu_open = true
 set_process ( true )
 controls . reset ( )
 controls . enabled = false
 _update_prologue_view ( )
 _refresh_opening_skip ( )
func _complete_prologue ( ) -> void :
 var next = _position_checkpoint ( saves . state . duplicate ( true ) )
 next . scene_playback [ -1 ] [ 2 ] = _prologue . cursor
 if _prologue . training_ended : script_service . finish_training ( next )
 if not saves . commit ( next ) :
  _notice ( saves . last_error )
  _prologue_commit_delay = 0.5
  return
 if _prologue . training_ended : _refresh_hero_stats ( )
 _prologue . active = false
 _update_prologue_view ( )
 _refresh_opening_skip ( )
 set_process ( false )
 story_active = false
 _close_panel ( )
 _resume_story ( )
func _resume_story ( ) -> void :
 if _preparing_room : return
 if saves . state . get ( "settlement" , { } ) . get ( "departed" , false ) and not saves . state . settlement . closed :
  _maybe_show_settlement ( )
  return
 if world . god_fight_timed_out ( ) :
  _show_god_fight_timeout ( )
  return
 if hero . dead :
  _show_revive_page ( )
  return
 var history : Array = saves . state . get ( "scene_playback" , [ ] )
 if not _prologue . active and not history . is_empty ( ) :
  var record : Array = history [ -1 ]
  var commands = script_service . playback_commands ( record )
  if int ( record [ 2 ] ) < commands . size ( ) :
   _prologue . begin ( commands , int ( record [ 2 ] ) )
   _lock_prologue ( )
 if _prologue . active and not _prologue . awaiting_dialogue : return
 var pending : Array = saves . state . get ( "pending_story" , [ ] )
 if not pending . is_empty ( ) :
  var started = Time . get_ticks_usec ( )
  var line : Dictionary = script_service . dialogue_for_display ( pending [ 0 ] )
  _legacy_panel ( 37 ) . queue_free ( )
  var dialogue = LegacyDialogue . new ( )
  dialogue . open ( content , line )
  overlay . add_child ( dialogue )
  dialogue . advanced . connect ( _advance_story )
  story_active = true
  if _prologue . active :
   _refresh_opening_skip ( )
   PresentationTiming . observe ( dialogue , "LegacyPrologueDialogue" , started , 37 ,
    { "scene" : current_scene , "cursor" : _prologue . cursor , "speaker" : int ( line . speaker ) , "follow" : _prologue . follow_id ,
    "camera" : [ camera . position . x , camera . position . y ] , "hero_position" : [ hero . position . x , hero . position . y ] } )
  elif saves . state . has ( "menu_script" ) :
   PresentationTiming . observe ( dialogue , "LegacyMenuDialogue" , started , 37 ,
    { "scene" : current_scene , "remaining" : pending . size ( ) , "speaker" : int ( line . speaker ) } )
  return
 story_active = false
 if saves . state . has ( "menu_script" ) :
  if int ( saves . state . menu_script . step ) < 0 : _continue_menu_script ( false )
  else : _resume_menu_guide ( )
  return
 if saves . state . has ( "lottery_result" ) :
  if not overlay is LegacyLottery : _show_lottery ( )
  return
 if _first_map_guide_due ( ) and int ( saves . state . system_vars . get ( "0" , 0 ) ) == 20 and not is_instance_valid ( overlay ) :
  _show_stages ( 1 , true )
  return
 if saves . state . has ( "training_step" ) :
  if not is_instance_valid ( _training_guide ) :
   controls . reset ( )
   legacy_hud . reset_combat_input ( )
   world . reset_keys ( )
   _training_guide = LegacyTutorial . new ( )
   _training_guide . open ( content , int ( ScriptService . TRAINING_GUIDES [ current_scene ] ) , int ( saves . state . training_step ) )
   _training_guide . step_shown . connect ( _play_tutorial_sound )
   _training_guide . step_finished . connect ( _finish_training_step . bind ( _training_guide ) )
   _training_guide . touches_cancelled . connect ( legacy_hud . reset_combat_input )
   ui_root . add_child ( _training_guide )
  return
 var transition : Dictionary = saves . state . get ( "pending_transition" , { } )
 if not transition . is_empty ( ) :
  var destination = int ( transition . scene )
  var prepared : Dictionary = { }
  var tower_blessing = 0
  var entry = Vector2 ( transition . tile [ 0 ] * 32 , transition . tile [ 1 ] * 32 )
  var facing = 1 if int ( transition . facing ) == 1 else -1
  if not active_stage . is_empty ( ) and destination in StageRules . TOWNS + [ 0 , 1 , 2 , 335 , 336 ] :
   prepared = saves . state . duplicate ( true )
   _prepare_exit_settlement ( prepared )
   if active_stage . get ( "kind" ) != GodFightRules . KIND and not CombatRules . has_id ( prepared . completed_stages , int ( active_stage . id ) ) :
    prepared . completed_stages . append ( int ( active_stage . id ) )
   prepared . active_stage = { }
   if world . cleared and not saves is TrialSaveStore :
    if active_stage . get ( "kind" ) == "tower" :
     var tower : Dictionary = content . read_json ( "logic/stages.json" ) . tower
     if current_scene == int ( tower . floors . back ( ) . scene ) : tower_blessing = SettlementRules . blessing_ingots ( active_stage )
     if tower_blessing > 0 : prepared . ingots = int ( prepared . ingots ) + tower_blessing
    var routed = StageRules . completion_destination ( saves . state , active_stage , current_scene , destination )
    if routed != destination :
     destination = routed
     entry = Vector2 ( -1 , -1 )
     facing = 0
  if not active_stage . is_empty ( ) and int ( content . read_json ( "scenes/%d.json" % destination ) . flags ) == 4 :
   await _load_challenge_room ( destination , entry , prepared , facing , active_stage )
  else :
   if _open_room ( destination , entry , prepared , facing ) :
    if tower_blessing > 0 :
     _play_combat_sound ( LegacyFeedback . CURRENCY )
     _notice ( "祝福奖励：%d元宝" % tower_blessing )
    _maybe_show_settlement ( )
func _clear_training_guide ( ) -> void :
 if not is_instance_valid ( _training_guide ) : return
 _training_guide . set_process_input ( false )
 _training_guide . set_process ( false )
 legacy_hud . reset_combat_input ( )
 _training_guide . hide ( )
 _training_guide . queue_free ( )
 _training_guide = null
func _clear_soul_guide ( ) -> void :
 if not is_instance_valid ( _soul_guide ) : return
 _soul_guide . set_process_input ( false )
 _soul_guide . set_process ( false )
 _soul_guide . hide ( )
 _soul_guide . queue_free ( )
 _soul_guide = null
func _sync_soul_guide ( ) -> void :
 var soul = world . soul
 if menu_open or hero . dead or not is_instance_valid ( soul ) : return
 var step = int ( saves . state . get ( "soul_guide_step" , -1 ) )
 if step < 0 : return
 var first_skill = soul . skill_at ( 0 )
 if step == 0 and soul . phase in [ CombatSoul . Phase . ENTERING , CombatSoul . Phase . ACTIVE ] :
  _save_soul_guide_step ( 1 )
  return
 if step == 1 and world . soul_active ( ) and ( first_skill < 0 or soul . cooldown_updates ( first_skill ) > 0 ) :
  _save_soul_guide_step ( -1 )
  return
 var target : BaseButton
 if soul . phase == CombatSoul . Phase . READY : target = legacy_hud . soul_button
 elif step == 1 and world . soul_active ( ) : target = legacy_hud . skill_buttons [ 0 ]
 if not is_instance_valid ( target ) or not target . visible :
  _clear_soul_guide ( )
  return
 var shown_step = 0 if target == legacy_hud . soul_button else step
 if is_instance_valid ( _soul_guide ) and _soul_guide . index == shown_step : return
 _clear_soul_guide ( )
 controls . reset ( )
 legacy_hud . reset_combat_input ( )
 _soul_guide = LegacyTutorial . new ( )
 _soul_guide . open ( content , ScriptService . SOUL_BATTLE_GUIDE , shown_step , true )
 _soul_guide . step_shown . connect ( _play_tutorial_sound )
 _soul_guide . step_finished . connect ( func ( _index : int ) :
  _sync_soul_guide ( )
  if is_instance_valid ( _soul_guide ) : _soul_guide . retry_step ( ) )
 _soul_guide . touches_cancelled . connect ( legacy_hud . reset_combat_input )
 ui_root . add_child ( _soul_guide )
 _soul_guide . show_step ( shown_step , target )
func _save_soul_guide_step ( step : int ) -> void :
 if world . ticks < _soul_guide_retry_at : return
 var next = _position_checkpoint ( saves . state . duplicate ( true ) )
 if step >= 0 : next . soul_guide_step = step
 else : next . erase ( "soul_guide_step" )
 if not saves . commit ( next ) :
  _soul_guide_retry_at = world . ticks + CombatArena . TICK_RATE
  _notice ( saves . last_error )
  return
 _soul_guide_retry_at = 0
 world . profile = saves . state
 _clear_soul_guide ( )
 if step < 0 : print ( "DSXY_SOUL_GUIDE_DONE scene=%d guide=%d" % [ current_scene , ScriptService . SOUL_BATTLE_GUIDE ] )
func _finish_training_step ( step : int , guide : LegacyTutorial ) -> void :
 if guide != _training_guide or hero . dead or int ( saves . state . get ( "training_step" , -1 ) ) != step : return
 if guide . guide_id == 0 and step in [ 1 , 3 ] and ( hero . property_value ( 15 ) > 0 ) != ( step == 1 ) : return
 var next = _position_checkpoint ( saves . state . duplicate ( true ) )
 var finished = step + 1 == guide . steps . size ( )
 if finished :
  next . erase ( "training_step" )
  next . system_vars [ "97" ] = 1
 else :
  next . training_step = step + 1
 if not saves . commit ( next ) :
  guide . retry_step ( )
  _notice ( saves . last_error )
  return
 world . profile = saves . state
 if finished :
  _clear_training_guide ( )
  print ( "DSXY_TUTORIAL_DONE scene=%d guide=%d" % [ current_scene , guide . guide_id ] )
  _resume_story ( )
 else :
  guide . show_step ( step + 1 )
func _continue_menu_script ( completed_guide : bool ) -> bool :
 var random_state = world . random . state
 var result = script_service . continue_menu_script ( saves . state , world . random . randi ( ) , completed_guide )
 if not result . is_empty ( ) and _commit_script_result ( result ) : return true
 world . random . state = random_state
 return false
func _menu_quest_id ( ) -> int :
 return 1 if current_scene == 3 else 64
func _menu_departure_allowed ( id : int , step : int ) -> bool :
 return is_instance_valid ( _menu_guide ) and _menu_guide . guide_id == id and _menu_guide . index == step and int ( saves . state . get ( "menu_script" , { } ) . get ( "step" , -1 ) ) == step
func _resume_menu_guide ( ) -> void :
 if is_instance_valid ( _menu_guide ) : return
 var id = script_service . active_menu_guide ( saves . state )
 if id < 0 : return
 var step = int ( saves . state . menu_script . step )
 controls . reset ( )
 controls . enabled = false
 navigation_target = Vector2 ( -1 , -1 )
 _menu_guide = LegacyTutorial . new ( )
 _menu_guide . open ( content , id , step , true )
 _menu_guide . step_shown . connect ( _play_tutorial_sound )
 _menu_guide . step_finished . connect ( _finish_menu_guide_step . bind ( _menu_guide ) )
 ui_root . add_child ( _menu_guide )
 _focus_menu_step . call_deferred ( _menu_guide , step )
func _clear_menu_guide ( ) -> void :
 if not is_instance_valid ( _menu_guide ) : return
 _menu_guide . set_process_input ( false )
 _menu_guide . set_process ( false )
 _menu_guide . hide ( )
 _menu_guide . queue_free ( )
 _menu_guide = null
 controls . enabled = not menu_open
func _focus_menu_step ( guide : LegacyTutorial , step : int ) -> void :
 if guide != _menu_guide or int ( saves . state . get ( "menu_script" , { } ) . get ( "step" , -1 ) ) != step : return
 var id = guide . guide_id
 var target : BaseButton
 var page = overlay . get_child ( -1 ) if is_instance_valid ( overlay ) and overlay . get_child_count ( ) > 0 else null
 var checkpoint = _advance_menu_checkpoint . bind ( saves . state . menu_script . duplicate ( ) )
 if step == 0 and id != 9 :
  if is_instance_valid ( overlay ) : _close_panel ( )
  if id not in [ 7 , 13 , 18 ] : legacy_hud . open_bottom_for_guide ( )
  var widget = { 2 : 39 , 3 : 26 , 4 : 26 , 5 : 26 , 6 : 33 , 7 : 37 , 12 : 27 , 13 : 25 , 14 : 39 , 18 : 71 } . get ( id , 30 )
  target = legacy_hud . form . nodes [ widget ]
 elif id == 12 :
  legacy_hud . open_bottom_for_guide ( )
  if _god_fight_requires_license ( ) :
   guide . show_step ( step , legacy_hud . form . nodes [ 27 ] , true )
   return
  var god_fight : LegacyGodFight = overlay if overlay is LegacyGodFight else _show_god_fight ( )
  if god_fight == null : return
  target = god_fight . cards [ 0 ]
 elif id == 18 :
  var lottery : LegacyLottery = overlay if overlay is LegacyLottery else _show_lottery ( )
  if lottery == null : return
  match step :
   1 : target = lottery . nodes [ 3 ]
   2 :
    if not is_instance_valid ( lottery . confirm_button ) :
     lottery . result_ready . connect ( _focus_menu_step . bind ( guide , step ) , CONNECT_ONE_SHOT )
     return
    target = lottery . confirm_button
   3 : target = lottery . close_button
 elif id == 2 :
  var bag : LegacyInventory = page if page is LegacyInventory else _show_inventory ( )
  bag . equip_checkpoint = Callable ( )
  if step == 5 :
   target = bag . actions . close
  else :
   var slot = 0 if step <= 2 else 2
   var entry = bag . guide_equipment ( script_service . menu_equipment ( saves . state , slot ) , slot , step in [ 2 , 4 ] )
   if entry . is_empty ( ) or bool ( entry . get ( "equipped" , false ) ) :
    _finish_menu_guide_step ( step , guide , true )
    return
   target = entry . button
   if step in [ 2 , 4 ] : bag . equip_checkpoint = checkpoint
 elif id == 7 :
  var quests : LegacyQuests = page if page is LegacyQuests else _show_quests ( )
  target = quests . guide_row ( _menu_quest_id ( ) ) if step == 1 else quests . travel
 elif id == 9 :
  var picker : LegacyStagePicker = page if page is LegacyStagePicker else _show_stages ( 1 , true )
  target = picker . cards [ 0 ] if step == 0 else picker . enter_button
 elif id in ScriptService . EQUIPMENT_GUIDES :
  target = _equipment_lesson_button ( id , step , page , checkpoint )
 elif id == 6 :
  var souls : LegacySouls = page if page is LegacySouls else _show_souls ( )
  souls . lesson_checkpoint = Callable ( )
  if step >= 2 : souls . select_fragment ( 0 )
  if step >= 6 and step <= 10 : souls . open_cultivation ( )
  if step in [ 8 , 9 ] : souls . open_evolution ( )
  match step :
   1 :
    if not souls . cards . has ( 0 ) : souls . select_fragment ( 0 )
    target = souls . cards . get ( 0 )
   2 :
    if SoulService . level ( saves . state , 0 ) >= 0 :
     _finish_menu_guide_step ( step , guide , true )
     return
    souls . lesson_checkpoint = checkpoint
    target = souls . nodes [ 5 ]
   4 :
    if int ( saves . state . get ( "active_soul" , -1 ) ) == 0 :
     _finish_menu_guide_step ( step , guide , true )
     return
    souls . lesson_checkpoint = checkpoint
    target = souls . nodes [ 4 ]
   5 : target = souls . nodes [ 2 ]
   6 :
    souls . lesson_checkpoint = checkpoint
    target = souls . cultivation . nodes [ 14 ]
   7 : target = souls . cultivation . nodes [ 29 ]
   9 : target = souls . evolution . nodes [ 20 ]
   10 : target = souls . cultivation . nodes [ 2 ]
   11 : target = souls . nodes [ 6 ]
 elif id == 14 :
  var bag : LegacyInventory = page if page is LegacyInventory else _show_inventory ( )
  bag . batch_checkpoint = Callable ( )
  match step :
   1 : target = bag . actions . resolve_all
   2 :
    bag . open_batch ( "resolve" )
    if int ( bag . batch . plan . get ( "revision" , -1 ) ) != saves . revision : bag . batch . refresh ( )
    bag . batch_checkpoint = checkpoint
    target = bag . batch . accept_button
   3 : target = bag . actions . close
 else :
  var skills : LegacySkills = page if page is LegacySkills else _show_skills ( )
  skills . learn_checkpoint = Callable ( )
  skills . deploy_checkpoint = Callable ( )
  if step == 7 :
   target = skills . nodes [ 20 ]
  else :
   var raw : Array = guide . steps [ 1 if step <= 3 else 4 ] . rect
   var index = skills . guide_skill ( Rect2 ( raw [ 0 ] , raw [ 1 ] , raw [ 2 ] , raw [ 3 ] ) )
   if index >= 0 :
    if step in [ 1 , 4 ] :
     target = skills . tree_cells [ index ] . button
    else :
     skills . guide_select ( index )
     if step in [ 2 , 5 ] :
      if not skills . learn_button . visible :
       _menu_skill_unavailable ( step , guide , index )
       return
      target = skills . learn_button
      skills . learn_checkpoint = checkpoint
     else :
      if int ( SkillRules . record ( content , saves . state , index ) . get ( "level" , 0 ) ) < 1 :
       _menu_skill_unavailable ( step , guide , index )
       return
      target = skills . slots [ 0 if step == 3 else 1 ]
      skills . deploy_checkpoint = checkpoint
 if not is_instance_valid ( target ) and int ( guide . steps [ step ] . wait ) == 0 :
  _notice ( "教学控件暂不可用" )
  return
 guide . show_step ( step , target , id not in [ 6 , 12 , 13 , 18 ] )
func _equipment_lesson_button ( id : int , step : int , page , checkpoint : Callable ) -> BaseButton :
 if step == 1 and id in [ 4 , 5 ] :
  var enhance : LegacyStrengthen = page if page is LegacyStrengthen else _show_strengthen ( )
  return enhance . side . nodes [ 6 if id == 4 else 5 ]
 match id :
  3 :
   if not page is LegacyStrengthen : page = _show_strengthen ( )
  4 :
   if not page is LegacyRefine : page = _show_refine ( )
  5 :
   if not page is LegacyInlay : page = _show_inlay ( )
 page . operation_checkpoint = Callable ( )
 var uid = int ( saves . state . menu_script . equipment_uid )
 var pick = 1 if id == 3 else 2
 if step <= pick + 1 :
  return _equipment_lesson_choice ( page , 2 , uid , "add_equipment" if step == pick + 1 else "" )
 if page . selected_uid != uid :
  page . selected_uid = uid
  page . refresh ( saves . state )
 if id == 4 :
  match step :
   4 : return page . nodes [ LegacyRefine . RARE_BUTTONS [ 0 ] ]
   5 :
    page . operation_checkpoint = checkpoint
    return page . nodes [ 20 ]
   7 : return page . nodes [ 2 ]
  return null
 var tab = 3 if id == 3 else 4
 if step == tab : return page . tabs [ 1 ]
 if page . category != 1 : page . select_category ( 1 )
 var material = script_service . menu_material ( saves . state , 5 if id == 3 else 1 )
 if step in [ tab + 1 , tab + 2 ] :
  var action = "add_lucky" if id == 3 else "add_jewel"
  return _equipment_lesson_choice ( page , 1 , material , action if step == tab + 2 else "" )
 if step == tab + 3 :
  if id == 3 :
   page . lucky_id = material
   page . _refresh_left ( )
  else :
   page . jewel_id = material
   page . _refresh_left ( )
  page . operation_checkpoint = checkpoint
  return page . nodes [ 28 if id == 3 else 26 ]
 if step == tab + 5 : return page . nodes [ 32 ] if id == 3 else page . shared . nodes [ 32 ]
 return null
func _equipment_lesson_choice ( page , table : int , id : int , action : String ) -> BaseButton :
 var key = "uid" if table == 2 else "item"
 var index = page . entries . find_custom ( func ( entry ) : return int ( entry . table ) == table and int ( entry [ key ] ) == id )
 if index < 0 : return null
 if action . is_empty ( ) : return page . cells [ index ]
 if not is_instance_valid ( page . details ) : page . show_detail ( page . entries [ index ] )
 return page . details . operations . get ( action )
func _menu_skill_unavailable ( step : int , guide : LegacyTutorial , index : int ) -> void :
 print ( "DSXY_MENU_GUIDE_SKILL_UNAVAILABLE scene=%d step=%d skill=%d" % [ current_scene , step , index ] )
 _finish_menu_guide_step ( step , guide , true )
func _advance_menu_checkpoint ( next : Dictionary , expected : Dictionary ) -> void :
 if next . get ( "menu_script" , { } ) == expected :
  next . menu_script . step = int ( expected . step ) + 1
func _refine_lesson_cannot_afford ( ) -> bool :
 var quote = equipment_service . refine_quote ( int ( saves . state . menu_script . equipment_uid ) )
 return quote . ok and int ( saves . state . coins ) < int ( quote . coins )
func _finish_menu_guide_step ( step : int , guide : LegacyTutorial , already_done : bool = false ) -> void :
 if guide != _menu_guide or not saves . state . has ( "menu_script" ) : return
 var active_step = int ( saves . state . menu_script . step )
 if active_step != step and active_step != step + 1 : return
 var id = guide . guide_id
 var transaction_step = ( id == 2 and step in [ 2 , 4 ] ) or ( id in [ 1 , 19 , 20 ] and step in [ 2 , 3 , 5 , 6 ] ) or ( id == 6 and step in [ 2 , 4 , 6 ] ) or ( id == 12 and step == 1 ) or ( id == 18 and step in [ 1 , 2 ] ) or step == { 3 : 6 , 4 : 5 , 5 : 7 , 14 : 2 } . get ( id , -1 )
 if active_step == step and transaction_step and not already_done :
  var unavailable_upgrade = false
  if id == 6 and step == 6 :
   var row = SoulService . linked_row ( content , 0 )
   unavailable_upgrade = int ( saves . state . coins ) < int ( row [ 40 ] ) or SoulService . level ( saves . state , 0 ) >= SoulService . max_level ( row )
  if not unavailable_upgrade and ( id != 4 or not _refine_lesson_cannot_afford ( ) ) :
   guide . retry_step ( )
   return
 if step + 1 == guide . steps . size ( ) :
  if id in [ 7 , 9 , 13 ] :
   guide . retry_step ( )
  elif not _continue_menu_script ( true ) :
   _focus_menu_step . call_deferred ( guide , step )
  else :
   print ( "DSXY_MENU_GUIDE_DONE scene=%d guide=%d" % [ current_scene , id ] )
  return
 if active_step == step :
  var next = _position_checkpoint ( saves . state . duplicate ( true ) )
  next . menu_script . step = step + 1
  if not saves . commit ( next ) :
   _notice ( saves . last_error )
   _focus_menu_step . call_deferred ( guide , step )
   return
  world . profile = saves . state
 _focus_menu_step . call_deferred ( guide , step + 1 )
func _advance_story ( ) -> void :
 if _prologue . active and not _prologue . awaiting_dialogue : return
 var next = saves . state . duplicate ( true )
 if next . get ( "pending_story" , [ ] ) . is_empty ( ) :
  return
 next . pending_story . pop_front ( )
 if _prologue . active :
  next . scene_playback [ -1 ] [ 2 ] = _prologue . cursor
  next = _position_checkpoint ( next )
 if not saves . commit ( next ) :
  _notice ( saves . last_error )
  return
 _play_story_sound ( 5006 , "dialogue" )
 story_active = false
 _close_panel ( )
 if _prologue . active :
  _prologue . awaiting_dialogue = false
  _lock_prologue ( )
 else :
  _resume_story ( )
func _play_tutorial_sound ( guide : int , step : int ) -> void :
 _play_story_sound ( 5006 , "tutorial:%d:%d" % [ guide , step ] )
func _play_story_sound ( handle : int , source : String ) -> void :
 _play_combat_sound ( handle )
 var player : AudioStreamPlayer = combat_effects . get ( handle )
 print ( "DSXY_STORY_AUDIO " + JSON . stringify ( { "scene" : current_scene , "source" : source , "handle" : handle ,
  "playing" : player != null and player . playing } ) )
func _play_scene_music ( ) -> void :
 var opening = current_scene in ScriptService . PROLOGUE_SCENES or ScriptService . TRAINING_GUIDES . has ( current_scene )
 _play_music ( int ( saves . state . get ( "music_id" , 7 if opening else 1 ) ) )
func _play_music ( id : int ) -> void :
 if not bool ( saves . state . settings . get ( "music" , true ) ) :
  music . stop ( )
  return
 if playing_music == id and music . playing :
  return
 if id < 0 or id >= content . tables [ 22 ] . rows . size ( ) :
  return
 var stream = load ( LegacyLibrary . ROOT + str ( content . row ( 22 , id ) . values [ 0 ] ) )
 if stream is AudioStreamMP3 :
  stream . loop = true
 music . stream = stream
 music . play ( )
 playing_music = id
 print ( "DSXY_SCENE_MUSIC scene=%d track=%d playing=%s" % [ current_scene , id , str ( music . playing ) ] )
func _show_quests ( ) -> LegacyQuests :
 _save_position ( )
 _legacy_panel ( 23 ) . queue_free ( )
 var quests = LegacyQuests . new ( )
 quests . open ( content , saves . state )
 overlay . add_child ( quests )
 quests . closed . connect ( _close_panel )
 quests . travel_requested . connect ( _travel_quest )
 quests . claim_requested . connect ( _claim_quest_reward . bind ( quests ) )
 quests . daily_requested . connect ( _show_daily_quests )
 return quests
func _show_daily_quests ( ) -> LegacyDailyQuests :
 _legacy_panel ( 23 ) . queue_free ( )
 var page = LegacyDailyQuests . new ( )
 page . open ( content , saves . state )
 overlay . add_child ( page )
 page . closed . connect ( _show_quests )
 page . claim_requested . connect ( _claim_daily_reward . bind ( page ) )
 return page
func _claim_daily_reward ( id : String , shown_day : int , page : LegacyDailyQuests ) -> void :
 if not is_instance_valid ( page ) or page . get_parent ( ) != overlay : return
 var day = SigninRules . local_day ( )
 if day != shown_day :
  page . refresh_profile ( saves . state )
  _notice ( "新的一天，日常任务已刷新" )
  return
 var next = _position_checkpoint ( saves . state . duplicate ( true ) )
 if not DailyQuestRules . claim ( next , id , day ) : return
 if not saves . commit ( next ) :
  _show_popup ( saves . last_error )
  return
 world . profile = saves . state
 page . refresh_profile ( saves . state )
 _update_balance ( )
 _play_combat_sound ( LegacyFeedback . CURRENCY )
 _notice ( "日常任务奖励：100元宝" )
 print ( "DSXY_DAILY_CLAIM " + JSON . stringify ( { "id" : id , "day" : day , "revision" : saves . revision } ) )
func _claim_quest_reward ( id : int , page : LegacyQuests ) -> void :
 if not is_instance_valid ( page ) or page . get_parent ( ) != overlay : return
 var next = saves . state . duplicate ( true )
 if not QuestRules . claim_side_reward ( content , next , id ) : return
 var levels = int ( next . level ) - int ( saves . state . level )
 if not saves . commit ( _position_checkpoint ( next ) ) :
  _show_popup ( saves . last_error )
  return
 world . profile = saves . state
 _refresh_hero_stats ( )
 _update_balance ( )
 page . refresh_profile ( saves . state )
 _play_reward_sounds ( QuestRules . rewards ( content , id , int ( next . hero ) ) , "quest:%d" % id , levels )
 _notice ( "支线任务奖励已领取" )
func _travel_quest ( id : int ) -> void :
 if QuestRules . can_claim ( saves . state , id ) : return
 if saves . state . has ( "menu_script" ) :
  if not _menu_departure_allowed ( 7 , 2 ) or id != _menu_quest_id ( ) : return
  if id == 1 :
   var next = saves . state . duplicate ( true )
   QuestRules . mark_stage_selection ( next )
   if _open_room ( 2 , Vector2 ( -1 , -1 ) , next ) : _show_stages ( 1 , true )
   return
 var catalog : Dictionary = content . read_json ( "logic/stages.json" )
 if StageRules . tower_quest ( catalog . tower , id ) :
  _start_stage ( catalog . tower )
  return
 var objective_stage = StageRules . quest_stage ( content , saves . state , id )
 if not objective_stage . is_empty ( ) :
  _start_stage ( objective_stage )
  return
 for region in catalog . regions :
  for stage in region . stages :
   if int ( stage . quest_id ) == id :
    _start_stage ( stage )
    return
 var destination = int ( content . row ( 20 , id ) . values [ 4 ] )
 if destination < 0 :
  _notice ( "在当前区域寻找任务目标" )
  return
 if current_scene != destination :
  active_stage = { }
  _open_room ( destination )
 else :
  _close_panel ( )
 for binding in script_service . bindings :
  for block in script_service . scripts [ current_scene ] . scripts [ int ( binding . script ) ] :
   if QuestRules . matches ( saves . state , block . trigger . commands ) and block . trigger . commands . any ( func ( c ) : return int ( c . opcode ) == 0 and int ( c . args [ 0 ] ) == id ) :
    var rectangle : Rect2 = binding . rectangle
    var inset = minf ( rectangle . size . y * 0.5 , QUEST_ARRIVAL_DISTANCE + 4.0 )
    navigation_target = world . constrain_position ( Vector2 ( rectangle . get_center ( ) . x , rectangle . end . y - inset ) )
    return
func _on_defeat ( ) -> void :
 if not hero . dead : return
 if not _save_position ( ) : _notice ( saves . last_error )
 _show_revive_page ( )
func _show_revive_page ( ) -> void :
 if not hero . dead or overlay is LegacyRevive : return
 _clear_training_guide ( )
 _clear_soul_guide ( )
 _close_panel ( )
 menu_open = true
 controls . enabled = false
 var page = LegacyRevive . new ( )
 page . open ( content , saves . state )
 page . z_index = 100
 page . revive_requested . connect ( _revive_in_place )
 page . decline_requested . connect ( _leave_defeated_room )
 overlay = page
 ui_root . add_child ( page )
func _revive_in_place ( ) -> void :
 if not hero . dead or not overlay is LegacyRevive : return
 var result = ReviveRules . plan ( content , saves . state , world . random . state )
 if not result . ok :
  _show_popup ( str ( content . read_json ( "ui/strings.json" ) . GT_GOLD_NOT_ENOUGH ) )
  return
 var before = world . snapshot ( )
 hero . enter_reborn ( )
 if not saves . commit ( _position_checkpoint ( result . state ) ) :
  world . restore ( before )
  _show_popup ( saves . last_error )
  return
 world . profile = saves . state
 _close_panel ( )
 _update_balance ( )
 _play_reward_sounds ( result . rewards , "revive" )
 var animation : Array = content . row ( 0 , 0 ) . values [ 3 ]
 if is_instance_valid ( _revive_effect ) : _revive_effect . free ( )
 _revive_effect = LegacyActor . new ( )
 _revive_effect . configure ( content , int ( animation [ 0 ] ) , false , -1 )
 _revive_effect . position = hero . position
 _revive_effect . z_index = 1
 _revive_effect . action_finished . connect ( _revive_effect . queue_free )
 world . actors . add_child ( _revive_effect )
 _revive_effect . play ( int ( animation [ 1 ] ) , false , true )
 print ( "DSXY_REVIVE " + JSON . stringify ( { "scene" : current_scene , "cost" : result . cost , "ingots" : saves . state . ingots ,
  "count" : saves . state . revive_count , "hp" : hero . stats . hp , "resource" : hero . stats . resource , "rewards" : result . rewards } ) )
 _resume_story ( )
func _leave_defeated_room ( ) -> void :
 if not hero . dead or not overlay is LegacyRevive : return
 if current_scene in ScriptService . TRAINING_GUIDES and not saves . state . has ( "last_town" ) :
  var next = saves . state . duplicate ( true )
  script_service . restart_training ( next )
  _open_room ( int ( content . row ( 3 , int ( next . hero ) ) . values [ 20 ] ) , Vector2 ( -1 , -1 ) , next )
 else :
  _return_to_town ( true )
func _show_damage_feedback ( point : Vector2 , ground_y : float , amount : int , critical : bool , screen_critical : bool , projectile : bool ) -> void :
 if world . fighters . size ( ) > 40 :
  _crowd_damage_feedback . append ( [ point , ground_y , amount , critical , projectile ] )
  set_process ( true )
 else :
  _add_damage_marker ( point , ground_y , amount , critical , projectile )
 if screen_critical :
  if world . fighters . size ( ) > 40 :
   _crowd_critical_pending = true
  else :
   _critical_effect . play ( 2 , false , true )
   _critical_effect . show ( )
  if projectile and world . fighters . size ( ) <= 40 :
   print ( "DSXY_PROJECTILE_CRIT_VISUAL " + JSON . stringify ( { "animation" : _critical_effect . animation_id ,
    "action" : _critical_effect . action , "tick" : world . ticks , "amount" : amount } ) )
func _add_damage_marker ( point : Vector2 , ground_y : float , amount : int , critical : bool , projectile : bool ) -> void :
 var marker = LegacyDamageFeedback . new ( )
 marker . configure ( point , ground_y , amount , critical , Color8 ( 254 , 245 , 0 ) if projectile else Color . WHITE )
 world . actors . add_child ( marker )
func _notification ( what : int ) -> void :
 if _initializing or _preparing_room :
  if what == NOTIFICATION_WM_CLOSE_REQUEST : _exit_application ( )
  return
 if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT :
  _reset_stage_exit ( )
  controls . reset ( )
  legacy_hud . reset_combat_input ( )
  world . reset_keys ( )
  _save_position ( )
 elif what == NOTIFICATION_WM_CLOSE_REQUEST :
  _save_position ( )
  _exit_application ( )
 elif what == NOTIFICATION_WM_GO_BACK_REQUEST :
  if is_instance_valid ( _trial_license_panel ) :
   _trial_license_panel . dismissed . emit ( )
  elif is_instance_valid ( save_page ) and save_page . is_visible_in_tree ( ) :
   save_page . request_close ( )
  elif overlay is LegacySettlement :
   overlay . request_back ( )
  elif overlay is LegacyRewards :
   overlay . request_back ( )
  elif overlay is LegacyNotice and is_instance_valid ( purchase_popup ) :
   purchase_popup . hide ( )
   purchase_popup . queue_free ( )
   purchase_popup = null
  elif overlay is LegacyLottery and not is_instance_valid ( _menu_guide ) :
   overlay . request_back ( )
  elif is_instance_valid ( overlay ) and overlay . get_child_count ( ) > 0 and overlay . get_child ( 0 ) is LegacyStore :
   overlay . get_child ( 0 ) . request_back ( )
  elif is_instance_valid ( overlay ) and overlay . get_child_count ( ) > 0 and overlay . get_child ( 0 ) is LegacyStagePicker and overlay . get_child ( 0 ) . close_stage_info ( ) :
   return
  elif world . god_fight_timed_out ( ) :
   _return_to_town ( true )
  elif hero != null and hero . dead :
   _show_revive_page ( )
  elif is_instance_valid ( _training_guide ) or is_instance_valid ( _menu_guide ) or saves . state . has ( "soul_guide_step" ) :
   return
  elif menu_open and is_instance_valid ( overlay ) and overlay . get_children ( ) . any ( func ( child ) : return child is LegacyInventory ) :
   for child in overlay . get_children ( ) :
    if child is LegacyInventory :
     child . request_close ( )
     break
  elif is_instance_valid ( overlay ) and overlay . get_child_count ( ) > 0 and overlay . get_child ( 0 ) is LegacyOptions and overlay . get_child ( 0 ) . close_help ( ) :
   return
  elif story_active :
   _advance_story ( )
  elif menu_open :
   if is_instance_valid ( overlay ) :
    var inventory : LegacyInventory
    for child in overlay . get_children ( ) :
     if child is LegacyInventory : inventory = child
    if inventory != null : inventory . request_close ( )
    else : _close_panel ( )
   else : _show_menu ( )
  else :
   _show_menu ( )
func _exit_application ( ) -> void :
 if exit_requested . has_connections ( ) : exit_requested . emit ( )
 else : get_tree ( ) . quit ( )
