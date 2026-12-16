class_name LegacyCriticalDeath
extends Node2D
signal sound_requested ( handle : int )
const FLY_SOUND = 5021
const CRACK_SOUND = 5022
const CRACK = preload ( "res://assets/legacy/hud/screenBroken.png" )
const MAX_ACTIVE = 6
const STARTS_PER_FRAME = 3
const BUDGET_USEC = 1250
const SOUND_INTERVAL = 0.16
enum { LAUNCH , TOWARD_SCREEN , CRASH }
class Flight :
 var art : LegacyActor
 var origin : Vector2
 var travel : Vector2
 var initial_scale : Vector2
 var elapsed : float
 var variant : int
 var active : bool
var _pool : Array [ Flight ] = [ ]
var _pending : Array = [ ]
var _offered : int
var _fly_wait : float
var _crack_time : float
var _crack = Sprite2D . new ( )
var _random = RandomNumberGenerator . new ( )
var _reported : bool
var active_count : int
var peak_step_usec : int
func _ready ( ) -> void :
 _crack . texture = CRACK
 _crack . z_index = 2
 _crack . hide ( )
 add_child ( _crack )
 for index in MAX_ACTIVE :
  var flight = Flight . new ( )
  flight . art = LegacyActor . new ( )
  flight . art . hide ( )
  add_child ( flight . art )
  _pool . append ( flight )
 set_process ( false )
func enqueue ( fighter : CombatFighter , pose : Vector2i , height : float , velocity : Vector2 ) -> void :
 _offered += 1
 if active_count == MAX_ACTIVE or _pending . size ( ) >= STARTS_PER_FRAME : return
 var transform = fighter . get_global_transform_with_canvas ( )
 var point = transform . origin + Vector2 ( 0 , height * transform . y . length ( ) )
 if not GameDisplay . view_rect ( get_viewport ( ) ) . grow ( 96 ) . has_point ( point ) : return
 var facing = Vector2 ( transform . x . length ( ) * fighter . scale . x , transform . y . length ( ) )
 _pending . append ( [ fighter , pose , point , facing , velocity ] )
func has_pending ( ) -> bool :
 return _offered > 0
func flush ( scene : int , deadline : int = 0 ) -> void :
 if _offered == 0 : return
 var started = Time . get_ticks_usec ( )
 var limit = mini ( started + BUDGET_USEC , deadline ) if deadline > 0 else started + BUDGET_USEC
 var variants : Array [ int ] = [ ]
 for flight in _pool :
  if _pending . is_empty ( ) or variants . size ( ) >= STARTS_PER_FRAME : break
  if flight . active : continue
  var entry : Array = _pending . pop_front ( )
  if not is_instance_valid ( entry [ 0 ] ) : continue
  var variant = _random . randi_range ( LAUNCH , CRASH )
  _start ( flight , entry , variant )
  variants . append ( variant )
  if Time . get_ticks_usec ( ) >= limit : break
 _pending . clear ( )
 if not _reported or _offered >= 8 :
  print ( "DSXY_CRITICAL_DEATH_FX " + JSON . stringify ( { "scene" : scene , "kills" : _offered ,
   "shown" : variants . size ( ) , "variants" : variants , "active" : active_count , "start_usec" : Time . get_ticks_usec ( ) - started } ) )
  _reported = true
 _offered = 0
 if active_count > 0 : set_process ( true )
func _start ( flight : Flight , entry : Array , variant : int ) -> void :
 var fighter : CombatFighter = entry [ 0 ]
 var pose : Vector2i = entry [ 1 ]
 var art = flight . art
 art . configure ( fighter . library , fighter . animation_id , false , -1 )
 art . apply_suits ( fighter . suits )
 art . show_sequence ( pose . x , pose . y )
 flight . origin = entry [ 2 ]
 flight . initial_scale = entry [ 3 ]
 flight . travel = entry [ 4 ]
 flight . elapsed = 0.0
 flight . variant = variant
 flight . active = true
 active_count += 1
 art . position = flight . origin
 art . scale = flight . initial_scale
 art . rotation = 0
 art . modulate . a = 1.0
 art . show ( )
 fighter . hide ( )
 if _fly_wait <= 0 :
  _fly_wait = SOUND_INTERVAL
  sound_requested . emit ( FLY_SOUND )
func _process ( delta : float ) -> void :
 var started = Time . get_ticks_usec ( )
 _fly_wait = maxf ( 0 , _fly_wait - delta )
 if _crack_time > 0 :
  _crack_time = maxf ( 0 , _crack_time - delta )
  _crack . modulate . a = _crack_time / 0.42
  _crack . visible = _crack_time > 0
 var view = GameDisplay . view_rect ( get_viewport ( ) )
 for flight in _pool :
  if not flight . active : continue
  var previous = flight . elapsed
  flight . elapsed += delta
  var art = flight . art
  var elapsed = flight . elapsed
  var direction = signf ( flight . travel . x )
  if flight . variant == LAUNCH :
   var t = minf ( elapsed / 0.52 , 1.0 )
   art . position = flight . origin + Vector2 ( flight . travel . x * 16.0 * t , - flight . travel . y * 9.0 * 4.0 * t * ( 1.0 - t ) )
   art . rotation = direction * t * 1.05
   art . modulate . a = 1.0 - t * t
   if t >= 1.0 : _release ( flight )
   continue
  var t = minf ( elapsed / 0.5 , 1.0 )
  var impact = ( flight . origin + Vector2 ( direction * 135 , -145 ) ) . clamp ( view . position + Vector2 ( 85 , 90 ) , view . end - Vector2 ( 85 , 105 ) )
  art . position = flight . origin . lerp ( impact , t ) + Vector2 ( 0 , -90.0 * 4.0 * t * ( 1.0 - t ) )
  art . scale = flight . initial_scale * ( 1.0 + t )
  art . rotation = direction * t * deg_to_rad ( 50.0 )
  if flight . variant == CRASH :
   if previous < 0.5 and elapsed >= 0.5 :
    if _crack_time <= 0 :
     _crack . position = impact
     _crack . modulate . a = 1
     _crack_time = 0.42
     _crack . show ( )
     sound_requested . emit ( CRACK_SOUND )
    _release ( flight )
  elif elapsed >= 0.5 :
   var slide = minf ( ( elapsed - 0.5 ) / 1.5 , 1.0 )
   art . position . y += view . size . y * slide
   art . modulate . a = 1.0 - slide
   if slide >= 1.0 : _release ( flight )
 peak_step_usec = maxi ( peak_step_usec , Time . get_ticks_usec ( ) - started )
 if active_count == 0 and _crack_time <= 0 and _fly_wait <= 0 :
  set_process ( false )
  if OS . has_feature ( "android" ) :
   print ( "DSXY_CRITICAL_DEATH_IDLE peak_step_usec=%d" % peak_step_usec )
func _release ( flight : Flight ) -> void :
 flight . active = false
 flight . art . hide ( )
 flight . art . commands = [ ]
 flight . art . record = { }
 active_count -= 1
func clear ( ) -> void :
 for flight in _pool :
  if flight . active : _release ( flight )
 _pending . clear ( )
 _offered = 0
 _fly_wait = 0
 _crack_time = 0
 _crack . hide ( )
 _reported = false
 peak_step_usec = 0
 set_process ( false )
