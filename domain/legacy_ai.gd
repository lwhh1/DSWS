class_name LegacyAI
extends RefCounted
var states : Dictionary = { }
var current : String = ""
var previous : String = ""
var elapsed : int = 0
var entered : bool = false
var data : Dictionary = { "moveToPos" : -1 , "stun" : 0 }
var host : CombatFighter
var random : RandomNumberGenerator
var transition_serial : int = 0
var attack_press_accepted : Callable
var _blocks : Array = [ ]
const Program = preload ( "res://domain/legacy_ai_program.gd" )
var compiled_enabled : bool = true
var _program : Dictionary = { }
var _step : Callable
func configure ( machine : Dictionary , owner_object : CombatFighter , generator : RandomNumberGenerator ) -> void :
 host = owner_object
 random = generator
 if not machine . has ( "runtime_states" ) :
  var program : Dictionary = { }
  for state in machine . states :
   var blocks : Array = [ ]
   for block in state . blocks :
    var conditions = _commands ( block . conditions , true )
    var uses_attack = conditions . any ( func ( condition ) : return condition [ 0 ] == 7 and int ( condition [ 1 ] [ 0 ] ) == 0 and int ( condition [ 1 ] [ 1 ] ) == 1 )
    var else_actions = _commands ( block . else_actions )
    var only_on_enter = not conditions . is_empty ( ) and int ( conditions [ 0 ] [ 0 ] ) == 1 and else_actions . is_empty ( )
    blocks . append ( [ conditions , _commands ( block . actions ) , else_actions , uses_attack , only_on_enter ] )
   program [ str ( state . name ) ] = blocks
  machine . runtime_states = program
 states = machine . runtime_states . duplicate ( )
 if compiled_enabled :
  if not machine . has ( "runtime_program" ) : machine . runtime_program = Program . build ( states )
  _program = machine . runtime_program
 else :
  _program = { }
 change ( "stand" if states . has ( "stand" ) else str ( machine . states [ 0 ] . name ) )
static func _commands ( source : Array , conditions : bool = false ) -> Array :
 var result : Array = [ ]
 for command in source :
  if conditions and int ( command . type ) == 0 : continue
  result . append ( [ int ( command . type ) , command . args ] )
 return result
func change ( next : String ) -> bool :
 var blocks : Variant = states . get ( next )
 if blocks == null :
  return false
 _blocks = blocks
 _step = Callable ( _program . runner , _program . methods [ next ] ) if not _program . is_empty ( ) else Callable ( )
 previous = current
 current = next
 elapsed = 0
 entered = true
 transition_serial += 1
 return true
func tick ( ) -> void :
 if current . is_empty ( ) :
  return
 if _step . is_valid ( ) :
  _step . call ( self )
  return
 var serial = transition_serial
 for block : Array in _blocks :
  if block [ 4 ] and not entered : continue
  var passed = true
  for condition : Array in block [ 0 ] :
   var args : Array = condition [ 1 ]
   var type : int = condition [ 0 ]
   match type :
    0 : continue
    1 : passed = entered
    2 : passed = CombatRules . compare_ai ( elapsed , int ( args [ 0 ] ) , float ( args [ 1 ] ) )
    3 : passed = ( previous == str ( args [ 0 ] ) ) == ( int ( args [ 1 ] ) == 1 )
    4 : passed = host . finished_action if int ( args [ 0 ] ) == 2 else false
    5 : passed = int ( args [ 0 ] ) > random . randi_range ( 0 , maxi ( 0 , int ( args [ 1 ] ) ) )
    8 : passed = CombatRules . compare_ai ( float ( data . get ( args [ 0 ] , 0 ) ) , int ( args [ 1 ] ) , float ( args [ 2 ] ) )
    _ : passed = host . ai_condition ( type , args )
   if not passed : break
  if passed and block [ 3 ] and attack_press_accepted . is_valid ( ) : attack_press_accepted . call ( )
  for action : Array in block [ 1 ] if passed else block [ 2 ] :
   var args : Array = action [ 1 ]
   var type : int = action [ 0 ]
   var stop = false
   match type :
    0 : stop = change ( str ( args [ 0 ] ) )
    3 : stop = true
    7 : data [ args [ 0 ] ] = int ( args [ 1 ] )
    22 :
     var key = str ( args [ 0 ] )
     data [ key ] = int ( args [ 2 ] ) if int ( args [ 1 ] ) == 0 else int ( data . get ( key , 0 ) ) + int ( args [ 2 ] )
    _ : host . ai_action ( type , args )
   if stop or serial != transition_serial :
    if serial == transition_serial :
     entered = false
     elapsed += 1
    return
 entered = false
 elapsed += 1
