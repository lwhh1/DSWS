class_name QuestRules
extends RefCounted
static func status ( state : Dictionary , id : int ) -> int :
 return int ( state . get ( "quests" , { } ) . get ( str ( id ) , 0 ) )
static func compare ( left : int , operation : int , right : int ) -> bool :
 match operation :
  0 : return left > right
  1 : return left >= right
  2 : return left == right
  3 : return left <= right
  4 : return left < right
  5 : return left != right
 return false
static func hero_info ( state : Dictionary , id : int ) -> int :
 match id :
  1 : return int ( state . hero )
  2 : return int ( state . level )
  7 : return int ( state . xp )
  8 : return int ( state . coins )
  9 : return int ( state . ingots )
  11 : return int ( state . get ( "skill_points" , 0 ) )
 return int ( state . get ( "hero_info" , { } ) . get ( str ( id ) , -1 ) )
static func matches ( state : Dictionary , conditions : Array ) -> bool :
 for term in conditions :
  var a : Array = term . args
  var actual : int
  var operation : int
  var expected : int
  match int ( term . opcode ) :
   0 :
    actual = status ( state , int ( a [ 0 ] ) )
    operation = int ( a [ 1 ] )
    expected = int ( a [ 2 ] )
   2 :
    actual = int ( state . get ( "system_vars" , { } ) . get ( str ( int ( a [ 0 ] ) ) , 0 ) )
    operation = int ( a [ 1 ] )
    expected = int ( a [ 2 ] )
   6 :
    actual = hero_info ( state , int ( a [ 1 ] ) )
    operation = int ( a [ 2 ] )
    expected = int ( a [ 3 ] )
   _ :
    return false
  if not compare ( actual , operation , expected ) :
   return false
 return true
static func reward ( library : LegacyLibrary , table : int , item : int , quantity : int = 1 ) -> Dictionary :
 var values : Array = library . row ( table , item ) . values
 var final_quantity = GroundLootRules . scale_soul_fragment_drop ( table , maxi ( 1 , quantity ) )
 var result = { "kind" : "equipment" if table == 2 else "item" , "table" : table , "item" : item , "quantity" : final_quantity , "name" : str ( values [ 0 ] ) }
 if table == 1 and int ( values [ 6 ] ) in [ 7 , 8 , 10 ] :
  result . kind = { 7 : "coins" , 8 : "ingots" , 10 : "xp" } [ int ( values [ 6 ] ) ]
  result . quantity = int ( values [ 30 ] )
 return result
static func rewards ( library : LegacyLibrary , id : int , hero : int ) -> Array :
 var row = library . row ( 20 , id )
 var result : Array = [ ]
 for pair in [ [ "xp" , int ( row . values [ 2 ] ) ] , [ "coins" , int ( row . values [ 3 ] ) ] ] :
  if int ( pair [ 1 ] ) > 0 :
   result . append ( { "kind" : pair [ 0 ] , "name" : pair [ 0 ] , "quantity" : pair [ 1 ] } )
 for link in row . links :
  var table = int ( link [ 0 ] )
  var item = int ( link [ 1 ] )
  if table == 2 and int ( library . row ( 2 , item ) . values [ 8 ] ) != hero :
   continue
  result . append ( reward ( library , table , item , maxi ( 1 , int ( link [ 2 ] ) ) ) )
 return result
static func set_status ( library : LegacyLibrary , next : Dictionary , id : int , value : int , seed_value : int ) -> Array :
 var before = status ( next , id )
 if before == 100 and can_claim ( next , id ) : return [ ]
 next . quests [ str ( id ) ] = value
 if value != 100 or before == 100 :
  return [ ]
 if is_side_quest ( library , id ) :
  if not next . has ( "pending_side_rewards" ) : next . pending_side_rewards = { }
  next . pending_side_rewards [ str ( id ) ] = seed_value
  return [ ]
 var granted = rewards ( library , id , int ( next . hero ) )
 PurchaseService . grant ( next , granted , library , seed_value )
 Progression . settle ( library , next )
 return granted
static func is_side_quest ( library : LegacyLibrary , id : int ) -> bool :
 for quest in library . read_json ( "logic/quests.json" ) . missions :
  if int ( quest . id ) == id : return int ( quest . type ) == 1 and not str ( quest . name ) . is_empty ( )
 return false
static func can_claim ( state : Dictionary , id : int ) -> bool :
 return status ( state , id ) == 100 and state . get ( "pending_side_rewards" , { } ) . has ( str ( id ) )
static func completion_notice ( library : LegacyLibrary , before : Dictionary , after : Dictionary ) -> String :
 var names : PackedStringArray = [ ]
 var pending = false
 var granted = false
 for quest in library . read_json ( "logic/quests.json" ) . missions :
  var id = int ( quest . id )
  if str ( quest . name ) . is_empty ( ) or status ( before , id ) == 100 or status ( after , id ) != 100 : continue
  names . append ( str ( quest . name ) )
  if can_claim ( after , id ) : pending = true
  elif not rewards ( library , id , int ( after . hero ) ) . is_empty ( ) : granted = true
 if names . is_empty ( ) : return ""
 var text = "任务完成：" + "、" . join ( names )
 if pending :
  text += "\n" + ( "主线奖励已发放；" if granted else "" ) + "支线奖励请到「任务」→「支线」领取"
 elif granted : text += "\n奖励已发放"
 var route = story_route_quest ( after )
 if route >= 0 : text += "\n下一步：" + story_route_name ( route ) + "，可点击主城主线提示直接前往"
 return text
static func story_route_quest ( state : Dictionary ) -> int :
 if status ( state , 16 ) == 100 and status ( state , 102 ) == 1 and status ( state , 17 ) == 0 : return 102
 if status ( state , 102 ) == 100 and status ( state , 17 ) == 1 : return 17
 return -1
static func story_route_name ( id : int ) -> String :
 return "阎王挑战" if id == 102 else "万妖洞3"
static func story_route_description ( id : int ) -> String :
 if id == 102 : return "万妖洞第二关已完成。下一步前往地府完成「阎王挑战」，随后开放万妖洞第三关。点击下方「前往」即可进入挑战。"
 return "阎王挑战已完成，请继续前往万妖洞第三关除妖。"
static func claim_side_reward ( library : LegacyLibrary , next : Dictionary , id : int ) -> bool :
 if not can_claim ( next , id ) or not is_side_quest ( library , id ) : return false
 var pending : Dictionary = next . pending_side_rewards
 PurchaseService . grant ( next , rewards ( library , id , int ( next . hero ) ) , library , int ( pending [ str ( id ) ] ) )
 pending . erase ( str ( id ) )
 if pending . is_empty ( ) : next . erase ( "pending_side_rewards" )
 Progression . settle ( library , next )
 return true
static func stage_open ( state : Dictionary , stage : Dictionary ) -> bool :
 return status ( state , int ( stage . quest_id ) ) != 0 or CombatRules . has_id ( state . completed_stages , int ( stage . id ) )
static func active_main ( library : LegacyLibrary , state : Dictionary , id : int ) -> bool :
 return status ( state , id ) == 1 and int ( library . row ( 20 , id ) . values [ 1 ] ) == 0
static func mark_stage_selection ( next : Dictionary ) -> void :
 if not next . has ( "system_vars" ) :
  next . system_vars = { }
 if status ( next , 1 ) == 1 and int ( next . system_vars . get ( "0" , 0 ) ) < 20 :
  next . system_vars [ "0" ] = 20
 next . system_vars [ "49" ] = 1
static func prepare_stage_selection ( library : LegacyLibrary , next : Dictionary ) -> void :
 mark_stage_selection ( next )
 var scripts : Array = library . read_json ( "logic/scripts.json" )
 for block in scripts [ 2 ] . scripts [ 7 ] :
  if matches ( next , block . trigger . commands ) :
   for command in block . commands :
    if int ( command . opcode ) == 16 :
     next . system_vars [ str ( int ( command . args [ 0 ] ) ) ] = int ( command . args [ 2 ] )
static func enter_room ( library : LegacyLibrary , next : Dictionary , id : int ) -> void :
 if not next . has ( "system_vars" ) :
  next . system_vars = { }
 var reserve : Dictionary = next . get ( "menu_script" , { } ) . get ( "reserve" , { } )
 if not reserve . is_empty ( ) : InventoryService . restore_virtual_bag ( library , next , reserve )
 for variable in library . read_json ( "logic/quests.json" ) . variables :
  if int ( variable . scope ) > 1 :
   next . system_vars . erase ( str ( int ( variable . id ) ) )
 next . scene_id = id
 next . script_runtime = { "scene" : id , "cursors" : { } }
 next . pending_story = [ ]
 next . pending_transition = { }
 next . erase ( "scene_playback" )
 next . erase ( "training_step" )
 next . erase ( "soul_guide_step" )
 next . erase ( "menu_script" )
