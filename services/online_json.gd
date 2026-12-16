class_name OnlineJson
extends RefCounted
const BASE_URL = "https://111.230.230.97"
static func request ( owner : Node , url : String , payload : Dictionary = { } , method : int = HTTPClient . METHOD_POST ) -> Dictionary :
 if not is_instance_valid ( owner ) or not owner . is_inside_tree ( ) : return { }
 var http = HTTPRequest . new ( )
 http . timeout = 5.0
 http . body_size_limit = 65536
 http . max_redirects = 0
 http . process_mode = Node . PROCESS_MODE_ALWAYS
 owner . add_child ( http )
 var error = http . request ( url , PackedStringArray ( [ "Content-Type: application/json" , "Accept: application/json" ] ) , method ,
  JSON . stringify ( payload ) if method != HTTPClient . METHOD_GET else "" )
 if error != OK :
  http . queue_free ( )
  return { }
 var reply : Array = await http . request_completed
 http . queue_free ( )
 if int ( reply [ 0 ] ) != HTTPRequest . RESULT_SUCCESS : return { }
 var json = JSON . new ( )
 if json . parse ( reply [ 3 ] . get_string_from_utf8 ( ) ) != OK : return { }
 var parsed = json . data
 if not parsed is Dictionary : return { }
 return { "code" : int ( reply [ 1 ] ) , "body" : parsed }
