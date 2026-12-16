class_name DialoguePortraits
extends RefCounted
const ROOT = "res://assets/npc_portraits/"
const NPCS = {
 "药材商人" : "herbalist" , "村妇" : "village_woman" , "陈塘村老者" : "elder" , "昆仑山民" : "elder" ,
 "铁匠大力李" : "blacksmith" , "大锤张" : "blacksmith" , "豆腐西施" : "tofu_vendor" ,
 "金身罗汉沙僧" : "sha_seng" , "三藏法师" : "tang_sanzang" , "小沙弥慧静" : "novice_monk" , "吐蕃国师" : "royal_preceptor"
}
const FACE_LEFT = [ "sha_seng" , "blacksmith" , "village_woman" , "tofu_vendor" ]
const REGIONS = {
 "sha_seng" : Rect2 ( 0 , 0 , 1418 , 1086 ) , "tang_sanzang" : Rect2 ( 0 , 0 , 1436 , 1086 ) ,
 "blacksmith" : Rect2 ( 0 , 0 , 1418 , 1086 ) , "herbalist" : Rect2 ( 67 , 0 , 1333 , 1086 ) ,
 "elder" : Rect2 ( 45 , 0 , 1403 , 1086 ) , "royal_preceptor" : Rect2 ( 0 , 0 , 1364 , 1086 ) ,
 "village_woman" : Rect2 ( 130 , 0 , 1240 , 1086 ) , "tofu_vendor" : Rect2 ( 0 , 0 , 1432 , 1086 ) ,
 "novice_monk" : Rect2 ( 0 , 19 , 1430 , 1067 )
}
static func replacement ( line : Dictionary ) -> String :
 if bool ( line . get ( "hero" , false ) ) or int ( line . get ( "mode" , 0 ) ) == 2 : return ""
 var reference : Array = line . get ( "portrait" , [ -1 , -1 ] )
 if line . get ( "portrait_kind" , "" ) != "npc_actor" and int ( reference [ 0 ] ) == 28 and int ( reference [ 1 ] ) >= 0 : return ""
 return str ( NPCS . get ( str ( line . get ( "name" , "" ) ) , "" ) )
static func install ( actor : LegacyActor , id : String ) -> void :
 var texture : Texture2D = load ( ROOT + id + ".png" )
 var rect : Rect2 = REGIONS [ id ]
 actor . commands = [ [ texture , rect , Transform2D . IDENTITY , Color . WHITE , rect . size ] ]
 actor . texture_filter = CanvasItem . TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 actor . set_meta ( "illustration_id" , id )
 actor . set_meta ( "face_left" , id in FACE_LEFT )
 actor . queue_redraw ( )
static func bounds ( actor : LegacyActor ) -> Rect2 :
 var result = Rect2 ( )
 var first = true
 for command in actor . commands :
  var dimensions : Vector2 = command [ 4 ] if command . size ( ) > 4 else command [ 1 ] . size
  var part : Rect2 = command [ 2 ] * Rect2 ( - dimensions * 0.5 , dimensions )
  result = part if first else result . merge ( part )
  first = false
 return result
static func fit ( actor : LegacyActor , mode : int ) -> void :
 var rect = bounds ( actor )
 if rect . size . x <= 0 or rect . size . y <= 0 : return
 var area = Rect2 ( 24 if mode == 0 else 744 , 196 , 512 , 375 )
 var ratio = minf ( area . size . x / rect . size . x , area . size . y / rect . size . y )
 var facing = -1.0 if actor . get_meta ( "face_left" , false ) else 1.0
 actor . scale = Vector2 ( ratio * facing * ( 1.0 if mode == 0 else -1.0 ) , ratio )
 actor . position = Vector2 ( area . get_center ( ) . x - rect . get_center ( ) . x * actor . scale . x , area . end . y - rect . end . y * ratio )
