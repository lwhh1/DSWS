class_name RewardRules
extends RefCounted
enum Status { LOCKED , AVAILABLE , CLAIMED }
const TABLE = 30
const PROGRESS_FIRST_ROW = 7
const PROGRESS_REGIONS = [ "龙宫" , "地府" , "万妖洞" , "金山寺" , "昆仑山" , "南天门" ]
const PROGRESS_STAGE_IDS = [ 7 , 15 , 24 , 33 , 42 , 51 ]
static func title ( values : Array , row_id : int ) -> String :
 if int ( values [ 1 ] ) == 1 : return "通关" + PROGRESS_REGIONS [ row_id - PROGRESS_FIRST_ROW ]
 return str ( values [ 0 ] )
static func status ( values : Array , row_id : int , profile : Dictionary ) -> Status :
 if bool ( profile . get ( "claimed_rewards" , { } ) . get ( str ( row_id ) , false ) ) : return Status . CLAIMED
 var available : bool
 match int ( values [ 1 ] ) :
  0 : available = int ( profile . level ) >= int ( values [ 2 ] )
  1 : available = CombatRules . has_id ( profile . completed_stages , PROGRESS_STAGE_IDS [ row_id - PROGRESS_FIRST_ROW ] )
  2 : available = int ( profile . get ( "system_vars" , { } ) . get ( str ( int ( values [ 4 ] ) ) , 0 ) ) >= int ( values [ 5 ] )
 return Status . AVAILABLE if available else Status . LOCKED
static func has_available ( library : LegacyLibrary , profile : Dictionary ) -> bool :
 for row in library . tables [ TABLE ] . rows :
  if status ( row . values , int ( row . id ) , profile ) == Status . AVAILABLE : return true
 return false
static func rewards ( library : LegacyLibrary , row_id : int , hero : int ) -> Array [ Dictionary ] :
 var granted : Array [ Dictionary ] = [ ]
 for link in library . row ( TABLE , row_id ) . links :
  var table = int ( link [ 0 ] )
  var item = int ( link [ 1 ] )
  if table == 2 and int ( library . row ( 2 , item ) . values [ 8 ] ) != hero : continue
  granted . append ( QuestRules . reward ( library , table , item , int ( link [ 2 ] ) ) )
 return granted
static func plan_claim ( library : LegacyLibrary , profile : Dictionary , row_id : int , seed_value : int ) -> Dictionary :
 if row_id < 0 or row_id >= library . tables [ TABLE ] . rows . size ( ) : return { }
 var row = library . row ( TABLE , row_id )
 if status ( row . values , row_id , profile ) != Status . AVAILABLE : return { }
 var granted = rewards ( library , row_id , int ( profile . hero ) )
 var next = profile . duplicate ( true )
 PurchaseService . grant ( next , granted , library , seed_value )
 Progression . settle ( library , next )
 if not next . has ( "claimed_rewards" ) : next . claimed_rewards = { }
 next . claimed_rewards [ str ( row_id ) ] = true
 return { "state" : next , "rewards" : granted }
