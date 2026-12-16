class_name LegacySavePage
extends LegacyForm
signal closed
signal profile_requested ( store : SaveStore )
signal profile_previewed ( store : SaveStore )
signal profile_imported ( store : SaveStore )
signal profile_deleted ( store : SaveStore )
signal hero_selection_opened ( slot_index : int )
var catalog : ProfileCatalog
var stores : Array [ SaveStore ] = [ ]
var selected : int = 0
var transfer : SaveTransfer
var bridge : Object
var pending_id : int = 0
var operation : String = ""
var staged_export : String = ""
var candidate : Dictionary = { }
var candidate_revision : int = 0
var busy : bool = false
var cards = ProfileSlotList . new ( )
var status_label : Label
var export_button : Button
var import_button : Button
var start_button : Button
var back_button : Button
var delete_button : Button
var rename_button : Button
var add_slot_button : Button
var remove_slot_button : Button
var count_label : Label
var selected_label : Label
var dialog : FileDialog
var confirmation : LegacyConfirmation
var rename_dialog : ProfileRenameDialog
var unlocks : HeroUnlockStore
var hero_select : LegacyHeroSelect
var new_profile_settings : Dictionary = { }
var allow_play : Callable
var _frame_ready : bool = false
var _direct_hero : bool = false
var pending_visible_count : int = 0
var _layout_pending : bool = false
func open ( content : LegacyLibrary , current : SaveStore , empty_start_slot : int = -1 ) -> void :
 configure ( content , 7 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 catalog = ProfileCatalog . new ( current . directory . get_base_dir ( ) )
 stores = catalog . read_slots ( current )
 unlocks = HeroUnlockStore . new ( catalog . root )
 unlocks . open ( stores )
 selected = clampi ( stores . find ( current ) , 0 , catalog . visible_count - 1 )
 transfer = SaveTransfer . new ( content )
 construction_section ( "profile_catalog" )
 add_child ( cards )
 cards . slot_pressed . connect ( _card_pressed )
 cards . scroll_ended . connect ( _emit_layout )
 cards . focus_applied . connect ( _emit_layout )
 if Engine . has_singleton ( "DSXYSaveTransfer" ) :
  bridge = Engine . get_singleton ( "DSXYSaveTransfer" )
  bridge . connect ( "transfer_result" , _native_result , CONNECT_DEFERRED )
 _direct_hero = empty_start_slot >= 0 and stores . all ( func ( store ) : return store . state . is_empty ( ) and store . last_error . is_empty ( ) )
 if _direct_hero : selected = clampi ( empty_start_slot , 0 , catalog . visible_count - 1 )
func _ready ( ) -> void :
 if _direct_hero : _show_hero_select ( )
 else : _build_frame ( )
func _build_frame ( ) -> void :
 _frame_ready = true
 if is_inside_tree ( ) : configure ( library , 7 )
 mouse_filter = Control . MOUSE_FILTER_STOP
 var shade = ColorRect . new ( )
 shade . color = Color ( "07111e" )
 shade . size = size
 shade . mouse_filter = Control . MOUSE_FILTER_IGNORE
 shade . z_index = -3
 add_child ( shade )
 GameDisplay . keep_covered ( shade )
 var panel = ProfilePageSkin . artwork ( self , "panel" , Rect2 ( 95 , 24 , 1090 , 680 ) )
 panel . z_index = -2
 ProfilePageSkin . heading ( self , "存档选择" , Rect2 ( 420 , 48 , 440 , 60 ) , 36 )
 back_button = ProfilePageSkin . button ( self , "返回" , Rect2 ( 1046 , 70 , 98 , 42 ) , request_close )
 add_slot_button = ProfilePageSkin . button ( self , "增加存档格" , Rect2 ( 135 , 146 , 148 , 44 ) , func ( ) : _change_slots ( 1 ) )
 remove_slot_button = ProfilePageSkin . button ( self , "减少存档格" , Rect2 ( 295 , 146 , 148 , 44 ) , func ( ) : _change_slots ( -1 ) )
 count_label = ProfilePageSkin . label ( self , "" , Rect2 ( 455 , 146 , 207 , 44 ) , 18 , ProfilePageSkin . MUTED )
 count_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 export_button = ProfilePageSkin . button ( self , "导出存档" , Rect2 ( 674 , 146 , 144 , 44 ) , _export )
 import_button = ProfilePageSkin . button ( self , "导入存档" , Rect2 ( 830 , 146 , 144 , 44 ) , _import )
 delete_button = ProfilePageSkin . button ( self , "删除角色" , Rect2 ( 986 , 146 , 144 , 44 ) , _delete )
 cards . position = Vector2 ( 135 , 210 )
 cards . size = Vector2 ( 1010 , 356 )
 selected_label = ProfilePageSkin . label ( self , "" , Rect2 ( 135 , 584 , 425 , 56 ) , 20 )
 selected_label . add_theme_color_override ( "font_outline_color" , Color ( "07111e" ) )
 selected_label . add_theme_constant_override ( "outline_size" , 4 )
 rename_button = ProfilePageSkin . button ( self , "修改名字" , Rect2 ( 718 , 584 , 178 , 58 ) , _rename )
 start_button = ProfilePageSkin . button ( self , "继续游戏" , Rect2 ( 920 , 584 , 224 , 58 ) , _start )
 ProfilePageSkin . skin_button ( start_button , "继续游戏" , true )
 start_button . add_theme_font_size_override ( "font_size" , 24 )
 status_label = ProfilePageSkin . label ( self , "" , Rect2 ( 135 , 114 , 1010 , 26 ) , 16 , ProfilePageSkin . MUTED )
 status_label . horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 status_label . clip_text = true
 status_label . max_lines_visible = 1
 status_label . text_overrun_behavior = TextServer . OVERRUN_TRIM_ELLIPSIS
 construction_section ( "reference_frame_and_actions" )
 _refresh_cards ( )
 cards . focus_slot . call_deferred ( selected )
 construction_section ( "cards" )
 _status ( "点选一个存档格，再继续游戏、创建角色或导入存档。" if unlocks . ready else unlocks . last_error )
 if not catalog . layout_error . is_empty ( ) : _status ( catalog . layout_error )
 construction_section ( "status" )
 if is_inside_tree ( ) : PresentationTiming . observe ( self , "LegacySavePage" , _construction_started , 7 )
 _emit_layout . call_deferred ( )
func _refresh_cards ( ) -> void :
 if not _frame_ready : return
 cards . show_slots ( stores , catalog . visible_count , selected , busy )
 var occupied = 0
 var hidden = 0
 for index in stores . size ( ) :
  if not stores [ index ] . state . is_empty ( ) :
   occupied += 1
   if index >= catalog . visible_count : hidden += 1
 count_label . text = "%d格 · %d个角色" % [ catalog . visible_count , occupied ]
 if hidden > 0 : count_label . text += "\n已收起%d个角色" % hidden
 var state = stores [ selected ] . state
 selected_label . text = "当前选中：存档 %d\n%s" % [ selected + 1 , "空存档，可创建或导入" if state . is_empty ( ) else "%s · %d级" % [ SaveTransfer . HERO_NAMES [ int ( state . hero ) ] , int ( state . level ) ] ]
 _set_busy ( busy )
 _emit_layout . call_deferred ( )
func _select ( index : int ) -> void :
 if busy or index < 0 or index >= catalog . visible_count : return
 selected = index
 _refresh_cards ( )
 _status ( "存档 %d 已选择" % ( index + 1 ) )
 profile_previewed . emit ( stores [ index ] )
func _card_pressed ( index : int ) -> void :
 if busy : return
 _select ( index )
func _set_busy ( value : bool ) -> void :
 busy = value
 if not _frame_ready : return
 export_button . disabled = busy or stores [ selected ] . state . is_empty ( )
 import_button . disabled = busy or not stores [ selected ] . last_error . is_empty ( )
 start_button . disabled = busy or not stores [ selected ] . last_error . is_empty ( )
 start_button . text = "创建角色" if stores [ selected ] . state . is_empty ( ) else "继续游戏"
 delete_button . disabled = busy or stores [ selected ] . state . is_empty ( )
 rename_button . disabled = busy or stores [ selected ] . state . is_empty ( ) or not stores [ selected ] . last_error . is_empty ( )
 back_button . disabled = busy
 add_slot_button . disabled = busy or catalog . visible_count >= ProfileCatalog . MAX_SLOTS
 remove_slot_button . disabled = busy or catalog . visible_count <= 1
 cards . show_slots ( stores , catalog . visible_count , selected , busy )
func _change_slots ( delta : int ) -> void :
 if busy : return
 var target = catalog . visible_count + delta
 if delta < 0 and target >= 1 and ( not stores [ target ] . state . is_empty ( ) or not stores [ target ] . last_error . is_empty ( ) ) :
  pending_visible_count = target
  operation = "resize"
  _set_busy ( true )
  confirmation = LegacyConfirmation . new ( )
  confirmation . _build ( library , Vector2 ( 500 , 260 ) )
  confirmation . body . size . x = 480
  var info = "该位置的原文件会保留。" if stores [ target ] . state . is_empty ( ) else "%s · %d级" % [ SaveTransfer . HERO_NAMES [ int ( stores [ target ] . state . hero ) ] , int ( stores [ target ] . state . level ) ]
  confirmation . body . text = "[center]收起存档 %d？\n[color=#f8d58a]%s[/color]\n角色不会删除，增加格子即可恢复。[/center]" % [ target + 1 , info ]
  add_child ( confirmation )
  confirmation . confirmed . connect ( func ( ) : _apply_slot_count ( pending_visible_count ) )
  confirmation . cancelled . connect ( func ( ) : _finish ( "已取消，存档格保持不变。" ) )
  _status ( "请确认是否收起末尾的角色格。" )
 else : _apply_slot_count ( target )
func _apply_slot_count ( value : int ) -> void :
 var previous = catalog . visible_count
 if not catalog . set_visible_count ( value ) :
  _finish ( catalog . last_error )
  return
 stores = catalog . read_slots ( null , stores )
 selected = value - 1 if value > previous else mini ( selected , value - 1 )
 _finish ( "已增加存档 %d。" % value if value > previous else "已收起末尾格子，原角色仍保留。" )
 _refresh_cards ( )
 cards . focus_slot . call_deferred ( selected )
 print ( "DSXY_PROFILE_SLOTS visible=%d selected=%d" % [ value , selected + 1 ] )
func _emit_layout ( ) -> void :
 if _layout_pending or not _frame_ready or not is_inside_tree ( ) : return
 _layout_pending = true
 _write_layout . call_deferred ( )
func _write_layout ( ) -> void :
 _layout_pending = false
 if not is_inside_tree ( ) or is_queued_for_deletion ( ) : return
 var actions = { }
 var controls = { "back" : back_button , "start" : start_button , "export" : export_button , "import" : import_button , "delete" : delete_button , "rename" : rename_button , "add" : add_slot_button , "remove" : remove_slot_button }
 for key in controls :
  var button : Button = controls [ key ]
  var point = button . get_global_rect ( ) . get_center ( )
  actions [ key ] = [ point . x , point . y ]
 var slots = { }
 for index in cards . visible_cards :
  var card = cards . visible_cards [ index ]
  var point = cards . global_position + card . position + card . size * 0.5 - Vector2 ( 0 , cards . scroll_vertical )
  if cards . get_global_rect ( ) . has_point ( point ) : slots [ str ( index + 1 ) ] = [ point . x , point . y ]
 print ( "DSXY_PROFILE_LAYOUT " + JSON . stringify ( { "visible_count" : catalog . visible_count , "selected" : selected + 1 , "actions" : actions , "slots" : slots , "scroll_y" : cards . scroll_vertical } ) )
func _status ( message : String ) -> void :
 if is_instance_valid ( status_label ) : status_label . text = message
 elif is_instance_valid ( hero_select ) : hero_select . show_message ( message )
 print ( "DSXY_SAVE_TRANSFER " + message )
func _next_request ( kind : String ) -> void :
 var root = get_tree ( ) . root
 pending_id = int ( root . get_meta ( "save_transfer_request" , 0 ) ) + 1
 root . set_meta ( "save_transfer_request" , pending_id )
 operation = kind
 _set_busy ( true )
func _export ( ) -> void :
 if busy : return
 _next_request ( "export" )
 staged_export = stores [ selected ] . directory + "/transfer_export.sav"
 var result = transfer . write_profile ( staged_export , stores [ selected ] , unlocks . export_state ( stores [ selected ] . state ) )
 if not result . ok :
  _finish ( result . message )
  return
 var filename = "斗神无双西游_存档%d_%s.sav" % [ selected + 1 , Time . get_datetime_string_from_system ( ) . replace ( ":" , "-" ) ]
 _status ( "请选择导出文件的保存位置。" )
 if bridge != null :
  bridge . open_export ( pending_id , ProjectSettings . globalize_path ( staged_export ) , filename )
 elif OS . has_feature ( "android" ) :
  _finish ( "系统文件选择器不可用，请重新启动游戏后再试。" )
 else :
  _export_dialog ( filename )
func _import ( ) -> void :
 if busy : return
 _next_request ( "import" )
 _status ( "请选择本游戏的 .sav 存档，自动识别加密档和旧版明文档。" )
 if bridge != null : bridge . open_import ( pending_id )
 elif OS . has_feature ( "android" ) : _finish ( "系统文件选择器不可用，请重新启动游戏后再试。" )
 else : _import_dialog ( )
func _desktop_dialog ( mode : FileDialog . FileMode , filename : String ) -> void :
 dialog = FileDialog . new ( )
 dialog . use_native_dialog = false
 dialog . access = FileDialog . ACCESS_FILESYSTEM
 dialog . file_mode = mode
 dialog . filters = PackedStringArray ( [ "*.sav ; 斗神无双西游存档" ] )
 dialog . current_file = filename
 add_child ( dialog )
 dialog . file_selected . connect ( func ( path : String ) :
  if operation == "export" :
   var result = transfer . write_profile ( path , stores [ selected ] , unlocks . export_state ( stores [ selected ] . state ) )
   _finish ( result . message )
  else : _inspect_import ( path ) )
 dialog . canceled . connect ( func ( ) : _finish ( "已取消，当前存档保持不变。" ) )
 dialog . popup_centered_ratio ( 0.8 )
const TRANSFER_DIR = "user://exports"
func _ensure_transfer_dir ( ) -> void :
 DirAccess . make_dir_recursive_absolute ( ProjectSettings . globalize_path ( TRANSFER_DIR ) )
func _sanitize_name ( raw : String ) -> String :
 var name : String = raw . strip_edges ( )
 name = name . validate_filename ( )
 if name . is_empty ( ) : return ""
 if name . length ( ) > 80 : name = name . substr ( 0 , 80 )
 if not name . to_lower ( ) . ends_with ( ".sav" ) : name += ".sav"
 return name
func _export_dialog ( suggested : String ) -> void :
 _ensure_transfer_dir ( )
 var panel := ConfirmationDialog . new ( )
 panel . title = "导出存档"
 panel . ok_button_text = "导出"
 panel . min_size = Vector2i ( 640 , 220 )
 var box := VBoxContainer . new ( )
 box . add_theme_constant_override ( "separation" , 10 )
 var hint := Label . new ( )
 hint . text = "文件名可自定义；导出到 文件 App → DSWS → exports"
 hint . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 hint . custom_minimum_size = Vector2 ( 580 , 0 )
 var edit := LineEdit . new ( )
 edit . text = suggested
 edit . custom_minimum_size = Vector2 ( 580 , 40 )
 edit . virtual_keyboard_enabled = true
 edit . virtual_keyboard_show_on_focus = true
 edit . virtual_keyboard_type = LineEdit . KEYBOARD_TYPE_DEFAULT
 edit . keep_editing_on_text_submit = false
 box . add_child ( hint )
 box . add_child ( edit )
 panel . add_child ( box )
 panel . register_text_enter ( edit )
 edit . text_submitted . connect ( func ( _text : String ) :
  edit . release_focus ( )
  DisplayServer . virtual_keyboard_hide ( ) )
 panel . confirmed . connect ( func ( ) :
  var name := _sanitize_name ( edit . text )
  if name . is_empty ( ) :
   _finish ( "文件名不能为空。" )
  else :
   var path := TRANSFER_DIR . path_join ( name )
   var result = transfer . write_profile ( path , stores [ selected ] , unlocks . export_state ( stores [ selected ] . state ) )
   if result . ok :
    _finish ( "已导出：文件 App → DSWS → exports → " + name )
   else :
    _finish ( result . message )
  panel . queue_free ( ) )
 panel . canceled . connect ( func ( ) :
  panel . queue_free ( )
  _finish ( "已取消，当前存档保持不变。" ) )
 add_child ( panel )
 panel . popup_centered ( )
func _transfer_files ( ) -> PackedStringArray :
 var found := PackedStringArray ( )
 for base_dir : String in [ TRANSFER_DIR , "user://" ] :
  var dir = DirAccess . open ( base_dir )
  if dir == null : continue
  for file in dir . get_files ( ) :
   if not file . to_lower ( ) . ends_with ( ".sav" ) : continue
   var full : String = base_dir . path_join ( file )
   if not found . has ( full ) : found . append ( full )
 return found
func _import_dialog ( ) -> void :
 _ensure_transfer_dir ( )
 var files := _transfer_files ( )
 var panel := ConfirmationDialog . new ( )
 panel . title = "导入存档"
 panel . ok_button_text = "导入"
 panel . min_size = Vector2i ( 660 , 440 )
 var box := VBoxContainer . new ( )
 box . add_theme_constant_override ( "separation" , 10 )
 var hint := Label . new ( )
 hint . text = "把 .sav 放到 文件 App → DSWS → exports，然后在这里选择（可放多份不同名字的存档）"
 hint . autowrap_mode = TextServer . AUTOWRAP_WORD_SMART
 hint . custom_minimum_size = Vector2 ( 600 , 0 )
 var list := ItemList . new ( )
 list . custom_minimum_size = Vector2 ( 600 , 300 )
 list . allow_reselect = true
 for path in files :
  var index := list . add_item ( path . get_file ( ) )
  list . set_item_metadata ( index , path )
  list . set_item_tooltip ( index , path )
 if files . is_empty ( ) :
  list . add_item ( "（exports 里还没有 .sav 文件）" )
  list . set_item_selectable ( 0 , false )
 var refresh := Button . new ( )
 refresh . text = "刷新列表"
 box . add_child ( hint )
 box . add_child ( list )
 box . add_child ( refresh )
 panel . add_child ( box )
 refresh . pressed . connect ( func ( ) :
  panel . queue_free ( )
  _import_dialog ( ) )
 panel . confirmed . connect ( func ( ) :
  var picked := list . get_selected_items ( )
  if picked . is_empty ( ) :
   _finish ( "请先选择一个存档文件。" )
   return
  var path := str ( list . get_item_metadata ( picked [ 0 ] ) )
  panel . queue_free ( )
  _inspect_import ( path ) )
 panel . canceled . connect ( func ( ) :
  panel . queue_free ( )
  _finish ( "已取消，当前存档保持不变。" ) )
 add_child ( panel )
 panel . popup_centered ( )
func _native_result ( id : int , status : String , path : String , error : String ) -> void :
 if id != pending_id :
  if status == "selected" and bridge != null : bridge . release_import ( id )
  return
 match status :
  "selected" :
   if operation != "import" : return
   pending_id = 0
   _inspect_import ( path )
   bridge . release_import ( id )
  "exported" :
   if operation == "export" : _finish ( "存档已导出。" )
  "cancelled" : _finish ( "已取消，当前存档保持不变。" )
  _ : _finish ( error if not error . is_empty ( ) else "存档传输失败，请重试。" )
func _inspect_import ( path : String ) -> void :
 var result = transfer . inspect ( path )
 if not result . ok :
  _finish ( result . message )
  return
 candidate = result . state
 candidate_revision = stores [ selected ] . revision
 confirmation = LegacyConfirmation . new ( )
 confirmation . _build ( library , Vector2 ( 520 , 350 ) )
 var shade = ColorRect . new ( )
 shade . color = Color ( 0 , 0 , 0 , 0.55 )
 shade . size = size
 shade . z_index = -1
 shade . mouse_filter = Control . MOUSE_FILTER_IGNORE
 confirmation . add_child ( shade )
 confirmation . body . size . x = 500
 var scope = "将覆盖此位置，覆盖前会自动备份。" if not stores [ selected ] . state . is_empty ( ) else "将导入当前空位。"
 if candidate . has ( SharedWarehouse . BACKUP_KEY ) : scope += "\n备份中的公用仓库在本机首次建立时恢复。"
 confirmation . body . text = "[center]导入到存档 %d？\n[color=#fcff00]%s[/color]\n[font_size=20]%s[/font_size][/center]" % [
  selected + 1 , SaveTransfer . description ( library , candidate ) , scope ]
 add_child ( confirmation )
 confirmation . confirmed . connect ( _confirm_import )
 confirmation . cancelled . connect ( func ( ) : _finish ( "已取消导入，当前存档保持不变。" ) )
 _status ( "文件已校验，请确认导入。" )
func _confirm_import ( ) -> void :
 if candidate . is_empty ( ) : return
 var store = stores [ selected ]
 var result = transfer . import_confirmed ( store , candidate , candidate_revision )
 _finish ( result . message )
 if result . ok :
  if unlocks . ready and not unlocks . merge_profile ( store . state ) : _status ( unlocks . last_error )
  _refresh_cards ( )
  profile_imported . emit ( store )
func _finish ( message : String ) -> void :
 pending_id = 0
 pending_visible_count = 0
 operation = ""
 candidate . clear ( )
 if not staged_export . is_empty ( ) :
  DirAccess . remove_absolute ( ProjectSettings . globalize_path ( staged_export ) )
  staged_export = ""
 if is_instance_valid ( dialog ) : dialog . queue_free ( )
 _set_busy ( false )
 _status ( message )
func _rename ( ) -> void :
 var store = stores [ selected ]
 if busy or store . state . is_empty ( ) or not store . last_error . is_empty ( ) : return
 operation = "rename"
 candidate_revision = store . revision
 _set_busy ( true )
 rename_dialog = ProfileRenameDialog . new ( )
 rename_dialog . open ( str ( store . state . get ( "hero_name" , "" ) ) , selected + 1 )
 rename_dialog . confirmed . connect ( _confirm_rename )
 rename_dialog . cancelled . connect ( func ( ) : _finish_rename ( "已取消改名。" ) )
 add_child ( rename_dialog )
func _confirm_rename ( value : String ) -> void :
 if operation != "rename" or not is_instance_valid ( rename_dialog ) : return
 var store = stores [ selected ]
 if store . revision != candidate_revision or store . state . is_empty ( ) :
  _finish_rename ( "存档已发生变化，请重新选择。" )
  return
 var error = ProfileRenameDialog . validate_name ( value )
 if not error . is_empty ( ) :
  rename_dialog . show_error ( error )
  return
 var hero_name = value . strip_edges ( )
 if hero_name == str ( store . state . get ( "hero_name" , "" ) ) :
  _finish_rename ( "名字未改变。" )
  return
 var next = store . state . duplicate ( true )
 if not next . has ( "hero_name" ) : ProfileService . complete ( library , next )
 next . hero_name = hero_name
 if not store . commit ( next ) :
  var write_error = store . last_error
  store . last_error = ""
  rename_dialog . show_error ( "保存失败，请重试。" + write_error )
  return
 _finish_rename ( "存档 %d 已改名为「%s」。" % [ selected + 1 , hero_name ] )
 _refresh_cards ( )
 profile_previewed . emit ( store )
 print ( "DSXY_PROFILE_RENAMED " + JSON . stringify ( { "slot" : selected + 1 , "revision" : store . revision } ) )
func _finish_rename ( message : String ) -> void :
 if is_instance_valid ( rename_dialog ) :
  rename_dialog . dismiss ( )
  rename_dialog = null
 _finish ( message )
func _start ( ) -> void :
 if busy : return
 var store = stores [ selected ]
 if allow_play . is_valid ( ) and not allow_play . call ( store ) : return
 if store . state . is_empty ( ) :
  _show_hero_select ( )
  return
 if not catalog . activate ( store ) :
  _status ( "无法保存当前存档选择，请检查剩余空间。" )
  return
 profile_requested . emit ( store )
func _delete ( ) -> void :
 if busy or stores [ selected ] . state . is_empty ( ) : return
 operation = "delete"
 candidate_revision = stores [ selected ] . revision
 _set_busy ( true )
 confirmation = LegacyConfirmation . new ( )
 confirmation . _build ( library , Vector2 ( 400 , 200 ) )
 confirmation . body . text = "[center]" + str ( library . read_json ( "ui/strings.json" ) . GT_GAME_DELET_HERO ) + "[/center]"
 add_child ( confirmation )
 confirmation . confirmed . connect ( _confirm_delete )
 confirmation . cancelled . connect ( func ( ) : _finish ( "已取消删除。" ) )
 _status ( "请确认是否删除所选存档。" )
func _confirm_delete ( ) -> void :
 var store = stores [ selected ]
 if operation != "delete" or store . revision != candidate_revision :
  _finish ( "存档已发生变化，请重新选择。" )
  return
 if not catalog . erase ( store , library ) :
  _finish ( catalog . last_error )
  return
 stores [ selected ] = SaveStore . new ( store . directory )
 _finish ( "存档已删除。" )
 _refresh_cards ( )
 profile_deleted . emit ( store )
 print ( "DSXY_PROFILE_DELETED slot=%s cleanup=%s" % [ store . directory . get_file ( ) , catalog . cleanup_error ] )
func request_close ( ) -> void :
 if is_instance_valid ( hero_select ) and hero_select . visible :
  hero_select . request_close ( )
 elif is_instance_valid ( rename_dialog ) :
  _finish_rename ( "已取消改名。" )
 elif is_instance_valid ( confirmation ) :
  confirmation . queue_free ( )
  var message = "已取消导入，当前存档保持不变。"
  if operation == "delete" : message = "已取消删除。"
  elif operation == "resize" : message = "已取消，存档格保持不变。"
  _finish ( message )
 elif not busy : closed . emit ( )
func _show_hero_select ( ) -> void :
 if busy or not stores [ selected ] . state . is_empty ( ) or not stores [ selected ] . last_error . is_empty ( ) : return
 var show_started = Time . get_ticks_usec ( )
 _set_busy ( true )
 hero_selection_opened . emit ( selected )
 if is_instance_valid ( hero_select ) :
  hero_select . show ( )
  hero_select . process_mode = Node . PROCESS_MODE_INHERIT
  hero_select . _random_name ( )
  hero_select . select ( 1 )
  PresentationTiming . observe ( hero_select , "LegacyHeroSelect" , show_started , 1 , { "reused_in_save_page" : true } )
  return
 hero_select = LegacyHeroSelect . new ( )
 hero_select . open ( library )
 hero_select . _construction_started = show_started
 hero_select . z_index = 100
 add_child ( hero_select )
 hero_select . closed . connect ( func ( ) :
  hero_select . hide ( )
  hero_select . process_mode = Node . PROCESS_MODE_DISABLED
  _set_busy ( false )
  if not _frame_ready : _build_frame ( )
  else : _refresh_cards ( )
  _status ( "空存档 %d：开始可新建角色，也可导入已有存档。" % ( selected + 1 ) ) )
 hero_select . create_requested . connect ( _create_hero )
func _create_hero ( hero : int , hero_name : String ) -> void :
 var store = stores [ selected ]
 if allow_play . is_valid ( ) and not allow_play . call ( store ) : return
 if not store . state . is_empty ( ) or not store . last_error . is_empty ( ) or not HeroUnlockStore . valid_hero ( hero ) : return
 var next = ProfileService . new_hero ( library , hero , hero_name )
 if not new_profile_settings . is_empty ( ) : next . settings . merge ( new_profile_settings , true )
 next = unlocks . export_state ( next )
 if not store . commit ( next ) :
  hero_select . show_message ( store . last_error )
  return
 if not catalog . activate ( store ) :
  hero_select . show_message ( "角色已保存，但未能切换存档。返回后可重新选择。" )
  return
 profile_requested . emit ( store )
func _exit_tree ( ) -> void :
 if bridge != null and bridge . is_connected ( "transfer_result" , _native_result ) :
  bridge . disconnect ( "transfer_result" , _native_result )
  if pending_id > 0 : bridge . release_import ( pending_id )
 if not staged_export . is_empty ( ) : DirAccess . remove_absolute ( ProjectSettings . globalize_path ( staged_export ) )
