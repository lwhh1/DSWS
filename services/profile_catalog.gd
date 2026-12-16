class_name ProfileCatalog
extends RefCounted
const DEFAULT_VISIBLE = 6
const MAX_SLOTS = 50
const FRONTEND_KEYS = [ "sound" , "music" , "fixed_joystick" , "vibration" , "auto_pickup" ]
var root : String
var last_error : String = ""
var cleanup_error : String = ""
var visible_count : int = DEFAULT_VISIBLE
var layout_error : String = ""
func _init ( base : String = "user://profiles" ) -> void :
 root = base
 var path = root . path_join ( "slots.json" )
 if FileAccess . file_exists ( path ) :
  var parser = JSON . new ( )
  if parser . parse ( FileAccess . get_file_as_string ( path ) ) == OK and parser . data is Dictionary :
   var value : Variant = parser . data . get ( "visible" )
   if ( value is int or value is float ) and value >= 1 and value <= MAX_SLOTS and float ( value ) == floorf ( float ( value ) ) :
    visible_count = int ( value )
    return
  layout_error = "格数设置无法读取，暂显示六格，角色文件仍保留。"
static func slot_name ( index : int ) -> String :
 return "main" if index == 0 else "slot_%d" % ( index + 1 )
static func slot_index ( name : String ) -> int :
 if name == "main" : return 0
 if not name . begins_with ( "slot_" ) : return -1
 var number = name . substr ( 5 )
 if not number . is_valid_int ( ) or number . length ( ) > 2 : return -1
 var value = int ( number )
 return value - 1 if value >= 2 and value <= MAX_SLOTS and str ( value ) == number else -1
func set_visible_count ( value : int ) -> bool :
 last_error = ""
 if value < 1 or value > MAX_SLOTS :
  last_error = "存档格数可在1至%d格之间调整。" % MAX_SLOTS
  return false
 if value == visible_count and layout_error . is_empty ( ) : return true
 var absolute = ProjectSettings . globalize_path ( root )
 if DirAccess . make_dir_recursive_absolute ( absolute ) != OK :
  last_error = "无法保存格数设置，原设置保持不变。"
  return false
 var path = absolute . path_join ( "slots.json" )
 var file = FileAccess . open ( path + ".tmp" , FileAccess . WRITE )
 if file == null :
  last_error = "无法写入格数设置，原设置保持不变。"
  return false
 file . store_string ( JSON . stringify ( { "version" : 1 , "visible" : value } ) )
 file . flush ( )
 var error = file . get_error ( )
 file . close ( )
 if error != OK or DirAccess . rename_absolute ( path + ".tmp" , path ) != OK :
  last_error = "格数设置保存失败，原设置保持不变。"
  return false
 visible_count = value
 layout_error = ""
 return true
static func active_slot_name ( base : String = "user://profiles" ) -> String :
 var path = base . path_join ( "active_slot.txt" )
 var selection = FileAccess . get_file_as_string ( path ) if FileAccess . file_exists ( path ) else "main"
 return selection if slot_index ( selection ) >= 0 else "main"
static func active_directory ( ) -> String :
 return "user://profiles/" + active_slot_name ( )
func frontend_settings ( store : SaveStore ) -> Dictionary :
 var settings : Dictionary = store . state . get ( "settings" , SaveStore . fresh_state ( ) . settings ) . duplicate ( true )
 if store . state . is_empty ( ) :
  var preferences = ConfigFile . new ( )
  if preferences . load ( root . path_join ( "frontend_settings.cfg" ) ) == OK :
   for key in FRONTEND_KEYS :
    settings [ key ] = bool ( preferences . get_value ( "settings" , key , settings . get ( key , key not in [ "vibration" , "auto_pickup" ] ) ) )
 return settings
func read_slots ( current : SaveStore = null , previous : Array [ SaveStore ] = [ ] ) -> Array [ SaveStore ] :
 var count = visible_count
 var directory = DirAccess . open ( root )
 if directory != null :
  for name in directory . get_directories ( ) : count = maxi ( count , slot_index ( name . trim_suffix ( ".deleted" ) ) + 1 )
 if FileAccess . file_exists ( root . path_join ( "active_slot.txt" ) ) :
  count = maxi ( count , slot_index ( FileAccess . get_file_as_string ( root . path_join ( "active_slot.txt" ) ) ) + 1 )
 var result : Array [ SaveStore ] = [ ]
 for index in count :
  var name = slot_name ( index )
  var path = root . path_join ( name )
  var store : SaveStore
  if current != null and not current . retired and current . directory == path : store = current
  elif index < previous . size ( ) and not previous [ index ] . retired and previous [ index ] . directory == path : store = previous [ index ]
  else :
   store = SaveStore . new ( path )
   store . open ( false )
  _purge_deleted ( path + ".deleted" )
  result . append ( store )
 return result
func erase ( store : SaveStore , content : LegacyLibrary = null ) -> bool :
 last_error = ""
 cleanup_error = ""
 var name = store . directory . get_file ( )
 if slot_index ( name ) < 0 or store . directory != root . path_join ( name ) or store . state . is_empty ( ) or store . retired :
  last_error = "请选择需要删除的存档。"
  return false
 if content != null :
  var warehouse = SharedWarehouse . for_slot ( content , store )
  if warehouse != null and ( not warehouse . open ( ) or not warehouse . writable ( ) ) :
   last_error = warehouse . last_error
   return false
 last_error = HeroUnlockStore . preserve_before_replacing ( store )
 if not last_error . is_empty ( ) : return false
 var source = ProjectSettings . globalize_path ( store . directory )
 var removed = source + ".deleted"
 if not _purge_deleted ( removed ) :
  last_error = "无法清理上次删除的文件，当前存档已保留。"
  return false
 var error = DirAccess . rename_absolute ( source , removed )
 if error != OK :
  last_error = "无法删除存档，原存档已保留：%d" % error
  return false
 store . retired = true
 store . state = { }
 store . revision = 0
 _purge_deleted ( removed )
 return true
func _purge_deleted ( path : String ) -> bool :
 var absolute = ProjectSettings . globalize_path ( path )
 var name = absolute . get_file ( ) . trim_suffix ( ".deleted" )
 if slot_index ( name ) < 0 or absolute != ProjectSettings . globalize_path ( root . path_join ( name ) + ".deleted" ) : return false
 if FileAccess . file_exists ( absolute ) : return false
 if not DirAccess . dir_exists_absolute ( absolute ) : return true
 var directory = DirAccess . open ( absolute )
 if directory == null : return false
 for filename in directory . get_files ( ) :
  var error = directory . remove ( filename )
  if error != OK :
   cleanup_error = "删除后的文件清理失败：%s (%d)" % [ absolute . path_join ( filename ) , error ]
   return false
 var error = DirAccess . remove_absolute ( absolute )
 if error != OK : cleanup_error = "删除后的目录清理失败：%s (%d)" % [ absolute , error ]
 return error == OK
func activate ( store : SaveStore ) -> bool :
 var name = store . directory . get_file ( )
 if store . directory != root . path_join ( name ) or slot_index ( name ) < 0 or store . state . is_empty ( ) : return false
 var path = root . path_join ( "active_slot.txt" )
 var file = FileAccess . open ( path + ".tmp" , FileAccess . WRITE )
 if file == null : return false
 file . store_string ( name )
 file . flush ( )
 var error = file . get_error ( )
 file . close ( )
 if error != OK : return false
 return DirAccess . rename_absolute ( ProjectSettings . globalize_path ( path + ".tmp" ) , ProjectSettings . globalize_path ( path ) ) == OK
