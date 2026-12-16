extends Control
const CELESTIAL = preload ( "res://presentation/startup/startup_celestial.gd" )
const THEME = preload ( "res://presentation/startup/startup_theme.gd" )
const ART_SOURCE_SIZE : = Vector2 ( 1672.0 , 940.0 )
const ART_SUN_CENTER : = Vector2 ( 194.0 , 444.0 )
const ART_MOON_CENTER : = Vector2 ( 1478.0 , 444.0 )
const BODY_FONT = preload ( "res://assets/startup/body_font.ttf" )
const BACKGROUND = preload ( "res://assets/startup/background.png" )
const TITLE_ART = preload ( "res://assets/startup/game_title.png" )
const INTRODUCTION : = [
 "日月同辉，妖魔再现西行路。踏上三界历险，随剧情结识灵猴、神将、妖狐和骨魅，迎战一路镇守关卡的首领。" ,
 "用连招与技能闯关，收集装备、培养斗魂，借变身之力斩妖除魔。主线关卡可选择难度、怪物数量和出怪速度。" ,
 "游戏支持离线游玩。进度保存在本机，也可在存档页导入和导出。"
]
signal visuals_prepared
@export_file ( "*.tscn" ) var next_scene : = "res://main.tscn"
var prepare_only : = false
var visuals_ready : = false
var _celestial : Node2D
var _background : TextureRect
var _background_material : ShaderMaterial
var _art_rect : = Rect2 ( )
var _panel : Panel
var _heading : Label
var _rule : TextureRect
var _scroll : ScrollContainer
var _enter_button : Button
var _bar : ProgressBar
var _status : Label
var _percentage : Label
var _detail : Label
var _menu_request_pending : = false
var _failed : = false
var _transitioning : = false
var _ready_app : Node
var _elapsed : = 0.0
var _last_load_status : = -1
var _last_load_log_msec : = 0
func _ready ( ) -> void :
 StartupDiagnostics . record ( "loading_scene_ready" )
 get_tree ( ) . auto_accept_quit = false
 get_tree ( ) . quit_on_go_back = false
 _build_interface ( )
 get_viewport ( ) . size_changed . connect ( _relayout )
 _relayout ( )
 await get_tree ( ) . process_frame
 await get_tree ( ) . process_frame
 visuals_ready = true
 visuals_prepared . emit ( )
 if not prepare_only :
  _begin_loading ( )
func activate_from_intro ( ) -> void :
 StartupDiagnostics . record ( "loading_scene_activated" )
 prepare_only = false
 _relayout ( )
 PresentationTiming . observe ( self , "StartupLoading" , Time . get_ticks_usec ( ) )
 await get_tree ( ) . process_frame
 await get_tree ( ) . process_frame
 _begin_loading ( )
func _build_interface ( ) -> void :
 var background : = TextureRect . new ( )
 background . name = "Background"
 background . texture = BACKGROUND
 background . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 background . stretch_mode = TextureRect . STRETCH_KEEP_ASPECT_COVERED
 background . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 background . mouse_filter = Control . MOUSE_FILTER_IGNORE
 _background = background
 _background_material = ShaderMaterial . new ( )
 _background_material . shader = preload ( "res://assets/startup/StartupEnergy.gdshader" )
 _background_material . set_shader_parameter ( "source_size" , ART_SOURCE_SIZE )
 _background_material . set_shader_parameter ( "sun_center" , ART_SUN_CENTER )
 _background_material . set_shader_parameter ( "moon_center" , ART_MOON_CENTER )
 background . material = _background_material
 add_child ( background )
 background . set_anchors_and_offsets_preset ( Control . PRESET_FULL_RECT )
 _celestial = CELESTIAL . new ( )
 _celestial . name = "Celestial"
 add_child ( _celestial )
 _celestial . set_logo ( TITLE_ART , true )
 _panel = Panel . new ( )
 _panel . name = "GameIntroduction"
 _panel . add_theme_stylebox_override ( "panel" , _box ( Color ( 0.015 , 0.035 , 0.075 , 0.93 ) , Color ( "718792" ) , 12 ) )
 add_child ( _panel )
 _heading = _label ( _panel , "游戏简介" , 27 , Color ( "f9edcf" ) )
 ArtTypography . heading ( _heading , 27 )
 _heading . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 _rule = TextureRect . new ( )
 _rule . texture = _gradient ( )
 _rule . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 _rule . mouse_filter = Control . MOUSE_FILTER_IGNORE
 _panel . add_child ( _rule )
 _enter_button = Button . new ( )
 _enter_button . name = "EnterGame"
 ProfilePageSkin . skin_button ( _enter_button , "进入游戏" , true )
 _enter_button . disabled = true
 ArtTypography . menu ( _enter_button , 20 )
 _enter_button . focus_mode = Control . FOCUS_NONE
 _enter_button . pressed . connect ( _on_enter_pressed )
 add_child ( _enter_button )
 _scroll = ScrollContainer . new ( )
 _scroll . name = "IntroductionScroll"
 _scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 _scroll . scroll_deadzone = 8
 _panel . add_child ( _scroll )
 var scroll_bar : = _scroll . get_v_scroll_bar ( )
 scroll_bar . add_theme_stylebox_override ( "scroll" , _box ( Color ( "11283c" ) , Color . TRANSPARENT , 3 ) )
 for state in [ "grabber" , "grabber_highlight" , "grabber_pressed" ] :
  var thumb : = _box ( Color ( "7cabc2" ) , Color . TRANSPARENT , 3 )
  thumb . content_margin_left = 3.0
  thumb . content_margin_right = 3.0
  scroll_bar . add_theme_stylebox_override ( state , thumb )
 var entries : = VBoxContainer . new ( )
 entries . size_flags_horizontal = Control . SIZE_EXPAND_FILL
 entries . add_theme_constant_override ( "separation" , 13 )
 _scroll . add_child ( entries )
 for entry in INTRODUCTION :
  var paragraph : = _label ( entries , entry , 18 , Color ( "dce7f0" ) )
  paragraph . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
  paragraph . size_flags_horizontal = Control . SIZE_EXPAND_FILL
  paragraph . add_theme_constant_override ( "line_spacing" , 5 )
 _bar = ProgressBar . new ( )
 _bar . name = "LoadingProgress"
 _bar . max_value = 1.0
 _bar . step = 0.001
 _bar . show_percentage = false
 _bar . mouse_filter = Control . MOUSE_FILTER_IGNORE
 _bar . add_theme_stylebox_override ( "background" , _box ( Color ( "071524" ) , Color ( "75868b" ) , 6 ) )
 var fill : = StyleBoxTexture . new ( )
 fill . texture = _gradient ( )
 _bar . add_theme_stylebox_override ( "fill" , fill )
 add_child ( _bar )
 _status = _label ( self , "正在准备游戏资源…" , 18 , Color ( "e6edf5" ) )
 _status . name = "LoadingStatus"
 _percentage = _label ( self , "0%" , 20 , Color ( "ffe4b1" ) )
 _percentage . name = "LoadingPercentage"
 _percentage . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 _detail = _label ( self , "" , 14 , Color ( "a7bdce" ) )
 _detail . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 for label in [ _status , _percentage , _detail ] :
  label . add_theme_color_override ( "font_outline_color" , Color ( 0.015 , 0.035 , 0.075 , 0.95 ) )
  label . add_theme_constant_override ( "outline_size" , 4 )
func _label ( parent : Node , message : String , font_size : int , tint : Color ) -> Label :
 var label : = Label . new ( )
 label . text = message
 label . add_theme_font_override ( "font" , BODY_FONT )
 label . add_theme_font_size_override ( "font_size" , font_size )
 label . add_theme_color_override ( "font_color" , tint )
 label . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 label . mouse_filter = Control . MOUSE_FILTER_IGNORE
 parent . add_child ( label )
 return label
func _box ( fill : Color , border : Color , radius : int ) -> StyleBoxFlat :
 var style : = StyleBoxFlat . new ( )
 style . bg_color = fill
 style . border_color = border
 style . set_border_width_all ( 1 )
 style . set_corner_radius_all ( radius )
 return style
func _gradient ( ) -> GradientTexture2D :
 var gradient : = Gradient . new ( )
 gradient . offsets = PackedFloat32Array ( [ 0.0 , 0.48 , 1.0 ] )
 gradient . colors = PackedColorArray ( [ Color ( "f5b94f" ) , Color ( "f4eed2" ) , Color ( "6acaff" ) ] )
 var texture : = GradientTexture2D . new ( )
 texture . gradient = gradient
 texture . width = 512
 texture . height = 16
 texture . fill_from = Vector2 ( 0 , 0 )
 texture . fill_to = Vector2 ( 1 , 0 )
 return texture
func _place ( control : Control , rect : Rect2 ) -> void :
 control . position = rect . position
 control . size = rect . size
func _relayout ( ) -> void :
 var viewport : = get_viewport ( )
 var view : = viewport . get_visible_rect ( )
 var safe : = view . grow ( -16.0 )
 if OS . has_feature ( "android" ) or OS . has_feature ( "ios" ) :
  var physical : = Rect2 ( DisplayServer . get_display_safe_area ( ) )
  var local : = ( viewport . get_screen_transform ( ) . affine_inverse ( ) * physical ) . intersection ( view )
  if local . size . x > 200.0 and local . size . y > 280.0 : safe = local . grow ( -16.0 )
 var panel_width : = clampf ( safe . size . x * 0.54 , 500.0 , 650.0 )
 panel_width = minf ( panel_width , safe . size . x - 48.0 )
 var panel_size : = Vector2 ( panel_width , minf ( 314.0 , safe . size . y - 246.0 ) )
 var panel_rect : = Rect2 ( safe . get_center ( ) - panel_size * 0.5 + Vector2 ( 0 , 10 ) , panel_size )
 _place ( _panel , panel_rect )
 var view_size : = view . size
 var source_size : = _background . texture . get_size ( )
 var cover_scale : = maxf ( view_size . x / source_size . x , view_size . y / source_size . y )
 var covered_size : = source_size * cover_scale
 _art_rect = Rect2 ( ( view_size - covered_size ) * 0.5 , covered_size )
 _celestial . arrange ( safe , _art_rect )
 _celestial . logo . scale = Vector2 . ONE * minf ( panel_width / TITLE_ART . get_width ( ) , 104.0 / TITLE_ART . get_height ( ) )
 _place ( _heading , Rect2 ( 26 , 14 , panel_width - 52 , 40 ) )
 _place ( _rule , Rect2 ( 26 , 65 , panel_width - 52 , 1 ) )
 _place ( _scroll , Rect2 ( 28 , 80 , panel_width - 56 , panel_size . y - 106 ) )
 var bar_width : = minf ( 1120.0 , safe . size . x * 0.78 )
 var bar_left : = safe . get_center ( ) . x - bar_width * 0.5
 var bar_top : = safe . end . y - 43.0
 var button_width : = 168.0
 _place ( _status , Rect2 ( bar_left , bar_top - 49 , ( bar_width - button_width ) * 0.5 - 16.0 , 39 ) )
 _place ( _enter_button , Rect2 ( safe . get_center ( ) . x - button_width * 0.5 , bar_top - 49 , button_width , 39 ) )
 _place ( _percentage , Rect2 ( bar_left + bar_width - 90 , bar_top - 49 , 90 , 39 ) )
 _place ( _bar , Rect2 ( bar_left , bar_top , bar_width , 12 ) )
 _place ( _detail , Rect2 ( bar_left , bar_top + 20 , bar_width , 22 ) )
func _begin_loading ( ) -> void :
 if process_mode == Node . PROCESS_MODE_DISABLED : return
 StartupDiagnostics . record ( "game_scene_load_requested" , { "path" : next_scene } )
 THEME . start ( self )
 _failed = false
 _bar . value = 0.0
 _percentage . text = "0%"
 _status . text = "正在加载游戏资源…"
 _detail . text = ""
 _enter_button . text = "进入游戏"
 _enter_button . disabled = true
 if not ResourceLoader . exists ( next_scene , "PackedScene" ) :
  _fail ( "找不到游戏资源，请检查游戏文件后重试。 missing resource: " + next_scene )
  return
 var request_error : = ResourceLoader . load_threaded_request ( next_scene , "PackedScene" , false )
 if request_error != OK :
  _fail ( "暂时无法加载游戏，请点击「重新加载」。 load request error: %d" % request_error )
  return
 _menu_request_pending = true
 _last_load_status = -1
 _last_load_log_msec = 0
func _process ( delta : float ) -> void :
 _elapsed += delta
 _background_material . set_shader_parameter ( "elapsed" , fposmod ( _elapsed , 12.0 ) )
 if not _menu_request_pending : return
 var progress : = [ ]
 var status : = ResourceLoader . load_threaded_get_status ( next_scene , progress )
 var now_msec : = Time . get_ticks_msec ( )
 if status != _last_load_status or now_msec - _last_load_log_msec >= 5000 :
  var progress_value : = float ( progress [ 0 ] ) if not progress . is_empty ( ) else -1.0
  StartupDiagnostics . record ( "game_scene_load_progress" , { "path" : next_scene , "status" : status , "progress" : progress_value } )
  _last_load_status = status
  _last_load_log_msec = now_msec
 if not progress . is_empty ( ) : _set_progress ( float ( progress [ 0 ] ) * 0.8 )
 if status == ResourceLoader . THREAD_LOAD_LOADED :
  var packed : = ResourceLoader . load_threaded_get ( next_scene ) as PackedScene
  _menu_request_pending = false
  if packed == null :
   _fail ( "游戏资源无法使用，请检查游戏文件后重试。" )
   return
  StartupDiagnostics . record ( "game_scene_load_complete" , { "path" : next_scene } )
  _prepare_title ( packed )
 elif status in [ ResourceLoader . THREAD_LOAD_FAILED , ResourceLoader . THREAD_LOAD_INVALID_RESOURCE ] :
  _fail ( "游戏资源加载失败，请点击「重新加载」。 status: %d" % status )
func _prepare_title ( packed : PackedScene ) -> void :
 _set_progress ( 0.8 )
 await get_tree ( ) . process_frame
 if process_mode == Node . PROCESS_MODE_DISABLED : return
 StartupDiagnostics . record ( "game_scene_instantiating" )
 var candidate : = packed . instantiate ( )
 if not candidate is OfflineApplication :
  if candidate != null : candidate . free ( )
  _fail ( "游戏资源无法使用，请检查游戏文件后重试。" )
  return
 _ready_app = candidate
 var tables : Variant = candidate . content . read_json ( "tables.json" )
 if not tables is Array or tables . is_empty ( ) :
  _fail ( "游戏数据无法读取，请点击「重新加载」。" )
  return
 StartupDiagnostics . record ( "game_data_ready" , { "table_count" : tables . size ( ) } )
 _bar . value = 1.0
 _percentage . text = "100%"
 _status . text = "加载完成"
 _enter_button . disabled = false
 await get_tree ( ) . process_frame
 if DisplayServer . get_name ( ) != "headless" :
  await RenderingServer . frame_post_draw
 if process_mode == Node . PROCESS_MODE_DISABLED : return
 var screen_point : = get_viewport ( ) . get_screen_transform ( ) * _enter_button . get_global_rect ( ) . get_center ( )
 print ( "DSXY_STARTUP_GATE " + JSON . stringify ( { "x" : roundi ( screen_point . x ) , "y" : roundi ( screen_point . y ) } ) )
func _set_progress ( value : float ) -> void :
 _bar . value = maxf ( _bar . value , minf ( value , 0.99 ) )
 _percentage . text = "%d%%" % floori ( _bar . value * 100.0 )
func _exit_tree ( ) -> void :
 _release_menu_request ( )
 if is_instance_valid ( _ready_app ) : _ready_app . free ( )
func _notification ( what : int ) -> void :
 if what == NOTIFICATION_WM_CLOSE_REQUEST and not prepare_only and process_mode != Node . PROCESS_MODE_DISABLED :
  THEME . request_quit ( self )
func _release_menu_request ( ) -> void :
 if _menu_request_pending :
  _menu_request_pending = false
  if ResourceLoader . load_threaded_get_status ( next_scene ) != ResourceLoader . THREAD_LOAD_INVALID_RESOURCE :
   ResourceLoader . load_threaded_get ( next_scene )
func _enter_menu ( ) -> void :
 StartupDiagnostics . record ( "enter_game_pressed" )
 _transitioning = true
 _status . text = "加载完成，正在进入游戏…"
 _enter_button . disabled = true
 await THEME . fade_out ( self )
 await get_tree ( ) . process_frame
 await get_tree ( ) . process_frame
 if process_mode == Node . PROCESS_MODE_DISABLED : return
 var candidate : = _ready_app
 _ready_app = null
 var error : = get_tree ( ) . change_scene_to_node ( candidate )
 if error != OK :
  _ready_app = candidate
  _transitioning = false
  THEME . start ( self )
  _fail ( "暂时无法进入游戏，请点击「重新加载」。" )
func _on_enter_pressed ( ) -> void :
 if _transitioning or prepare_only : return
 if _failed :
  _begin_loading ( )
  return
 if _ready_app != null :
  _enter_menu ( )
func _fail ( message : String ) -> void :
 StartupDiagnostics . record ( "game_scene_load_failed" , { "message" : message } )
 _release_menu_request ( )
 if is_instance_valid ( _ready_app ) : _ready_app . free ( )
 _ready_app = null
 _failed = true
 _status . text = "加载失败"
 _detail . text = message
 _enter_button . text = "重新加载"
 _enter_button . disabled = false