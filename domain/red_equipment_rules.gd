class_name RedEquipmentRules
extends RefCounted
## 红色品质(q7)运行时扩展：套装件从粉色再按 1.15 倍递增；金色非套装装备(含全部金色武器)同步扩展红色。
## 粉色扩展结束后表2固定为 1523 + 184 = 1707 行；红色只在这个基线上追加一次，避免二次放大。
const QUALITY = 7
const COLOR = Color ( "ff4848" )
const FIRST_ITEM = 1707
const FIRST_SUIT = 88
const LAST_STATIC_ITEM = 1523
static func boost ( value : int ) -> int :
 return ( value * 115 + 50 ) / 100 if value > 0 else value
static func extend_tables ( tables : Array ) -> void :
 if tables [ 2 ] . rows . size ( ) != FIRST_ITEM : return
 var pink_set_ids : Array = [ ]
 for set_id in range ( PinkEquipmentRules . FIRST_SUIT , PinkEquipmentRules . FIRST_SUIT + 44 ) : pink_set_ids . append ( set_id )
 var result = EquipmentExpansionRules . extend_set_family ( tables , pink_set_ids , QUALITY , "红·" , "粉·" )
 var items_by_set : Dictionary = result . items
 for pink_item_id in items_by_set . keys ( ) :
  var red_id = int ( items_by_set [ pink_item_id ] )
  tables [ 2 ] . rows [ red_id ] . pink_source = int ( pink_item_id )
 for row in tables [ 2 ] . rows . duplicate ( ) :
  if int ( row . id ) >= LAST_STATIC_ITEM : continue
  var values : Array = row . values
  if int ( values [ 2 ] ) != 4 : continue
  if int ( values [ 30 ] [ 0 ] ) == 13 and int ( values [ 30 ] [ 1 ] ) >= 0 : continue
  var new_id = EquipmentExpansionRules . _clone_item ( tables , int ( row . id ) , QUALITY , "红·" , "" , - 1 , true )
  tables [ 2 ] . rows [ new_id ] . gold_source = int ( row . id )
static func red_id_by_gold ( library : LegacyLibrary , gold_id : int ) -> int :
 for id in range ( FIRST_ITEM , library . tables [ 2 ] . rows . size ( ) ) :
  if int ( library . row ( 2 , id ) . get ( "gold_source" , - 1 ) ) == gold_id : return id
 return - 1
static func red_id_by_pink ( library : LegacyLibrary , pink_id : int ) -> int :
 for id in range ( FIRST_ITEM , library . tables [ 2 ] . rows . size ( ) ) :
  if int ( library . row ( 2 , id ) . get ( "pink_source" , - 1 ) ) == pink_id : return id
 return - 1
static func red_set_id_by_pink ( library : LegacyLibrary , pink_set_id : int ) -> int :
 ## 原有44套：红套号 = 粉套号 + 44(88..131)；新增4套60级：粉136..139 → 红140..143。
 if pink_set_id >= PinkEquipmentRules . FIRST_SUIT and pink_set_id < PinkEquipmentRules . FIRST_SUIT + 44 :
  return pink_set_id + 44
 if pink_set_id >= 136 and pink_set_id <= 139 :
  return pink_set_id + 4
 return - 1