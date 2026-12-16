class_name ScriptService
extends RefCounted
const TRAINING_GUIDES = { 220 : 0 , 243 : 10 , 328 : 21 , 332 : 22 }
const TRAINING_EXIT_ROOMS = [ 222 , 223 , 330 , 334 ]
const OPENING_SCENES = [ 245 , 246 , 327 , 331 ]
const PROLOGUE_SCENES = OPENING_SCENES + [ 221 , 244 , 329 , 333 , 222 , 223 , 330 , 334 ]
const ENDING_SCENE = 318
const PRESENTATION_OPS = [ 3 , 4 , 5 , 22 , 24 , 26 ]
const MENU_GUIDES = { 0 : [ 2 , 7 ] , 1 : [ 2 , 7 ] , 335 : [ 2 , 7 ] , 336 : [ 2 , 7 ] , 3 : [ 1 , 3 , 4 , 5 , 6 , 7 , 12 , 13 , 14 , 18 , 19 , 20 ] , 2 : [ 9 ] , 6 : [ 12 ] }
const EQUIPMENT_GUIDES = [ 3 , 4 , 5 ]
const SOUL_BATTLE_SCENE = 15
const SOUL_BATTLE_GUIDE = 11
var content : LegacyLibrary
var scripts : Array
var definitions : Array
var scene_id : int = -1
var bindings : Array [ Dictionary ] = [ ]
var side_quest_ids : Dictionary = { }
var _npc_ids : Dictionary = { }
func _init ( library : LegacyLibrary ) -> void :
 content = library
 scripts = content . read_json ( "logic/scripts.json" )
 definitions = content . read_json ( "scenes/config.json" ) . object_types
 for quest in content . read_json ( "logic/quests.json" ) . missions :
  if int ( quest . type ) == 1 and not str ( quest . name ) . is_empty ( ) : side_quest_ids [ int ( quest . id ) ] = true
func bind_scene ( id : int ) -> void :
 scene_id = id
 bindings . clear ( )
 _npc_ids . clear ( )
 for actor in content . read_json ( "scenes/%d.json" % id ) . actors :
  var v : Array = actor . values
  var table = int ( definitions [ int ( v [ 0 ] ) ] [ 4 ] )
  if table == 24 and int ( v [ 6 ] ) >= 0 : _npc_ids [ int ( actor . id ) ] = true
  if int ( v [ 5 ] ) < 0 or ( int ( v [ 2 ] ) & 32 ) != 0 :
   continue
  bindings . append ( { "actor" : int ( actor . id ) , "script" : int ( v [ 5 ] ) , "type" : int ( v [ 0 ] ) ,
   "table" : table , "rectangle" : Rect2 ( v [ 10 ] , v [ 11 ] , v [ 12 ] - v [ 10 ] , v [ 13 ] - v [ 11 ] ) } )
func side_quest_markers ( state : Dictionary ) -> Dictionary :
 var markers : Dictionary = { }
 var runtime : Dictionary = state . get ( "script_runtime" , { } )
 var cursors : Dictionary = runtime . get ( "cursors" , { } ) if int ( runtime . get ( "scene" , -1 ) ) == scene_id else { }
 for binding in bindings :
  if int ( binding . table ) != 24 or not binding . rectangle . has_area ( ) : continue
  var actor = int ( binding . actor )
  var blocks : Array = scripts [ scene_id ] . scripts [ int ( binding . script ) ]
  for index in range ( int ( cursors . get ( str ( actor ) , 0 ) ) , blocks . size ( ) ) :
   var block : Dictionary = blocks [ index ]
   if int ( block . trigger . flags ) != 0 or not QuestRules . matches ( state , block . trigger . commands ) : continue
   for condition in block . trigger . commands :
    if int ( condition . opcode ) != 0 : continue
    var quest = int ( condition . args [ 0 ] )
    if not side_quest_ids . has ( quest ) : continue
    var status = QuestRules . status ( state , quest )
    if status >= 100 : continue
    markers [ actor ] = 15 if status == 2 else 16
    if status == 2 : break
   if int ( markers . get ( actor , -1 ) ) == 15 : break
 return markers
func npc_markers ( state : Dictionary ) -> Dictionary :
 var markers = side_quest_markers ( state )
 if not MENU_GUIDES . has ( scene_id ) : return markers
 var lesson : Dictionary = state . get ( "menu_script" , { } )
 if not lesson . is_empty ( ) :
  var block : Dictionary = scripts [ scene_id ] . scripts [ int ( lesson . script ) ] [ int ( lesson . block ) ]
  _mark_guide_npc ( markers , int ( lesson . actor ) , block . commands )
  return markers
 var runtime : Dictionary = state . get ( "script_runtime" , { } )
 var cursors : Dictionary = runtime . get ( "cursors" , { } ) if int ( runtime . get ( "scene" , -1 ) ) == scene_id else { }
 for binding in bindings :
  var actor = int ( binding . actor )
  var blocks : Array = scripts [ scene_id ] . scripts [ int ( binding . script ) ]
  for index in range ( int ( cursors . get ( str ( actor ) , 0 ) ) , blocks . size ( ) ) :
   var block : Dictionary = blocks [ index ]
   if int ( block . trigger . flags ) not in [ 0 , 4 ] or not QuestRules . matches ( state , block . trigger . commands ) or not has_menu_guide ( scene_id , block . commands ) : continue
   _mark_guide_npc ( markers , actor , block . commands )
 return markers
func _mark_guide_npc ( markers : Dictionary , actor : int , commands : Array ) -> void :
 if _npc_ids . has ( actor ) :
  markers [ actor ] = 15
  return
 for command in commands :
  if int ( command . opcode ) == 10 and _npc_ids . has ( int ( command . args [ 1 ] ) ) :
   markers [ int ( command . args [ 1 ] ) ] = 15
func eligible ( state : Dictionary , hero_position : Vector2 , cleared : bool , dead_actors : Array ,
  death_actor : int = -1 , only_script : int = -1 , allow_portal : bool = true ,
  portal_only : bool = false ) -> Dictionary :
 var runtime : Dictionary = state . get ( "script_runtime" , { } )
 var cursors : Dictionary = runtime . get ( "cursors" , { } ) if int ( runtime . get ( "scene" , -1 ) ) == scene_id else { }
 for binding in bindings :
  var portal = int ( binding . type ) == 44
  if portal and ( not allow_portal or not cleared ) : continue
  if portal_only and not portal : continue
  if only_script >= 0 and int ( binding . script ) != only_script : continue
  if death_actor >= 0 and ( int ( binding . actor ) != death_actor or int ( binding . table ) != 4 ) :
   continue
  var blocks : Array = scripts [ scene_id ] . scripts [ int ( binding . script ) ]
  var cursor = int ( cursors . get ( str ( binding . actor ) , 0 ) )
  var selected : Dictionary = { }
  for index in range ( cursor , blocks . size ( ) ) :
   var block : Dictionary = blocks [ index ]
   var flag = int ( block . trigger . flags )
   if death_actor >= 0 and flag != 3 : continue
   if flag == 0 :
    if not binding . rectangle . has_point ( hero_position ) :
     continue
   elif flag == 3 :
    if int ( binding . table ) == 4 :
     if not CombatRules . has_id ( dead_actors , int ( binding . actor ) ) :
      continue
    elif int ( binding . type ) == 27 :
     if not cleared :
      continue
    else :
     continue
   if QuestRules . matches ( state , block . trigger . commands ) :
    selected = { "binding" : binding , "index" : index , "block" : block }
  if not selected . is_empty ( ) :
   return selected
 return { }
func death_drop_pool ( state : Dictionary , actor : int ) -> int :
 var pool = int ( state . get ( "system_vars" , { } ) . get ( "80" , -1 ) )
 var selected = eligible ( state , Vector2 . ZERO , false , [ actor ] , actor )
 if selected . is_empty ( ) : return pool
 for command in selected . block . commands :
  if int ( command . opcode ) == 16 and int ( command . args [ 0 ] ) == 80 :
   pool = int ( command . args [ 2 ] )
 return pool
func plan ( state : Dictionary , selected : Dictionary , random_seed : int ) -> Dictionary :
 var next = state . duplicate ( true )
 if not next . has ( "system_vars" ) :
  next . system_vars = { }
 if not next . has ( "hero_info" ) :
  next . hero_info = { }
 if int ( next . get ( "script_runtime" , { } ) . get ( "scene" , -1 ) ) != scene_id :
  next . script_runtime = { "scene" : scene_id , "cursors" : { } }
 var binding : Dictionary = selected . binding
 var script_id = int ( binding . script )
 var first = int ( selected . get ( "first" , 0 ) )
 if first == 0 :
  var block_count = scripts [ scene_id ] . scripts [ script_id ] . size ( )
  next . script_runtime . cursors [ str ( binding . actor ) ] = ( int ( selected . index ) + 1 ) % block_count
 var commands : Array = selected . block . commands
 var new_route = state . has ( "hero_name" ) and not bool ( state . get ( "intro_received" , false ) )
 var guided = ( new_route or state . has ( "menu_script" ) ) and has_menu_guide ( scene_id , commands )
 var end = menu_segment_end ( scene_id , commands , first ) if guided else commands . size ( )
 var prior_lesson : Dictionary = next . get ( "menu_script" , { } )
 var reserve : Dictionary = prior_lesson . get ( "reserve" , { } )
 var lesson_uid = int ( prior_lesson . get ( "equipment_uid" , -1 ) )
 if guided :
  next . erase ( "menu_script" )
  if end < commands . size ( ) :
   next . menu_script = { "actor" : int ( binding . actor ) , "script" : script_id , "block" : int ( selected . index ) ,
    "command" : end , "step" : 0 if menu_guide ( scene_id , commands [ end ] ) >= 0 else -1 }
 var effects : Array = [ ]
 var granted : Array = [ ]
 var unsupported : Array = [ ]
 var story : Array = [ ]
 var transition : Dictionary = { }
 var cinematic = ( guided or scene_id in PROLOGUE_SCENES or scene_id == ENDING_SCENE ) and plays_prologue ( scene_id , commands )
 if cinematic :
  var history : Array = next . get ( "scene_playback" , [ ] )
  if first > 0 :
   history [ -1 ] [ 3 ] = end
  else :
   var record = [ script_id , int ( selected . index ) , 0 ]
   if guided : record . append ( end )
   history . append ( record )
  next . scene_playback = history
 var intro_equipment_given = bool ( state . get ( "intro_received" , false ) ) and ( ( scene_id == 1 and script_id == 3 ) or ( scene_id == 0 and script_id == 4 ) )
 if scene_id in TRAINING_GUIDES and not next . has ( "prologue_loans" ) and selected . block . commands . any ( func ( command ) : return int ( command . opcode ) == 39 and int ( command . args [ 1 ] ) in [ 2 , 6 ] ) :
  next . prologue_loans = { "equipment" : [ ] , "skill_indices" : [ ] , "equipped" : next . equipped . duplicate ( ) ,
   "skills" : next . skills . duplicate ( ) , "slots" : next . get ( "skill_slots" , { } ) . duplicate ( ) }
 var loans : Dictionary = next . get ( "prologue_loans" , { } )
 for index in range ( first , end ) :
  var command : Dictionary = commands [ index ]
  var opcode = int ( command . opcode )
  var a : Array = command . args
  match opcode :
   2 :
    transition = { "scene" : int ( a [ 0 ] ) , "tile" : [ int ( a [ 1 ] ) , int ( a [ 2 ] ) ] , "facing" : int ( a [ 3 ] ) }
   6 :
    if int ( a [ 3 ] ) != 0 :
     effects . append ( { "type" : "actor_property" , "args" : a } )
     continue
    var key = { 1 : "hero" , 2 : "level" , 7 : "xp" , 8 : "coins" , 9 : "ingots" , 11 : "skill_points" } . get ( int ( a [ 0 ] ) , "" )
    if key != "" :
     if intro_equipment_given and key == "level" :
      next . level = maxi ( int ( next . level ) , int ( a [ 2 ] ) )
     else :
      next [ key ] = int ( a [ 2 ] ) if int ( a [ 1 ] ) == 1 else int ( next [ key ] ) + int ( a [ 2 ] )
     if key == "level" : next . level = clampi ( int ( next . level ) , 1 , Progression . MAX_LEVEL )
    else :
     next . hero_info [ str ( int ( a [ 0 ] ) ) ] = int ( a [ 2 ] ) if int ( a [ 1 ] ) == 1 else int ( next . hero_info . get ( str ( int ( a [ 0 ] ) ) , 0 ) ) + int ( a [ 2 ] )
    effects . append ( { "type" : "hero_property" , "args" : a } )
   7 , 8 , 39 :
    if opcode == 8 and intro_equipment_given :
     continue
    var table = int ( a [ 1 ] ) if opcode == 39 else ( 2 if opcode == 8 else 1 )
    var item = int ( a [ 2 ] ) if opcode == 39 else int ( a [ 1 ] )
    var quantity = int ( a [ 3 ] ) if opcode == 39 else int ( a [ 2 ] )
    if opcode == 39 and table == 6 :
     if SkillRules . grant_script ( content , next , item , int ( next . system_vars . get ( "66" , 0 ) ) ) :
      effects . append ( { "type" : "skill_learned" , "row" : item } )
      if scene_id in TRAINING_GUIDES and not loans . is_empty ( ) :
       var skill_index = int ( content . row ( 6 , item ) . values [ 4 ] )
       if not CombatRules . has_id ( loans . skill_indices , skill_index ) : loans . skill_indices . append ( skill_index )
     else : unsupported . append ( opcode )
     continue
    var reward = QuestRules . reward ( content , table , item , quantity )
    var equipment_options : Dictionary = { }
    var first_uid = int ( next . next_item_id )
    if reward . kind == "equipment" :
     var preset = int ( next . system_vars . get ( "69" , 0 ) )
     equipment_options = { "auto_equip" : bool ( next . system_vars . get ( "65" , 0 ) ) ,
      "level" : int ( next . system_vars . get ( "70" , 0 ) ) , "quality" : 4 - preset if preset in [ 2 , 3 , 4 ] else 3 ,
      "sockets" : int ( next . system_vars . get ( "67" , 0 ) ) , "rare_count" : int ( next . system_vars . get ( "68" , 0 ) ) }
     if not reserve . is_empty ( ) : lesson_uid = first_uid
    PurchaseService . grant ( next , [ reward ] , content , random_seed + granted . size ( ) , equipment_options )
    if scene_id in TRAINING_GUIDES and not loans . is_empty ( ) and bool ( equipment_options . get ( "auto_equip" , false ) ) :
     for uid in range ( first_uid , int ( next . next_item_id ) ) : loans . equipment . append ( uid )
    granted . append ( reward )
   10 :
    var id = int ( a [ 4 ] )
    if id >= 0 and id < scripts [ scene_id ] . dialogs . size ( ) :
     story . append ( dialog_line ( next , a ) )
   15 :
    if int ( a [ 1 ] ) == 1 :
     granted . append_array ( QuestRules . set_status ( content , next , int ( a [ 0 ] ) , int ( a [ 2 ] ) , random_seed + granted . size ( ) ) )
   16 :
    var unlock = int ( HeroUnlockStore . CAMPAIGN_UNLOCKS . get ( int ( a [ 0 ] ) , -1 ) )
    if unlock >= 0 :
     if not CombatRules . has_id ( next . unlocked_heroes , unlock ) :
      next . unlocked_heroes . append ( unlock )
      next . unlocked_heroes . sort ( )
     effects . append ( { "type" : "hero_unlock" , "hero" : unlock } )
     continue
    var key = str ( int ( a [ 0 ] ) )
    if cinematic and key == "72" and scene_id in TRAINING_EXIT_ROOMS : continue
    if key == "97" and next . has ( "training_step" ) : continue
    next . system_vars [ key ] = int ( a [ 2 ] ) if int ( a [ 1 ] ) != 0 else int ( next . system_vars . get ( key , 0 ) ) + int ( a [ 2 ] )
    if guided and key == "73" :
     if int ( next . system_vars [ key ] ) == 1 :
      InventoryService . migrate ( content , next )
      var worn : Array = next . equipped . values ( )
      reserve = { "equipment" : next . equipment . filter ( func ( item ) : return not CombatRules . has_id ( worn , int ( item . uid ) ) ) ,
       "inventory" : next . inventory }
      lesson_uid = -1
      next . equipment = next . equipment . filter ( func ( item ) : return CombatRules . has_id ( worn , int ( item . uid ) ) )
      next . inventory = { }
     elif not reserve . is_empty ( ) :
      InventoryService . restore_virtual_bag ( content , next , reserve )
      reserve = { }
    if key == "72" and int ( next . system_vars [ key ] ) == 1 and scene_id in TRAINING_EXIT_ROOMS :
     finish_training ( next )
    effects . append ( { "type" : "system_variable" , "id" : int ( a [ 0 ] ) , "value" : int ( next . system_vars [ key ] ) } )
   17 :
    next . music_id = int ( a [ 0 ] )
    effects . append ( { "type" : "music" , "id" : int ( a [ 0 ] ) } )
   27 :
    if int ( a [ 0 ] ) == int ( TRAINING_GUIDES . get ( scene_id , -1 ) ) :
     next . training_step = 0
    elif scene_id == SOUL_BATTLE_SCENE and int ( a [ 0 ] ) == SOUL_BATTLE_GUIDE :
     if next . has ( "active_soul" ) : next . soul_guide_step = 0
    else :
     effects . append ( { "type" : "scene_command" , "opcode" : opcode , "args" : a , "records" : command . get ( "records" , [ ] ) } )
   1 , 3 , 4 , 5 , 22 , 23 , 24 , 25 , 26 , 30 :
    effects . append ( { "type" : "scene_command" , "opcode" : opcode , "args" : a , "records" : command . get ( "records" , [ ] ) } )
   _ :
    unsupported . append ( opcode )
 if not reserve . is_empty ( ) :
  next . menu_script . reserve = reserve
  if lesson_uid >= 0 : next . menu_script . equipment_uid = lesson_uid
 Progression . settle ( content , next )
 next . pending_story = story
 next . pending_transition = transition
 return { "state" : next , "effects" : effects , "rewards" : granted , "unsupported" : unsupported ,
  "scene" : scene_id , "actor" : binding . actor , "script" : script_id , "block" : selected . index }
static func plays_prologue ( scene : int , commands : Array ) -> bool :
 return ( scene in PROLOGUE_SCENES or scene == ENDING_SCENE or has_menu_guide ( scene , commands ) ) and commands . any ( func ( command ) : return int ( command . opcode ) in PRESENTATION_OPS )
static func menu_guide ( scene : int , command : Dictionary ) -> int :
 if int ( command . opcode ) != 27 : return -1
 var id = int ( command . args [ 0 ] )
 return id if id in MENU_GUIDES . get ( scene , [ ] ) else -1
static func has_menu_guide ( scene : int , commands : Array ) -> bool :
 return MENU_GUIDES . has ( scene ) and commands . any ( func ( command ) : return menu_guide ( scene , command ) >= 0 )
static func menu_segment_end ( scene : int , commands : Array , first : int ) -> int :
 var dialogue = false
 for index in range ( first , commands . size ( ) ) :
  var command : Dictionary = commands [ index ]
  var is_line = int ( command . opcode ) == 10
  if menu_guide ( scene , command ) >= 0 or ( dialogue and not is_line ) : return index
  dialogue = is_line
 return commands . size ( )
func active_menu_guide ( state : Dictionary ) -> int :
 var record : Dictionary = state . get ( "menu_script" , { } )
 if int ( record . get ( "step" , -1 ) ) < 0 : return -1
 var commands : Array = scripts [ scene_id ] . scripts [ int ( record . script ) ] [ int ( record . block ) ] . commands
 return menu_guide ( scene_id , commands [ int ( record . command ) ] )
func continue_menu_script ( state : Dictionary , random_seed : int , completed_guide : bool ) -> Dictionary :
 var record : Dictionary = state . menu_script
 for binding in bindings :
  if int ( binding . actor ) == int ( record . actor ) and int ( binding . script ) == int ( record . script ) :
   var block : Dictionary = scripts [ scene_id ] . scripts [ int ( record . script ) ] [ int ( record . block ) ]
   return plan ( state , { "binding" : binding , "index" : int ( record . block ) , "block" : block ,
    "first" : int ( record . command ) + int ( completed_guide ) } , random_seed )
 return { }
func menu_equipment ( state : Dictionary , slot : int ) -> int :
 var record : Dictionary = state . menu_script
 for command in scripts [ scene_id ] . scripts [ int ( record . script ) ] [ int ( record . block ) ] . commands :
  if int ( command . opcode ) != 8 : continue
  var item = int ( command . args [ 1 ] )
  if int ( content . row ( 2 , item ) . values [ 11 ] ) == slot : return item
 return -1
func menu_material ( state : Dictionary , kind : int ) -> int :
 var record : Dictionary = state . menu_script
 for command in scripts [ scene_id ] . scripts [ int ( record . script ) ] [ int ( record . block ) ] . commands :
  if int ( command . opcode ) != 39 or int ( command . args [ 1 ] ) != 1 : continue
  var item = int ( command . args [ 2 ] )
  if int ( content . row ( 1 , item ) . values [ 6 ] ) == kind : return item
 return -1
func playback_commands ( record : Array ) -> Array :
 var commands : Array = scripts [ scene_id ] . scripts [ int ( record [ 0 ] ) ] [ int ( record [ 1 ] ) ] . commands
 return commands . slice ( 0 , int ( record [ 3 ] ) ) if record . size ( ) == 4 else commands
func finish_training ( next : Dictionary ) -> void :
 next . system_vars [ "72" ] = 1
 next . skill_points = maxi ( int ( next . skill_points ) , 3 )
 _restore_training_loadout ( next )
func restart_training ( next : Dictionary ) -> void :
 _restore_training_loadout ( next )
 next . system_vars [ "0" ] = 0
 next . system_vars . erase ( "97" )
func _restore_training_loadout ( next : Dictionary ) -> void :
 var loans : Dictionary = next . get ( "prologue_loans" , { } )
 if loans . is_empty ( ) : return
 var borrowed : Array = loans . equipment
 for field in [ "equipment" , "storage_equipment" , "pouch_equipment" ] :
  if next . has ( field ) :
   next [ field ] = next [ field ] . filter ( func ( item ) : return not CombatRules . has_id ( borrowed , int ( item . uid ) ) )
 for slot in next . equipped . keys ( ) :
  if CombatRules . has_id ( borrowed , int ( next . equipped [ slot ] ) ) : next . equipped . erase ( slot )
 for slot in loans . equipped :
  var original = int ( loans . equipped [ slot ] )
  if not next . equipped . has ( slot ) and next . equipment . any ( func ( item ) : return int ( item . uid ) == original ) :
   next . equipped [ slot ] = original
 var indices : Array = loans . skill_indices
 for row in next . skills . keys ( ) :
  if CombatRules . has_id ( indices , int ( content . row ( 6 , int ( row ) ) . values [ 4 ] ) ) : next . skills . erase ( row )
 for row in loans . skills :
  if CombatRules . has_id ( indices , int ( content . row ( 6 , int ( row ) ) . values [ 4 ] ) ) : next . skills [ row ] = loans . skills [ row ]
 var slots : Dictionary = next . get ( "skill_slots" , { } )
 for key in slots . keys ( ) :
  if CombatRules . has_id ( indices , int ( slots [ key ] ) ) : slots . erase ( key )
 for key in loans . slots :
  var index = int ( loans . slots [ key ] )
  if not slots . has ( key ) and not CombatRules . has_id ( slots . values ( ) , index ) :
   var skill = SkillRules . record ( content , next , index )
   if not skill . is_empty ( ) and int ( skill . level ) > 0 : slots [ key ] = index
 next . skill_slots = slots
 next . erase ( "prologue_loans" )
func dialog_line ( state : Dictionary , args : Array ) -> Dictionary :
 var actor_id = int ( args [ 1 ] )
 var actors : Array = content . read_json ( "scenes/%d.json" % scene_id ) . actors
 var values : Array = [ ]
 for actor in actors :
  if int ( actor . id ) == actor_id :
   values = actor . values
   break
 var is_hero = not values . is_empty ( ) and int ( definitions [ int ( values [ 0 ] ) ] [ 4 ] ) == 3
 var portrait : Array = [ int ( content . read_json ( "scenes/config.json" ) . defaults [ 1 ] ) , int ( args [ 3 ] ) - 1 ]
 var name = ""
 var portrait_kind = "illustration"
 if is_hero :
  portrait = content . row ( 3 , int ( state . hero ) ) . values [ 36 ] . duplicate ( )
 elif values . size ( ) > 23 and int ( values [ 23 ] ) >= 0 and int ( values [ 23 ] ) < content . tables [ 24 ] . rows . size ( ) :
  name = str ( content . row ( 24 , int ( values [ 23 ] ) ) . values [ 0 ] )
  if int ( args [ 3 ] ) <= 0 and int ( values [ 6 ] ) >= 0 and int ( values [ 7 ] ) >= 0 :
   portrait = [ int ( values [ 6 ] ) , int ( values [ 7 ] ) ]
   portrait_kind = "npc_actor"
 return { "text" : str ( scripts [ scene_id ] . dialogs [ int ( args [ 4 ] ) ] . text ) , "speaker" : actor_id ,
  "hero" : is_hero , "name" : name , "portrait" : portrait , "portrait_kind" : portrait_kind , "mode" : clampi ( int ( args [ 2 ] ) , 0 , 2 ) }
func dialogue_for_display ( line : Dictionary ) -> Dictionary :
 var portrait : Array = line . get ( "portrait" , [ -1 , -1 ] )
 if int ( line . get ( "mode" , 0 ) ) == 2 or bool ( line . get ( "hero" , false ) ) or str ( line . get ( "name" , "" ) ) . is_empty ( ) or ( int ( portrait [ 0 ] ) >= 0 and int ( portrait [ 1 ] ) >= 0 ) :
  return line
 for actor in content . read_json ( "scenes/%d.json" % scene_id ) . actors :
  if int ( actor . id ) != int ( line . get ( "speaker" , -1 ) ) : continue
  var values : Array = actor . values
  if values . size ( ) > 23 and int ( values [ 23 ] ) >= 0 and int ( values [ 23 ] ) < content . tables [ 24 ] . rows . size ( ) and int ( values [ 6 ] ) >= 0 and int ( values [ 7 ] ) >= 0 :
   var restored = line . duplicate ( true )
   restored . portrait = [ int ( values [ 6 ] ) , int ( values [ 7 ] ) ]
   restored . portrait_kind = "npc_actor"
   return restored
  break
 return line
