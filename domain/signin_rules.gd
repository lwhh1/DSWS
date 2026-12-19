class_name SigninRules
extends RefCounted
const TABLE = 52
static func local_day ( ) -> int :
 return int ( Time . get_date_string_from_system ( ) . replace ( "-" , "" ) )
static func claimable ( library : LegacyLibrary , profile : Dictionary , day : int ) -> int :
 var record : Dictionary = profile . get ( "signin" , { } )
 var count = int ( record . get ( "claimed" , 0 ) )
 if day < 19700101 or day <= int ( record . get ( "last_day" , 0 ) ) or count >= library . tables [ TABLE ] . rows . size ( ) : return -1
 return count
static func rewards ( library : LegacyLibrary , row_id : int , hero : int ) -> Array [ Dictionary ] :
 var granted : Array [ Dictionary ] = [ ]
 for link in library . row ( TABLE , row_id ) . links :
  var table = int ( link [ 0 ] )
  var item = int ( link [ 1 ] )
  if table == 2 and int ( library . row ( 2 , item ) . values [ 8 ] ) != hero : continue
  var quantity = maxi ( 1 , int ( link [ 2 ] ) ) if int ( link [ 3 ] ) == 0 else int ( link [ 2 ] ) * int ( link [ 3 ] )
  var reward = QuestRules . reward ( library , table , item , quantity )
  if table != GroundLootRules . SOUL_FRAGMENT_TABLE :
   reward . quantity = quantity
  granted . append ( reward )
 return granted
static func plan_claim ( library : LegacyLibrary , profile : Dictionary , row_id : int , day : int , random_seed : int ) -> Dictionary :
 if row_id < 0 or row_id != claimable ( library , profile , day ) : return { }
 var granted = rewards ( library , row_id , int ( profile . hero ) )
 var next = profile . duplicate ( true )
 var next_uid = int ( next . next_item_id )
 PurchaseService . grant ( next , granted , library , random_seed )
 Progression . settle ( library , next )
 for reward in granted :
  if reward . kind != "equipment" : continue
  for equipment in next . equipment + next . get ( "pouch_equipment" , [ ] ) :
   if int ( equipment . uid ) == next_uid :
    reward . instance = equipment
    break
  next_uid += int ( reward . quantity )
 next . signin = { "claimed" : row_id + 1 , "last_day" : day }
 return { "state" : next , "rewards" : granted }
