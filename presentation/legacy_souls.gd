class_name LegacySouls
extends LegacyForm
signal closed
signal message_requested ( message : String )
signal profile_changed
signal sound_requested ( handle : int )
const CARD_SLOTS = [ 14 , 12 , 13 ]
const STARS = [ 16 , 18 , 17 , 19 , 20 ]
const EVOLUTION_STARS = [ 3 , 5 , 4 , 6 , 7 ]
const SKILL_SLOTS = [ 24 , 26 , 25 , 27 ]
const TEXT_COLOR = Color ( "e4b474" )
const QUALITY_NAMES = [ "GT_EARTHSOUL" , "GT_WATERSOUL" , "GT_WOODSOUL" , "GT_FIRESOUL" , "GT_METALSOUL" ]
const UPGRADE_HOLD_INTERVAL_SECONDS = 0.01
const UPGRADE_HOLD_INTERVAL_MS = 10
const UPGRADE_HOLD_LEVELS_PER_SECOND = 100
const UPGRADE_HOLD_EPSILON = 0.0000001
const UPGRADE_HOLD_MAX_CATCHUP_TICKS = 200
var service : SoulService
var selected : int = -1
var cards : Dictionary = { }
var cultivation : LegacyForm
var evolution : LegacyForm
var skill_wiki : NinePatchRect
var checkpoint : Callable
var lesson_checkpoint : Callable
var lesson : bool = false
var _confirmation : LegacyConfirmation
var _viewport = Control . new ( )
var _order : Array [ int ] = [ ]
var _page : int = 0
var _drag_index : int = -1
var _drag_start : Vector2
var _upgrade_button : LegacyUIButton
var _upgrade_hold_active : bool = false
var _upgrade_hold_elapsed : float = 0.0
var _upgrade_hold_ticks : int = 0
var _upgrade_hold_successes : int = 0
var _upgrade_hold_fragment : int = -1
var _upgrade_hold_start_level : int = 0
var _upgrade_pointer_index : int = -1
var _upgrade_suppress_click : bool = false
var _cultivation_card : LegacyForm
var _cultivation_card_level : Label
var _cultivation_cost_label : Label
var _cultivation_stat_labels : Array = [ ]
static func upgrade_hold_due_ticks ( elapsed_seconds : float , completed_ticks : int ) -> int :
 if not is_finite ( elapsed_seconds ) or elapsed_seconds <= 0.0 : return completed_ticks
 var due = int ( floor ( ( elapsed_seconds + UPGRADE_HOLD_EPSILON ) / UPGRADE_HOLD_INTERVAL_SECONDS ) )
 return maxi ( completed_ticks , due )
func _process ( delta : float ) -> void :
 if not _upgrade_hold_active : return
 if not _upgrade_hold_ready ( ) :
  _stop_upgrade_hold ( true )
  return
 if not is_finite ( delta ) or delta <= 0.0 : return
 _upgrade_hold_elapsed += delta
 var due = mini ( upgrade_hold_due_ticks ( _upgrade_hold_elapsed , _upgrade_hold_ticks ) , _upgrade_hold_ticks + UPGRADE_HOLD_MAX_CATCHUP_TICKS )
 while _upgrade_hold_active and _upgrade_hold_ticks < due :
  _upgrade_hold_ticks += 1
  if not _upgrade_hold_apply_tick ( ) :
   _stop_upgrade_hold ( true )
   break
func _notification ( what : int ) -> void :
 if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED :
  _stop_upgrade_hold ( false )
 elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree ( ) :
  _stop_upgrade_hold ( false )
func _exit_tree ( ) -> void :
 _stop_upgrade_hold ( false )
func open ( content : LegacyLibrary , transactions : SoulService ) -> void :
 configure ( content , 11 )
 service = transactions
 ProfilePageSkin . page_heading ( self , 1 , "斗魂" , Rect2 ( 469 , 60 , 342 , 55 ) , 31 )
 button ( 6 , func ( ) : closed . emit ( ) )
 button ( 29 , _change_page . bind ( -1 ) )
 button ( 8 , _change_page . bind ( 1 ) )
 button ( 2 , open_cultivation )
 button ( 4 , _perform . bind ( "deploy" ) )
 button ( 5 , _perform . bind ( "combine" ) )
 button ( 31 , _confirm_unlock )
 button ( 32 , _perform . bind ( "withdraw" ) )
 var rect = block ( 3 )
 _viewport . position = rect . position
 _viewport . size = rect . size
 _viewport . clip_contents = true
 _viewport . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( _viewport )
 _refresh_order ( )
 _rebuild_cards ( )
func _refresh_order ( ) -> void :
 var state = service . saves . state
 _order . clear ( )
 var active = int ( state . get ( "active_soul" , -1 ) )
 if active >= 0 and not SoulService . linked_row ( library , active ) . is_empty ( ) : _order . append ( active )
 for key in state . souls :
  var id = int ( key )
  if id != active and not SoulService . linked_row ( library , id ) . is_empty ( ) : _order . append ( id )
 for key in state . inventory :
  if str ( key ) . get_slice ( ":" , 0 ) != "14" : continue
  var id = int ( str ( key ) . get_slice ( ":" , 1 ) )
  if not _order . has ( id ) : _order . append ( id )
 for row in library . tables [ 11 ] . rows :
  var fragment = int ( row . values [ 66 ] [ 1 ] )
  if not _order . has ( fragment ) : _order . append ( fragment )
func _rebuild_cards ( ) -> void :
 for child in _viewport . get_children ( ) :
  _viewport . remove_child ( child )
  child . queue_free ( )
 cards . clear ( )
 var first = _page * CARD_SLOTS . size ( )
 for slot in mini ( CARD_SLOTS . size ( ) , _order . size ( ) - first ) :
  var fragment = _order [ first + slot ]
  var card = _card ( fragment , block ( CARD_SLOTS [ slot ] ) . position - _viewport . position , true )
  _viewport . add_child ( card )
  cards [ fragment ] = card . nodes [ 12 ]
 _refresh_selection ( )
func _card ( fragment : int , position_in_parent : Vector2 , interactive : bool ) -> LegacyForm :
 var card = LegacyForm . new ( )
 card . configure ( library , 11 )
 card . position = position_in_parent - card . block ( 12 ) . position
 var state = service . saves . state
 var level = SoulService . level ( state , fragment )
 var row = SoulService . linked_row ( library , fragment )
 var owned = level >= 0 and not row . is_empty ( )
 var active = int ( state . get ( "active_soul" , -1 ) ) == fragment
 var scrap : Array = library . row ( 14 , fragment ) . values
 var quality = clampi ( int ( row [ 41 ] if owned else scrap [ 7 ] ) , 0 , LegacySundryWiki . QUALITY_COLORS . size ( ) - 1 )
 var color : Color = LegacySundryWiki . QUALITY_COLORS [ quality ]
 if interactive :
  var hit = card . button ( 12 , select_fragment . bind ( fragment ) )
  hit . feedback = false
  card . image ( 7 ) . show_behind_parent = true
 else : card . image ( 12 )
 card . image ( 9 ) . art . modulate = color
 card . image ( 10 )
 if not row . is_empty ( ) :
  _reference ( card , row [ 37 ] , 11 , false )
  _reference ( card , row [ 38 ] , 21 , true ) . modulate = color
 else :
  card . label ( 21 , str ( scrap [ 0 ] ) . get_slice ( "_" , 0 ) , 18 , HORIZONTAL_ALIGNMENT_CENTER ) . add_theme_color_override ( "font_color" , color )
 if owned :
  card . image ( 15 )
  for index in STARS . size ( ) : card . image ( STARS [ index ] , false , 0 if index < SoulService . stars ( state , fragment ) else 1 )
  if active : card . image ( 30 )
 else :
  card . image ( 33 , true ) . art . modulate = color
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 if quality < QUALITY_NAMES . size ( ) :
  var name_plate = card . block ( 21 )
  var grade = Label . new ( )
  grade . name = "SoulQualityName"
  grade . position = Vector2 ( name_plate . get_center ( ) . x - 40 , name_plate . end . y - 2 )
  grade . size = Vector2 ( 80 , 24 )
  grade . z_index = int ( card . widgets [ 21 ] . layer )
  grade . mouse_filter = Control . MOUSE_FILTER_IGNORE
  grade . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  grade . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  grade . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
  grade . add_theme_font_size_override ( "font_size" , 18 )
  grade . add_theme_color_override ( "font_color" , color )
  grade . add_theme_color_override ( "font_outline_color" , Color . BLACK )
  grade . add_theme_constant_override ( "outline_size" , 3 )
  grade . text = strings [ QUALITY_NAMES [ quality ] ]
  card . add_child ( grade )
 card . label ( 25 , strings . GT_LEVEL if owned else strings . GT_NUMBER , 18 )
 card . label ( 26 , str ( level if owned else SoulService . fragment_count ( state , fragment ) ) , 18 , HORIZONTAL_ALIGNMENT_CENTER )
 card . label ( 27 , "/%d" % ( SoulService . max_level ( row ) if owned else int ( scrap [ 4 ] ) ) , 18 )
 var description = card . label ( 28 , str ( row [ 39 ] if owned else scrap [ 1 ] ) , 18 , HORIZONTAL_ALIGNMENT_CENTER )
 description . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 return card
func _reference ( form : LegacyForm , reference : Array , widget : int , ui : bool , scale_value : float = 1.0 ) -> LegacyActor :
 var art = LegacyActor . new ( )
 art . configure ( library , int ( reference [ 0 ] ) , ui , -1 )
 art . show_sequence ( int ( reference [ 1 ] ) , 0 )
 art . position = form . block ( widget ) . get_center ( )
 art . scale = Vector2 . ONE * scale_value
 art . z_index = int ( form . widgets [ widget ] . layer )
 form . add_child ( art )
 return art
func select_fragment ( fragment : int ) -> void :
 var index = _order . find ( fragment )
 if index < 0 : return
 selected = fragment
 @warning_ignore ( "integer_division" )
 var page = index / CARD_SLOTS . size ( )
 if page != _page :
  _page = page
  _rebuild_cards ( )
 else : _refresh_selection ( )
func _change_page ( delta : int ) -> void :
 var page = clampi ( _page + delta , 0 , ceili ( float ( _order . size ( ) ) / CARD_SLOTS . size ( ) ) - 1 )
 if page == _page : return
 _page = page
 selected = -1
 _rebuild_cards ( )
func _refresh_selection ( ) -> void :
 for fragment in cards :
  var card : LegacyForm = cards [ fragment ] . get_parent ( )
  card . nodes [ 7 ] . visible = fragment == selected
  card . nodes [ 12 ] . art . show_sequence ( 11 , 1 if fragment == selected else 0 )
 var list_open = not is_instance_valid ( cultivation )
 var state = service . saves . state
 var linked = cards . has ( selected ) and not SoulService . linked_row ( library , selected ) . is_empty ( )
 var owned = linked and SoulService . level ( state , selected ) >= 0
 var active = owned and int ( state . get ( "active_soul" , -1 ) ) == selected
 var combinable = linked and not owned and service . quote ( "combine" , selected ) . ok
 nodes [ 2 ] . visible = list_open and owned
 nodes [ 4 ] . visible = list_open and owned and not active
 nodes [ 32 ] . visible = list_open and active
 nodes [ 5 ] . visible = list_open and combinable
 nodes [ 31 ] . visible = list_open and linked and not owned and not combinable
 nodes [ 29 ] . visible = list_open and _page > 0
 nodes [ 8 ] . visible = list_open and ( _page + 1 ) * CARD_SLOTS . size ( ) < _order . size ( )
 _viewport . visible = list_open
 nodes [ 1 ] . visible = list_open
 nodes [ 6 ] . visible = list_open
func _input ( event : InputEvent ) -> void :
 _handle_upgrade_hold_input ( event )
 if lesson or not _viewport . visible or is_instance_valid ( _confirmation ) or not event is InputEventScreenTouch : return
 if event . pressed :
  if _drag_index < 0 and _viewport . get_global_rect ( ) . has_point ( event . position ) :
   _drag_index = event . index
   _drag_start = event . position
 elif event . index == _drag_index :
  _drag_index = -1
  var movement : Vector2 = event . position - _drag_start
  if not event . canceled and absf ( movement . x ) >= 80.0 and absf ( movement . x ) > absf ( movement . y ) :
   _change_page ( -1 if movement . x > 0.0 else 1 )
   get_viewport ( ) . set_input_as_handled ( )
func _confirm_unlock ( ) -> void :
 if is_instance_valid ( _confirmation ) : return
 var quote = service . quote ( "unlock" , selected )
 if not quote . has ( "cost" ) : return
 _confirmation = LegacyConfirmation . new ( )
 _confirmation . open_soul_unlock ( library , int ( quote . cost ) )
 _confirmation . confirmed . connect ( _commit . bind ( quote ) )
 add_child ( _confirmation )
func _perform ( action : String ) -> bool :
 return _commit ( service . quote ( action , selected ) )
func _commit ( quote : Dictionary , lightweight : bool = false ) -> bool :
 var previous_level = SoulService . level ( service . saves . state , selected )
 var result = service . apply ( quote , func ( next : Dictionary ) :
  if checkpoint . is_valid ( ) : checkpoint . call ( next )
  if lesson_checkpoint . is_valid ( ) : lesson_checkpoint . call ( next ) )
 if not result . ok :
  message_requested . emit ( str ( result . message ) )
  return false
 match str ( result . action ) :
  "combine" , "unlock" , "deploy" , "withdraw" :
   _refresh_order ( )
   @warning_ignore ( "integer_division" )
   _page = _order . find ( selected ) / CARD_SLOTS . size ( )
   _rebuild_cards ( )
  "upgrade" :
   if lightweight :
    _refresh_cultivation_live ( )
   else :
    _fill_cultivation ( )
    _play_upgrade_effect ( previous_level )
    sound_requested . emit ( LegacyFeedback . LEVEL_UP )
  "evolve" : _play_evolution_effect ( )
 profile_changed . emit ( )
 if str ( result . action ) in [ "unlock" , "combine" ] :
  sound_requested . emit ( LegacyFeedback . SOUL_UNLOCK )
 return true
func _on_upgrade_click ( ) -> void :
 if _upgrade_suppress_click :
  _upgrade_suppress_click = false
  return
 _perform ( "upgrade" )
func _begin_upgrade_hold ( ) -> void :
 if _upgrade_hold_active : return
 if not is_instance_valid ( cultivation ) or not cultivation . visible : return
 if not is_instance_valid ( _upgrade_button ) or _upgrade_button . disabled : return
 if is_instance_valid ( _confirmation ) or is_instance_valid ( evolution ) : return
 var start_level = SoulService . level ( service . saves . state , selected )
 if start_level < 0 : return
 _upgrade_hold_active = true
 _upgrade_hold_elapsed = 0.0
 _upgrade_hold_ticks = 0
 _upgrade_hold_successes = 0
 _upgrade_hold_fragment = selected
 _upgrade_hold_start_level = start_level
 _upgrade_suppress_click = false
func _end_upgrade_hold ( ) -> void :
 _stop_upgrade_hold ( true )
func _upgrade_hold_ready ( ) -> bool :
 if not is_instance_valid ( cultivation ) or not cultivation . visible : return false
 if not is_instance_valid ( _upgrade_button ) or not _upgrade_button . visible or _upgrade_button . disabled : return false
 if selected != _upgrade_hold_fragment : return false
 if is_instance_valid ( _confirmation ) or is_instance_valid ( evolution ) : return false
 if is_instance_valid ( skill_wiki ) and skill_wiki . visible : return false
 return true
func _upgrade_hold_apply_tick ( ) -> bool :
 if not _upgrade_hold_ready ( ) : return false
 var quote = service . quote ( "upgrade" , selected )
 if not bool ( quote . get ( "ok" , false ) ) :
  message_requested . emit ( str ( quote . get ( "message" , "" ) ) )
  return false
 if not _commit ( quote , true ) : return false
 _upgrade_hold_successes += 1
 var row = SoulService . linked_row ( library , selected )
 if SoulService . level ( service . saves . state , selected ) >= SoulService . max_level ( row ) : return false
 var next_quote = service . quote ( "upgrade" , selected )
 if not bool ( next_quote . get ( "ok" , false ) ) : return false
 return true
func _stop_upgrade_hold ( finalize_ui : bool ) -> void :
 if not _upgrade_hold_active : return
 var had_success = _upgrade_hold_successes > 0
 var start_level = _upgrade_hold_start_level
 var fragment = _upgrade_hold_fragment
 var attempted = _upgrade_hold_ticks > 0
 _upgrade_hold_active = false
 _upgrade_hold_elapsed = 0.0
 _upgrade_hold_ticks = 0
 _upgrade_hold_successes = 0
 _upgrade_hold_fragment = -1
 _upgrade_hold_start_level = 0
 _upgrade_pointer_index = -1
 _upgrade_suppress_click = attempted
 if finalize_ui and is_instance_valid ( cultivation ) and selected == fragment :
  if had_success :
   _fill_cultivation ( )
   _play_upgrade_effect ( start_level )
   sound_requested . emit ( LegacyFeedback . LEVEL_UP )
  else :
   _refresh_cultivation_live ( )
func _handle_upgrade_hold_input ( event : InputEvent ) -> void :
 if not _upgrade_hold_active :
  if event is InputEventScreenTouch and event . pressed and is_instance_valid ( _upgrade_button ) and _upgrade_button . is_visible_in_tree ( ) and _upgrade_button . get_global_rect ( ) . has_point ( event . position ) :
   _upgrade_pointer_index = event . index
  return
 if event is InputEventScreenTouch :
  if event . pressed : return
  if _upgrade_pointer_index < 0 or event . index == _upgrade_pointer_index :
   _stop_upgrade_hold ( true )
 elif event is InputEventScreenDrag :
  if ( _upgrade_pointer_index < 0 or event . index == _upgrade_pointer_index ) and is_instance_valid ( _upgrade_button ) and not _upgrade_button . get_global_rect ( ) . has_point ( event . position ) :
   _stop_upgrade_hold ( true )
 elif event is InputEventMouseButton :
  if event . button_index == MOUSE_BUTTON_LEFT and not event . pressed :
   _stop_upgrade_hold ( true )
 elif event is InputEventMouseMotion :
  if is_instance_valid ( _upgrade_button ) and not _upgrade_button . get_global_rect ( ) . has_point ( event . position ) :
   _stop_upgrade_hold ( true )
func open_cultivation ( ) -> void :
 if is_instance_valid ( cultivation ) or SoulService . level ( service . saves . state , selected ) < 0 : return
 _upgrade_suppress_click = false
 _upgrade_pointer_index = -1
 cultivation = LegacyForm . new ( )
 cultivation . configure ( library , 29 )
 cultivation . mouse_filter = Control . MOUSE_FILTER_STOP
 cultivation . z_index = 45
 cultivation . image ( 1 )
 cultivation . button ( 2 , close_cultivation )
 var upgrade_button = cultivation . button ( 14 , _on_upgrade_click )
 upgrade_button . button_down . connect ( _begin_upgrade_hold )
 upgrade_button . button_up . connect ( _end_upgrade_hold )
 _upgrade_button = upgrade_button
 cultivation . button ( 29 , open_evolution )
 cultivation . tree_exiting . connect ( func ( ) : _stop_upgrade_hold ( false ) )
 add_child ( cultivation )
 _refresh_selection ( )
 _fill_cultivation ( )
func _clear_contents ( form : LegacyForm , keep : Array ) -> void :
 for child in form . get_children ( ) :
  if child in keep : continue
  form . remove_child ( child )
  child . queue_free ( )
func _fill_cultivation ( ) -> void :
 if not is_instance_valid ( cultivation ) : return
 _cultivation_card = null
 _cultivation_card_level = null
 _cultivation_cost_label = null
 _cultivation_stat_labels . clear ( )
 var form = cultivation
 if is_instance_valid ( skill_wiki ) : skill_wiki . hide ( )
 skill_wiki = null
 _clear_contents ( form , [ form . nodes [ 1 ] , form . nodes [ 2 ] , form . nodes [ 14 ] , form . nodes [ 29 ] ] )
 var row = SoulService . linked_row ( library , selected )
 var state = service . saves . state
 var level = SoulService . level ( state , selected )
 var stats = SoulService . properties ( row , level )
 var card = _card ( selected , form . block ( 5 ) . position , false )
 form . add_child ( card )
 _cultivation_card = card
 _cultivation_card_level = card . nodes . get ( 26 )
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 var names = [ strings . GT_MAXHP , strings . GT_CONSTITUTION , strings . GT_ATTACK , strings . GT_MORALE ,
  strings . GT_DEFENCE , strings . GT_HIT , strings . GT_DODGE , strings . GT_CRIT , strings . GT_SOULHP ]
 var bone = int ( CombatRules . hero_stats ( library , state ) . defense_percent )
 var hp = SoulService . battle_health ( row , level , bone )
 var values = [ stats [ 13 ] , stats [ 14 ] , stats [ 16 ] , stats [ 18 ] , stats [ 17 ] , stats [ 19 ] , stats [ 20 ] , stats [ 21 ] , hp ]
 for index in names . size ( ) :
  @warning_ignore ( "integer_division" )
  var shift = Vector2 ( 0 , ( index / 3 ) * 37 )
  var caption = form . label ( 16 + index % 3 , str ( names [ index ] ) , 16 )
  caption . position += shift
  caption . add_theme_color_override ( "font_color" , TEXT_COLOR )
  var amount = form . label ( 19 + index % 3 , str ( values [ index ] ) , 20 )
  amount . name = "SoulStat%d" % index
  amount . position += shift
  _cultivation_stat_labels . append ( amount )
 var quote = service . quote ( "upgrade" , selected )
 var cost_text = "升级消耗：%d 铜钱　持有：%d" % [ int ( quote . cost ) , int ( state . coins ) ] if int ( quote . cost ) > 0 else str ( quote . message )
 var cost = ProfilePageSkin . label ( form , cost_text , Rect2 ( 526 , 570 , 510 , 29 ) , 20 , Color ( "f8d58a" ) if quote . ok else Color ( "ff8a8a" ) )
 cost . name = "SoulUpgradeCost"
 _cultivation_cost_label = cost
 cost . z_index = 30
 cost . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 for index in SKILL_SLOTS . size ( ) :
  var widget = SKILL_SLOTS [ index ]
  var link : Array = row [ 14 + index * 2 ]
  if int ( link [ 0 ] ) != 12 or int ( link [ 1 ] ) < 0 :
   form . image ( widget )
   continue
  var skill : Array = library . row ( 12 , int ( link [ 1 ] ) ) . values
  var unlocked = level >= int ( skill [ 3 ] )
  var slot = form . button ( widget , _show_skill_wiki . bind ( widget , skill ) ) if unlocked else form . image ( widget )
  slot . feedback = false
  slot . art . show_sequence ( slot . normal_action , 1 if unlocked else 0 )
  _reference ( form , skill [ 4 ] , widget , false ) . z_index += 1
  if not unlocked :
   var hint = form . label ( widget , "斗魂 %d\n%s" % [ int ( skill [ 3 ] ) , strings . GT_LEVELOPEN ] , 20 , HORIZONTAL_ALIGNMENT_CENTER )
   hint . name = "SoulSkillLock%d" % index
   form . nodes [ widget ] = slot
   hint . z_index += 2
 var stars = SoulService . stars ( state , selected )
 form . label ( 30 , strings . GT_CURENTEFFECT , 22 ) . add_theme_color_override ( "font_color" , TEXT_COLOR )
 form . label ( 35 , strings . GT_EVOLUTINOEFFECT , 22 ) . add_theme_color_override ( "font_color" , TEXT_COLOR )
 _effect_wiki ( form , 31 , row , stars )
 _effect_wiki ( form , 33 , row , stars + 1 )
func _refresh_cultivation_live ( ) -> void :
 if not is_instance_valid ( cultivation ) : return
 var row = SoulService . linked_row ( library , selected )
 if row . is_empty ( ) : return
 var state = service . saves . state
 var level = SoulService . level ( state , selected )
 if level < 0 : return
 var stats = SoulService . properties ( row , level )
 var bone = int ( CombatRules . hero_stats ( library , state ) . defense_percent )
 var hp = SoulService . battle_health ( row , level , bone )
 var values = [ stats [ 13 ] , stats [ 14 ] , stats [ 16 ] , stats [ 18 ] , stats [ 17 ] , stats [ 19 ] , stats [ 20 ] , stats [ 21 ] , hp ]
 for index in values . size ( ) :
  if index < _cultivation_stat_labels . size ( ) and is_instance_valid ( _cultivation_stat_labels [ index ] ) :
   _cultivation_stat_labels [ index ] . text = str ( values [ index ] )
 if is_instance_valid ( _cultivation_card_level ) :
  _cultivation_card_level . text = str ( level )
 if is_instance_valid ( _cultivation_cost_label ) :
  var quote = service . quote ( "upgrade" , selected )
  var cost_text = "升级消耗：%d 铜钱　持有：%d" % [ int ( quote . cost ) , int ( state . coins ) ] if int ( quote . cost ) > 0 else str ( quote . message )
  _cultivation_cost_label . text = cost_text
  _cultivation_cost_label . add_theme_color_override ( "font_color" , Color ( "f8d58a" ) if quote . ok else Color ( "ff8a8a" ) )
func _play_upgrade_effect ( previous_level : int ) -> void :
 if not is_instance_valid ( cultivation ) : return
 for child in cultivation . get_children ( ) :
  if str ( child . name ) . begins_with ( "SoulUpgradeParticles" ) or str ( child . name ) . begins_with ( "SoulUpgradeGain" ) :
   child . queue_free ( )
 var row = SoulService . linked_row ( library , selected )
 var current_level = SoulService . level ( service . saves . state , selected )
 var before = SoulService . properties ( row , previous_level )
 var after = SoulService . properties ( row , current_level )
 var bone = int ( CombatRules . hero_stats ( library , service . saves . state ) . defense_percent )
 var differences : Array = [ ]
 for property in SoulService . PROPERTIES : differences . append ( int ( after [ property ] ) - int ( before [ property ] ) )
 differences . append ( SoulService . battle_health ( row , current_level , bone ) - SoulService . battle_health ( row , previous_level , bone ) )
 for index in differences . size ( ) :
  if int ( differences [ index ] ) == 0 : continue
  var value : Label = cultivation . get_node ( "SoulStat%d" % index )
  var particles = LegacyRefineParticle . new ( )
  particles . name = "SoulUpgradeParticles%d" % index
  particles . configure ( library , "silverflash" )
  particles . position = value . position + value . size * 0.5
  particles . z_index = 100
  cultivation . add_child ( particles )
  var gain = ProfilePageSkin . label ( cultivation , "+%d" % int ( differences [ index ] ) , Rect2 ( value . position + Vector2 ( 0 , -12 ) , value . size ) , 23 , Color ( "91e4bf" ) )
  gain . name = "SoulUpgradeGain%d" % index
  gain . z_index = 101
  var motion = gain . create_tween ( ) . set_parallel ( true )
  motion . tween_property ( gain , "position" , gain . position - Vector2 ( 0 , 34 ) , 0.9 )
  motion . tween_property ( gain , "modulate:a" , 0.0 , 0.9 ) . set_delay ( 0.35 )
  motion . chain ( ) . tween_callback ( gain . queue_free )
func _show_skill_wiki ( widget : int , skill : Array ) -> void :
 if is_instance_valid ( skill_wiki ) :
  skill_wiki . hide ( )
  skill_wiki . queue_free ( )
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 var panel = NinePatchRect . new ( )
 skill_wiki = panel
 panel . z_index = 100
 panel . mouse_filter = Control . MOUSE_FILTER_STOP
 panel . texture = load ( LegacyLibrary . UI_ART_ROOT + "hud/k.png" )
 var margin = int ( panel . texture . get_width ( ) / 3.0 )
 for side in [ SIDE_LEFT , SIDE_TOP , SIDE_RIGHT , SIDE_BOTTOM ] : panel . set_patch_margin ( side , margin )
 var inset = Vector2 ( 13 , 15 )
 var reference : Array = skill [ 4 ]
 var icon = LegacyActor . new ( )
 icon . name = "SkillIcon"
 icon . configure ( library , int ( reference [ 0 ] ) , false , -1 )
 icon . show_sequence ( int ( reference [ 1 ] ) , 0 )
 var box : Array = icon . record . body_boxes [ int ( icon . record . frame_box_indices [ icon . frame_id ] [ 0 ] ) ]
 var icon_size = Vector2 ( float ( box [ 2 ] ) - float ( box [ 0 ] ) , float ( box [ 3 ] ) - float ( box [ 1 ] ) )
 var title = str ( skill [ 0 ] )
 var condition = str ( int ( skill [ 3 ] ) ) + str ( strings . GT_LEVELOPEN )
 var description = str ( skill [ 1 ] )
 var font : Font = load ( LegacyLibrary . ROOT + "font.ttf" )
 var header_width = icon_size . x + maxf ( font . get_string_size ( title , HORIZONTAL_ALIGNMENT_LEFT , -1 , 24 ) . x ,
  font . get_string_size ( condition , HORIZONTAL_ALIGNMENT_LEFT , -1 , 20 ) . x ) + 2.0
 var description_width = font . get_string_size ( description , HORIZONTAL_ALIGNMENT_LEFT , -1 , 20 ) . x + 2.0
 var wraps = description_width > 450.0
 var width = ceilf ( maxf ( header_width , 440.0 if wraps else description_width ) )
 var title_height = float ( LegacyWikiLabel . LINE_HEIGHTS [ 24 ] )
 var requirement_height = float ( LegacyWikiLabel . LINE_HEIGHTS [ 20 ] )
 var header_height = maxf ( icon_size . y , title_height + requirement_height )
 var row_height = floorf ( header_height * 0.5 )
 icon . position = inset + Vector2 ( - float ( box [ 0 ] ) , ( header_height - icon_size . y ) * 0.5 + float ( box [ 3 ] ) )
 panel . add_child ( icon )
 var caption = LegacyWikiLabel . new ( )
 caption . name = "SkillName"
 caption . configure ( title , 24 , TEXT_COLOR , width - icon_size . x )
 caption . position = inset + Vector2 ( icon_size . x , ( row_height - title_height ) * 0.5 )
 panel . add_child ( caption )
 var requirement = LegacyWikiLabel . new ( )
 requirement . name = "SkillRequirement"
 requirement . configure ( condition , 20 , TEXT_COLOR , width - icon_size . x )
 requirement . position = inset + Vector2 ( icon_size . x , row_height + ( row_height - requirement_height ) * 0.5 )
 panel . add_child ( requirement )
 var separator = TextureRect . new ( )
 separator . name = "SkillSeparator"
 separator . texture = load ( LegacyLibrary . UI_ART_ROOT + "hud/xian.png" )
 separator . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 separator . mouse_filter = Control . MOUSE_FILTER_IGNORE
 separator . position = inset + Vector2 ( 0 , header_height + 10 )
 separator . size = Vector2 ( width , separator . texture . get_height ( ) )
 panel . add_child ( separator )
 var detail = LegacyWikiLabel . new ( )
 detail . name = "SkillDescription"
 detail . configure ( description , 20 , Color ( "0ed600" ) , 440.0 if wraps else width )
 if wraps : detail . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 detail . position = Vector2 ( inset . x , separator . position . y + separator . size . y + 10 )
 panel . add_child ( detail )
 cultivation . add_child ( panel )
 var slot = cultivation . block ( widget )
 panel . size = Vector2 ( width + inset . x * 2 , detail . position . y + detail . measure ( ) + 10 + inset . y )
 panel . position = Vector2 ( slot . end . x , slot . get_center ( ) . y - panel . size . y * 0.5 )
func _effect_wiki ( form : LegacyForm , widget : int , row : Array , stars : int ) -> void :
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 if stars > int ( row [ 55 ] ) :
  form . label ( widget , strings . GT_SOUL_MAX_STAR , 20 )
  return
 var effects = SoulService . evolution_effects ( row , stars )
 var lines = [ strings . GT_CUTSOULDAMAGE + "[color=#0ed600]%d%%[/color]" % int ( effects . reduction ) ,
  strings . GT_ADDSOULDAMAGE + "[color=#0ed600]%d%%[/color]" % int ( effects . damage ) ]
 if effects . full_charge : lines . append ( strings . GT_SOULVALUEFULL )
 if int ( effects . duration ) > 0 : lines . append ( strings . GT_ADDSOULTIME + str ( int ( effects . duration ) ) )
 if effects . endure : lines . append ( strings . GT_SOULENDURE )
 var rect = form . block ( widget )
 var scroll = ScrollContainer . new ( )
 scroll . position = rect . position
 scroll . size = rect . size
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 scroll . z_index = int ( form . widgets [ widget ] . layer )
 form . add_child ( scroll )
 var stack = VBoxContainer . new ( )
 stack . custom_minimum_size . x = rect . size . x
 scroll . add_child ( stack )
 for line in lines :
  var line_box = HBoxContainer . new ( )
  line_box . mouse_filter = Control . MOUSE_FILTER_PASS
  stack . add_child ( line_box )
  var bullet = Control . new ( )
  bullet . custom_minimum_size . x = 18.0
  bullet . mouse_filter = Control . MOUSE_FILTER_IGNORE
  line_box . add_child ( bullet )
  var art = LegacyActor . new ( )
  art . configure ( library , 12 , true , -1 )
  art . show_sequence ( 11 , 0 )
  art . position = Vector2 ( 9 , 13 )
  bullet . add_child ( art )
  var text = RichTextLabel . new ( )
  text . bbcode_enabled = true
  text . fit_content = true
  text . scroll_active = false
  text . size_flags_horizontal = Control . SIZE_EXPAND_FILL
  text . mouse_filter = Control . MOUSE_FILTER_IGNORE
  text . add_theme_font_override ( "normal_font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
  text . add_theme_font_size_override ( "normal_font_size" , 20 )
  text . text = line
  line_box . add_child ( text )
func close_cultivation ( ) -> void :
 _stop_upgrade_hold ( false )
 if not is_instance_valid ( cultivation ) : return
 close_evolution ( )
 cultivation . hide ( )
 cultivation . queue_free ( )
 cultivation = null
 _upgrade_button = null
 _refresh_selection ( )
func open_evolution ( ) -> void :
 _stop_upgrade_hold ( false )
 if not is_instance_valid ( cultivation ) or is_instance_valid ( evolution ) : return
 if is_instance_valid ( skill_wiki ) :
  skill_wiki . hide ( )
  skill_wiki . queue_free ( )
  skill_wiki = null
 evolution = LegacyForm . new ( )
 evolution . configure ( library , 13 )
 evolution . mouse_filter = Control . MOUSE_FILTER_STOP
 evolution . z_index = 88
 evolution . image ( 1 )
 evolution . button ( 20 , close_evolution )
 evolution . button ( 16 , _perform . bind ( "evolve" ) )
 add_child ( evolution )
 _fill_evolution ( )
func _fill_evolution ( ) -> void :
 if not is_instance_valid ( evolution ) : return
 var form = evolution
 _clear_contents ( form , [ form . nodes [ 1 ] , form . nodes [ 20 ] , form . nodes [ 16 ] ] )
 var row = SoulService . linked_row ( library , selected )
 var stars = SoulService . stars ( service . saves . state , selected )
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 form . image ( 17 )
 _reference ( form , row [ 35 ] , 17 , false ) . z_index += 1
 form . label ( 8 , str ( row [ 0 ] ) , 24 , HORIZONTAL_ALIGNMENT_RIGHT ) . add_theme_color_override ( "font_color" , Color ( "0096ff" ) )
 form . label ( 2 , strings . GT_EVOLUTINOLEVEL , 30 ) . add_theme_color_override ( "font_color" , Color ( "0ed600" ) )
 for index in EVOLUTION_STARS . size ( ) : form . image ( EVOLUTION_STARS [ index ] , false , 0 if index < stars else 1 )
 form . label ( 9 , strings . GT_EVOLUTINOEFFECT , 22 ) . add_theme_color_override ( "font_color" , TEXT_COLOR )
 _effect_wiki ( form , 10 , row , stars + 1 )
 var quote = service . quote ( "evolve" , selected )
 if int ( quote . get ( "quantity" , 0 ) ) > 0 :
  var fragment = int ( quote . material )
  form . label ( 14 , strings . GT_MATERIALNEED , 24 ) . add_theme_color_override ( "font_color" , Color ( "fcff00" ) )
  form . label ( 15 , strings . GT_CONSUME , 24 ) . add_theme_color_override ( "font_color" , Color ( "fcff00" ) )
  _reference ( form , library . row ( 14 , fragment ) . values [ 2 ] , 18 , false , 0.5 )
  _reference ( form , library . row ( 0 , 0 ) . values [ 10 if quote . currency == "ingots" else 9 ] , 19 , true )
  form . label ( 12 , str ( quote . quantity ) , 24 )
  form . label ( 13 , str ( quote . cost ) , 24 )
func _play_evolution_effect ( ) -> void :
 var form = evolution
 var stars = SoulService . stars ( service . saves . state , selected )
 var slot = form . block ( EVOLUTION_STARS [ stars - 1 ] )
 var star = LegacyUIButton . new ( )
 star . name = "EvolutionStarEffect"
 star . configure ( library , form . widgets [ EVOLUTION_STARS [ 0 ] ] )
 star . feedback = false
 star . mouse_filter = Control . MOUSE_FILTER_IGNORE
 star . position = slot . position
 star . pivot_offset . y = slot . size . y
 star . scale = Vector2 . ONE * 3.0
 star . z_index = 100
 form . add_child ( star )
 form . nodes [ 16 ] . mouse_filter = Control . MOUSE_FILTER_IGNORE
 form . nodes [ 20 ] . mouse_filter = Control . MOUSE_FILTER_IGNORE
 var tween = form . create_tween ( )
 tween . tween_property ( star , "scale" , Vector2 . ONE * 1.1 , 0.3 ) . set_trans ( Tween . TRANS_BACK ) . set_ease ( Tween . EASE_OUT )
 tween . tween_callback ( func ( ) :
  sound_requested . emit ( LegacyFeedback . IMPACT )
  var particles = LegacyRefineParticle . new ( )
  particles . name = "EvolutionStarParticles"
  var source = str ( library . row ( 8 , 4 ) . values [ 0 ] )
  particles . configure ( library , source . get_file ( ) . get_basename ( ) )
  particles . position = Vector2 ( slot . position . x , slot . end . y )
  particles . z_index = 51
  form . add_child ( particles ) )
 tween . tween_interval ( 0.5 )
 tween . tween_callback ( func ( ) :
  close_evolution ( )
  _fill_cultivation ( ) )
func close_evolution ( ) -> void :
 if not is_instance_valid ( evolution ) : return
 evolution . hide ( )
 evolution . queue_free ( )
 evolution = null
