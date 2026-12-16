class_name LegacySkillCooldown
extends Control
const MASK : Texture2D = preload ( "res://assets/legacy/hud/CD1.png" )
var radial = TextureProgressBar . new ( )
var insufficient = TextureRect . new ( )
var _glow : LegacyActor
var library : LegacyLibrary
var skill_row : int = -2
var skill_table : int = 6
var total_seconds : float = 0.0
var resource_cost : int = 0
var _cooling : bool = false
var _link_percent : int = -1
func _ready ( ) -> void :
 set_process ( false )
func configure ( content : LegacyLibrary , button_size : Vector2 ) -> void :
 library = content
 size = MASK . get_size ( )
 position = ( button_size - size ) * 0.5
 mouse_filter = Control . MOUSE_FILTER_IGNORE
 radial . size = size
 radial . texture_progress = MASK
 radial . fill_mode = TextureProgressBar . FILL_COUNTER_CLOCKWISE
 radial . z_index = 3
 radial . mouse_filter = Control . MOUSE_FILTER_IGNORE
 radial . visible = false
 add_child ( radial )
 insufficient . texture = MASK
 insufficient . size = size
 insufficient . z_index = 5
 insufficient . mouse_filter = Control . MOUSE_FILTER_IGNORE
 insufficient . visible = false
 add_child ( insufficient )
func refresh ( row : int , remaining : float , resource : int , link_percent : int = -1 , table : int = 6 ) -> bool :
 var changed = row != skill_row or table != skill_table
 if changed :
  skill_row = row
  skill_table = table
  var values : Array = library . row ( table , row ) . values if row >= 0 else [ ]
  total_seconds = float ( values [ 13 if table == 6 else 5 ] ) / 40.0 if not values . is_empty ( ) else 0.0
  resource_cost = SkillRules . resource_cost ( library , row ) if not values . is_empty ( ) and table == 6 else 0
 var percent = int ( clampf ( remaining / total_seconds * 100.0 , 0 , 100 ) ) if row >= 0 and total_seconds > 0 else 0
 var cooling = remaining > 0 and row >= 0
 var blocked = row >= 0 and resource < resource_cost
 changed = changed or cooling != _cooling or blocked != insufficient . visible
 _cooling = cooling
 if int ( radial . value ) != percent : radial . value = percent
 radial . visible = percent > 0
 insufficient . visible = blocked
 var show_glow = link_percent > 0
 if show_glow != ( _link_percent > 0 ) :
  _set_glow ( show_glow )
  changed = true
 changed = changed or ( link_percent >= 0 ) != ( _link_percent >= 0 )
 _link_percent = link_percent
 return changed
func prepare_link_glow ( ) -> void :
 if _glow != null : return
 var widget : Dictionary = library . read_json ( "ui/forms.json" ) . forms [ 14 ] . widgets [ 30 ]
 _glow = LegacyActor . new ( )
 _glow . configure ( library , int ( widget . animation ) , true )
 _glow . play ( int ( widget . action ) )
 _glow . position = size * 0.5
 _glow . z_index = 4
 _glow . hide ( )
 add_child ( _glow )
func _set_glow ( show_glow : bool ) -> void :
 if show_glow and _glow == null : prepare_link_glow ( )
 _glow . visible = show_glow
 set_process ( show_glow )
func _process ( delta : float ) -> void :
 if _glow . is_visible_in_tree ( ) : _glow . advance ( delta * CombatArena . TICK_RATE )
func snapshot ( key : int ) -> Dictionary :
 var state = { "key" : key , "row" : skill_row , "percent" : int ( radial . value ) , "blocked" : insufficient . visible }
 if _link_percent >= 0 :
  state . link_percent = _link_percent
  state . link_glow = _link_percent > 0
 return state
