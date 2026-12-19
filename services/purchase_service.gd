class_name PurchaseService
extends RefCounted
var content : LegacyLibrary
var saves : SaveStore
var offers : Array [ Dictionary ] = [ ]
var _busy : bool = false
const RETIRED_MAX_LEVEL_OFFER = "YiJianManJi"
const SHOP_TABLE = 25
const COLLECTOR_GIFT = "26:6"
const COIN_GIFT = "54:0"
const MAX_SHOP_QUANTITY = 9999
const SAFE_CURRENCY_CAP = 9007199254740990
func _init ( library : LegacyLibrary , store : SaveStore ) -> void :
 content = library
 saves = store
 _build_catalog ( )
func _build_catalog ( ) -> void :
 for row in content . tables [ SHOP_TABLE ] . rows :
  var item : Array = row . values [ 0 ]
  if int ( item [ 0 ] ) == 1 and int ( content . row ( 1 , int ( item [ 1 ] ) ) . values [ 6 ] ) == 10 : continue
  var cost = shop_cost ( row . values )
  offers . append ( { "id" : "%d:%d" % [ SHOP_TABLE , int ( row . id ) ] , "table" : SHOP_TABLE , "row" : int ( row . id ) ,
   "currency" : cost . currency , "amount" : cost . amount } )
 _add_exchange ( 36 , 0 , 152 )
 _add_exchange ( 36 , 1 , 360 )
 for row in content . tables [ 42 ] . rows : _add_exchange ( 42 , int ( row . id ) , 888 )
 _add_exchange ( 54 , 0 , 210 )
func _add_exchange ( table : int , row : int , price : int ) -> void :
 offers . append ( { "id" : "%d:%d" % [ table , row ] , "table" : table , "row" : row , "currency" : "ingots" , "amount" : price } )
func _offer ( id : String ) -> Dictionary :
 for offer in offers :
  if offer . id == id :
   return offer
 return { }
func artifact_offer ( hero : int , level : int ) -> String :
 var category = 2 if level <= 25 else ( 3 if level <= 30 else 4 )
 for row in content . tables [ 42 ] . rows :
  if int ( row . values [ 7 ] ) == hero and int ( row . values [ 8 ] ) == category :
   return "42:%d" % int ( row . id )
 return ""
static func shop_cost ( values : Array ) -> Dictionary :
 if int ( values [ 2 ] ) > 0 : return { "currency" : "ingots" , "amount" : int ( values [ 2 ] ) }
 return { "currency" : "coins" , "amount" : int ( values [ 4 ] ) }
func unit_price ( id : String ) -> int :
 return int ( _offer ( id ) . get ( "amount" , 0 ) )
func rewards_for ( id : String , hero : int , random_seed : int = 0 , quantity : int = 1 ) -> Array [ Dictionary ] :
 var offer = _offer ( id )
 var result : Array [ Dictionary ] = [ ]
 if offer . is_empty ( ) :
  return result
 var offer_table = int ( offer . table )
 var row = content . row ( offer_table , int ( offer . row ) )
 if offer_table == SHOP_TABLE :
  var item : Array = row . values [ 0 ]
  var reward = QuestRules . reward ( content , int ( item [ 0 ] ) , int ( item [ 1 ] ) , int ( row . values [ 1 ] ) )
  reward . quantity = int ( reward . quantity ) * quantity
  result . append ( reward )
  return result
 var random = RandomNumberGenerator . new ( )
 random . seed = random_seed
 for link in row . links :
  var table_id = int ( link [ 0 ] )
  var item_id = int ( link [ 1 ] )
  var lower = int ( link [ 2 ] )
  var upper = int ( link [ 3 ] )
  if table_id == 2 and offer_table in [ 26 , 36 ] and int ( content . row ( 2 , item_id ) . values [ 8 ] ) != hero :
   continue
  if table_id == 14 and offer_table in [ 26 , 36 ] :
   continue
  var count = maxi ( 1 , random . randi_range ( lower , maxi ( lower , upper ) ) )
  var reward = QuestRules . reward ( content , table_id , item_id , count )
  if table_id == 1 and offer_table == 54 and lower > 0 :
   reward . quantity = lower * maxi ( 1 , upper )
  if offer_table != SHOP_TABLE and quantity > 1 :
   if int ( reward . quantity ) > SAFE_CURRENCY_CAP / quantity :
    reward . quantity = SAFE_CURRENCY_CAP
   else :
    reward . quantity = int ( reward . quantity ) * quantity
  if int ( reward . quantity ) > 0 : result . append ( reward )
 return result
static func grant ( next_state : Dictionary , rewards : Array , library : LegacyLibrary = null , random_seed : int = 0 ,
  equipment_options : Dictionary = { } ) -> void :
 if library != null : InventoryService . migrate ( library , next_state )
 var random = RandomNumberGenerator . new ( )
 random . seed = random_seed
 for reward in rewards :
  var quantity = int ( reward . quantity )
  match str ( reward . kind ) :
   "coins" , "ingots" , "xp" :
    var current = maxi ( 0 , int ( next_state . get ( reward . kind , 0 ) ) )
    var addition = mini ( maxi ( 0 , quantity ) , maxi ( 0 , SAFE_CURRENCY_CAP - current ) )
    next_state [ reward . kind ] = current + addition
   "equipment" :
    for _i in quantity :
     var item = { "uid" : int ( next_state . next_item_id ) , "id" : int ( reward . item ) , "level" : 0 , "refine" : 0 , "gems" : [ ] }
     if library != null :
      item = EquipmentRules . create ( library , int ( reward . item ) , int ( next_state . next_item_id ) , random ,
       int ( equipment_options . get ( "sockets" , 0 ) ) , int ( equipment_options . get ( "rare_count" , 0 ) ) )
      if not equipment_options . is_empty ( ) :
       EquipmentRules . apply_script_strengthen ( library , item , int ( equipment_options . level ) , int ( equipment_options . quality ) )
       if bool ( equipment_options . auto_equip ) :
        var slot = int ( library . row ( 2 , int ( item . id ) ) . values [ 11 ] )
        next_state . equipped [ str ( slot ) ] = int ( item . uid )
     next_state . equipment . append ( item )
     next_state . next_item_id = int ( next_state . next_item_id ) + 1
   _ :
    var key = "%d:%d" % [ int ( reward . table ) , int ( reward . item ) ]
    next_state . inventory [ key ] = int ( next_state . inventory . get ( key , 0 ) ) + quantity
 if library != null :
  InventoryService . rebalance ( library , next_state )
func buy ( offer_id : String , transaction_id : String , preview_seed : int = -1 ,
  checkpoint : Callable = Callable ( ) , quantity : int = 1 ) -> Dictionary :
 if transaction_id . is_empty ( ) :
  return { "ok" : false , "message" : "礼包不存在。" }
 if saves . state . receipts . has ( transaction_id ) :
  var existing : Dictionary = saves . state . receipts [ transaction_id ]
  if existing . offer != offer_id or int ( existing . get ( "quantity" , 1 ) ) != quantity :
   return { "ok" : false , "message" : "订单编号冲突。" }
  return { "ok" : true , "duplicate" : true , "rewards" : existing . rewards , "message" : "购买已完成" }
 var offer = _offer ( offer_id )
 if offer . is_empty ( ) : return { "ok" : false , "message" : "此商品已下架。" }
 var shop_item = int ( offer . table ) == SHOP_TABLE
 var bulk_quantity_allowed = shop_item or offer_id == COIN_GIFT
 if quantity < 1 or quantity > ( MAX_SHOP_QUANTITY if bulk_quantity_allowed else 1 ) :
  return { "ok" : false , "message" : "购买数量无效。" }
 if _busy :
  return { "ok" : false , "message" : "正在保存，请稍候。" }
 if int ( offer . table ) == 42 and offer_id != artifact_offer ( int ( saves . state . hero ) , int ( saves . state . level ) ) :
  return { "ok" : false , "message" : "礼包已更新，请重新打开预览。" }
 var unit_cost = int ( offer . amount )
 if unit_cost < 0 or ( unit_cost > 0 and quantity > SAFE_CURRENCY_CAP / unit_cost ) :
  return { "ok" : false , "message" : "购买数量无效。" }
 var cost = unit_cost * quantity
 var balance = int ( saves . state . get ( offer . currency , 0 ) )
 if balance < 0 :
  return { "ok" : false , "reason" : "bad_balance" , "message" : "存档货币数据异常。" }
 if balance < cost :
  return { "ok" : false , "reason" : offer . currency , "message" : "元宝不足！" if offer . currency == "ingots" else "铜钱不足！" }
 _busy = true
 var next_state = saves . state . duplicate ( true )
 next_state [ offer . currency ] = int ( next_state [ offer . currency ] ) - cost
 var random_seed = transaction_id . hash ( ) if preview_seed < 0 else preview_seed
 var rewards = rewards_for ( offer_id , int ( next_state . hero ) , random_seed , quantity )
 var previous_xp = int ( next_state . xp )
 grant ( next_state , rewards , content , random_seed )
 var experience_gained = int ( next_state . xp ) - previous_xp
 var levels_gained = Progression . settle ( content , next_state )
 var count_key = offer_id if shop_item else "exchange:" + offer_id
 next_state . purchases [ count_key ] = int ( next_state . purchases . get ( count_key , 0 ) ) + 1
 next_state . receipts [ transaction_id ] = { "offer" : offer_id , "quantity" : quantity , "rewards" : rewards ,
  "timestamp" : Time . get_unix_time_from_system ( ) }
 if checkpoint . is_valid ( ) : checkpoint . call ( next_state )
 var saved = saves . commit ( next_state )
 _busy = false
 if not saved :
  return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "duplicate" : false , "rewards" : rewards , "levels_gained" : levels_gained ,
  "experience_gained" : experience_gained , "message" : "购买成功，奖励已到账" }
