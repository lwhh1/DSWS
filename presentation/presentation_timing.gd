class_name PresentationTiming
extends RefCounted
static func observe ( view : CanvasItem , name : String , started_usec : int , form_id : int = -1 ,
  construction : Dictionary = { } , anchor : CanvasItem = null ) -> void :
 if DisplayServer . get_name ( ) == "headless" : return
 var attached_usec = Time . get_ticks_usec ( )
 if anchor != null :
  await anchor . draw
 else :
  await view . get_tree ( ) . process_frame
 await RenderingServer . frame_post_draw
 if not is_instance_valid ( view ) or view . is_queued_for_deletion ( ) or not view . is_visible_in_tree ( ) : return
 var drawn_usec = Time . get_ticks_usec ( )
 print ( "DSXY_VIEW_RENDERED " + JSON . stringify ( { "view" : name , "form" : form_id ,
  "construct_ms" : snappedf ( ( attached_usec - started_usec ) / 1000.0 , 0.001 ) ,
  "draw_wait_ms" : snappedf ( ( drawn_usec - attached_usec ) / 1000.0 , 0.001 ) ,
  "total_ms" : snappedf ( ( drawn_usec - started_usec ) / 1000.0 , 0.001 ) ,
  "ticks_msec" : Time . get_ticks_msec ( ) , "construction" : construction } ) )
