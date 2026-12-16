extends RefCounted
static func _compare ( left : String , operation : int , right : float ) -> String :
 var value = var_to_str ( right )
 match operation :
  1 : return "(%s == %s)" % [ left , value ]
  2 : return "(%s != %s)" % [ left , value ]
  3 : return "(%s > %s)" % [ left , value ]
  4 : return "(%s >= %s)" % [ left , value ]
  5 : return "(%s < %s)" % [ left , value ]
  6 : return "(%s <= %s)" % [ left , value ]
  7 : return "(%s != 0.0 and int(%s) %% int(%s) == 0)" % [ value , left , value ]
 return "false"
static func _condition ( command : Array , arguments : Array ) -> String :
 var type : int = command [ 0 ]
 var args : Array = command [ 1 ]
 match type :
  0 : return "true"
  1 : return "brain.entered"
  2 : return _compare ( "float(brain.elapsed)" , int ( args [ 0 ] ) , float ( args [ 1 ] ) )
  3 : return "(brain.previous %s %s)" % [ "==" if int ( args [ 1 ] ) == 1 else "!=" , var_to_str ( str ( args [ 0 ] ) ) ]
  4 : return "host.finished_action" if int ( args [ 0 ] ) == 2 else "false"
  5 : return "(%d > brain.random.randi_range(0,%d))" % [ int ( args [ 0 ] ) , maxi ( 0 , int ( args [ 1 ] ) ) ]
  8 : return _compare ( "float(brain.data.get(%s,0))" % var_to_str ( args [ 0 ] ) , int ( args [ 1 ] ) , float ( args [ 2 ] ) )
 arguments . append ( args )
 return "host.ai_condition(%d,ARGS[%d])" % [ type , arguments . size ( ) - 1 ]
static func _actions ( commands : Array , arguments : Array , indent : String ) -> PackedStringArray :
 var lines = PackedStringArray ( )
 for command : Array in commands :
  var type : int = command [ 0 ]
  var args : Array = command [ 1 ]
  match type :
   0 : lines . append ( indent + "if brain.change(%s): return" % var_to_str ( str ( args [ 0 ] ) ) )
   3 :
    lines . append ( indent + "if serial == brain.transition_serial:" )
    lines . append ( indent + "\tbrain.entered = false" )
    lines . append ( indent + "\tbrain.elapsed += 1" )
    lines . append ( indent + "return" )
    break
   7 : lines . append ( indent + "brain.data[%s] = %d" % [ var_to_str ( args [ 0 ] ) , int ( args [ 1 ] ) ] )
   22 :
    var key = var_to_str ( str ( args [ 0 ] ) )
    lines . append ( indent + "brain.data[%s] = %s" % [ key , str ( int ( args [ 2 ] ) ) if int ( args [ 1 ] ) == 0 else "int(brain.data.get(%s,0)) + %d" % [ key , int ( args [ 2 ] ) ] ] )
   _ :
    arguments . append ( args )
    lines . append ( indent + "host.ai_action(%d,ARGS[%d])" % [ type , arguments . size ( ) - 1 ] )
  lines . append ( indent + "if serial != brain.transition_serial: return" )
 if lines . is_empty ( ) : lines . append ( indent + "pass" )
 return lines
static func build ( states : Dictionary ) -> Dictionary :
 var arguments : Array = [ ]
 var methods : Dictionary = { }
 var functions = PackedStringArray ( )
 for state : String in states :
  var name = "state_%d" % methods . size ( )
  methods [ state ] = name
  functions . append ( "func %s(brain: LegacyAI) -> void:" % name )
  functions . append ( "\tvar serial: int = brain.transition_serial" )
  functions . append ( "\tvar host: CombatFighter = brain.host" )
  for block : Array in states [ state ] :
   var conditions = PackedStringArray ( )
   for command : Array in block [ 0 ] : conditions . append ( _condition ( command , arguments ) )
   functions . append ( "\tif %s:" % ( " and " . join ( conditions ) if not conditions . is_empty ( ) else "true" ) )
   if block [ 3 ] : functions . append ( "\t\tif brain.attack_press_accepted.is_valid(): brain.attack_press_accepted.call()" )
   functions . append_array ( _actions ( block [ 1 ] , arguments , "\t\t" ) )
   if not block [ 2 ] . is_empty ( ) :
    functions . append ( "\telse:" )
    functions . append_array ( _actions ( block [ 2 ] , arguments , "\t\t" ) )
  functions . append ( "\tbrain.entered = false" )
  functions . append ( "\tbrain.elapsed += 1\n" )
 var script = GDScript . new ( )
 script . source_code = "extends RefCounted\nconst ARGS = %s\n%s" % [ var_to_str ( arguments ) , "\n" . join ( functions ) ]
 if script . reload ( ) != OK : return { }
 return { "runner" : script . new ( ) , "methods" : methods }
