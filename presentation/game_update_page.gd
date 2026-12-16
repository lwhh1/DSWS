class_name GameUpdatePage
extends Control
signal confirmed
signal cancelled
var accept_button : Button
var cancel_button : Button
var message : Label
func open ( update : GameUpdates ) -> void :
 size = GameDisplay . DESIGN_SIZE
 mouse_filter = Control . MOUSE_FILTER_STOP
 var shade = ColorRect . new ( )
 shade . color = Color ( 0.02 , 0.04 , 0.08 , 0.76 )
 add_child ( shade )
 GameDisplay . keep_covered ( shade )
 ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 248 , 112 , 784 , 496 ) )
 ProfilePageSkin . heading ( self , str ( update . pending . title ) , Rect2 ( 293 , 136 , 694 , 52 ) , 27 )
 var versions = "当前版本：%s    最新版本：%s" % [ update . current_version , update . pending . version ]
 ProfilePageSkin . label ( self , versions , Rect2 ( 293 , 205 , 694 , 38 ) , 22 , ProfilePageSkin . GOLD )
 var scroll = ScrollContainer . new ( )
 scroll . position = Vector2 ( 293 , 260 )
 scroll . size = Vector2 ( 694 , 176 )
 scroll . horizontal_scroll_mode = ScrollContainer . SCROLL_MODE_DISABLED
 add_child ( scroll )
 var text = Label . new ( )
 text . text = str ( update . pending . body ) if not str ( update . pending . body ) . is_empty ( ) else "请下载最新版本后继续游戏。"
 text . theme = ProfilePageSkin . theme ( )
 text . add_theme_font_size_override ( "font_size" , 22 )
 text . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 text . size_flags_horizontal = Control . SIZE_EXPAND_FILL
 scroll . add_child ( text )
 message = ProfilePageSkin . label ( self , "取消将退出游戏，确定打开浏览器下载。" , Rect2 ( 293 , 451 , 694 , 42 ) , 19 , ProfilePageSkin . MUTED )
 cancel_button = ProfilePageSkin . button ( self , "取消" , Rect2 ( 293 , 520 , 334 , 52 ) , func ( ) : cancelled . emit ( ) )
 accept_button = ProfilePageSkin . button ( self , "确定" , Rect2 ( 653 , 520 , 334 , 52 ) , func ( ) : confirmed . emit ( ) )
 ProfilePageSkin . skin_button ( accept_button , "确定" , true )
