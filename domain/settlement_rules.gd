class_name SettlementRules
extends RefCounted
const SMALL_COUNT = 4
const SPECIAL = 4
const VICTORY_TICKS = 206
const COMBO_WINDOW = 80
const BLESSING_INGOTS = 10
static func available ( library : LegacyLibrary , stage : Dictionary ) -> bool :
 var id = int ( stage . get ( "id" , -1 ) )
 if stage . get ( "kind" ) == MoneyStageRules . KIND :
  return id >= 0 and id < library . tables [ 45 ] . rows . size ( )
 if stage . get ( "kind" ) in [ GodFightRules . KIND , BossRushRules . KIND ] :
  return id >= 0 and id < library . tables [ 33 ] . rows . size ( )
 if stage . get ( "kind" , "" ) == "tower" or id < 0 or id >= library . tables [ 19 ] . rows . size ( ) :
  return false
 var values : Array = library . row ( 19 , id ) . values
 var pool_count : int = library . tables [ 17 ] . rows . size ( )
 var small = int ( values [ 5 ] [ 1 ] )
 var special = int ( values [ 6 ] [ 1 ] )
 return int ( values [ 5 ] [ 0 ] ) == 17 and small >= 0 and small < pool_count and int ( values [ 6 ] [ 0 ] ) == 17 and special >= 0 and special < pool_count and int ( values [ 12 ] ) >= 0
static func stage_has_room ( library : LegacyLibrary , stage : Dictionary , scene : int ) -> bool :
 if not available ( library , stage ) : return false
 if stage . get ( "kind" ) == MoneyStageRules . KIND : return int ( library . row ( 45 , int ( stage . id ) ) . values [ 5 ] ) == scene
 if stage . get ( "kind" ) == GodFightRules . KIND : return GodFightRules . has_room ( library , stage , scene )
 if stage . get ( "kind" ) == BossRushRules . KIND : return scene == BossRushRules . SCENE
 for region in library . read_json ( "logic/stages.json" ) . regions :
  for original in region . stages :
   if int ( original . id ) == int ( stage . id ) : return CombatRules . has_id ( original . rooms , scene )
 return false
static func grade ( hp_percent : int ) -> int :
 if hp_percent > 80 : return 3
 if hp_percent > 60 : return 2
 if hp_percent > 40 : return 1
 return 0
static func evaluation ( library : LegacyLibrary , record : Dictionary ) -> int :
 if record . get ( "kind" ) == MoneyStageRules . KIND : return 3 - int ( library . row ( 45 , int ( record . stage ) ) . values [ 6 ] )
 return grade ( int ( record . hp_percent ) )
static func begin ( stage : int , scene : int , hp : int , maximum_hp : int , combo : int , hits : int , rng_state : int ,
  kind : String = "" ) -> Dictionary :
 var record = { "stage" : stage , "scene" : scene , "hp_percent" : clampi ( hp * 100 / maxi ( 1 , maximum_hp ) , 0 , 100 ) ,
  "combo" : combo , "hits" : hits , "rng_state" : str ( rng_state ) , "opened" : { } , "paid" : false , "closed" : false }
 if kind in [ MoneyStageRules . KIND , GodFightRules . KIND , BossRushRules . KIND ] : record . kind = kind
 return record
static func blessing_ingots ( stage : Dictionary ) -> int :
 return BLESSING_INGOTS + 2 * clampi ( int ( stage . get ( "difficulty" , 0 ) ) , 0 , StageRules . DIFFICULTY_NAMES . size ( ) - 1 )
static func grant_blessing ( state : Dictionary , completed_stage : Dictionary = { } ) -> void :
 if state . settlement . has ( "blessing" ) : return
 var stage : Dictionary = state . get ( "active_stage" , { } ) if completed_stage . is_empty ( ) else completed_stage
 var difficulty = clampi ( int ( stage . get ( "difficulty" , 0 ) ) , 0 , StageRules . DIFFICULTY_NAMES . size ( ) - 1 )
 var reward = blessing_ingots ( stage )
 state . ingots = int ( state . ingots ) + reward
 state . settlement . blessing = reward
 state . settlement . blessing_difficulty = difficulty
static func price ( library : LegacyLibrary , record : Dictionary ) -> int :
 if record . get ( "kind" ) in [ MoneyStageRules . KIND , GodFightRules . KIND , BossRushRules . KIND ] : return int ( library . row ( 33 , int ( record . stage ) ) . values [ 9 ] )
 return int ( library . row ( 19 , int ( record . stage ) ) . values [ 12 ] )
static func pool ( library : LegacyLibrary , record : Dictionary , slot : int ) -> Dictionary :
 if record . get ( "kind" ) == BossRushRules . KIND :
  ## 结算奖励池：BossRush 的 Boss 等级 = 角色/出战等级 stage.attributes.level，掉落按该等级下一档（L+10探针）。
  return BossRushRules . loot_pool ( library , record . origin_stage , 431 if slot == SPECIAL else -1 , slot )
 if record . get ( "kind" ) == MoneyStageRules . KIND :
  var money_reference : Array = library . row ( 45 , int ( record . stage ) ) . values [ 8 if slot == SPECIAL else 7 ]
  return library . row ( 17 , int ( money_reference [ 1 ] ) )
 var god_fight = record . get ( "kind" ) == GodFightRules . KIND
 var small_column = 7 if god_fight else 5
 var reference : Array = library . row ( 33 if god_fight else 19 , int ( record . stage ) ) . values [ small_column + int ( slot == SPECIAL ) ]
 var pool_row = library . row ( 17 , int ( reference [ 1 ] ) )
 var level = 0
 if god_fight :
  var origin : Dictionary = record . get ( "origin_stage" , { } )
  level = int ( origin . get ( "attributes" , { } ) . get ( "level" , 0 ) )
 elif record . has ( "origin_stage" ) :
  var origin_attrs : Dictionary = record . get ( "origin_stage" , { } ) . get ( "attributes" , { } )
  level = int ( origin_attrs . get ( "level" , 0 ) )
 else :
  level = int ( library . row ( 19 , int ( record . stage ) ) . values [ 1 ] )
 return LootPoolRules . filter_pool_for_level ( library , pool_row , level )
static func free_small_left ( record : Dictionary ) -> int :
 if bool ( record . paid ) : return 0
 var spent = 0
 for slot in SMALL_COUNT :
  if record . opened . has ( str ( slot ) ) : spent += 1
 return maxi ( 0 , mini ( 3 , grade ( int ( record . hp_percent ) ) + 1 ) - spent )
static func can_open_free ( record : Dictionary , slot : int ) -> bool :
 if record . opened . has ( str ( slot ) ) : return false
 return grade ( int ( record . hp_percent ) ) == 3 if slot == SPECIAL else free_small_left ( record ) > 0
static func plan ( library : LegacyLibrary , state : Dictionary , command : String , slot : int = -1 ) -> Dictionary :
 var record : Dictionary = state . get ( "settlement" , { } )
 if record . is_empty ( ) or bool ( record . closed ) :
  return { "ok" : false , "message" : "本次结算已结束。" }
 var chosen : Array [ int ] = [ ]
 var cost = 0
 match command :
  "open" :
   if slot < 0 or slot > SPECIAL or record . opened . has ( str ( slot ) ) :
    return { "ok" : false , "message" : "该宝箱已开启。" }
   if not can_open_free ( record , slot ) :
    return { "ok" : false , "confirm" : true }
   chosen . append ( slot )
  "all" :
   for index in SMALL_COUNT + 1 :
    if not record . opened . has ( str ( index ) ) : chosen . append ( index )
   if chosen . is_empty ( ) : return { "ok" : false , "message" : "宝箱已全部开启。" }
   cost = price ( library , record )
   if int ( state . ingots ) < cost : return { "ok" : false , "insufficient" : true }
  "close" :
   var remaining = free_small_left ( record )
   for index in SMALL_COUNT :
    if remaining > 0 and not record . opened . has ( str ( index ) ) :
     chosen . append ( index )
     remaining -= 1
   if can_open_free ( record , SPECIAL ) : chosen . append ( SPECIAL )
  _ :
   return { "ok" : false , "message" : "结算操作无效。" }
 var next = state . duplicate ( true )
 next . ingots = int ( next . ingots ) - cost
 var updated : Dictionary = next . settlement
 var random = RandomNumberGenerator . new ( )
 random . state = int ( record . rng_state )
 var awarded : Array [ Dictionary ] = [ ]
 var boss_rush = record . get ( "kind" ) == BossRushRules . KIND
 var owned : Dictionary = BossRushRules . owned_item_ids ( state ) if boss_rush else { }
 for index in chosen :
  var good = BossRushRules . select_good ( library , record . origin_stage , pool ( library , record , index ) , int ( state . hero ) , false , random , owned ) if boss_rush else GroundLootRules . select_good ( library , pool ( library , record , index ) , int ( state . hero ) , false , random )
  updated . opened [ str ( index ) ] = good
  if not good . is_empty ( ) :
   if boss_rush and int ( good . table ) == 2 : owned [ int ( good . item ) ] = true
   var reward = QuestRules . reward ( library , int ( good . table ) , int ( good . item ) )
   PurchaseService . grant ( next , [ reward ] , library , int ( good . seed ) )
   awarded . append ( { "slot" : index , "reward" : reward } )
 updated . rng_state = str ( random . state )
 updated . closed = command == "close"
 if command == "all" : updated . paid = true
 return { "ok" : true , "state" : next , "slots" : chosen , "awarded" : awarded , "cost" : cost }
static func valid_record ( library : LegacyLibrary , state : Dictionary ) -> bool :
 var record : Variant = state . get ( "settlement" , { } )
 if not record is Dictionary : return false
 if record . is_empty ( ) : return true
 var departed = record . get ( "departed" , false )
 if not departed is bool : return false
 var stage : Dictionary = state . get ( "active_stage" , { } )
 var scene = int ( state . get ( "scene_id" , 1 ) )
 if departed :
  if not stage . is_empty ( ) or scene not in StageRules . TOWNS + [ 0 , 1 , 2 , 335 , 336 ] : return false
  if not SaveValidator . integer ( record . get ( "stage" ) ) or not SaveValidator . integer ( record . get ( "scene" ) ) : return false
  stage = { "id" : int ( record . stage ) , "kind" : record . get ( "kind" , "" ) }
  scene = int ( record . scene )
  if stage . kind == GodFightRules . KIND :
   var origin : Variant = record . get ( "origin_stage" )
   if not origin is Dictionary or origin . get ( "id" ) != record . stage or origin . get ( "kind" ) != GodFightRules . KIND : return false
   if not SaveValidator . integer ( origin . get ( "return_scene" ) , 0 , library . read_json ( "scenes/config.json" ) . scene_count - 1 ) : return false
   if not origin . get ( "name" ) is String : return false
   if not GodFightRules . valid_stage ( library , { "level" : state . level , "scene_id" : scene } , origin ) : return false
   stage = origin
  elif stage . kind == BossRushRules . KIND :
   var origin : Variant = record . get ( "origin_stage" )
   if not origin is Dictionary or origin . get ( "kind" ) != BossRushRules . KIND or origin . get ( "id" ) != record . stage : return false
   if not BossRushRules . valid_stage ( library , { "scene_id" : scene } , origin ) or not BossRushRules . final_round ( origin ) : return false
   stage = origin
  if not stage_has_room ( library , stage , scene ) : return false
 if not available ( library , stage ) or not SaveValidator . integer ( record . get ( "stage" ) , int ( stage . id ) , int ( stage . id ) ) or not SaveValidator . integer ( record . get ( "scene" ) , scene , scene ) :
  return false
 var kind = stage . get ( "kind" , "" )
 if record . get ( "kind" , "" ) != ( kind if kind in [ MoneyStageRules . KIND , GodFightRules . KIND , BossRushRules . KIND ] else "" ) : return false
 var combat : Dictionary = state . get ( "combat" , { } )
 if not departed and ( not bool ( combat . get ( "cleared" , false ) ) or int ( combat . get ( "victory_ticks" , -1 ) ) != 0 ) :
  return false
 if not SaveValidator . integer ( record . get ( "hp_percent" ) , 0 , 100 ) or not SaveValidator . integer ( record . get ( "combo" ) ) or not SaveValidator . integer ( record . get ( "hits" ) ) :
  return false
 if not record . get ( "rng_state" ) is String or not record . rng_state . is_valid_int ( ) or record . rng_state . length ( ) > 20 :
  return false
 if not record . get ( "opened" ) is Dictionary or not record . get ( "paid" ) is bool or not record . get ( "closed" ) is bool :
  return false
 if record . has ( "blessing_difficulty" ) :
  if not SaveValidator . integer ( record . blessing_difficulty , 0 , StageRules . DIFFICULTY_NAMES . size ( ) - 1 ) : return false
  var expected = blessing_ingots ( { "difficulty" : record . blessing_difficulty } )
  if not SaveValidator . integer ( record . get ( "blessing" ) , expected , expected ) : return false
 elif record . has ( "blessing" ) and not SaveValidator . integer ( record . blessing , BLESSING_INGOTS , BLESSING_INGOTS ) :
  return false
 if record . has ( "coins_earned" ) and not SaveValidator . integer ( record . coins_earned ) : return false
 var rank = grade ( int ( record . hp_percent ) )
 var small_opened = 0
 for key in record . opened :
  if not key is String or key not in [ "0" , "1" , "2" , "3" , "4" ] : return false
  if int ( key ) == SPECIAL :
   if not record . paid and rank != 3 : return false
  else :
   small_opened += 1
  var good : Variant = record . opened [ key ]
  if not good is Dictionary : return false
  if good . is_empty ( ) : continue
  if not GroundLootRules . valid_good ( library , good ) : return false
  var links : Array = pool ( library , record , int ( key ) ) . links
  var item = int ( good . item )
  if not links . any ( func ( link ) : return int ( link [ 0 ] ) == int ( good . table ) and int ( link [ 1 ] ) == item ) :
   return false
 if record . paid and record . opened . size ( ) != SMALL_COUNT + 1 : return false
 if not record . paid and small_opened > mini ( 3 , rank + 1 ) : return false
 if not record . closed and not departed :
  var stats : Array = combat . get ( "level_stats" , [ 0 , 0 , 0 , 0 ] )
  if stats . size ( ) != 4 or int ( stats [ 2 ] ) != int ( record . combo ) or int ( stats [ 3 ] ) != int ( record . hits ) : return false
  if combat . rng_state != record . rng_state : return false
 if record . closed and ( free_small_left ( record ) > 0 or can_open_free ( record , SPECIAL ) ) : return false
 return true
