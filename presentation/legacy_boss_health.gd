class_name LegacyBossHealth
extends Control
const ART : Texture2D = preload ( "res://assets/ui_art/hud/bosshp.png" )
const COLORS = [ Color ( "f4a701" ) , Color ( "fcff00" ) , Color ( "0ed600" ) , Color ( "0096ff" ) , Color ( "b272ea" ) ]
const LAST_COLOR = Color ( "ff0000" )
var target : CombatFighter
var _frame : LegacyUIButton
var _portrait : LegacyUIButton
var _counter : Label
var _art_offset : Vector2
var _fill_colors = PackedColorArray ( )
var _tail_colors = PackedColorArray ( )
var _band_width : float
var _full_bands : int
var _fill : float
var _tail : float
var _hp : int = -1
var _max_hp : int = -1
var _blink_elapsed : float = -1.0
var _protection_bar : CombatProtectionBar
func _ready ( ) -> void :
 set_physics_process ( false )
func configure ( form : LegacyForm ) -> void :
 var block = form . block ( 6 )
 name = "Form14_Widget6"
 position = block . position
 size = block . size
 _art_offset = ( size - ART . get_size ( ) ) * 0.5
 z_index = int ( form . widgets [ 6 ] . layer )
 mouse_filter = Control . MOUSE_FILTER_IGNORE
 _frame = form . image ( 7 )
 _portrait = form . image ( 10 )
 _counter = form . bitmap_label ( 51 , "*0" )
 _protection_bar = CombatProtectionBar . new ( )
 _protection_bar . name = "BossProtection"
 _protection_bar . position = Vector2 ( 0 , size . y + 5 )
 _protection_bar . size = Vector2 ( size . x , 7 )
 add_child ( _protection_bar )
 clear ( )
func focus ( fighter : CombatFighter , icon : Array , levels : int ) -> void :
 if is_instance_valid ( target ) and target == fighter : return
 var brighten = _fill_colors . is_empty ( )
 var bands = levels if levels > 0 else 10
 _fill_colors . resize ( bands )
 _tail_colors . resize ( bands )
 for index in bands :
  var palette = ( bands - 1 - index ) % COLORS . size ( ) if index > 0 else 0
  var fill_color = LAST_COLOR if index == 0 else COLORS [ 1 if palette == 0 else palette ]
  var tail_color = LAST_COLOR if index == 0 else COLORS [ palette ]
  _fill_colors [ index ] = fill_color
  _tail_colors [ index ] = _bright_tail ( fill_color ) if brighten else tail_color
 _band_width = PackedFloat32Array ( [ 100.0 / bands ] ) [ 0 ]
 _full_bands = bands
 _fill = 100.0
 _tail = 100.0
 _hp = -1
 _max_hp = -1
 _blink_elapsed = -1.0
 target = fighter
 _protection_bar . target = fighter
 _portrait . art . configure ( _portrait . art . library , int ( icon [ 0 ] ) , false , -1 )
 _portrait . art . show_sequence ( int ( icon [ 1 ] ) , 0 )
 _counter . text = "0"
 _sync_health ( )
 _show_art ( true )
 _counter . show ( )
 set_physics_process ( true )
 print ( "DSXY_BOSS_HUD " + JSON . stringify ( { "phase" : "focus" , "id" : fighter . editor_id , "row" : fighter . data_id ,
  "bands" : bands , "hp" : _hp , "max_hp" : _max_hp } ) )
func clear ( ) -> void :
 target = null
 _show_art ( false )
 _counter . hide ( )
 set_physics_process ( false )
func _show_art ( show_art : bool ) -> void :
 visible = show_art
 _frame . visible = show_art
 _portrait . visible = show_art
func _sync_health ( ) -> void :
 var hp = int ( target . stats . hp )
 var maximum = maxi ( 1 , int ( target . stats . max_hp ) )
 if hp == _hp and maximum == _max_hp : return
 _hp = hp
 _max_hp = maximum
 var values = PackedFloat32Array ( [ clampi ( hp , 0 , maximum ) , maximum , 0 , 0 ] )
 values [ 0 ] /= values [ 1 ]
 values [ 0 ] *= 100.0
 values [ 2 ] = values [ 0 ] / _band_width
 var band = mini ( int ( values [ 2 ] ) , _fill_colors . size ( ) )
 if band < _fill_colors . size ( ) :
  if band != _full_bands : _tail = 100.0 if band < _full_bands else 0.0
  values [ 3 ] = float ( int ( values [ 0 ] ) % int ( _band_width ) ) / _band_width
  values [ 3 ] *= 100.0
  _fill = values [ 3 ]
  _counter . text = str ( band + 1 )
 _full_bands = band
 queue_redraw ( )
func _physics_process ( delta : float ) -> void :
 if not is_instance_valid ( target ) :
  clear ( )
  return
 _sync_health ( )
 if _full_bands < _fill_colors . size ( ) and _tail != _fill :
  _tail = maxf ( 0.0 , _tail - 0.5 ) if _tail > _fill else _fill
  queue_redraw ( )
 if _hp > 0 : return
 _blink_elapsed = 0.0 if _blink_elapsed < 0.0 else _blink_elapsed + delta
 if _blink_elapsed >= 1.0 :
  print ( "DSXY_BOSS_HUD " + JSON . stringify ( { "phase" : "defeated" , "id" : target . editor_id , "row" : target . data_id } ) )
  clear ( )
 else :
  _show_art ( fmod ( _blink_elapsed , 1.0 / 3.0 ) > 1.0 / 6.0 )
func _draw ( ) -> void :
 var bounds = Rect2 ( _art_offset , ART . get_size ( ) )
 for index in _full_bands :
  draw_texture_rect ( ART , bounds , false , _tail_colors [ index ] )
  draw_texture_rect ( ART , bounds , false , _fill_colors [ index ] )
 if _full_bands < _fill_colors . size ( ) :
  _draw_progress ( bounds , _tail , _tail_colors [ _full_bands ] )
  _draw_progress ( bounds , _fill , _fill_colors [ _full_bands ] )
func _draw_progress ( bounds : Rect2 , percent : float , tint : Color ) -> void :
 if percent <= 0.0 : return
 bounds . size . x *= percent / 100.0
 draw_texture_rect_region ( ART , bounds , Rect2 ( Vector2 . ZERO , bounds . size ) , tint , false , false )
static func _bright_tail ( color : Color ) -> Color :
 var red = color . r8 + 127
 return Color8 ( mini ( 255 , red ) , 255 if color . g8 + 127 > 255 else red & 255 , 255 if color . b8 + 127 > 255 else red & 255 )
