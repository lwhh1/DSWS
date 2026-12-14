class_name SoulService
extends RefCounted
const PROPERTIES = [ 13 , 14 , 16 , 18 , 17 , 19 , 20 , 21 ]
const BASE_COLUMNS = [ 46 , 47 , 51 , 50 , 48 , 52 , 53 , 49 ]
const STAR_DAMAGE_COLUMNS = [ 75 , 22 , 23 , 25 , 27 , 29 ]
const LEVEL_MULTIPLIER = 100
var library : LegacyLibrary
var saves : SaveStore
func _init ( content : LegacyLibrary , store : SaveStore ) -> void :
 library = content
 saves = store
static func linked_row ( content : LegacyLibrary , fragment : int ) -> Array :
 if fragment < 0 or fragment >= content . tables [ 14 ] . rows . size ( ) : return [ ]
 var link : Array = content . row ( 14 , fragment ) . values [ 5 ]
 if int ( link [ 0 ] ) != 11 or int ( link [ 1 ] ) < 0 or int ( link [ 1 ] ) >= content . tables [ 11 ] . rows . size ( ) : return [ ]
 return content . row ( 11 , int ( link [ 1 ] ) ) . values
static func max_level ( row : Array ) -> int :
 return int ( row [ 54 ] ) * LEVEL_MULTIPLIER
static func level ( state : Dictionary , fragment : int ) -> int :
 var owned : Dictionary = state . get ( "souls" , { } )
 return int ( owned . get ( str ( fragment ) , owned . get ( fragment , -1 ) ) )
static func stars ( state : Dictionary , fragment : int ) -> int :
 var ranks : Dictionary = state . get ( "soul_stars" , { } )
 return int ( ranks . get ( str ( fragment ) , ranks . get ( fragment , 0 ) ) )
static func fragment_count ( state : Dictionary , fragment : int ) -> int :
 return int ( state . inventory . get ( "14:%d" % fragment , 0 ) )
static func properties ( row : Array , current_level : int ) -> Dictionary :
 var result : Dictionary = { }
 for index in PROPERTIES . size ( ) :
  @warning_ignore ( "integer_division" )
  var increases = ( maxi ( 0 , current_level ) + PROPERTIES . size ( ) - 1 - index ) / PROPERTIES . size ( )
  result [ PROPERTIES [ index ] ] = int ( row [ BASE_COLUMNS [ index ] ] ) + increases * int ( row [ 6 + index ] )
 return result
static func evolution_effects ( row : Array , star : int ) -> Dictionary :
 return { "reduction" : int ( row [ 76 + star ] ) , "damage" : int ( row [ STAR_DAMAGE_COLUMNS [ star ] ] ) ,
  "full_charge" : star >= 2 and int ( row [ 24 ] ) == 2 ,
  "duration" : int ( row [ 26 ] ) if star >= 3 else 0 ,
  "endure" : star >= 4 and int ( row [ 28 ] ) == 0 }
static func battle_health ( row : Array , level : int , bone : int ) -> int :
 return CombatRules . health_limit ( int ( row [ 83 ] ) + int ( row [ 84 ] ) * level , bone )
func quote ( action : String , fragment : int ) -> Dictionary :
 var row = linked_row ( library , fragment )
 if row . is_empty ( ) : return { "ok" : false , "message" : "此碎片没有对应的斗魂。" }
 var state = saves . state
 var current_level = level ( state , fragment )
 var star = stars ( state , fragment )
 var active = int ( state . get ( "active_soul" , -1 ) ) == fragment
 var result = { "ok" : false , "message" : "" , "action" : action , "fragment" : fragment , "revision" : saves . revision ,
  "currency" : "" , "cost" : 0 , "material" : -1 , "quantity" : 0 }
 var strings : Dictionary = library . read_json ( "ui/strings.json" )
 if action in [ "combine" , "unlock" ] :
  if current_level >= 0 :
   result . message = "已获得此斗魂。"
   return result
 elif current_level < 0 :
  result . message = "尚未获得此斗魂。"
  return result
 match action :
  "combine" :
   result . material = fragment
   result . quantity = int ( library . row ( 14 , fragment ) . values [ 4 ] )
  "unlock" :
   result . currency = "ingots"
   result . cost = int ( row [ 74 ] )
  "deploy" , "withdraw" :
   if active == ( action == "deploy" ) :
    result . message = "此斗魂已出战。" if active else "此斗魂未出战。"
    return result
  "upgrade" :
   if current_level >= max_level ( row ) :
    result . message = strings . GT_SOUL_MAX_LEVEL
    return result
   result . currency = "coins"
   result . cost = int ( row [ 40 ] )
  "evolve" :
   if star >= int ( row [ 55 ] ) :
    result . message = strings . GT_SOUL_MAX_STAR
    return result
   result . currency = "coins" if int ( row [ 68 + star ] ) == 0 else "ingots"
   result . cost = int ( row [ 56 + star * 2 ] )
   result . material = int ( row [ 66 ] [ 1 ] )
   result . quantity = int ( row [ 57 + star * 2 ] )
  _ :
   result . message = "斗魂操作无效。"
   return result
 if not str ( result . currency ) . is_empty ( ) and int ( state [ result . currency ] ) < int ( result . cost ) :
  result . message = strings . GT_MONEY_NOT_ENOUGH if result . currency == "coins" else strings . GT_GOLD_NOT_ENOUGH
 elif int ( result . quantity ) > 0 and fragment_count ( state , int ( result . material ) ) < int ( result . quantity ) :
  result . message = strings . GT_SOULSCRAP_NOT_ENOUGH
 else :
  result . ok = true
 return result
func apply ( preview : Dictionary , checkpoint : Callable = Callable ( ) ) -> Dictionary :
 if not bool ( preview . get ( "ok" , false ) ) : return preview
 if int ( preview . revision ) != saves . revision : return { "ok" : false , "message" : "斗魂状态已改变，请重新操作。" }
 var fragment = int ( preview . fragment )
 var action = str ( preview . action )
 var current = quote ( action , fragment )
 if not current . ok : return current
 var next = saves . state . duplicate ( true )
 if not str ( current . currency ) . is_empty ( ) :
  next [ current . currency ] = int ( next [ current . currency ] ) - int ( current . cost )
 if int ( current . quantity ) > 0 :
  var material = int ( current . material )
  var key = "14:%d" % material
  var remaining = fragment_count ( next , material ) - int ( current . quantity )
  if remaining > 0 : next . inventory [ key ] = remaining
  else : next . inventory . erase ( key )
 match action :
  "combine" , "unlock" , "upgrade" :
   var updated = level ( next , fragment ) + 1
   next . souls . erase ( fragment )
   next . souls [ str ( fragment ) ] = updated
  "deploy" : next . active_soul = fragment
  "withdraw" : next . erase ( "active_soul" )
  "evolve" :
   var updated = stars ( next , fragment ) + 1
   if not next . has ( "soul_stars" ) : next . soul_stars = { }
   next . soul_stars . erase ( fragment )
   next . soul_stars [ str ( fragment ) ] = updated
 if checkpoint . is_valid ( ) : checkpoint . call ( next )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return current