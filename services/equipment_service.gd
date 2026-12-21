class_name EquipmentService
extends RefCounted
const SLOT_NAMES = [ "武器" , "胸甲" , "肩甲" , "腰带" , "鞋子" ]
const RUNNING_LIGHT_COLORS = [ Color . WHITE , Color ( "0096ff" ) , Color ( "b272ea" ) , Color ( "f4a701" ) , Color ( "fcff00" ) , Color ( "fcff00" ) , Color ( "ff8dcc" ) , Color ( "ff4848" ) ]
var content : LegacyLibrary
var saves : SaveStore
static func appearance ( library : LegacyLibrary , state : Dictionary ) -> Dictionary :
 var result : Dictionary = { }
 var worn : Array = state . equipped . values ( )
 for item in state . equipment :
  if not CombatRules . has_id ( worn , int ( item . uid ) ) : continue
  var values : Array = library . row ( 2 , int ( item . id ) ) . values
  result [ int ( values [ 9 ] ) ] = int ( values [ 10 ] )
 return result
static func running_lights ( library : LegacyLibrary , state : Dictionary ) -> Dictionary :
 var result : Dictionary = { }
 var worn : Array = state . equipped . values ( )
 for item in state . equipment :
  if not CombatRules . has_id ( worn , int ( item . uid ) ) : continue
  var values : Array = library . row ( 2 , int ( item . id ) ) . values
  var quality = int ( values [ 2 ] )
  if quality <= 0 or quality >= RUNNING_LIGHT_COLORS . size ( ) : continue
  var opacity : float = 0.0
  for star in item . get ( "strengthen_qualities" , [ ] ) :
   if int ( star ) == 0 : opacity = EquipmentRules . _f32 ( opacity + 10.333333015441896 )
   elif int ( star ) == 1 : opacity = EquipmentRules . _f32 ( opacity + 5.166666507720947 )
  if opacity <= 0.0 : continue
  var color : Color = RUNNING_LIGHT_COLORS [ quality ]
  color . a = float ( clampi ( int ( 100.0 + opacity ) , 0 , 255 ) ) / 255.0
  result [ int ( values [ 9 ] ) ] = color
 return result
func _init ( library : LegacyLibrary , store : SaveStore ) -> void :
 content = library
 saves = store
func instance ( uid : int , location : String = "bag" ) -> Dictionary :
 if location == "storage" :
  var warehouse = SharedWarehouse . for_slot ( content , saves )
  if warehouse != null :
   return SharedWarehouse . find_item ( warehouse . state , uid ) if warehouse . open ( ) else { }
 for item in saves . state . get ( InventoryService . equipment_key ( location ) , [ ] ) :
  if int ( item . uid ) == uid :
   return item
 return { }
func is_equipped ( uid : int ) -> bool :
 for equipped_uid in saves . state . equipped . values ( ) :
  if int ( equipped_uid ) == uid :
   return true
 return false
func disposable_common ( ) -> Array [ int ] :
 var result : Array [ int ] = [ ]
 for item in saves . state . equipment :
  if int ( content . row ( 2 , int ( item . id ) ) . values [ 2 ] ) < 2 and not is_equipped ( int ( item . uid ) ) :
   result . append ( int ( item . uid ) )
 return result
func disposal_rewards ( item : Dictionary , operation : String ) -> Dictionary :
 var data : Array = content . row ( 2 , int ( item . id ) ) . values
 if operation == "sell" :
  return { "ok" : true , "rewards" : [ { "kind" : "coins" , "quantity" : int ( data [ 1 ] ) } ] }
 if operation != "resolve" : return { "ok" : false , "message" : "装备操作无效" }
 var levels : Array = content . row ( 15 , int ( data [ 33 ] [ 1 ] ) ) . values
 var strengthened = int ( item . get ( "level" , 0 ) )
 if strengthened < 0 or strengthened >= levels . size ( ) or int ( levels [ strengthened ] [ 1 ] ) < 0 :
  return { "ok" : false , "message" : "装备强化数据无效" }
 var config : Array = content . row ( 16 , int ( levels [ strengthened ] [ 1 ] ) ) . values
 var rank = maxi ( 1 , int ( data [ 5 ] ) / 5 )
 var rewards : Array [ Dictionary ] = [ ]
 for index in 3 :
  var quantity = int ( config [ 5 + index * 2 ] ) + int ( config [ 6 + index * 2 ] ) * rank
  if quantity > 0 : rewards . append ( { "kind" : "item" , "table" : 1 , "item" : 3 + index , "quantity" : quantity } )
 return { "ok" : true , "rewards" : rewards }
func dispose ( uids : Array [ int ] , operation : String ) -> Dictionary :
 var strings : Dictionary = content . read_json ( "ui/strings.json" )
 if uids . is_empty ( ) :
  return { "ok" : false , "message" : strings . GT_NO_SELL_EQUIP if operation == "sell" else strings . GT_NO_RESOLVE_EQUIP }
 var selected : Dictionary = { }
 var rewards : Array = [ ]
 for uid in uids :
  if selected . has ( uid ) : continue
  var item = instance ( uid )
  if item . is_empty ( ) or is_equipped ( uid ) : return { "ok" : false , "message" : "装备状态已改变" }
  var plan = disposal_rewards ( item , operation )
  if not plan . ok : return plan
  selected [ uid ] = true
  rewards . append_array ( plan . rewards )
 var next = saves . state . duplicate ( true )
 next . equipment = next . equipment . filter ( func ( item ) : return not selected . has ( int ( item . uid ) ) )
 PurchaseService . grant ( next , rewards , content )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "" , "removed" : selected . size ( ) , "rewards" : rewards }
func toggle ( uid : int , checkpoint : Callable = Callable ( ) ) -> Dictionary :
 if BossRushRules . active ( saves . state ) : return { "ok" : false , "message" : BossRushRules . LOCK_MESSAGE }
 var item = instance ( uid )
 if item . is_empty ( ) :
  return { "ok" : false , "message" : "装备不存在" }
 var values : Array = content . row ( 2 , int ( item . id ) ) . values
 if int ( values [ 8 ] ) != int ( saves . state . hero ) :
  return { "ok" : false , "message" : "这件装备不适合当前角色" }
 if int ( saves . state . level ) < int ( values [ 5 ] ) :
  return { "ok" : false , "message" : "需要达到 %d 级" % int ( values [ 5 ] ) }
 var slot = str ( int ( values [ 11 ] ) )
 var removing = int ( saves . state . equipped . get ( slot , -1 ) ) == uid
 var next_state = saves . state . duplicate ( true )
 if removing :
  next_state . equipped . erase ( slot )
 else :
  next_state . equipped [ slot ] = uid
  if checkpoint . is_valid ( ) : checkpoint . call ( next_state )
 if not saves . commit ( next_state ) :
  return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : ( "已卸下 " if removing else "已穿戴 " ) + str ( values [ 0 ] ) }
func strengthen_quote ( uid : int ) -> Dictionary :
 if BossRushRules . active ( saves . state ) : return { "ok" : false , "message" : BossRushRules . LOCK_MESSAGE }
 var item = instance ( uid )
 if item . is_empty ( ) : return { "ok" : false , "message" : "装备不存在" }
 var config = EquipmentRules . strengthen_config ( content , item )
 if config . is_empty ( ) :
  return { "ok" : false , "code" : 12 , "message" : content . read_json ( "ui/strings.json" ) . GT_STRENGTHEN_MAX }
 var values : Array = content . row ( 2 , int ( item . id ) ) . values
 return { "ok" : true , "level" : int ( item . get ( "level" , 0 ) ) , "maximum" : int ( values [ 34 ] ) ,
  "coins" : EquipmentRules . strengthen_cost ( config , int ( values [ 5 ] ) ) ,
  "materials" : [ int ( config [ 0 ] ) , int ( config [ 1 ] ) , int ( config [ 2 ] ) ] , "config" : config }
func strengthen ( uid : int , lucky_id : int = -1 , expected_level : int = -1 , random_seed : int = -1 ,
  checkpoint : Callable = Callable ( ) ) -> Dictionary :
 var quote = strengthen_quote ( uid )
 if not quote . ok : return quote
 if expected_level >= 0 and int ( quote . level ) != expected_level :
  return { "ok" : false , "message" : "装备状态已改变" }
 var strings : Dictionary = content . read_json ( "ui/strings.json" )
 for index in 3 :
  var required = int ( quote . materials [ index ] )
  if int ( saves . state . inventory . get ( "1:%d" % ( 3 + index ) , 0 ) ) < required :
   return { "ok" : false , "code" : 14 , "message" : strings . GT_STUFF_NOT_ENOUGH , "item" : 3 + index }
 if int ( saves . state . coins ) < int ( quote . coins ) :
  return { "ok" : false , "code" : 13 , "message" : strings . GT_MONEY_NOT_ENOUGH }
 var lucky : Array = [ ]
 if lucky_id >= 0 :
  if lucky_id >= content . tables [ 1 ] . rows . size ( ) or int ( content . row ( 1 , lucky_id ) . values [ 6 ] ) != 5 or int ( saves . state . inventory . get ( "1:%d" % lucky_id , 0 ) ) < 1 :
   return { "ok" : false , "message" : "幸运符状态已改变" }
  lucky = content . row ( 1 , lucky_id ) . values
 var next = saves . state . duplicate ( true )
 var random = RandomNumberGenerator . new ( )
 if random_seed < 0 : random . randomize ( )
 else : random . seed = random_seed
 var quality = EquipmentRules . strengthen_quality ( quote . config , lucky , random )
 var preset = int ( next . get ( "system_vars" , { } ) . get ( "69" , 0 ) )
 if checkpoint . is_valid ( ) and preset in [ 1 , 2 , 3 , 4 ] : quality = 4 - preset
 var target : Dictionary = { }
 for item in next . equipment :
  if int ( item . uid ) == uid :
   target = item
   break
 EquipmentRules . complete_instance ( content , target )
 var stat = "attack" if int ( content . row ( 2 , int ( target . id ) ) . values [ 11 ] ) == 0 else "defense"
 var gain = EquipmentRules . strengthen_gain ( int ( target . base_stats . get ( stat , 0 ) ) , quote . config , quality )
 target . stats [ stat ] = int ( target . stats . get ( stat , 0 ) ) + gain
 target . strengthen_qualities . append ( quality )
 target . level = int ( quote . level ) + 1
 next . coins = int ( next . coins ) - int ( quote . coins )
 for index in 3 : _consume ( next , "1:%d" % ( 3 + index ) , int ( quote . materials [ index ] ) )
 if lucky_id >= 0 : _consume ( next , "1:%d" % lucky_id , 1 )
 if checkpoint . is_valid ( ) : checkpoint . call ( next )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "code" : 15 + quality , "quality" : quality , "gain" : gain , "stat" : stat , "level" : int ( target . level ) , "message" : "" }
func reforge_quote ( uid : int ) -> Dictionary :
 if BossRushRules . active ( saves . state ) : return { "ok" : false , "message" : BossRushRules . LOCK_MESSAGE }
 var item = instance ( uid )
 if item . is_empty ( ) : return { "ok" : false , "message" : "请选择装备" }
 var gems : Array [ int ] = [ ]
 var returned : Dictionary = saves . state . inventory . duplicate ( )
 for gem in item . get ( "gems" , [ ] ) :
  if int ( gem ) < 0 : continue
  gems . append ( int ( gem ) )
  var key = "1:%d" % int ( gem )
  returned [ key ] = int ( returned . get ( key , 0 ) ) + 1
 var message = ""
 if int ( item . get ( "level" , 0 ) ) == 0 and item . get ( "strengthen_qualities" , [ ] ) . is_empty ( ) and gems . is_empty ( ) :
  message = "该装备未强化且未镶嵌宝石，无需重铸"
 elif InventoryService . cell_count ( returned ) > InventoryService . capacity ( content , saves . state , 1 ) :
  message = "物品背包空间不足，请先腾出空间接收宝石"
 return { "ok" : message . is_empty ( ) , "message" : message , "uid" : uid , "revision" : saves . revision ,
  "level" : int ( item . get ( "level" , 0 ) ) , "gems" : gems , "returned_inventory" : returned }
func reforge ( preview : Dictionary , checkpoint : Callable = Callable ( ) ) -> Dictionary :
 if not preview . get ( "ok" , false ) : return preview
 if int ( preview . get ( "revision" , -1 ) ) != saves . revision :
  return { "ok" : false , "message" : "装备或背包状态已改变，请重新确认重铸" }
 var quote = reforge_quote ( int ( preview . get ( "uid" , -1 ) ) )
 if not quote . ok : return quote
 var next = saves . state . duplicate ( true )
 for item in next . equipment :
  if int ( item . uid ) != int ( quote . uid ) : continue
  EquipmentRules . complete_instance ( content , item )
  item . level = 0
  item . strengthen_qualities = [ ]
  item . stats = item . base_stats . duplicate ( true )
  for index in item . gems . size ( ) : item . gems [ index ] = -1
  break
 next . inventory = quote . returned_inventory
 if checkpoint . is_valid ( ) : checkpoint . call ( next )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "message" : "重铸完成：强化已归零，返还 %d 颗宝石" % quote . gems . size ( ) , "gems" : quote . gems }
static func _consume ( state : Dictionary , key : String , count : int ) -> void :
 if count <= 0 : return
 var remaining = int ( state . inventory . get ( key , 0 ) ) - count
 if remaining > 0 : state . inventory [ key ] = remaining
 else : state . inventory . erase ( key )
func refine_quote ( uid : int , index : int = 0 ) -> Dictionary :
 if BossRushRules . active ( saves . state ) : return { "ok" : false , "message" : BossRushRules . LOCK_MESSAGE }
 var item = instance ( uid )
 if item . is_empty ( ) : return { "ok" : false , "message" : "装备不存在" }
 var rare : Array = item . get ( "rare_attributes" , [ ] )
 if rare . is_empty ( ) : return { "ok" : false , "message" : content . read_json ( "ui/strings.json" ) . GT_REFINE_INFO }
 if index < 0 or index >= rare . size ( ) : return { "ok" : false , "message" : "请选择精炼属性" }
 return { "ok" : true , "slot" : index , "old_id" : int ( rare [ index ] ) , "rare" : rare . duplicate ( ) ,
  "coins" : int ( content . row ( 5 , int ( rare [ index ] ) ) . values [ 12 ] ) ,
  "materials" : int ( content . row ( 2 , int ( item . id ) ) . values [ 37 ] ) ,
  "candidates" : EquipmentRules . refine_candidates ( content , item ) }
func refine ( uid : int , index : int , expected_rare : Array = [ ] , random_seed : int = -1 ,
  checkpoint : Callable = Callable ( ) ) -> Dictionary :
 var quote = refine_quote ( uid , index )
 if not quote . ok : return quote
 if not _same_gems ( quote . rare , expected_rare ) : return { "ok" : false , "message" : "装备状态已改变" }
 var strings : Dictionary = content . read_json ( "ui/strings.json" )
 if int ( saves . state . inventory . get ( "1:9" , 0 ) ) < int ( quote . materials ) :
  return { "ok" : false , "code" : 21 , "message" : strings . GT_REFINEGOOD + strings . GT_NOT_ENOUGH }
 if int ( saves . state . coins ) < int ( quote . coins ) : return { "ok" : false , "code" : 13 , "message" : strings . GT_MONEY_NOT_ENOUGH }
 var random = RandomNumberGenerator . new ( )
 if random_seed < 0 : random . randomize ( )
 else : random . seed = random_seed
 var replacement = EquipmentRules . pick_assigned_affix ( content , instance ( uid ) , index , random ) if index >= 4 else EquipmentRules . refine_pick ( content , quote . candidates , random )
 if replacement < 0 : return { "ok" : false , "message" : "没有可替换的稀有属性" }
 var next = saves . state . duplicate ( true )
 for item in next . equipment :
  if int ( item . uid ) == uid :
   item . rare_attributes [ index ] = replacement
   break
 next . coins = int ( next . coins ) - int ( quote . coins )
 _consume ( next , "1:9" , int ( quote . materials ) )
 if checkpoint . is_valid ( ) : checkpoint . call ( next )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "slot" : index , "old_id" : int ( quote . old_id ) , "new_id" : replacement , "coins" : int ( quote . coins ) , "materials" : int ( quote . materials ) , "message" : "" }
func mount_quote ( uid : int , jewel_id : int ) -> Dictionary :
 if BossRushRules . active ( saves . state ) : return { "ok" : false , "message" : BossRushRules . LOCK_MESSAGE }
 var item = instance ( uid )
 if item . is_empty ( ) : return { "ok" : false , "message" : "装备不存在" }
 var strings : Dictionary = content . read_json ( "ui/strings.json" )
 if jewel_id < 0 or jewel_id >= content . tables [ 1 ] . rows . size ( ) or int ( content . row ( 1 , jewel_id ) . values [ 6 ] ) != 1 or int ( saves . state . inventory . get ( "1:%d" % jewel_id , 0 ) ) < 1 :
  return { "ok" : false , "code" : 19 , "message" : strings . GT_CANT_FIND_STRENG_JEWEL }
 var slot = -1
 var gems : Array = item . get ( "gems" , [ -1 , -1 , -1 , -1 ] )
 for index in mini ( EquipmentRules . MAX_SOCKETS , int ( item . get ( "socket_count" , 0 ) ) ) :
  if int ( gems [ index ] ) < 0 :
   slot = index
   break
 return { "ok" : true , "coins" : int ( content . row ( 1 , jewel_id ) . values [ 23 ] ) , "slot" : slot , "gems" : gems . duplicate ( ) }
func mount ( uid : int , jewel_id : int , expected_gems : Array = [ ] , checkpoint : Callable = Callable ( ) ) -> Dictionary :
 var quote = mount_quote ( uid , jewel_id )
 if not quote . ok : return quote
 if not _same_gems ( quote . gems , expected_gems ) : return { "ok" : false , "message" : "装备状态已改变" }
 var strings : Dictionary = content . read_json ( "ui/strings.json" )
 if int ( saves . state . coins ) < int ( quote . coins ) : return { "ok" : false , "code" : 13 , "message" : strings . GT_MONEY_NOT_ENOUGH }
 if int ( quote . slot ) < 0 : return { "ok" : false , "code" : 20 , "message" : strings . GT_EQUIP_HOLE_MOUNT }
 var next = saves . state . duplicate ( true )
 for item in next . equipment :
  if int ( item . uid ) == uid :
   item . gems [ int ( quote . slot ) ] = jewel_id
   break
 next . coins = int ( next . coins ) - int ( quote . coins )
 _consume ( next , "1:%d" % jewel_id , 1 )
 if checkpoint . is_valid ( ) : checkpoint . call ( next )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "code" : 0 , "message" : "" , "slot" : int ( quote . slot ) , "jewel" : jewel_id , "coins" : int ( quote . coins ) }
func unmount_all ( uid : int , expected_gems : Array = [ ] , checkpoint : Callable = Callable ( ) , slot : int = -1 ) -> Dictionary :
 if BossRushRules . active ( saves . state ) : return { "ok" : false , "message" : BossRushRules . LOCK_MESSAGE }
 var item = instance ( uid )
 if item . is_empty ( ) : return { "ok" : false , "message" : "装备不存在" }
 var gems : Array = item . get ( "gems" , [ -1 , -1 , -1 , -1 ] )
 if not _same_gems ( gems , expected_gems ) : return { "ok" : false , "message" : "装备状态已改变" }
 var mounted : Array [ int ] = [ ]
 if slot >= gems . size ( ) or slot < -1 : return { "ok" : false , "message" : "孔位不存在" }
 for index in gems . size ( ) :
  if slot >= 0 and index != slot : continue
  var id = int ( gems [ index ] )
  if int ( id ) < 0 : continue
  mounted . append ( int ( id ) )
 if mounted . is_empty ( ) : return { "ok" : true , "code" : 0 , "message" : "" , "quantity" : 0 , "coins" : 0 }
 var strings : Dictionary = content . read_json ( "ui/strings.json" )
 var returned : Dictionary = saves . state . inventory . duplicate ( )
 for id in mounted :
  var key = "1:%d" % id
  returned [ key ] = int ( returned . get ( key , 0 ) ) + 1
 if InventoryService . cell_count ( returned ) > InventoryService . capacity ( content , saves . state , 1 ) :
  return { "ok" : false , "code" : 8 , "message" : strings . GT_GOODROOM_NOT_ENOUGH }
 var next = saves . state . duplicate ( true )
 for id in mounted :
  var key = "1:%d" % id
  next . inventory [ key ] = int ( next . inventory . get ( key , 0 ) ) + 1
 for target in next . equipment :
  if int ( target . uid ) == uid :
   for index in target . gems . size ( ) :
    if slot < 0 or index == slot : target . gems [ index ] = -1
   break
 if checkpoint . is_valid ( ) : checkpoint . call ( next )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 return { "ok" : true , "code" : 0 , "message" : "" , "quantity" : mounted . size ( ) , "coins" : 0 }
func growth_quote ( uid : int , operation : String ) -> Dictionary :
 if BossRushRules . active ( saves . state ) : return { "ok" : false , "message" : BossRushRules . LOCK_MESSAGE }
 var item = instance ( uid )
 if item . is_empty ( ) or operation not in [ "drill" , "assign" ] : return { "ok" : false , "message" : "请选择装备" }
 var count = int ( item . get ( "socket_count" , 0 ) ) if operation == "drill" else item . get ( "rare_attributes" , [ ] ) . size ( )
 if count >= 6 : return { "ok" : false , "message" : "已达到六孔上限" if operation == "drill" else "已达到六词条上限" }
 var cost = 20 if operation == "drill" else 50
 return { "ok" : int ( saves . state . ingots ) >= cost , "message" : "" if int ( saves . state . ingots ) >= cost else "元宝不足" ,
  "operation" : operation , "uid" : uid , "revision" : saves . revision , "count" : count , "cost" : cost ,
  "chance" : EquipmentRules . DRILL_CHANCES [ count ] if operation == "drill" else EquipmentRules . ASSIGN_CHANCES [ count ] }
func grow ( preview : Dictionary , random_seed : int = -1 , checkpoint : Callable = Callable ( ) ) -> Dictionary :
 if not preview . get ( "ok" , false ) : return preview
 if int ( preview . get ( "revision" , -1 ) ) != saves . revision : return { "ok" : false , "message" : "装备状态已改变，请重新操作" }
 var quote = growth_quote ( int ( preview . uid ) , str ( preview . operation ) )
 if not quote . ok : return quote
 var random = RandomNumberGenerator . new ( )
 if random_seed < 0 : random . randomize ( )
 else : random . seed = random_seed
 var success = random . randi_range ( 0 , 99 ) < int ( quote . chance )
 var next = saves . state . duplicate ( true )
 for item in next . equipment :
  if int ( item . uid ) != int ( quote . uid ) : continue
  if success :
   if quote . operation == "drill" :
    item . socket_count = int ( quote . count ) + 1
    while item . gems . size ( ) < int ( item . socket_count ) : item . gems . append ( -1 )
   else :
    var affix = EquipmentRules . pick_assigned_affix ( content , item , int ( quote . count ) , random )
    if affix < 0 : return { "ok" : false , "message" : "没有可赋予的词条" }
    item . rare_attributes . append ( affix )
  break
 next . ingots = int ( next . ingots ) - int ( quote . cost )
 if checkpoint . is_valid ( ) : checkpoint . call ( next )
 if not saves . commit ( next ) : return { "ok" : false , "message" : saves . last_error }
 var action = "打孔" if quote . operation == "drill" else "词条赋予"
 return { "ok" : true , "success" : success , "cost" : quote . cost , "operation" : quote . operation ,
  "message" : action + "成功" if success else action + "未成功，已消耗 %d 元宝；原属性保留" % int ( quote . cost ) }
static func _same_gems ( current : Array , expected : Array ) -> bool :
 if expected . is_empty ( ) : return true
 if current . size ( ) != expected . size ( ) : return false
 for index in current . size ( ) :
  if int ( current [ index ] ) != int ( expected [ index ] ) : return false
 return true
