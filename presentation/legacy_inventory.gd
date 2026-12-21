class_name LegacyInventory
extends LegacyForm
const PINK_GLOW = preload ( "res://presentation/pink_equipment_glow.tres" )
const RED_GLOW = preload ( "res://presentation/red_equipment_glow.tres" )
signal closed
signal item_selected ( entry : Dictionary )
signal profile_changed
signal sound_requested ( handle : int )
var profile : Dictionary
var container_profile : Dictionary
var warehouse_view_revision : int = -1
var equipment : EquipmentService
var service : InventoryService
var location : String = "bag"
var category : int = 0
var page : int = 0
var preview = LegacyActor . new ( )
var grid = Control . new ( )
var slots = Control . new ( )
var cells : Array [ LegacyUIButton ] = [ ]
var entries : Array [ Dictionary ] = [ ]
var tab_buttons : Array [ Button ] = [ ]
var location_buttons : Array [ Button ] = [ ]
var actions : Dictionary = { }
var selected : Dictionary = { }
var selected_revision : int = -1
var equip_checkpoint : Callable
var batch_checkpoint : Callable
var resolve_lesson : bool = false
var title_label : Label
var balance_label : Label
var capacity_label : Label
var stats_label : Label
var status_label : Label
var page_label : Label
var detail : LegacyItemDetail
var batch : InventoryBatchDialog
var unlock_prompt : LegacyConfirmation
var pending_resolve : LegacyEquipmentResolve
var pending_compose : LegacyGemCompose
var pending_batch_compose : LegacyGemBatch
var _layout_pending : bool = false
var _page_update_ms : float = 0.0
const NAMES = { "bag" : "背包" , "storage" : "仓库" , "pouch" : "百纳袋" }
const TABS = [ "装备" , "材料" , "道具" , "宝石" ]
const SLOT_WIDGETS = { 0 : 3 , 1 : 14 , 2 : 12 , 3 : 4 , 4 : 13 }
class PageCell extends LegacyUIButton :
 var entry : Dictionary = { }
 var needs_unlock : bool = false
 var item_art : LegacyActor
 var quality_glow : LegacyActor
 var icon_reference = Vector2i ( -1 , -1 )
 var count_label : Label
 var worn_label : Label
 var locked_label : Label
func open ( content : LegacyLibrary , state : Dictionary , equipment_service : EquipmentService , source : String = "bag" ) -> void :
 configure ( content , 10 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 equipment = equipment_service
 service = InventoryService . new ( content , equipment . saves )
 location = source if source in InventoryService . LOCATIONS else "bag"
 var migration = service . ensure_layout ( )
 profile = equipment . saves . state if migration . ok else state
 var shade = ColorRect . new ( )
 shade . color = Color ( "07111e" )
 shade . size = size
 shade . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( shade )
 GameDisplay . keep_covered ( shade )
 ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 95 , 24 , 1090 , 680 ) )
 title_label = ProfilePageSkin . heading ( self , "" , Rect2 ( 440 , 49 , 400 , 59 ) , 36 )
 _action ( "close" , "返回" , Rect2 ( 1046 , 70 , 98 , 42 ) , request_close )
 for index in 3 :
  var source_name : String = InventoryService . LOCATIONS [ index ]
  location_buttons . append ( ProfilePageSkin . button ( self , NAMES [ source_name ] , Rect2 ( 135 + index * 145 , 132 , 135 , 44 ) , func ( ) : select_location ( source_name ) ) )
 balance_label = ProfilePageSkin . label ( self , "" , Rect2 ( 600 , 132 , 540 , 44 ) , 21 , ProfilePageSkin . GOLD )
 balance_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 var left = Panel . new ( )
 left . position = Vector2 ( 135 , 187 )
 left . size = Vector2 ( 300 , 400 )
 left . add_theme_stylebox_override ( "panel" , ProfilePageSkin . record ( false ) )
 left . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( left )
 ProfilePageSkin . label ( self , SaveTransfer . HERO_NAMES [ int ( profile . hero ) ] , Rect2 ( 155 , 194 , 260 , 42 ) , 27 , ProfilePageSkin . GOLD ) . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 preview . configure ( library , int ( library . row ( 3 , int ( profile . hero ) ) . values [ 19 ] [ 0 ] ) )
 preview . play ( 10 )
 preview . position = Vector2 ( 285 , 377 )
 preview . scale = Vector2 ( 0.8 , 0.8 )
 add_child ( preview )
 slots . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( slots )
 stats_label = ProfilePageSkin . label ( self , "" , Rect2 ( 155 , 464 , 260 , 108 ) , 19 )
 stats_label . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 for index in 4 :
  tab_buttons . append ( ProfilePageSkin . button ( self , TABS [ index ] , Rect2 ( 469 + index * 169 , 185 , 158 , 40 ) , func ( ) : select_category ( index ) ) )
 grid . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( grid )
 capacity_label = ProfilePageSkin . label ( self , "" , Rect2 ( 470 , 559 , 667 , 27 ) , 17 , ProfilePageSkin . MUTED )
 capacity_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 _action ( "previous" , "上一页" , Rect2 ( 515 , 592 , 136 , 40 ) , func ( ) : change_page ( -1 ) )
 page_label = ProfilePageSkin . label ( self , "" , Rect2 ( 661 , 592 , 280 , 40 ) , 22 , ProfilePageSkin . GOLD )
 page_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 _action ( "next" , "下一页" , Rect2 ( 951 , 592 , 136 , 40 ) , func ( ) : change_page ( 1 ) )
 _action ( "sort" , "整理" , Rect2 ( 135 , 641 , 116 , 42 ) , _sort )
 _action ( "expand" , "扩格" , Rect2 ( 261 , 641 , 184 , 42 ) , _expand )
 _action ( "transfer" , "存入仓库" , Rect2 ( 455 , 641 , 214 , 42 ) , _transfer )
 ProfilePageSkin . skin_button ( actions . transfer , "存入仓库" , true )
 _action ( "resolve_all" , "按品质分解" , Rect2 ( 679 , 641 , 224 , 42 ) , func ( ) : open_batch ( "resolve" ) )
 _action ( "compose_all" , "一键合成" , Rect2 ( 679 , 641 , 224 , 42 ) , _compose_all )
 ProfilePageSkin . skin_button ( actions . compose_all , "一键合成" , true )
 _action ( "sell_all" , "按品质出售" , Rect2 ( 913 , 641 , 224 , 42 ) , func ( ) : open_batch ( "sell" ) )
 status_label = ProfilePageSkin . label ( self , "轻点物品查看详情，选中后可存取。" , Rect2 ( 440 , 111 , 600 , 22 ) , 16 , ProfilePageSkin . MUTED )
 status_label . add_theme_color_override ( "font_outline_color" , Color ( "07111e" ) )
 status_label . add_theme_constant_override ( "outline_size" , 2 )
 refresh ( profile )
 if not migration . ok : status_label . text = migration . message
 construction_section ( "paged_inventory" )
func _ready ( ) -> void :
 super . _ready ( )
 _emit_layout ( )
func _action ( key : String , text : String , rect : Rect2 , callback : Callable ) -> void :
 actions [ key ] = ProfilePageSkin . button ( self , text , rect , callback )
func refresh ( state : Dictionary ) -> void :
 profile = state
 title_label . text = "公用仓库" if location == "storage" and service . warehouse != null else NAMES [ location ]
 balance_label . text = "铜钱 %d    元宝 %d" % [ int ( profile . coins ) , int ( profile . ingots ) ]
 var stats = CombatRules . hero_stats ( library , profile )
 stats_label . text = "等级 %d   生命 %d\n攻击 %d   防御 %d\n命中 %d   闪避 %d" % [ int ( profile . level ) , int ( stats . max_hp ) , int ( stats . attack ) , int ( stats . defense ) , int ( stats . hit ) , int ( stats . dodge ) ]
 preview . apply_equipment ( profile )
 _clear ( slots )
 var points = [ Vector2 ( 153 , 244 ) , Vector2 ( 353 , 244 ) , Vector2 ( 153 , 328 ) , Vector2 ( 353 , 328 ) , Vector2 ( 253 , 394 ) ]
 for slot in 5 :
  var item = equipment . instance ( int ( profile . equipped . get ( str ( slot ) , -1 ) ) )
  var entry = { } if item . is_empty ( ) else { "table" : 2 , "item" : int ( item . id ) , "uid" : int ( item . uid ) , "quantity" : 1 , "container" : "bag" }
  _cell ( entry , points [ slot ] , slots )
 for index in 3 :
  location_buttons [ index ] . modulate = Color . WHITE if InventoryService . LOCATIONS [ index ] == location else Color ( "8c9cae" )
 container_profile = service . container_state ( profile , location )
 if location == "storage" and service . warehouse != null :
  warehouse_view_revision = service . warehouse . revision
  if not service . warehouse . last_error . is_empty ( ) : status_label . text = service . warehouse . last_error
 select_category ( category , false )
func select_location ( value : String ) -> void :
 if value not in InventoryService . LOCATIONS : return
 _close_detail ( )
 location = value
 selected = { }
 page = 0
 refresh ( equipment . saves . state )
func select_category ( value : int , reset_page : bool = true ) -> void :
 category = clampi ( value , 0 , 3 )
 if reset_page :
  _close_detail ( )
  page = 0
  selected = { }
 entries = InventoryService . entries_for ( library , container_profile , location , category )
 for index in 4 : tab_buttons [ index ] . modulate = Color . WHITE if index == category else Color ( "8c9cae" )
 _draw_page ( )
func change_page ( delta : int ) -> void :
 _close_detail ( )
 page = clampi ( page + delta , 0 , InventoryService . MAX_PAGES - 1 )
 selected = { }
 _draw_page ( )
func _draw_page ( ) -> void :
 var started = Time . get_ticks_usec ( )
 if cells . is_empty ( ) :
  for index in InventoryService . PAGE_SIZE :
   cells . append ( _cell ( { } , Vector2 ( 490 + ( index % 7 ) * 92 , 230 + ( index / 7 ) * 65 ) , grid ) )
 var used = container_profile . get ( InventoryService . equipment_key ( location ) , [ ] ) . size ( ) + InventoryService . cell_count ( container_profile . get ( InventoryService . inventory_key ( location ) , { } ) )
 var maximum = InventoryService . capacity ( library , container_profile , _capacity_category ( ) )
 if location == "bag" : used = profile . equipment . size ( ) if category == 0 else InventoryService . cell_count ( profile . inventory )
 for index in InventoryService . PAGE_SIZE :
  var absolute = page * InventoryService . PAGE_SIZE + index
  var entry = entries [ absolute ] if absolute < entries . size ( ) else { }
  var locked = entry . is_empty ( ) and location != "pouch" and absolute >= entries . size ( ) + maxi ( 0 , maximum - used )
  _update_cell ( cells [ index ] as PageCell , entry , locked )
 page_label . text = "%d / %d 页" % [ page + 1 , InventoryService . MAX_PAGES ]
 actions . previous . disabled = page == 0
 actions . next . disabled = page == InventoryService . MAX_PAGES - 1
 actions . resolve_all . disabled = category != 0 or entries . is_empty ( )
 actions . compose_all . visible = category == 3 and location == "bag"
 actions . resolve_all . visible = not actions . compose_all . visible
 actions . sell_all . disabled = category == 3 or entries . is_empty ( )
 var total = InventoryService . category_count ( library , container_profile , location , category )
 capacity_label . text = "本类 %d 格 · 已用 %d / %d 格 · %s" % [ total , used , maximum , "装备每格1件" if category == 0 else "同类物品每格9999" ]
 if location == "pouch" : capacity_label . text = "本类 %d 格 · 待补位 %d 格 · 腾出位置后自动补位" % [ total , maxi ( 0 , total - InventoryService . MAX_CELLS ) ]
 elif location == "storage" and container_profile . has ( "waiting_equipment" ) :
  var waiting = SharedWarehouse . waiting_cells ( container_profile )
  if waiting > 0 : capacity_label . text = "已用 %d / %d 格 · 待补位 %d 格 · 腾出位置后自动补位" % [ used , maximum , waiting ]
 actions . expand . visible = location != "pouch"
 actions . expand . disabled = maximum >= InventoryService . MAX_CELLS
 actions . expand . text = "已扩至10页" if maximum >= InventoryService . MAX_CELLS else "解锁格子"
 actions . transfer . text = "存入仓库" if selected . get ( "container" , location ) == "bag" else "取回背包"
 actions . transfer . disabled = selected . is_empty ( ) or _worn ( selected )
 _page_update_ms = snappedf ( ( Time . get_ticks_usec ( ) - started ) / 1000.0 , 0.001 )
 _emit_layout ( )
func _cell ( entry : Dictionary , point : Vector2 , parent : Node ) -> LegacyUIButton :
 var cell = PageCell . new ( )
 cell . configure ( library , widgets [ 54 ] , false , 0 )
 cell . position = point
 cell . scale = Vector2 ( 64 , 64 ) / cell . size
 cell . feedback = false
 cell . set_process ( false )
 cell . mouse_filter = Control . MOUSE_FILTER_STOP
 parent . add_child ( cell )
 LegacyFeedback . connect_button ( cell )
 cell . pressed . connect ( func ( ) :
  if not cell . entry . is_empty ( ) or cell . needs_unlock :
   if cell . needs_unlock : _expand ( )
   else : _select ( cell . entry ) )
 _update_cell ( cell , entry , false )
 return cell
func _update_cell ( cell : PageCell , entry : Dictionary , locked : bool ) -> void :
 cell . entry = entry
 cell . needs_unlock = locked
 cell . disabled = entry . is_empty ( ) and not locked
 var quality = maxi ( 0 , item_quality ( int ( entry . table ) , int ( entry . item ) ) ) if not entry . is_empty ( ) else 0
 if cell . normal_sequence != quality :
  cell . normal_sequence = quality
  cell . _refresh_art ( 0 )
 if not entry . is_empty ( ) and int ( entry . table ) == 2 and quality in [ 4 , 5 , 6 , 7 ] :
  var widget : Dictionary = widgets [ 51 + mini ( quality , 5 ) ]
  if cell . quality_glow == null :
   cell . quality_glow = LegacyActor . new ( )
   cell . quality_glow . configure ( library , int ( widget . animation ) , true , -1 )
   cell . quality_glow . position = cell . size * 0.5
   cell . quality_glow . z_index = 1
   cell . add_child ( cell . quality_glow )
  cell . quality_glow . play ( int ( widget . action ) )
  cell . quality_glow . material = RED_GLOW if quality == 7 else ( PINK_GLOW if quality == 6 else null )
  cell . quality_glow . show ( )
 elif cell . quality_glow != null :
  cell . quality_glow . hide ( )
 cell . modulate = Color ( 0.6 , 0.7 , 0.85 , 0.45 ) if entry . is_empty ( ) else Color . WHITE
 if locked and not is_instance_valid ( cell . locked_label ) :
  cell . locked_label = ProfilePageSkin . label ( cell , "未解锁" , Rect2 ( 0 , cell . size . y * 0.35 , cell . size . x , 30 ) , 20 )
  cell . locked_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 if is_instance_valid ( cell . locked_label ) : cell . locked_label . visible = locked
 if entry . is_empty ( ) :
  if is_instance_valid ( cell . item_art ) : cell . item_art . hide ( )
  if is_instance_valid ( cell . count_label ) : cell . count_label . hide ( )
  if is_instance_valid ( cell . worn_label ) : cell . worn_label . hide ( )
  return
 var column : int = { 1 : 4 , 2 : 7 , 6 : 11 , 14 : 2 } . get ( int ( entry . table ) , -1 )
 var reference = Vector2i ( -1 , -1 )
 if column >= 0 :
  var values : Array = library . row ( int ( entry . table ) , int ( entry . item ) ) . values [ column ]
  reference = Vector2i ( int ( values [ 0 ] ) , int ( values [ 1 ] ) )
 if reference . x >= 0 :
  if not is_instance_valid ( cell . item_art ) :
   cell . item_art = LegacyActor . new ( )
   cell . item_art . position = cell . size * 0.5
   cell . item_art . z_index = 20
   cell . add_child ( cell . item_art )
  if cell . icon_reference != reference :
   cell . item_art . configure ( library , reference . x )
   cell . item_art . show_sequence ( reference . y , 0 )
   cell . icon_reference = reference
  cell . item_art . show ( )
 elif is_instance_valid ( cell . item_art ) : cell . item_art . hide ( )
 var quantity = int ( entry . quantity )
 if quantity > 1 and not is_instance_valid ( cell . count_label ) :
  cell . count_label = ProfilePageSkin . label ( cell , "" , Rect2 ( 0 , cell . size . y - 27 , cell . size . x - 5 , 25 ) , 23 )
  cell . count_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
  cell . count_label . add_theme_color_override ( "font_outline_color" , Color . BLACK )
  cell . count_label . add_theme_constant_override ( "outline_size" , 5 )
  cell . count_label . z_index = 30
 if is_instance_valid ( cell . count_label ) :
  cell . count_label . visible = quantity > 1
  if quantity > 1 : cell . count_label . text = str ( quantity )
 var worn = _worn ( entry )
 if worn and not is_instance_valid ( cell . worn_label ) :
  cell . worn_label = ProfilePageSkin . label ( cell , "已穿戴" , Rect2 ( 0 , cell . size . y - 24 , cell . size . x , 24 ) , 19 , ProfilePageSkin . GOLD )
  cell . worn_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  cell . worn_label . z_index = 31
 if is_instance_valid ( cell . worn_label ) : cell . worn_label . visible = worn
func _worn ( entry : Dictionary ) -> bool :
 return entry . get ( "container" ) == "bag" and int ( entry . table ) == 2 and equipment . is_equipped ( int ( entry . uid ) )
func _select ( entry : Dictionary ) -> void :
 selected = entry . duplicate ( )
 if entry . container == "storage" and service . warehouse != null :
  selected . warehouse_revision = warehouse_view_revision
  if int ( entry . table ) == 2 : selected . instance = SharedWarehouse . find_item ( container_profile , int ( entry . uid ) )
 selected_revision = equipment . saves . revision
 _draw_page ( )
 _close_detail ( )
 detail = LegacyItemDetail . new ( )
 detail . open ( library , selected , profile , equipment , entry . container != "bag" )
 add_child ( detail )
 detail . closed . connect ( _close_detail )
 detail . operation_requested . connect ( _single_operation )
 item_selected . emit ( entry )
func guide_equipment ( row : int , slot : int , detail_open : bool ) -> Dictionary :
 var at = entries . find_custom ( func ( entry ) : return int ( entry . item ) == row )
 if at < 0 :
  at = entries . find_custom ( func ( entry ) :
   var values : Array = library . row ( 2 , int ( entry . item ) ) . values
   return int ( values [ 8 ] ) == int ( profile . hero ) and int ( values [ 11 ] ) == slot and int ( values [ 5 ] ) <= int ( profile . level ) )
 if at < 0 or at >= InventoryService . MAX_CELLS : return { }
 var wanted = int ( at / InventoryService . PAGE_SIZE )
 if page != wanted : change_page ( wanted - page )
 var entry : Dictionary = entries [ at ]
 if not detail_open :
  _close_detail ( )
  return { "button" : cells [ at % InventoryService . PAGE_SIZE ] }
 if not is_instance_valid ( detail ) or int ( detail . entry . uid ) != int ( entry . uid ) : _select ( entry )
 return { "button" : detail . operations . get ( "equip" ) , "equipped" : equipment . is_equipped ( int ( entry . uid ) ) }
func _single_operation ( operation : String , entry : Dictionary ) -> void :
 if operation in [ "equip" , "unequip" ] :
  _finish ( equipment . toggle ( int ( entry . uid ) , equip_checkpoint if operation == "equip" else Callable ( ) ) )
 elif operation == "compose" :
  if is_instance_valid ( pending_compose ) : return
  if equipment . saves . revision != selected_revision :
   status_label . text = "物品已更新，请重新选择"
   return
  var plan = service . compose_preview ( entry )
  if not plan . ok :
   status_label . text = plan . message
   return
  pending_compose = LegacyGemCompose . new ( )
  pending_compose . open ( library , plan )
  add_child ( pending_compose )
  pending_compose . closed . connect ( _close_compose )
  pending_compose . confirmed . connect ( func ( ) :
   var result = service . compose_gem ( entry , int ( plan . revision ) )
   if result . ok : sound_requested . emit ( LegacyFeedback . JEWEL )
   _close_compose ( )
   _finish ( result )
   print ( "DSXY_GEM_COMPOSE_RESULT " + JSON . stringify ( result ) ) )
 elif operation == "sell" :
  var sell = func ( ) :
   if equipment . saves . revision != selected_revision :
    status_label . text = "物品已更新，请重新选择"
    return
   _finish ( equipment . dispose ( [ int ( entry . uid ) ] , "sell" ) if int ( entry . table ) == 2 else service . sell_stack ( entry ) )
  var confirmation = LegacyConfirmation . new ( )
  confirmation . open_sale ( library , entry )
  add_child ( confirmation )
  confirmation . confirmed . connect ( sell )
 elif operation == "resolve" :
  var plan = equipment . disposal_rewards ( equipment . instance ( int ( entry . uid ) ) , "resolve" )
  if not plan . ok :
   status_label . text = plan . message
   return
  pending_resolve = LegacyEquipmentResolve . new ( )
  pending_resolve . open ( library , plan . rewards )
  add_child ( pending_resolve )
  pending_resolve . closed . connect ( _close_resolve )
  pending_resolve . confirmed . connect ( func ( ) :
   if equipment . saves . revision != selected_revision : status_label . text = "物品已更新，请重新选择"
   else : _finish ( equipment . dispose ( [ int ( entry . uid ) ] , "resolve" ) )
   _close_resolve ( ) )
func _capacity_category ( ) -> int :
 return 2 if location == "storage" else ( 0 if category == 0 else 1 )
func _expand ( ) -> void :
 if is_instance_valid ( unlock_prompt ) : return
 var target = _capacity_category ( )
 var prompt = LegacyConfirmation . new ( )
 unlock_prompt = prompt
 prompt . open_inventory_unlock ( library , service , target )
 prompt . confirmed . connect ( func ( ) :
  var plan = prompt . unlock_plan
  var result = service . unlock_cells ( target , int ( plan . count ) , int ( plan . revision ) , int ( plan . warehouse_revision ) )
  _finish ( result )
  if result . ok : sound_requested . emit ( LegacyFeedback . CURRENCY ) )
 add_child ( prompt )
func _sort ( ) -> void :
 _finish ( service . sort_package ( 0 if category == 0 else 1 , location ) )
func _transfer ( ) -> void :
 if selected . is_empty ( ) : return
 _finish ( service . transfer ( selected , "storage" if selected . container == "bag" else "bag" , selected_revision ) )
func open_batch ( operation : String ) -> void :
 _close_detail ( )
 if is_instance_valid ( batch ) : return
 batch = InventoryBatchDialog . new ( )
 batch . open ( service , location , category , operation , resolve_lesson and operation == "resolve" )
 add_child ( batch )
 batch . cancelled . connect ( _close_batch )
 batch . confirmed . connect ( func ( plan ) :
  var result = service . batch_commit ( plan , batch_checkpoint )
  if result . ok :
   _close_batch ( )
   _finish ( result )
  else :
   batch . refresh ( )
   batch . note . text = result . message )
func _finish ( result : Dictionary ) -> void :
 if result . ok or result . get ( "stale_warehouse" , false ) :
  _close_detail ( )
  selected = { }
  refresh ( equipment . saves . state )
 status_label . text = str ( result . message ) if not str ( result . message ) . is_empty ( ) else "操作成功"
 if result . ok : profile_changed . emit ( )
func _close_detail ( ) -> void :
 if is_instance_valid ( detail ) :
  remove_child ( detail )
  detail . queue_free ( )
  detail = null
func _close_batch ( ) -> void :
 if is_instance_valid ( batch ) :
  remove_child ( batch )
  batch . queue_free ( )
  batch = null
func _close_resolve ( ) -> void :
 if is_instance_valid ( pending_resolve ) :
  remove_child ( pending_resolve )
  pending_resolve . queue_free ( )
  pending_resolve = null
func _compose_all ( ) -> void :
 if location != "bag" or is_instance_valid ( pending_batch_compose ) : return
 _close_detail ( )
 var plan = service . compose_all_preview ( )
 if not plan . ok :
  status_label . text = plan . message
  return
 pending_batch_compose = LegacyGemBatch . new ( )
 pending_batch_compose . open ( library , plan )
 add_child ( pending_batch_compose )
 pending_batch_compose . closed . connect ( _close_batch_compose )
 pending_batch_compose . confirmed . connect ( func ( ) :
  var result = service . compose_all_gems ( int ( plan . revision ) , batch_checkpoint )
  if result . ok : sound_requested . emit ( 5010 )
  _close_batch_compose ( )
  _finish ( result ) )
func _close_batch_compose ( ) -> void :
 if is_instance_valid ( pending_batch_compose ) :
  remove_child ( pending_batch_compose )
  pending_batch_compose . queue_free ( )
 pending_batch_compose = null
func _close_compose ( ) -> void :
 if is_instance_valid ( pending_compose ) :
  remove_child ( pending_compose )
  pending_compose . queue_free ( )
  pending_compose = null
func request_close ( ) -> void :
 for child in get_children ( ) :
  if child is LegacyConfirmation :
   child . cancel_button . pressed . emit ( )
   return
 if is_instance_valid ( batch ) : _close_batch ( )
 elif is_instance_valid ( pending_compose ) : _close_compose ( )
 elif is_instance_valid ( pending_batch_compose ) : _close_batch_compose ( )
 elif is_instance_valid ( pending_resolve ) : _close_resolve ( )
 elif is_instance_valid ( detail ) : _close_detail ( )
 else : closed . emit ( )
func _clear ( parent : Node ) -> void :
 for child in parent . get_children ( ) :
  parent . remove_child ( child )
  child . queue_free ( )
func _process ( delta : float ) -> void :
 if not is_instance_valid ( batch ) and not is_instance_valid ( detail ) and not is_instance_valid ( pending_compose ) : preview . advance ( delta * 60.0 )
 if not is_visible_in_tree ( ) : return
 var step = delta * 60.0
 for cell : PageCell in cells :
  if cell . quality_glow != null and cell . quality_glow . visible : cell . quality_glow . advance ( step )
 for cell : PageCell in slots . get_children ( ) :
  if cell . quality_glow != null and cell . quality_glow . visible : cell . quality_glow . advance ( step )
func _emit_layout ( ) -> void :
 if not is_inside_tree ( ) or _layout_pending : return
 _layout_pending = true
 _log_layout . call_deferred ( )
func _log_layout ( ) -> void :
 _layout_pending = false
 var positions = { }
 for key in actions :
  var point : Vector2 = actions [ key ] . get_global_rect ( ) . get_center ( )
  positions [ key ] = [ point . x , point . y ]
 print ( "DSXY_INVENTORY_LAYOUT " + JSON . stringify ( { "container" : location , "category" : category , "page" : page + 1 , "pages" : 10 , "entries" : entries . size ( ) , "cells" : cells . size ( ) , "page_update_ms" : _page_update_ms , "actions" : positions , "revision" : equipment . saves . revision } ) )
