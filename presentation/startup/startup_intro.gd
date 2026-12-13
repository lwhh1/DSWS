extends Control
const CELESTIAL = preload ( "res://presentation/startup/startup_celestial.gd" )
const THEME = preload ( "res://presentation/startup/startup_theme.gd" )
const FLOW_NOISE = preload ( "res://assets/startup/fluid_noise.tres" )
const FRAME = preload ( "res://assets/startup/frame.png" )
const FLOW_MAP = preload ( "res://assets/startup/flow.png" )
const INTRO_DURATION : = 3.2
const FADE_DURATION : = 0.45
@export_file ( "*.tscn" ) var loading_scene : = "res://presentation/startup/loading.tscn"
var _celestial : Node2D
var _ribbon : Sprite2D
var _ribbon_material : ShaderMaterial
var _backdrop_material : ShaderMaterial
var _page : Control
var _retry_button : Button
var _elapsed : = 0.0
var _fade_elapsed : = 0.0
var _requested : = false
var _prepared : = false
var _completed : = false
var _view_size : = Vector2 . ZERO
var _last_load_status : = -1
var _last_load_log_msec : = 0
var _last_heartbeat_msec : = 0
func _ready ( ) -> void :
 StartupDiagnostics . record ( "intro_ready" )
 get_tree ( ) . auto_accept_quit = false
 get_tree ( ) . quit_on_go_back = false
 var started_usec : = Time . get_ticks_usec ( )
 THEME . start ( self )
 _build_animation ( )
 StartupDiagnostics . record ( "intro_animation_built" )
 get_viewport ( ) . size_changed . connect ( _relayout )
 _relayout ( )
 PresentationTiming . observe ( self , "StartupIntro" , started_usec )
 await get_tree ( ) . process_frame
 await get_tree ( ) . process_frame
 if process_mode != Node . PROCESS_MODE_DISABLED :
  _begin_preload ( )
func _build_animation ( ) -> void :
 var backdrop : = ColorRect . new ( )
 backdrop . name = "OpeningSky"
 _backdrop_material = ShaderMaterial . new ( )
 _backdrop_material . shader = preload ( "res://assets/startup/StartupIntro.gdshader" )
 _backdrop_material . set_shader_parameter ( "flow_noise" , FLOW_NOISE )
 backdrop . material = _backdrop_material
 add_child ( backdrop )
 backdrop . set_anchors_and_offsets_preset ( Control . PRESET_FULL_RECT )
 _ribbon = Sprite2D . new ( )
 _ribbon . name = "ConvergingEnergy"
 _ribbon . texture = FRAME
 _ribbon . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 _ribbon_material = ShaderMaterial . new ( )
 _ribbon_material . shader = preload ( "res://assets/startup/StartupRibbon.gdshader" )
 _ribbon_material . set_shader_parameter ( "flow_map" , FLOW_MAP )
 _ribbon_material . set_shader_parameter ( "flow_noise" , FLOW_NOISE )
 _ribbon . material = _ribbon_material
 add_child ( _ribbon )
 _celestial = CELESTIAL . new ( )
 _celestial . name = "OpeningSunMoon"
 add_child ( _celestial )
 _celestial . set_process ( false )
 _update_animation ( )
func _relayout ( ) -> void :
 _view_size = get_viewport ( ) . get_visible_rect ( ) . size
 _backdrop_material . set_shader_parameter ( "aspect" , _view_size . x / maxf ( _view_size . y , 1.0 ) )
 if is_instance_valid ( _retry_button ) :
  _retry_button . position = Vector2 ( _view_size . x * 0.5 - 210.0 , _view_size . y * 0.74 )
  _retry_button . size = Vector2 ( 420 , 48 )
 _update_animation ( )
func _update_animation ( ) -> void :
 if _view_size == Vector2 . ZERO :
  return
 var center : = _view_size * 0.5
 var width : = minf ( _view_size . x * 0.76 , _view_size . y * 1.5 )
 var entrance : = smoothstep ( 0.1 , 1.25 , _elapsed )
 var title_reveal : = smoothstep ( 0.9 , 1.8 , _elapsed )
 var retreat : = 1.0 - pow ( 1.0 - entrance , 2.0 )
 var distance : = lerpf ( _view_size . x * 0.64 , width * 0.43 , retreat )
 var arc : = sin ( entrance * PI ) * _view_size . y * 0.08
 var diameter : = width * 0.235
 _celestial . sun_root . position = center + Vector2 ( - distance , - arc )
 _celestial . moon_root . position = center + Vector2 ( distance , arc )
 _celestial . sun_root . scale = Vector2 . ONE * diameter / 381.0
 _celestial . moon_root . scale = Vector2 . ONE * diameter / 427.0
 _celestial . sun_root . modulate . a = smoothstep ( 0.05 , 0.65 , _elapsed )
 _celestial . moon_root . modulate . a = _celestial . sun_root . modulate . a
 _celestial . logo . position = center + Vector2 ( 0 , lerpf ( 14.0 , 0.0 , title_reveal ) )
 _celestial . logo . scale = Vector2 . ONE * width / 970.0 * lerpf ( 0.92 , 1.0 , title_reveal )
 _celestial . logo . modulate . a = title_reveal
 _ribbon . position = center
 _ribbon . scale = Vector2 . ONE * width / 1224.0 * lerpf ( 0.82 , 1.0 , title_reveal )
 _ribbon . modulate . a = smoothstep ( 0.35 , 1.5 , _elapsed ) * 0.85
 _celestial . set_elapsed ( _elapsed )
 _ribbon_material . set_shader_parameter ( "elapsed" , fposmod ( _elapsed * 2.0 , 24.0 ) )
 _backdrop_material . set_shader_parameter ( "elapsed" , _elapsed )
 if _fade_elapsed > 0.0 :
  var blend : = smoothstep ( 0.0 , FADE_DURATION , _fade_elapsed )
  for part in [ "sun_root" , "moon_root" , "logo" ] :
   var source : Node2D = _celestial . get ( part )
   var target : Node2D = _page . _celestial . get ( part )
   source . position = source . position . lerp ( target . position , blend )
   source . scale = source . scale . lerp ( target . scale , blend )
  modulate . a = 1.0 - blend
func _begin_preload ( ) -> void :
 StartupDiagnostics . record ( "intro_preload_requested" , { "path" : loading_scene } )
 if is_instance_valid ( _retry_button ) :
  _retry_button . hide ( )
 if not ResourceLoader . exists ( loading_scene , "PackedScene" ) :
  _fail ( "missing resource: " + loading_scene )
  return
 var request_error : = ResourceLoader . load_threaded_request ( loading_scene , "PackedScene" , false )
 if request_error != OK :
  _fail ( "load request failed: %s (%d)" % [ loading_scene , request_error ] )
  return
 _requested = true
 _last_load_status = -1
 _last_load_log_msec = 0
 set_process ( true )
func _process ( delta : float ) -> void :
 _elapsed += delta
 var now_msec : = Time . get_ticks_msec ( )
 if now_msec - _last_heartbeat_msec >= 10000 :
  StartupDiagnostics . record ( "intro_heartbeat" , { "elapsed_seconds" : snappedf ( _elapsed , 0.1 ) , "preload_requested" : _requested , "page_prepared" : _prepared , "viewport" : _view_size } )
  _last_heartbeat_msec = now_msec
 if _requested :
  var progress : = [ ]
  var status : = ResourceLoader . load_threaded_get_status ( loading_scene , progress )
  if status != _last_load_status or now_msec - _last_load_log_msec >= 5000 :
   var progress_value : = float ( progress [ 0 ] ) if not progress . is_empty ( ) else -1.0
   StartupDiagnostics . record ( "intro_preload_progress" , { "path" : loading_scene , "status" : status , "progress" : progress_value } )
   _last_load_status = status
   _last_load_log_msec = now_msec
  if status == ResourceLoader . THREAD_LOAD_LOADED :
   _requested = false
   var packed : = ResourceLoader . load_threaded_get ( loading_scene ) as PackedScene
   if packed == null :
    _fail ( "loaded resource is not a PackedScene: " + loading_scene )
   else :
    StartupDiagnostics . record ( "intro_preload_complete" , { "path" : loading_scene } )
    _prepare_page ( packed )
  elif status in [ ResourceLoader . THREAD_LOAD_FAILED , ResourceLoader . THREAD_LOAD_INVALID_RESOURCE ] :
   _fail ( "threaded resource load failed: %s (status %d)" % [ loading_scene , status ] )
 if _prepared :
  _page . _celestial . set_elapsed ( _elapsed )
  if _elapsed >= INTRO_DURATION :
   _fade_elapsed += delta
 _update_animation ( )
 if _fade_elapsed >= FADE_DURATION and not _completed :
  _finish_intro . call_deferred ( )
  _completed = true
func _prepare_page ( packed : PackedScene ) -> void :
 StartupDiagnostics . record ( "intro_page_instantiating" )
 _page = packed . instantiate ( )
 _page . prepare_only = true
 get_tree ( ) . root . add_child ( _page )
 get_tree ( ) . root . move_child ( _page , get_index ( ) )
 if not _page . visuals_ready :
  await _page . visuals_prepared
 if DisplayServer . get_name ( ) != "headless" :
  await RenderingServer . frame_post_draw
 _prepared = true
 StartupDiagnostics . record ( "intro_page_prepared" )
func _finish_intro ( ) -> void :
 if process_mode == Node . PROCESS_MODE_DISABLED : return
 StartupDiagnostics . record ( "intro_transition_to_loading" )
 var tree : = get_tree ( )
 var player : = get_node_or_null ( THEME . PLAYER_NAME )
 if player != null : player . reparent ( _page )
 tree . current_scene = _page
 _page . activate_from_intro ( )
 get_parent ( ) . remove_child ( self )
 queue_free ( )
 tree . scene_changed . emit ( )
func _fail ( reason : String = "" ) -> void :
 StartupDiagnostics . record ( "intro_preload_failed" , { "reason" : reason } )
 _collect_pending_load ( )
 set_process ( false )
 if not is_instance_valid ( _retry_button ) :
  _retry_button = Button . new ( )
  _retry_button . text = "加载页面准备失败，点击重试"
  _retry_button . add_theme_font_override ( "font" , load ( "res://assets/startup/body_font.ttf" ) )
  _retry_button . add_theme_font_size_override ( "font_size" , 20 )
  _retry_button . pressed . connect ( _begin_preload )
  add_child ( _retry_button )
 _retry_button . show ( )
 _relayout ( )
func _exit_tree ( ) -> void :
 _collect_pending_load ( )
 if is_instance_valid ( _page ) and get_tree ( ) . current_scene != _page :
  _page . queue_free ( )
func _notification ( what : int ) -> void :
 if what == NOTIFICATION_WM_CLOSE_REQUEST and process_mode != Node . PROCESS_MODE_DISABLED :
  THEME . request_quit ( self )
func _collect_pending_load ( ) -> void :
 if not _requested : return
 _requested = false
 if ResourceLoader . load_threaded_get_status ( loading_scene ) != ResourceLoader . THREAD_LOAD_INVALID_RESOURCE :
  ResourceLoader . load_threaded_get ( loading_scene )
