class_name LegacyStrengthen
extends LegacyForm
signal closed
signal profile_changed
signal sound_requested ( handle : int )
signal message_requested ( message : String )
signal page_requested ( page : String )
signal action_requested ( action : String , category : int )
var equipment : EquipmentService
var profile : Dictionary
var strings : Dictionary
var category : int = 0
var selected_uid : int = -1
var lesson_uid : int = -1
var operation_checkpoint : Callable
var lucky_id : int = -1
var quote : Dictionary = { }
var entries : Array [ Dictionary ] = [ ]
var cells : Array [ LegacyUIButton ] = [ ]
var stars : Array [ LegacyActor ] = [ ]
var left_cells : Dictionary = { }
var owned_labels : Array [ Label ] = [ ]
var required_labels : Array [ Label ] = [ ]
var tabs : Array [ Button ] = [ ]
var scroll = ScrollContainer . new ( )
var grid = Control . new ( )
var slots = Control . new ( )
var details : LegacyItemDetail
var side = LegacyForm . new ( )
var wiki = Control . new ( )
var busy : bool = false
var animation_gate = Control . new ( )
var result_star = LegacyActor . new ( )
var inventory_widgets : Array
var currency_caption : Label
var level_caption : Label
var lucky_caption : Label
var lucky_hint : Label
var strengthen_hint : Label
var material_hints : Array [ Label ] = [ ]
func open ( content : LegacyLibrary , state : Dictionary , service : EquipmentService ) -> void :
 configure ( content , 3 )
 equipment = service
 profile = state
 strings = library . read_json ( "ui/strings.json" )
 inventory_widgets = library . read_json ( "ui/forms.json" ) . forms [ 10 ] . widgets
 ImperialPageSkin . inventory_geometry ( self )
 widgets [ 26 ] . merge ( { "x" : 123 , "y" : 280 , "width" : 128 , "height" : 128 } , true )
 widgets [ 27 ] . merge ( { "x" : 84 , "y" : 603 , "width" : 56 , "height" : 56 } , true )
 for index in 3 :
  widgets [ [ 24 , 23 , 25 ] [ index ] ] . merge ( { "x" : 343 + 184 * index , "y" : 431 , "width" : 48 , "height" : 48 } , true )
 ImperialPageSkin . equipment_frame ( self , "装备强化" , "天工锻造  ·  淬炼装备潜能" , "强化装备" )
 nodes [ 32 ] = ImperialPageSkin . button ( self , "×" , Rect2 ( 1163 , 52 , 46 , 42 ) , func ( ) : closed . emit ( ) )
 currency_caption = ImperialPageSkin . label ( self , "" , Rect2 ( 807 , 65 , 343 , 34 ) , 20 , ImperialPageSkin . GOLD )
 nodes [ 30 ] = ImperialPageSkin . button ( self , "整理" , Rect2 ( 1012 , 522 , 178 , 32 ) , func ( ) : action_requested . emit ( "sort" , category ) )
 nodes [ 28 ] = ImperialPageSkin . button ( self , "开始强化" , Rect2 ( 636 , 616 , 552 , 48 ) , strengthen_selected , true )
 nodes [ 46 ] = ImperialPageSkin . label ( self , "尚未选择装备" , Rect2 ( 80 , 422 , 216 , 30 ) , 22 , ImperialPageSkin . GOLD , true )
 nodes [ 46 ] . clip_text = true
 nodes [ 46 ] . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
 level_caption = ImperialPageSkin . label ( self , "从右侧物品栏选择" , Rect2 ( 84 , 455 , 208 , 22 ) , 17 , ImperialPageSkin . MUTED , true )
 ImperialPageSkin . section ( self , "强化预览" , Rect2 ( 332 , 183 , 538 , 31 ) )
 ImperialPageSkin . panel ( self , Rect2 ( 330 , 225 , 542 , 132 ) )
 ImperialPageSkin . label ( self , "根据强化品质获得属性提升" , Rect2 ( 350 , 324 , 500 , 24 ) , 16 , ImperialPageSkin . MUTED )
 ImperialPageSkin . section ( self , "强化材料" , Rect2 ( 332 , 372 , 538 , 31 ) )
 for index in 3 :
  var x = 330 + 184 * index
  ImperialPageSkin . panel ( self , Rect2 ( x , 419 , 174 , 137 ) )
  var material_name = ImperialPageSkin . label ( self , str ( library . row ( 1 , 3 + index ) . values [ 0 ] ) , Rect2 ( x + 72 , 434 , 91 , 45 ) , 17 , ImperialPageSkin . GOLD )
  material_name . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
  required_labels . append ( ImperialPageSkin . label ( self , "" , Rect2 ( x + 14 , 492 , 146 , 26 ) , 18 ) )
  owned_labels . append ( ImperialPageSkin . label ( self , "" , Rect2 ( x + 14 , 523 , 146 , 24 ) , 16 , ImperialPageSkin . MUTED ) )
  material_hints . append ( ImperialPageSkin . label ( self , "选择装备后显示" , Rect2 ( x + 14 , 498 , 146 , 44 ) , 16 , ImperialPageSkin . MUTED ) )
 lucky_caption = ImperialPageSkin . label ( self , "未使用幸运符" , Rect2 ( 155 , 587 , 272 , 28 ) , 18 , ImperialPageSkin . GOLD )
 lucky_hint = ImperialPageSkin . label ( self , "在右侧幸运符页签选择" , Rect2 ( 155 , 621 , 255 , 42 ) , 16 , ImperialPageSkin . MUTED )
 lucky_hint . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 ImperialPageSkin . label ( self , "消耗铜钱" , Rect2 ( 447 , 588 , 160 , 24 ) , 17 , ImperialPageSkin . MUTED )
 nodes [ 11 ] = ImperialPageSkin . label ( self , "" , Rect2 ( 447 , 616 , 160 , 35 ) , 25 , ImperialPageSkin . GOLD )
 strengthen_hint = ImperialPageSkin . label ( self , "请选择装备" , Rect2 ( 636 , 586 , 552 , 27 ) , 17 , ImperialPageSkin . GOLD , true )
 side . configure ( library , 89 )
 add_child ( side )
 ImperialPageSkin . equipment_navigation ( side , "strengthen" , func ( page : String ) : page_requested . emit ( page ) )
 slots . mouse_filter = Control . MOUSE_FILTER_IGNORE
 slots . z_index = 25
 add_child ( slots )
 for id in [ 38 , 39 , 40 , 41 ] :
  var effect = image ( id )
  effect . position = block ( 26 ) . get_center ( ) - effect . size * 0.5
  effect . art . scale = Vector2 ( 0.65 , 0.65 )
  effect . z_index = 90
  effect . hide ( )
 for index in 15 :
  var star = LegacyActor . new ( )
  star . configure ( library , int ( library . row ( 0 , 0 ) . values [ 18 ] [ 0 ] ) )
  star . show_sequence ( 10 , 0 )
  star . scale = Vector2 ( 0.6 , 0.6 )
  star . z_index = 50
  star . hide ( )
  add_child ( star )
  stars . append ( star )
 result_star . configure ( library , int ( library . row ( 0 , 0 ) . values [ 18 ] [ 0 ] ) )
 result_star . z_index = 91
 result_star . hide ( )
 add_child ( result_star )
 wiki . position = Vector2 ( 350 , 236 )
 wiki . size = Vector2 ( 500 , 82 )
 wiki . mouse_filter = Control . MOUSE_FILTER_IGNORE
 wiki . z_index = 20
 add_child ( wiki )
 scroll . position = block ( 2 ) . position
 scroll . size = block ( 2 ) . size
 scroll . z_index = 25
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 add_child ( scroll )
 grid . mouse_filter = Control . MOUSE_FILTER_PASS
 scroll . add_child ( grid )
 tabs = ImperialPageSkin . equipment_tabs ( self , [ "装备" , "幸运符" ] , select_category )
 animation_gate . size = size
 animation_gate . z_index = 400
 animation_gate . mouse_filter = Control . MOUSE_FILTER_STOP
 animation_gate . hide ( )
 add_child ( animation_gate )
 refresh ( state )
func refresh ( state : Dictionary ) -> void :
 profile = state
 currency_caption . text = "铜钱 %d   ·   元宝 %d" % [ int ( state . coins ) , int ( state . ingots ) ]
 if equipment . instance ( selected_uid ) . is_empty ( ) : selected_uid = -1
 if int ( profile . inventory . get ( "1:%d" % lucky_id , 0 ) ) < 1 : lucky_id = -1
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
   if int ( entry . table ) == 1 and int ( library . row ( 1 , int ( entry . item ) ) . values [ 6 ] ) == 5 : entries . append ( entry )
 _clear ( grid )
 cells . clear ( )
 var step = Vector2 ( block ( 18 ) . position . x - block ( 13 ) . position . x , block ( 15 ) . position . y - block ( 13 ) . position . y )
 var rows = maxi ( ceili ( InventoryService . capacity ( library , profile , category ) / 3.0 ) , ceili ( entries . size ( ) / 3.0 ) )
 grid . custom_minimum_size = Vector2 ( block ( 2 ) . size . x , 5 + rows * step . y )
 var count = rows * 3 if category == 0 else entries . size ( )
 for index in count :
  var point = block ( 13 ) . position - block ( 2 ) . position + Vector2 ( ( index % 3 ) * step . x , ( index / 3 ) * step . y )
  var entry = entries [ index ] if index < entries . size ( ) else { }
  cells . append ( _cell ( entry , point , grid , 35 , true ) )
 if reset_scroll : scroll . scroll_vertical = 0
func show_detail ( entry : Dictionary ) -> void :
 if busy : return
 _close_detail ( )
 var actions : Array = [ ]
 if int ( entry . table ) == 2 :
  if int ( entry . uid ) == selected_uid : actions = [ [ 67 , "remove_equipment" ] ]
  elif equipment . strengthen_quote ( int ( entry . uid ) ) . ok : actions = [ [ 73 , "add_equipment" ] ]
 elif int ( entry . table ) == 1 and int ( library . row ( 1 , int ( entry . item ) ) . values [ 6 ] ) == 5 :
  actions = [ [ 67 , "remove_lucky" ] ] if int ( entry . item ) == lucky_id else [ [ 73 , "add_lucky" ] ]
 details = LegacyItemDetail . new ( )
 details . open ( library , entry , profile , equipment , true , actions )
 add_child ( details )
 details . closed . connect ( _close_detail )
 details . operation_requested . connect ( _apply_selection )
func _apply_selection ( operation : String , entry : Dictionary ) -> void :
 if busy : return
 match operation :
  "add_equipment" : selected_uid = int ( entry . uid )
  "remove_equipment" : selected_uid = -1
  "add_lucky" : lucky_id = int ( entry . item )
  "remove_lucky" : lucky_id = -1
 _close_detail ( )
 refresh ( equipment . saves . state )
func _close_detail ( ) -> void :
 if is_instance_valid ( details ) :
  remove_child ( details )
  details . queue_free ( )
 details = null
func _refresh_left ( ) -> void :
 _clear ( slots )
 left_cells . clear ( )
 for label_node in owned_labels + required_labels : label_node . hide ( )
 for id in [ 38 , 39 , 40 , 41 ] : nodes [ id ] . hide ( )
 for star in stars : star . hide ( )
 _clear ( wiki )
 var item = equipment . instance ( selected_uid )
 var entry = { "table" : 2 , "item" : int ( item . id ) , "uid" : selected_uid , "quantity" : 1 } if not item . is_empty ( ) else { }
 left_cells [ 26 ] = _cell ( entry , block ( 26 ) . position , slots , 26 , false , "选择装备" )
 quote = equipment . strengthen_quote ( selected_uid ) if not item . is_empty ( ) else { }
 nodes [ 46 ] . text = "尚未选择装备"
 nodes [ 11 ] . text = ""
 level_caption . text = "从右侧物品栏选择"
 strengthen_hint . text = "请选择装备"
 nodes [ 28 ] . disabled = not quote . get ( "ok" , false )
 for index in 3 :
  var id : int = [ 24 , 23 , 25 ] [ index ]
  var required = int ( quote . materials [ index ] ) if quote . get ( "ok" , false ) else 0
  left_cells [ id ] = _cell ( { "table" : 1 , "item" : 3 + index , "quantity" : 1 } , block ( id ) . position , slots , id , false )
  material_hints [ index ] . text = "选择装备后显示" if item . is_empty ( ) else "本次不消耗"
  material_hints [ index ] . visible = required == 0
  if required > 0 :
   var owned = int ( profile . inventory . get ( "1:%d" % ( 3 + index ) , 0 ) )
   var color = Color ( "afd7b0" ) if owned >= required else Color ( "f28f88" )
   owned_labels [ index ] . text = "拥有 %d" % owned
   required_labels [ index ] . text = "消耗 %d" % required
   for label_node in [ owned_labels [ index ] , required_labels [ index ] ] :
    label_node . add_theme_color_override ( "font_color" , color )
    label_node . show ( )
 var lucky = { "table" : 1 , "item" : lucky_id , "quantity" : 1 } if lucky_id >= 0 and not item . is_empty ( ) else { }
 left_cells [ 27 ] = _cell ( lucky , block ( 27 ) . position , slots , 27 , false , "+" )
 lucky_caption . text = str ( library . row ( 1 , lucky_id ) . values [ 0 ] ) if not lucky . is_empty ( ) else "未使用幸运符"
 lucky_hint . text = "本次使用 1 张 · 点击符咒可取下" if not lucky . is_empty ( ) else "在右侧幸运符页签选择"
 _wiki_line ( strings . GT_STRENGEFFECT , 20 , ImperialPageSkin . GOLD , Vector2 . ZERO )
 if item . is_empty ( ) :
  _wiki_line ( "选择装备后查看属性提升" , 20 , ImperialPageSkin . MUTED , Vector2 ( 0 , 42 ) )
  return
 var values : Array = library . row ( 2 , int ( item . id ) ) . values
 var qualities : Array = item . get ( "strengthen_qualities" , [ ] )
 nodes [ 46 ] . text = str ( values [ 0 ] ) + ( " +%d" % qualities . size ( ) if not qualities . is_empty ( ) else "" )
 var maximum = mini ( 15 , int ( values [ 34 ] ) )
 level_caption . text = "强化进度 %d / %d" % [ qualities . size ( ) , maximum ]
 var columns = ceili ( maximum / 2.0 )
 var spacing = minf ( 32.0 , 168.0 / maxi ( 1 , columns - 1 ) )
 for index in maximum :
  stars [ index ] . show_sequence ( [ 12 , 7 , 8 , 9 ] [ int ( qualities [ index ] ) ] if index < qualities . size ( ) else 10 , 0 )
  var row = index / columns
  var count = mini ( columns , maximum - row * columns )
  stars [ index ] . position = Vector2 ( 188 + ( index % columns - ( count - 1 ) * 0.5 ) * spacing , 488 + row * 20 )
  stars [ index ] . show ( )
 if not quote . get ( "ok" , false ) :
  strengthen_hint . text = "已达到强化上限"
  _wiki_line ( strings . GT_STRENGGRADEMAX , 20 , ImperialPageSkin . INK , Vector2 ( 0 , 42 ) )
  return
 strengthen_hint . text = "本次强化：+%d → +%d" % [ qualities . size ( ) , qualities . size ( ) + 1 ]
 nodes [ 11 ] . text = str ( int ( quote . coins ) )
 var stat = "attack" if int ( values [ 11 ] ) == 0 else "defense"
 var base = int ( item . get ( "base_stats" , item . stats ) . get ( stat , 0 ) )
 var normal = _wiki_line ( strings . GT_ATTACK if stat == "attack" else strings . GT_DEFENCE , 22 , ImperialPageSkin . INK , Vector2 ( 0 , 42 ) )
 normal . text += strings . GT_PLUS + str ( base )
 var low = EquipmentRules . strengthen_gain ( base , quote . config , 3 )
 var high = EquipmentRules . strengthen_gain ( base , quote . config , 0 )
 _wiki_line ( "+%d~+%d" % [ low , high ] , 22 , Color ( "afd7b0" ) , Vector2 ( 260 , 42 ) )
func _wiki_line ( value : String , font_size : int , color : Color , point : Vector2 ) -> Label :
 return ImperialPageSkin . label ( wiki , value , Rect2 ( point , Vector2 ( minf ( 240 , wiki . size . x - point . x ) , 34 ) ) , font_size , color )
func _cell ( entry : Dictionary , point : Vector2 , parent : Control , widget_id : int , in_grid : bool , placeholder : String = "" ) -> LegacyUIButton :
 var cell = LegacyUIButton . new ( )
 var data : Dictionary = widgets [ widget_id ] . duplicate ( )
 if in_grid :
  data . animation = 10
  data . action = 19
 var quality = item_quality ( int ( entry . table ) , int ( entry . item ) ) if in_grid and not entry . is_empty ( ) else 0
 cell . configure ( library , data , false , quality )
 ImperialPageSkin . item_slot ( cell , not in_grid and widget_id == 26 )
 cell . position = point
 cell . feedback = false
 cell . z_index = 0
 cell . mouse_filter = Control . MOUSE_FILTER_PASS
 parent . add_child ( cell )
 if entry . is_empty ( ) :
  if not placeholder . is_empty ( ) :
   ImperialPageSkin . label ( cell , placeholder , Rect2 ( Vector2 . ZERO , cell . size ) , 20 , ImperialPageSkin . MUTED , true ) . z_index = 1
   LegacyFeedback . connect_button ( cell )
   cell . pressed . connect ( func ( ) : select_category ( 0 if widget_id == 26 else 1 ) )
  return cell
 LegacyFeedback . connect_button ( cell )
 cell . pressed . connect ( func ( ) : show_detail ( entry ) )
 var icon = item_icon ( int ( entry . table ) , int ( entry . item ) , cell . size * 0.5 , cell )
 if icon != null :
  icon . z_index = 1
  if not in_grid : icon . scale *= 1.25 if widget_id == 26 else 0.65
 if in_grid :
  if quality in [ 4 , 5 , 6 , 7 ] : _badge ( 55 if quality == 4 else 56 , cell , true , 2 )
  if int ( entry . table ) == 2 and equipment . is_equipped ( int ( entry . uid ) ) : _badge ( 59 , cell , false , 4 )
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
func strengthen_selected ( ) -> void :
 if busy or selected_uid < 0 : return
 _close_detail ( )
 var use_lucky_effect = lucky_id >= 0
 var result = equipment . strengthen ( selected_uid , lucky_id , int ( quote . get ( "level" , -1 ) ) , -1 , operation_checkpoint )
 if not result . ok :
  message_requested . emit ( result . message )
  return
 busy = true
 animation_gate . show ( )
 profile_changed . emit ( )
 var effect_id = 41
 if int ( quote . materials [ 1 ] ) > 0 : effect_id = 38
 if int ( quote . materials [ 2 ] ) > 0 : effect_id = 39
 if use_lucky_effect : effect_id = 40
 var effect : LegacyUIButton = nodes [ effect_id ]
 effect . show ( )
 effect . animated = true
 effect . art . play ( effect . normal_action , false , true )
 sound_requested . emit ( LegacyFeedback . LEVEL_UP )
 result_star . show_sequence ( [ 12 , 7 , 8 , 9 ] [ int ( result . quality ) ] , 0 )
 result_star . position = stars [ int ( result . level ) - 1 ] . position
 result_star . scale = Vector2 . ONE
 result_star . show ( )
 var animation = create_tween ( )
 animation . tween_property ( result_star , "scale" , Vector2 ( 8 , 8 ) , 0.05 )
 animation . tween_property ( result_star , "scale" , Vector2 . ONE , 0.2 )
 animation . tween_property ( result_star , "scale" , Vector2 ( 2 , 2 ) , 0.05 )
 animation . tween_property ( result_star , "scale" , Vector2 . ONE , 0.05 )
 animation . tween_callback ( func ( ) :
  sound_requested . emit ( LegacyFeedback . IMPACT )
  effect . hide ( )
  effect . animated = false
  effect . art . show_sequence ( effect . normal_action , 0 )
  result_star . hide ( )
  busy = false
  animation_gate . hide ( )
  refresh ( equipment . saves . state ) )
 print ( "DSXY_STRENGTHEN " + JSON . stringify ( { "uid" : selected_uid , "level" : result . level , "quality" : result . quality , "gain" : result . gain , "revision" : equipment . saves . revision } ) )
func _clear ( parent : Node ) -> void :
 for child in parent . get_children ( ) :
  parent . remove_child ( child )
  child . queue_free ( )
