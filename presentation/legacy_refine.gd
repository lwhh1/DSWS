class_name LegacyRefine
extends LegacyForm
signal closed
signal profile_changed
signal sound_requested ( handle : int )
signal message_requested ( message : String )
signal page_requested ( page : String )
signal action_requested ( action : String , category : int )
const RARE_LABELS = [ 32 , 34 , 33 , 35 , 45 , 46 ]
const RARE_BUTTONS = [ 21 , 23 , 22 , 24 , 47 , 48 ]
var rare_checks : Array [ CheckBox ] = [ ]
var equipment_caption : Label
var equipment_summary : Label
var selected_caption : Label
var currency_caption : Label
var assign_button : Button
var assign_hint : Label
var equipment : EquipmentService
var profile : Dictionary
var strings : Dictionary
var category : int = 0
var selected_uid : int = -1
var lesson_uid : int = -1
var operation_checkpoint : Callable
var selected_rare : int = 0
var quote : Dictionary = { }
var entries : Array [ Dictionary ] = [ ]
var cells : Array [ LegacyUIButton ] = [ ]
var left_cells : Dictionary = { }
var tabs : Array [ Button ] = [ ]
var scroll = ScrollContainer . new ( )
var grid = Control . new ( )
var slots = Control . new ( )
var details : LegacyItemDetail
var side = LegacyForm . new ( )
var shared = LegacyForm . new ( )
var inventory_widgets : Array
var busy : bool = false
var animation_gate = Control . new ( )
var equip_effect = LegacyActor . new ( )
var result_effect = LegacyActor . new ( )
func open ( content : LegacyLibrary , state : Dictionary , service : EquipmentService ) -> void :
 configure ( content , 27 )
 widgets = widgets . duplicate ( true )
 for source in [ 32 , 32 , 21 , 21 ] : widgets . append ( widgets [ source ] . duplicate ( true ) )
 widgets [ 29 ] . merge ( { "x" : 123 , "y" : 287 , "width" : 128 , "height" : 128 } , true )
 widgets [ 30 ] . merge ( { "x" : 84 , "y" : 616 , "width" : 42 , "height" : 42 } , true )
 equipment = service
 profile = state
 strings = library . read_json ( "ui/strings.json" )
 inventory_widgets = library . read_json ( "ui/forms.json" ) . forms [ 10 ] . widgets
 ImperialPageSkin . shell ( self , "装备精炼" , "天工淬炼  ·  重铸装备词条" )
 nodes [ 2 ] = ImperialPageSkin . button ( self , "×" , Rect2 ( 1163 , 52 , 46 , 42 ) , func ( ) : closed . emit ( ) )
 currency_caption = ImperialPageSkin . label ( self , "" , Rect2 ( 807 , 65 , 343 , 34 ) , 20 , ImperialPageSkin . GOLD )
 ImperialPageSkin . picture ( self , "card.png" , Rect2 ( 66 , 181 , 244 , 385 ) , 3 )
 ImperialPageSkin . picture ( self , "card.png" , Rect2 ( 894 , 181 , 318 , 385 ) , 3 )
 ImperialPageSkin . title ( self , "淬炼装备" , Rect2 ( 84 , 235 , 208 , 33 ) , 23 , true )
 ImperialPageSkin . seal ( self , Rect2 ( 111 , 275 , 152 , 152 ) )
 nodes [ 16 ] = ImperialPageSkin . button ( self , "整理" , Rect2 ( 1012 , 522 , 178 , 32 ) , func ( ) : action_requested . emit ( "sort" , category ) )
 nodes [ 20 ] = ImperialPageSkin . button ( self , "开始精炼" , Rect2 ( 636 , 610 , 256 , 56 ) , refine_selected , true )
 assign_button = ImperialPageSkin . button ( self , "赋予词条 · 50元宝" , Rect2 ( 920 , 610 , 266 , 56 ) , assign_selected )
 equipment_caption = ImperialPageSkin . label ( self , "尚未选择装备" , Rect2 ( 80 , 436 , 216 , 34 ) , 24 , ImperialPageSkin . GOLD , true )
 equipment_caption . clip_text = true
 equipment_caption . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
 equipment_summary = ImperialPageSkin . label ( self , "从右侧物品栏选择" , Rect2 ( 84 , 477 , 208 , 28 ) , 18 , ImperialPageSkin . MUTED , true )
 ImperialPageSkin . label ( self , "轻触装备查看详情" , Rect2 ( 84 , 514 , 208 , 23 ) , 16 , ImperialPageSkin . MUTED , true )
 ImperialPageSkin . section ( self , "选择精炼词条" , Rect2 ( 332 , 183 , 538 , 31 ) )
 ImperialPageSkin . label ( self , "第5、6词条：50%概率获得高级特殊效果" , Rect2 ( 341 , 537 , 530 , 25 ) , 17 , ImperialPageSkin . ROSE )
 var footer = Panel . new ( )
 footer . position = Vector2 ( 76 , 576 )
 footer . size = Vector2 ( 1128 , 99 )
 footer . mouse_filter = Control . MOUSE_FILTER_IGNORE
 footer . z_index = 4
 footer . add_theme_stylebox_override ( "panel" , ImperialPageSkin . style ( "affix-normal" ) )
 add_child ( footer )
 ImperialPageSkin . label ( self , "本次精炼消耗" , Rect2 ( 85 , 584 , 310 , 24 ) , 17 , ImperialPageSkin . MUTED )
 ImperialPageSkin . label ( self , "精炼符" , Rect2 ( 138 , 610 , 81 , 27 ) , 19 )
 ImperialPageSkin . label ( self , "铜钱" , Rect2 ( 340 , 610 , 65 , 27 ) , 19 )
 ImperialPageSkin . label ( self , "仅重铸选中词条" , Rect2 ( 340 , 640 , 226 , 24 ) , 16 , ImperialPageSkin . MUTED )
 selected_caption = ImperialPageSkin . label ( self , "请选择一条词条" , Rect2 ( 636 , 582 , 256 , 27 ) , 17 , ImperialPageSkin . GOLD , true )
 assign_hint = ImperialPageSkin . label ( self , "" , Rect2 ( 910 , 582 , 286 , 27 ) , 16 , ImperialPageSkin . GOLD , true )
 nodes [ 38 ] = ImperialPageSkin . label ( self , "" , Rect2 ( 220 , 609 , 99 , 28 ) , 23 )
 nodes [ 39 ] = ImperialPageSkin . label ( self , "" , Rect2 ( 138 , 640 , 186 , 24 ) , 16 , ImperialPageSkin . MUTED )
 nodes [ 41 ] = ImperialPageSkin . label ( self , "" , Rect2 ( 407 , 609 , 153 , 28 ) , 23 , ImperialPageSkin . GOLD )
 slots . mouse_filter = Control . MOUSE_FILTER_IGNORE
 slots . z_index = 25
 add_child ( slots )
 for index in 6 :
  var row = ImperialPageSkin . button ( self , "" , Rect2 ( 330 , 225 + index * 51 , 542 , 46 ) , func ( ) : select_rare ( index ) )
  row . toggle_mode = true
  for state_name in [ "normal" , "hover" , "pressed" , "hover_pressed" , "disabled" ] :
   row . add_theme_stylebox_override ( state_name , ImperialPageSkin . style ( "affix-disabled" if state_name == "disabled" else ( "affix-selected" if state_name in [ "pressed" , "hover_pressed" ] else "affix-normal" ) ) )
  nodes [ RARE_BUTTONS [ index ] ] = row
  var check = CheckBox . new ( )
  ImperialPageSkin . check_icon ( check )
  check . position = Vector2 ( 12 , 7 )
  check . size = Vector2 ( 32 , 32 )
  check . mouse_filter = Control . MOUSE_FILTER_IGNORE
  check . focus_mode = Control . FOCUS_NONE
  row . add_child ( check )
  rare_checks . append ( check )
  var caption = ImperialPageSkin . label ( row , "" , Rect2 ( 57 , 0 , 470 , 46 ) , 19 )
  caption . z_index = 1
  caption . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
  nodes [ RARE_LABELS [ index ] ] = caption
 shared . configure ( library , 3 )
 shared . widgets = shared . widgets . duplicate ( true )
 shared . widgets [ 2 ] . merge ( { "x" : 914 , "y" : 256 , "width" : 278 , "height" : 253 } , true )
 shared . widgets [ 13 ] . merge ( { "x" : 917 , "y" : 259 } , true )
 shared . widgets [ 18 ] . merge ( { "x" : 1009 , "y" : 259 } , true )
 shared . widgets [ 15 ] . merge ( { "x" : 917 , "y" : 351 } , true )
 shared . widgets [ 35 ] . merge ( { "width" : 84 , "height" : 84 } , true )
 add_child ( shared )
 side . configure ( library , 89 )
 add_child ( side )
 ImperialPageSkin . equipment_navigation ( side , "refine" , func ( page : String ) : page_requested . emit ( page ) )
 scroll . position = shared . block ( 2 ) . position
 scroll . size = shared . block ( 2 ) . size
 scroll . z_index = 25
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 add_child ( scroll )
 grid . mouse_filter = Control . MOUSE_FILTER_PASS
 scroll . add_child ( grid )
 for index in 2 :
  var tab = ImperialPageSkin . button ( self , [ "装备" , "精炼材料" ] [ index ] , Rect2 ( 913 + index * 140 , 204 , 136 , 38 ) , func ( ) : select_category ( index ) , false , true )
  tabs . append ( tab )
 for pair in [ [ equip_effect , 36 ] , [ result_effect , 40 ] ] :
  var actor : LegacyActor = pair [ 0 ]
  actor . configure ( library , int ( widgets [ int ( pair [ 1 ] ) ] . animation ) , true )
  actor . position = Vector2 ( 187 , 351 )
  actor . z_index = 90
  actor . hide ( )
  add_child ( actor )
 equip_effect . action_finished . connect ( _show_result )
 result_effect . action_finished . connect ( _finish_refine )
 animation_gate . size = size
 animation_gate . z_index = 400
 animation_gate . mouse_filter = Control . MOUSE_FILTER_STOP
 animation_gate . hide ( )
 add_child ( animation_gate )
 refresh ( state )
func _process ( delta : float ) -> void :
 if equip_effect . visible : equip_effect . advance ( delta * 60.0 )
 elif result_effect . visible : result_effect . advance ( delta * 60.0 )
func refresh ( state : Dictionary ) -> void :
 profile = state
 currency_caption . text = "铜钱 %d   ·   元宝 %d" % [ int ( state . coins ) , int ( state . ingots ) ]
 if equipment . instance ( selected_uid ) . is_empty ( ) : selected_uid = -1
 _refresh_left ( )
 select_category ( category , false )
func select_category ( value : int , reset_scroll : bool = true ) -> void :
 if busy : return
 _close_detail ( )
 category = value
 for i in tabs . size ( ) : tabs [ i ] . set_pressed_no_signal ( i == value )
 entries . clear ( )
 if value == 0 :
  for item in profile . equipment :
   if lesson_uid >= 0 and int ( item . uid ) != lesson_uid : continue
   entries . append ( { "table" : 2 , "item" : int ( item . id ) , "uid" : int ( item . uid ) , "quantity" : 1 } )
 else :
  for entry in InventoryService . item_entries ( library , profile ) :
   if int ( entry . table ) == 1 and int ( library . row ( 1 , int ( entry . item ) ) . values [ 6 ] ) == 6 : entries . append ( entry )
 _clear ( grid )
 cells . clear ( )
 var step = Vector2 ( shared . block ( 18 ) . position . x - shared . block ( 13 ) . position . x , shared . block ( 15 ) . position . y - shared . block ( 13 ) . position . y )
 var rows = maxi ( ceili ( InventoryService . capacity ( library , profile , category ) / 3.0 ) , ceili ( entries . size ( ) / 3.0 ) )
 grid . custom_minimum_size = Vector2 ( shared . block ( 2 ) . size . x , 5 + rows * step . y )
 var count = rows * 3 if category == 0 else entries . size ( )
 for index in count :
  var point = shared . block ( 13 ) . position - shared . block ( 2 ) . position + Vector2 ( ( index % 3 ) * step . x , ( index / 3 ) * step . y )
  cells . append ( _cell ( entries [ index ] if index < entries . size ( ) else { } , point , grid , shared . widgets [ 35 ] , true ) )
 if reset_scroll : scroll . scroll_vertical = 0
func show_detail ( entry : Dictionary ) -> void :
 if busy : return
 _close_detail ( )
 var actions : Array = [ ]
 if int ( entry . table ) == 2 :
  if int ( entry . uid ) == selected_uid : actions = [ [ 67 , "remove_equipment" ] ]
  else : actions = [ [ 73 , "add_equipment" ] ]
 details = LegacyItemDetail . new ( )
 details . open ( library , entry , profile , equipment , true , actions )
 add_child ( details )
 details . closed . connect ( _close_detail )
 details . operation_requested . connect ( _apply_selection )
func _apply_selection ( operation : String , entry : Dictionary ) -> void :
 if busy : return
 if operation == "add_equipment" : selected_uid = int ( entry . uid )
 elif operation == "remove_equipment" : selected_uid = -1
 selected_rare = 0
 _close_detail ( )
 refresh ( equipment . saves . state )
func select_rare ( index : int ) -> void :
 if busy : return
 var item = equipment . instance ( selected_uid )
 if item . is_empty ( ) or index >= item . get ( "rare_attributes" , [ ] ) . size ( ) : return
 selected_rare = index
 quote = equipment . refine_quote ( selected_uid , index )
 _sync_selection ( index )
 nodes [ 41 ] . text = str ( int ( quote . coins ) ) if quote . get ( "ok" , false ) and int ( quote . coins ) > 0 else ""
func _sync_selection ( index : int ) -> void :
 for i in 6 :
  rare_checks [ i ] . set_pressed_no_signal ( i == index )
  nodes [ RARE_BUTTONS [ i ] ] . set_pressed_no_signal ( i == index )
 result_effect . position = nodes [ RARE_BUTTONS [ index ] ] . position + Vector2 ( 271 , 23 )
 selected_caption . text = "当前选择：第%d词条" % ( index + 1 )
func _set_affix_text ( index : int , text : String ) -> void :
 var caption : Label = nodes [ RARE_LABELS [ index ] ]
 var font = caption . get_theme_font ( "font" )
 var font_size = 19
 while font_size > 16 and font . get_multiline_string_size ( text , HORIZONTAL_ALIGNMENT_LEFT , 470 , font_size ) . y > 46 :
  font_size -= 1
 caption . add_theme_font_size_override ( "font_size" , font_size )
 caption . text = text
 caption . size = Vector2 ( 470 , 46 )
func _refresh_left ( ) -> void :
 _clear ( slots )
 left_cells . clear ( )
 for id in [ 38 , 39 , 41 ] : nodes [ id ] . hide ( )
 for index in 6 :
  nodes [ RARE_BUTTONS [ index ] ] . disabled = true
  nodes [ RARE_BUTTONS [ index ] ] . set_pressed_no_signal ( false )
  rare_checks [ index ] . set_pressed_no_signal ( false )
  _set_affix_text ( index , "%d  ·  未赋予词条" % ( index + 1 ) )
  nodes [ RARE_LABELS [ index ] ] . add_theme_color_override ( "font_color" , ProfilePageSkin . MUTED )
 var item = equipment . instance ( selected_uid )
 var entry = { "table" : 2 , "item" : int ( item . id ) , "uid" : selected_uid , "quantity" : 1 } if not item . is_empty ( ) else { }
 left_cells [ 29 ] = _cell ( entry , block ( 29 ) . position , slots , widgets [ 29 ] , false , strings . GT_ADD_EQUIP )
 left_cells [ 30 ] = _cell ( { "table" : 1 , "item" : 9 , "quantity" : 1 } if not item . is_empty ( ) else { } , block ( 30 ) . position , slots , widgets [ 30 ] , false )
 quote = { }
 selected_caption . text = "请选择一条词条"
 var growth = equipment . growth_quote ( selected_uid , "assign" )
 assign_button . disabled = not growth . get ( "ok" , false )
 assign_hint . text = "赋予第%d条 · 成功率%d%%" % [ int ( growth . count ) + 1 , int ( growth . chance ) ] if growth . has ( "chance" ) else growth . message
 equipment_caption . text = str ( library . row ( 2 , int ( item . id ) ) . values [ 0 ] ) if not item . is_empty ( ) else "尚未选择装备"
 equipment_summary . text = "已赋予 %d / 6 条词条" % item . get ( "rare_attributes" , [ ] ) . size ( ) if not item . is_empty ( ) else "从右侧物品栏选择"
 nodes [ 20 ] . disabled = item . is_empty ( ) or item . get ( "rare_attributes" , [ ] ) . is_empty ( )
 if item . is_empty ( ) : return
 var rare : Array = item . get ( "rare_attributes" , [ ] )
 for index in mini ( 6 , rare . size ( ) ) :
  _set_affix_text ( index , str ( library . row ( 5 , int ( rare [ index ] ) ) . values [ 1 ] ) )
  nodes [ RARE_LABELS [ index ] ] . add_theme_color_override ( "font_color" , ImperialPageSkin . ROSE if index >= 4 else ImperialPageSkin . INK )
  nodes [ RARE_LABELS [ index ] ] . show ( )
  nodes [ RARE_BUTTONS [ index ] ] . disabled = false
 if rare . is_empty ( ) : return
 selected_rare = clampi ( selected_rare , 0 , mini ( 6 , rare . size ( ) ) - 1 )
 for id in [ 38 , 39 , 41 ] : nodes [ id ] . show ( )
 if busy : _update_committed_quote ( )
 else : select_rare ( selected_rare )
 var required = int ( quote . materials )
 var owned = int ( profile . inventory . get ( "1:9" , 0 ) )
 nodes [ 38 ] . text = str ( required )
 nodes [ 38 ] . add_theme_color_override ( "font_color" , Color ( "afd7b0" ) if owned >= required else Color ( "f28f88" ) )
 nodes [ 39 ] . text = "拥有 %d" % owned
func _update_committed_quote ( ) -> void :
 quote = equipment . refine_quote ( selected_uid , selected_rare )
 _sync_selection ( selected_rare )
 nodes [ 41 ] . text = str ( int ( quote . coins ) ) if quote . get ( "ok" , false ) and int ( quote . coins ) > 0 else ""
func refine_selected ( ) -> void :
 if busy or selected_uid < 0 : return
 _close_detail ( )
 var result = equipment . refine ( selected_uid , selected_rare , quote . get ( "rare" , [ ] ) , -1 , operation_checkpoint )
 if not result . ok :
  message_requested . emit ( result . message )
  return
 busy = true
 animation_gate . show ( )
 profile_changed . emit ( )
 sound_requested . emit ( LegacyFeedback . LEVEL_UP )
 equip_effect . play ( 5 , false , true )
 equip_effect . show ( )
 print ( "DSXY_REFINE " + JSON . stringify ( { "uid" : selected_uid , "slot" : result . slot , "old_id" : result . old_id , "new_id" : result . new_id , "coins" : result . coins , "materials" : result . materials , "revision" : equipment . saves . revision } ) )
func assign_selected ( ) -> void :
 if busy : return
 var result = equipment . grow ( equipment . growth_quote ( selected_uid , "assign" ) , -1 , operation_checkpoint )
 if result . ok :
  profile_changed . emit ( )
  refresh ( equipment . saves . state )
  busy = true
  get_tree ( ) . create_timer ( 0.3 ) . timeout . connect ( func ( ) : busy = false )
 message_requested . emit ( result . message )
func _show_result ( ) -> void :
 equip_effect . hide ( )
 profile = equipment . saves . state
 _refresh_left ( )
 result_effect . play ( 11 , false , true )
 result_effect . show ( )
 var particle = LegacyRefineParticle . new ( )
 particle . configure ( library )
 particle . position = result_effect . position
 particle . z_index = result_effect . z_index + 1
 add_child ( particle )
func _finish_refine ( ) -> void :
 result_effect . hide ( )
 busy = false
 animation_gate . hide ( )
 refresh ( equipment . saves . state )
func _cell ( entry : Dictionary , point : Vector2 , parent : Control , widget : Dictionary , in_grid : bool , placeholder : String = "" ) -> LegacyUIButton :
 var data = widget . duplicate ( )
 var quality = item_quality ( int ( entry . table ) , int ( entry . item ) ) if not entry . is_empty ( ) else 0
 if in_grid or ( not entry . is_empty ( ) and int ( entry . table ) == 2 ) :
  data . animation = 10
  data . action = 19
 var cell = LegacyUIButton . new ( )
 cell . configure ( library , data , false , quality )
 if is_instance_valid ( cell . art ) : cell . art . hide ( )
 for state_name in [ "normal" , "hover" , "pressed" , "disabled" ] :
  cell . add_theme_stylebox_override ( state_name , ImperialPageSkin . style ( "slot" ) if in_grid or int ( widget . width ) < 100 else StyleBoxEmpty . new ( ) )
 cell . position = point
 cell . z_index = 0 if in_grid else int ( data . layer )
 cell . feedback = false
 cell . mouse_filter = Control . MOUSE_FILTER_PASS
 parent . add_child ( cell )
 if entry . is_empty ( ) :
  if not placeholder . is_empty ( ) :
   var caption = Label . new ( )
   caption . text = placeholder
   caption . size = cell . size
   caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
   caption . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
   caption . add_theme_font_override ( "font" , load ( LegacyLibrary . ROOT + "font.ttf" ) )
   caption . add_theme_font_size_override ( "font_size" , 20 )
   caption . mouse_filter = Control . MOUSE_FILTER_IGNORE
   cell . add_child ( caption )
  return cell
 LegacyFeedback . connect_button ( cell )
 cell . pressed . connect ( func ( ) : show_detail ( entry ) )
 var icon = item_icon ( int ( entry . table ) , int ( entry . item ) , cell . size * 0.5 , cell )
 icon . z_index = 1
 if not in_grid : icon . scale *= 1.25 if int ( entry . table ) == 2 else 0.75
 if quality in [ 4 , 5 , 6 , 7 ] : _badge ( 55 if quality == 4 else 56 , cell , true , 2 )
 if in_grid and int ( entry . table ) == 2 and equipment . is_equipped ( int ( entry . uid ) ) : _badge ( 59 , cell , false , 4 )
 if in_grid and int ( entry . quantity ) > 1 :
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
func _close_detail ( ) -> void :
 if is_instance_valid ( details ) :
  remove_child ( details )
  details . queue_free ( )
 details = null
func _clear ( parent : Node ) -> void :
 for child in parent . get_children ( ) :
  parent . remove_child ( child )
  child . queue_free ( )
