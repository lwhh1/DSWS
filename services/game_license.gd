class_name GameLicense
extends RefCounted
signal changed
signal request_finished
enum Result { OK , DEVICE_UNAVAILABLE , INVALID_KEY , VERSION_MISMATCH , WRITE_FAILED , UNIVERSAL_REQUIRED ,
 NETWORK_ERROR , EXPIRED , DISABLED , DEVICE_BOUND , INVALID_SESSION , RATE_LIMITED }
const STORAGE_PATH = "user://online_license.json"
const ALL_VERSIONS = "all"
const TRIAL_MAIN_STAGES = [ 0 , 1 , 2 , 3 , 61 ]
const GAME_ID = "dsxy"
const PACKAGE_NAME = "com.drh.dsxy.offline"
var device_number : String
var version : String
var scope : String = ""
var expires_at : int = 0
var last_result : Result = Result . INVALID_SESSION
var checking : bool = false
var _path : String
var _token : String = ""
var _deadline : int = 0
var _offline_grant : bool = false
var _server_time : int = 0
var _server_tick : int = 0
var _owner : Node
var _base_url : String = OnlineJson . BASE_URL
var _timer : Timer
func _init ( android_id : String , release_version : String , path : String = STORAGE_PATH ) -> void :
 device_number = number_for_android_id ( android_id )
 version = release_version
 _path = path
 if FileAccess . file_exists ( _path ) :
  var file = FileAccess . open ( _path , FileAccess . READ )
  if file != null and file . get_length ( ) <= 2048 :
   var json = JSON . new ( )
   if json . parse ( file . get_as_text ( ) ) != OK : return
   var saved = json . data
   if not device_number . is_empty ( ) and saved is Dictionary and saved . get ( "device" , "" ) == device_number and _valid_token ( saved . get ( "token" , "" ) ) :
    _token = saved . token
    var grant : Variant = saved . get ( "entitlement" , { } )
    if _valid_grant ( grant ) :
     scope = grant . scope
     expires_at = int ( grant . expiresAt )
     _server_time = int ( grant . serverTime )
     _server_tick = Time . get_ticks_msec ( )
     _offline_grant = true
     last_result = Result . OK if is_active ( ) else Result . VERSION_MISMATCH if scope not in [ ALL_VERSIONS , version ] else Result . EXPIRED
func attach ( owner : Node , base_url : String = OnlineJson . BASE_URL ) -> void :
 _owner = owner
 _base_url = OnlineJson . BASE_URL if OS . has_feature ( "android" ) else base_url
 if not is_instance_valid ( _timer ) :
  _timer = Timer . new ( )
  _timer . wait_time = 30.0
  _timer . process_mode = Node . PROCESS_MODE_ALWAYS
  owner . add_child ( _timer )
  _timer . timeout . connect ( func ( ) :
   if has_session ( ) and not checking : refresh ( ) )
  _timer . start ( )
static func number_for_android_id ( android_id : String ) -> String :
 var id = android_id . strip_edges ( ) . to_lower ( )
 if id . is_empty ( ) or id . length ( ) > 16 : return ""
 for i in id . length ( ) :
  var ch = id . unicode_at ( i )
  if not ( ch >= 48 and ch <= 57 or ch >= 97 and ch <= 102 ) : return ""
 id = "0" . repeat ( 16 - id . length ( ) ) + id
 if id == "0000000000000000" : return ""
 var digest = ( "com.drh.dsxy.offline/device/v1\n" + id ) . sha256_text ( ) . substr ( 0 , 32 ) . to_upper ( )
 var groups = PackedStringArray ( [ "DSXY" ] )
 for i in range ( 0 , digest . length ( ) , 4 ) : groups . append ( digest . substr ( i , 4 ) )
 return "-" . join ( groups )
static func valid_version ( value : String ) -> bool :
 var pattern = RegEx . new ( )
 pattern . compile ( "^v(0|[1-9][0-9]{0,4})\\.(0|[1-9][0-9]{0,3})$" )
 return pattern . search ( value ) != null
static func _valid_token ( value : Variant ) -> bool :
 if not value is String or value . length ( ) != 48 : return false
 for ch in value :
  if ch not in "0123456789ABCDEF" : return false
 return true
func has_session ( ) -> bool :
 return not _token . is_empty ( )
func invalidate ( ) -> void :
 _deadline = 0
 changed . emit ( )
func is_active ( ) -> bool :
 return true
func _now_msec ( ) -> int :
 return maxi ( int ( Time . get_unix_time_from_system ( ) * 1000 ) , _server_time + maxi ( 0 , Time . get_ticks_msec ( ) - _server_tick ) )
static func _valid_grant ( value : Variant ) -> bool :
 if not value is Dictionary or not value . get ( "scope" ) is String : return false
 if value . scope != ALL_VERSIONS and not valid_version ( value . scope ) : return false
 for field in [ "expiresAt" , "serverTime" ] :
  var number : Variant = value . get ( field )
  if not ( number is int or number is float ) or not is_finite ( float ( number ) ) or number != floor ( number ) : return false
 return value . serverTime > 0 and value . expiresAt >= 0 and ( value . expiresAt == 0 or value . expiresAt > value . serverTime )
func needs_upgrade ( ) -> bool :
 return false
static func stage_is_protected ( stage : Dictionary ) -> bool :
 return false
func requires_activation_for_stage ( stage : Dictionary ) -> bool :
 return false
func refresh ( ) -> Result :
 if checking :
  await request_finished
  return last_result
 if device_number . is_empty ( ) : return _finish ( Result . DEVICE_UNAVAILABLE , true )
 if not has_session ( ) : return _finish ( Result . INVALID_SESSION , true )
 checking = true
 var response = await OnlineJson . request ( _owner , _base_url + "/api/v1/licenses/validate" ,
  { "gameId" : GAME_ID , "deviceId" : device_number , "version" : version , "sessionToken" : _token } )
 return _consume ( response , false )
func activate ( key : String , universal_only : bool = false ) -> Result :
 if checking : await request_finished
 if device_number . is_empty ( ) : return _finish ( Result . DEVICE_UNAVAILABLE , false )
 var text = key . strip_edges ( ) . to_upper ( )
 if text . is_empty ( ) and has_session ( ) : return await refresh ( )
 var pattern = RegEx . new ( )
 pattern . compile ( "^DSXY[A-Z0-9]{50,70}$" )
 if pattern . search ( text ) == null : return _finish ( Result . INVALID_KEY , false )
 checking = true
 var response = await OnlineJson . request ( _owner , _base_url + "/api/v1/licenses/activate" ,
  { "gameId" : GAME_ID , "deviceId" : device_number , "version" : version , "key" : text , "universalOnly" : universal_only } )
 return _consume ( response , true )
func _consume ( response : Dictionary , activation_request : bool ) -> Result :
 if response . get ( "code" , 0 ) == 429 : return _finish ( Result . RATE_LIMITED , not activation_request )
 if response . get ( "code" , 0 ) != 200 : return _finish ( Result . NETWORK_ERROR , not activation_request )
 var body : Dictionary = response . get ( "body" , { } )
 if body . get ( "gameId" , "" ) != GAME_ID or body . get ( "packageName" , "" ) != PACKAGE_NAME :
  return _finish ( Result . NETWORK_ERROR , not activation_request )
 var status = str ( body . get ( "status" , "" ) )
 if status != "OK" :
  var mapped = { "INVALID_KEY" : Result . INVALID_KEY , "VERSION_MISMATCH" : Result . VERSION_MISMATCH ,
   "UNIVERSAL_REQUIRED" : Result . UNIVERSAL_REQUIRED , "EXPIRED" : Result . EXPIRED , "DISABLED" : Result . DISABLED ,
   "DEVICE_BOUND" : Result . DEVICE_BOUND , "INVALID_SESSION" : Result . INVALID_SESSION }
  return _finish ( mapped . get ( status , Result . NETWORK_ERROR ) , not activation_request )
 var allowed = str ( body . get ( "scope" , "" ) )
 var lifetime = body . get ( "validForSeconds" , 0 )
 var expires = body . get ( "expiresAt" , -1 )
 var server_now = body . get ( "serverTime" , 0 )
 if not ( lifetime is float or lifetime is int ) or not ( expires is float or expires is int ) or not ( server_now is float or server_now is int ) : return _finish ( Result . NETWORK_ERROR , not activation_request )
 if allowed not in [ ALL_VERSIONS , version ] or not is_finite ( float ( lifetime ) ) or lifetime < 1 or lifetime > 90 or not is_finite ( float ( expires ) ) or not is_finite ( float ( server_now ) ) or server_now <= 0 or expires < 0 or ( expires > 0 and ( expires <= server_now or lifetime * 1000 > expires - server_now ) ) :
  return _finish ( Result . NETWORK_ERROR , not activation_request )
 var token = body . get ( "sessionToken" , "" ) if activation_request else _token
 if not _valid_token ( token ) : return _finish ( Result . NETWORK_ERROR , false )
 if activation_request or not _offline_grant or scope != allowed or expires_at != int ( expires ) :
  if not _save_token ( token , { "scope" : allowed , "expiresAt" : int ( expires ) , "serverTime" : int ( server_now ) } ) :
   return _finish ( Result . WRITE_FAILED , false )
 _token = token
 scope = allowed
 expires_at = int ( expires )
 _server_time = int ( server_now )
 _server_tick = Time . get_ticks_msec ( )
 _offline_grant = true
 _deadline = Time . get_ticks_msec ( ) + int ( lifetime ) * 1000
 return _finish ( Result . OK , false )
func _finish ( result : Result , revoke : bool ) -> Result :
 if revoke and result not in [ Result . NETWORK_ERROR , Result . RATE_LIMITED ] :
  _deadline = 0
  _offline_grant = false
  if has_session ( ) :
   if not _save_token ( _token ) : DirAccess . remove_absolute ( ProjectSettings . globalize_path ( _path ) )
 last_result = result
 checking = false
 changed . emit ( )
 request_finished . emit ( )
 return result
func _save_token ( token : String , entitlement : Dictionary = { } ) -> bool :
 var temporary = ProjectSettings . globalize_path ( _path + ".tmp" )
 var file = FileAccess . open ( temporary , FileAccess . WRITE )
 if file == null : return false
 file . store_string ( JSON . stringify ( { "device" : device_number , "token" : token , "entitlement" : entitlement } ) )
 file . flush ( )
 var error = file . get_error ( )
 file . close ( )
 if error != OK or DirAccess . rename_absolute ( temporary , ProjectSettings . globalize_path ( _path ) ) != OK :
  DirAccess . remove_absolute ( temporary )
  return false
 return true
func status_text ( ) -> String :
 if is_active ( ) : return "本机已激活，可离线游玩。"
 if checking : return "正在联网校验，请稍候…"
 if _offline_grant and expires_at > 0 and _now_msec ( ) >= expires_at : return "卡密已到期，请输入新的卡密。"
 match last_result :
  Result . NETWORK_ERROR : return "无法连接授权服务器，请联网后重试。"
  Result . EXPIRED : return "卡密已到期，请输入新的卡密。"
  Result . DISABLED : return "卡密已被停用，请联系发放方。"
  Result . DEVICE_BOUND : return "卡密已绑定其他设备，请联系发放方解绑。"
  Result . VERSION_MISMATCH : return "此卡密不适用当前版本，请更换卡密或升级权益。"
  Result . UNIVERSAL_REQUIRED : return "请使用全版本通用卡密升级权益。"
  Result . WRITE_FAILED : return "激活记录保存失败，请检查手机存储空间。"
  Result . DEVICE_UNAVAILABLE : return "暂时无法读取本机设备号。"
  Result . RATE_LIMITED : return "请求过于频繁，请稍后重试。"
  Result . INVALID_KEY : return "卡密无效。旧离线卡密已停用，请输入后台发放的新卡密。"
  Result . INVALID_SESSION : return "请首次联网绑定卡密，激活成功后可离线游玩。"
 return "卡密校验成功，本机可离线游玩。"
func entitlement_text ( ) -> String :
 if not is_active ( ) : return status_text ( )
 var label = "全版本通用" if scope == ALL_VERSIONS else "当前版本权益 · " + scope
 if expires_at == 0 : return label + " · 永久"
 return label + "\n到期：" + Time . get_datetime_string_from_unix_time ( expires_at / 1000 + 28800 ) . replace ( "T" , " " ) + "（北京时间）"
