class_name SharedWarehouse
extends RefCounted
const BACKUP_KEY = "shared_warehouse"
const COMMIT_KEY = "_warehouse_commit"
const ITEM_KEY = "warehouse_uid"
const PENDING_FILE = "warehouse_pending.json"
const VERSION = 1
var base : String
var library : LegacyLibrary
var state : Dictionary
var revision : int = 0
var last_error : String = ""
var pending : bool = false
static func for_slot ( content : LegacyLibrary , store : SaveStore ) -> SharedWarehouse :
 if store is TrialSaveStore or ProfileCatalog . slot_index ( store . directory . get_file ( ) ) < 0 : return null
 return SharedWarehouse . new ( content , store . directory . get_base_dir ( ) )
func _init ( content : LegacyLibrary , directory : String ) -> void :
 library = content
 base = directory
 state = _empty ( )
func _empty ( ) -> Dictionary :
 return { "version" : VERSION , "established" : false , "bag_unlocked" : { "2" : int ( library . row ( 32 , 2 ) . values [ 1 ] ) } ,
  "storage_equipment" : [ ] , "storage_inventory" : { } , "waiting_equipment" : [ ] , "waiting_inventory" : { } ,
  "next_warehouse_uid" : 1 , "legacy_sources" : { } }
static func cells ( profile : Dictionary ) -> int :
 return profile . storage_equipment . size ( ) + InventoryService . cell_count ( profile . storage_inventory )
static func waiting_cells ( profile : Dictionary ) -> int :
 return profile . waiting_equipment . size ( ) + InventoryService . cell_count ( profile . waiting_inventory )
static func valid_snapshot ( validator : SaveValidator , value : Variant ) -> bool :
 if not value is Dictionary or value . get ( "version" ) != VERSION or not value . get ( "established" ) is bool : return false
 if not value . get ( "bag_unlocked" ) is Dictionary or not SaveValidator . integer ( value . bag_unlocked . get ( "2" ) , 1 , InventoryService . MAX_CELLS ) : return false
 if not value . get ( "storage_equipment" ) is Array or not value . get ( "waiting_equipment" ) is Array : return false
 if not validator . valid_inventory ( value . get ( "storage_inventory" ) ) or not validator . valid_inventory ( value . get ( "waiting_inventory" ) ) : return false
 if cells ( value ) > int ( value . bag_unlocked [ "2" ] ) or not SaveValidator . integer ( value . get ( "next_warehouse_uid" ) , 1 ) : return false
 var seen = { }
 for equipment in [ value . storage_equipment , value . waiting_equipment ] :
  for item in equipment :
   if not validator . equipment_error ( item ) . is_empty ( ) : return false
   if not SaveValidator . integer ( item . get ( ITEM_KEY ) , 1 , int ( value . next_warehouse_uid ) - 1 ) : return false
   var uid = int ( item [ ITEM_KEY ] )
   if seen . has ( uid ) : return false
   seen [ uid ] = true
 if not value . get ( "legacy_sources" ) is Dictionary : return false
 for key in value . legacy_sources :
  if not key is String or key . length ( ) != 64 or value . legacy_sources [ key ] != true : return false
 return true
static func remove_private_storage ( profile : Dictionary ) -> void :
 profile . erase ( "storage_equipment" )
 profile . erase ( "storage_inventory" )
 if profile . has ( "bag_unlocked" ) :
  profile . bag_unlocked . erase ( "2" )
  if profile . bag_unlocked . is_empty ( ) : profile . erase ( "bag_unlocked" )
static func add_equipment ( snapshot : Dictionary , original : Dictionary , field : String = "storage_equipment" ) -> void :
 var item = original . duplicate ( true )
 item [ ITEM_KEY ] = int ( snapshot . next_warehouse_uid )
 snapshot . next_warehouse_uid = int ( snapshot . next_warehouse_uid ) + 1
 snapshot [ field ] . append ( item )
static func find_item ( snapshot : Dictionary , uid : int ) -> Dictionary :
 for item in snapshot . storage_equipment :
  if int ( item [ ITEM_KEY ] ) == uid : return item
 return { }
static func item_for_character ( item : Dictionary , profile : Dictionary ) -> Dictionary :
 var instance = item . duplicate ( true )
 instance . erase ( ITEM_KEY )
 var uid = int ( instance . uid )
 var spare : Dictionary = profile . get ( "menu_script" , { } ) . get ( "reserve" , { } )
 var in_use = CombatRules . has_id ( profile . get ( "prologue_loans" , { } ) . get ( "equipment" , [ ] ) , uid )
 for group in [ profile . equipment , profile . get ( "pouch_equipment" , [ ] ) , spare . get ( "equipment" , [ ] ) ] :
  if group . any ( func ( owned ) : return int ( owned . uid ) == uid ) : in_use = true
 if in_use : instance . uid = int ( profile . next_item_id )
 profile . next_item_id = maxi ( int ( profile . next_item_id ) , int ( instance . uid ) + 1 )
 return instance
static func _fill_waiting ( snapshot : Dictionary ) -> void :
 var available = int ( snapshot . bag_unlocked [ "2" ] ) - cells ( snapshot )
 var equipment : Array = snapshot . waiting_equipment
 var move = mini ( available , equipment . size ( ) )
 if move > 0 :
  snapshot . storage_equipment . append_array ( equipment . slice ( 0 , move ) )
  snapshot . waiting_equipment = equipment . slice ( move )
  available -= move
 for key in snapshot . waiting_inventory . keys ( ) :
  var held = int ( snapshot . storage_inventory . get ( key , 0 ) )
  var occupied = ceili ( float ( held ) / InventoryService . STACK_LIMIT )
  var waiting = int ( snapshot . waiting_inventory [ key ] )
  var moved = mini ( waiting , ( available + occupied ) * InventoryService . STACK_LIMIT - held )
  if moved <= 0 : continue
  snapshot . storage_inventory [ key ] = held + moved
  available -= ceili ( float ( held + moved ) / InventoryService . STACK_LIMIT ) - occupied
  if moved == waiting : snapshot . waiting_inventory . erase ( key )
  else : snapshot . waiting_inventory [ key ] = waiting - moved
func with_imported_storage ( profile : Dictionary ) -> Dictionary :
 var backup : Dictionary = profile . get ( BACKUP_KEY , { } )
 if not backup . is_empty ( ) :
  return backup . duplicate ( true ) if not state . established else state
 var next = state . duplicate ( true )
 return next if _merge_legacy ( next , profile , true ) else state
func _merge_legacy ( snapshot : Dictionary , profile : Dictionary , deduplicate : bool ) -> bool :
 var equipment : Array = profile . get ( "storage_equipment" , [ ] )
 var items : Dictionary = profile . get ( "storage_inventory" , { } )
 var capacity = InventoryService . capacity ( library , profile , 2 )
 var initial = int ( library . row ( 32 , 2 ) . values [ 1 ] )
 if equipment . is_empty ( ) and items . is_empty ( ) and capacity == initial : return false
 var fields = [ profile . hero , profile . get ( "hero_name" , "" ) , equipment , items , capacity ]
 var fingerprint = JSON . stringify ( JSON . parse_string ( JSON . stringify ( fields ) ) ) . sha256_text ( )
 if deduplicate and snapshot . legacy_sources . has ( fingerprint ) : return false
 snapshot . legacy_sources [ fingerprint ] = true
 var loans : Array = profile . get ( "prologue_loans" , { } ) . get ( "equipment" , [ ] )
 for item in equipment :
  if CombatRules . has_id ( loans , int ( item . uid ) ) : continue
  var complete : Dictionary = item . duplicate ( true )
  EquipmentLevelMigrationRules . remap_legacy_row_id ( library , complete )
  EquipmentRules . complete_instance ( library , complete )
  add_equipment ( snapshot , complete , "waiting_equipment" )
 for key in items :
  if int ( items [ key ] ) > 0 : snapshot . waiting_inventory [ key ] = int ( snapshot . waiting_inventory . get ( key , 0 ) ) + int ( items [ key ] )
 var combined = capacity
 if snapshot . established :
  var current = int ( snapshot . bag_unlocked [ "2" ] )
  combined = maxi ( current , capacity )
  if current > initial and capacity > initial : combined = current + capacity - initial
 snapshot . bag_unlocked [ "2" ] = mini ( InventoryService . MAX_CELLS , maxi ( cells ( snapshot ) + waiting_cells ( snapshot ) , combined ) )
 snapshot . established = true
 EquipmentLevelMigrationRules . migrate_warehouse ( library , snapshot )
 _fill_waiting ( snapshot )
 return true
func _read_record ( path : String ) -> Dictionary :
 var record : Variant = JSON . parse_string ( FileAccess . get_file_as_string ( path ) )
 if not record is Dictionary or not SaveValidator . integer ( record . get ( "revision" ) , 1 ) : return { }
 if not record . get ( "payload" ) is String or record . payload . sha256_text ( ) != record . get ( "digest" ) : return { }
 var data : Variant = JSON . parse_string ( record . payload )
 if not data is Dictionary or not data . get ( "character" ) is Dictionary : return { }
 if not valid_snapshot ( SaveValidator . new ( library ) , data . get ( "state" ) ) : return { }
 data . revision = int ( record . revision )
 return data
func _record_path ( generation : int ) -> String :
 return base . path_join ( "warehouse_%d.json" % ( generation % 2 ) )
func _write_record ( path : String , snapshot : Dictionary , generation : int , character : Dictionary = { } ) -> bool :
 var absolute = ProjectSettings . globalize_path ( path )
 if DirAccess . make_dir_recursive_absolute ( absolute . get_base_dir ( ) ) != OK : return false
 var temporary = absolute + ".tmp"
 var file = FileAccess . open ( temporary , FileAccess . WRITE )
 if file == null : return false
 var payload = JSON . stringify ( { "state" : snapshot , "character" : character } , "" , false )
 file . store_string ( JSON . stringify ( { "revision" : generation , "payload" : payload , "digest" : payload . sha256_text ( ) } ) )
 file . flush ( )
 var error = file . get_error ( )
 file . close ( )
 if error == OK and not _read_record ( temporary ) . is_empty ( ) :
  error = DirAccess . rename_absolute ( temporary , absolute )
  if error == OK : return true
 DirAccess . remove_absolute ( temporary )
 return false
func open ( ) -> bool :
 last_error = ""
 pending = false
 state = _empty ( )
 revision = 0
 var best : Dictionary = { }
 for generation in 2 :
  var path = _record_path ( generation )
  if not FileAccess . file_exists ( path ) : continue
  var record = _read_record ( path )
  if record . is_empty ( ) : return _fail ( "公用仓库校验失败，原文件已保留。" )
  if int ( record . revision ) > int ( best . get ( "revision" , 0 ) ) : best = record
 if not best . is_empty ( ) :
  state = best . state
  revision = int ( best . revision )
 if not _recover_pending ( ) : return false
 EquipmentLevelMigrationRules . migrate_warehouse ( library , state )
 if revision > 0 : return true
 var migrated = _empty ( )
 var directory = DirAccess . open ( base )
 if directory == null : return true
 var names = Array ( directory . get_directories ( ) )
 names . sort_custom ( func ( a , b ) : return ProfileCatalog . slot_index ( a ) < ProfileCatalog . slot_index ( b ) )
 var validator = SaveValidator . new ( library )
 for name in names :
  if ProfileCatalog . slot_index ( name ) < 0 : continue
  var old = SaveStore . new ( base . path_join ( name ) )
  if not old . open ( false ) : return _fail ( "存档 %d 无法读取，公用仓库迁移未提交。" % ( ProfileCatalog . slot_index ( name ) + 1 ) )
  if old . state . is_empty ( ) : continue
  var items : Variant = old . state . get ( "storage_inventory" , { } )
  var equipment : Variant = old . state . get ( "storage_equipment" , [ ] )
  if not validator . valid_inventory ( items ) or not equipment is Array or equipment . any ( func ( item ) : return not validator . equipment_error ( item ) . is_empty ( ) ) :
   return _fail ( "存档仓库数据校验失败，原文件已保留。" )
  _merge_legacy ( migrated , old . state , false )
 if migrated . established : return commit ( migrated )
 return true
func _recover_pending ( ) -> bool :
 var path = ProjectSettings . globalize_path ( base . path_join ( PENDING_FILE ) )
 if not FileAccess . file_exists ( path ) : return true
 var record = _read_record ( path )
 if record . is_empty ( ) : return _fail ( "仓库转移记录损坏，原文件已保留。" )
 var character : Dictionary = record . character
 if not character . get ( "slot" ) is String or ProfileCatalog . slot_index ( character . slot ) < 0 or not character . get ( "token" ) is String or not SaveValidator . integer ( character . get ( "revision" ) , 1 ) :
  return _fail ( "仓库转移记录无效，原文件已保留。" )
 if int ( record . revision ) > revision :
  var saved = SaveStore . new ( base . path_join ( character . slot ) )
  if not saved . open ( false ) : return _fail ( "仓库转移引用的角色存档无法读取。" )
  if saved . revision >= int ( character . revision ) and saved . state . get ( COMMIT_KEY ) == character . token :
   state = record . state
   revision = int ( record . revision )
   pending = DirAccess . rename_absolute ( path , ProjectSettings . globalize_path ( _record_path ( revision ) ) ) != OK
   return true
 pending = DirAccess . remove_absolute ( path ) != OK
 return true
func writable ( ) -> bool :
 if pending : return _fail ( "上次仓库操作仍在保存，请稍后重试。" )
 return true
func commit ( snapshot : Dictionary ) -> bool :
 if not writable ( ) : return false
 EquipmentLevelMigrationRules . migrate_warehouse ( library , snapshot )
 _fill_waiting ( snapshot )
 if not _write_record ( _record_path ( revision + 1 ) , snapshot , revision + 1 ) :
  return _fail ( "公用仓库保存失败，原仓库已保留。" )
 state = snapshot
 revision += 1
 return true
func commit_with_profile ( store : SaveStore , next : Dictionary , snapshot : Dictionary ) -> bool :
 if not writable ( ) : return false
 var name = store . directory . get_file ( )
 if store . retired or ProfileCatalog . slot_index ( name ) < 0 or store . directory != base . path_join ( name ) :
  return _fail ( "当前角色存档已变化，请重新打开仓库。" )
 var on_disk = SaveStore . new ( store . directory )
 if not on_disk . open ( false ) or on_disk . revision != store . revision :
  return _fail ( "当前角色存档已变化，请重新打开仓库。" )
 snapshot . established = true
 EquipmentLevelMigrationRules . migrate_warehouse ( library , snapshot )
 _fill_waiting ( snapshot )
 var token = Crypto . new ( ) . generate_random_bytes ( 16 ) . hex_encode ( )
 var path = base . path_join ( PENDING_FILE )
 var character = { "slot" : name , "revision" : store . revision + 1 , "token" : token }
 if token . is_empty ( ) or FileAccess . file_exists ( path ) or not _write_record ( path , snapshot , revision + 1 , character ) :
  return _fail ( "仓库转移无法保存，物品未移动。" )
 remove_private_storage ( next )
 next [ COMMIT_KEY ] = token
 var absolute = ProjectSettings . globalize_path ( path )
 if not store . commit ( next ) :
  pending = DirAccess . remove_absolute ( absolute ) != OK
  return _fail ( store . last_error )
 state = snapshot
 revision += 1
 pending = DirAccess . rename_absolute ( absolute , ProjectSettings . globalize_path ( _record_path ( revision ) ) ) != OK
 return true
func _fail ( message : String ) -> bool :
 last_error = message
 return false
