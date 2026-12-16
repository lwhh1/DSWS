class_name MoneyStageRules
extends RefCounted
const KIND = "money"
const NAME = "招财"
const UNLOCK = "86"
const FREE_ENTRIES = "98"
const NATIVE_FPS = 60
static func selected_row ( library : LegacyLibrary , level : int ) -> int :
 var selected = 0
 var best_gap = 10
 for row in library . tables [ 45 ] . rows :
  var gap = level - int ( row . values [ 0 ] )
  if gap >= 0 and gap < best_gap :
   best_gap = gap
   selected = int ( row . id )
 return selected
static func is_unlocked ( state : Dictionary ) -> bool :
 return int ( state . get ( "system_vars" , { } ) . get ( UNLOCK , 0 ) ) > 0
static func free_entries ( state : Dictionary ) -> int :
 return maxi ( 0 , int ( state . get ( "system_vars" , { } ) . get ( FREE_ENTRIES , 0 ) ) )
static func entry_plan ( library : LegacyLibrary , state : Dictionary , town : int ) -> Dictionary :
 if int ( library . read_json ( "scenes/%d.json" % town ) . flags ) != 1 or not is_unlocked ( state ) or not state . get ( "active_stage" , { } ) . is_empty ( ) :
  return { "ok" : false , "reason" : "locked" }
 var row = selected_row ( library , int ( state . level ) )
 var values : Array = library . row ( 45 , row ) . values
 if int ( state . level ) < int ( values [ 0 ] ) : return { "ok" : false , "reason" : "level" }
 var next = state . duplicate ( true )
 var free = free_entries ( state )
 if free > 0 :
  next . system_vars [ FREE_ENTRIES ] = free - 1
 else :
  var currency = "ingots" if int ( values [ 1 ] ) == 1 else "coins"
  var cost = int ( values [ 2 ] )
  if int ( state [ currency ] ) < cost :
   return { "ok" : false , "reason" : currency , "shortage" : cost - int ( state [ currency ] ) }
  next [ currency ] = int ( state [ currency ] ) - cost
 next . active_stage = { "kind" : KIND , "id" : row , "name" : NAME , "entry_scene" : int ( values [ 5 ] ) , "return_scene" : town }
 next . pending_xp = 0
 next . money_coins = 0
 next . erase ( "settlement" )
 next . erase ( "revive_count" )
 return { "ok" : true , "state" : next }
static func duration ( library : LegacyLibrary , stage : Dictionary ) -> int :
 return int ( library . row ( 45 , int ( stage . id ) ) . values [ 3 ] ) * CombatArena . TICK_RATE / NATIVE_FPS
static func drop_checkpoint_limit ( library : LegacyLibrary , stage : Dictionary ) -> int :
 var scene : Dictionary = library . read_json ( "scenes/%d.json" % int ( stage . entry_scene ) )
 return maxi ( GroundLootRules . MAX_CHECKPOINT_DROPS , scene . actors . size ( ) * duration ( library , stage ) )
