class_name OfflineApplication
extends Node2D
var save_root : String = "user://profiles"
var content = LegacyLibrary . new ( )
var current : SaveStore
var settings : Dictionary = { }
var canvas : CanvasLayer
var front : Control
var title : LegacyTitle
var page : LegacySavePage
var modal : Control
var game : Node2D
var activation : GameLicense
var music : AudioStreamPlayer
var _button_audio = AudioStreamPlayer . new ( )
var transitioning : bool = false
var shutting_down : bool = false
var new_profile_slot : int = 0
var _preview_store : SaveStore
var _preview_state : Dictionary
var _preview_revision : int = -1
var _preview_art : Dictionary = { }
var _preview_pending : bool = false
var _main_script : Script
var updates : GameUpdates
var _update_checking : bool = false
var _update_layer : CanvasLayer
var _update_page : GameUpdatePage
var _license_suspended : bool = false
var _services_started : bool = false
func _ready ( ) -> void :
 if OS . has_feature ( "android" ) :
  activation = GameLicense . new ( OS . get_unique_id ( ) , str ( ProjectSettings . get_setting ( "application/config/version" ) ) )
 content . load_tables ( )
 var catalog = ProfileCatalog . new ( save_root )
 var selection = ProfileCatalog . active_slot_name ( save_root )
 current = catalog . read_slots ( ) [ ProfileCatalog . slot_index ( selection ) ]
 settings = catalog . frontend_settings ( current )
 canvas = CanvasLayer . new ( )
 front = Control . new ( )
 music = AudioStreamPlayer . new ( )
 add_child ( canvas )
 canvas . add_child ( front )
 GameDisplay . fit_interface ( front )
 get_viewport ( ) . size_changed . connect ( func ( ) : GameDisplay . fit_interface ( front ) )
 front . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( music )
 music . volume_db = -12
 _button_audio . stream = LegacyFeedback . BUTTON_STREAM
 _button_audio . max_polyphony = 2
 add_child ( _button_audio )
 get_tree ( ) . auto_accept_quit = false
 get_tree ( ) . quit_on_go_back = false
 show_title ( )
 if activation != null :
  activation . attach ( self )
  activation . changed . connect ( _license_changed )
  _update_checking = true
  _start_online_services . call_deferred ( )
 var preloaded = get_node_or_null ( "TitleResources" )
 if preloaded != null : preloaded . queue_free ( )
 print ( "DSXY_FRONTEND_READY selected=%s exists=%s" % [ selection , not current . state . is_empty ( ) ] )
 if content . prefetch_enabled : _warm_after_title ( )
func _warm_after_title ( ) -> void :
 await RenderingServer . frame_post_draw
 if shutting_down : return
 _main_script = load ( "res://presentation/main.gd" )
 _preview_profile ( current )
func _clear_front ( ) -> void :
 for child in front . get_children ( ) :
  child . hide ( )
  child . queue_free ( )
 title = null
 page = null
 modal = null
func show_title ( ) -> void :
 _clear_front ( )
 front . show ( )
 title = LegacyTitle . new ( )
 front . add_child ( title )
 title . open ( content , activation != null )
 PresentationTiming . observe ( title , "LegacyTitle" , title . _construction_started , 6 )
 title . start_requested . connect ( start_from_title )
 title . options_requested . connect ( show_options )
 title . about_requested . connect ( show_about )
 title . entitlements_requested . connect ( show_entitlements )
 _play_title_music ( )
func start_from_title ( ) -> void :
 if is_instance_valid ( _update_page ) : return
 var started = Time . get_ticks_usec ( )
 show_profiles ( true )
 if not is_instance_valid ( page ) : return
 if is_instance_valid ( page . hero_select ) and page . hero_select . visible :
  PresentationTiming . observe ( page . hero_select , "title_start_hero" , started , 1 , { "save_frame_deferred" : true } )
  print ( "DSXY_PROFILE_ROUTE empty_to_hero slot=%d" % new_profile_slot )
 else :
  print ( "DSXY_PROFILE_ROUTE existing_or_unreadable_to_slots" )
func show_profiles ( direct_if_empty : bool = false ) -> void :
 if transitioning : return
 var upgrade_needed = activation != null and activation . needs_upgrade ( )
 _clear_front ( )
 front . show ( )
 page = LegacySavePage . new ( )
 page . open ( content , current , new_profile_slot if direct_if_empty and not upgrade_needed else -1 )
 page . allow_play = _allow_profile_play
 page . new_profile_settings = settings . duplicate ( true )
 page . closed . connect ( show_title )
 page . profile_requested . connect ( func ( store : SaveStore ) : _start_game . call_deferred ( store ) )
 page . profile_previewed . connect ( _preview_profile )
 page . profile_imported . connect ( func ( store : SaveStore ) :
  if store . directory == current . directory : current = store
  _preview_profile ( store ) )
 page . profile_deleted . connect ( func ( store : SaveStore ) :
  if store == current : current = page . stores [ page . selected ]
  if _preview_store != null and _preview_store . directory == store . directory :
   content . cancel_atlas_prefetch ( )
   _preview_store = null
   _preview_state = { }
   _preview_art . clear ( )
   _preview_pending = false )
 page . hero_selection_opened . connect ( func ( index : int ) : new_profile_slot = index )
 front . add_child ( page )
 _play_title_music ( )
func _preview_profile ( store : SaveStore ) -> void :
 if not content . prefetch_enabled or transitioning or store . state . is_empty ( ) : return
 if _preview_store != null and _preview_store . directory == store . directory and _preview_revision == store . revision and ( not store is TrialSaveStore or is_same ( _preview_state , store . state ) ) : return
 content . cancel_atlas_prefetch ( )
 var generation = content . room_request_generation ( )
 _preview_store = store
 _preview_state = store . state
 _preview_revision = store . revision
 _preview_art . clear ( )
 _preview_pending = true
 await get_tree ( ) . process_frame
 if generation != content . room_request_generation ( ) : return
 var scene = int ( store . state . get ( "scene_id" , 1 ) )
 var paths = CombatArena . room_resource_paths ( content , scene , store . state , true )
 var prepared = await content . prepare_room_resources ( paths , get_tree ( ) , scene , generation )
 if generation != content . room_request_generation ( ) : return
 _preview_art = prepared
 _preview_pending = false
func _start_game ( store : SaveStore , trial : bool = false ) -> void :
 if is_instance_valid ( game ) or transitioning : return
 var requested = Time . get_ticks_usec ( )
 if not store . open ( false ) or store . state . is_empty ( ) :
  if is_instance_valid ( page ) : page . _status ( store . last_error )
  return
 if not _allow_profile_play ( store ) : return
 var art : Dictionary = { }
 var cover : ColorRect
 if content . prefetch_enabled :
  _preview_profile ( store )
 transitioning = true
 if content . prefetch_enabled :
  cover = LegacyForm . loading_cover ( front , "正在读取存档…" )
  cover . color . a = 1.0
  front . process_mode = Node . PROCESS_MODE_DISABLED
  canvas . layer = 10
  while _preview_pending and not shutting_down : await get_tree ( ) . process_frame
  if shutting_down : return
  art = _preview_art
  _preview_art = { }
  _preview_store = null
  _preview_state = { }
 music . stop ( )
 if not trial :
  current = store
  settings = store . state . settings . duplicate ( true )
 if _main_script == null : _main_script = load ( "res://presentation/main.gd" )
 game = _main_script . new ( )
 game . content = content
 game . saves = store
 game . activation = activation
 game . profile_opened = true
 game . startup_art = art
 game . startup_requested_usec = requested
 game . profile_browser_requested . connect ( _return_to_profiles )
 game . trial_exit_requested . connect ( _return_from_trial )
 game . exit_requested . connect ( request_quit )
 if not art . is_empty ( ) : game . startup_completed . connect ( _finish_start_game . bind ( trial , cover ) , CONNECT_ONE_SHOT )
 add_child ( game )
 if art . is_empty ( ) : _finish_start_game ( trial , cover )
func _finish_start_game ( trial : bool , cover : Control ) -> void :
 if is_instance_valid ( cover ) : cover . queue_free ( )
 if not trial : _clear_front ( )
 front . hide ( )
 front . process_mode = Node . PROCESS_MODE_DISABLED
 canvas . layer = 1
 transitioning = false
func _start_trial ( hero : int ) -> void :
 var state = ProfileService . trial ( content , hero )
 if state . is_empty ( ) : return
 state . settings = settings . duplicate ( true )
 _start_game . call_deferred ( TrialSaveStore . new ( state ) , true )
func _return_to_profiles ( ) -> void :
 if transitioning : return
 transitioning = true
 game . process_mode = Node . PROCESS_MODE_DISABLED
 game . controls . reset ( )
 _finish_return . call_deferred ( false )
func _return_from_trial ( ) -> void :
 if transitioning : return
 transitioning = true
 game . process_mode = Node . PROCESS_MODE_DISABLED
 _finish_return . call_deferred ( true )
func _finish_return ( trial : bool ) -> void :
 _license_suspended = false
 if not trial :
  current = game . saves
  settings = current . state . settings . duplicate ( true )
 content . cancel_atlas_prefetch ( )
 game . free ( )
 game = null
 transitioning = false
 front . process_mode = Node . PROCESS_MODE_INHERIT
 if trial :
  front . show ( )
  _play_title_music ( )
  print ( "DSXY_HERO_TRIAL returned_to_selection" )
 else : show_profiles ( )
func _close_modal ( ) -> void :
 if is_instance_valid ( modal ) :
  modal . hide ( )
  modal . queue_free ( )
 modal = null
func show_options ( ) -> void :
 _close_modal ( )
 var options = LegacyOptions . new ( )
 options . open ( content , { "settings" : settings } , false , false )
 options . mouse_filter = Control . MOUSE_FILTER_STOP
 options . z_index = 100
 modal = options
 front . add_child ( options )
 options . closed . connect ( _close_modal )
 options . help_requested . connect ( show_help )
 options . exit_requested . connect ( _confirm_exit )
 options . setting_changed . connect ( func ( key : String , enabled : bool ) :
  if _save_setting ( key , enabled ) : options . accept_setting ( key , enabled )
  else :
   var notice = LegacyPopup . new ( )
   notice . open ( "设置保存失败，请检查存储空间。" )
   options . add_child ( notice ) )
func _save_setting ( key : String , enabled : bool ) -> bool :
 if not current . state . is_empty ( ) :
  var state = current . state . duplicate ( true )
  state . settings [ key ] = enabled
  if not current . commit ( state ) : return false
 else :
  var preferences = ConfigFile . new ( )
  var next = settings . duplicate ( )
  next [ key ] = enabled
  for name in next : preferences . set_value ( "settings" , name , next [ name ] )
  if DirAccess . make_dir_recursive_absolute ( ProjectSettings . globalize_path ( save_root ) ) != OK : return false
  var path = save_root + "/frontend_settings.cfg"
  if preferences . save ( path + ".tmp" ) != OK : return false
  if DirAccess . rename_absolute ( ProjectSettings . globalize_path ( path + ".tmp" ) , ProjectSettings . globalize_path ( path ) ) != OK : return false
 settings [ key ] = enabled
 if key == "music" : _play_title_music ( )
 return true
func show_help ( ) -> void :
 if not modal is LegacyOptions : show_options ( )
 ( modal as LegacyOptions ) . open_help ( )
func _allow_profile_play ( store : SaveStore ) -> bool :
 if is_instance_valid ( _update_page ) : return false
 if activation == null or activation . is_active ( ) : return true
 var stage = store . state . get ( "active_stage" , { } )
 if not activation . needs_upgrade ( ) and not ( stage is Dictionary and activation . requires_activation_for_stage ( stage ) ) :
  return true
 var panel = _open_license_panel ( )
 if activation . needs_upgrade ( ) :
  panel . cancelled . connect ( request_quit )
  panel . open_upgrade ( activation )
 else :
  panel . open ( activation , "继续当前挑战前请校验游戏密钥。" )
  panel . validated . connect ( _close_modal )
 return false
func show_entitlements ( ) -> void :
 if activation == null : return
 var started = Time . get_ticks_usec ( )
 var panel = _open_license_panel ( )
 panel . open_entitlements ( activation )
 panel . validated . connect ( show_entitlements )
 PresentationTiming . observe ( panel , "GameLicenseEntitlements" , started , -1 ,
  { "highest" : activation . is_active ( ) and activation . scope == GameLicense . ALL_VERSIONS and activation . expires_at == 0 } )
func _open_license_panel ( ) -> GameActivationPage :
 _close_modal ( )
 var panel = GameActivationPage . new ( )
 panel . dismissed . connect ( _close_modal )
 modal = panel
 front . add_child ( panel )
 return panel
func show_about ( ) -> void :
 _close_modal ( )
 var about = LegacyForm . new ( )
 about . configure ( content , 60 )
 about . mouse_filter = Control . MOUSE_FILTER_STOP
 about . z_index = 100
 about . add_original_backdrop ( )
 var frame = about . block ( 1 )
 ProfilePageSkin . page_heading ( about , 1 , "关于游戏" , Rect2 ( frame . get_center ( ) . x - 173 , frame . position . y + 17 , 346 , 56 ) , 32 )
 about . button ( 3 , _close_modal )
 var body = about . label ( 2 , "游戏名称：%s\n\n游戏类型：横版动作角色扮演\n\n作者：B站-日月不灭\n\n当前版本：西游斗神续作" % ProjectSettings . get_setting ( "application/config/name" ) , 25 , HORIZONTAL_ALIGNMENT_CENTER )
 body . position . y += 18
 body . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 modal = about
 front . add_child ( about )
func _confirm_exit ( ) -> void :
 _close_modal ( )
 var confirmation = LegacyConfirmation . new ( )
 confirmation . _build ( content , Vector2 ( 400 , 200 ) )
 confirmation . body . text = "[center]" + str ( content . read_json ( "ui/strings.json" ) . GT_GAME_EXIT ) + "[/center]"
 modal = confirmation
 front . add_child ( confirmation )
 confirmation . confirmed . connect ( request_quit )
func _play_title_music ( ) -> void :
 if not bool ( settings . get ( "music" , true ) ) :
  music . stop ( )
  return
 if music . playing : return
 var stream : AudioStreamMP3 = load ( LegacyLibrary . ROOT + "audio/mainmenu.mp3" )
 stream . loop = true
 music . stream = stream
 music . play ( )
func play_interface_button ( ) -> void :
 if bool ( settings . get ( "sound" , true ) ) : _button_audio . play ( )
func _notification ( what : int ) -> void :
 if what == NOTIFICATION_APPLICATION_RESUMED and _services_started and activation != null and not shutting_down :
  activation . invalidate ( )
  activation . refresh . call_deferred ( )
 if is_instance_valid ( _update_page ) and what in [ NOTIFICATION_WM_GO_BACK_REQUEST , NOTIFICATION_WM_CLOSE_REQUEST ] :
  request_quit ( )
  return
 if _license_suspended and what == NOTIFICATION_WM_GO_BACK_REQUEST :
  _cancel_network_license ( )
  return
 if not is_inside_tree ( ) or is_instance_valid ( game ) : return
 if what == NOTIFICATION_WM_CLOSE_REQUEST : request_quit ( )
 elif what == NOTIFICATION_WM_GO_BACK_REQUEST and not transitioning :
  if modal is LegacyOptions and modal . close_help ( ) : return
  if modal is GameActivationPage and modal . upgrading : request_quit ( )
  elif is_instance_valid ( modal ) : _close_modal ( )
  elif is_instance_valid ( page ) : page . request_close ( )
  elif is_instance_valid ( title ) : _confirm_exit ( )
func request_quit ( ) -> void :
 if shutting_down : return
 shutting_down = true
 process_mode = Node . PROCESS_MODE_DISABLED
 music . stop ( )
 music . stream = null
 _button_audio . stop ( )
 if is_instance_valid ( game ) : game . release_audio ( )
 await get_tree ( ) . create_timer ( 0.1 ) . timeout
 get_tree ( ) . quit ( )
func _start_online_services ( ) -> void :
 _services_started = true
 activation . refresh ( )
 var watchdog = Timer . new ( )
 watchdog . wait_time = 1.0
 add_child ( watchdog )
 watchdog . timeout . connect ( _license_changed )
 watchdog . start ( )
 updates = GameUpdates . new ( )
 var found = await updates . check ( self )
 _update_checking = false
 if shutting_down or not found : return
 _update_layer = CanvasLayer . new ( )
 _update_layer . layer = 200
 add_child ( _update_layer )
 var fitted = Control . new ( )
 _update_layer . add_child ( fitted )
 GameDisplay . fit_interface ( fitted )
 get_viewport ( ) . size_changed . connect ( func ( ) : GameDisplay . fit_interface ( fitted ) )
 _update_page = GameUpdatePage . new ( )
 fitted . add_child ( _update_page )
 _update_page . open ( updates )
 _update_page . cancelled . connect ( request_quit )
 _update_page . confirmed . connect ( func ( ) :
  var error = OS . shell_open ( str ( updates . pending . url ) )
  _update_page . message . text = "浏览器已打开，安装新版本后重新进入游戏。" if error == OK else "无法打开浏览器，请重试或取消退出。" )
func _license_changed ( ) -> void :
 if not shutting_down and modal is GameActivationPage and not _license_suspended and activation != null and not activation . is_active ( ) and modal . _form . get_node_or_null ( "HighestLicenseEntitlement" ) != null :
  show_entitlements . call_deferred ( )
 if shutting_down or transitioning or not is_instance_valid ( game ) or activation == null : return
 if game . _initializing or game . _preparing_room : return
 if _license_suspended :
  if activation . is_active ( ) :
   _close_modal ( )
   front . hide ( )
   front . process_mode = Node . PROCESS_MODE_DISABLED
   canvas . layer = 1
   _license_suspended = false
   game . process_mode = Node . PROCESS_MODE_INHERIT
  return
 if not activation . requires_activation_for_stage ( game . active_stage ) : return
 game . controls . reset ( )
 game . legacy_hud . reset_combat_input ( )
 game . world . reset_keys ( )
 game . _save_position ( )
 game . process_mode = Node . PROCESS_MODE_DISABLED
 _license_suspended = true
 front . process_mode = Node . PROCESS_MODE_INHERIT
 front . show ( )
 canvas . layer = 100
 var panel = _open_license_panel ( )
 panel . open ( activation , "当前卡密权益已失效，请联网校验或更换卡密后继续。" )
 panel . dismissed . connect ( _cancel_network_license )
func _cancel_network_license ( ) -> void :
 if not _license_suspended : return
 _close_modal ( )
 _license_suspended = false
 canvas . layer = 1
 _return_to_profiles ( )
