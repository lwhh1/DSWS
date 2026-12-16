class_name LegacyPrologue
extends RefCounted
enum { CONTINUE , DIALOGUE , COMPLETE }
signal sound_requested ( handle : int )
const ERLANG_VOICE = 84
var world : CombatArena
var cover : ColorRect
var active : bool = false
var awaiting_dialogue : bool = false
var hud_visible : bool = true
var training_ended : bool = false
var follow_id : int = -1
var cursor : int = 0
var _commands : Array = [ ]
var _blocked : Dictionary = { }
var _fades : Array [ Vector3i ] = [ ]
var _fade_tick : int = 0
var _delay : int = 0
var _credit : float = 0.0
var _sound_actors : Array [ LegacyActor ] = [ ]
func _init ( arena : CombatArena , black_layer : ColorRect ) -> void :
 world = arena
 cover = black_layer
func reset ( ) -> void :
 active = false
 for actor in _sound_actors :
  if is_instance_valid ( actor ) : actor . frame_event . disconnect ( _play_frame_sound . bind ( actor ) )
 _sound_actors . clear ( )
 awaiting_dialogue = false
 hud_visible = true
 training_ended = false
 follow_id = -1
 _commands = [ ]
 _blocked . clear ( )
 _fades . clear ( )
 _fade_tick = 0
 _delay = 0
 _credit = 0.0
 _set_opacity ( 0 )
func restore_prefix ( commands : Array , confirmed : int ) -> void :
 for index in confirmed :
  var command : Dictionary = commands [ index ]
  _apply ( int ( command . opcode ) , command . args , true )
func begin ( commands : Array , confirmed : int ) -> void :
 _commands = commands
 cursor = confirmed
 training_ended = false
 active = true
 if _sound_actors . is_empty ( ) :
  for actor : LegacyActor in world . script_actors . values ( ) :
   actor . frame_event . connect ( _play_frame_sound . bind ( actor ) )
   _sound_actors . append ( actor )
func _play_frame_sound ( event : Dictionary , actor : LegacyActor ) -> void :
 if not active or not actor . visible : return
 var handle = int ( event . flags [ 6 ] )
 if handle != 254 : sound_requested . emit ( handle )
func advance ( delta : float ) -> int :
 _credit += delta * 60.0
 while _credit >= 1.0 :
  _credit -= 1.0
  if _delay > 0 : _delay -= 1
  var status = CONTINUE
  if not awaiting_dialogue and _delay == 0 and _blocked . is_empty ( ) :
   status = _read_commands ( )
  _advance_fade ( )
  for id in world . script_actors :
   var node : LegacyActor = world . script_actors [ id ]
   if not node . visible and not _blocked . has ( id ) : continue
   node . advance ( 1.0 )
   if node is CombatFighter :
    node . pending_frames . clear ( )
    node . refresh_ground_shadow ( )
  for id in _blocked . keys ( ) :
   var actor : LegacyActor = world . script_actors [ id ]
   if not actor . playing :
    actor . play ( int ( world . scene . actors [ id ] . values [ 7 ] ) , true , true )
    _blocked . erase ( id )
  if status != CONTINUE : return status
 return CONTINUE
func camera_target ( half_extent : Vector2 = GameDisplay . DESIGN_SIZE * 0.5 ) -> Vector2 :
 var actor : LegacyActor = world . script_actors . get ( follow_id )
 var data : Array = world . scene . actors [ follow_id ] . values
 var point = actor . position if actor != null else Vector2 ( data [ 8 ] , data [ 9 ] )
 var half = half_extent . min ( world . map_view . pixel_size * 0.5 )
 return point . clamp ( half , world . map_view . pixel_size - half )
func _read_commands ( ) -> int :
 while cursor < _commands . size ( ) :
  var command : Dictionary = _commands [ cursor ]
  var opcode = int ( command . opcode )
  cursor += 1
  if opcode == 10 :
   awaiting_dialogue = true
   return DIALOGUE
  _apply ( opcode , command . args , false )
  if opcode == 5 :
   while cursor < _commands . size ( ) and int ( _commands [ cursor ] . opcode ) == 5 :
    _apply ( 5 , _commands [ cursor ] . args , false )
    cursor += 1
  if opcode in [ 3 , 4 , 5 , 22 , 26 ] : return CONTINUE
 return COMPLETE if _fades . is_empty ( ) else CONTINUE
func _apply ( opcode : int , args : Array , restoring : bool ) -> void :
 match opcode :
  3 , 4 , 5 :
   var id = int ( args [ 0 ] )
   var actor : LegacyActor = world . script_actors . get ( id )
   if actor == null or ( restoring and actor == world . hero ) : return
   var data : Array = world . scene . actors [ id ] . values
   if opcode == 3 :
    actor . position = Vector2 ( int ( args [ 1 ] ) * 32 + 16 , int ( args [ 2 ] ) * 32 + 16 ) if int ( args [ 1 ] ) > 0 and int ( args [ 2 ] ) > 0 else Vector2 ( data [ 8 ] , data [ 9 ] )
    actor . scale . x = 1 if int ( args [ 3 ] ) > 0 else -1
    actor . show ( )
    actor . play ( int ( args [ 4 ] ) if int ( args [ 4 ] ) > 0 else int ( data [ 7 ] ) , true , true )
   elif opcode == 4 :
    actor . hide ( )
   else :
    var wait = int ( args [ 2 ] ) == 0
    var action = int ( data [ 7 ] ) if restoring and wait else int ( args [ 1 ] )
    actor . play ( action , restoring and wait , true )
    if not restoring and wait and actor . action == action and actor . playing :
     _blocked [ id ] = true
     if world . scene_id in ScriptService . TRAINING_EXIT_ROOMS and actor . animation_id == 102 and action == 28 :
      sound_requested . emit ( ERLANG_VOICE )
  16 :
   if int ( args [ 0 ] ) == 4 : hud_visible = int ( args [ 2 ] ) > 0
   if int ( args [ 0 ] ) == 72 and int ( args [ 2 ] ) == 1 and not restoring : training_ended = true
  22 :
   var closing = int ( args [ 0 ] ) == 4
   var opacity = 255 if closing else 0
   if restoring : _set_opacity ( opacity )
   else : _fades . append ( Vector3i ( 255 - opacity , opacity , int ( args [ 1 ] ) ) )
  24 :
   follow_id = int ( args [ 0 ] )
  26 :
   if not restoring : _delay = int ( args [ 0 ] )
func _advance_fade ( ) -> void :
 if _fades . is_empty ( ) : return
 var fade = _fades [ 0 ]
 _fade_tick += 1
 _set_opacity ( int ( lerpf ( fade . x , fade . y , float ( _fade_tick ) / maxi ( 1 , fade . z ) ) ) )
 if _fade_tick >= fade . z :
  _fades . pop_front ( )
  _fade_tick = 0
func _set_opacity ( opacity : int ) -> void :
 cover . color = Color8 ( 0 , 0 , 0 , opacity )
 cover . visible = opacity > 0
