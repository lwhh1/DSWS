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
 ## 目标档与 10 级装备窗口/60 周期对齐：基础目标等级 = ceil(level/10)*10 - 60*floor((level-1)/60)。
 var safe_level = maxi ( 1 , int ( level ) )
 var cycle = int ( floor ( float ( safe_level - 1 ) / 60.0 ) )
 var base_tier = ceili ( float ( safe_level ) / 10.0 ) * 10 - 60 * cycle
 var target_tier = int ( base_tier ) / 5 - 1
 if first_draw and initial . has ( target_tier ) : return initial [ target_tier ]
 if regular . has ( target_tier ) : return regular [ target_tier ]
 # 回退：仅在缺失目标档时选不高于目标档的最近行，仍由 _pool 按等级严格过滤。
 for tier in range ( target_tier , -1 , -1 ) :
  if regular . has ( tier ) : return regular [ tier ]
 return { }
static func _pool ( library : LegacyLibrary , row : Dictionary , role : int , level : int = 0 ) -> Array :
 ## 装备候选含全部职业；职业条件概率在 _pick_lottery 内两阶段分配。role 形参保留以兼容调用点。
 ## level>0 时按关卡等级过滤：套装档位周期 / 非套窗口，高周期映射生成副本。
 var source = row
 if level > 0 :
  source = LootPoolRules . filter_pool_for_level ( library , row , level )
 return source . links . filter ( func ( link ) : return int ( link [ 0 ] ) == 1 or int ( link [ 0 ] ) == 2 )
static func _special ( library : LegacyLibrary , row : Dictionary ) -> Dictionary :
 return library . row ( 28 , int ( row . values [ 3 ] [ 1 ] ) )
static func _quantity ( link : Array ) -> int :
 return maxi ( 1 , int ( link [ 2 ] ) )
static func _own_equip_count ( library : LegacyLibrary , pool : Array , role : int ) -> int :
 var n = 0
 for link in pool :
  if int ( link [ 0 ] ) == 2 and int ( library . row ( 2 , int ( link [ 1 ] ) ) . values [ 8 ] ) == role :
   n += 1
 return n
static func _equip_budget ( library : LegacyLibrary , pool : Array , role : int ) -> int :
 var own = _own_equip_count ( library , pool , role )
 if own > 0 : return own
 var total = 0
 for link in pool :
  if int ( link [ 0 ] ) == 2 : total += 1
 return total
static func _pick_lottery ( library : LegacyLibrary , pool : Array , role : int ,
  random : RandomNumberGenerator , budget : Dictionary ) -> Array :
 var non_equip : Array = [ ]
 var equip_by_role : Dictionary = { }
 for link in pool :
  var table = int ( link [ 0 ] )
  if table == 2 :
   var link_role = int ( library . row ( 2 , int ( link [ 1 ] ) ) . values [ 8 ] )
   if not equip_by_role . has ( link_role ) : equip_by_role [ link_role ] = [ ]
   equip_by_role [ link_role ] . append ( link )
  else :
   non_equip . append ( link )
 var item_total = non_equip . size ( )
 var equip_total = int ( budget . get ( "equip" , 0 ) )
 var grand_total = item_total + equip_total
 if grand_total == 0 : return [ ]
 var ticket = GroundLootRules . roll ( random , grand_total )
 if ticket < item_total :
  var pick_index = GroundLootRules . roll ( random , non_equip . size ( ) )
  var link : Array = non_equip [ pick_index ]
  pool . erase ( link )
  return link
 var role_keys : Array = equip_by_role . keys ( )
 var weights : Array = [ ]
 var role_total = 0
 for link_role in role_keys :
  var w = 3 if int ( link_role ) == role else 1
  weights . append ( w )
  role_total += w
 var ticket2 = GroundLootRules . roll ( random , role_total )
 var picked_role = int ( role_keys [ 0 ] )
 for i in role_keys . size ( ) :
  if ticket2 < int ( weights [ i ] ) : picked_role = int ( role_keys [ i ] ) ; break
  ticket2 -= int ( weights [ i ] )
 var role_links : Array = equip_by_role [ picked_role ]
 var pick_index = GroundLootRules . roll ( random , role_links . size ( ) )
 var link : Array = role_links [ pick_index ]
 pool . erase ( link )
 budget [ "equip" ] = int ( budget . get ( "equip" , 0 ) ) - 1
 return link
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
 var rare_pool = _pool ( library , special , role , int ( state . level ) ) if guaranteed > 0 else [ ]
 var normal_pool = _pool ( library , row , role , int ( state . level ) )
 if rare_pool . size ( ) < guaranteed or normal_pool . size ( ) < count - guaranteed :
  return { "ok" : false , "reason" : "pool" }
 var next = state . duplicate ( true )
 next [ currency ] = int ( state [ currency ] ) - cost
 next . system_vars [ FIRST_FLAGS [ currency ] ] = 1
 var rewards : Array [ Dictionary ] = [ ]
 var uid = int ( next . next_item_id )
 var rare_budget = { "equip" : _equip_budget ( library , rare_pool , role ) }
 var normal_budget = { "equip" : _equip_budget ( library , normal_pool , role ) }
 for index in count :
  var pool = rare_pool if index < guaranteed else normal_pool
  var budget = rare_budget if index < guaranteed else normal_budget
  var link : Array = _pick_lottery ( library , pool , role , random , budget )
  if link . is_empty ( ) : return { "ok" : false , "reason" : "pool" }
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
 var rare_pool = _pool ( library , special , role , int ( state . level ) ) if guaranteed > 0 else [ ]
 var normal_pool = _pool ( library , row , role , int ( state . level ) )
 var rare_budget = { "equip" : _equip_budget ( library , rare_pool , role ) }
 var normal_budget = { "equip" : _equip_budget ( library , normal_pool , role ) }
 var seen : Dictionary = { }
 var inventory : Array = state . equipment + state . get ( "pouch_equipment" , [ ] )
 for index in count :
  var reward : Variant = record . rewards [ index ]
  if not reward is Dictionary or not reward . has_all ( [ "table" , "item" , "quantity" , "kind" , "name" ] ) or not SaveValidator . integer ( reward . table , 1 , 2 ) or not SaveValidator . integer ( reward . item ) or not SaveValidator . integer ( reward . quantity , 1 ) or not reward . name is String :
   return false
  var pool = rare_pool if index < guaranteed else normal_pool
  var budget = rare_budget if index < guaranteed else normal_budget
  var found = pool . find_custom ( func ( link ) :
   return int ( link [ 0 ] ) == int ( reward . table ) and int ( link [ 1 ] ) == int ( reward . item ) and _quantity ( link ) == int ( reward . quantity ) )
  if found < 0 : return false
  pool . remove_at ( found )
  var expected = QuestRules . reward ( library , int ( reward . table ) , int ( reward . item ) , int ( reward . quantity ) )
  if reward . name != expected . name or reward . kind != expected . kind : return false
  if int ( reward . table ) == 2 :
   if int ( budget [ "equip" ] ) <= 0 : return false
   budget [ "equip" ] = int ( budget [ "equip" ] ) - 1
   if not SaveValidator . integer ( reward . get ( "uid" ) , 1 ) : return false
   var uid = int ( reward . uid )
   if seen . has ( uid ) or not inventory . any ( func ( item ) : return int ( item . uid ) == uid and int ( item . id ) == int ( reward . item ) ) :
    return false
   seen [ uid ] = true
 return true
