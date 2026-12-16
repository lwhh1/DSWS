extends RefCounted
const TRACK = preload ( "res://assets/startup/startup_theme.ogg" )
const PLAYER_NAME : = "StartupTheme"
const VOLUME_DB : = -12.0
static func start ( host : Node ) -> void :
 if host . has_node ( PLAYER_NAME ) : return
 var player : = AudioStreamPlayer . new ( )
 player . name = PLAYER_NAME
 player . stream = TRACK
 player . stream . loop = true
 var store : = SaveStore . new ( ProfileCatalog . active_directory ( ) )
 store . open ( false )
 var settings : = ProfileCatalog . new ( ) . frontend_settings ( store )
 player . volume_db = VOLUME_DB - 45.0
 host . add_child ( player )
 if bool ( settings . get ( "music" , true ) ) :
  player . play ( )
  player . create_tween ( ) . tween_property ( player , "volume_db" , VOLUME_DB , 0.4 )
static func fade_out ( host : Node ) -> void :
 var player : = host . get_node_or_null ( PLAYER_NAME ) as AudioStreamPlayer
 if player == null : return
 await player . create_tween ( ) . tween_property ( player , "volume_db" , -65.0 , 0.35 ) . finished
 stop ( host )
static func stop ( host : Node ) -> void :
 var player : = host . get_node_or_null ( PLAYER_NAME ) as AudioStreamPlayer
 if player == null : return
 player . stop ( )
 player . stream = null
 player . queue_free ( )
static func request_quit ( host : Node ) -> void :
 var tree : = host . get_tree ( )
 stop ( host )
 host . process_mode = Node . PROCESS_MODE_DISABLED
 await tree . create_timer ( 0.1 ) . timeout
 tree . quit ( )
