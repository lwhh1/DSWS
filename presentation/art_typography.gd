class_name ArtTypography
extends RefCounted
const FONT = preload ( "res://assets/ui_art/typography/MaShanZheng-Regular.ttf" )
const GILT = preload ( "res://presentation/art_typography.gdshader" )
const HEADER_RAIL = preload ( "res://assets/ui_art/header-rail.png" )
const TOWN_CAPTIONS = {
 24 : [ "商城" , [ 3 ] ] , 25 : [ "招财" , [ 1 ] ] , 26 : [ "强化" , [ 1 ] ] , 27 : [ "斗神" , [ 1 , 2 ] ] ,
 30 : [ "技能" , [ 1 ] ] , 32 : [ "奖励" , [ 1 ] ] , 33 : [ "斗魂" , [ 1 ] ] , 37 : [ "任务" , [ 1 ] ] ,
 39 : [ "背包" , [ 1 ] ] , 65 : [ "系统" , [ 1 ] ] , 69 : [ "百纳袋" , [ 1 ] ] , 70 : [ "仓库" , [ 1 ] ] ,
 71 : [ "聚宝" , [ 3 ] ] , 83 : [ "签到" , [ 1 ] ] , 85 : [ "公告" , [ 1 , 2 ] ]
}
const MAP_CAPTIONS = { 5 : [ "铜钱礼包" , [ 1 ] ] , 8 : [ "商城" , [ 3 ] ] , 9 : [ "奖励" , [ 1 ] ] , 13 : [ "任务" , [ 1 ] ] , 14 : [ "系统" , [ 1 ] ] }
const ACTION_CAPTIONS = {
 11 : { 2 : [ "培养" , [ 1 ] ] , 4 : [ "出战" , [ 1 , 2 ] ] , 5 : [ "合成" , [ 1 ] ] , 31 : [ "解锁" , [ 1 ] ] , 32 : [ "收回" , [ 1 , 2 ] ] } ,
 13 : { 16 : [ "确认" , [ 1 ] ] } , 29 : { 14 : [ "升级" , [ 1 ] ] , 29 : [ "进化" , [ 1 ] ] } ,
 39 : { 18 : [ "领取" , [ 1 ] ] , 19 : [ "领取" , [ 1 ] ] , 20 : [ "已领取" , [ 1 ] ] } ,
 47 : { 6 : [ "确认" , [ 1 ] ] } , 48 : { 24 : [ "确认" , [ 1 ] ] }
}
static func decorate_form_image ( button : LegacyUIButton , form : int , widget : int ) -> void :
 var captions : Dictionary = TOWN_CAPTIONS if form == 31 else MAP_CAPTIONS if form == 34 else { }
 if captions . has ( widget ) :
  var spec : Array = captions [ widget ]
  replace_caption ( button , spec [ 0 ] , spec [ 1 ] , 30 , Rect2 ( 0 , button . size . y - 40 , button . size . x , 40 ) )
 elif form == 23 and widget in [ 6 , 7 ] :
  replace_caption ( button , "主线任务" if widget == 6 else "支线任务" , [ 1 , 2 ] , 23 , Rect2 ( 2 , 2 , button . size . x - 4 , button . size . y - 4 ) )
 elif form == 39 and widget in [ 6 , 7 , 8 ] :
  var text = { 6 : "升级有奖" , 7 : "进度奖励" , 8 : "成就奖励" } [ widget ]
  replace_caption ( button , text , [ 1 ] , 28 , Rect2 ( 0 , button . size . y - 39 , button . size . x , 39 ) )
 elif form == 45 and widget == 1 :
  _frame_title ( button , "聚宝" , [ 18 , 19 , 20 ] )
  replace_caption ( button , "金钱聚宝" , [ 32 ] , 28 , Rect2 ( 128 , 64 , 264 , 43 ) )
  replace_caption ( button , "元宝聚宝" , [ 29 ] , 28 , Rect2 ( 544 , 64 , 264 , 43 ) )
 elif form == 45 and widget in [ 2 , 3 , 4 , 6 ] :
  replace_caption ( button , "聚一次" if widget in [ 2 , 4 ] else "聚十次" , [ 1 ] , 28 , Rect2 ( 13 , 6 , 103 , 40 ) )
 elif form in [ 47 , 48 ] and widget == 1 :
  replace_caption ( button , "聚宝奖励" , [ 17 ] , 32 , Rect2 ( ( button . size . x - 320 ) * 0.5 , 16 , 320 , 48 ) )
 elif form == 47 and widget in [ 4 , 5 ] or form == 48 and widget in [ 22 , 23 ] :
  replace_caption ( button , "再聚一次" if form == 47 else "再聚十次" , [ 1 ] , 26 , Rect2 ( 8 , 6 , 126 , 40 ) )
 elif form == 59 and widget == 1 :
  _frame_title ( button , "操作说明" , [ 26 , 32 , 33 ] )
 elif form == 29 and widget == 1 :
  _frame_title ( button , "斗魂培养" , [ 16 , 17 ] )
  for section in [ [ 30 , "斗魂属性" ] , [ 29 , "斗魂技能" ] , [ 31 , "斗魂效果" ] ] :
   var caption = replace_caption ( button , section [ 1 ] , [ section [ 0 ] ] , 27 )
   caption . position . x = 371
   caption . size . x = 180
   caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
 elif form == 13 and widget == 1 :
  replace_caption ( button , "斗魂进化" , [ 23 ] , 32 , Rect2 ( 32 , 12 , button . size . x - 64 , 49 ) )
 elif form == 1 and widget == 3 :
  replace_caption ( button , "选择角色" , [ 4 ] , 34 , Rect2 ( 60 , 3 , button . size . x - 120 , button . size . y - 6 ) )
 elif form == 1 and widget == 13 :
  replace_caption ( button , "开始\n游戏" , [ 3 ] , 33 , Rect2 ( 58 , 52 , 95 , 98 ) )
 elif ACTION_CAPTIONS . has ( form ) and ACTION_CAPTIONS [ form ] . has ( widget ) :
  var spec : Array = ACTION_CAPTIONS [ form ] [ widget ]
  var caption = replace_caption ( button , spec [ 0 ] , spec [ 1 ] , 30 , Rect2 ( 8 , 5 , button . size . x - 16 , button . size . y - 10 ) )
  if form == 39 and widget == 19 : caption . modulate = Color ( "8c9bad" )
static func _frame_title ( button : LegacyUIButton , text : String , hidden : PackedInt32Array ) -> void :
 var area = Rect2 ( ( button . size . x - 342 ) * 0.5 , 18 , 342 , 55 )
 var rail = TextureRect . new ( )
 rail . texture = HEADER_RAIL
 rail . expand_mode = TextureRect . EXPAND_IGNORE_SIZE
 rail . stretch_mode = TextureRect . STRETCH_SCALE
 rail . position = area . position
 rail . size = area . size
 rail . mouse_filter = Control . MOUSE_FILTER_IGNORE
 rail . z_index = 1
 button . add_child ( rail )
 replace_caption ( button , text , hidden , 32 , area ) . z_index = 2
static func replace_caption ( button : LegacyUIButton , text : String , hidden : PackedInt32Array , preferred : int , area : Rect2 = Rect2 ( ) ) -> Label :
 if area . size == Vector2 . ZERO :
  var commands = button . art . _frame_commands ( )
  for index in hidden :
   if index < 0 or index >= commands . size ( ) : continue
   var command : Array = commands [ index ]
   var dimensions : Vector2 = command [ 4 ] if command . size ( ) > 4 else command [ 1 ] . size
   var part : Rect2 = command [ 2 ] * ( command [ 5 ] if command . size ( ) > 5 else Rect2 ( - dimensions * 0.5 , dimensions ) )
   area = part if area . size == Vector2 . ZERO else area . merge ( part )
  area . position += button . art . position
  area = area . grow_individual ( 4 , 6 , 4 , 6 )
 var hidden_parts = button . art . hidden_ui_parts . duplicate ( )
 for index in hidden :
  if not index in hidden_parts : hidden_parts . append ( index )
 button . art . hide_ui_parts ( hidden_parts )
 var caption = Label . new ( )
 caption . name = "ArtCaption"
 caption . text = text
 caption . position = area . position
 caption . size = area . size
 caption . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 caption . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 caption . mouse_filter = Control . MOUSE_FILTER_IGNORE
 caption . z_index = 1
 button . add_child ( caption , true )
 heading ( caption , preferred )
 return caption
static func heading ( title : Label , preferred : int = -1 ) -> Label :
 if preferred < 0 : preferred = title . get_theme_font_size ( "font_size" )
 title . set_meta ( "art_title" , true )
 title . set_meta ( "art_font_size" , preferred )
 title . clip_text = true
 title . add_theme_font_override ( "font" , FONT )
 title . add_theme_color_override ( "font_color" , Color . WHITE )
 title . add_theme_color_override ( "font_outline_color" , Color ( "302014" ) )
 title . add_theme_constant_override ( "outline_size" , 2 if preferred >= 28 else 1 )
 title . add_theme_color_override ( "font_shadow_color" , Color ( "070c14" ) )
 title . add_theme_constant_override ( "shadow_offset_x" , 1 )
 title . add_theme_constant_override ( "shadow_offset_y" , 2 )
 title . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR
 var finish = ShaderMaterial . new ( )
 finish . shader = GILT
 title . material = finish
 var fit = _fit_heading . bind ( title )
 if not title . resized . is_connected ( fit ) : title . resized . connect ( fit )
 if not title . minimum_size_changed . is_connected ( fit ) : title . minimum_size_changed . connect ( fit )
 _fit_heading ( title )
 return title
static func _fit_heading ( title : Label ) -> void :
 if not is_instance_valid ( title ) or title . get_meta ( "art_fitting" , false ) : return
 title . set_meta ( "art_fitting" , true )
 var pixels = int ( title . get_meta ( "art_font_size" , 32 ) )
 var available = title . size - Vector2 ( 8 , 5 )
 while pixels > 14 and ( FONT . get_multiline_string_size ( title . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , pixels ) . x > available . x or FONT . get_multiline_string_size ( title . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , pixels ) . y > available . y ) : pixels -= 1
 if title . get_theme_font_size ( "font_size" ) != pixels : title . add_theme_font_size_override ( "font_size" , pixels )
 ( title . material as ShaderMaterial ) . set_shader_parameter ( "label_height" , maxf ( 1.0 , title . size . y ) )
 title . set_meta ( "art_fitting" , false )
static func menu ( button : Button , preferred : int = -1 ) -> Button :
 if not _has_chinese ( button . text ) : return button
 if preferred < 0 : preferred = button . get_theme_font_size ( "font_size" )
 button . set_meta ( "art_menu" , true )
 button . set_meta ( "art_font_size" , preferred )
 button . clip_text = true
 button . add_theme_font_override ( "font" , FONT )
 button . add_theme_color_override ( "font_outline_color" , Color ( "15202b" ) )
 button . add_theme_constant_override ( "outline_size" , 0 )
 var fit = _fit_menu . bind ( button )
 if not button . resized . is_connected ( fit ) : button . resized . connect ( fit )
 if not button . minimum_size_changed . is_connected ( fit ) : button . minimum_size_changed . connect ( fit )
 _fit_menu ( button )
 return button
static func _has_chinese ( text : String ) -> bool :
 for index in text . length ( ) :
  if text . unicode_at ( index ) >= 13312 and text . unicode_at ( index ) <= 40959 : return true
 return false
static func _fit_menu ( button : Button ) -> void :
 if not is_instance_valid ( button ) or button . get_meta ( "art_fitting" , false ) : return
 button . set_meta ( "art_fitting" , true )
 var pixels = int ( button . get_meta ( "art_font_size" , 22 ) )
 var available = button . size - button . get_theme_stylebox ( "normal" ) . get_minimum_size ( ) - Vector2 ( 6 , 2 )
 while pixels > 14 and ( FONT . get_string_size ( button . text , HORIZONTAL_ALIGNMENT_LEFT , -1 , pixels ) . x > available . x or FONT . get_height ( pixels ) > available . y ) : pixels -= 1
 if button . get_theme_font_size ( "font_size" ) != pixels : button . add_theme_font_size_override ( "font_size" , pixels )
 button . set_meta ( "art_fitting" , false )
