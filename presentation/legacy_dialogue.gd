class_name LegacyDialogue
extends LegacyForm
signal advanced
var portrait : LegacyActor
func open ( content : LegacyLibrary , line : Dictionary ) -> void :
 configure ( content , 37 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 gui_input . connect ( _on_input )
 var mode = int ( line . get ( "mode" , 0 ) )
 var text_id = 8 if mode == 2 else 4
 var body_area = Rect2 ( 79 , 551 , 1122 , 98 )
 if mode == 2 :
  ProfilePageSkin . artwork ( self , "dialogue" , Rect2 ( 257 , 217 , 766 , 286 ) ) . z_index = 3
  body_area = Rect2 ( 302 , 260 , 676 , 164 )
 else :
  ProfilePageSkin . artwork ( self , "dialogue" , Rect2 ( 28 , 508 , 1224 , 190 ) ) . z_index = 3
  var reference : Array = line . get ( "portrait" , [ -1 , -1 ] )
  var replacement = DialoguePortraits . replacement ( line )
  if line . get ( "portrait_kind" , "" ) == "npc_actor" and line . get ( "name" , "" ) == "八部天龙小白龙" : reference = [ 28 , 3 ]
  if not replacement . is_empty ( ) or ( int ( reference [ 0 ] ) >= 0 and int ( reference [ 1 ] ) >= 0 ) :
   portrait = LegacyActor . new ( )
   if not replacement . is_empty ( ) : DialoguePortraits . install ( portrait , replacement )
   else :
    portrait . configure ( library , int ( reference [ 0 ] ) )
    portrait . play ( int ( reference [ 1 ] ) )
   portrait . z_index = 1 if mode == 0 else 2
   add_child ( portrait )
   DialoguePortraits . fit ( portrait , mode )
  var speaker = str ( line . get ( "name" , "" ) )
  if not speaker . is_empty ( ) :
   var name_width = maxf ( 204.0 , minf ( 346.0 , float ( speaker . length ( ) ) * 25.0 + 74.0 ) )
   var name_area = Rect2 ( 59 if mode == 0 else 1221 - name_width , 487 , name_width , 53 )
   ProfilePageSkin . heading ( self , speaker , name_area , 25 , 4 )
 var value = str ( line . text ) . trim_prefix ( "[" ) . trim_suffix ( "]" )
 var body = label ( text_id , value , 28 , HORIZONTAL_ALIGNMENT_CENTER if mode == 2 else HORIZONTAL_ALIGNMENT_LEFT )
 body . position = body_area . position
 body . size = body_area . size
 body . z_index = 6
 body . add_theme_constant_override ( "line_spacing" , 6 )
 body . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 var font = body . get_theme_font ( "font" )
 var font_size = 28
 while font_size > 18 and font . get_multiline_string_size ( value , body . horizontal_alignment , body_area . size . x , font_size ) . y + 12 > body_area . size . y :
  font_size -= 1
 body . add_theme_font_size_override ( "font_size" , font_size )
 body . size = body_area . size
 var next_area = Rect2 ( 565 , 436 , 150 , 43 ) if mode == 2 else Rect2 ( 1063 , 647 , 143 , 41 )
 var next_line = ProfilePageSkin . button ( self , "继续  ›" , next_area , func ( ) : advanced . emit ( ) )
 next_line . name = "ContinueDialogue"
 next_line . z_index = 8
func _on_input ( event : InputEvent ) -> void :
 if event is InputEventMouseButton and event . button_index == MOUSE_BUTTON_LEFT and not event . pressed :
  accept_event ( )
  advanced . emit ( )
func _process ( delta : float ) -> void :
 if is_instance_valid ( portrait ) : portrait . advance ( delta * 60.0 )
