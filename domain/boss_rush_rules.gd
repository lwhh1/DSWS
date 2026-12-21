class_name BossRushRules
extends RefCounted
const KIND = "boss_rush"
const NAMES = [ "斗神连战" , "双神连战" , "三神连战" , "四神连战" , "五神连战" , "大满贯" ]
const GRAND_SLAM = 5
const SCENE = 239
const ENTRY_INGOTS = 50
const LOCK_MESSAGE = "挑战期间不能打开背包或调整装备，请返回城镇后操作。"
const BOSSES = [
 [ 32 , 5 , "东海龙王" ] , [ 38 , 10 , "白无常" ] , [ 44 , 10 , "黑无常" ] , [ 55 , 8 , "阎王" ] ,
 [ 122 , 12 , "白晶晶" ] , [ 137 , 12 , "白晶晶·变身" ] , [ 95 , 17 , "护法金刚" ] , [ 110 , 19 , "二郎神" ] ,
 [ 264 , 6 , "鲲鹏" ] , [ 273 , 5 , "陆吾" ] , [ 74 , 14 , "哪吒" ] , [ 309 , 10 , "太上老君" ] , [ 318 , 25 , "太上老君·真身" ] ]
const FRAGMENTS = [ [ 0 , 8 ] , [ 1 ] , [ 2 ] , [ 4 , 10 ] , [ 3 ] , [ 3 ] , [ 6 ] , [ 14 ] , [ 5 , 12 ] , [ 9 , 15 ] , [ 7 ] , [ 11 , 13 ] , [ 11 , 13 ] ]
const DROP_CATEGORIES = [ 5 , 6 , 14 , 4 , 3 , 7 ]
const DROP_PERCENTAGES = [ 15 , 10 , 35 , 15 , 20 , 5 ]
const SINGLE_DROP_PERCENTAGES = [ 15 , 8 , 36 , 15 , 21 , 5 ]
static func entry_cost ( mode : int ) -> int :
 return 60 if mode == GRAND_SLAM else ENTRY_INGOTS
static func group_size ( mode : int ) -> int :
 return BOSSES . size ( ) if mode == GRAND_SLAM else mode + 1
static func floor_count ( mode : int ) -> int :
 return ceili ( float ( BOSSES . size ( ) ) / group_size ( mode ) )
static func hp_multiplier ( mode : int ) -> float :
 return 3.5 if mode == 0 else ( 1.0 if mode == GRAND_SLAM else 2.0 )
static func active ( state : Dictionary ) -> bool :
 return state . get ( "active_stage" , { } ) . get ( "kind" ) == KIND
static func route ( mode : int , random : RandomNumberGenerator ) -> Array :
 var order : Array = range ( BOSSES . size ( ) )
 var result : Array = [ ]
 if mode == GRAND_SLAM : return [ order ]
 if mode == 0 :
  for boss in order : result . append ( [ boss ] )
  return result
 order . erase ( 1 )
 order . erase ( 2 )
 for index in range ( order . size ( ) - 1 , 0 , -1 ) :
  var other = random . randi_range ( 0 , index )
  var swap = order [ index ]
  order [ index ] = order [ other ]
  order [ other ] = swap
 var count = group_size ( mode )
 var ghost_group : Array = [ 1 , 2 ]
 while ghost_group . size ( ) < count : ghost_group . append ( order . pop_back ( ) )
 while not order . is_empty ( ) :
  var group : Array = [ ]
  while group . size ( ) < count and not order . is_empty ( ) : group . append ( order . pop_back ( ) )
  var padding : Array = range ( BOSSES . size ( ) ) . filter ( func ( id ) : return id not in [ 1 , 2 ] and not group . has ( id ) )
  while group . size ( ) < count :
   var index = random . randi_range ( 0 , padding . size ( ) - 1 )
   group . append ( padding [ index ] )
   padding . remove_at ( index )
  result . append ( group )
 result . insert ( random . randi_range ( 0 , result . size ( ) - 1 ) , ghost_group )
 return result
static func attribute_source ( state : Dictionary ) -> Dictionary :
 var result = { "hero" : int ( state . hero ) , "level" : int ( state . level ) , "equipped" : state . equipped . duplicate ( ) ,
  "equipment" : [ ] , "souls" : state . get ( "souls" , { } ) . duplicate ( ) , "active_soul" : int ( state . get ( "active_soul" , -1 ) ) }
 for item in state . equipment :
  if CombatRules . has_id ( state . equipped . values ( ) , int ( item . uid ) ) : result . equipment . append ( item . duplicate ( true ) )
 return result
static func entry_plan ( library : LegacyLibrary , state : Dictionary , town : int , mode : int ,
  random : RandomNumberGenerator ) -> Dictionary :
 if mode < 0 or mode >= NAMES . size ( ) or town not in StageRules . TOWNS or not state . get ( "active_stage" , { } ) . is_empty ( ) :
  return { "ok" : false , "reason" : "unavailable" }
 if int ( state . ingots ) < entry_cost ( mode ) : return { "ok" : false , "reason" : "ingots" }
 var next = state . duplicate ( true )
 next . ingots = int ( next . ingots ) - entry_cost ( mode )
 next . active_stage = { "kind" : KIND , "id" : int ( GodFightRules . offer ( library , int ( state . level ) , 2 ) . id ) ,
  "name" : NAMES [ mode ] , "mode" : mode , "entry_scene" : SCENE , "return_scene" : town , "map_row" : 9 ,
  "rounds" : route ( mode , random ) , "round" : 0 , "attributes" : attribute_source ( state ) }
 next . pending_xp = 0
 next . erase ( "settlement" )
 next . erase ( "revive_count" )
 return { "ok" : true , "state" : next }
static func boss_stats ( library : LegacyLibrary , stage : Dictionary ) -> Dictionary :
 var stats = CombatRules . hero_stats ( library , stage . attributes )
 stats . max_hp = roundi ( int ( stats . max_hp ) * hp_multiplier ( int ( stage . mode ) ) )
 stats . hp = stats . max_hp
 return stats
static func final_round ( stage : Dictionary ) -> bool :
 return int ( stage . round ) == stage . rounds . size ( ) - 1
static func caption ( stage : Dictionary ) -> String :
 if int ( stage . mode ) == GRAND_SLAM : return "大满贯 · 13 名首领同场  全部击败后传送结算"
 if group_size ( int ( stage . mode ) ) >= 3 :
  return "%s · 第 %d / %d 层  本层 %d 名首领" % [ stage . name , int ( stage . round ) + 1 , stage . rounds . size ( ) , group_size ( int ( stage . mode ) ) ]
 var names : PackedStringArray = [ ]
 for id in stage . rounds [ int ( stage . round ) ] : names . append ( BOSSES [ int ( id ) ] [ 2 ] )
 return "%s · 第 %d / %d 层  %s" % [ stage . name , int ( stage . round ) + 1 , stage . rounds . size ( ) , " / " . join ( names ) ]
static func room ( library : LegacyLibrary , scene : int , state : Dictionary ) -> Dictionary :
 var original : Dictionary = library . read_json ( "scenes/%d.json" % scene )
 if not active ( state ) or scene != SCENE : return original
 var room = original . duplicate ( true )
 var types : Array = library . read_json ( "scenes/config.json" ) . object_types
 room . actors = room . actors . filter ( func ( actor ) : return int ( types [ int ( actor . values [ 0 ] ) ] [ 4 ] ) != 4 )
 var stage : Dictionary = state . active_stage
 if int ( stage . mode ) == GRAND_SLAM :
  room . map_data = GrandSlamArena . map_data ( library )
  room . artwork_path = GrandSlamArena . ART_PATH
  for actor in room . actors :
   var v : Array = actor . values
   if int ( types [ int ( v [ 0 ] ) ] [ 4 ] ) == 3 :
    v [ 8 ] = int ( GrandSlamArena . ENTRY . x )
    v [ 9 ] = int ( GrandSlamArena . ENTRY . y )
   elif int ( v [ 0 ] ) == 44 :
    v [ 8 ] = int ( GrandSlamArena . EXIT . x )
    v [ 9 ] = int ( GrandSlamArena . EXIT . y )
    v [ 10 ] = v [ 8 ] - 105
    v [ 11 ] = v [ 9 ] - 35
    v [ 12 ] = v [ 8 ] + 105
    v [ 13 ] = v [ 9 ] + 35
 var bosses : Array = stage . rounds [ int ( stage . round ) ]
 for index in bosses . size ( ) :
  var source : Array = BOSSES [ int ( bosses [ index ] ) ]
  var actor : Dictionary = { }
  for candidate in library . read_json ( "scenes/%d.json" % int ( source [ 0 ] ) ) . actors :
   if int ( candidate . id ) == int ( source [ 1 ] ) : actor = candidate . duplicate ( true ) ; break
  actor . id = 100 + index
  var v : Array = actor . values
  v [ 1 ] = actor . id
  v [ 2 ] = 13
  v [ 5 ] = -1
  var point = GrandSlamArena . boss_position ( index ) if int ( stage . mode ) == GRAND_SLAM else spawn_point ( index , bosses . size ( ) )
  v [ 8 ] = int ( point . x )
  v [ 9 ] = int ( point . y )
  v [ 10 ] = v [ 8 ] - 10
  v [ 11 ] = v [ 9 ] - 10
  v [ 12 ] = v [ 8 ] + 20
  v [ 13 ] = v [ 9 ] + 20
  v [ 22 ] = 2
  room . actors . append ( actor )
 return room
static func spawn_point ( index : int , count : int ) -> Vector2 :
 if count == 1 : return Vector2 ( 900 , 570 )
 if count == 2 : return Vector2 ( 700 + index * 430 , 570 + index * 40 )
 var columns = mini ( 5 , count )
 return Vector2 ( 600 + ( index % columns ) * 205 , 540 + ( index / columns ) * 45 )
static func loot_pool ( library : LegacyLibrary , stage : Dictionary , source_pool : int , settlement_slot : int = -1 , boss : int = -1 ) -> Dictionary :
 var tier = clampi ( ( int ( stage . attributes . level ) + 9 ) / 10 , 1 , 6 ) * 10
 var base = library . row ( 17 , 413 if settlement_slot < 0 else ( 430 if settlement_slot < 4 else 431 ) )
 var result : Dictionary = { "values" : base . values . duplicate ( ) , "links" : [ ] }
 var qualities = [ 3 , 4 , 5 , 6 , 7 ]
 for row in library . tables [ 2 ] . rows :
  var v : Array = row . values
  var quality = int ( v [ 2 ] )
  if not quality in qualities : continue
  var is_set_piece = int ( v [ 30 ] [ 0 ] ) == 13 and int ( v [ 30 ] [ 1 ] ) >= 0
  ## 绿/粉套装件与全部红装(套装/红色武器/红色散件)不按等级窗口裁切：全部套装与全等级红装都能在斗神连战掉落；金/橙散件仍按原等级窗口。
  var include = false
  if quality == 7 : include = true
  elif quality in [ 5 , 6 ] and is_set_piece : include = true
  elif int ( v [ 5 ] ) > tier - 10 and int ( v [ 5 ] ) <= tier : include = true
  if include :
   result . links . append ( [ 2 , int ( row . id ) , 0 , 0 ] )
 if boss >= 0 :
  for fragment in FRAGMENTS [ boss ] : result . links . append ( [ 14 , fragment , 0 , 0 ] )
 else :
  for id in library . tables [ 14 ] . rows . size ( ) : result . links . append ( [ 14 , id , 0 , 0 ] )
 return result
static func category ( roll : int , mode : int = 1 ) -> int :
 var percentages = SINGLE_DROP_PERCENTAGES if mode == 0 else DROP_PERCENTAGES
 for index in DROP_CATEGORIES . size ( ) :
  if roll < int ( percentages [ index ] ) : return DROP_CATEGORIES [ index ]
  roll -= int ( percentages [ index ] )
 return 3
static func owned_item_ids ( profile : Dictionary ) -> Dictionary :
 var owned : Dictionary = { }
 for key in [ "equipment" , "storage_equipment" , "pouch_equipment" ] :
  for entry in profile . get ( key , [ ] ) :
   if entry is Dictionary and entry . has ( "id" ) : owned [ int ( entry . id ) ] = true
 return owned
static func select_good ( library : LegacyLibrary , stage : Dictionary , pool : Dictionary , role : int ,
  later : bool , random : RandomNumberGenerator , owned : Dictionary = { } ) -> Dictionary :
 var chosen = category ( random . randi_range ( 0 , 99 ) , int ( stage . mode ) )
 var candidates : Array = [ ]
 for link in pool . links :
  if chosen == 14 :
   if int ( link [ 0 ] ) == 14 : candidates . append ( link )
  elif int ( link [ 0 ] ) == 2 :
   var row : Dictionary = library . row ( 2 , int ( link [ 1 ] ) )
   if int ( row . values [ 2 ] ) != chosen : continue
   candidates . append ( link )
 if chosen in [ 3 , 4 , 5 , 6 , 7 ] and not candidates . is_empty ( ) :
  ## 两阶段职业抽选（全品质装备）：本职业 3、其余各 1（总权 6；缺候选职业跳过并在在场职业间归一化）；
  ## 命中职业内未拥有优先，全拥有才回退整组。职业权重只作用于装备职业选择，不乘品质/类别掉率、不改装备总掉率。
  var by_role : Dictionary = { }
  for link in candidates :
   var link_role = int ( library . row ( 2 , int ( link [ 1 ] ) ) . values [ 8 ] )
   if not by_role . has ( link_role ) : by_role [ link_role ] = [ ]
   by_role [ link_role ] . append ( link )
  var role_keys : Array = by_role . keys ( )
  var weights : Array = [ ]
  var total_weight = 0
  for link_role in role_keys :
   var w = 3 if int ( link_role ) == role else 1
   weights . append ( w )
   total_weight += w
  var ticket = random . randi_range ( 0 , total_weight - 1 )
  var picked_role = int ( role_keys [ 0 ] )
  for i in role_keys . size ( ) :
   if ticket < int ( weights [ i ] ) : picked_role = int ( role_keys [ i ] ) ; break
   ticket -= int ( weights [ i ] )
  var role_candidates : Array = by_role [ picked_role ]
  var unowned : Array = role_candidates . filter ( func ( link ) : return not owned . has ( int ( link [ 1 ] ) ) )
  if not unowned . is_empty ( ) : candidates = unowned
  else : candidates = role_candidates
 return GroundLootRules . select_good ( library , { "links" : candidates } , role , false , random )
static func loot_enemy ( library : LegacyLibrary , stage : Dictionary , original : Array ) -> Array :
 var result = original . duplicate ( true )
 var tier = clampi ( ( int ( stage . attributes . level ) + 9 ) / 10 , 1 , 6 )
 var reference : Array = library . row ( 4 , 291 if tier <= 4 else ( 387 if tier == 5 else 388 ) ) . values
 result [ 2 ] = int ( stage . attributes . level )
 result [ 18 ] = reference [ 18 ]
 result [ 20 ] = reference [ 20 ]
 result [ 21 ] = reference [ 21 ]
 result [ 22 ] = EnemyDropRules . experience_base ( int ( result [ 2 ] ) )
 return result
static func valid_stage ( library : LegacyLibrary , state : Dictionary , stage : Dictionary ) -> bool :
 if not SaveValidator . integer ( stage . get ( "mode" ) , 0 , NAMES . size ( ) - 1 ) or stage . get ( "entry_scene" ) != SCENE or int ( state . get ( "scene_id" , -1 ) ) != SCENE or not SaveValidator . integer ( stage . get ( "return_scene" ) ) or int ( stage . return_scene ) not in StageRules . TOWNS :
  return false
 if stage . get ( "name" ) != NAMES [ int ( stage . mode ) ] or not stage . get ( "rounds" ) is Array : return false
 var rounds : Array = stage . rounds
 var mode = int ( stage . mode )
 if rounds . size ( ) != floor_count ( mode ) or not SaveValidator . integer ( stage . get ( "round" ) , 0 , rounds . size ( ) - 1 ) : return false
 var counts : Dictionary = { }
 var ghosts = false
 for pair in rounds :
  if not pair is Array or pair . size ( ) != group_size ( mode ) : return false
  var unique : Dictionary = { }
  for boss in pair :
   if not SaveValidator . integer ( boss , 0 , BOSSES . size ( ) - 1 ) : return false
   if unique . has ( int ( boss ) ) : return false
   unique [ int ( boss ) ] = true
   counts [ int ( boss ) ] = int ( counts . get ( int ( boss ) , 0 ) ) + 1
  if mode > 0 :
   if CombatRules . has_id ( pair , 1 ) or CombatRules . has_id ( pair , 2 ) :
    if not CombatRules . has_id ( pair , 1 ) or not CombatRules . has_id ( pair , 2 ) or ghosts : return false
    ghosts = true
 if counts . size ( ) != BOSSES . size ( ) : return false
 var repeats = 0
 for count in counts . values ( ) :
  if count not in [ 1 , 2 ] : return false
  repeats += int ( count ) - 1
 if repeats != floor_count ( mode ) * group_size ( mode ) - BOSSES . size ( ) or ( mode > 0 and not ghosts ) : return false
 if mode > 0 and ( counts . get ( 1 ) != 1 or counts . get ( 2 ) != 1 ) : return false
 var source : Variant = stage . get ( "attributes" )
 if not source is Dictionary or not SaveValidator . integer ( source . get ( "hero" ) , 0 , library . tables [ 3 ] . rows . size ( ) - 1 ) or not SaveValidator . integer ( source . get ( "level" ) , 1 , Progression . MAX_LEVEL ) or not source . get ( "equipment" ) is Array or source . equipment . size ( ) > 5 or not source . get ( "equipped" ) is Dictionary or not SaveValidator . numeric_map ( source . get ( "souls" ) ) or not SaveValidator . integer ( source . get ( "active_soul" ) , -1 , library . tables [ 14 ] . rows . size ( ) - 1 ) :
  return false
 var validator = SaveValidator . new ( library )
 for item in source . equipment :
  if not validator . equipment_error ( item ) . is_empty ( ) : return false
 for uid in source . equipped . values ( ) :
  if not SaveValidator . integer ( uid , 1 ) or not source . equipment . any ( func ( item ) : return int ( item . uid ) == int ( uid ) ) : return false
 return stage . get ( "id" ) == int ( GodFightRules . offer ( library , int ( source . level ) , 2 ) . id )
