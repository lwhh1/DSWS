class_name GameUpdates
extends RefCounted
const GAME_ID = "dsxy"
const PACKAGE_NAME = "com.drh.dsxy.offline"
var pending : Dictionary = { }
var current_version : String = str ( ProjectSettings . get_setting ( "application/config/version" , "" ) )
var current_code : int = int ( ProjectSettings . get_setting ( "application/config/android_version_code" , 138 ) )
func check ( owner : Node , base_url : String = OnlineJson . BASE_URL ) -> bool :
 var url = ( OnlineJson . BASE_URL if OS . has_feature ( "android" ) else base_url ) + "/api/v2/releases/latest?gameId=dsxy&platform=android&versionCode=" + str ( current_code )
 var result = await OnlineJson . request ( owner , url , { } , HTTPClient . METHOD_GET )
 if result . get ( "code" , 0 ) != 200 : return false
 return accept ( result . get ( "body" , { } ) )
func accept ( body : Dictionary ) -> bool :
 if body . get ( "gameId" , "" ) != GAME_ID or body . get ( "platform" , "" ) != "android" or body . get ( "packageName" , "" ) != PACKAGE_NAME or body . get ( "enabled" , false ) != true : return false
 var code = body . get ( "versionCode" , 0 )
 if not ( code is float or code is int ) or not is_finite ( float ( code ) ) or floor ( float ( code ) ) != code or code <= current_code or code > 2100000000 : return false
 var version = body . get ( "versionName" , "" )
 var url = body . get ( "downloadUrl" , "" )
 if not version is String or not GameLicense . valid_version ( version ) or not valid_url ( url ) : return false
 var parts = version . substr ( 1 ) . split ( "." )
 if 129 + parts [ 0 ] . to_int ( ) * 10000 + parts [ 1 ] . to_int ( ) != int ( code ) : return false
 var heading = body . get ( "promptTitle" , "发现新版本" )
 var body_text = body . get ( "promptBody" , "" )
 if not heading is String or not body_text is String or heading . length ( ) > 100 or body_text . length ( ) > 2000 : return false
 pending = { "version" : version , "url" : url , "title" : _format ( heading , version ) , "body" : _format ( body_text , version ) }
 return true
static func valid_url ( value : Variant ) -> bool :
 if not value is String or value . length ( ) > 2048 : return false
 var pattern = RegEx . new ( )
 pattern . compile ( "^https?://[A-Za-z0-9.\\-\\[\\]:]+(?:[/?#][^\\x00-\\x20]*)?$" )
 return pattern . search ( value ) != null
func _format ( value : String , latest : String ) -> String :
 return value . replace ( "{gameName}" , "斗神西游之日月同辉" ) . replace ( "{currentVersion}" , current_version ) . replace ( "{latestVersion}" , latest ) . replace ( "{modules}" , "" )
