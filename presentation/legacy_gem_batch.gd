class_name LegacyGemBatch
extends Control
signal confirmed
signal closed
var accept_button : Button
var submitted = false
func open ( library : LegacyLibrary , plan : Dictionary ) -> void :
 size = Vector2 ( 1280 , 720 )
 z_index = 500
 mouse_filter = Control . MOUSE_FILTER_STOP
 var shade = ColorRect . new ( )
 shade . color = Color ( 0 , 0 , 0 , 0.7 )
 shade . size = size
 add_child ( shade )
 GameDisplay . keep_covered ( shade )
 ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 325 , 108 , 630 , 504 ) )
 ProfilePageSkin . heading ( self , "宝石一键合成" , Rect2 ( 450 , 127 , 380 , 55 ) , 30 )
 ProfilePageSkin . label ( self , "同类同级3合1，连续合成至最高可达等级" , Rect2 ( 361 , 190 , 558 , 32 ) , 21 , ProfilePageSkin . GOLD )
 var summary = RichTextLabel . new ( )
 summary . theme = ProfilePageSkin . theme ( )
 summary . position = Vector2 ( 370 , 234 )
 summary . size = Vector2 ( 540 , 260 )
 summary . bbcode_enabled = true
 summary . text = "[color=#a7b5c9]合成后增加：[/color]\n"
 for key in plan . produced :
  var id = int ( str ( key ) . split ( ":" ) [ 1 ] )
  var color : Color = LegacySundryWiki . QUALITY_COLORS [ int ( library . row ( 1 , id ) . values [ 5 ] ) ]
  summary . text += "[color=#%s]%s × %d[/color]\n" % [ color . to_html ( false ) , str ( library . row ( 1 , id ) . values [ 0 ] ) , int ( plan . produced [ key ] ) ]
 summary . text += "\n共%d次合成 · 铜钱%d · 元宝%d\n不足3颗的余数保留，仓库及已镶嵌宝石不参与。" % [ int ( plan . operations ) , int ( plan . coins ) , int ( plan . ingots ) ]
 add_child ( summary )
 accept_button = ProfilePageSkin . button ( self , "确认合成" , Rect2 ( 415 , 530 , 205 , 49 ) , func ( ) :
  if submitted : return
  submitted = true
  accept_button . disabled = true
  confirmed . emit ( ) )
 ProfilePageSkin . skin_button ( accept_button , "确认合成" , true )
 ProfilePageSkin . button ( self , "取消" , Rect2 ( 660 , 530 , 205 , 49 ) , func ( ) : closed . emit ( ) )
