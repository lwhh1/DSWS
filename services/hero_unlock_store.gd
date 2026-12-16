class_name HeroUnlockStore
extends RefCounted
const OFFER = "ZhiYeDaLiBao"
const TOWN_RECEIPT = "town-hero-unlock"
const ALL_HEROES = [ 0 , 1 , 2 , 3 ]
const SINGLE_OFFERS = { "JieSuoShenJiang" : 0 , "JieSuoYaoHu" : 2 , "JieSuoGuMei" : 3 }
const CAMPAIGN_UNLOCKS = { 104 : 0 , 105 : 2 }
var root : String
var purchases : Dictionary = { }
var revision : int = 0
var last_error : String = ""
var ready : bool = false
func _init ( base : String ) -> void :
 root = base
func _read ( path : String ) -> Dictionary :
 var file = FileAccess . open ( path , FileAccess . READ )
 if file == null : return { }
 var parser = JSON . new ( )
 if parser . parse ( file . get_as_text ( ) ) != OK or not parser . data is Dictionary : return { }
 var envelope : Dictionary = parser . data
 if not envelope . get ( "payload" ) is String or envelope . get ( "digest" ) != envelope . payload . sha256_text ( ) : return { }
 if not envelope . get ( "revision" ) is float and not envelope . get ( "revision" ) is int : return { }
 if float ( envelope . revision ) != floorf ( float ( envelope . revision ) ) or int ( envelope . revision ) < 1 : return { }
 if parser . parse ( envelope . payload ) != OK or not parser . data is Dictionary : return { }
 var value : Dictionary = parser . data
 if value . get ( "format" ) != "dsxy-hero-unlocks" or value . get ( "version" ) != 1 : return { }
 if not value . get ( "unlocked" ) is Array or not value . get ( "purchases" ) is Dictionary : return { }
 var seen : Array [ int ] = [ ]
 for hero in value . unlocked :
  if not valid_hero ( hero ) or int ( hero ) in seen : return { }
  seen . append ( int ( hero ) )
 if not 1 in seen : return { }
 seen . sort ( )
 for offer in value . purchases :
  if offer != OFFER and not SINGLE_OFFERS . has ( offer ) : return { }
  if not value . purchases [ offer ] is bool or value . purchases [ offer ] != true : return { }
 return { "revision" : int ( envelope . revision ) , "purchases" : value . purchases }
static func valid_hero ( value : Variant ) -> bool :
 return ( value is int or value is float ) and float ( value ) == floorf ( float ( value ) ) and int ( value ) >= 0 and int ( value ) <= 3
func open ( stores : Array [ SaveStore ] = [ ] ) -> bool :
 last_error = ""
 ready = false
 var best : Dictionary = { }
 var existing = false
 for slot in 2 :
  var path = root . path_join ( "hero_unlocks_%d.json" % slot )
  existing = existing or FileAccess . file_exists ( path )
  var candidate = _read ( path )
  if int ( candidate . get ( "revision" , 0 ) ) > int ( best . get ( "revision" , 0 ) ) : best = candidate
 if best . is_empty ( ) and existing :
  last_error = "职业解锁记录校验失败，原文件已保留。"
  return false
 purchases = best . get ( "purchases" , { } ) . duplicate ( )
 revision = int ( best . get ( "revision" , 0 ) )
 ready = true
 for store in stores :
  if not merge_profile ( store . state ) :
   ready = false
   return false
 return true
func merge_profile ( state : Dictionary ) -> bool :
 if not ready : return false
 var orders = purchases . duplicate ( )
 if has_town_purchase ( state ) : orders [ OFFER ] = true
 return true if orders == purchases else _commit ( orders )
func export_state ( state : Dictionary ) -> Dictionary :
 var result = state . duplicate ( true )
 result . unlocked_heroes = ALL_HEROES . duplicate ( )
 return result
static func has_town_purchase ( state : Dictionary ) -> bool :
 var receipt : Variant = state . get ( "receipts" , { } ) . get ( TOWN_RECEIPT )
 if not receipt is Dictionary or receipt . get ( "offer" ) != OFFER or receipt . get ( "rewards" ) != [ ] : return false
 if int ( state . get ( "purchases" , { } ) . get ( OFFER , 0 ) ) <= 0 : return false
 var heroes : Array [ int ] = [ ]
 for value in state . get ( "unlocked_heroes" , [ ] ) :
  if valid_hero ( value ) : heroes . append ( int ( value ) )
 return ALL_HEROES . all ( func ( hero ) : return hero in heroes )
static func preserve_before_replacing ( store : SaveStore ) -> String :
 if not has_town_purchase ( store . state ) : return ""
 var account = HeroUnlockStore . new ( store . directory . get_base_dir ( ) )
 if account . open ( [ store ] ) : return ""
 return "职业权限尚未同步，原存档已保留。\n" + account . last_error
func _commit ( orders : Dictionary ) -> bool :
 var absolute = ProjectSettings . globalize_path ( root )
 if DirAccess . make_dir_recursive_absolute ( absolute ) != OK :
  last_error = "无法建立职业权限目录。"
  return false
 var payload = JSON . stringify ( { "format" : "dsxy-hero-unlocks" , "version" : 1 , "unlocked" : ALL_HEROES , "purchases" : orders } )
 var path = absolute . path_join ( "hero_unlocks_%d.json" % ( ( revision + 1 ) % 2 ) )
 var file = FileAccess . open ( path + ".tmp" , FileAccess . WRITE )
 if file == null :
  last_error = "职业解锁未保存，请检查剩余空间后重试。"
  return false
 file . store_string ( JSON . stringify ( { "revision" : revision + 1 , "payload" : payload , "digest" : payload . sha256_text ( ) } ) )
 file . flush ( )
 var error = file . get_error ( )
 file . close ( )
 if error != OK or _read ( path + ".tmp" ) . is_empty ( ) :
  last_error = "职业解锁记录写入失败，未提交购买。"
  return false
 if DirAccess . rename_absolute ( path + ".tmp" , path ) != OK :
  last_error = "无法提交职业解锁，请重试。"
  return false
 purchases = orders . duplicate ( )
 revision += 1
 last_error = ""
 return true
