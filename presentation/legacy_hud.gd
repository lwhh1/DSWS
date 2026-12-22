class_name LegacyHUD
extends Control
const HeroPowerDisplay = preload ( "res://presentation/legacy_hero_power.gd" )
const BOTTOM_MOVE_SECONDS = 0.2
const TOWN_SKILL_HINTS = [ 29 , 75 ]
signal action_requested ( action : String )
signal combat_key ( key : int )
signal combat_key_released ( key : int )
signal combat_key_cancelled ( key : int )
signal power_changed ( delta : int , anchor : Control )
var combat_buttons : Array [ LegacyUIButton ] = [ ]
var combat_enabled : bool = true :
 set ( value ) :
  combat_enabled = value
  for button in combat_buttons : button . touch_enabled = value
var content : LegacyLibrary
var form : LegacyForm
var town : bool = false
var hero_id : int = -1
var level_label : Label
var coin_label : Label
var ingot_label : Label
var power_label : Label
var xp_label : Label
var _displayed_xp = Vector2i ( -1 , -1 )
var _power_profile : Dictionary = { }
var _last_power : int = -1
var hp_bar : TextureProgressBar
var xp_bar : TextureProgressBar
var resource_bar : TextureProgressBar
var _role_resource_frame : LegacyUIButton
var _soul_health_frame : LegacyUIButton
var bottom_nodes : Dictionary = { }
var bottom_open : bool = false
var _bottom_tween : Tween
var _bottom_toggle : LegacyUIButton
var combo_nodes : Array [ LegacyUIButton ] = [ ]
var skill_buttons : Array [ LegacyUIButton ] = [ ]
var skill_icons : Dictionary = { }
var _skill_icon_pool : Dictionary = { }
var skill_cooldowns : Array [ LegacySkillCooldown ] = [ ]
var exclusive_button : LegacyUIButton
var attack_button : LegacyUIButton
var exclusive_hint : LegacyUIButton
var skill_bank : int = 0
var skill_switch : LegacyUIButton
var soul_button : LegacyUIButton
var _soul_ready_ring : LegacyUIButton
var soul_time : TextureProgressBar
var soul_time_frame : LegacyUIButton
var soul_health : TextureProgressBar
var _soul_layout : bool = false
var _sword_mode : bool = false
var _profile : Dictionary
var _battle : CombatArena
var _battle_scene : int = -1
var _boss_health : LegacyBossHealth
var _rush_progress : Label
var _activity_clock : Array [ Label ] = [ ]
var _clock_frames : int = -1
var _skill_rows = PackedInt32Array ( )
var _skill_state_valid : bool = false
var _learned_skills : Dictionary = { }
var _bound_skills : Dictionary = { }
var _trial_skills : bool = false
var _skill_link_revision : int = -1
var _skill_hint_state : Array = [ ]
var _can_learn_skill : bool = false
var _quest_reward_hint : LegacyUIButton
var _story_route_hint : Button
var _protection_bar : CombatProtectionBar
func configure ( library : LegacyLibrary ) -> void :
 content = library
 mouse_filter = Control . MOUSE_FILTER_IGNORE
 size = Vector2 ( 1280 , 720 )
static func collect_opening_art ( library : LegacyLibrary , paths : Dictionary , profile : Dictionary , is_town : bool ) -> void :
 var hero = int ( profile . hero )
 var forms : Array = library . read_json ( "ui/forms.json" ) . forms
 var groups : Dictionary
 if is_town :
  groups = { 31 : [ 1 , 2 , 8 , 9 , 11 , 14 , 22 , 24 , 25 , 26 , 27 , 29 , 30 , 32 , 33 , 34 , 35 , 36 , 37 , 39 ,
   41 , 42 , 46 , 47 , 48 , 49 , 50 , 53 , 54 , 65 , 68 , 69 , 70 , 71 , 74 , 75 , 76 , 77 , 82 , 83 , 84 , 85 ] }
  paths [ LegacyLibrary . UI_ART_ROOT + "hud/heroXP.png" ] = true
 else :
  groups = { 14 : [ 3 , 4 , 5 , 7 , 10 , 20 , 21 , 22 , 23 , 24 , 30 , 31 , 45 , 50 , 55 , 56 , 57 , 58 ] }
  match hero :
   0 : groups [ 14 ] . append_array ( [ 18 , 19 , 25 , 27 , 28 , 29 ] )
   1 : groups [ 30 ] = [ 1 , 2 , 3 , 4 , 5 , 6 , 7 , 8 ]
   2 : groups [ 74 ] = [ 1 , 2 , 3 , 4 , 8 , 9 ]
   3 : groups [ 75 ] = [ 1 , 2 , 3 , 4 , 5 , 9 ]
  for file in [ "hp1.png" , "lv.png" , "sjlingqitiao.png" , "joy_back.png" , "joy_mid.png" ] :
   paths [ LegacyLibrary . UI_ART_ROOT + "hud/" + file ] = true
  for key in 8 :
   var row = SkillRules . assigned_row ( library , profile , key )
   if row < 0 : continue
   for linked_row in skill_icon_rows ( library , profile , row ) :
    var icon : Array = library . row ( 6 , linked_row ) . values [ 26 ]
    library . collect_skill_art ( paths , int ( icon [ 0 ] ) , int ( icon [ 1 ] ) )
  var soul_row = SoulService . linked_row ( library , int ( profile . get ( "active_soul" , -1 ) ) )
  if not soul_row . is_empty ( ) :
   groups [ 14 ] . append_array ( [ 27 , 34 , 36 , 37 ] )
   var portrait : Array = soul_row [ 36 ]
   library . collect_action_art ( paths , int ( portrait [ 0 ] ) , int ( portrait [ 1 ] ) , true )
   paths [ LegacyLibrary . UI_ART_ROOT + "hud/soultime.png" ] = true
 for id in groups :
  var widgets : Array = forms [ id ] . widgets
  for item : int in groups [ id ] :
   var widget : Dictionary = widgets [ item ]
   var animation = int ( widget . animation )
   if animation >= 0 :
    library . collect_action_art ( paths , animation , int ( widget . action ) , true )
func _bar ( layout : LegacyForm , id : int , texture : String ) -> TextureProgressBar :
 var rect = layout . block ( id )
 var bar = TextureProgressBar . new ( )
 bar . position = rect . position
 bar . size = rect . size
 bar . nine_patch_stretch = true
 bar . texture_progress = load ( LegacyLibrary . UI_ART_ROOT + "hud/" + texture )
 bar . z_index = int ( layout . widgets [ id ] . layer )
 bar . mouse_filter = Control . MOUSE_FILTER_IGNORE
 layout . add_child ( bar )
 return bar
func _action ( id : int , action : String , animated : bool = false ) -> LegacyUIButton :
 return form . button ( id , func ( ) : action_requested . emit ( action ) , animated )
func rebuild ( is_town : bool , profile : Dictionary , load_tree : SceneTree = null ) -> void :
 _profile = profile
 reset_combat_input ( )
 combat_buttons . clear ( )
 if _bottom_tween != null :
  _bottom_tween . kill ( )
  _bottom_tween = null
 _bottom_toggle = null
 for child in get_children ( ) :
  remove_child ( child )
  child . queue_free ( )
 town = is_town
 hero_id = int ( profile . hero )
 bottom_nodes . clear ( )
 bottom_open = town
 combo_nodes . clear ( )
 resource_bar = null
 _role_resource_frame = null
 _soul_health_frame = null
 skill_buttons . clear ( )
 skill_icons . clear ( )
 _skill_icon_pool . clear ( )
 skill_cooldowns . clear ( )
 _skill_rows . resize ( 9 )
 _skill_rows . fill ( -1 )
 _skill_state_valid = false
 _skill_hint_state . clear ( )
 _quest_reward_hint = null
 _story_route_hint = null
 _protection_bar = null
 exclusive_button = null
 attack_button = null
 exclusive_hint = null
 _battle = null
 _battle_scene = -1
 _boss_health = null
 _rush_progress = null
 _activity_clock . clear ( )
 _clock_frames = -1
 _skill_link_revision = -1
 skill_switch = null
 soul_button = null
 _soul_ready_ring = null
 soul_time = null
 soul_time_frame = null
 soul_health = null
 _soul_layout = false
 _sword_mode = false
 power_label = null
 xp_label = null
 _displayed_xp = Vector2i ( -1 , -1 )
 _power_profile = { }
 _last_power = -1
 form = LegacyForm . new ( )
 form . configure ( content , 31 if town else 14 )
 add_child ( form )
 if town : _build_town ( profile )
 else :
  _build_battle_status ( profile )
  if load_tree != null : await load_tree . process_frame
  _build_battle_skills ( )
  if load_tree != null : await load_tree . process_frame
  _build_battle_role ( )
  _refresh_skill_rows ( )
  for key in 8 :
   if _skill_rows [ key ] < 0 : continue
   var rows = skill_icon_rows ( content , _profile , _skill_rows [ key ] )
   for row in rows : _pooled_skill_icon ( key , 6 , row )
   if rows . size ( ) > 1 and int ( content . row ( 6 , _skill_rows [ key ] ) . values [ 25 ] ) > 0 :
    skill_cooldowns [ key ] . prepare_link_glow ( )
  apply_control_layout ( profile . settings . get ( "control_layout" , { } ) )
func layout_buttons ( ) -> Dictionary :
 var result : Dictionary = { }
 if town : return result
 result = { "attack" : attack_button , "exclusive" : exclusive_button , "switch" : skill_switch }
 for index in mini ( 4 , skill_buttons . size ( ) ) : result [ "skill%d" % index ] = skill_buttons [ index ]
 if is_instance_valid ( soul_button ) : result . soul = soul_button
 return result
func apply_control_layout ( layout : Dictionary ) -> void :
 var buttons = layout_buttons ( )
 for key in buttons :
  var node : Control = buttons [ key ]
  if not is_instance_valid ( node ) : continue
  if not node . has_meta ( "layout_default" ) : node . set_meta ( "layout_default" , node . position )
  var original : Vector2 = node . get_meta ( "layout_default" )
  var target = ControlLayoutRules . center ( layout , key , original + node . size * 0.5 , node . size ) - node . size * 0.5
  node . position = target
  if key . begins_with ( "skill" ) :
   skill_buttons [ int ( key . right ( 1 ) ) + 4 ] . position = target
  elif key == "exclusive" and is_instance_valid ( exclusive_hint ) :
   if not exclusive_hint . has_meta ( "layout_default" ) : exclusive_hint . set_meta ( "layout_default" , exclusive_hint . position )
   exclusive_hint . position = exclusive_hint . get_meta ( "layout_default" ) + target - original
  elif key == "soul" and is_instance_valid ( _soul_ready_ring ) :
   if not _soul_ready_ring . has_meta ( "layout_default" ) : _soul_ready_ring . set_meta ( "layout_default" , _soul_ready_ring . position )
   _soul_ready_ring . position = _soul_ready_ring . get_meta ( "layout_default" ) + target - original
func _build_town ( profile : Dictionary ) -> void :
 var started = Time . get_ticks_usec ( )
 for id in [ 41 , 42 , 46 , 53 , 54 , 68 ] : form . image ( id )
 form . image ( 47 , false , hero_id )
 form . image ( 49 , false , hero_id )
 form . label ( 57 , "等级" , int ( form . widgets [ 57 ] . bs ) , HORIZONTAL_ALIGNMENT_CENTER ) . add_theme_color_override ( "font_color" , Color8 ( 252 , 255 , 0 ) )
 level_label = form . bitmap_label ( 59 , str ( int ( profile . level ) ) )
 coin_label = form . bitmap_label ( 56 , str ( int ( profile . coins ) ) )
 coin_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
 coin_label . position . x += 36
 ingot_label = form . bitmap_label ( 55 , str ( int ( profile . ingots ) ) )
 ingot_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
 ingot_label . position . x += 36
 _last_power = HeroPowerDisplay . value ( content , profile )
 power_label = form . bitmap_label ( 63 , str ( _last_power ) )
 _power_profile = profile
 xp_bar = _bar ( form , 45 , "heroXP.png" )
 xp_bar . tint_progress = Color8 ( 252 , 255 , 0 )
 _displayed_xp = Progression . bar ( content , profile )
 xp_label = form . label ( 66 , "经验值   %d/%d" % [ _displayed_xp . x , _displayed_xp . y ] , 20 , HORIZONTAL_ALIGNMENT_CENTER )
 xp_label . position . y -= 3
 hp_bar = null
 for id in [ 2 , 8 , 9 , 11 , 22 , 82 , 84 ] : form . image ( id )
 form . image ( 34 , true )
 form . image ( 14 , true )
 form . image ( 77 , true )
 form . image ( 36 , true )
 form . image ( 76 , true )
 _refresh_reward_light ( profile )
 var actions = { 32 : "rewards" , 25 : "money_stage" , 69 : "sundries" , 71 : "lottery" , 37 : "quests" , 83 : "signin" , 85 : "notice" }
 for id in actions : _action ( id , actions [ id ] )
 _quest_reward_hint = form . image ( 75 , true )
 _quest_reward_hint . name = "QuestRewardHint"
 _quest_reward_hint . position = form . nodes [ 37 ] . position + Vector2 ( form . nodes [ 37 ] . size . x - 28 , -12 )
 _quest_reward_hint . z_index = form . nodes [ 37 ] . z_index + 1
 _refresh_quest_hint ( profile )
 _action ( 24 , "shop" , true ) . animate_pressed_action = false
 _refresh_pouch_visibility ( profile )
 _action ( 48 , "coins_gift" )
 _action ( 50 , "ingots_gift" )
 for id in [ 29 , 35 , 74 , 75 ] :
  bottom_nodes [ id ] = form . image ( id , true )
 var bottom_actions = { 27 : "god_fight" , 26 : "enhance" , 33 : "souls" , 30 : "skills" , 39 : "inventory" , 70 : "storage" , 65 : "system" }
 for id in bottom_actions :
  bottom_nodes [ id ] = _action ( id , bottom_actions [ id ] )
 _bottom_toggle = form . button ( 1 , _toggle_bottom )
 _refresh_town_skill_hint ( profile )
 PresentationTiming . observe ( form , "town_menu_default" , started , 31 )
func _bottom_position ( id : int ) -> Vector2 :
 if bottom_open : return form . block ( id ) . position
 return Vector2 ( form . size . x - _bottom_toggle . size . x , form . size . y + _bottom_toggle . size . y - bottom_nodes [ id ] . size . y )
func _finish_bottom_move ( ) -> void :
 _bottom_tween = null
 for id in bottom_nodes :
  var node : LegacyUIButton = bottom_nodes [ id ]
  node . position = _bottom_position ( id )
  node . visible = bottom_open
  node . mouse_filter = Control . MOUSE_FILTER_STOP if bottom_open and node . feedback else Control . MOUSE_FILTER_IGNORE
 _refresh_town_skill_hint ( _profile )
 _bottom_toggle . art . rotation = 0.0 if bottom_open else PI
 _bottom_toggle . art . scale = Vector2 . ONE
func open_bottom_for_guide ( ) -> void :
 if not town or ( bottom_open and _bottom_tween == null ) : return
 if _bottom_tween != null : _bottom_tween . kill ( )
 bottom_open = true
 _finish_bottom_move ( )
 PresentationTiming . observe ( form , "town_menu" , Time . get_ticks_usec ( ) , 31 )
func _toggle_bottom ( ) -> void :
 if not town or _bottom_tween != null : return
 var started = Time . get_ticks_usec ( )
 bottom_open = not bottom_open
 _bottom_tween = create_tween ( ) . set_parallel ( )
 for id in bottom_nodes :
  var node : LegacyUIButton = bottom_nodes [ id ]
  node . show ( )
  node . mouse_filter = Control . MOUSE_FILTER_IGNORE
  _bottom_tween . tween_property ( node , "position" , _bottom_position ( id ) , BOTTOM_MOVE_SECONDS )
 _refresh_town_skill_hint ( _profile )
 var art = _bottom_toggle . art
 var half = BOTTOM_MOVE_SECONDS / 2.0
 var peak = 0.7 if bottom_open else 1.3
 _bottom_tween . tween_property ( art , "rotation" , art . rotation + PI , BOTTOM_MOVE_SECONDS )
 _bottom_tween . tween_property ( art , "scale" , Vector2 . ONE * peak , half )
 _bottom_tween . tween_property ( art , "scale" , Vector2 . ONE , half ) . from ( Vector2 . ONE * peak ) . set_delay ( half )
 _bottom_tween . finished . connect ( func ( ) :
  _finish_bottom_move ( )
  PresentationTiming . observe ( form , "town_menu" if bottom_open else "town_menu_closed" , started , 31 ,
   { "animation_ms" : BOTTOM_MOVE_SECONDS * 1000.0 } ) )
func _build_battle_status ( profile : Dictionary ) -> void :
 _rush_progress = ProfilePageSkin . label ( form , "" , Rect2 ( 370 , 114 , 540 , 60 ) , 20 , ProfilePageSkin . GOLD )
 _rush_progress . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 _rush_progress . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 _rush_progress . add_theme_color_override ( "font_outline_color" , Color ( "071021" ) )
 _rush_progress . add_theme_constant_override ( "outline_size" , 4 )
 form . image ( 3 )
 form . image ( 4 , false , hero_id )
 form . image ( 5 , false , hero_id )
 form . image ( 50 )
 form . label ( 35 , "等级" , int ( form . widgets [ 35 ] . bs ) , HORIZONTAL_ALIGNMENT_CENTER ) . add_theme_color_override ( "font_color" , Color8 ( 252 , 255 , 0 ) )
 level_label = form . bitmap_label ( 39 , str ( int ( profile . level ) ) )
 _last_power = HeroPowerDisplay . value ( content , profile )
 power_label = form . bitmap_label ( 43 , str ( _last_power ) )
 _power_profile = profile
 coin_label = null
 ingot_label = null
 hp_bar = _bar ( form , 1 , "hp1.png" )
 hp_bar . tint_progress = Color . RED
 _protection_bar = CombatProtectionBar . new ( )
 _protection_bar . name = "HeroProtection"
 _protection_bar . position = Vector2 ( 106 , 69 )
 _protection_bar . size = Vector2 ( 276 , 7 )
 form . add_child ( _protection_bar )
 xp_bar = _bar ( form , 2 , "lv.png" )
 xp_bar . tint_progress = Color8 ( 252 , 255 , 0 )
 _action ( 45 , "retreat" )
 for id in [ 55 , 56 ] : form . image ( id , true )
 _action ( 57 , "inventory" )
 _action ( 58 , "skills" )
 _refresh_town_skill_hint ( profile )
func _build_battle_skills ( ) -> void :
 for key in 8 :
  var node = _combat_button ( form , [ 23 , 22 , 21 , 20 ] [ key % 4 ] , key + 1 )
  skill_buttons . append ( node )
  _add_skill_cooldown ( node )
 skill_switch = form . button ( 24 , _switch_skills )
func _build_battle_role ( ) -> void :
 var role_form = form
 var role_form_id = int ( { 1 : 30 , 2 : 74 , 3 : 75 } . get ( hero_id , 14 ) )
 if role_form_id != 14 :
  role_form = LegacyForm . new ( )
  role_form . configure ( content , role_form_id )
  add_child ( role_form )
 if hero_id == 1 :
  attack_button = _combat_button ( role_form , 1 , 0 )
  exclusive_button = _combat_button ( role_form , 2 , 9 )
  role_form . image ( 3 )
  for id in [ 4 , 5 , 8 , 6 , 7 ] : combo_nodes . append ( role_form . image ( id , true ) )
 else :
  attack_button = _combat_button ( role_form , 18 if hero_id == 0 else 1 , 0 )
  exclusive_button = _combat_button ( role_form , 19 if hero_id == 0 else 2 , 9 )
  if hero_id == 0 :
   form . image ( 28 )
   form . image ( 25 , true )
   form . image ( 29 , true ) . set_visual_action ( 14 )
  else :
   role_form . image ( 8 if hero_id == 2 else 5 )
   role_form . image ( 3 , true )
   _role_resource_frame = role_form . image ( 4 )
   role_form . image ( 9 , true )
  if hero_id == 0 : _role_resource_frame = form . image ( 27 )
  resource_bar = _bar ( role_form , int ( { 0 : 26 , 2 : 7 , 3 : 8 } [ hero_id ] ) , "sjlingqitiao.png" )
  resource_bar . tint_progress = Color8 ( 150 , 255 , 0 )
 _add_skill_cooldown ( exclusive_button )
 exclusive_hint = form . image ( 31 , true )
 exclusive_hint . hide ( )
func refresh_activity_clock ( ticks_left : int ) -> void :
 if ticks_left <= 0 :
  if _clock_frames > 0 :
   for label in _activity_clock : label . hide ( )
  _clock_frames = -1
  return
 var frames = ticks_left * MoneyStageRules . NATIVE_FPS / CombatArena . TICK_RATE
 if frames == _clock_frames : return
 _clock_frames = frames
 if _activity_clock . is_empty ( ) :
  for index in 3 :
   var number = form . bitmap_label ( 47 + index , "" )
   number . horizontal_alignment = [ HORIZONTAL_ALIGNMENT_RIGHT , HORIZONTAL_ALIGNMENT_CENTER , HORIZONTAL_ALIGNMENT_LEFT ] [ index ]
   number . pivot_offset = number . size * Vector2 ( 1.0 - index * 0.5 , 0.5 )
   number . scale = Vector2 . ONE * ( 0.25 if index == 2 else 0.5 )
   _activity_clock . append ( number )
 var parts = [ "%d:" % ( frames / 3600 ) , "%d:" % ( frames / 60 % 60 ) , str ( frames % 60 ) ]
 var alpha = int ( 255.0 * clampf ( ( frames - 150 ) / 30.0 , 0.0 , 1.0 ) ) / 255.0
 for index in 3 :
  var label = _activity_clock [ index ]
  if label . text != parts [ index ] : label . text = parts [ index ]
  if label . modulate . a != alpha : label . modulate . a = alpha
  label . show ( )
func _combat_button ( layout : LegacyForm , widget : int , key : int ) -> LegacyUIButton :
 var button = layout . button ( widget , func ( ) : combat_key . emit ( key ) , false , true )
 button . touch_enabled = combat_enabled
 button . touch_released . connect ( func ( ) : combat_key_released . emit ( key ) )
 button . touch_cancelled . connect ( func ( ) : combat_key_cancelled . emit ( key ) )
 combat_buttons . append ( button )
 return button
func reset_combat_input ( ) -> void :
 for button in combat_buttons : button . reset_touch ( )
func _add_skill_cooldown ( button : LegacyUIButton ) -> void :
 var overlay = LegacySkillCooldown . new ( )
 overlay . configure ( content , button . size )
 button . add_child ( overlay )
 skill_cooldowns . append ( overlay )
func _refresh_reward_light ( profile : Dictionary ) -> void :
 var available = RewardRules . has_available ( content , profile )
 for id in [ 14 , 77 ] : form . nodes [ id ] . visible = available
func _refresh_pouch_visibility ( profile : Dictionary ) -> void :
 var has_goods = not profile . get ( "pouch_inventory" , { } ) . is_empty ( ) or not profile . get ( "pouch_equipment" , [ ] ) . is_empty ( )
 for id in [ 36 , 69 , 76 ] : form . nodes [ id ] . visible = has_goods
func _refresh_town_skill_hint ( profile : Dictionary ) -> void :
 var state = [ int ( profile . hero ) , int ( profile . level ) , int ( profile . get ( "skill_points" , 0 ) ) , int ( profile . coins ) , profile . get ( "skills" , { } ) ]
 if state != _skill_hint_state :
  _skill_hint_state = state . duplicate ( true )
  _can_learn_skill = SkillRules . has_available_upgrade ( content , profile )
 if town :
  for id in TOWN_SKILL_HINTS : bottom_nodes [ id ] . visible = ( bottom_open or _bottom_tween != null ) and _can_learn_skill
 elif form . nodes . has ( 55 ) : form . nodes [ 55 ] . visible = _can_learn_skill
func _refresh_quest_hint ( profile : Dictionary ) -> void :
 var claimable = false
 for id in profile . get ( "pending_side_rewards" , { } ) :
  if QuestRules . can_claim ( profile , int ( str ( id ) ) ) :
   claimable = true
   break
 _quest_reward_hint . visible = claimable or DailyQuestRules . any_claimable ( profile , SigninRules . local_day ( ) )
 var route = QuestRules . story_route_quest ( profile )
 if route >= 0 and not is_instance_valid ( _story_route_hint ) :
  _story_route_hint = ProfilePageSkin . button ( self , "" , Rect2 ( 810 , 250 , 390 , 42 ) , func ( ) : action_requested . emit ( "story_route" ) )
  _story_route_hint . name = "StoryRouteHint"
  _story_route_hint . z_index = 80
 if is_instance_valid ( _story_route_hint ) :
  _story_route_hint . visible = route >= 0
  if route >= 0 : _story_route_hint . text = "主线下一步：%s  ›" % QuestRules . story_route_name ( route )
func refresh ( profile : Dictionary , stats : Dictionary , is_town : bool ) -> void :
 if form == null or is_town != town or int ( profile . hero ) != hero_id : rebuild ( is_town , profile )
 elif town and not is_same ( _profile , profile ) :
  _refresh_reward_light ( profile )
  _refresh_pouch_visibility ( profile )
  _refresh_quest_hint ( profile )
 _profile = profile
 _refresh_town_skill_hint ( profile )
 if not town :
  if _boss_health != null and _boss_health . is_physics_processing ( ) and not is_instance_valid ( _boss_health . target ) :
   _boss_health . clear ( )
  var rush = BossRushRules . active ( profile )
  if _rush_progress != null :
   _rush_progress . visible = rush
   _rush_progress . text = BossRushRules . caption ( profile . active_stage ) . replace ( "  " , "\n" ) if rush else ""
  var retreat_visible = rush or bool ( profile . get ( "system_vars" , { } ) . get ( "92" , 1 ) )
  form . nodes [ 45 ] . visible = retreat_visible
  form . nodes [ 56 ] . visible = retreat_visible and not rush
  form . nodes [ 57 ] . visible = retreat_visible and not rush
  var scene = int ( profile . get ( "scene_id" , -1 ) )
  if scene != _battle_scene :
   _battle_scene = scene
   for id in [ 56 , 57 ] : form . nodes [ id ] . visible = retreat_visible and not rush
  _refresh_skill_icons ( )
 level_label . text = str ( int ( profile . level ) )
 if coin_label != null : coin_label . text = str ( int ( profile . coins ) )
 if ingot_label != null : ingot_label . text = str ( int ( profile . ingots ) )
 if power_label != null and not is_same ( _power_profile , profile ) :
  var new_power : int = HeroPowerDisplay . value ( content , profile )
  power_label . text = str ( new_power )
  _power_profile = profile
  if _last_power >= 0 :
   var delta : int = new_power - _last_power
   if delta != 0 :
    power_changed . emit ( delta , power_label )
  _last_power = new_power
 var xp = Progression . bar ( content , profile )
 xp_bar . value = float ( xp . x ) / xp . y * 100.0
 if xp_label != null and xp != _displayed_xp :
  xp_label . text = "经验值   %d/%d" % [ xp . x , xp . y ]
  _displayed_xp = xp
 if hp_bar != null : hp_bar . value = float ( stats . hp ) / maxf ( 1 , stats . max_hp ) * 100.0
 if resource_bar != null : resource_bar . value = float ( stats . resource ) / maxf ( 1 , stats . max_resource ) * 100.0
 for index in combo_nodes . size ( ) : combo_nodes [ index ] . visible = not _soul_layout and index < int ( stats . resource )
func focus_boss ( fighter : CombatFighter ) -> void :
 if town : return
 var values : Array = content . row ( 4 , fighter . data_id ) . values
 var icon : Array = values [ 3 ]
 if int ( icon [ 0 ] ) < 0 or int ( icon [ 1 ] ) < 0 : return
 if _boss_health == null :
  _boss_health = LegacyBossHealth . new ( )
  _boss_health . configure ( form )
  form . add_child ( _boss_health )
 _boss_health . focus ( fighter , icon , int ( values [ 26 ] ) )
func _switch_skills ( ) -> void :
 skill_bank = 1 - skill_bank
 _refresh_skill_icons ( )
 if is_instance_valid ( _battle ) : refresh_skill_state ( _battle , true )
 print ( "DSXY_SKILL_BANK " + str ( skill_bank ) )
static func skill_icon_rows ( library : LegacyLibrary , profile : Dictionary , first_row : int ) -> Array [ int ] :
 var rows : Array [ int ] = [ ]
 var row = first_row
 while row >= 0 and not rows . has ( row ) :
  rows . append ( row )
  var followup = SkillRules . followup ( library , profile , library . row ( 6 , row ) . values )
  row = int ( followup . row ) if not followup . is_empty ( ) else -1
 return rows
func _pooled_skill_icon ( key : int , table : int , row : int ) -> LegacyActor :
 var identity = Vector3i ( key , table , row )
 if _skill_icon_pool . has ( identity ) : return _skill_icon_pool [ identity ]
 var node = skill_buttons [ key ]
 var reference : Array = content . row ( table , row ) . values [ 26 if table == 6 else 14 ]
 var icon = LegacyActor . new ( )
 icon . skill_icon = true
 icon . configure ( content , int ( reference [ 0 ] ) , false , -1 )
 icon . show_sequence ( int ( reference [ 1 ] ) , 0 )
 icon . position = node . size * 0.5
 icon . z_index = 1
 icon . hide ( )
 node . add_child ( icon )
 _skill_icon_pool [ identity ] = icon
 return icon
func _refresh_skill_icons ( ) -> void :
 _refresh_skill_rows ( )
 var table = 12 if _soul_layout else 6
 for key in skill_buttons . size ( ) :
  var node = skill_buttons [ key ]
  var row = int ( _skill_rows [ key ] )
  if _soul_layout : row = _battle . soul . skill_at ( key )
  elif is_instance_valid ( _battle ) : row = _battle . linked_skill_row ( key , row )
  node . visible = ( key < 4 and row >= 0 ) if _soul_layout else not _sword_mode and key / 4 == skill_bank
  if not node . visible : node . reset_touch ( )
  if int ( node . get_meta ( "skill_row" , -2 ) ) == row and int ( node . get_meta ( "skill_table" , 6 ) ) == table : continue
  node . set_meta ( "skill_row" , row )
  node . set_meta ( "skill_table" , table )
  if skill_icons . has ( key ) :
   skill_icons [ key ] . hide ( )
   skill_icons . erase ( key )
  if row >= 0 :
   var icon = _pooled_skill_icon ( key , table , row )
   icon . show ( )
   skill_icons [ key ] = icon
func _refresh_skill_rows ( ) -> void :
 var learned : Dictionary = _profile . get ( "skills" , { } )
 var bindings : Dictionary = _profile . get ( "skill_slots" , { } )
 var trial = _profile . has ( "trial_skill_ids" )
 if _skill_state_valid and learned == _learned_skills and bindings == _bound_skills and trial == _trial_skills :
  return
 _learned_skills = learned . duplicate ( )
 _bound_skills = bindings . duplicate ( )
 _trial_skills = trial
 _skill_state_valid = true
 for key in 9 : _skill_rows [ key ] = SkillRules . assigned_row ( content , _profile , key )
func refresh_skill_state ( battle : CombatArena , force_log : bool = false ) -> void :
 var links_changed = _battle != battle or _skill_link_revision != battle . skill_link_revision
 _battle = battle
 if town or not is_instance_valid ( battle . hero ) : return
 _protection_bar . target = battle . hero
 var active = battle . soul_active ( )
 var sword = hero_id == 0 and battle . hero . property_value ( 15 ) > 0
 if _sword_mode != sword :
  _sword_mode = sword
  links_changed = true
  form . nodes [ 18 ] . set_visual_action ( 5 if sword else 7 )
  exclusive_button . set_visual_action ( 8 if sword else 6 )
  form . nodes [ 29 ] . set_visual_action ( 16 if sword else 14 )
 if _soul_layout != active :
  _soul_layout = active
  links_changed = true
  exclusive_button . visible = not active
  if active : exclusive_button . reset_touch ( )
  if resource_bar != null : resource_bar . visible = not active
  if _role_resource_frame != null and hero_id != 0 : _role_resource_frame . visible = not active
  if hero_id == 0 : form . nodes [ 29 ] . visible = not active
  for index in combo_nodes . size ( ) : combo_nodes [ index ] . visible = not active and index < int ( battle . hero . stats . resource )
 skill_switch . visible = not active and not sword
 _refresh_soul ( battle )
 if links_changed :
  _skill_link_revision = battle . skill_link_revision
  _refresh_skill_icons ( )
 if active :
  exclusive_hint . hide ( )
  for key in 4 :
   var row = battle . soul . skill_at ( key )
   var remaining = maxi ( 0 , battle . soul . cooldown_updates ( row ) - 1 ) * CombatArena . TICK_SECONDS
   skill_cooldowns [ key ] . refresh ( row , remaining , 0 , -1 , 12 )
  return
 var changed = force_log
 for key in skill_cooldowns . size ( ) :
  if key < 8 and key / 4 != skill_bank : continue
  var row = battle . linked_skill_row ( key , int ( _skill_rows [ key ] ) )
  var remaining = battle . skill_cooldown ( battle . hero , row ) if row >= 0 else 0.0
  changed = skill_cooldowns [ key ] . refresh ( row , remaining , int ( battle . hero . stats . resource ) , battle . skill_link_percent ( key ) ) or changed
 _refresh_exclusive_hint ( battle . hero , sword )
 if changed :
  var slots : Array = [ ]
  for key in skill_cooldowns . size ( ) :
   if key == 8 or key / 4 == skill_bank : slots . append ( skill_cooldowns [ key ] . snapshot ( key ) )
  print ( "DSXY_SKILL_HUD " + JSON . stringify ( { "bank" : skill_bank , "slots" : slots } ) )
func _refresh_exclusive_hint ( hero : CombatFighter , sword : bool ) -> void :
 var show_hint = false
 if not hero . dead :
  match hero_id :
   0 : show_hint = hero . stats . resource >= 120 if sword else hero . stats . resource < 20
   1 : show_hint = hero . stats . resource <= 0
   2 , 3 :
    var cooldown = skill_cooldowns [ 8 ]
    show_hint = cooldown . skill_row >= 0 and not cooldown . radial . visible and not cooldown . insufficient . visible
 exclusive_hint . visible = show_hint
func _refresh_soul ( battle : CombatArena ) -> void :
 var soul = battle . soul
 if not is_instance_valid ( soul ) :
  if is_instance_valid ( soul_button ) :
   soul_button . hide ( )
   _soul_ready_ring . hide ( )
   soul_time . hide ( )
   soul_time_frame . hide ( )
   soul_health . hide ( )
   if _soul_health_frame != null : _soul_health_frame . hide ( )
  return
 if not is_instance_valid ( soul_button ) :
  soul_button = _action ( 34 , "soul_transform" )
  _soul_ready_ring = form . image ( 36 , true )
  soul_time_frame = form . image ( 37 )
  soul_time = _bar ( form , 59 , "soultime.png" )
  soul_health = _bar ( form , 26 , "sjlingqitiao.png" )
  if hero_id != 0 : _soul_health_frame = form . image ( 27 )
  apply_control_layout ( _profile . settings . get ( "control_layout" , { } ) )
 soul_button . set_visual_action ( int ( soul . row [ 36 ] [ 1 ] ) )
 var active = battle . soul_active ( )
 soul_button . visible = soul . phase == CombatSoul . Phase . READY and not battle . hero . dead
 _soul_ready_ring . visible = soul_button . visible
 soul_time . visible = active
 soul_time_frame . visible = active
 soul_health . visible = active
 if _soul_health_frame != null : _soul_health_frame . visible = active
 if active :
  soul_time . value = clampf ( float ( soul . remaining ) / maxf ( 1.0 , float ( soul . duration ) ) * 100.0 , 0.0 , 100.0 )
  soul_health . value = float ( soul . health ) / float ( soul . max_health ) * 100.0
