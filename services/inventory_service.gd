class_name InventoryService
extends RefCounted
const STACK_LIMIT = 9999
const PAGE_SIZE = 35
const MAX_PAGES = 10
const MAX_CELLS = PAGE_SIZE * MAX_PAGES
const LOCATIONS = [ "bag" , "storage" , "pouch" ]
const QUALITY_NAMES = [ "白色" , "蓝色" , "紫色" , "橙色" , "金色" , "绿色" , "粉色" , "红色" ]
static func equipment_key ( location : String ) -> String :
 return "equipment" if location == "bag" else location + "_equipment"
static func inventory_key ( location : String ) -> String :
 return "inventory" if location == "bag" else location + "_inventory"
static func cell_count ( items : Dictionary ) -> int :
 var count = 0
 for quantity in items . values ( ) : count += ceili ( float ( quantity ) / STACK_LIMIT )
 return count
static func can_pick_up ( library : LegacyLibrary , state : Dictionary , reward : Dictionary ) -> bool :
 match str ( reward . kind ) :
  "equipment" :
   return state . equipment . size ( ) + int ( reward . quantity ) <= capacity ( library , state , 0 )
  "item" :
   var key = "%d:%d" % [ int ( reward . table ) , int ( reward . item ) ]
   var current = int ( state . inventory . get ( key , 0 ) )
   var extra = ceili ( float ( current + int ( reward . quantity ) ) / STACK_LIMIT ) - ceili ( float ( current ) / STACK_LIMIT )
   return cell_count ( state . inventory ) + extra <= capacity ( library , state , 1 )
 return true
static func equipment_entries ( state : Dictionary , location : String = "bag" ) -> Array [ Dictionary ] :
 var result : Array [ Dictionary ] = [ ]
 for item in state . get ( equipment_key ( location ) , [ ] ) :
  if result . size ( ) >= MAX_CELLS : break
  var uid = item . get ( SharedWarehouse . ITEM_KEY , item . uid ) if location == "storage" else item . uid
  result . append ( { "table" : 2 , "item" : int ( item . id ) , "uid" : int ( uid ) , "quantity" : 1 , "container" : location } )
 return result
static func quality ( library : LegacyLibrary , table : int , item : int ) -> int :
 var column : int = { 1 : 5 , 2 : 2 , 14 : 7 } . get ( table , -1 )
 return int ( library . row ( table , item ) . values [ column ] ) if column >= 0 else 0
static func item_category ( library : LegacyLibrary , entry : Dictionary ) -> int :
 if int ( entry . table ) == 2 : return 0
 if int ( entry . table ) != 1 : return 2
 var kind = int ( library . row ( 1 , int ( entry . item ) ) . values [ 6 ] )
 return 3 if kind == 1 else ( 1 if kind == 0 else 2 )
static func migrate ( library : LegacyLibrary , state : Dictionary ) -> bool :
 if int ( state . get ( "inventory_layout_version" , 0 ) ) >= 1 : return false
 var unlocked : Dictionary = state . get ( "bag_unlocked" , { } ) . duplicate ( )
 unlocked [ "0" ] = mini ( MAX_CELLS , maxi ( capacity ( library , state , 0 ) , state . equipment . size ( ) ) )
 unlocked [ "1" ] = mini ( MAX_CELLS , maxi ( capacity ( library , state , 1 ) , cell_count ( state . inventory ) ) )
 state . bag_unlocked = unlocked
 state . inventory_layout_version = 1
 rebalance ( library , state )
 return true
static func restore_virtual_bag ( library : LegacyLibrary , state : Dictionary , reserve : Dictionary ) -> void :
 state . equipment . append_array ( reserve . equipment )
 for key in reserve . inventory :
  state . inventory [ key ] = int ( state . inventory . get ( key , 0 ) ) + int ( reserve . inventory [ key ] )
 rebalance ( library , state )
static func rebalance ( library : LegacyLibrary , state : Dictionary ) -> void :
 var maximum = capacity ( library , state , 0 )
 var keep : Array = [ ]
 var pending : Array = [ ]
 for item in state . equipment :
  if CombatRules . has_id ( state . equipped . values ( ) , int ( item . uid ) ) : keep . append ( item )
  else : pending . append ( item )
 for item in pending :
  if keep . size ( ) < maximum : keep . append ( item )
  else :
   if not state . has ( "pouch_equipment" ) : state . pouch_equipment = [ ]
   state . pouch_equipment . append ( item )
 if keep . size ( ) != state . equipment . size ( ) :
  var ids = { }
  for item in keep : ids [ int ( item . uid ) ] = true
  state . equipment = state . equipment . filter ( func ( item ) : return ids . has ( int ( item . uid ) ) )
 var remaining = capacity ( library , state , 1 )
 for key in state . inventory . keys ( ) :
  var total = int ( state . inventory [ key ] )
  var held = mini ( total , remaining * STACK_LIMIT )
  remaining -= ceili ( float ( held ) / STACK_LIMIT )
  if held == total : continue
  if not state . has ( "pouch_inventory" ) : state . pouch_inventory = { }
  state . pouch_inventory [ key ] = int ( state . pouch_inventory . get ( key , 0 ) ) + total - held
  if held > 0 : state . inventory [ key ] = held
  else : state . inventory . erase ( key )
var content : LegacyLibrary
var saves : SaveStore
var warehouse : SharedWarehouse
func _init ( library : LegacyLibrary , store : SaveStore ) -> void :
 content = library
 saves = store
 warehouse = SharedWarehouse . for_slot ( library , store )
func container_state ( profile : Dictionary , location : String ) -> Dictionary :
 if location != "storage" or warehouse == null : return profile
 warehouse . open ( )
 return warehouse . state
func sort_package ( category : int , location : String = "bag" ) -> Dictionary :
 if category not in [ 0 , 1 ] : return { "ok" : false , "message" : "背包类型无效" }
 if location not in LOCATIONS : return { "ok" : false , "message" : "容器无效" }
 var shared = location == "storage" and warehouse != null
 if shared and not warehouse . open ( ) : return { "ok" : false , "message" : warehouse . last_error }
 var next = ( warehouse . state if shared else saves . state ) . duplicate ( true )
 var equipment_field = equipment_key ( location )
 var item_field = inventory_key ( location )
 var changed = false
 if category == 0 :
  var ordered : Array = [ ]
  for item in next . get ( equipment_field , [ ] ) :
   if bool ( item . get ( "is_new" , false ) ) or ( location == "bag" and CombatRules . has_id ( next . equipped . values ( ) , int ( item . uid ) ) ) :
    ordered . push_front ( item )
   else : ordered . append ( item )
  changed = ordered != next . get ( equipment_field , [ ] )
  next [ equipment_field ] = ordered
 else :
  var groups : Dictionary = { }
  for key in next . get ( item_field , { } ) :
   var table = int ( str ( key ) . get_slice ( ":" , 0 ) )
   if not groups . has ( table ) : groups [ table ] = [ ]
   groups [ table ] . append ( key )
  var tables = groups . keys ( )
  tables . sort ( )
  var ordered : Dictionary = { }
  for table in tables :
   for key in groups [ table ] : ordered [ key ] = next [ item_field ] [ key ]
  changed = ordered . keys ( ) != next . get ( item_field , { } ) . keys ( )
  next [ item_field ] = ordered
 if changed :
  if shared :
   if not warehouse . commit ( next ) : return { "ok" : false , "message" : warehouse . last_error }
  elif not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "" , "changed" : changed }
static func item_entries ( _library : LegacyLibrary , state : Dictionary , location : String = "bag" , offset : int = 0 , limit : int = MAX_CELLS ) -> Array [ Dictionary ] :
 var entries : Array [ Dictionary ] = [ ]
 var items : Dictionary = state . get ( inventory_key ( location ) , { } )
 for key in items :
  var total = int ( items [ key ] )
  if total <= 0 : continue
  var table = int ( str ( key ) . get_slice ( ":" , 0 ) )
  var item = int ( str ( key ) . get_slice ( ":" , 1 ) )
  var stacks = ceili ( float ( total ) / STACK_LIMIT )
  if offset >= stacks :
   offset -= stacks
   continue
  var remaining = total - offset * STACK_LIMIT
  offset = 0
  while remaining > 0 :
   if entries . size ( ) >= limit : return entries
   var quantity = mini ( STACK_LIMIT , remaining )
   entries . append ( { "table" : table , "item" : item , "quantity" : quantity , "aggregate_quantity" : total , "container" : location } )
   remaining -= quantity
 return entries
static func can_sell_item ( library : LegacyLibrary , item : int ) -> bool :
 return int ( library . row ( 1 , item ) . values [ 6 ] ) not in [ 1 , 4 ]
static func can_compose_gem ( library : LegacyLibrary , item : int ) -> bool :
 if item < 0 or item >= library . tables [ 1 ] . rows . size ( ) : return false
 var values : Array = library . row ( 1 , item ) . values
 return int ( values [ 6 ] ) == 1 and int ( values [ 26 ] [ 0 ] ) == 1 and int ( values [ 26 ] [ 1 ] ) >= 0
func compose_preview ( entry : Dictionary ) -> Dictionary :
 var item = int ( entry . get ( "item" , -1 ) )
 if str ( entry . get ( "container" , "bag" ) ) != "bag" : return { "ok" : false , "message" : "请先将宝石取回背包" }
 if int ( entry . get ( "table" , -1 ) ) != 1 or not can_compose_gem ( content , item ) :
  return { "ok" : false , "message" : "此物品不能合成" }
 var values : Array = content . row ( 1 , item ) . values
 return { "ok" : true , "message" : "" , "item" : item , "result" : int ( values [ 26 ] [ 1 ] ) ,
  "required" : int ( values [ 25 ] ) , "available" : int ( saves . state . inventory . get ( "1:%d" % item , 0 ) ) ,
  "coins" : int ( values [ 27 ] ) , "ingots" : int ( values [ 28 ] ) , "revision" : saves . revision }
func compose_gem ( entry : Dictionary , expected_revision : int ) -> Dictionary :
 if saves . revision != expected_revision : return { "ok" : false , "message" : "物品已更新，请重新选择" }
 var plan = compose_preview ( entry )
 if not plan . ok : return plan
 var strings : Dictionary = content . read_json ( "ui/strings.json" )
 if int ( saves . state . coins ) < plan . coins : return { "ok" : false , "message" : strings . GT_MONEY_NOT_ENOUGH }
 if int ( saves . state . ingots ) < plan . ingots : return { "ok" : false , "message" : strings . GT_GOLD_NOT_ENOUGH }
 if plan . available < plan . required : return { "ok" : false , "message" : strings . GT_COMPOSEJEWEL_NOT_ENOUGH }
 var next = saves . state . duplicate ( true )
 PurchaseService . grant ( next , [ { "kind" : "item" , "table" : 1 , "item" : plan . result , "quantity" : 1 } ] , content )
 var key = "1:%d" % int ( plan . item )
 var held = int ( next . inventory . get ( key , 0 ) )
 if held < plan . required : return { "ok" : false , "message" : "物品已更新，请重新选择" }
 if held == plan . required : next . inventory . erase ( key )
 else : next . inventory [ key ] = held - int ( plan . required )
 next . coins = int ( next . coins ) - int ( plan . coins )
 next . ingots = int ( next . ingots ) - int ( plan . ingots )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "合成成功" , "item" : plan . item , "result" : plan . result , "consumed" : plan . required }
func compose_all_preview ( ) -> Dictionary :
 var next = saves . state . duplicate ( true )
 var operations = 0
 var consumed : Dictionary = { }
 var produced : Dictionary = { }
 for level in range ( 1 , GemRules . MAX_LEVEL ) :
  for row in content . tables [ 1 ] . rows :
   var item = int ( row . id )
   if GemRules . level ( content , item ) != level or not can_compose_gem ( content , item ) : continue
   var values : Array = row . values
   var key = "1:%d" % item
   var required = int ( values [ 25 ] )
   var count = int ( next . inventory . get ( key , 0 ) ) / required
   if int ( values [ 27 ] ) > 0 : count = mini ( count , int ( next . coins ) / int ( values [ 27 ] ) )
   if int ( values [ 28 ] ) > 0 : count = mini ( count , int ( next . ingots ) / int ( values [ 28 ] ) )
   if count <= 0 : continue
   var result = "1:%d" % int ( values [ 26 ] [ 1 ] )
   var remainder = int ( next . inventory [ key ] ) - count * required
   if remainder == 0 : next . inventory . erase ( key )
   else : next . inventory [ key ] = remainder
   next . inventory [ result ] = int ( next . inventory . get ( result , 0 ) ) + count
   next . coins = int ( next . coins ) - count * int ( values [ 27 ] )
   next . ingots = int ( next . ingots ) - count * int ( values [ 28 ] )
   operations += count
 if operations == 0 : return { "ok" : false , "message" : "背包中没有可合成的宝石，每3颗同级同类宝石合成1颗" }
 if cell_count ( next . inventory ) > capacity ( content , next , 1 ) :
  return { "ok" : false , "message" : "合成后背包空间不足，请先腾出物品格" }
 for key in saves . state . inventory :
  var delta = int ( saves . state . inventory [ key ] ) - int ( next . inventory . get ( key , 0 ) )
  if delta > 0 : consumed [ key ] = delta
 for key in next . inventory :
  var delta = int ( next . inventory [ key ] ) - int ( saves . state . inventory . get ( key , 0 ) )
  if delta > 0 : produced [ key ] = delta
 return { "ok" : true , "state" : next , "revision" : saves . revision , "operations" : operations ,
  "consumed" : consumed , "produced" : produced , "coins" : int ( saves . state . coins ) - int ( next . coins ) ,
  "ingots" : int ( saves . state . ingots ) - int ( next . ingots ) }
func compose_all_gems ( expected_revision : int , checkpoint : Callable = Callable ( ) ) -> Dictionary :
 if saves . revision != expected_revision : return { "ok" : false , "message" : "物品已更新，请重新合成" }
 var plan = compose_all_preview ( )
 if not plan . ok : return plan
 var next : Dictionary = plan . state
 if checkpoint . is_valid ( ) : next = checkpoint . call ( next )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "一键合成成功，共完成%d次合成" % int ( plan . operations ) , "produced" : plan . produced }
func sell_stack ( entry : Dictionary ) -> Dictionary :
 if int ( entry . get ( "table" , -1 ) ) != 1 : return { "ok" : false , "message" : "物品类型无效" }
 var item = int ( entry . get ( "item" , -1 ) )
 if item < 0 or item >= content . tables [ 1 ] . rows . size ( ) or not can_sell_item ( content , item ) :
  return { "ok" : false , "message" : "此物品不能出售" }
 var key = "1:%d" % item
 var total = int ( saves . state . inventory . get ( key , 0 ) )
 var quantity = int ( entry . get ( "quantity" , 0 ) )
 var values : Array = content . row ( 1 , item ) . values
 if total != int ( entry . get ( "aggregate_quantity" , -1 ) ) or quantity <= 0 or quantity > total or quantity > STACK_LIMIT :
  return { "ok" : false , "message" : "物品状态已改变" }
 var next = saves . state . duplicate ( true )
 var proceeds = int ( values [ 2 ] ) * quantity
 if total == quantity : next . inventory . erase ( key )
 else : next . inventory [ key ] = total - quantity
 next . coins = int ( next . coins ) + proceeds
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "" , "quantity" : quantity , "coins" : proceeds }
static func capacity ( library : LegacyLibrary , state : Dictionary , category : int ) -> int :
 return clampi ( int ( state . get ( "bag_unlocked" , { } ) . get ( str ( category ) , int ( library . row ( 32 , category ) . values [ 1 ] ) ) ) , 1 , MAX_CELLS )
static func row_price ( library : LegacyLibrary , state : Dictionary , category : int ) -> int :
 var data : Array = library . row ( 32 , category ) . values
 var unlocked = capacity ( library , state , category )
 if unlocked >= MAX_CELLS : return 0
 return int ( data [ 2 ] ) + maxi ( 0 , unlocked - int ( data [ 1 ] ) ) / 4 * int ( data [ 3 ] )
func unlock_row ( category : int ) -> Dictionary :
 return unlock_cells ( category , 4 )
static func unlock_quote ( library : LegacyLibrary , state : Dictionary , category : int , requested : int ) -> Dictionary :
 if category not in [ 0 , 1 , 2 ] : return { "ok" : false , "message" : "背包类型无效" }
 var current = capacity ( library , state , category )
 var remaining = MAX_CELLS - current
 var count = clampi ( requested , 0 , remaining )
 var price = 0
 var data : Array = library . row ( 32 , category ) . values
 for index in count :
  var purchased = current + index - int ( data [ 1 ] )
  var group_price = int ( data [ 2 ] ) + maxi ( 0 , purchased ) / 4 * int ( data [ 3 ] )
  var offset = posmod ( purchased , 4 )
  price += ceili ( float ( group_price * ( offset + 1 ) ) / 4.0 ) - ceili ( float ( group_price * offset ) / 4.0 )
 return { "ok" : count > 0 , "message" : "已全部解锁" if remaining == 0 else ( "请输入解锁格数" if count == 0 else "" ) ,
  "count" : count , "remaining" : remaining , "cost" : price , "capacity" : current + count }
func unlock_preview ( category : int , requested : int ) -> Dictionary :
 if category not in [ 0 , 1 , 2 ] : return { "ok" : false , "message" : "背包类型无效" }
 var shared = category == 2 and warehouse != null
 if shared and not warehouse . open ( ) : return { "ok" : false , "message" : warehouse . last_error }
 var layout = warehouse . state if shared else saves . state
 var plan = unlock_quote ( content , layout , category , requested )
 plan . revision = saves . revision
 plan . warehouse_revision = warehouse . revision if shared else -1
 if plan . ok and int ( saves . state . ingots ) < int ( plan . cost ) :
  plan . ok = false
  plan . message = "元宝不足"
  plan . shortage = int ( plan . cost ) - int ( saves . state . ingots )
 return plan
func unlock_cells ( category : int , requested : int , expected_revision : int = -1 , expected_warehouse_revision : int = -1 ) -> Dictionary :
 var plan = unlock_preview ( category , requested )
 if not plan . ok : return plan
 if ( expected_revision >= 0 and expected_revision != saves . revision ) or ( expected_warehouse_revision >= 0 and expected_warehouse_revision != int ( plan . warehouse_revision ) ) :
  return { "ok" : false , "message" : "背包或余额已更新，请重新确认" }
 var price = int ( plan . cost )
 var shared = category == 2 and warehouse != null
 var next = saves . state . duplicate ( true )
 next . ingots = int ( next . ingots ) - price
 var new_capacity = int ( plan . capacity )
 if shared :
  var next_warehouse = warehouse . state . duplicate ( true )
  next_warehouse . bag_unlocked [ "2" ] = new_capacity
  if not warehouse . commit_with_profile ( saves , next , next_warehouse ) : return { "ok" : false , "message" : warehouse . last_error }
 else :
  if not next . has ( "bag_unlocked" ) : next . bag_unlocked = { }
  next . bag_unlocked [ str ( category ) ] = new_capacity
  if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "已解锁 %d 格" % int ( plan . count ) , "cost" : price , "capacity" : new_capacity , "count" : plan . count }
static func entries_for ( library : LegacyLibrary , state : Dictionary , location : String , category : int ) -> Array [ Dictionary ] :
 if category == 0 :
  return equipment_entries ( state , location ) . slice ( 0 , MAX_CELLS )
 var filtered = { }
 for key in state . get ( inventory_key ( location ) , { } ) :
  var entry = { "table" : int ( str ( key ) . get_slice ( ":" , 0 ) ) , "item" : int ( str ( key ) . get_slice ( ":" , 1 ) ) }
  if item_category ( library , entry ) == category : filtered [ key ] = state [ inventory_key ( location ) ] [ key ]
 return item_entries ( library , { inventory_key ( location ) : filtered } , location )
static func category_count ( library : LegacyLibrary , state : Dictionary , location : String , category : int ) -> int :
 if category == 0 : return state . get ( equipment_key ( location ) , [ ] ) . size ( )
 var count = 0
 for key in state . get ( inventory_key ( location ) , { } ) :
  if item_category ( library , { "table" : int ( str ( key ) . get_slice ( ":" , 0 ) ) , "item" : int ( str ( key ) . get_slice ( ":" , 1 ) ) } ) == category :
   count += ceili ( float ( state [ inventory_key ( location ) ] [ key ] ) / STACK_LIMIT )
 return count
func ensure_layout ( ) -> Dictionary :
 var next = saves . state . duplicate ( true )
 if migrate ( content , next ) and not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "" }
func transfer ( entry : Dictionary , destination : String , expected_revision : int ) -> Dictionary :
 var source = str ( entry . get ( "container" , "bag" ) )
 if saves . revision != expected_revision : return { "ok" : false , "message" : "物品已更新，请重新选择" }
 if source not in LOCATIONS or destination not in [ "bag" , "storage" ] or source == destination :
  return { "ok" : false , "message" : "不能转移到此位置" }
 var shared = warehouse != null and ( source == "storage" or destination == "storage" )
 if shared and not warehouse . open ( ) : return { "ok" : false , "message" : warehouse . last_error }
 if shared and source == "storage" and int ( entry . get ( "warehouse_revision" , warehouse . revision ) ) != warehouse . revision :
  return { "ok" : false , "message" : "公用仓库已更新，请重新选择。" , "stale_warehouse" : true }
 var next = saves . state . duplicate ( true )
 var storage = warehouse . state . duplicate ( true ) if shared else next
 var from = storage if source == "storage" else next
 var to = storage if destination == "storage" else next
 var table = int ( entry . get ( "table" , -1 ) )
 var item_id = int ( entry . get ( "item" , -1 ) )
 var available = 0
 if destination == "storage" :
  available = capacity ( content , storage , 2 ) - storage . get ( "storage_equipment" , [ ] ) . size ( ) - cell_count ( storage . get ( "storage_inventory" , { } ) )
 elif table == 2 : available = capacity ( content , next , 0 ) - next . equipment . size ( )
 else : available = capacity ( content , next , 1 ) - cell_count ( next . inventory )
 if table == 2 :
  var uid = int ( entry . get ( "uid" , -1 ) )
  if source == "bag" and CombatRules . has_id ( next . equipped . values ( ) , uid ) : return { "ok" : false , "message" : "请先卸下已穿戴的装备" }
  if shared and destination == "storage" and CombatRules . has_id ( next . get ( "prologue_loans" , { } ) . get ( "equipment" , [ ] ) , uid ) :
   return { "ok" : false , "message" : "序章试炼装备暂不能存入公用仓库。" }
  var source_key = equipment_key ( source )
  var id_key = SharedWarehouse . ITEM_KEY if shared and source == "storage" else "uid"
  var list : Array = from . get ( source_key , [ ] )
  var found = list . find_custom ( func ( item ) : return int ( item [ id_key ] ) == uid )
  if found < 0 : return { "ok" : false , "message" : "装备已不在此处" }
  if available < 1 : return { "ok" : false , "message" : "目标空间不足，请先扩格或整理" }
  var item : Dictionary = list [ found ]
  list . remove_at ( found )
  var target_key = equipment_key ( destination )
  if shared and destination == "storage" :
   SharedWarehouse . add_equipment ( storage , item )
  else :
   if not to . has ( target_key ) : to [ target_key ] = [ ]
   to [ target_key ] . append ( SharedWarehouse . item_for_character ( item , next ) if shared else item )
 else :
  var key = "%d:%d" % [ table , item_id ]
  var source_key = inventory_key ( source )
  var total = int ( from . get ( source_key , { } ) . get ( key , 0 ) )
  var quantity = int ( entry . get ( "quantity" , 0 ) )
  if total != int ( entry . get ( "aggregate_quantity" , -1 ) ) or quantity < 1 or quantity > mini ( STACK_LIMIT , total ) :
   return { "ok" : false , "message" : "物品数量已改变" }
  var target_key = inventory_key ( destination )
  var held = int ( to . get ( target_key , { } ) . get ( key , 0 ) )
  var required = ceili ( float ( held + quantity ) / STACK_LIMIT ) - ceili ( float ( held ) / STACK_LIMIT )
  if required > available : return { "ok" : false , "message" : "目标空间不足，请先扩格或整理" }
  if total == quantity : from [ source_key ] . erase ( key )
  else : from [ source_key ] [ key ] = total - quantity
  if not to . has ( target_key ) : to [ target_key ] = { }
  to [ target_key ] [ key ] = held + quantity
 if shared :
  if not warehouse . commit_with_profile ( saves , next , storage ) : return { "ok" : false , "message" : warehouse . last_error }
 elif not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "已存入仓库" if destination == "storage" else "已取回背包" }
func batch_preview ( location : String , category : int , qualities : Array , operation : String ) -> Dictionary :
 if location not in LOCATIONS or category not in [ 0 , 1 , 2 , 3 ] or operation not in [ "sell" , "resolve" ] :
  return { "ok" : false , "message" : "操作类型无效" }
 var selected_qualities : Array [ int ] = [ ]
 for value in qualities :
  if int ( value ) in range ( QUALITY_NAMES . size ( ) ) and not selected_qualities . has ( int ( value ) ) : selected_qualities . append ( int ( value ) )
 selected_qualities . sort ( )
 var service = EquipmentService . new ( content , saves )
 var shared = location == "storage" and warehouse != null
 if shared and not warehouse . open ( ) : return { "ok" : false , "message" : warehouse . last_error }
 var snapshot = warehouse . state if shared else saves . state
 var entries = entries_for ( content , snapshot , location , category )
 var targets : Array = [ ]
 var rewards : Array = [ ]
 var skipped = 0
 var quantity = 0
 for entry in entries :
  if not selected_qualities . has ( quality ( content , int ( entry . table ) , int ( entry . item ) ) ) : continue
  if int ( entry . table ) == 2 :
   var item = SharedWarehouse . find_item ( snapshot , int ( entry . uid ) ) if shared else service . instance ( int ( entry . uid ) , location )
   if ( location == "bag" and service . is_equipped ( int ( entry . uid ) ) ) or bool ( item . get ( "locked" , false ) ) :
    skipped += 1
    continue
   var result = service . disposal_rewards ( item , operation )
   if not result . ok : return result
   rewards . append_array ( result . rewards )
  elif operation == "sell" and int ( entry . table ) == 1 and can_sell_item ( content , int ( entry . item ) ) :
   rewards . append ( { "kind" : "coins" , "quantity" : int ( content . row ( 1 , int ( entry . item ) ) . values [ 2 ] ) * int ( entry . quantity ) } )
  else :
   skipped += 1
   continue
  targets . append ( entry )
  quantity += int ( entry . quantity )
 var merged = { }
 for reward in rewards :
  var key = str ( reward . kind ) + ":" + str ( reward . get ( "table" , 0 ) ) + ":" + str ( reward . get ( "item" , 0 ) )
  if not merged . has ( key ) : merged [ key ] = reward . duplicate ( )
  else : merged [ key ] . quantity = int ( merged [ key ] . quantity ) + int ( reward . quantity )
 return { "ok" : true , "message" : "" , "container" : location , "category" : category , "qualities" : selected_qualities ,
  "operation" : operation , "revision" : saves . revision , "targets" : targets , "rewards" : merged . values ( ) ,
  "stacks" : targets . size ( ) , "quantity" : quantity , "skipped" : skipped , "warehouse_revision" : warehouse . revision if shared else -1 }
func batch_commit ( preview : Dictionary , checkpoint : Callable = Callable ( ) ) -> Dictionary :
 if int ( preview . get ( "revision" , -1 ) ) != saves . revision : return { "ok" : false , "message" : "背包已更新，请重新预览后确认" }
 var plan = batch_preview ( str ( preview . get ( "container" , "" ) ) , int ( preview . get ( "category" , -1 ) ) , preview . get ( "qualities" , [ ] ) , str ( preview . get ( "operation" , "" ) ) )
 if not plan . ok : return plan
 if int ( preview . get ( "warehouse_revision" , -1 ) ) != int ( plan . warehouse_revision ) :
  return { "ok" : false , "message" : "公用仓库已更新，请重新预览后确认。" }
 if plan . targets . is_empty ( ) and not checkpoint . is_valid ( ) : return { "ok" : false , "message" : "没有符合条件的物品" }
 var next = saves . state . duplicate ( true )
 var shared = int ( plan . warehouse_revision ) >= 0
 var storage = warehouse . state . duplicate ( true ) if shared else next
 var ids = { }
 for entry in plan . targets :
  if int ( entry . table ) == 2 : ids [ int ( entry . uid ) ] = true
  else :
   var key = "%d:%d" % [ int ( entry . table ) , int ( entry . item ) ]
   var field = inventory_key ( plan . container )
   storage [ field ] [ key ] = int ( storage [ field ] [ key ] ) - int ( entry . quantity )
   if int ( storage [ field ] [ key ] ) == 0 : storage [ field ] . erase ( key )
 if not ids . is_empty ( ) :
  var field = equipment_key ( plan . container )
  var id_key = SharedWarehouse . ITEM_KEY if shared else "uid"
  storage [ field ] = storage [ field ] . filter ( func ( item ) : return not ids . has ( int ( item [ id_key ] ) ) )
 PurchaseService . grant ( next , plan . rewards , content )
 if checkpoint . is_valid ( ) : checkpoint . call ( next )
 if shared :
  if not warehouse . commit_with_profile ( saves , next , storage ) : return { "ok" : false , "message" : warehouse . last_error }
 elif not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "已处理%d格，共%d件" % [ int ( plan . stacks ) , int ( plan . quantity ) ] , "rewards" : plan . rewards , "removed" : plan . stacks }
