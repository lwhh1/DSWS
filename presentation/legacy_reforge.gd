class_name LegacyReforge
extends LegacyStrengthen
var confirmation : LegacyConfirmation
var preview_values : Array [ Label ] = [ ]
var gem_slots = Control . new ( )
var gem_caption : Label
var preservation : Label
var result_hint : Label
func open ( content : LegacyLibrary , state : Dictionary , service : EquipmentService ) -> void :
 wiki . free ( )
 animation_gate . free ( )
 result_star . free ( )
 configure ( content , 3 )
 equipment = service
 profile = state
 strings = library . read_json ( "ui/strings.json" )
 inventory_widgets = library . read_json ( "ui/forms.json" ) . forms [ 10 ] . widgets
 ImperialPageSkin . inventory_geometry ( self )
 widgets [ 26 ] . merge ( { "x" : 123 , "y" : 280 , "width" : 128 , "height" : 128 } , true )
 ImperialPageSkin . equipment_frame ( self , "装备重铸" , "返璞归真  ·  保留词条，再铸神兵" , "重铸装备" )
 nodes [ 32 ] = ImperialPageSkin . button ( self , "×" , Rect2 ( 1163 , 52 , 46 , 42 ) , func ( ) : closed . emit ( ) )
 currency_caption = ImperialPageSkin . label ( self , "" , Rect2 ( 807 , 65 , 343 , 34 ) , 20 , ImperialPageSkin . GOLD )
 nodes [ 30 ] = ImperialPageSkin . button ( self , "整理" , Rect2 ( 1012 , 522 , 178 , 32 ) , func ( ) : action_requested . emit ( "sort" , 0 ) )
 nodes [ 28 ] = ImperialPageSkin . button ( self , "开始重铸" , Rect2 ( 906 , 616 , 280 , 48 ) , reforge_selected , true )
 nodes [ 46 ] = ImperialPageSkin . label ( self , "尚未选择装备" , Rect2 ( 80 , 422 , 216 , 30 ) , 22 , ImperialPageSkin . GOLD , true )
 nodes [ 46 ] . clip_text = true
 nodes [ 46 ] . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
 level_caption = ImperialPageSkin . label ( self , "从右侧物品栏选择" , Rect2 ( 84 , 455 , 208 , 22 ) , 17 , ImperialPageSkin . MUTED , true )
 ImperialPageSkin . section ( self , "重铸预览" , Rect2 ( 332 , 183 , 538 , 31 ) )
 ImperialPageSkin . panel ( self , Rect2 ( 330 , 225 , 542 , 131 ) )
 for index in 3 :
  ImperialPageSkin . label ( self , [ "属性" , "当前" , "重铸后" ] [ index ] , Rect2 ( 350 + index * 170 , 236 , 154 , 25 ) , 17 , ImperialPageSkin . MUTED , index > 0 )
  for row in 2 :
   preview_values . append ( ImperialPageSkin . label ( self , "—" , Rect2 ( 350 + index * 170 , 274 + row * 36 , 154 , 28 ) , 21 , ImperialPageSkin . GOLD if index == 2 else ImperialPageSkin . INK , index > 0 ) )
 ImperialPageSkin . rule ( self , Rect2 ( 350 , 267 , 502 , 1 ) )
 ImperialPageSkin . section ( self , "宝石返还" , Rect2 ( 332 , 373 , 538 , 31 ) )
 gem_caption = ImperialPageSkin . label ( self , "" , Rect2 ( 530 , 375 , 338 , 28 ) , 17 , ImperialPageSkin . MUTED )
 gem_caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 gem_slots . mouse_filter = Control . MOUSE_FILTER_IGNORE
 gem_slots . z_index = 25
 add_child ( gem_slots )
 preservation = ImperialPageSkin . label ( self , "词条不变 · 已开孔位保留 · 基础数值不重抽" , Rect2 ( 341 , 525 , 530 , 28 ) , 17 , ImperialPageSkin . MUTED , true )
 ImperialPageSkin . title ( self , "重铸不返还强化消耗" , Rect2 ( 96 , 588 , 760 , 29 ) , 23 )
 ImperialPageSkin . label ( self , "已消耗的强化石、幸运符和铜钱不返还；本次重铸免费。" , Rect2 ( 96 , 627 , 760 , 27 ) , 18 , ImperialPageSkin . MUTED )
 result_hint = ImperialPageSkin . label ( self , "选择装备，查看重铸结果" , Rect2 ( 906 , 586 , 280 , 27 ) , 16 , ImperialPageSkin . GOLD , true )
 result_hint . clip_text = true
 strengthen_hint = ImperialPageSkin . label ( self , "" , Rect2 ( 685 , 133 , 512 , 32 ) , 17 , ImperialPageSkin . GOLD )
 strengthen_hint . horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
 side . configure ( library , 89 )
 add_child ( side )
 ImperialPageSkin . equipment_navigation ( side , "reforge" , func ( page : String ) : page_requested . emit ( page ) )
 slots . mouse_filter = Control . MOUSE_FILTER_IGNORE
 slots . z_index = 25
 add_child ( slots )
 for index in 15 :
  var star = LegacyActor . new ( )
  star . configure ( library , int ( library . row ( 0 , 0 ) . values [ 18 ] [ 0 ] ) )
  star . show_sequence ( 10 , 0 )
  star . scale = Vector2 . ONE * 0.6
  star . z_index = 50
  star . hide ( )
  add_child ( star )
  stars . append ( star )
 scroll . position = block ( 2 ) . position
 scroll . size = block ( 2 ) . size
 scroll . z_index = 25
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 scroll . vertical_scroll_mode = ScrollContainer . SCROLL_MODE_SHOW_NEVER
 add_child ( scroll )
 grid . mouse_filter = Control . MOUSE_FILTER_PASS
 scroll . add_child ( grid )
 tabs . append ( ImperialPageSkin . button ( self , "选择装备" , Rect2 ( 913 , 204 , 276 , 38 ) , func ( ) : select_category ( 0 ) , false , true ) )
 refresh ( state )
func show_detail ( entry : Dictionary ) -> void :
 if busy : return
 _close_detail ( )
 details = LegacyItemDetail . new ( )
 var actions = [ [ 67 , "remove_equipment" ] ] if int ( entry . uid ) == selected_uid else [ [ 73 , "add_equipment" ] ]
 details . open ( library , entry , profile , equipment , true , actions )
 add_child ( details )
 details . closed . connect ( _close_detail )
 details . operation_requested . connect ( _apply_selection )
func _refresh_left ( ) -> void :
 _clear ( slots )
 _clear ( gem_slots )
 left_cells . clear ( )
 for star in stars : star . hide ( )
 var item = equipment . instance ( selected_uid )
 var entry = { "table" : 2 , "item" : int ( item . id ) , "uid" : selected_uid , "quantity" : 1 } if not item . is_empty ( ) else { }
 left_cells [ 26 ] = _cell ( entry , block ( 26 ) . position , slots , 26 , false , "选择装备" )
 quote = equipment . reforge_quote ( selected_uid )
 nodes [ 28 ] . disabled = not quote . ok
 nodes [ 46 ] . text = "尚未选择装备"
 level_caption . text = "从右侧物品栏选择"
 strengthen_hint . text = "" if item . is_empty ( ) or quote . ok else str ( quote . message )
 result_hint . text = "选择装备，查看重铸结果" if item . is_empty ( ) else ( "免费重铸 · 强化消耗不退还" if quote . ok else "当前不可重铸" )
 for value in preview_values : value . text = "—"
 preview_values [ 0 ] . text = "强化等级"
 preview_values [ 1 ] . text = "强化属性"
 var mounted : Array = quote . get ( "gems" , [ ] )
 gem_caption . text = "已镶嵌 %d 颗 · 原数返还背包" % mounted . size ( )
 for index in 6 :
  var slot = Panel . new ( )
  slot . position = Vector2 ( 337 + index * 90 , 421 )
  slot . size = Vector2 ( 78 , 78 )
  slot . mouse_filter = Control . MOUSE_FILTER_IGNORE
  slot . add_theme_stylebox_override ( "panel" , ImperialPageSkin . style ( "slot" ) )
  gem_slots . add_child ( slot )
  if index < mounted . size ( ) :
   var id = int ( mounted [ index ] )
   var frame = LegacyActor . new ( )
   frame . configure ( library , 10 , true )
   frame . show_sequence ( 19 , item_quality ( 1 , id ) )
   frame . scale = Vector2 . ONE * 0.83
   frame . position = slot . size * 0.5
   slot . add_child ( frame )
   var icon = item_icon ( 1 , id , slot . size * 0.5 , slot )
   if icon != null :
    icon . scale *= 0.8
    icon . z_index = 1
   var data : Array = library . row ( 1 , id ) . values
   var kind = GemRules . COLUMNS . find_custom ( func ( column ) : return int ( data [ column ] ) > 0 )
   ImperialPageSkin . label ( slot , "%d级%s" % [ GemRules . level ( library , id ) , GemRules . NAMES [ maxi ( 0 , kind ) ] ] , Rect2 ( 0 , 80 , 78 , 23 ) , 16 , ImperialPageSkin . INK , true )
   ImperialPageSkin . label ( slot , "×1" , Rect2 ( 39 , 52 , 32 , 21 ) , 16 , ImperialPageSkin . GOLD , true )
  else : ImperialPageSkin . label ( slot , "—" , Rect2 ( Vector2 . ZERO , slot . size ) , 20 , ImperialPageSkin . MUTED , true )
 if item . is_empty ( ) : return
 var values : Array = library . row ( 2 , int ( item . id ) ) . values
 var qualities : Array = item . get ( "strengthen_qualities" , [ ] )
 nodes [ 46 ] . text = str ( values [ 0 ] ) + ( " +%d" % int ( item . level ) if int ( item . level ) > 0 else "" )
 level_caption . text = "当前强化 +%d · 重铸后无星" % int ( item . level )
 preview_values [ 2 ] . text = "+%d" % int ( item . level )
 preview_values [ 4 ] . text = "+0"
 var stat = "attack" if int ( values [ 11 ] ) == 0 else "defense"
 preview_values [ 1 ] . text = "装备攻击" if stat == "attack" else "装备防御"
 preview_values [ 3 ] . text = str ( int ( item . stats . get ( stat , 0 ) ) )
 preview_values [ 5 ] . text = str ( int ( item . get ( "base_stats" , item . stats ) . get ( stat , 0 ) ) )
 var maximum = mini ( 15 , int ( values [ 34 ] ) )
 var columns = ceili ( maximum / 2.0 )
 var spacing = minf ( 32 , 168.0 / maxi ( 1 , columns - 1 ) )
 for index in maximum :
  stars [ index ] . show_sequence ( [ 12 , 7 , 8 , 9 ] [ int ( qualities [ index ] ) ] if index < qualities . size ( ) else 10 , 0 )
  var row = index / columns
  var count = mini ( columns , maximum - row * columns )
  stars [ index ] . position = Vector2 ( 188 + ( index % columns - ( count - 1 ) * 0.5 ) * spacing , 488 + row * 20 )
  stars [ index ] . show ( )
func reforge_selected ( ) -> void :
 if busy or selected_uid < 0 : return
 _close_detail ( )
 var preview = equipment . reforge_quote ( selected_uid )
 if not preview . ok :
  message_requested . emit ( preview . message )
  return
 busy = true
 confirmation = LegacyConfirmation . new ( )
 confirmation . open_reforge ( library , str ( library . row ( 2 , int ( equipment . instance ( selected_uid ) . id ) ) . values [ 0 ] ) , int ( preview . level ) , preview . gems . size ( ) )
 add_child ( confirmation )
 confirmation . cancelled . connect ( func ( ) : busy = false )
 confirmation . confirmed . connect ( func ( ) :
  var result = equipment . reforge ( preview , operation_checkpoint )
  busy = false
  if result . ok :
   profile_changed . emit ( )
   sound_requested . emit ( LegacyFeedback . IMPACT )
  refresh ( equipment . saves . state )
  strengthen_hint . text = result . message
  if not result . ok : message_requested . emit ( result . message ) )
