class_name InventoryBatchDialog
extends Control
signal cancelled
signal confirmed ( plan : Dictionary )
var service : InventoryService
var location : String
var category : int
var operation : String
var qualities : Array = [ 0 , 1 ]
var quality_buttons : Array [ Button ] = [ ]
var plan : Dictionary = { }
var summary : Label
var rewards : Label
var note : Label
var accept_button : Button
var cancel_button : Button
var resolve_lesson : bool = false
func open ( inventory : InventoryService , source : String , tab : int , action : String , lesson : bool = false ) -> void :
 service = inventory
 location = source
 category = tab
 operation = action
 resolve_lesson = lesson
 size = Vector2 ( 1280 , 720 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 z_index = 600
 var shade = ColorRect . new ( )
 shade . color = Color ( 0.01 , 0.025 , 0.05 , 0.82 )
 shade . size = size
 shade . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( shade )
 var panel = Panel . new ( )
 panel . position = Vector2 ( 300 , 110 )
 panel . size = Vector2 ( 680 , 500 )
 panel . add_theme_stylebox_override ( "panel" , ProfilePageSkin . record ( true ) )
 panel . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( panel )
 var title = ProfilePageSkin . label ( self , "批量分解" if operation == "resolve" else "批量出售" , Rect2 ( 350 , 132 , 580 , 56 ) , 36 , ProfilePageSkin . GOLD )
 title . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 ArtTypography . heading ( title , 36 )
 var scope = "%s · %s · 当前分类全部页" % [ { "bag" : "背包" , "storage" : "仓库" , "pouch" : "百纳袋" } [ source ] , [ "装备" , "材料" , "道具" , "宝石" ] [ tab ] ]
 var label = ProfilePageSkin . label ( self , scope , Rect2 ( 340 , 190 , 600 , 32 ) , 19 , ProfilePageSkin . MUTED )
 label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 for index in InventoryService . QUALITY_NAMES . size ( ) :
  var button = ProfilePageSkin . button ( self , InventoryService . QUALITY_NAMES [ index ] , Rect2 ( 345 + ( index % 4 ) * 150 , 238 + ( index / 4 ) * 53 , 140 , 43 ) , func ( ) : _toggle ( index ) )
  button . toggle_mode = true
  button . button_pressed = qualities . has ( index )
  for state in [ "font_color" , "font_hover_color" , "font_pressed_color" ] :
   button . add_theme_color_override ( state , LegacySundryWiki . QUALITY_COLORS [ index ] . lightened ( 0.2 ) )
  quality_buttons . append ( button )
 summary = ProfilePageSkin . label ( self , "" , Rect2 ( 345 , 354 , 590 , 38 ) , 23 , ProfilePageSkin . GOLD )
 rewards = ProfilePageSkin . label ( self , "" , Rect2 ( 345 , 398 , 590 , 66 ) , 21 )
 rewards . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 note = ProfilePageSkin . label ( self , "" , Rect2 ( 345 , 470 , 590 , 43 ) , 17 , ProfilePageSkin . MUTED )
 note . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 cancel_button = ProfilePageSkin . button ( self , "取消" , Rect2 ( 365 , 535 , 220 , 48 ) , func ( ) : cancelled . emit ( ) )
 accept_button = ProfilePageSkin . button ( self , "确认分解" if operation == "resolve" else "确认出售" , Rect2 ( 695 , 535 , 220 , 48 ) , func ( ) : confirmed . emit ( plan ) )
 refresh ( )
func _toggle ( index : int ) -> void :
 if quality_buttons [ index ] . button_pressed : qualities . append ( index )
 else : qualities . erase ( index )
 refresh ( )
func refresh ( ) -> void :
 plan = service . batch_preview ( location , category , qualities , operation )
 if not plan . ok :
  summary . text = ""
  rewards . text = ""
  note . text = plan . message
  accept_button . disabled = true
  return
 for index in quality_buttons . size ( ) :
  quality_buttons [ index ] . text = ( "✓ " if qualities . has ( index ) else "□ " ) + InventoryService . QUALITY_NAMES [ index ]
 summary . text = "已选 %d 格，共 %d 件" % [ int ( plan . stacks ) , int ( plan . quantity ) ]
 var fragments : PackedStringArray = [ ]
 for reward in plan . rewards :
  var title = "铜钱" if reward . kind == "coins" else str ( service . content . row ( int ( reward . table ) , int ( reward . item ) ) . values [ 0 ] )
  fragments . append ( "%s × %d" % [ title , int ( reward . quantity ) ] )
 rewards . text = "可获得：" + ( "、" . join ( fragments ) if not fragments . is_empty ( ) else "无" )
 note . text = "自动跳过已穿戴、锁定及不支持此操作的物品（%d格）。" % int ( plan . skipped )
 accept_button . disabled = plan . targets . is_empty ( ) and not resolve_lesson
 if resolve_lesson : accept_button . text = "继续" if plan . targets . is_empty ( ) else "确认分解"
 print ( "DSXY_INVENTORY_BATCH " + JSON . stringify ( { "operation" : operation , "container" : location , "category" : category , "qualities" : qualities , "stacks" : plan . stacks , "quantity" : plan . quantity , "rewards" : plan . rewards , "revision" : plan . revision } ) )
