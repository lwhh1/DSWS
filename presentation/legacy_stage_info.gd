class_name LegacyStageInfo
extends LegacyForm
signal cancelled
signal confirmed ( stage : Dictionary )
signal settings_changed ( options : Dictionary )
const INSET = Color ( "c1101e32" )
var stage : Dictionary
var amount_button : Button
var speed_button : Button
var difficulty_button : Button
var challenge_button : Button
var close_button : Button
var monster_strip : HBoxContainer
var drop_strip : HBoxContainer
var amount_index : int = 0
var speed_index : int = 0
var difficulty_index : int = 0
var _spawn_summary : Label
func open ( content : LegacyLibrary , entry : Dictionary , role : int , options : Dictionary = { } ) -> void :
 var started = Time . get_ticks_usec ( )
 library = content
 stage = entry
 size = Vector2 ( 1280 , 720 )
 mouse_filter = MOUSE_FILTER_STOP
 z_index = 500
 var dim = _backdrop ( self , Rect2 ( Vector2 . ZERO , size ) , Color ( 0.02 , 0.035 , 0.065 , 0.74 ) )
 GameDisplay . keep_covered ( dim )
 var panel = ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 240 , 100 , 800 , 520 ) )
 panel . name = "StagePanel"
 ProfilePageSkin . heading ( panel , str ( stage . name ) , Rect2 ( 105 , 13 , 590 , 48 ) , 28 )
 close_button = ProfilePageSkin . button ( panel , "×" , Rect2 ( 732 , 43 , 35 , 35 ) , func ( ) : cancelled . emit ( ) )
 close_button . name = "CloseStageInfo"
 close_button . tooltip_text = "关闭"
 ArtTypography . heading ( ProfilePageSkin . label ( panel , "关卡怪物" , Rect2 ( 42 , 65 , 148 , 26 ) , 20 , ProfilePageSkin . GOLD ) , 20 )
 var landscape = _backdrop ( panel , Rect2 ( 42 , 94 , 716 , 126 ) , INSET )
 landscape . clip_contents = true
 var illustration : Array = library . row ( 19 , int ( stage . id ) ) . values [ 4 ]
 var view = LegacyActor . new ( )
 view . configure ( library , int ( illustration [ 0 ] ) , true )
 view . show_sequence ( int ( illustration [ 1 ] ) , 0 )
 landscape . add_child ( view )
 _place_art ( view , Rect2 ( Vector2 . ZERO , landscape . size ) , true )
 view . modulate = Color ( 0.52 , 0.64 , 0.82 , 0.38 )
 monster_strip = _strip ( panel , Rect2 ( 48 , 96 , 704 , 121 ) )
 ProfilePageSkin . label ( panel , "怪物数量" , Rect2 ( 52 , 241 , 108 , 40 ) , 21 )
 amount_button = ProfilePageSkin . button ( panel , "" , Rect2 ( 166 , 241 , 160 , 40 ) , _next_amount )
 amount_button . name = "MonsterAmount"
 ProfilePageSkin . label ( panel , "出怪倍速" , Rect2 ( 433 , 241 , 115 , 40 ) , 21 )
 speed_button = ProfilePageSkin . button ( panel , "" , Rect2 ( 555 , 241 , 182 , 40 ) , _next_speed )
 speed_button . name = "SpawnSpeed"
 _spawn_summary = ProfilePageSkin . label ( panel , "" , Rect2 ( 52 , 287 , 370 , 34 ) , 17 , ProfilePageSkin . MUTED )
 ProfilePageSkin . label ( panel , "难度" , Rect2 ( 433 , 285 , 115 , 34 ) , 21 )
 difficulty_button = ProfilePageSkin . button ( panel , "" , Rect2 ( 555 , 285 , 182 , 34 ) , _next_difficulty )
 difficulty_button . name = "StageDifficulty"
 set_options ( options )
 ArtTypography . heading ( ProfilePageSkin . label ( panel , "掉落预览" , Rect2 ( 42 , 322 , 148 , 26 ) , 20 , ProfilePageSkin . GOLD ) , 20 )
 _backdrop ( panel , Rect2 ( 42 , 353 , 716 , 84 ) , INSET )
 drop_strip = _strip ( panel , Rect2 ( 48 , 353 , 704 , 84 ) )
 var info = StageRules . stage_info ( library , stage , role )
 for enemy in info . enemies : _add_monster ( enemy )
 for item in info . drops : _add_drop ( int ( item [ 0 ] ) , int ( item [ 1 ] ) )
 if info . drops . is_empty ( ) : ProfilePageSkin . label ( panel , "无可预览掉落" , Rect2 ( 59 , 370 , 500 , 40 ) , 18 , ProfilePageSkin . MUTED )
 challenge_button = ProfilePageSkin . button ( panel , "挑战" , Rect2 ( 588 , 453 , 162 , 46 ) , _challenge )
 challenge_button . name = "ConfirmChallenge"
 ProfilePageSkin . skin_button ( challenge_button , "挑战" , true )
 ready . connect ( func ( ) : PresentationTiming . observe ( self , "LegacyStageInfo" , started , -1 ,
  { "stage" : int ( stage . id ) , "monsters" : monster_strip . get_child_count ( ) , "drops" : drop_strip . get_child_count ( ) } ) , CONNECT_ONE_SHOT )
func _backdrop ( parent : Control , rect : Rect2 , color : Color ) -> ColorRect :
 var background = ColorRect . new ( )
 background . color = color
 background . position = rect . position
 background . size = rect . size
 background . mouse_filter = MOUSE_FILTER_IGNORE
 parent . add_child ( background )
 return background
func _strip ( parent : Control , rect : Rect2 ) -> HBoxContainer :
 var scroll = ScrollContainer . new ( )
 scroll . position = rect . position
 scroll . size = rect . size
 scroll . scroll_deadzone = 8
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_AUTO
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 parent . add_child ( scroll )
 var strip = HBoxContainer . new ( )
 strip . mouse_filter = MOUSE_FILTER_PASS
 strip . add_theme_constant_override ( "separation" , 7 )
 scroll . add_child ( strip )
 return strip
func _add_monster ( enemy : Dictionary ) -> void :
 var card = Panel . new ( )
 card . custom_minimum_size = Vector2 ( 126 , 108 )
 card . mouse_filter = MOUSE_FILTER_PASS
 card . tooltip_text = str ( enemy . name )
 card . add_theme_stylebox_override ( "panel" , ProfilePageSkin . record ( bool ( enemy . boss ) ) )
 monster_strip . add_child ( card )
 var portrait = LegacyActor . new ( )
 portrait . allow_empty_action_frame = true
 portrait . configure ( library , int ( enemy . animation ) , false , int ( enemy . action ) )
 if portrait . commands . is_empty ( ) : portrait . play ( 10 )
 portrait . playing = false
 card . add_child ( portrait )
 _place_art ( portrait , Rect2 ( 8 , 4 , 110 , 77 ) )
 var caption = ProfilePageSkin . label ( card , str ( enemy . name ) , Rect2 ( 5 , 79 , 116 , 24 ) , 15 ,
  ProfilePageSkin . GOLD if bool ( enemy . boss ) else ProfilePageSkin . INK )
 caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 caption . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
func _add_drop ( table : int , item : int ) -> void :
 var caption = str ( library . row ( table , item ) . values [ 0 ] )
 var card = Panel . new ( )
 card . name = "Drop%d_%d" % [ table , item ]
 card . custom_minimum_size = Vector2 ( 104 , 71 )
 card . mouse_filter = MOUSE_FILTER_PASS
 card . tooltip_text = caption
 card . add_theme_stylebox_override ( "panel" , ProfilePageSkin . record ( false ) )
 drop_strip . add_child ( card )
 var icon = item_icon ( table , item , Vector2 . ZERO , card )
 if icon != null : _place_art ( icon , Rect2 ( 29 , 3 , 46 , 43 ) )
 var quality = clampi ( item_quality ( table , item ) , 0 , LegacySundryWiki . QUALITY_COLORS . size ( ) - 1 )
 var label = ProfilePageSkin . label ( card , caption , Rect2 ( 4 , 47 , 96 , 20 ) , 14 , LegacySundryWiki . QUALITY_COLORS [ quality ] . lightened ( 0.22 ) )
 label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 label . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
func _place_art ( art : LegacyActor , rect : Rect2 , cover : bool = false ) -> void :
 var bounds = Rect2 ( )
 for command in art . commands :
  var dimensions : Vector2 = command [ 4 ] if command . size ( ) > 4 else command [ 1 ] . size
  var transform : Transform2D = command [ 2 ]
  var part = transform * Rect2 ( - dimensions * 0.5 , dimensions )
  bounds = bounds . merge ( part ) if bounds . has_area ( ) else part
 if not bounds . has_area ( ) : return
 var factors = rect . size / bounds . size
 var zoom = maxf ( factors . x , factors . y ) if cover else minf ( 1.0 , minf ( factors . x , factors . y ) )
 art . scale = Vector2 . ONE * zoom
 art . position = rect . get_center ( ) - bounds . get_center ( ) * zoom
func _next_amount ( ) -> void :
 amount_index = ( amount_index + 1 ) % StageRules . SPAWN_AMOUNTS . size ( )
 _options_changed ( )
func _next_speed ( ) -> void :
 speed_index = ( speed_index + 1 ) % StageRules . SPAWN_SPEEDS . size ( )
 _options_changed ( )
func _next_difficulty ( ) -> void :
 difficulty_index = ( difficulty_index + 1 ) % StageRules . DIFFICULTY_NAMES . size ( )
 _options_changed ( )
func set_options ( options : Dictionary ) -> void :
 var saved = options if StageRules . valid_shared_options ( options ) else { "amount" : 1 , "speed" : 1 , "difficulty" : 0 }
 amount_index = StageRules . SPAWN_AMOUNTS . find ( int ( saved . amount ) )
 speed_index = StageRules . SPAWN_SPEEDS . find ( int ( saved . speed ) )
 difficulty_index = int ( saved . difficulty )
 _update_options ( )
func _options_changed ( ) -> void :
 _update_options ( )
 settings_changed . emit ( { "amount" : StageRules . SPAWN_AMOUNTS [ amount_index ] ,
  "speed" : StageRules . SPAWN_SPEEDS [ speed_index ] , "difficulty" : difficulty_index } )
func _update_options ( ) -> void :
 amount_button . text = "×%d  ›" % StageRules . SPAWN_AMOUNTS [ amount_index ]
 speed_button . text = "×%d  ›" % StageRules . SPAWN_SPEEDS [ speed_index ]
 difficulty_button . text = "%s  ×%s  ›" % [ StageRules . DIFFICULTY_NAMES [ difficulty_index ] ,
  str ( float ( StageRules . DIFFICULTY_PERCENT [ difficulty_index ] ) / 100.0 ) ]
 _spawn_summary . text = "原版出怪" if amount_index == 0 and speed_index == 0 else "倍率作用于普通怪物"
func _challenge ( ) -> void :
 confirmed . emit ( StageRules . apply_options ( stage , { "amount" : StageRules . SPAWN_AMOUNTS [ amount_index ] ,
  "speed" : StageRules . SPAWN_SPEEDS [ speed_index ] , "difficulty" : difficulty_index } ) )
func _unhandled_key_input ( event : InputEvent ) -> void :
 if event is InputEventKey and event . keycode == KEY_ESCAPE and event . pressed and not event . echo :
  get_viewport ( ) . set_input_as_handled ( )
  cancelled . emit ( )
