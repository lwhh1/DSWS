class_name EquipmentExpansionRules
extends RefCounted
## 运行时装备扩展：补齐 20 级高阶件、新增 60 级第 4 套套装、生成粉色/红色副本并给绿/粉/红套装追加控制类特殊技能。
## 所有新增行一律追加到表尾，保证旧存档里的粉色/红色道具行号不变。
const ORIGINAL_GREEN_SETS = 44
const ORIGINAL_PINK_SETS = 44
const ORIGINAL_RED_SETS = 44
const EXTRA_HIGH_ITEMS = [ 1139 , 1140 , 1141 , 1142 , 1519 , 1520 , 1521 , 1522 ]
const EIGHT_PIECE_SETS = [ 20 , 21 , 32 , 43 ]
const CONTROL_TIER_BASE = { 1 : 332 , 3 : 350 , 5 : 368 }
const CONTROL_TYPES = 9
const NEW_SET_SPECS = [
 { "role" : 0 , "source_set" : 8 , "old_prefix" : "紫环苍玄" , "set_name" : "太初镇岳套装" , "prefix" : "太初镇岳" } ,
 { "role" : 1 , "source_set" : 17 , "old_prefix" : "大圣灭魔" , "set_name" : "混元伏魔套装" , "prefix" : "混元伏魔" } ,
 { "role" : 2 , "source_set" : 30 , "old_prefix" : "飞天裂日" , "set_name" : "九尾焚天套装" , "prefix" : "九尾焚天" } ,
 { "role" : 3 , "source_set" : 41 , "old_prefix" : "阴阳轮回" , "set_name" : "白骨罗刹套装" , "prefix" : "白骨罗刹" }
]
static func boost ( value : int ) -> int :
 return ( value * 115 + 50 ) / 100 if value > 0 else value
static func replace_number ( text : String , old_value : int , new_value : int ) -> String :
 if old_value == new_value or old_value == 0 or new_value == 0 : return text
 var regex = RegEx . new ( )
 if regex . compile ( "(?<![0-9])%d(?![0-9])" % old_value ) != OK : return text
 return regex . sub ( text , str ( new_value ) , true )
static func strip_prefix ( text : String , prefix : String ) -> String :
 if prefix == "" or not text . begins_with ( prefix ) : return text
 return text . substr ( prefix . length ( ) )
static func extend_tables ( tables : Array ) -> void :
 ## 入口幂等：最终态表13应有144套（44绿+44粉+44红+新增4绿+4粉+4红）
 if tables [ 13 ] . rows . size ( ) > ORIGINAL_GREEN_SETS * 3 : return
 _enable_extra_high_items ( tables )
 _append_fourth_sixty_sets ( tables )
 _inject_suit_controls ( tables )
 _sync_eight_piece_members ( tables )
static func _enable_extra_high_items ( tables : Array ) -> void :
 ## 20级妖狐/骨魅的高阶4件原本是橙色(q3)，按“套装从绿色开始”改为绿色(q5)，并补粉色、红色副本。
 var pink_set_by_green = { 32 : 32 + 44 , 43 : 43 + 44 }
 var red_set_by_green = { 32 : 32 + 88 , 43 : 43 + 88 }
 for source_id in EXTRA_HIGH_ITEMS :
  var source : Dictionary = tables [ 2 ] . rows [ int ( source_id ) ]
  if int ( source . values [ 2 ] ) > 5 : continue
  source . values [ 2 ] = 5
  var green_set_id = int ( source . values [ 30 ] [ 1 ] )
  if not pink_set_by_green . has ( green_set_id ) : continue
  var pink_id = _clone_item ( tables , int ( source_id ) , 6 , "粉·" , "" , int ( pink_set_by_green [ green_set_id ] ) )
  var pink_row : Dictionary = tables [ 2 ] . rows [ pink_id ]
  pink_row . green_source = int ( source_id )
  var red_id = _clone_item ( tables , pink_id , 7 , "红·" , "粉·" , int ( red_set_by_green [ green_set_id ] ) )
  var red_row : Dictionary = tables [ 2 ] . rows [ red_id ]
  red_row . green_source = int ( source_id )
  red_row . pink_source = pink_id
static func _clone_item ( tables : Array , source_id : int , quality : int , prefix : String , source_prefix : String ,
  set_id : int , apply_boost : bool = true ) -> int :
 var source : Dictionary = tables [ 2 ] . rows [ source_id ]
 var copy : Dictionary = source . duplicate ( true )
 copy . id = tables [ 2 ] . rows . size ( )
 copy . values [ 0 ] = prefix + strip_prefix ( str ( source . values [ 0 ] ) , source_prefix )
 copy . values [ 2 ] = quality
 if apply_boost :
  for column in range ( 12 , 30 ) : copy . values [ column ] = boost ( int ( source . values [ column ] ) )
 copy . values [ 30 ] = [ 13 , set_id ] if set_id >= 0 else [ - 1 , - 1 ]
 tables [ 2 ] . rows . append ( copy )
 return int ( copy . id )
static func _append_fourth_sixty_sets ( tables : Array ) -> void :
 var green_ids : Array = [ ]
 for spec in NEW_SET_SPECS :
  var source_set_id = int ( spec . source_set )
  var source_set : Dictionary = tables [ 13 ] . rows [ source_set_id ]
  var new_set_id = tables [ 13 ] . rows . size ( )
  var new_set : Dictionary = source_set . duplicate ( true )
  new_set . id = new_set_id
  new_set . values [ 0 ] = str ( spec . set_name )
  var member_ids : Array = [ ]
  for member in source_set . values . slice ( 4 ) :
   var source_item_id = int ( member [ 1 ] )
   var new_item_id = _clone_item ( tables , source_item_id , 5 , str ( spec . prefix ) , str ( spec . old_prefix ) , new_set_id , false )
   member_ids . append ( new_item_id )
  for slot in range ( 1 , 4 ) :
   var link : Array = source_set . values [ slot ]
   if int ( link [ 0 ] ) != 21 or int ( link [ 1 ] ) < 0 : continue
   var group : Dictionary = tables [ 21 ] . rows [ int ( link [ 1 ] ) ] . duplicate ( true )
   group . id = tables [ 21 ] . rows . size ( )
   tables [ 21 ] . rows . append ( group )
   new_set . values [ slot ] = [ 21 , int ( group . id ) ]
  var rebuilt : Array = [ new_set . values [ 0 ] , new_set . values [ 1 ] , new_set . values [ 2 ] , new_set . values [ 3 ] ]
  for item_id in member_ids : rebuilt . append ( [ 2 , int ( item_id ) ] )
  new_set . values = rebuilt
  tables [ 13 ] . rows . append ( new_set )
  green_ids . append ( new_set_id )
 var pink_result = extend_set_family ( tables , green_ids , 6 , "粉·" , "" )
 var pink_ids : Array = [ ]
 for green_id in green_ids : pink_ids . append ( int ( pink_result . sets [ int ( green_id ) ] ) )
 extend_set_family ( tables , pink_ids , 7 , "红·" , "粉·" )
static func extend_set_family ( tables : Array , source_set_ids : Array , target_quality : int , prefix : String ,
  source_prefix : String ) -> Dictionary :
 ## 把整族套装（套装行+2/3/4件组+涉及的表5效果行+所有绑定该套装的装备件）整体复制到新品质。
 var item_map : Dictionary = { }
 var set_map : Dictionary = { }
 var effect_map : Dictionary = { }
 for source_set_id in source_set_ids :
  var original : Dictionary = tables [ 13 ] . rows [ int ( source_set_id ) ]
  var new_set_id = tables [ 13 ] . rows . size ( )
  var new_set : Dictionary = original . duplicate ( true )
  new_set . id = new_set_id
  new_set . values [ 0 ] = prefix + strip_prefix ( str ( original . values [ 0 ] ) , source_prefix )
  for slot in range ( 1 , 4 ) :
   var group_link : Array = original . values [ slot ]
   if int ( group_link [ 0 ] ) != 21 or int ( group_link [ 1 ] ) < 0 : continue
   var source_group : Dictionary = tables [ 21 ] . rows [ int ( group_link [ 1 ] ) ]
   var group : Dictionary = source_group . duplicate ( true )
   group . id = tables [ 21 ] . rows . size ( )
   for link in group . links :
    if int ( link [ 0 ] ) != 5 : continue
    var source_effect_id = int ( link [ 1 ] )
    if not effect_map . has ( source_effect_id ) :
     var effect : Dictionary = tables [ 5 ] . rows [ source_effect_id ] . duplicate ( true )
     effect . id = tables [ 5 ] . rows . size ( )
     effect . values [ 0 ] = prefix + strip_prefix ( str ( effect . values [ 0 ] ) , source_prefix )
     var old_value = int ( effect . values [ 5 ] )
     var old_share = int ( effect . values [ 14 ] )
     effect . values [ 5 ] = boost ( old_value )
     effect . values [ 14 ] = boost ( old_share )
     effect . values [ 1 ] = replace_number ( str ( effect . values [ 1 ] ) , old_value , int ( effect . values [ 5 ] ) )
     effect_map [ source_effect_id ] = int ( effect . id )
     tables [ 5 ] . rows . append ( effect )
    link [ 1 ] = int ( effect_map [ source_effect_id ] )
   tables [ 21 ] . rows . append ( group )
   new_set . values [ slot ] = [ 21 , int ( group . id ) ]
  var ordered_sources : Array = [ ]
  var seen : Dictionary = { }
  for member in original . values . slice ( 4 ) :
   var member_id = int ( member [ 1 ] )
   if not seen . has ( member_id ) :
    ordered_sources . append ( member_id )
    seen [ member_id ] = true
  for row in tables [ 2 ] . rows . duplicate ( ) :
   var values : Array = row . values
   if int ( values [ 30 ] [ 0 ] ) != 13 or int ( values [ 30 ] [ 1 ] ) != int ( source_set_id ) : continue
   var row_id = int ( row . id )
   if not seen . has ( row_id ) :
    ordered_sources . append ( row_id )
    seen [ row_id ] = true
  var new_members : Array = [ ]
  for source_item_id in ordered_sources :
   var new_item_id = _clone_item ( tables , int ( source_item_id ) , target_quality , prefix , source_prefix , new_set_id , true )
   var new_row : Dictionary = tables [ 2 ] . rows [ new_item_id ]
   var source_row : Dictionary = tables [ 2 ] . rows [ int ( source_item_id ) ]
   if target_quality == 6 :
    new_row . green_source = int ( source_row . get ( "green_source" , source_item_id ) )
   elif target_quality == 7 :
    if source_row . has ( "green_source" ) : new_row . green_source = int ( source_row . green_source )
    new_row . pink_source = int ( source_item_id )
   item_map [ int ( source_item_id ) ] = new_item_id
   new_members . append ( new_item_id )
  var rebuilt : Array = [ new_set . values [ 0 ] , new_set . values [ 1 ] , new_set . values [ 2 ] , new_set . values [ 3 ] ]
  for item_id in new_members : rebuilt . append ( [ 2 , int ( item_id ) ] )
  new_set . values = rebuilt
  tables [ 13 ] . rows . append ( new_set )
  set_map [ int ( source_set_id ) ] = new_set_id
 return { "items" : item_map , "sets" : set_map }
static func _inject_suit_controls ( tables : Array ) -> void :
 ## 绿色2件套=1级控制、粉色=3级控制、红色=5级控制；9种控制按套装号轮转（0毒 1眩晕 2冻结 3灼烧 4虚弱 5胆怯 6减速 7混乱 8定身）。
 var spec_by_green : Dictionary = { }
 for index in NEW_SET_SPECS . size ( ) :
  spec_by_green [ ORIGINAL_GREEN_SETS * 3 + index ] = index
 var green_ids : Array = [ ]
 for set_id in range ( ORIGINAL_GREEN_SETS ) : green_ids . append ( set_id )
 for index in NEW_SET_SPECS . size ( ) : green_ids . append ( ORIGINAL_GREEN_SETS * 3 + index )
 var pink_new_ids : Array = [ ]
 var red_new_ids : Array = [ ]
 for index in NEW_SET_SPECS . size ( ) :
  pink_new_ids . append ( tables [ 13 ] . rows . size ( ) - 8 + index )
  red_new_ids . append ( tables [ 13 ] . rows . size ( ) - 4 + index )
 for green_id in green_ids :
  var control = int ( green_id ) % CONTROL_TYPES
  var pink_id = int ( green_id ) + 44 if int ( green_id ) < 44 else int ( pink_new_ids [ spec_by_green [ int ( green_id ) ] ] )
  var red_id = int ( green_id ) + 88 if int ( green_id ) < 44 else int ( red_new_ids [ spec_by_green [ int ( green_id ) ] ] )
  _add_control_to_two_piece ( tables , int ( green_id ) , int ( CONTROL_TIER_BASE [ 1 ] ) + control )
  _add_control_to_two_piece ( tables , pink_id , int ( CONTROL_TIER_BASE [ 3 ] ) + control )
  _add_control_to_two_piece ( tables , red_id , int ( CONTROL_TIER_BASE [ 5 ] ) + control )
static func _add_control_to_two_piece ( tables : Array , set_id : int , effect_id : int ) -> void :
 var set_row : Dictionary = tables [ 13 ] . rows [ set_id ]
 var link : Array = set_row . values [ 1 ]
 if int ( link [ 0 ] ) != 21 or int ( link [ 1 ] ) < 0 : return
 var group : Dictionary = tables [ 21 ] . rows [ int ( link [ 1 ] ) ]
 for existing in group . links :
  if int ( existing [ 0 ] ) == 5 and int ( existing [ 1 ] ) == effect_id : return
 group . links . append ( [ 5 , effect_id , 0 , 0 ] )
static func _sync_eight_piece_members ( tables : Array ) -> void :
 var gray_sets : Dictionary = { }
 for base_id in EIGHT_PIECE_SETS :
  gray_sets [ int ( base_id ) ] = true
  gray_sets [ int ( base_id ) + 44 ] = true
  gray_sets [ int ( base_id ) + 88 ] = true
 for row in tables [ 2 ] . rows :
  var values : Array = row . values
  if int ( values [ 30 ] [ 0 ] ) != 13 : continue
  var set_id = int ( values [ 30 ] [ 1 ] )
  if not gray_sets . has ( set_id ) : continue
  var set_row : Dictionary = tables [ 13 ] . rows [ set_id ]
  var found = false
  for member in set_row . values . slice ( 4 ) :
   if int ( member [ 1 ] ) == int ( row . id ) :
    found = true
    break
  if not found : set_row . values . append ( [ 2 , int ( row . id ) ] )