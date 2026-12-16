class_name ReviveRules
extends RefCounted
static func price ( library : LegacyLibrary , state : Dictionary ) -> int :
 var config : Array = library . row ( 0 , 0 ) . values
 return int ( config [ 11 ] ) + int ( config [ 12 ] ) * int ( state . get ( "revive_count" , 0 ) )
static func rewards ( library : LegacyLibrary ) -> Array :
 var config : Array = library . row ( 0 , 0 ) . values
 var result : Array = [ ]
 for index in 3 :
  var reference : Array = config [ 21 + index ]
  result . append ( QuestRules . reward ( library , int ( reference [ 0 ] ) , int ( reference [ 1 ] ) , int ( config [ 24 + index ] ) ) )
 return result
static func plan ( library : LegacyLibrary , state : Dictionary , random_seed : int ) -> Dictionary :
 var cost = price ( library , state )
 if int ( state . ingots ) < cost : return { "ok" : false , "shortfall" : cost - int ( state . ingots ) }
 var next = state . duplicate ( true )
 next . ingots = int ( next . ingots ) - cost
 next . revive_count = int ( next . get ( "revive_count" , 0 ) ) + 1
 var awarded = rewards ( library )
 PurchaseService . grant ( next , awarded , library , random_seed )
 return { "ok" : true , "state" : next , "cost" : cost , "rewards" : awarded }
