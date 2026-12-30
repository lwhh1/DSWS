class_name LegacyGroundDrop
extends LegacyActor
var drop : Dictionary
var floating : bool
var vertical_speed : float
var acceleration : float
var planar_speed : Vector2
var rest_height : float
var shadow : LegacyActor
var caption : Label
var quality_glow : LegacyRefineParticle
static func _collect_boss_rush_room_art ( content : LegacyLibrary , paths : Dictionary , state : Dictionary , warm_frames : bool ) -> void :
 var pools : Dictionary = { }
 var items : Dictionary = { }
 var stage : Dictionary = state . get ( "active_stage" , { } )
 var boss_stage_level = int ( stage . get ( "attributes" , { } ) . get ( "level" , 0 ) )
 var preview_rounds = stage . get ( "rounds" , [ ] )
 var preview_bosses : Array = [ ]
 if preview_rounds is Array and not preview_rounds . is_empty ( ) :
  var preview_index = clampi ( int ( stage . get ( "round" , 0 ) ) , 0 , preview_rounds . size ( ) - 1 )
  if preview_rounds [ preview_index ] is Array : preview_bosses = preview_rounds [ preview_index ]
 for boss_index in preview_bosses :
  var source_boss : Array = BossRushRules . BOSSES [ int ( boss_index ) ] if int ( boss_index ) >= 0 and int ( boss_index ) < BossRushRules . BOSSES . size ( ) else [ ]
  if source_boss . is_empty ( ) : continue
  var scene_room : Dictionary = content . read_json ( "scenes/%d.json" % int ( source_boss [ 0 ] ) )
  var enemy_id = - 1
  for room_actor in scene_room . get ( "actors" , [ ] ) :
   if int ( room_actor . id ) == int ( source_boss [ 1 ] ) :
    enemy_id = int ( room_actor . values [ 14 ] )
    break
  if enemy_id < 0 : continue
  var boss_enemy : Dictionary = content . row ( 4 , enemy_id )
  if boss_enemy . is_empty ( ) : continue
  var ev : Array = boss_enemy . values
  if int ( ev [ 19 ] [ 0 ] ) == 17 and int ( ev [ 19 ] [ 1 ] ) >= 0 :
   var bid = int ( ev [ 19 ] [ 1 ] )
   if not pools . has ( bid ) : pools [ bid ] = [ ]
   pools [ bid ] . append ( boss_stage_level )
  if int ( ev [ 30 ] [ 0 ] ) == 1 and int ( ev [ 30 ] [ 1 ] ) >= 0 : items [ Vector2i ( 1 , int ( ev [ 30 ] [ 1 ] ) ) ] = true
 for pool in pools :
  if int ( pool ) < 0 or int ( pool ) >= content . tables [ 17 ] . rows . size ( ) : continue
  var levels : Array = pools [ pool ]
  var seen_levels : Dictionary = { }
  for raw_level in levels :
   var boss_level = int ( raw_level )
   if boss_level <= 0 or seen_levels . has ( boss_level ) : continue
   seen_levels [ boss_level ] = true
   var row : Dictionary = BossRushRules . loot_pool ( content , state . active_stage , int ( pool ) )
   for link in row . links :
    if int ( link [ 0 ] ) in [ 1 , 2 , 14 ] and int ( link [ 1 ] ) >= 0 : items [ Vector2i ( int ( link [ 0 ] ) , int ( link [ 1 ] ) ) ] = true
 for boss in state . active_stage . rounds [ int ( state . active_stage . round ) ] :
  for fragment in BossRushRules . FRAGMENTS [ int ( boss ) ] : items [ Vector2i ( 14 , int ( fragment ) ) ] = true
 for item : Vector2i in items :
  var icon : Array = content . row ( item . x , item . y ) . values [ { 1 : 4 , 2 : 7 , 14 : 2 } [ item . x ] ]
  _collect_icon ( content , paths , icon , warm_frames )
 var common : Array = content . row ( 0 , 0 ) . values
 for column in [ 2 , 4 , 5 , 6 , 7 ] :
  var icon : Array = common [ column ]
  _collect_icon ( content , paths , icon , warm_frames )
 var particle = content . read_json ( "particles/goodBlueEffect.json" )
 paths [ LegacyLibrary . ROOT + "particles/" + str ( particle . textureFileName ) ] = true
static func collect_room_art ( content : LegacyLibrary , paths : Dictionary , room : Dictionary , state : Dictionary ,
  warm_frames : bool = false ) -> void :
 if BossRushRules . active ( state ) :
  _collect_boss_rush_room_art ( content , paths , state , warm_frames )
  return
 ## 主线/普通关卡：v5 恢复原版 37c7e06 预览逻辑（直接读原池 links，不按等级过滤）。
 var pools : Dictionary = { }
 var items : Dictionary = { }
 var forced = int ( state . get ( "system_vars" , { } ) . get ( "80" , -1 ) )
 if forced >= 0 and not BossRushRules . active ( state ) : pools [ forced ] = true
 var types : Array = content . read_json ( "scenes/config.json" ) . object_types
 for actor in room . actors :
  var v : Array = actor . values
  if int ( types [ int ( v [ 0 ] ) ] [ 4 ] ) != 4 or int ( v [ 14 ] ) < 0 : continue
  var enemy : Array = content . row ( 4 , int ( v [ 14 ] ) ) . values
  if int ( enemy [ 19 ] [ 0 ] ) == 17 and int ( enemy [ 19 ] [ 1 ] ) >= 0 : pools [ int ( enemy [ 19 ] [ 1 ] ) ] = true
  if int ( enemy [ 30 ] [ 0 ] ) == 1 and int ( enemy [ 30 ] [ 1 ] ) >= 0 : items [ Vector2i ( 1 , int ( enemy [ 30 ] [ 1 ] ) ) ] = true
 for pool in pools :
  if int ( pool ) >= content . tables [ 17 ] . rows . size ( ) : continue
  var row = BossRushRules . loot_pool ( content , state . active_stage , int ( pool ) ) if BossRushRules . active ( state ) else content . row ( 17 , int ( pool ) )
  for link in row . links :
   if int ( link [ 0 ] ) in [ 1 , 2 , 14 ] and int ( link [ 1 ] ) >= 0 : items [ Vector2i ( int ( link [ 0 ] ) , int ( link [ 1 ] ) ) ] = true
 if BossRushRules . active ( state ) :
  for boss in state . active_stage . rounds [ int ( state . active_stage . round ) ] :
   for fragment in BossRushRules . FRAGMENTS [ int ( boss ) ] : items [ Vector2i ( 14 , int ( fragment ) ) ] = true
 for item : Vector2i in items :
  var icon : Array = content . row ( item . x , item . y ) . values [ { 1 : 4 , 2 : 7 , 14 : 2 } [ item . x ] ]
  _collect_icon ( content , paths , icon , warm_frames )
 var common : Array = content . row ( 0 , 0 ) . values
 for column in [ 2 , 4 , 5 , 6 , 7 ] :
  var icon : Array = common [ column ]
  _collect_icon ( content , paths , icon , warm_frames )
 var particle = content . read_json ( "particles/goodBlueEffect.json" )
 paths [ LegacyLibrary . ROOT + "particles/" + str ( particle . textureFileName ) ] = true
static func _collect_icon ( content : LegacyLibrary , paths : Dictionary , icon : Array , warm_frames : bool ) -> void :
 content . collect_action_art ( paths , int ( icon [ 0 ] ) , int ( icon [ 1 ] ) )
 if not warm_frames or int ( icon [ 0 ] ) < 0 or int ( icon [ 1 ] ) < 0 : return
 var record = content . animation ( int ( icon [ 0 ] ) )
 var count = LegacyLibrary . action_frame_count ( record , int ( icon [ 1 ] ) , true )
 if count <= 0 : return
 var start = int ( record . action_offsets [ int ( icon [ 1 ] ) ] ) / 2
 for cursor in count :
  content . frame_commands ( int ( icon [ 0 ] ) , int ( record . timeline [ start + cursor ] [ 1 ] ) )
func setup ( content : LegacyLibrary , item : Dictionary , delay_art : bool = false ) -> void :
 drop = item
 var icon = GroundLootRules . icon ( content , item )
 defer_frame_art = delay_art
 allow_empty_action_frame = true
 configure ( content , int ( icon [ 0 ] ) , false , int ( icon [ 1 ] ) )
 if str ( drop . kind ) == GroundLootRules . GOOD and int ( drop . get ( "table" , - 1 ) ) == 2 :
  EquipmentIconStyle . apply ( self , content , 2 , int ( drop . item ) )
 var box : Array = record . body_boxes [ int ( record . frame_box_indices [ frame_id ] [ 0 ] ) ] if frame_id >= 0 else [ 0 , 0 , 0 , 0 ]
 var half_height = absf ( float ( box [ 3 ] ) - float ( box [ 1 ] ) ) * 0.5
 rest_height = - half_height if str ( drop . kind ) != GroundLootRules . HEAL else 0.0
 if delay_art : hide ( )
 else : prepare_art ( - half_height - 21.0 )
func prepare_art ( initial_caption_y : float = INF ) -> void :
 if shadow != null : return
 shadow = LegacyActor . ground_shadow ( library )
 shadow . show_behind_parent = true
 shadow . scale = Vector2 . ONE * 0.32
 add_child ( shadow )
 if str ( drop . kind ) == GroundLootRules . GOOD :
  var table = int ( drop . table )
  var item_id = int ( drop . item )
  caption = Label . new ( )
  caption . text = str ( library . row ( table , item_id ) . values [ 0 ] )
  caption . add_theme_font_override ( "font" , preload ( "res://assets/legacy/font.ttf" ) )
  caption . add_theme_font_size_override ( "font_size" , 18 )
  var quality = clampi ( InventoryService . quality ( library , table , item_id ) , 0 , LegacySundryWiki . QUALITY_COLORS . size ( ) - 1 )
  caption . add_theme_color_override ( "font_color" , LegacySundryWiki . QUALITY_COLORS [ quality ] )
  if table == 2 and quality > 0 :
   quality_glow = LegacyRefineParticle . new ( )
   quality_glow . configure ( library , "goodBlueEffect" , LegacySundryWiki . QUALITY_COLORS [ quality ] )
   quality_glow . position . y = elevation
   quality_glow . z_index = 1
   add_child ( quality_glow )
  caption . add_theme_color_override ( "font_outline_color" , Color . BLACK )
  caption . add_theme_constant_override ( "outline_size" , 3 )
  caption . mouse_filter = Control . MOUSE_FILTER_IGNORE
  add_child ( caption )
  caption . position = Vector2 ( - caption . get_minimum_size ( ) . x * 0.5 ,
   elevation - 24.0 if is_inf ( initial_caption_y ) else initial_caption_y )
 show ( )
func launch ( point : Vector2 , vertical : int , horizontal : int , depth : int , height : float = 0.0 ) -> void :
 position = point
 elevation = height
 if quality_glow != null : quality_glow . position . y = elevation
 rebound ( vertical , horizontal , depth )
func rebound ( vertical : int , horizontal : int = 0 , depth : int = 0 ) -> void :
 if floating :
  return
 floating = true
 vertical_speed = float ( vertical * 10 if vertical > 0 else vertical ) * 1.7
 acceleration = 0.0
 planar_speed += Vector2 ( horizontal , - depth ) * 1.5
func step ( bounds : Rect2 , hero_point : Vector2 ) -> bool :
 var previous_height = elevation
 advance ( 1.0 )
 if floating :
  if elevation > 0.0 :
   elevation = 0.0
   acceleration = 0.0
   if absf ( vertical_speed ) >= 25.0 :
    vertical_speed = - vertical_speed / 7.0
    planar_speed /= Vector2 ( 3.0 , 2.1 )
   else :
    floating = false
    vertical_speed = 0.0
    planar_speed = Vector2 . ZERO
  if floating :
   elevation = minf ( elevation + vertical_speed , 1.0 )
   vertical_speed += acceleration + 0.01
   acceleration += 0.08
   var next_x = position . x + planar_speed . x
   if next_x < bounds . position . x or next_x > bounds . end . x :
    planar_speed . x = - planar_speed . x / 3.0
   position = ( position + planar_speed ) . clamp ( bounds . position , bounds . end )
 if not floating :
  elevation = rest_height
 if elevation != previous_height :
  if caption != null : caption . position . y = elevation - 24.0
  if quality_glow != null : quality_glow . position . y = elevation
  queue_redraw ( )
 if floating or str ( drop . kind ) == GroundLootRules . GOOD :
  return false
 var offset = hero_point - position
 if absf ( offset . x ) <= 20.0 and absf ( offset . y ) <= 20.0 :
  return true
 if offset . length_squared ( ) < 10000.0 :
  var divider = 3.0 if str ( drop . kind ) == GroundLootRules . COINS else 2.5
  position += offset / divider
 return false
func checkpoint ( ) -> Dictionary :
 return { "item" : drop . duplicate ( ) , "position" : [ position . x , position . y ] , "height" : elevation ,
  "floating" : floating , "motion" : [ vertical_speed , acceleration , planar_speed . x , planar_speed . y ] ,
  "cursor" : cursor , "ticks_left" : ticks_left }
func restore_checkpoint ( content : LegacyLibrary , saved : Dictionary ) -> void :
 setup ( content , saved . item )
 position = Vector2 ( saved . position [ 0 ] , saved . position [ 1 ] )
 elevation = float ( saved . height )
 if caption != null : caption . position . y = elevation - 24.0
 if quality_glow != null : quality_glow . position . y = elevation
 floating = bool ( saved . floating )
 vertical_speed = float ( saved . motion [ 0 ] )
 acceleration = float ( saved . motion [ 1 ] )
 planar_speed = Vector2 ( saved . motion [ 2 ] , saved . motion [ 3 ] )
 if playable_frames > 0 :
  cursor = clampi ( int ( saved . cursor ) , 0 , playable_frames - 1 )
  _enter_frame ( )
 ticks_left = float ( saved . ticks_left )
