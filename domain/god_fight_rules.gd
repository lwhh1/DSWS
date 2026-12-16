class_name GodFightRules
extends RefCounted
const KIND = "god_fight"
const NAMES = [ "仙魔战" , "避敌锋芒" , "双鬼敲门" ]
const CURRENCIES = [ "coins" , "ingots" ]
static func offer ( library : LegacyLibrary , level : int , mode : int ) -> Dictionary :
 var selected : Dictionary = { }
 for row in library . tables [ 33 ] . rows :
  if int ( row . values [ 1 ] ) == mode and ( selected . is_empty ( ) or int ( row . values [ 3 ] ) <= level ) :
   selected = row
 return selected
static func pick_map ( library : LegacyLibrary , row : Dictionary , random : RandomNumberGenerator ) -> Dictionary :
 var total = 0
 for link in row . links : total += int ( library . row ( 34 , int ( link [ 1 ] ) ) . values [ 1 ] )
 var roll = GroundLootRules . roll ( random , total + 1 )
 for link in row . links :
  var map = library . row ( 34 , int ( link [ 1 ] ) )
  var weight = int ( map . values [ 1 ] )
  if roll < weight : return map
  roll -= weight
 return library . row ( 34 , int ( row . links [ -1 ] [ 1 ] ) )
static func entry_plan ( library : LegacyLibrary , state : Dictionary , town : int , mode : int ,
  random : RandomNumberGenerator ) -> Dictionary :
 if mode < 0 or mode >= NAMES . size ( ) or int ( library . read_json ( "scenes/%d.json" % town ) . flags ) != 1 or not state . get ( "active_stage" , { } ) . is_empty ( ) :
  return { "ok" : false , "reason" : "unavailable" }
 var row = offer ( library , int ( state . level ) , mode )
 if int ( state . level ) < int ( row . values [ 3 ] ) : return { "ok" : false , "reason" : "level" }
 var currency : String = CURRENCIES [ int ( row . values [ 2 ] ) ]
 var price = int ( row . values [ 4 ] )
 if int ( state [ currency ] ) < price : return { "ok" : false , "reason" : currency }
 var map = pick_map ( library , row , random )
 var next = state . duplicate ( true )
 next [ currency ] = int ( state [ currency ] ) - price
 next . active_stage = { "kind" : KIND , "id" : int ( row . id ) , "name" : NAMES [ mode ] , "entry_scene" : int ( map . values [ 0 ] ) ,
  "return_scene" : town , "map_row" : int ( map . id ) }
 next . pending_xp = 0
 next . erase ( "settlement" )
 next . erase ( "revive_count" )
 return { "ok" : true , "state" : next }
static func has_room ( library : LegacyLibrary , stage : Dictionary , scene : int ) -> bool :
 var entry = int ( stage . get ( "entry_scene" , -1 ) )
 var mode = int ( library . row ( 33 , int ( stage . id ) ) . values [ 1 ] )
 return scene >= entry and scene <= entry + ( 2 if mode == 0 else 0 )
static func duration ( library : LegacyLibrary , stage : Dictionary ) -> int :
 var frames = int ( library . row ( 34 , int ( stage . map_row ) ) . values [ 2 ] )
 return ( frames * CombatArena . TICK_RATE + MoneyStageRules . NATIVE_FPS - 1 ) / MoneyStageRules . NATIVE_FPS if frames > 0 else -1
static func valid_stage ( library : LegacyLibrary , state : Dictionary , stage : Dictionary ) -> bool :
 if not SaveValidator . integer ( stage . id , 0 , library . tables [ 33 ] . rows . size ( ) - 1 ) or not SaveValidator . integer ( stage . get ( "map_row" ) , 0 , library . tables [ 34 ] . rows . size ( ) - 1 ) or not stage . has_all ( [ "entry_scene" , "return_scene" ] ) :
  return false
 var row = library . row ( 33 , int ( stage . id ) )
 return stage . name == NAMES [ int ( row . values [ 1 ] ) ] and int ( state . level ) >= int ( row . values [ 3 ] ) and row . links . any ( func ( link ) : return int ( link [ 1 ] ) == int ( stage . map_row ) ) and int ( stage . entry_scene ) == int ( library . row ( 34 , int ( stage . map_row ) ) . values [ 0 ] ) and has_room ( library , stage , int ( state . get ( "scene_id" , 1 ) ) ) and int ( library . read_json ( "scenes/%d.json" % int ( stage . return_scene ) ) . flags ) == 1
