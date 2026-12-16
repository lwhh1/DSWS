class_name LegacyNotice
extends LegacyForm
signal closed
func open ( content : LegacyLibrary ) -> void :
 configure ( content , 82 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 ProfilePageSkin . page_heading ( self , 1 , "公告" , Rect2 ( 469 , 57 , 342 , 56 ) , 30 )
 image ( 3 )
 var body = label ( 2 , "暂无公告" , 24 , HORIZONTAL_ALIGNMENT_CENTER )
 body . vertical_alignment = VERTICAL_ALIGNMENT_TOP
 button ( 5 , func ( ) : closed . emit ( ) )
