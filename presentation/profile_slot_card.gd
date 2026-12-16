class_name ProfileSlotCard
extends Button
var number : Label
var heading : Label
var details : Label
var stamp : Label
var badge : Label
var _signature : Array = [ ]
var slot_index : int = -1
func _ready ( ) -> void :
 theme = ProfilePageSkin . theme ( )
 mouse_filter = Control . MOUSE_FILTER_PASS
 focus_mode = Control . FOCUS_NONE
 for state in [ "normal" , "pressed" , "disabled" ] : add_theme_stylebox_override ( state , ProfilePageSkin . record ( false ) )
 add_theme_stylebox_override ( "hover" , ProfilePageSkin . record ( true ) )
 number = ProfilePageSkin . label ( self , "" , Rect2 ( 14 , 10 , 48 , 88 ) , 28 , ProfilePageSkin . GOLD )
 number . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 heading = ProfilePageSkin . label ( self , "" , Rect2 ( 82 , 10 , 320 , 30 ) , 22 )
 details = ProfilePageSkin . label ( self , "" , Rect2 ( 82 , 42 , 400 , 28 ) , 18 )
 stamp = ProfilePageSkin . label ( self , "" , Rect2 ( 82 , 73 , 400 , 24 ) , 15 , ProfilePageSkin . MUTED )
 badge = ProfilePageSkin . label ( self , "已选择" , Rect2 ( 420 , 13 , 80 , 25 ) , 15 , ProfilePageSkin . GOLD )
 for node in [ heading , details , stamp ] :
  node . clip_text = true
  node . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
 resized . connect ( _layout )
 _layout ( )
func _layout ( ) -> void :
 if not is_instance_valid ( badge ) : return
 badge . position . x = size . x - 90
 heading . size . x = maxf ( 40 , size . x - 184 )
 details . size . x = maxf ( 40 , size . x - 106 )
 stamp . size . x = details . size . x
func show_slot ( index : int , store : SaveStore , is_selected : bool ) -> void :
 slot_index = index
 number . text = str ( index + 1 )
 badge . visible = is_selected
 add_theme_stylebox_override ( "normal" , ProfilePageSkin . record ( is_selected ) )
 heading . modulate = ProfilePageSkin . GOLD if is_selected else Color . WHITE
 var signature = [ index , store . get_instance_id ( ) , store . revision , store . last_error ]
 if signature == _signature : return
 _signature = signature
 if store . state . is_empty ( ) :
  heading . text = "空存档" if store . last_error . is_empty ( ) else "存档待恢复"
  details . text = "尚未创建角色" if store . last_error . is_empty ( ) else "读取失败，原文件已保留"
  stamp . text = "选择此格后，可创建角色或导入存档" if store . last_error . is_empty ( ) else "可在其他空格导入有效存档"
  return
 var role : String = SaveTransfer . HERO_NAMES [ int ( store . state . hero ) ]
 heading . text = str ( store . state . get ( "hero_name" , role ) )
 details . text = "%s · %d级    铜钱 %d · 元宝 %d" % [ role , int ( store . state . level ) , int ( store . state . coins ) , int ( store . state . ingots ) ]
 var modified : int = 0
 for generation in 2 :
  var path = store . directory + "/save_%d.json" % generation
  if FileAccess . file_exists ( path ) : modified = maxi ( modified , FileAccess . get_modified_time ( path ) )
 var local_time = modified + int ( Time . get_time_zone_from_system ( ) . bias ) * 60
 stamp . text = "最后保存  " + Time . get_datetime_string_from_unix_time ( local_time ) . replace ( "T" , " " ) if modified > 0 else "角色已保存"
