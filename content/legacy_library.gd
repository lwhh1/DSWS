class_name LegacyLibrary
extends RefCounted
const EquipmentStatSystemRules = preload ( "res://domain/equipment_stat_system_rules.gd" )
static func action_frame_count ( record : Dictionary , action : int , allow_empty : bool = false ) -> int :
 if action < 0 or action >= record . action_lengths . size ( ) : return 0
 var count = int ( record . action_lengths [ action ] )
 if count > 0 or not allow_empty : return count
 if action >= record . action_offsets . size ( ) : return 0
 var offset = int ( record . action_offsets [ action ] )
 if offset < 0 or offset % 2 != 0 or offset / 2 >= record . timeline . size ( ) : return 0
 return 1
const ROOT = "res://assets/legacy/"
const COMPILED_ROOT = "res://assets/compiled/"
const MAP_ART_ROOT = "res://assets/map_art/"
const UI_ART_ROOT = "res://assets/ui_art/"
const ATLAS_PENDING_LIMIT = 6
const ATLAS_IN_FLIGHT_LIMIT = 2
const ATLAS_READY_LIMIT = 12
var tables : Array = [ ]
var _json : Dictionary = { }
var variant_graphic_source : Dictionary = { }
var _textures : Dictionary = { }
var _modules : Dictionary = { }
var _frames : Dictionary = { }
var _world_map_graphics : Dictionary = { }
var _map_art_textures : Dictionary = { }
var _world_art_path : String = ""
var profile_loading : bool = false
var loading_profile : Array [ Dictionary ] = [ ]
var loading_totals : Dictionary = { "content_usec" : 0 , "content_files" : 0 , "texture_usec" : 0 , "textures" : 0 }
var last_content_loaded : String
var last_texture_loaded : String
var use_compiled : bool = true
var prefetch_enabled : bool = OS . has_feature ( "android" )
var sprite_hd_enabled : bool = true
var head_refinement_enabled : bool = true
var hand_refinement_enabled : bool = true
var _atlas_pending : Dictionary = { }
var _atlas_in_flight : Dictionary = { }
var _atlas_ready : Dictionary = { }
var _atlas_generation : int = 0
var _atlas_driver_running : bool = false
var _room_requests : int = 0
var _cached_action_art : Dictionary = { }
static func frame_atlases ( record : Dictionary , frame : int ) -> PackedInt32Array :
 var graphics = PackedInt32Array ( )
 var start = int ( record . part_offsets [ frame ] )
 for index in range ( start , start + int ( record . part_counts [ frame ] ) ) :
  var packed = int ( record . parts [ index ] [ 0 ] )
  var graphic = int ( record . module_handles [ ( packed >> 18 ) & 1023 ] ) >> 16
  if not graphics . has ( graphic ) : graphics . append ( graphic )
 return graphics
static func index_action_atlases ( record : Dictionary ) -> Array [ PackedInt32Array ] :
 var frames : Array [ PackedInt32Array ] = [ ]
 for frame in record . part_counts . size ( ) : frames . append ( frame_atlases ( record , frame ) )
 var actions : Array [ PackedInt32Array ] = [ ]
 for action in record . action_lengths . size ( ) :
  var graphics = PackedInt32Array ( )
  var start = int ( record . action_offsets [ action ] ) / 2
  for cursor in int ( record . action_lengths [ action ] ) :
   for graphic in frames [ int ( record . timeline [ start + cursor ] [ 1 ] ) ] :
    if not graphics . has ( graphic ) : graphics . append ( graphic )
  actions . append ( graphics )
 return actions
static func _suit_graphic ( record : Dictionary , graphic : int , suits : Dictionary ) -> int :
 var group = record . graphic_ids . find ( float ( graphic ) )
 if group < 0 : return graphic
 var skin = int ( suits . get ( group , 0 ) )
 if skin > 0 and skin <= record . skin_maps [ group ] . size ( ) :
  return int ( record . skin_maps [ group ] [ skin - 1 ] )
 return graphic
func prefetch_action_atlases ( record : Dictionary , animation_id : int , action : int , suits : Dictionary ) -> void :
 var cacheable = suits . is_empty ( )
 var key = Vector2i ( animation_id , action )
 if cacheable and _cached_action_art . has ( key ) : return
 var index : Variant = record . get ( "action_atlases" )
 if index == null or action < 0 or action >= index . size ( ) : return
 var bases : Array [ String ] = [ ]
 for graphic in index [ action ] :
  var id = graphic if cacheable else _suit_graphic ( record , graphic , suits )
  var base = "graphics/ani/%d" % id
  if not _textures . has ( base ) : bases . append ( base )
  if sprite_hd_enabled and LegacySpriteArt . has_original_parts ( id ) :
   var source = "source/ani/%d" % id
   if not _textures . has ( source ) : bases . append ( source )
  if sprite_hd_enabled and head_refinement_enabled and LegacyHeadArt . has_atlas ( id ) :
   var head = "heads/ani/%d" % id
   if not _textures . has ( head ) : bases . append ( head )
  if sprite_hd_enabled and hand_refinement_enabled and LegacyHandArt . has_atlas ( id ) :
   var hand = "hands/ani/%d" % id
   if not _textures . has ( hand ) : bases . append ( hand )
 if bases . is_empty ( ) :
  if cacheable : _cached_action_art [ key ] = true
  return
 prefetch_atlases ( bases , "action_%d_%d" % [ animation_id , action ] )
func collect_action_art ( paths : Dictionary , id : int , action : int , ui : bool = false , suits : Dictionary = { } , cursor : int = -1 ) -> void :
 if id < 0 or action < 0 : return
 var record = animation ( id , ui )
 var count = action_frame_count ( record , action , not ui )
 if count == 0 : return
 var index : Variant = record . get ( "action_atlases" )
 var graphics : PackedInt32Array
 if cursor < 0 and index != null and int ( record . action_lengths [ action ] ) > 0 :
  graphics = index [ action ]
 else :
  var start = int ( record . action_offsets [ action ] ) / 2
  var first = start + clampi ( cursor , 0 , count - 1 )
  var end = first + 1 if cursor >= 0 else start + count
  for slot in range ( first , end ) :
   for graphic in frame_atlases ( record , int ( record . timeline [ slot ] [ 1 ] ) ) :
    if not graphics . has ( graphic ) : graphics . append ( graphic )
 var folder = graphic_path ( "ui" if ui else "ani" )
 for graphic in graphics :
  var mapped = graphic if suits . is_empty ( ) else _suit_graphic ( record , graphic , suits )
  paths [ _atlas_path ( folder + str ( mapped ) ) ] = true
  if not ui and sprite_hd_enabled and LegacySpriteArt . has_original_parts ( mapped ) :
   paths [ _atlas_path ( "source/ani/%d" % mapped ) ] = true
  if not ui and sprite_hd_enabled and head_refinement_enabled and LegacyHeadArt . has_atlas ( mapped ) :
   paths [ _atlas_path ( "heads/ani/%d" % mapped ) ] = true
  if not ui and sprite_hd_enabled and hand_refinement_enabled and LegacyHandArt . has_atlas ( mapped ) :
   paths [ _atlas_path ( "hands/ani/%d" % mapped ) ] = true
func collect_skill_art ( paths : Dictionary , id : int , action : int ) -> void :
 var record = animation ( id )
 if action_frame_count ( record , action , true ) == 0 : return
 var frame = int ( record . timeline [ int ( record . action_offsets [ action ] ) / 2 ] [ 1 ] )
 for graphic in frame_atlases ( record , frame ) :
  paths [ UI_ART_ROOT + "atlas/skill-%d.png" % graphic ] = true
func collect_action_sounds ( paths : Dictionary , id : int , action : int , attack_frames_only : bool = true ) -> void :
 var record = animation ( id )
 var names : Array = read_json ( "logic/sound_effects.json" )
 var count = action_frame_count ( record , action , true )
 if count == 0 : return
 var start = int ( record . action_offsets [ action ] ) / 2
 for slot in range ( start , start + count ) :
  var event : Dictionary = record . timeline_event_data [ slot ]
  var sound = int ( event . flags [ 6 ] )
  if sound >= 0 and sound < names . size ( ) and ( not attack_frames_only or ProjectileRules . is_key_frame ( event ) ) :
   paths [ ROOT + "sound/" + str ( names [ sound ] ) ] = true
func collect_battle_animation ( paths : Dictionary , id : int , suits : Dictionary = { } ) -> void :
 if id < 0 : return
 var record = animation ( id )
 for action in record . action_lengths . size ( ) :
  collect_action_art ( paths , id , action , false , suits )
  collect_action_sounds ( paths , id , action )
func prepare_room_resources ( paths : Dictionary , tree : SceneTree , scene : int , generation : int ,
  progress : Callable = Callable ( ) ) -> Dictionary :
 var started = Time . get_ticks_usec ( )
 var owner : LegacyLibrary = self
 var waiting = paths . keys ( )
 var in_flight : Array [ String ] = [ ]
 var ready : Dictionary = { }
 var cursor = 0
 while cursor < waiting . size ( ) or not in_flight . is_empty ( ) :
  if generation != owner . _atlas_generation :
   cursor = waiting . size ( )
   ready . clear ( )
  for index in range ( in_flight . size ( ) - 1 , -1 , -1 ) :
   var path = in_flight [ index ]
   var status = ResourceLoader . load_threaded_get_status ( path )
   if status == ResourceLoader . THREAD_LOAD_IN_PROGRESS : continue
   if status != ResourceLoader . THREAD_LOAD_INVALID_RESOURCE :
    var resource = ResourceLoader . load_threaded_get ( path )
    if resource != null and generation == owner . _atlas_generation : ready [ path ] = resource
   in_flight . remove_at ( index )
   owner . _room_requests -= 1
  while cursor < waiting . size ( ) and owner . _room_requests < 4 :
   var path : String = waiting [ cursor ]
   cursor += 1
   if ResourceLoader . load_threaded_request ( path ) == OK :
    in_flight . append ( path )
    owner . _room_requests += 1
  if progress . is_valid ( ) : progress . call ( cursor - in_flight . size ( ) , waiting . size ( ) )
  if cursor < waiting . size ( ) or not in_flight . is_empty ( ) : await tree . process_frame
 print ( "DSXY_ROOM_PREPARE " + JSON . stringify ( { "scene" : scene , "requested" : paths . size ( ) , "ready" : ready . size ( ) ,
  "elapsed_ms" : ( Time . get_ticks_usec ( ) - started ) / 1000.0 } ) )
 return ready
func room_request_generation ( ) -> int :
 return _atlas_generation
func adopt_room_atlases ( prepared : Dictionary ) -> void :
 for path : String in prepared :
  if not prepared [ path ] is Texture2D : continue
  if path . begins_with ( MAP_ART_ROOT ) :
   _map_art_textures [ path ] = prepared [ path ]
  elif path . begins_with ( UI_ART_ROOT + "atlas/ui-" ) :
   _textures [ "ui/graphics/" + path . get_file ( ) . trim_prefix ( "ui-" ) . trim_suffix ( ".png" ) ] = prepared [ path ]
  elif path . begins_with ( UI_ART_ROOT + "atlas/skill-" ) :
   _textures [ "skill/atlas/" + path . get_file ( ) . trim_prefix ( "skill-" ) . trim_suffix ( ".png" ) ] = prepared [ path ]
  elif path . begins_with ( LegacySpriteArt . ROOT ) :
   _textures [ "graphics/ani/" + path . get_file ( ) . trim_suffix ( ".png" ) ] = prepared [ path ]
  elif path . begins_with ( LegacyHeadArt . ROOT ) :
   _textures [ "heads/ani/" + path . get_file ( ) . trim_suffix ( ".png" ) ] = prepared [ path ]
  elif path . begins_with ( LegacyHandArt . ROOT ) :
   _textures [ "hands/ani/" + path . get_file ( ) . trim_suffix ( ".png" ) ] = prepared [ path ]
  elif path . begins_with ( ShenjiangSuitVariants . ATLAS_ROOT ) :
   _textures [ "graphics/ani/" + path . get_file ( ) . trim_suffix ( ".png" ) ] = prepared [ path ]
  elif path . begins_with ( ROOT + "graphics/" ) or path . begins_with ( ROOT + "ui/graphics/" ) or path . begins_with ( ROOT + "particles/" ) :
   var base = path . trim_prefix ( ROOT ) . trim_suffix ( ".png" )
   if sprite_hd_enabled and base . begins_with ( "graphics/ani/" ) and LegacySpriteArt . has_atlas ( base . get_file ( ) . to_int ( ) ) :
    base = "source/ani/" + base . get_file ( )
   _textures [ base ] = prepared [ path ]
  if path . begins_with ( LegacySpriteArt . ROOT ) or path . begins_with ( LegacyHeadArt . ROOT ) or path . begins_with ( LegacyHandArt . ROOT ) or path . begins_with ( ROOT + "graphics/ani/" ) :
   read_json ( "graphics/ani/" + path . get_file ( ) . trim_suffix ( ".png" ) + ".json" )
func particle_texture ( filename : String ) -> Texture2D :
 return _atlas_texture ( "particles/" + filename . get_basename ( ) )
func map_art ( ) -> Dictionary :
 const MANIFEST = "logic/map_art.json"
 var path = COMPILED_ROOT + "logic/map_art.bin" if use_compiled else ROOT + MANIFEST
 if not _json . has ( MANIFEST ) and not FileAccess . file_exists ( path ) : return { }
 return read_json ( MANIFEST )
func room_art_path ( id : int ) -> String :
 var artwork : String = map_art ( ) . get ( "rooms" , { } ) . get ( str ( id ) , "" )
 return "" if artwork . is_empty ( ) else MAP_ART_ROOT + "rooms/" + artwork + ".png"
func map_art_texture ( path : String ) -> Texture2D :
 if not _map_art_textures . has ( path ) :
  var started = Time . get_ticks_usec ( )
  var texture : Texture2D = load ( path )
  if path . begins_with ( MAP_ART_ROOT + "rooms/" ) : _map_art_textures [ path ] = texture
  loading_totals . texture_usec += Time . get_ticks_usec ( ) - started
  loading_totals . textures += 1
  last_texture_loaded = path
  return texture
 return _map_art_textures [ path ]
func warm_action_atlases ( record : Dictionary , action : int , suits : Dictionary = { } ) -> void :
 var index : Variant = record . get ( "action_atlases" )
 if index == null or action < 0 or action >= index . size ( ) : return
 for graphic in index [ action ] :
  var id = graphic if suits . is_empty ( ) else _suit_graphic ( record , graphic , suits )
  _atlas_texture ( "graphics/ani/%d" % id )
  if sprite_hd_enabled and LegacySpriteArt . has_original_parts ( id ) :
   _atlas_texture ( "source/ani/%d" % id )
  if sprite_hd_enabled and head_refinement_enabled and LegacyHeadArt . has_atlas ( id ) :
   _atlas_texture ( "heads/ani/%d" % id )
  if sprite_hd_enabled and hand_refinement_enabled and LegacyHandArt . has_atlas ( id ) :
   _atlas_texture ( "hands/ani/%d" % id )
func prefetch_atlases ( bases : Array [ String ] , source : String ) -> void :
 if not prefetch_enabled : return
 for base in bases :
  if _textures . has ( base ) or _atlas_ready . has ( base ) : continue
  if _atlas_in_flight . has ( base ) :
   _atlas_in_flight [ base ] . generation = _atlas_generation
   continue
  if _atlas_pending . size ( ) < ATLAS_PENDING_LIMIT and not _atlas_pending . has ( base ) :
   _atlas_pending [ base ] = source
 if not _atlas_driver_running and not _atlas_pending . is_empty ( ) :
  var tree = Engine . get_main_loop ( ) as SceneTree
  if tree != null : _drive_atlas_prefetch ( tree )
func _drive_atlas_prefetch ( tree : SceneTree ) -> void :
 var owner : LegacyLibrary = self
 _atlas_driver_running = true
 while not _atlas_pending . is_empty ( ) or not _atlas_in_flight . is_empty ( ) :
  owner . _poll_atlas_prefetch ( )
  if not _atlas_pending . is_empty ( ) or not _atlas_in_flight . is_empty ( ) : await tree . process_frame
 _atlas_driver_running = false
func _poll_atlas_prefetch ( ) -> void :
 for base in _atlas_in_flight . keys ( ) :
  var status = ResourceLoader . load_threaded_get_status ( _atlas_path ( base ) )
  if status == ResourceLoader . THREAD_LOAD_INVALID_RESOURCE :
   _atlas_in_flight . erase ( base )
  elif status != ResourceLoader . THREAD_LOAD_IN_PROGRESS :
   _collect_atlas ( base )
 while _atlas_in_flight . size ( ) < ATLAS_IN_FLIGHT_LIMIT and not _atlas_pending . is_empty ( ) :
  var base : String = _atlas_pending . keys ( ) [ 0 ]
  var source : String = _atlas_pending [ base ]
  _atlas_pending . erase ( base )
  if _textures . has ( base ) or _atlas_ready . has ( base ) : continue
  var path = _atlas_path ( base )
  if not ResourceLoader . exists ( path , "Texture2D" ) : continue
  var started = Time . get_ticks_usec ( )
  if ResourceLoader . load_threaded_request ( path , "Texture2D" ) == OK :
   _atlas_in_flight [ base ] = { "generation" : _atlas_generation , "source" : source , "started" : started }
func _collect_atlas ( base : String , demand : bool = false ) -> Texture2D :
 var request : Dictionary = _atlas_in_flight [ base ]
 _atlas_in_flight . erase ( base )
 var path = _atlas_path ( base )
 var started = Time . get_ticks_usec ( )
 var texture = ResourceLoader . load_threaded_get ( path ) as Texture2D
 var now = Time . get_ticks_usec ( )
 var status = "hit" if demand else "discarded"
 if texture == null :
  status = "failed"
 elif not demand and request . generation == _atlas_generation and not _textures . has ( base ) :
  if _atlas_ready . size ( ) >= ATLAS_READY_LIMIT : _atlas_ready . erase ( _atlas_ready . keys ( ) [ 0 ] )
  _atlas_ready [ base ] = texture
  if not variant_graphic_source . has ( base . get_file ( ) . to_int ( ) ) :
   read_json ( ( "graphics/ani/" + base . get_file ( ) if base . begins_with ( "source/ani/" ) or base . begins_with ( "heads/ani/" ) or base . begins_with ( "hands/ani/" ) else base ) + ".json" )
  status = "ready"
 print ( "DSXY_ATLAS_PREFETCH " + JSON . stringify ( { "atlas" : base , "source" : request . source , "status" : status ,
  "elapsed_usec" : now - int ( request . started ) , "get_usec" : now - started } ) )
 return texture
func cancel_atlas_prefetch ( ) -> void :
 _atlas_generation += 1
 _atlas_pending . clear ( )
 _atlas_ready . clear ( )
func read_json ( relative : String ) -> Variant :
 if not _json . has ( relative ) :
  var started = Time . get_ticks_usec ( )
  var path = COMPILED_ROOT + relative . trim_suffix ( ".json" ) + ".bin" if use_compiled else ROOT + relative
  var file = FileAccess . open ( path , FileAccess . READ )
  var opened = Time . get_ticks_usec ( ) if profile_loading else 0
  if file == null :
   push_error ( "缺少内容文件：" + path )
   return null
  var source_bytes = file . get_length ( )
  var read_at : int = 0
  if use_compiled :
   if source_bytes < 20 or file . get_32 ( ) != 1146312793 or file . get_32 ( ) != 2 :
    push_error ( "编译内容版本无效：" + relative )
    return null
   source_bytes = file . get_64 ( )
   var payload = file . get_buffer ( file . get_length ( ) - 16 )
   read_at = Time . get_ticks_usec ( ) if profile_loading else 0
   _json [ relative ] = bytes_to_var ( payload )
  else :
   var source = file . get_as_text ( )
   read_at = Time . get_ticks_usec ( ) if profile_loading else 0
   _json [ relative ] = JSON . parse_string ( source )
  if ShenjiangSuitVariants . applies ( relative ) :
   ShenjiangSuitVariants . apply_record ( self , relative , _json [ relative ] )
  loading_totals . content_usec += Time . get_ticks_usec ( ) - started
  loading_totals . content_files += 1
  last_content_loaded = relative
  if profile_loading :
   var parsed_at = Time . get_ticks_usec ( )
   loading_profile . append ( { "path" : relative , "bytes" : source_bytes , "usec" : parsed_at - started ,
    "format" : "variant_v2" if use_compiled else "json" ,
    "open_usec" : opened - started , "read_usec" : read_at - opened ,
    "parse_usec" : 0 if use_compiled else parsed_at - read_at ,
    "decode_usec" : parsed_at - read_at if use_compiled else 0 } )
 return _json [ relative ]
func load_tables ( ) -> void :
 tables = read_json ( "tables.json" )
 GemRules . extend_table ( tables [ 1 ] )
 PinkEquipmentRules . extend_tables ( tables )
 RedEquipmentRules . extend_tables ( tables )
 EquipmentExpansionRules . extend_tables ( tables )
 NonSetSuitRules . extend_tables ( tables )
 SuitRedistributionRules . extend_tables ( tables )
 WeaponQualityRules . extend_tables ( tables )
 WeaponSpecialEffectRules . extend_tables ( tables )
 ShenjiangWeaponVariants . extend_tables ( tables )
 EquipmentStatSystemRules . rebuild_tables ( self )
 CombatControlRules . normalize_periodic_effects ( tables [ 5 ] . rows )
 EnemyDropRules . extend_tables ( tables )
 ShenjiangSuitVariants . apply ( self )
func row ( table_id : int , row_id : int ) -> Dictionary :
 return tables [ table_id ] . rows [ row_id ]
func ai_machine ( id : int ) -> Dictionary :
 if id < 0 : return { }
 var index : Dictionary = read_json ( "logic/ai.json" )
 if index . has ( "machines" ) :
  var machines : Array = index . machines
  return machines [ id ] if id < machines . size ( ) else { }
 if id >= int ( index . machine_count ) : return { }
 return read_json ( "logic/ai/%d.json" % id )
func animation ( animation_id : int , ui : bool = false ) -> Dictionary :
 var record : Dictionary = read_json ( ( "ui/" if ui else "" ) + "animations/%d.json" % animation_id )
 if not record . has ( "runtime_event_index" ) :
  for event : Dictionary in record . timeline_event_data :
   var parameters : Dictionary = { }
   for entry : Array in event . parameters :
    var key : int = int ( entry [ 0 ] )
    if not parameters . has ( key ) : parameters [ key ] = int ( entry [ 1 ] )
   event . runtime_parameters = parameters
   var key_frame : bool = false
   for index in 6 :
    if int ( event . flags [ index ] ) != 0 :
     key_frame = true
     break
   event . runtime_key_frame = key_frame
  record . runtime_event_index = true
 return record
func graphic_path ( asset_group : String ) -> String :
 return "ui/graphics/" if asset_group == "ui" else "graphics/%s/" % asset_group
func module ( asset_group : String , graphic_id : int , module_id : int , inherited_graphic : int = -1 ) -> Array :
 var key = "%s/%d/%d/%d" % [ asset_group , graphic_id , module_id , inherited_graphic ]
 if _modules . has ( key ) :
  return _modules [ key ]
 var variant_id = graphic_id if variant_graphic_source . has ( graphic_id ) else - 1
 var art_id = int ( variant_graphic_source . get ( graphic_id , graphic_id ) )
 var base = graphic_path ( asset_group ) + str ( art_id )
 if asset_group == "ui" : return _interface_module ( "ui" , graphic_id , module_id )
 var metadata : Dictionary = read_json ( base + ".json" )
 var original_size = Vector2 ( metadata . image_size [ 0 ] , metadata . image_size [ 1 ] )
 if int ( metadata . flag ) == 1 and inherited_graphic >= 0 :
  metadata = read_json ( graphic_path ( asset_group ) + str ( inherited_graphic ) + ".json" )
 var enhanced = asset_group == "ani" and sprite_hd_enabled and LegacySpriteArt . has_atlas ( art_id )
 var refined_head = asset_group == "ani" and sprite_hd_enabled and head_refinement_enabled and LegacyHeadArt . has_module ( art_id , module_id )
 var refined_hand = asset_group == "ani" and sprite_hd_enabled and hand_refinement_enabled and LegacyHandArt . has_module ( art_id , module_id )
 if refined_head :
  base = "heads/ani/%d" % art_id
 elif refined_hand :
  base = "hands/ani/%d" % art_id
 elif enhanced and LegacySpriteArt . uses_original ( art_id , module_id ) :
  base = "source/ani/%d" % art_id
  enhanced = false
 elif variant_id >= 0 and enhanced :
  base = "graphics/ani/%d" % variant_id
 var texture = _atlas_texture ( base )
 var region = Rect2 ( Vector2 . ZERO , original_size )
 if int ( metadata . flag ) == 0 :
  var m : Dictionary = metadata . modules [ module_id ]
  region = Rect2 ( m . x , m . y , m . width , m . height )
 var result = [ texture , region ]
 if refined_head :
  result = LegacyHeadArt . restored_module ( texture , art_id , module_id , region )
 elif refined_hand :
  result = LegacyHandArt . restored_module ( texture , art_id , module_id , region )
 elif enhanced :
  result = LegacySpriteArt . restored_module ( texture , art_id , module_id , region )
 _modules [ key ] = result
 return result
func _atlas_texture ( base : String ) -> Texture2D :
 if not _textures . has ( base ) :
  var path = _atlas_path ( base )
  var art : Texture2D
  if _atlas_ready . has ( base ) :
   art = _atlas_ready [ base ]
   _atlas_ready . erase ( base )
   print ( "DSXY_ATLAS_PREFETCH " + JSON . stringify ( { "atlas" : base , "status" : "hit" } ) )
  elif _atlas_in_flight . has ( base ) and ResourceLoader . load_threaded_get_status ( path ) == ResourceLoader . THREAD_LOAD_LOADED :
   art = _collect_atlas ( base , true )
  if art == null :
   var started = Time . get_ticks_usec ( )
   if _atlas_in_flight . has ( base ) :
    art = ResourceLoader . load ( path , "Texture2D" , ResourceLoader . CACHE_MODE_IGNORE )
    print ( "DSXY_ATLAS_PREFETCH " + JSON . stringify ( { "atlas" : base , "status" : "fallback" } ) )
   else :
    art = load ( path )
   loading_totals . texture_usec += Time . get_ticks_usec ( ) - started
   loading_totals . textures += 1
   last_texture_loaded = base
  _textures [ base ] = art
 return _textures [ base ]
func _atlas_path ( base : String ) -> String :
 if base . begins_with ( "ui/graphics/" ) : return UI_ART_ROOT + "atlas/ui-" + base . get_file ( ) + ".png"
 if base . begins_with ( "skill/atlas/" ) : return UI_ART_ROOT + "atlas/skill-" + base . get_file ( ) + ".png"
 if base . begins_with ( "source/ani/" ) : return ROOT + "graphics/ani/" + base . get_file ( ) + ".png"
 if base . begins_with ( "heads/ani/" ) : return LegacyHeadArt . ROOT + base . get_file ( ) + ".png"
 if base . begins_with ( "hands/ani/" ) : return LegacyHandArt . ROOT + base . get_file ( ) + ".png"
 if base . begins_with ( "graphics/ani/" ) and variant_graphic_source . has ( base . get_file ( ) . to_int ( ) ) :
  return ShenjiangSuitVariants . ATLAS_ROOT + base . get_file ( ) + ".png"
 if sprite_hd_enabled and base . begins_with ( "graphics/ani/" ) and LegacySpriteArt . has_atlas ( base . get_file ( ) . to_int ( ) ) :
  return LegacySpriteArt . ROOT + base . get_file ( ) + ".png"
 return ROOT + base + ".png"
func ui_art ( ) -> Dictionary :
 return read_json ( "logic/ui_art.json" )
func _interface_module ( group : String , graphic : int , index : int ) -> Array :
 var key = "%s/%d/%d" % [ group , graphic , index ]
 if _modules . has ( key ) : return _modules [ key ]
 var base = ( "ui/graphics/" if group == "ui" else "skill/atlas/" ) + str ( graphic )
 var parts : Dictionary = ui_art ( ) [ group ] . get ( str ( graphic ) , { } )
 if group == "skill" and not parts . has ( str ( index ) ) : return module ( "ani" , graphic , index )
 var m : Dictionary = read_json ( ( "ui/graphics/" if group == "ui" else "graphics/ani/" ) + str ( graphic ) + ".json" ) . modules [ index ]
 var area : Array = parts [ str ( index ) ]
 var result = [ _atlas_texture ( base ) , Rect2 ( area [ 0 ] , area [ 1 ] , area [ 2 ] , area [ 3 ] ) , Vector2 ( m . width , m . height ) ]
 _modules [ key ] = result
 return result
func frame_commands ( animation_id : int , frame_id : int , ui : bool = false , suits : Dictionary = { } , skill_icon : bool = false ) -> Array :
 var key = Vector3i ( 2 if skill_icon else int ( ui ) , animation_id , frame_id )
 if suits . is_empty ( ) and _frames . has ( key ) :
  return _frames [ key ]
 var record = animation ( animation_id , ui )
 var commands : Array = [ ]
 var start = int ( record . part_offsets [ frame_id ] )
 var stage_art : Array = map_art ( ) . get ( "stage_frames" , { } ) . get ( str ( frame_id ) , [ ] ) if ui and animation_id == 16 else [ ]
 var landmarks : Dictionary = map_art ( ) . get ( "landmarks" , { } ) if not ui and animation_id == 73 else { }
 var omitted : Array = [ ]
 if ui :
  var surface : Array = ui_art ( ) . panels . get ( "%d/%d" % [ animation_id , frame_id ] , [ ] )
  if not surface . is_empty ( ) :
   var area : Array = surface [ 1 ]
   var dimensions = Vector2 ( area [ 2 ] , area [ 3 ] )
   var texture : Texture2D = load ( UI_ART_ROOT + surface [ 0 ] + ".png" )
   var placement = Transform2D ( 0.0 , Vector2 ( area [ 0 ] , area [ 1 ] ) + dimensions * 0.5 )
   commands . append ( [ texture , Rect2 ( Vector2 . ZERO , texture . get_size ( ) ) , placement , Color . WHITE , dimensions ] )
   omitted = surface [ 2 ]
 for i in range ( start , start + int ( record . part_counts [ frame_id ] ) ) :
  if ( i - start ) in omitted : continue
  var p : Array = record . parts [ i ]
  var packed = int ( p [ 0 ] )
  var handle = int ( record . module_handles [ ( packed >> 18 ) & 1023 ] )
  var graphic = handle >> 16
  var inherited_graphic = -1
  if not suits . is_empty ( ) :
   var mapped = _suit_graphic ( record , graphic , suits )
   if mapped != graphic : inherited_graphic = graphic
   graphic = mapped
  var m : Array
  if ui or skill_icon :
   m = _interface_module ( "ui" if ui else "skill" , graphic , handle & 65535 )
  else :
   m = module ( "ani" , graphic , handle & 65535 , inherited_graphic )
  var region : Rect2 = m [ 1 ]
  var dimensions : Vector2 = m [ 2 ] if m . size ( ) > 2 else region . size
  var flag = ( packed >> 28 ) & 7
  var angle = [ 0 , 270 , 180 , 90 , 0 , 180 , 90 , 270 ] [ flag ]
  var rotated_size = dimensions if angle % 180 == 0 else Vector2 ( dimensions . y , dimensions . x )
  var origin = Vector2 ( p [ 1 ] , p [ 2 ] ) + rotated_size * 0.5
  var transform = Transform2D ( deg_to_rad ( p [ 3 ] ) , Vector2 ( p [ 4 ] , p [ 5 ] ) , 0.0 , origin )
  transform *= Transform2D ( deg_to_rad ( angle ) , Vector2 ( -1 if flag >= 4 else 1 , 1 ) , 0.0 , Vector2 . ZERO )
  if not ui and not skill_icon and sprite_hd_enabled and head_refinement_enabled :
   transform . origin += LegacyHeadPlacement . offset ( animation_id , frame_id , graphic , handle & 65535 , record )
  var tint = Color ( p [ 7 ] / 100.0 , p [ 8 ] / 100.0 , p [ 9 ] / 100.0 , p [ 6 ] / 100.0 )
  var landmark : String = landmarks . get ( str ( handle ) , "" )
  if not stage_art . is_empty ( ) and i - start == int ( stage_art [ 0 ] ) :
   var texture = map_art_texture ( MAP_ART_ROOT + "stages/" + str ( stage_art [ 1 ] ) + ".png" )
   commands . append ( [ texture , Rect2 ( Vector2 . ZERO , texture . get_size ( ) ) , transform , Color . WHITE , dimensions ] )
  elif not landmark . is_empty ( ) :
   var texture = map_art_texture ( MAP_ART_ROOT + "landmarks/" + landmark + ".png" )
   commands . append ( [ texture , Rect2 ( Vector2 . ZERO , texture . get_size ( ) ) , transform , tint , dimensions ] )
  elif m . size ( ) > 3 :
   commands . append ( [ m [ 0 ] , region , transform , tint , dimensions , m [ 3 ] ] )
  elif m . size ( ) > 2 :
   commands . append ( [ m [ 0 ] , region , transform , tint , dimensions ] )
  else :
   commands . append ( [ m [ 0 ] , region , transform , tint ] )
 if suits . is_empty ( ) : _frames [ key ] = commands
 return commands
func retain_room_cache ( id : int , next_scene : Dictionary , definitions : Array , hero_animation : int , suits : Dictionary ) -> Dictionary :
 var animations : Dictionary = { hero_animation : true }
 for actor in next_scene . actors :
  var values : Array = actor . values
  var type = int ( values [ 0 ] )
  var definition : Array = definitions [ type ]
  if int ( definition [ 4 ] ) == 3 : continue
  if ( int ( definition [ 4 ] ) == 4 and int ( values [ 14 ] ) >= 0 ) or type == 44 or ( int ( definition [ 1 ] ) == 0 and not type in [ 27 , 28 , 31 ] ) :
   if int ( values [ 6 ] ) >= 0 : animations [ int ( values [ 6 ] ) ] = true
 for owner in animations . keys ( ) :
  for bullet in ProjectileRules . emitted_ids ( int ( owner ) , int ( owner ) == hero_animation ) :
   var values : Array = row ( 7 , bullet ) . values
   for phase in range ( 1 , 4 ) :
    var animation_id = int ( values [ phase ] [ 0 ] )
    if ProjectileRules . has_action ( values [ phase ] ) and _json . has ( "animations/%d.json" % animation_id ) :
     animations [ animation_id ] = true
 var ani_graphics : Dictionary = { }
 for animation_id in animations :
  var record = animation ( int ( animation_id ) )
  for group in record . graphic_ids . size ( ) :
   ani_graphics [ int ( record . graphic_ids [ group ] ) ] = true
   if int ( animation_id ) != hero_animation : continue
   var skin = int ( suits . get ( group , 0 ) )
   if skin > 0 and skin <= record . skin_maps [ group ] . size ( ) :
    ani_graphics [ int ( record . skin_maps [ group ] [ skin - 1 ] ) ] = true
 var single_frames : Dictionary = { }
 var shadow : Array = row ( 0 , 0 ) . values [ 2 ]
 var shadow_id = int ( shadow [ 0 ] )
 if not animations . has ( shadow_id ) :
  var record = animation ( shadow_id )
  var offset = int ( record . action_offsets [ int ( shadow [ 1 ] ) ] ) / 2
  var frame = int ( record . timeline [ offset ] [ 1 ] )
  for graphic in frame_atlases ( record , frame ) : ani_graphics [ graphic ] = true
  animations [ shadow_id ] = true
  single_frames [ shadow_id ] = frame
 var room_art : String = next_scene . get ( "artwork_path" , room_art_path ( id ) )
 var map_graphics = { } if not room_art . is_empty ( ) else map_graphics ( read_json ( "maps/%d.json" % id ) )
 map_graphics . merge ( _world_map_graphics )
 var keep = { "scene" : id , "animations" : animations , "single_frames" : single_frames , "ani" : ani_graphics ,
  "map" : map_graphics , "room_art" : room_art }
 var before = cache_sizes ( )
 release_scene_cache ( keep )
 return { "before" : before , "retained" : cache_sizes ( ) , "required_animations" : animations . size ( ) ,
  "required_ani_graphics" : ani_graphics . size ( ) , "required_map_graphics" : map_graphics . size ( ) }
func retain_world_map_art ( ) -> void :
 _world_art_path = room_art_path ( 2 )
 if _world_art_path . is_empty ( ) : _world_map_graphics = map_graphics ( read_json ( "maps/2.json" ) )
func map_graphics ( map_data : Dictionary ) -> Dictionary :
 var tiles : Dictionary = read_json ( "maps/tilesets.json" ) [ int ( map_data . tileset_id ) ]
 var sprites : Dictionary = read_json ( "maps/spritesets.json" ) [ int ( map_data . spriteset_id ) ]
 var map_graphics : Dictionary = { }
 for handle in tiles . handles : map_graphics [ int ( handle [ 0 ] ) ] = true
 for handle in sprites . handles : map_graphics [ int ( handle [ 0 ] ) ] = true
 return map_graphics
func cache_sizes ( ) -> Dictionary :
 return { "content_files" : _json . size ( ) , "textures" : _textures . size ( ) , "modules" : _modules . size ( ) , "frames" : _frames . size ( ) }
func release_scene_cache ( keep : Dictionary = { } ) -> void :
 cancel_atlas_prefetch ( )
 _cached_action_art . clear ( )
 if keep . is_empty ( ) :
  _world_map_graphics . clear ( )
  _world_art_path = ""
 for path in _map_art_textures . keys ( ) :
  if path != _world_art_path and path != keep . get ( "room_art" , "" ) : _map_art_textures . erase ( path )
 var single_frames : Dictionary = keep . get ( "single_frames" , { } )
 for key : Vector3i in _frames . keys ( ) :
  var animation_id = key . y
  if key . x != 0 or not keep . get ( "animations" , { } ) . has ( animation_id ) or ( single_frames . has ( animation_id ) and int ( single_frames [ animation_id ] ) != key . z ) :
   _frames . erase ( key )
 for key in _modules . keys ( ) :
  if not keep . get ( str ( key ) . get_slice ( "/" , 0 ) , { } ) . has ( str ( key ) . get_slice ( "/" , 1 ) . to_int ( ) ) :
   _modules . erase ( key )
 for key in _textures . keys ( ) :
  if not keep . get ( str ( key ) . get_slice ( "/" , 1 ) , { } ) . has ( str ( key ) . get_slice ( "/" , 2 ) . to_int ( ) ) :
   _textures . erase ( key )
 for key in _json . keys ( ) :
  var path = str ( key )
  if path == "tables.json" or path . begins_with ( "logic/" ) or path == "scenes/config.json" : continue
  if not keep . is_empty ( ) :
   if path in [ "maps/tilesets.json" , "maps/spritesets.json" , "maps/%d.json" % int ( keep . scene ) , "scenes/%d.json" % int ( keep . scene ) ] : continue
   if path . begins_with ( "animations/" ) and keep . animations . has ( path . get_file ( ) . trim_suffix ( ".json" ) . to_int ( ) ) : continue
   if path . begins_with ( "graphics/" ) and keep . get ( path . get_slice ( "/" , 1 ) , { } ) . has ( path . get_file ( ) . trim_suffix ( ".json" ) . to_int ( ) ) : continue
  _json . erase ( key )
