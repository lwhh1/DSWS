class_name LegacyInlay
extends LegacyForm
signal closed
signal profile_changed
signal sound_requested ( handle : int )
signal message_requested ( message : String )
signal page_requested ( page : String )
signal action_requested ( action : String , category : int )
const SOCKET_WIDGETS = [ 21 , 22 , 19 , 20 , 39 , 40 ]
var drill_button : Button
var remove_button : Button
var drill_hint : Label
var result_hint : Label
var equipment : EquipmentService
var profile : Dictionary
var strings : Dictionary
var category : int = 0
var selected_uid : int = -1
var lesson_uid : int = -1
var operation_checkpoint : Callable
var jewel_id : int = -1
var quote : Dictionary = { }
var entries : Array [ Dictionary ] = [ ]
var cells : Array [ LegacyUIButton ] = [ ]
var left_cells : Dictionary = { }
var locks : Array [ TextureRect ] = [ ]
var socket_labels : Array [ Label ] = [ ]
var equipment_caption : Label
var socket_summary : Label
var gem_caption : Label
var gem_preview : Label
var currency_caption : Label
var tabs : Array [ Button ] = [ ]
var scroll = ScrollContainer . new ( )
var grid = Control . new ( )
var slots = Control . new ( )
var wiki = Control . new ( )
var details : LegacyItemDetail
var side = LegacyForm . new ( )
var shared = LegacyForm . new ( )
var inventory_widgets : Array
var busy : bool = false
var animation_gate = Control . new ( )
var mount_effect = LegacyActor . new ( )
var flying_jewel : LegacyActor
var pending_result : Dictionary = { }
func open ( content : LegacyLibrary , state : Dictionary , service : EquipmentService ) -> void :
 configure ( content , 32 )
 widgets = widgets . duplicate ( true )
 widgets . append ( widgets [ 21 ] . duplicate ( true ) )
 widgets . append ( widgets [ 21 ] . duplicate ( true ) )
 widgets [ 18 ] . merge ( { "x" : 123 , "y" : 280 , "width" : 128 , "height" : 128 } , true )
 widgets [ 30 ] . merge ( { "x" : 84 , "y" : 603 , "width" : 56 , "height" : 56 } , true )
 for index in 6 :
  widgets [ SOCKET_WIDGETS [ index ] ] . merge ( { "x" : 378 + index % 3 * 184 , "y" : 230 + index / 3 * 128 , "width" : 84 , "height" : 84 } , true )
 equipment = service
 profile = state
 strings = library . read_json ( "ui/strings.json" )
 inventory_widgets = library . read_json ( "ui/forms.json" ) . forms [ 10 ] . widgets
 ImperialPageSkin . equipment_frame ( self , "宝石镶嵌" , "灵石凝华  ·  六孔共铸神兵" , "镶嵌装备" )
 currency_caption = ImperialPageSkin . label ( self , "" , Rect2 ( 807 , 65 , 343 , 34 ) , 20 , ImperialPageSkin . GOLD )
 equipment_caption = ImperialPageSkin . label ( self , "尚未选择装备" , Rect2 ( 80 , 422 , 216 , 30 ) , 22 , ImperialPageSkin . GOLD , true )
 equipment_caption . clip_text = true
 equipment_caption . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
 socket_summary = ImperialPageSkin . label ( self , "从右侧物品栏选择" , Rect2 ( 80 , 455 , 216 , 22 ) , 17 , ImperialPageSkin . MUTED , true )
 var instruction = ImperialPageSkin . label ( self , "点击宝石可免费拆卸" , Rect2 ( 84 , 490 , 208 , 25 ) , 16 , ImperialPageSkin . MUTED , true )
 instruction . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 ImperialPageSkin . section ( self , "宝石孔位" , Rect2 ( 332 , 183 , 538 , 31 ) )
 ImperialPageSkin . section ( self , "镶嵌属性总览" , Rect2 ( 332 , 478 , 538 , 29 ) )
 nodes [ 12 ] = ImperialPageSkin . button ( self , "整理" , Rect2 ( 1012 , 522 , 178 , 32 ) , func ( ) : action_requested . emit ( "sort" , category ) )
 nodes [ 26 ] = ImperialPageSkin . button ( self , "镶嵌宝石" , Rect2 ( 906 , 616 , 280 , 48 ) , mount_selected , true )
 drill_button = ImperialPageSkin . button ( self , "打孔 · 20元宝" , Rect2 ( 435 , 616 , 214 , 48 ) , _drill )
 remove_button = ImperialPageSkin . button ( self , "全部拆卸" , Rect2 ( 668 , 616 , 214 , 48 ) , _unmount . bind ( -1 ) )
 drill_hint = ImperialPageSkin . label ( self , "" , Rect2 ( 435 , 586 , 214 , 27 ) , 16 , ImperialPageSkin . GOLD , true )
 ImperialPageSkin . label ( self , "宝石原数返回背包" , Rect2 ( 668 , 586 , 214 , 27 ) , 16 , ImperialPageSkin . MUTED , true )
 nodes [ 23 ] = ImperialPageSkin . label ( self , "" , Rect2 ( 906 , 586 , 280 , 27 ) , 17 , ImperialPageSkin . GOLD , true )
 gem_caption = ImperialPageSkin . label ( self , "尚未选择宝石" , Rect2 ( 155 , 587 , 250 , 28 ) , 18 , ImperialPageSkin . GOLD )
 gem_preview = ImperialPageSkin . label ( self , "在右侧宝石页签选择" , Rect2 ( 155 , 619 , 250 , 44 ) , 16 , ImperialPageSkin . MUTED )
 gem_preview . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 result_hint = ImperialPageSkin . label ( self , "选择装备和宝石" , Rect2 ( 686 , 133 , 514 , 32 ) , 17 , ImperialPageSkin . MUTED )
 result_hint . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 shared . configure ( library , 3 )
 ImperialPageSkin . inventory_geometry ( shared )
 add_child ( shared )
 shared . nodes [ 32 ] = ImperialPageSkin . button ( shared , "×" , Rect2 ( 1163 , 52 , 46 , 42 ) , func ( ) : closed . emit ( ) )
 side . configure ( library , 89 )
 add_child ( side )
 ImperialPageSkin . equipment_navigation ( side , "mount" , func ( page : String ) : page_requested . emit ( page ) )
 slots . mouse_filter = Control . MOUSE_FILTER_IGNORE
 slots . z_index = 25
 add_child ( slots )
 wiki . position = Vector2 ( 340 , 515 )
 wiki . size = Vector2 ( 526 , 46 )
 wiki . mouse_filter = Control . MOUSE_FILTER_IGNORE
 wiki . z_index = 20
 add_child ( wiki )
 scroll . position = shared . block ( 2 ) . position
 scroll . size = shared . block ( 2 ) . size
 scroll . z_index = 25
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 add_child ( scroll )
 grid . mouse_filter = Control . MOUSE_FILTER_PASS
 scroll . add_child ( grid )
 tabs = ImperialPageSkin . equipment_tabs ( self , [ "装备" , "宝石" ] , select_category )
 mount_effect . configure ( library , 19 , true )
 mount_effect . position = block ( 18 ) . get_center ( )
 mount_effect . z_index = 90
 mount_effect . hide ( )
 mount_effect . action_finished . connect ( _fly_jewel )
 add_child ( mount_effect )
 animation_gate . size = size
 animation_gate . z_index = 400
 animation_gate . mouse_filter = Control . MOUSE_FILTER_STOP
 animation_gate . hide ( )
 add_child ( animation_gate )
 refresh ( state )
func _process ( delta : float ) -> void :
 if busy and mount_effect . visible : mount_effect . advance ( delta * 60.0 )
func refresh ( state : Dictionary ) -> void :
 profile = state
 currency_caption . text = "铜钱 %d   ·   元宝 %d" % [ int ( state . coins ) , int ( state . ingots ) ]
 if equipment . instance ( selected_uid ) . is_empty ( ) : selected_uid = -1
 if int ( profile . inventory . get ( "1:%d" % jewel_id , 0 ) ) < 1 : jewel_id = -1
 _refresh_left ( )
 select_category ( category , false )
func select_category ( value : int , reset_scroll : bool = true ) -> void :
 if busy : return
 _close_detail ( )
 category = value
 for index in tabs . size ( ) : tabs [ index ] . set_pressed_no_signal ( index == value )
 entries . clear ( )
 if value == 0 :
  for item in profile . equipment :
   if lesson_uid >= 0 and int ( item . uid ) != lesson_uid : continue
   entries . append ( { "table" : 2 , "item" : int ( item . id ) , "uid" : int ( item . uid ) , "quantity" : 1 } )
 else :
  for entry in InventoryService . item_entries ( library , profile ) :
   if int ( entry . table ) == 1 and int ( library . row ( 1 , int ( entry . item ) ) . values [ 6 ] ) == 1 : entries . append ( entry )
 _clear ( grid )
 cells . clear ( )
 var step = Vector2 ( shared . block ( 18 ) . position . x - shared . block ( 13 ) . position . x , shared . block ( 15 ) . position . y - shared . block ( 13 ) . position . y )
 var rows = maxi ( ceili ( InventoryService . capacity ( library , profile , category ) / 3.0 ) , ceili ( entries . size ( ) / 3.0 ) )
 grid . custom_minimum_size = Vector2 ( shared . block ( 2 ) . size . x , 5 + rows * step . y )
 var count = rows * 3 if category == 0 else entries . size ( )
 for index in count :
  var point = shared . block ( 13 ) . position - shared . block ( 2 ) . position + Vector2 ( ( index % 3 ) * step . x , ( index / 3 ) * step . y )
  var entry = entries [ index ] if index < entries . size ( ) else { }
  cells . append ( _cell ( entry , point , grid , shared . widgets [ 35 ] , true ) )
 if reset_scroll : scroll . scroll_vertical = 0
func show_detail ( entry : Dictionary ) -> void :
 if busy : return
 _close_detail ( )
 var actions : Array = [ ]
 if int ( entry . table ) == 2 :
  var item = equipment . instance ( int ( entry . uid ) )
  if int ( entry . uid ) == selected_uid : actions = [ [ 67 , "remove_equipment" ] ]
  else : actions = [ [ 73 , "add_equipment" ] ]
 elif int ( entry . table ) == 1 :
  actions = [ [ 67 , "remove_jewel" ] ] if int ( entry . item ) == jewel_id else [ [ 73 , "add_jewel" ] ]
 details = LegacyItemDetail . new ( )
 details . open ( library , entry , profile , equipment , true , actions )
 add_child ( details )
 if details . operations . has ( "unavailable" ) : details . operations . unavailable . disabled = true
 details . closed . connect ( _close_detail )
 details . operation_requested . connect ( _apply_selection )
func _apply_selection ( operation : String , entry : Dictionary ) -> void :
 if busy : return
 match operation :
  "add_equipment" : selected_uid = int ( entry . uid )
  "remove_equipment" :
   selected_uid = -1
   jewel_id = -1
  "add_jewel" : jewel_id = int ( entry . item )
  "remove_jewel" : jewel_id = -1
 _close_detail ( )
 refresh ( equipment . saves . state )
func _close_detail ( ) -> void :
 if is_instance_valid ( details ) :
  remove_child ( details )
  details . queue_free ( )
 details = null
func _refresh_left ( ) -> void :
 _clear ( slots )
 _clear ( wiki )
 left_cells . clear ( )
 locks . clear ( )
 socket_labels . clear ( )
 var item = equipment . instance ( selected_uid )
 var entry = { "table" : 2 , "item" : int ( item . id ) , "uid" : selected_uid , "quantity" : 1 } if not item . is_empty ( ) else { }
 left_cells [ 18 ] = _cell ( entry , block ( 18 ) . position , slots , widgets [ 18 ] , false , "选择装备" )
 var jewel = { "table" : 1 , "item" : jewel_id , "quantity" : int ( profile . inventory . get ( "1:%d" % jewel_id , 0 ) ) } if jewel_id >= 0 and not item . is_empty ( ) else { }
 left_cells [ 30 ] = _cell ( jewel , block ( 30 ) . position , slots , widgets [ 30 ] , false , "+" if _has_free_socket ( item ) else "" )
 var mounted = 0
 for index in 6 :
  var id : int = SOCKET_WIDGETS [ index ]
  var gems : Array = item . get ( "gems" , [ ] )
  var gem = int ( gems [ index ] ) if index < gems . size ( ) else -1
  var opened = index < int ( item . get ( "socket_count" , 0 ) )
  var installed = { "table" : 1 , "item" : gem , "quantity" : 1 } if gem >= 0 else { }
  left_cells [ id ] = _cell ( installed , block ( id ) . position , slots , widgets [ id ] , false , "+" if opened and gem < 0 else "" , true )
  if gem >= 0 :
   mounted += 1
   left_cells [ id ] . pressed . connect ( _unmount . bind ( index ) )
   LegacyFeedback . connect_button ( left_cells [ id ] )
  var status = "已镶嵌" if gem >= 0 else ( "空孔" if opened else "未开启" )
  var caption = ImperialPageSkin . label ( slots , "第%d孔 · %s" % [ index + 1 , status ] , Rect2 ( block ( id ) . position + Vector2 ( -38 , 86 ) , Vector2 ( 160 , 28 ) ) , 17 , ImperialPageSkin . GOLD if opened else ImperialPageSkin . MUTED , true )
  caption . z_index = 1
  socket_labels . append ( caption )
  var locked = ImperialPageSkin . picture ( slots , "socket-lock.svg" , Rect2 ( block ( id ) . get_center ( ) - Vector2 ( 16 , 20 ) , Vector2 ( 32 , 40 ) ) , 1 )
  locked . visible = not opened
  locks . append ( locked )
 quote = equipment . mount_quote ( selected_uid , jewel_id ) if not item . is_empty ( ) else { }
 nodes [ 23 ] . text = "镶嵌：%d 铜钱" % int ( quote . coins ) if quote . get ( "ok" , false ) else "请选择装备与宝石"
 var growth = equipment . growth_quote ( selected_uid , "drill" )
 drill_hint . text = "第%d孔成功率 %d%%" % [ int ( growth . count ) + 1 , int ( growth . chance ) ] if growth . has ( "chance" ) else ( "六孔已全部开启" if not item . is_empty ( ) and int ( item . socket_count ) >= 6 else "请选择装备" )
 drill_button . disabled = not growth . get ( "ok" , false )
 remove_button . disabled = item . is_empty ( ) or item . get ( "gems" , [ ] ) . all ( func ( id ) : return int ( id ) < 0 )
 nodes [ 26 ] . disabled = not quote . get ( "ok" , false ) or int ( quote . get ( "slot" , -1 ) ) < 0
 equipment_caption . text = str ( library . row ( 2 , int ( item . id ) ) . values [ 0 ] ) if not item . is_empty ( ) else "尚未选择装备"
 socket_summary . text = "已开 %d / 6 孔 · 已镶 %d 颗" % [ int ( item . socket_count ) , mounted ] if not item . is_empty ( ) else "从右侧物品栏选择"
 gem_caption . text = "尚未选择宝石"
 gem_preview . text = "在右侧宝石页签选择"
 gem_preview . add_theme_color_override ( "font_color" , ImperialPageSkin . MUTED )
 var parts : PackedStringArray = [ ]
 var totals = EquipmentRules . mounted_stats ( library , item ) if not item . is_empty ( ) else { }
 for key in totals :
  var value = ( "%.2f%%" % ( float ( totals [ key ] ) / 100.0 ) ) if key == "critical" else str ( totals [ key ] )
  if int ( totals [ key ] ) > 0 : parts . append ( str ( strings [ LegacyEquipmentWiki . STAT_NAMES [ key ] ] ) + "+" + value )
 var summary = ImperialPageSkin . label ( wiki , "" , Rect2 ( Vector2 . ZERO , wiki . size ) , 18 , ImperialPageSkin . INK )
 ImperialPageSkin . fitted_text ( summary , "　" . join ( parts ) if not parts . is_empty ( ) else "暂无镶嵌属性加成" , Rect2 ( Vector2 . ZERO , wiki . size ) )
 if not jewel . is_empty ( ) :
  var values : Array = library . row ( 1 , jewel_id ) . values
  gem_caption . text = str ( values [ 0 ] )
  var bonuses : PackedStringArray = [ ]
  for key in EquipmentRules . GEM_COLUMNS :
   var amount = int ( values [ EquipmentRules . GEM_COLUMNS [ key ] ] )
   if amount <= 0 : continue
   var value = "%.2f%%" % ( float ( amount ) / 100.0 ) if key == "critical" else str ( amount )
   bonuses . append ( str ( strings [ LegacyEquipmentWiki . STAT_NAMES [ key ] ] ) + "+" + value )
  gem_preview . text = "待镶嵌：" + "　" . join ( bonuses )
  gem_preview . add_theme_color_override ( "font_color" , Color ( "afd7b0" ) )
func _drill ( ) -> void :
 if busy : return
 var result = equipment . grow ( equipment . growth_quote ( selected_uid , "drill" ) , -1 , operation_checkpoint )
 _after_growth ( result )
func _unmount ( slot : int ) -> void :
 if busy : return
 var item = equipment . instance ( selected_uid )
 if item . is_empty ( ) : return
 var result = equipment . unmount_all ( selected_uid , item . gems , operation_checkpoint , slot )
 if result . ok : result . message = "已免费拆卸 %d 颗宝石，已返回背包" % int ( result . quantity )
 _after_growth ( result )
func _after_growth ( result : Dictionary ) -> void :
 if not result . ok :
  message_requested . emit ( result . message )
  return
 profile_changed . emit ( )
 refresh ( equipment . saves . state )
 result_hint . text = result . message
 busy = true
 get_tree ( ) . create_timer ( 0.3 ) . timeout . connect ( func ( ) : busy = false )
func _cell ( entry : Dictionary , point : Vector2 , parent : Control , data : Dictionary , in_grid : bool , placeholder : String = "" , installed : bool = false ) -> LegacyUIButton :
 var cell = LegacyUIButton . new ( )
 var quality = item_quality ( int ( entry . table ) , int ( entry . item ) ) if not entry . is_empty ( ) and ( in_grid or int ( entry . table ) == 2 ) else 0
 cell . configure ( library , data , false , quality )
 ImperialPageSkin . item_slot ( cell , not in_grid and int ( data . width ) >= 100 )
 cell . position = point
 cell . feedback = false
 cell . z_index = 0
 cell . mouse_filter = Control . MOUSE_FILTER_PASS
 parent . add_child ( cell )
 if entry . is_empty ( ) :
  if not placeholder . is_empty ( ) :
   ImperialPageSkin . label ( cell , placeholder , Rect2 ( Vector2 . ZERO , cell . size ) , 20 , ImperialPageSkin . MUTED , true ) . z_index = 1
  if not in_grid and ( not installed or not placeholder . is_empty ( ) ) :
   LegacyFeedback . connect_button ( cell )
   cell . pressed . connect ( func ( ) : select_category ( 0 if int ( data . width ) >= 100 else 1 ) )
  return cell
 if not installed :
  LegacyFeedback . connect_button ( cell )
  cell . pressed . connect ( func ( ) : show_detail ( entry ) )
 var icon = item_icon ( int ( entry . table ) , int ( entry . item ) , cell . size * 0.5 , cell )
 if icon != null :
  icon . z_index = 1
  if not in_grid : icon . scale *= 1.25 if int ( data . width ) >= 100 else ( 0.65 if int ( data . width ) < 70 else 1.0 )
 if in_grid or int ( entry . table ) == 2 :
  if quality in [ 4 , 5 , 6 , 7 ] : _badge ( 55 if quality == 4 else 56 , cell , true , 2 )
  if in_grid and int ( entry . table ) == 2 and equipment . is_equipped ( int ( entry . uid ) ) : _badge ( 59 , cell , false , 4 )
 if int ( entry . quantity ) > 1 :
  var count = Label . new ( )
  count . text = str ( int ( entry . quantity ) )
  count . position = Vector2 ( 0 , cell . size . y * 2.0 / 3.0 )
  count . size = Vector2 ( cell . size . x , cell . size . y / 3.0 )
  count . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  count . add_theme_font_size_override ( "font_size" , 20 )
  count . mouse_filter = Control . MOUSE_FILTER_IGNORE
  count . z_index = 5
  cell . add_child ( count )
 return cell
func _badge ( id : int , cell : LegacyUIButton , animate : bool , layer : int ) -> void :
 var badge = LegacyUIButton . new ( )
 badge . configure ( library , inventory_widgets [ id ] , animate )
 if id == 56 and cell . normal_sequence in [ 6 , 7 ] : badge . art . material = LegacyInventory . RED_GLOW if cell . normal_sequence == 7 else LegacyInventory . PINK_GLOW
 badge . position = Vector2 ( inventory_widgets [ id ] . x - inventory_widgets [ 54 ] . x , inventory_widgets [ id ] . y - inventory_widgets [ 54 ] . y )
 badge . feedback = false
 badge . mouse_filter = Control . MOUSE_FILTER_IGNORE
 badge . z_index = layer
 cell . add_child ( badge )
func mount_selected ( ) -> void :
 if busy or selected_uid < 0 : return
 _close_detail ( )
 var result = equipment . mount ( selected_uid , jewel_id , quote . get ( "gems" , [ ] ) , operation_checkpoint )
 if not result . ok :
  message_requested . emit ( result . message )
  return
 busy = true
 pending_result = result
 animation_gate . show ( )
 profile_changed . emit ( )
 sound_requested . emit ( LegacyFeedback . LEVEL_UP )
 mount_effect . play ( 8 , false , true )
 mount_effect . show ( )
 print ( "DSXY_MOUNT " + JSON . stringify ( { "uid" : selected_uid , "slot" : result . slot , "jewel" : result . jewel , "coins" : result . coins , "revision" : equipment . saves . revision } ) )
func _fly_jewel ( ) -> void :
 if not busy or pending_result . is_empty ( ) : return
 mount_effect . hide ( )
 _clear ( left_cells [ 30 ] )
 flying_jewel = item_icon ( 1 , int ( pending_result . jewel ) , block ( 30 ) . get_center ( ) )
 flying_jewel . z_index = 100
 var destination = block ( SOCKET_WIDGETS [ int ( pending_result . slot ) ] ) . get_center ( )
 var midpoint = ( flying_jewel . position + destination ) * 0.5
 var animation = create_tween ( )
 animation . tween_property ( flying_jewel , "position" , midpoint , 0.35 ) . set_trans ( Tween . TRANS_EXPO ) . set_ease ( Tween . EASE_IN )
 animation . parallel ( ) . tween_property ( flying_jewel , "scale" , Vector2 ( 3 , 3 ) , 0.35 )
 animation . tween_interval ( 0.1 )
 animation . tween_property ( flying_jewel , "position" , destination , 0.05 ) . set_trans ( Tween . TRANS_EXPO ) . set_ease ( Tween . EASE_OUT )
 animation . parallel ( ) . tween_property ( flying_jewel , "scale" , Vector2 . ONE , 0.05 )
 animation . tween_callback ( func ( ) :
  sound_requested . emit ( LegacyFeedback . IMPACT )
  flying_jewel . queue_free ( )
  flying_jewel = null
  pending_result = { }
  jewel_id = -1
  busy = false
  animation_gate . hide ( )
  refresh ( equipment . saves . state ) )
static func _has_free_socket ( item : Dictionary ) -> bool :
 for index in mini ( EquipmentRules . MAX_SOCKETS , int ( item . get ( "socket_count" , 0 ) ) ) :
  if int ( item . gems [ index ] ) < 0 : return true
 return false
func _clear ( parent : Node ) -> void :
 for child in parent . get_children ( ) :
  parent . remove_child ( child )
  child . queue_free ( )
