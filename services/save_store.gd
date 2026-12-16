class_name SaveStore
extends RefCounted
const SCHEMA = 1
var directory : String
var revision : int = 0
var state : Dictionary = { }
var last_error : String = ""
var retired : bool = false
func _init ( path : String = "user://profiles/main" ) -> void :
 directory = path
static func fresh_state ( ) -> Dictionary :
 return { "schema" : SCHEMA , "hero" : 1 , "level" : 1 , "xp" : 0 , "coins" : 0 , "ingots" : 0 ,
  "inventory" : { } , "equipment" : [ ] , "equipped" : { } , "skills" : { } , "skill_points" : 0 , "souls" : { } ,
  "completed_stages" : [ ] , "quests" : { } , "purchases" : { } , "receipts" : { } ,
  "unlocked_heroes" : HeroUnlockStore . ALL_HEROES . duplicate ( ) , "map_id" : 0 , "position" : [ 360 , 590 ] , "next_item_id" : 1 ,
  "settings" : { "music" : true , "sound" : true , "frame_limit" : 60 , "auto_pickup" : false } }
func _read_slot ( path : String ) -> Dictionary :
 var file = FileAccess . open ( path , FileAccess . READ )
 if file == null :
  return { }
 var parser = JSON . new ( )
 if parser . parse ( file . get_as_text ( ) ) != OK :
  return { }
 var envelope = parser . data
 if not envelope is Dictionary or not envelope . has_all ( [ "payload" , "digest" , "revision" ] ) :
  return { }
 if not envelope . payload is String or envelope . payload . sha256_text ( ) != envelope . digest :
  return { }
 if parser . parse ( envelope . payload ) != OK :
  return { }
 var payload = parser . data
 if not payload is Dictionary or int ( payload . get ( "schema" , -1 ) ) != SCHEMA :
  return { }
 if not payload . has_all ( [ "inventory" , "equipment" , "receipts" , "purchases" , "hero" , "coins" , "ingots" ] ) :
  return { }
 return { "revision" : int ( envelope . revision ) , "state" : payload }
func open ( create_if_missing : bool = true ) -> bool :
 if retired :
  last_error = "此角色已删除，请重新选择存档。"
  return false
 last_error = ""
 var best : Dictionary = { }
 var existing = false
 for slot in 2 :
  var path = directory . path_join ( "save_%d.json" % slot )
  existing = existing or FileAccess . file_exists ( path )
  var candidate = _read_slot ( path )
  if not candidate . is_empty ( ) and int ( candidate . revision ) > int ( best . get ( "revision" , -1 ) ) :
   best = candidate
 if best . is_empty ( ) :
  if existing :
   last_error = "存档校验失败，原文件已保留。"
   return false
  if not create_if_missing :
   state = { }
   revision = 0
   return true
  state = fresh_state ( )
  revision = 0
  return commit ( state )
 state = best . state
 revision = int ( best . revision )
 return true
func commit ( next_state : Dictionary ) -> bool :
 var profile_io = OS . has_feature ( "android" ) and "--profile-save-io" in OS . get_cmdline_user_args ( )
 var started = Time . get_ticks_usec ( ) if profile_io else 0
 last_error = ""
 if retired :
  last_error = "此角色已删除，请重新选择存档。"
  return false
 if int ( next_state . get ( "schema" , -1 ) ) != SCHEMA or not next_state . has_all ( [ "inventory" , "equipment" , "receipts" , "purchases" , "hero" , "coins" , "ingots" ] ) :
  last_error = "写入内容未通过校验，未提交奖励。"
  return false
 var absolute = ProjectSettings . globalize_path ( directory )
 var error = DirAccess . make_dir_recursive_absolute ( absolute )
 if error != OK :
  last_error = "无法建立存档目录：%d" % error
  return false
 var next_revision = revision + 1
 var path = directory . path_join ( "save_%d.json" % ( next_revision % 2 ) )
 var temporary = path + ".tmp"
 var payload = JSON . stringify ( next_state , "" , false )
 var envelope = { "revision" : next_revision , "payload" : payload , "digest" : payload . sha256_text ( ) }
 var encoded_bytes = JSON . stringify ( envelope ) . to_utf8_buffer ( )
 var encoded = Time . get_ticks_usec ( ) if profile_io else 0
 var file = FileAccess . open ( temporary , FileAccess . WRITE )
 if file == null :
  last_error = "写入存档失败：%d" % FileAccess . get_open_error ( )
  return false
 file . store_buffer ( encoded_bytes )
 file . flush ( )
 file . close ( )
 var written = Time . get_ticks_usec ( ) if profile_io else 0
 if not _verify_written_bytes ( temporary , encoded_bytes ) :
  last_error = "写入内容未通过校验，未提交奖励。"
  return false
 var verified = Time . get_ticks_usec ( ) if profile_io else 0
 if FileAccess . file_exists ( path ) :
  error = DirAccess . remove_absolute ( ProjectSettings . globalize_path ( path ) )
  if error != OK :
   last_error = "无法轮换存档：%d" % error
   return false
 error = DirAccess . rename_absolute ( ProjectSettings . globalize_path ( temporary ) , ProjectSettings . globalize_path ( path ) )
 if error != OK :
  last_error = "无法提交存档：%d" % error
  return false
 state = next_state . duplicate ( true )
 revision = next_revision
 if profile_io :
  print ( "DSXY_SAVE_TIMING " + JSON . stringify ( { "revision" : revision , "bytes" : payload . length ( ) ,
   "encode_usec" : encoded - started , "write_usec" : written - encoded , "verify_usec" : verified - written ,
   "finish_usec" : Time . get_ticks_usec ( ) - verified } ) )
 return true
func _verify_written_bytes ( path : String , expected : PackedByteArray ) -> bool :
 return FileAccess . get_file_as_bytes ( path ) == expected
