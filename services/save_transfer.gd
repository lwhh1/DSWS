class_name SaveTransfer
extends RefCounted
const FORMAT = "dsxy-offline-save"
const PLAINTEXT_VERSION = 1
const ENCRYPTED_VERSION = 2
const MAX_BYTES = 32 * 1024 * 1024
const MAGIC = "DSXYSAV2"
const BLOCK_BYTES = 16
const TAG_BYTES = 32
const HEADER_BYTES = 8 + BLOCK_BYTES
const MAX_FILE_BYTES = MAX_BYTES + HEADER_BYTES + BLOCK_BYTES + TAG_BYTES
const SAVE_KEY = "a92e950dcccc94dda69bf882e18a5050453bed6fb2498182d9e03e5a1888f480f3b053e3ca09566d8e73b126ead75cc2199ea24d58b5d7463a13437ef1413756"
const HERO_NAMES = [ "神将" , "灵猴" , "妖狐" , "骨魅" ]
var validator : SaveValidator
func _init ( content : LegacyLibrary ) -> void :
 validator = SaveValidator . new ( content )
static func _failure ( message : String ) -> Dictionary :
 return { "ok" : false , "message" : message }
func inspect ( path : String ) -> Dictionary :
 var file = FileAccess . open ( path , FileAccess . READ )
 if file == null : return _failure ( "无法读取所选存档，请重新选择。" )
 var length = file . get_length ( )
 if length <= 0 or length > MAX_FILE_BYTES : return _failure ( "存档为空或超过32 MB大小限制。" )
 var bytes = file . get_buffer ( length )
 file . close ( )
 if bytes . size ( ) != length : return _failure ( "存档文件不完整或格式无效。" )
 var encrypted = bytes . slice ( 0 , 8 ) == MAGIC . to_ascii_buffer ( )
 if encrypted :
  bytes = _decrypt ( bytes )
  if bytes . is_empty ( ) : return _failure ( "存档无法解密或完整性校验失败。" )
 elif bytes . slice ( 0 , 7 ) == "DSXYSAV" . to_ascii_buffer ( ) :
  return _failure ( "存档版本不受支持，请使用对应版本的游戏。" )
 if bytes . size ( ) > MAX_BYTES : return _failure ( "存档超过32 MB大小限制。" )
 var parser = JSON . new ( )
 var start = 3 if bytes . slice ( 0 , 3 ) == PackedByteArray ( [ 239 , 187 , 191 ] ) else 0
 while start < bytes . size ( ) and bytes [ start ] in [ 9 , 10 , 13 , 32 ] : start += 1
 if start >= bytes . size ( ) or bytes [ start ] != 123 or parser . parse ( bytes . slice ( start ) . get_string_from_utf8 ( ) ) != OK :
  return _failure ( "存档文件不完整或格式无效。" )
 var envelope = parser . data
 if not envelope is Dictionary or envelope . get ( "format" ) != FORMAT : return _failure ( "所选文件不是本游戏的存档。" )
 if not SaveValidator . integer ( envelope . get ( "version" ) , PLAINTEXT_VERSION , PLAINTEXT_VERSION ) :
  return _failure ( "存档版本不受支持，请使用对应版本的游戏。" )
 if not envelope . get ( "payload" ) is String or not envelope . get ( "digest" ) is String : return _failure ( "存档校验信息缺失。" )
 if envelope . payload . sha256_text ( ) != envelope . digest : return _failure ( "存档校验失败，文件可能已经损坏。" )
 if parser . parse ( envelope . payload ) != OK : return _failure ( "存档角色数据损坏。" )
 var reason = validator . validate ( parser . data )
 if not reason . is_empty ( ) : return _failure ( reason )
 return { "ok" : true , "state" : parser . data , "digest" : envelope . digest , "created_at" : envelope . get ( "created_at" , 0 ) ,
  "version" : ENCRYPTED_VERSION if encrypted else PLAINTEXT_VERSION , "message" : "存档校验通过" }
static func _encrypt ( plain : PackedByteArray ) -> PackedByteArray :
 var crypto = Crypto . new ( )
 var iv = crypto . generate_random_bytes ( BLOCK_BYTES )
 if iv . size ( ) != BLOCK_BYTES : return PackedByteArray ( )
 var padded = plain . duplicate ( )
 var padding = BLOCK_BYTES - ( padded . size ( ) % BLOCK_BYTES )
 for _index in padding : padded . append ( padding )
 var keys = SAVE_KEY . hex_decode ( )
 var aes = AESContext . new ( )
 if aes . start ( AESContext . MODE_CBC_ENCRYPT , keys . slice ( 0 , 32 ) , iv ) != OK : return PackedByteArray ( )
 var ciphertext = aes . update ( padded )
 aes . finish ( )
 if ciphertext . size ( ) != padded . size ( ) : return PackedByteArray ( )
 var packet = MAGIC . to_ascii_buffer ( )
 packet . append_array ( iv )
 packet . append_array ( ciphertext )
 var tag = crypto . hmac_digest ( HashingContext . HASH_SHA256 , keys . slice ( 32 ) , packet )
 if tag . size ( ) != TAG_BYTES : return PackedByteArray ( )
 packet . append_array ( tag )
 return packet
static func _decrypt ( packet : PackedByteArray ) -> PackedByteArray :
 var end = packet . size ( ) - TAG_BYTES
 var cipher_size = end - HEADER_BYTES
 if cipher_size < BLOCK_BYTES or cipher_size % BLOCK_BYTES != 0 : return PackedByteArray ( )
 var keys = SAVE_KEY . hex_decode ( )
 var crypto = Crypto . new ( )
 var expected = crypto . hmac_digest ( HashingContext . HASH_SHA256 , keys . slice ( 32 ) , packet . slice ( 0 , end ) )
 if not crypto . constant_time_compare ( expected , packet . slice ( end ) ) : return PackedByteArray ( )
 var aes = AESContext . new ( )
 if aes . start ( AESContext . MODE_CBC_DECRYPT , keys . slice ( 0 , 32 ) , packet . slice ( 8 , HEADER_BYTES ) ) != OK :
  return PackedByteArray ( )
 var plain = aes . update ( packet . slice ( HEADER_BYTES , end ) )
 aes . finish ( )
 if plain . size ( ) != cipher_size : return PackedByteArray ( )
 var padding = int ( plain [ -1 ] )
 if padding < 1 or padding > BLOCK_BYTES : return PackedByteArray ( )
 for index in range ( plain . size ( ) - padding , plain . size ( ) ) :
  if int ( plain [ index ] ) != padding : return PackedByteArray ( )
 plain . resize ( plain . size ( ) - padding )
 return plain
func write ( path : String , state : Dictionary ) -> Dictionary :
 var reason = validator . validate ( state )
 if not reason . is_empty ( ) : return _failure ( reason )
 var payload = JSON . stringify ( state , "" , false )
 var plain = JSON . stringify ( { "format" : FORMAT , "version" : PLAINTEXT_VERSION , "created_at" : Time . get_unix_time_from_system ( ) ,
  "payload" : payload , "digest" : payload . sha256_text ( ) } , "" , false ) . to_utf8_buffer ( )
 if plain . size ( ) > MAX_BYTES : return _failure ( "存档超过32 MB大小限制。" )
 var encoded = _encrypt ( plain )
 if encoded . is_empty ( ) : return _failure ( "存档加密失败，请重试。" )
 var absolute = ProjectSettings . globalize_path ( path )
 if DirAccess . make_dir_recursive_absolute ( absolute . get_base_dir ( ) ) != OK : return _failure ( "无法创建存档目录。" )
 var temporary = absolute + ".tmp"
 var file = FileAccess . open ( temporary , FileAccess . WRITE )
 if file == null : return _failure ( "无法写入存档，请检查剩余空间和目录权限。" )
 file . store_buffer ( encoded )
 file . flush ( )
 var error = file . get_error ( )
 file . close ( )
 if error != OK or not inspect ( temporary ) . ok :
  DirAccess . remove_absolute ( temporary )
  return _failure ( "写入后的存档未通过校验，原文件已保留。" )
 var previous = absolute + ".previous"
 if FileAccess . file_exists ( absolute ) :
  if FileAccess . file_exists ( previous ) or DirAccess . rename_absolute ( absolute , previous ) != OK :
   DirAccess . remove_absolute ( temporary )
   return _failure ( "无法替换已有文件，请选择新的文件名。" )
 if DirAccess . rename_absolute ( temporary , absolute ) != OK :
  if FileAccess . file_exists ( previous ) : DirAccess . rename_absolute ( previous , absolute )
  DirAccess . remove_absolute ( temporary )
  return _failure ( "存档提交失败，原文件已保留。" )
 if FileAccess . file_exists ( previous ) : DirAccess . remove_absolute ( previous )
 return { "ok" : true , "path" : absolute , "message" : "存档已导出" }
func write_profile ( path : String , store : SaveStore , profile : Dictionary ) -> Dictionary :
 var exported = profile . duplicate ( true )
 exported . erase ( SharedWarehouse . COMMIT_KEY )
 var warehouse = SharedWarehouse . for_slot ( validator . library , store )
 if warehouse != null :
  if not warehouse . open ( ) : return _failure ( warehouse . last_error )
  SharedWarehouse . remove_private_storage ( exported )
  if warehouse . state . established : exported [ SharedWarehouse . BACKUP_KEY ] = warehouse . state
 return write ( path , exported )
func import_confirmed ( store : SaveStore , candidate : Dictionary , expected_revision : int ) -> Dictionary :
 if store . revision != expected_revision : return _failure ( "当前存档已经更新，请重新选择导入文件并确认。" )
 var reason = validator . validate ( candidate )
 if not reason . is_empty ( ) : return _failure ( reason )
 reason = HeroUnlockStore . preserve_before_replacing ( store )
 if not reason . is_empty ( ) : return _failure ( reason )
 var prepared = candidate . duplicate ( true )
 prepared . erase ( SharedWarehouse . COMMIT_KEY )
 var warehouse = SharedWarehouse . for_slot ( validator . library , store )
 var next_warehouse : Dictionary = { }
 if warehouse != null :
  if not warehouse . open ( ) or not warehouse . writable ( ) : return _failure ( warehouse . last_error )
  next_warehouse = warehouse . with_imported_storage ( prepared )
  SharedWarehouse . remove_private_storage ( prepared )
 prepared . erase ( SharedWarehouse . BACKUP_KEY )
 ProfileService . complete ( validator . library , prepared )
 var backup = store . directory . path_join ( "before_import.sav" )
 var had_previous = not store . state . is_empty ( )
 if had_previous :
  var saved = write_profile ( backup , store , store . state )
  if not saved . ok : return _failure ( "当前存档备份失败，已取消导入。\n" + saved . message )
 if warehouse != null and next_warehouse != warehouse . state :
  if not warehouse . commit_with_profile ( store , prepared , next_warehouse ) :
   return _failure ( "导入未完成，当前档已保留。\n" + warehouse . last_error )
 elif not store . commit ( prepared ) : return _failure ( "导入未完成，当前档已保留。\n" + store . last_error )
 return { "ok" : true , "backup" : backup if had_previous else "" , "message" : "存档已导入，覆盖前的存档已保留备份。" if had_previous else "存档已导入当前空位。" }
static func description ( content : LegacyLibrary , state : Dictionary ) -> String :
 return "%s  ·  %d级\n铜钱 %d   元宝 %d\n装备 %d件   已完成关卡 %d个" % [
  HERO_NAMES [ int ( state . hero ) ] , int ( state . level ) , int ( state . coins ) , int ( state . ingots ) ,
  state . equipment . size ( ) , state . completed_stages . size ( ) ]
