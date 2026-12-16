extends Control
func setup ( caption : String , area : Rect2 ) -> void :
 name = "ArtTitle"
 position = area . position
 size = area . size
 mouse_filter = Control . MOUSE_FILTER_IGNORE
 z_index = 22
 var lettering = Label . new ( )
 lettering . text = caption
 lettering . size = size
 lettering . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 lettering . vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 lettering . mouse_filter = Control . MOUSE_FILTER_IGNORE
 add_child ( lettering )
 ArtTypography . heading ( lettering , 46 )
