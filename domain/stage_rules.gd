class_name StageRules
extends RefCounted
const TOWNS = [ 3 , 5 , 6 , 7 , 8 , 144 ]
const TOWN_HANDOFF_QUESTS = { 14 : 61 , 20 : 62 , 32 : 63 , 55 : 65 , 137 : 67 , 110 : 68 , 273 : 69 }
const SPAWN_AMOUNTS = [ 1 , 2 , 3 , 4 , 5 ]
const SPAWN_SPEEDS = [ 1 , 3 , 5 , 8 , 12 , 16 ]
const DIFFICULTY_NAMES = [ "普通" , "困难" , "地狱" , "噩梦" , "炼狱" , "梦魇" , "绝境" ]
const DIFFICULTY_PERCENT = [ 100 , 150 , 200 , 250 , 300 , 350 , 400 ]
const WAVE_TICKS = 48
const SPAWNS_PER_TICK = 2
const FIRST_EXTRA_ENEMY_ID = 1000
static func completion_destination ( state : Dictionary , stage : Dictionary , scene : int , original : int ) -> int :
 if stage . is_empty ( ) or not str ( stage . get ( "kind" , "" ) ) . is_empty ( ) or original not in TOWNS :
  return original
 var vars : Dictionary = state . get ( "system_vars" , { } )
 match scene :
  11 :
   if int ( vars . get ( "0" , 0 ) ) == 30 : return original
  23 :
   if int ( vars . get ( "0" , 0 ) ) == 35 and QuestRules . status ( state , 3 ) == 100 : return original
  17 :
   if int ( vars . get ( "79" , 0 ) ) == 0 and QuestRules . status ( state , 4 ) == 100 : return original
  318 : return original
 if TOWN_HANDOFF_QUESTS . has ( scene ) and QuestRules . status ( state , int ( TOWN_HANDOFF_QUESTS [ scene ] ) ) == 1 :
  return original
 return 2
static func entry_plan ( library : LegacyLibrary , state : Dictionary , stage : Dictionary ) -> Dictionary :
 if not QuestRules . stage_open ( state , stage ) :
  return { "ok" : false , "message" : "请先完成前置任务" }
 if stage . has ( "spawn_options" ) and not valid_spawn_options ( library , stage ) :
  return { "ok" : false , "message" : "出怪倍率无效" }
 if stage . has ( "difficulty" ) and not valid_difficulty ( library , stage ) :
  return { "ok" : false , "message" : "关卡难度无效" }
 if state . get ( "settings" , { } ) . has ( "stage_options" ) and not catalog_stage ( library , stage ) . is_empty ( ) :
  stage = apply_options ( stage , shared_options ( state ) )
 var next = state . duplicate ( true )
 var cost : Dictionary = stage . get ( "entry_cost" , { } )
 if not cost . is_empty ( ) :
  var key = "%d:%d" % [ int ( cost . table ) , int ( cost . item ) ]
  var quantity = int ( cost . quantity )
  var held = int ( next . inventory . get ( key , 0 ) )
  if held < quantity :
   return { "ok" : false , "message" : "%s不足，需要%d个" % [ str ( library . row ( int ( cost . table ) , int ( cost . item ) ) . values [ 0 ] ) , quantity ] }
  next . inventory [ key ] = held - quantity
  if int ( next . inventory [ key ] ) == 0 :
   next . inventory . erase ( key )
 QuestRules . prepare_stage_selection ( library , next )
 next . system_vars [ "1" ] = int ( stage . selection )
 next . active_stage = stage . duplicate ( true )
 next . erase ( "settlement" )
 next . erase ( "revive_count" )
 return { "ok" : true , "state" : next , "message" : str ( stage . name ) }
static func tower_quest ( tower : Dictionary , quest : int ) -> bool :
 for floor_data in tower . floors :
  if CombatRules . has_id ( floor_data . complete_quests , quest ) :
   return true
 return false
static func floor_number ( tower : Dictionary , scene : int ) -> int :
 for floor_data in tower . floors :
  if int ( floor_data . scene ) == scene :
   return int ( floor_data . floor )
 return 0
static func quest_stage ( library : LegacyLibrary , state : Dictionary , quest : int ) -> Dictionary :
 var catalog : Dictionary = library . read_json ( "logic/stages.json" )
 for objective in catalog . get ( "quest_objectives" , { } ) . get ( str ( quest ) , [ ] ) :
  if not QuestRules . matches ( state , objective . conditions ) :
   continue
  for region in catalog . regions :
   for stage in region . stages :
    if CombatRules . has_id ( objective . stages , int ( stage . id ) ) and QuestRules . stage_open ( state , stage ) :
     return stage
 return { }
static func is_mainline ( stage : Dictionary ) -> bool :
 var quest = int ( stage . get ( "quest_id" , -1 ) )
 return stage . get ( "kind" , "" ) == "" and ( ( quest >= 1 and quest <= 60 ) or quest == 107 )
static func valid_spawn_options ( library : LegacyLibrary , stage : Dictionary ) -> bool :
 var options : Variant = stage . get ( "spawn_options" )
 if not options is Array or options . size ( ) != 2 :
  return false
 if not SaveValidator . integer ( options [ 0 ] , 1 , SPAWN_AMOUNTS [ -1 ] ) or not SaveValidator . integer ( options [ 1 ] , 1 , SPAWN_SPEEDS [ -1 ] ) :
  return false
 if not SPAWN_SPEEDS . has ( int ( options [ 1 ] ) ) or ( int ( options [ 0 ] ) == 1 and int ( options [ 1 ] ) == 1 ) :
  return false
 return not catalog_stage ( library , stage ) . is_empty ( )
static func valid_difficulty ( library : LegacyLibrary , stage : Dictionary ) -> bool :
 return SaveValidator . integer ( stage . get ( "difficulty" ) , 1 , DIFFICULTY_NAMES . size ( ) - 1 ) and not catalog_stage ( library , stage ) . is_empty ( )
static func difficulty_percent ( library : LegacyLibrary , stage : Dictionary , scene : int ) -> int :
 if not stage . has ( "difficulty" ) : return DIFFICULTY_PERCENT [ 0 ]
 var index = int ( stage . difficulty )
 var entry = catalog_stage ( library , stage )
 if index <= 0 or index >= DIFFICULTY_PERCENT . size ( ) or entry . is_empty ( ) or not CombatRules . has_id ( entry . rooms , scene ) :
  return DIFFICULTY_PERCENT [ 0 ]
 return DIFFICULTY_PERCENT [ index ]
static func catalog_stage ( library : LegacyLibrary , stage : Dictionary ) -> Dictionary :
 if not str ( stage . get ( "kind" , "" ) ) . is_empty ( ) or not stage . has_all ( [ "id" , "quest_id" ] ) : return { }
 for region in library . read_json ( "logic/stages.json" ) . regions :
  for entry in region . stages :
   if int ( entry . id ) == int ( stage . id ) and int ( entry . quest_id ) == int ( stage . quest_id ) :
    return entry
 return { }
static func valid_shared_options ( options : Variant ) -> bool :
 return options is Dictionary and SaveValidator . integer ( options . get ( "amount" ) , 1 , SPAWN_AMOUNTS [ -1 ] ) and SaveValidator . integer ( options . get ( "speed" ) , 1 , SPAWN_SPEEDS [ -1 ] ) and SPAWN_SPEEDS . has ( int ( options . speed ) ) and SaveValidator . integer ( options . get ( "difficulty" ) , 0 , DIFFICULTY_NAMES . size ( ) - 1 )
static func shared_options ( state : Dictionary ) -> Dictionary :
 var options : Variant = state . get ( "settings" , { } ) . get ( "stage_options" , { } )
 return options . duplicate ( ) if valid_shared_options ( options ) else { "amount" : 1 , "speed" : 1 , "difficulty" : 0 }
static func apply_options ( stage : Dictionary , options : Dictionary ) -> Dictionary :
 var chosen = stage . duplicate ( true )
 chosen . erase ( "spawn_options" )
 chosen . erase ( "difficulty" )
 if int ( options . amount ) != 1 or int ( options . speed ) != 1 : chosen . spawn_options = [ int ( options . amount ) , int ( options . speed ) ]
 if int ( options . difficulty ) != 0 : chosen . difficulty = int ( options . difficulty )
 return chosen
static func enemy_machine ( library : LegacyLibrary , definition : Array , row : Array ) -> Dictionary :
 var ai_id = int ( row [ 25 ] ) if int ( row [ 25 ] ) >= 0 else int ( definition [ 1 ] ) - 1
 return library . ai_machine ( ai_id )
static func boss_actor ( actor : Array , enemy : Array ) -> bool :
 return int ( actor [ 22 ] ) == 2 or int ( enemy [ 3 ] [ 0 ] ) >= 0
static func is_boss_xp_target ( fighter , enemy : Array ) -> bool :
 var name := str ( enemy [ 0 ] ) if enemy . size ( ) > 0 else ""
 var flagged_boss : bool = bool ( fighter . boss_actor ) or int ( fighter . loot_type ) == 2
 return flagged_boss and name . find ( "精英" ) < 0
static func regular_enemy ( machine : Dictionary , loot_type : int ) -> bool :
 return loot_type in [ 0 , 1 ] and str ( machine . get ( "name" , "" ) ) . begins_with ( "e" )
static func spawn_slots ( library : LegacyLibrary , stage : Dictionary , room : Dictionary , scene : int ) -> Dictionary :
 var slots : Dictionary = { }
 if not stage . has ( "spawn_options" ) : return slots
 var entry = catalog_stage ( library , stage )
 if entry . is_empty ( ) or not CombatRules . has_id ( entry . rooms , scene ) : return slots
 var definitions : Array = library . read_json ( "scenes/config.json" ) . object_types
 for actor in room . actors :
  var values : Array = actor . values
  var definition : Array = definitions [ int ( values [ 0 ] ) ]
  if int ( definition [ 4 ] ) != 4 or int ( values [ 14 ] ) < 0 : continue
  var enemy : Array = library . row ( 4 , int ( values [ 14 ] ) ) . values
  if not boss_actor ( values , enemy ) and regular_enemy ( enemy_machine ( library , definition , enemy ) , int ( values [ 22 ] ) ) :
   slots [ int ( actor . id ) ] = actor
 return slots
static func spawn_id ( source : int , copy : int ) -> int :
 return source if copy == 0 else FIRST_EXTRA_ENEMY_ID + source * ( SPAWN_AMOUNTS [ -1 ] - 1 ) + copy - 1
static func spawn_source_id ( editor_id : int ) -> int :
 return ( editor_id - FIRST_EXTRA_ENEMY_ID ) / ( SPAWN_AMOUNTS [ -1 ] - 1 ) if editor_id >= FIRST_EXTRA_ENEMY_ID else editor_id
static func spawn_due ( index : int , amount : int , speed : int ) -> int :
 return 1 + ( ( index / amount ) * WAVE_TICKS + speed - 1 ) / speed + ( index % amount ) / SPAWNS_PER_TICK
static func stage_info ( library : LegacyLibrary , stage : Dictionary , role : int ) -> Dictionary :
 var enemies : Dictionary = { }
 var drops : Dictionary = { }
 var pools : Dictionary = { }
 var definitions : Array = library . read_json ( "scenes/config.json" ) . object_types
 var scripts : Array = library . read_json ( "logic/scripts.json" )
 for link in library . row ( 19 , int ( stage . id ) ) . links :
  _add_preview_drop ( library , drops , link )
 for scene in stage . rooms :
  for actor in library . read_json ( "scenes/%d.json" % int ( scene ) ) . actors :
   var v : Array = actor . values
   var definition : Array = definitions [ int ( v [ 0 ] ) ]
   if int ( definition [ 4 ] ) != 4 or int ( v [ 14 ] ) < 0 or int ( v [ 6 ] ) < 0 : continue
   var enemy : Array = library . row ( 4 , int ( v [ 14 ] ) ) . values
   var boss = int ( v [ 22 ] ) == 2
   if not boss and not regular_enemy ( enemy_machine ( library , definition , enemy ) , int ( v [ 22 ] ) ) : continue
   var key = Vector2i ( int ( v [ 14 ] ) , int ( v [ 6 ] ) )
   enemies [ key ] = { "name" : str ( enemy [ 0 ] ) , "animation" : int ( v [ 6 ] ) , "action" : int ( v [ 7 ] ) , "boss" : boss or bool ( enemies . get ( key , { } ) . get ( "boss" , false ) ) }
   if int ( enemy [ 18 ] ) > 0 and int ( enemy [ 19 ] [ 0 ] ) == 17 : pools [ int ( enemy [ 19 ] [ 1 ] ) ] = false
   if boss and int ( v [ 5 ] ) >= 0 and ( int ( v [ 2 ] ) & 32 ) == 0 :
    for block in scripts [ int ( scene ) ] . scripts [ int ( v [ 5 ] ) ] :
     if int ( block . trigger . flags ) != 3 : continue
     for command in block . commands :
      if int ( command . opcode ) == 16 and int ( command . args [ 0 ] ) == 80 and int ( command . args [ 1 ] ) == 1 :
       var pool = int ( command . args [ 2 ] )
       if not pools . has ( pool ) : pools [ pool ] = true
 for reference in stage . reward_drop : pools [ int ( reference [ 1 ] ) ] = false
 for pool in pools :
  if int ( pool ) < 0 : continue
  for link in library . row ( 17 , int ( pool ) ) . links :
   var table = int ( link [ 0 ] )
   if not table in [ 1 , 2 , 14 ] or int ( link [ 1 ] ) < 0 : continue
   var item : Array = library . row ( table , int ( link [ 1 ] ) ) . values
   if int ( item [ 8 if table == 14 else 3 ] ) <= 0 : continue
   if bool ( pools [ pool ] ) and table == 2 and int ( item [ 8 ] ) != role : continue
   _add_preview_drop ( library , drops , link )
 return { "enemies" : enemies . values ( ) , "drops" : drops . values ( ) }
static func _add_preview_drop ( library : LegacyLibrary , drops : Dictionary , link : Array ) -> void :
 var table = int ( link [ 0 ] )
 var item = int ( link [ 1 ] )
 if not table in [ 1 , 2 , 14 ] or item < 0 : return
 var ref : Array = GroundLootRules . icon ( library , { "kind" : GroundLootRules . GOOD , "table" : table , "item" : item } )
 if int ( ref [ 0 ] ) >= 0 and int ( ref [ 1 ] ) >= 0 : drops [ Vector2i ( table , item ) ] = [ table , item ]
