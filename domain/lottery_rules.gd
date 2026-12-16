class_name LotteryRules
extends RefCounted
const CURRENCIES = [ "coins" , "ingots" ]
const FIRST_FLAGS = { "coins" : "89" , "ingots" : "90" }
const COUNTS = [ 1 , 10 ]
const INGOTS_PER_DRAW = 21
static func offer ( library : LegacyLibrary , state : Dictionary , currency : String ) -> Dictionary :
 var first_draw = int ( state . get ( "system_vars" , { } ) . get ( FIRST_FLAGS [ currency ] , 0 ) ) == 0
 return _select ( library , int ( state . level ) , currency , first_draw )
static func price ( row : Dictionary , count : int ) -> int :
 if int ( row . values [ 2 ] ) == CURRENCIES . find ( "ingots" ) : return INGOTS_PER_DRAW * count
 return int ( row . values [ 0 if count == 1 else 1 ] )
static func _select ( library : LegacyLibrary , level : int , currency : String , first_draw : bool ) -> Dictionary :
 var regular : Dictionary = { }
 var initial : Dictionary = { }
 var currency_id = CURRENCIES . find ( currency )
 for row in library . tables [ 27 ] . rows :
  if int ( row . values [ 2 ] ) != currency_id : continue
  var tier = int ( row . values [ 4 ] )
  if regular . has ( tier ) : initial [ tier ] = row
  else : regular [ tier ] = row
 var bucket = ( level - 1 ) / 5
 if first_draw :
  for tier in range ( bucket , 0 if bucket > 0 else -1 , -1 ) :
   if initial . has ( tier ) : return initial [ tier ]
 for tier in range ( bucket , -1 , -1 ) :
  if regular . has ( tier ) : return regular [ tier ]
 return { }
static func _pool ( library : LegacyLibrary , row : Dictionary , role : int ) -> Array :
 return row . links . filter ( func ( link ) :
  return int ( link [ 0 ] ) == 1 or ( int ( link [ 0 ] ) == 2 and int ( library . row ( 2 , int ( link [ 1 ] ) ) . values [ 8 ] ) == role ) )
static func _special ( library : LegacyLibrary , row : Dictionary ) -> Dictionary :
 return library . row ( 28 , int ( row . values [ 3 ] [ 1 ] ) )
static func _quantity ( link : Array ) -> int :
 return maxi ( 1 , int ( link [ 2 ] ) )
static func draw ( library : LegacyLibrary , state : Dictionary , currency : String , count : int ,
  random : RandomNumberGenerator , repeat : bool = false ) -> Dictionary :
 if not MoneyStageRules . is_unlocked ( state ) or currency not in CURRENCIES or count not in COUNTS :
  return { "ok" : false , "reason" : "unavailable" }
 var previous : Dictionary = state . get ( "lottery_result" , { } )
 if repeat :
  if previous . get ( "currency" ) != currency or int ( previous . get ( "count" , 0 ) ) != count :
   return { "ok" : false , "reason" : "pending" }
 elif not previous . is_empty ( ) : return { "ok" : false , "reason" : "pending" }
 var row = offer ( library , state , currency )
 var cost = price ( row , count )
 if int ( state [ currency ] ) < cost : return { "ok" : false , "reason" : currency }
 var role = int ( state . hero )
 var special = _special ( library , row )
 var guaranteed = int ( special . values [ 1 ] ) if count == 10 else 0
 var rare_pool = _pool ( library , special , role ) if guaranteed > 0 else [ ]
 var normal_pool = _pool ( library , row , role )
 if rare_pool . size ( ) < guaranteed or normal_pool . size ( ) < count - guaranteed :
  return { "ok" : false , "reason" : "pool" }
 var next = state . duplicate ( true )
 next [ currency ] = int ( state [ currency ] ) - cost
 next . system_vars [ FIRST_FLAGS [ currency ] ] = 1
 var rewards : Array [ Dictionary ] = [ ]
 var uid = int ( next . next_item_id )
 for index in count :
  var pool = rare_pool if index < guaranteed else normal_pool
  var selected = mini ( pool . size ( ) - 1 , GroundLootRules . roll ( random , pool . size ( ) ) )
  var link : Array = pool . pop_at ( selected )
  var reward = QuestRules . reward ( library , int ( link [ 0 ] ) , int ( link [ 1 ] ) , _quantity ( link ) )
  if reward . kind == "equipment" :
   reward . uid = uid
   uid += 1
  rewards . append ( reward )
 PurchaseService . grant ( next , rewards , library , random . randi ( ) )
 next . lottery_result = { "currency" : currency , "count" : count , "row" : int ( row . id ) , "cost" : cost , "rewards" : rewards }
 return { "ok" : true , "state" : next }
static func valid_result ( library : LegacyLibrary , state : Dictionary ) -> bool :
 if not state . has ( "lottery_result" ) : return true
 var record : Variant = state . lottery_result
 if not record is Dictionary or not record . has_all ( [ "currency" , "count" , "row" , "cost" , "rewards" ] ) : return false
 if not record . currency in CURRENCIES or not SaveValidator . integer ( record . count , 1 , 10 ) or int ( record . count ) not in COUNTS or not SaveValidator . integer ( record . row , 0 , library . tables [ 27 ] . rows . size ( ) - 1 ) or not record . rewards is Array :
  return false
 if not MoneyStageRules . is_unlocked ( state ) or int ( state . get ( "system_vars" , { } ) . get ( FIRST_FLAGS [ record . currency ] , 0 ) ) != 1 or int ( library . read_json ( "scenes/%d.json" % int ( state . get ( "scene_id" , 1 ) ) ) . flags ) != 1 :
  return false
 var row = library . row ( 27 , int ( record . row ) )
 var count = int ( record . count )
 var level = int ( state . level )
 var regular_row = int ( _select ( library , level , record . currency , false ) . id )
 var first_row = int ( _select ( library , level , record . currency , true ) . id )
 var valid_costs = [ price ( row , count ) , int ( row . values [ 0 if count == 1 else 1 ] ) ]
 if int ( row . id ) not in [ regular_row , first_row ] or not SaveValidator . integer ( record . cost ) or int ( record . cost ) not in valid_costs or record . rewards . size ( ) != count :
  return false
 var role = int ( state . hero )
 var special = _special ( library , row )
 var guaranteed = int ( special . values [ 1 ] ) if count == 10 else 0
 var rare_pool = _pool ( library , special , role ) if guaranteed > 0 else [ ]
 var normal_pool = _pool ( library , row , role )
 var seen : Dictionary = { }
 var inventory : Array = state . equipment + state . get ( "pouch_equipment" , [ ] )
 for index in count :
  var reward : Variant = record . rewards [ index ]
  if not reward is Dictionary or not reward . has_all ( [ "table" , "item" , "quantity" , "kind" , "name" ] ) or not SaveValidator . integer ( reward . table , 1 , 2 ) or not SaveValidator . integer ( reward . item ) or not SaveValidator . integer ( reward . quantity , 1 ) or not reward . name is String :
   return false
  var pool = rare_pool if index < guaranteed else normal_pool
  var found = pool . find_custom ( func ( link ) :
   return int ( link [ 0 ] ) == int ( reward . table ) and int ( link [ 1 ] ) == int ( reward . item ) and _quantity ( link ) == int ( reward . quantity ) )
  if found < 0 : return false
  pool . remove_at ( found )
  var expected = QuestRules . reward ( library , int ( reward . table ) , int ( reward . item ) , int ( reward . quantity ) )
  if reward . name != expected . name or reward . kind != expected . kind : return false
  if int ( reward . table ) == 2 :
   if not SaveValidator . integer ( reward . get ( "uid" ) , 1 ) : return false
   var uid = int ( reward . uid )
   if seen . has ( uid ) or not inventory . any ( func ( item ) : return int ( item . uid ) == uid and int ( item . id ) == int ( reward . item ) ) :
    return false
   seen [ uid ] = true
 return true
