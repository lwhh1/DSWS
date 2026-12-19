class_name SaveValidator
extends RefCounted
var library : LegacyLibrary
func _init ( content : LegacyLibrary ) -> void :
 library = content
static func number ( value : Variant , low : float = -9007199254740990.0 , high : float = 9007199254740990.0 ) -> bool :
 return ( value is int or value is float ) and is_finite ( float ( value ) ) and value >= low and value <= high
static func integer ( value : Variant , low : float = 0 , high : float = 9007199254740990.0 ) -> bool :
 return number ( value , low , high ) and float ( value ) == floor ( float ( value ) )
static func pair ( value : Variant ) -> bool :
 return value is Array and value . size ( ) == 2 and number ( value [ 0 ] , -10000000 , 10000000 ) and number ( value [ 1 ] , -10000000 , 10000000 )
func row_id ( table : int , value : Variant ) -> bool :
 return table >= 0 and table < library . tables . size ( ) and integer ( value , 0 , library . tables [ table ] . rows . size ( ) - 1 )
func scene_id ( value : Variant ) -> bool :
 return integer ( value , 0 , library . read_json ( "scenes/config.json" ) . scene_count - 1 )
static func numeric_map ( value : Variant , signed : bool = false , whole : bool = true ) -> bool :
 if not value is Dictionary : return false
 for key in value :
  if not ( key is String or key is int ) : return false
  var low = -9007199254740990.0 if signed else 0.0
  if not ( integer ( value [ key ] , low ) if whole else number ( value [ key ] , low ) ) : return false
 return true
func valid_inventory ( value : Variant ) -> bool :
 if not numeric_map ( value ) : return false
 for key in value :
  if not key is String : return false
  var parts = key . split ( ":" )
  if parts . size ( ) != 2 or not parts [ 0 ] . is_valid_int ( ) or not parts [ 1 ] . is_valid_int ( ) : return false
  var table = int ( parts [ 0 ] )
  if table not in [ 1 , 2 , 6 , 14 ] or not row_id ( table , int ( parts [ 1 ] ) ) : return false
 return true
func equipment_error ( item : Variant ) -> String :
 if not item is Dictionary or not item . has_all ( [ "uid" , "id" , "level" ] ) : return "装备数据不完整。"
 if not integer ( item . uid , 1 ) or not row_id ( 2 , item . id ) or not integer ( item . level , 0 , library . row ( 2 , int ( item . id ) ) . values [ 34 ] ) : return "装备编号或强化等级无效。"
 for key in [ "stats" , "base_stats" ] :
  if item . has ( key ) and not numeric_map ( item [ key ] , true ) : return "装备属性无效。"
 for key in [ "refine" , "socket_count" , "generation_version" ] :
  if item . has ( key ) and not integer ( item [ key ] ) : return "装备数值无效。"
 if int ( item . get ( "socket_count" , 0 ) ) > EquipmentRules . MAX_SOCKETS : return "装备孔位无效。"
 for key in [ "gems" , "rare_attributes" , "strengthen_qualities" ] :
  if item . has ( key ) and not item [ key ] is Array : return "装备附加属性无效。"
 if item . get ( "gems" , [ ] ) . size ( ) > EquipmentRules . MAX_SOCKETS : return "宝石孔位数量无效。"
 if item . get ( "rare_attributes" , [ ] ) . size ( ) > EquipmentRules . MAX_AFFIXES : return "装备词条数量无效。"
 if int ( item . get ( "socket_count" , 0 ) ) > 4 and item . get ( "gems" , [ ] ) . size ( ) < int ( item . socket_count ) : return "装备孔位记录不完整。"
 for gem in item . get ( "gems" , [ ] ) :
  if not integer ( gem , -1 ) or ( int ( gem ) != -1 and not row_id ( 1 , gem ) ) : return "宝石编号无效。"
 for rare in item . get ( "rare_attributes" , [ ] ) :
  if not row_id ( 5 , rare ) : return "洗炼词条无效。"
 for quality in item . get ( "strengthen_qualities" , [ ] ) :
  if not integer ( quality , 0 , 3 ) : return "强化品质无效。"
 return ""
func validate ( value : Variant ) -> String :
 if not value is Dictionary : return "存档内容不是有效的角色数据。"
 var state : Dictionary = value
 if not integer ( state . get ( "schema" ) , 1 , 1 ) : return "存档版本不受支持，请使用对应版本的游戏。"
 if not state . has_all ( SaveStore . fresh_state ( ) . keys ( ) ) : return "存档缺少必要数据。"
 if not row_id ( 3 , state . hero ) or not integer ( state . level , 1 , Progression . MAX_LEVEL ) : return "角色或等级无效。"
 if state . has ( "hero_name" ) and ( not state . hero_name is String or state . hero_name . length ( ) > 7 ) : return "角色名字无效。"
 if state . has ( "trial_skill_ids" ) : return "试玩状态不能作为正式存档导入。"
 for key in [ "xp" , "coins" , "ingots" , "skill_points" , "next_item_id" , "pending_xp" ] :
  if not integer ( state . get ( key , 0 ) ) : return "存档数值无效：" + key
 if not pair ( state . position ) or not scene_id ( state . get ( "scene_id" , 1 ) ) or not scene_id ( state . map_id ) : return "存档场景或位置无效。"
 if state . has ( "last_town" ) and not scene_id ( state . last_town ) : return "返回城镇无效。"
 if state . has ( "revive_count" ) and not integer ( state . revive_count , 0 , 900719925474099.0 ) : return "关卡复活次数无效。"
 if state . has ( "intro_received" ) and not state . intro_received is bool : return "初始奖励记录无效。"
 var claimed : Variant = state . get ( "claimed_rewards" , { } )
 if not claimed is Dictionary : return "奖励领取记录无效。"
 for id in claimed :
  if not id is String or not id . is_valid_int ( ) or id != str ( int ( id ) ) or not row_id ( RewardRules . TABLE , int ( id ) ) or not claimed [ id ] is bool or not claimed [ id ] :
   return "奖励领取记录无效。"
 if state . has ( "signin" ) :
  var signin : Variant = state . signin
  if not signin is Dictionary or not integer ( signin . get ( "claimed" ) , 1 , library . tables [ SigninRules . TABLE ] . rows . size ( ) ) or not integer ( signin . get ( "last_day" ) , 19700101 , 99991231 ) :
   return "签到记录无效。"
 if state . has ( "daily_tasks" ) and not DailyQuestRules . valid ( state . daily_tasks ) : return "日常任务记录无效。"
 # 旧版福利元宝领取记录字段 welfare_yuanbao_day / welfare_yuanbao_used 已停用：
 # 旧档里存在时按普通附加字段兼容放行，不参与校验、不限制领取，新档也不再写入。
 if not state . unlocked_heroes is Array or state . unlocked_heroes . is_empty ( ) : return "角色解锁记录无效。"
 for id in state . unlocked_heroes :
  if not row_id ( 3 , id ) : return "角色解锁记录无效。"
 var lesson : Variant = state . get ( "menu_script" , { } )
 var reserve : Variant = lesson . get ( "reserve" , { } ) if lesson is Dictionary else { }
 if not reserve is Dictionary or ( not reserve . is_empty ( ) and not reserve . has_all ( [ "equipment" , "inventory" ] ) ) :
  return "教学暂存记录无效。"
 for items in [ state . inventory , state . get ( "storage_inventory" , { } ) , state . get ( "pouch_inventory" , { } ) , reserve . get ( "inventory" , { } ) ] :
  if not valid_inventory ( items ) : return "物品编号或数量无效。"
 if state . has ( SharedWarehouse . BACKUP_KEY ) and not SharedWarehouse . valid_snapshot ( self , state [ SharedWarehouse . BACKUP_KEY ] ) :
  return "公用仓库备份无效。"
 if state . has ( "inventory_layout_version" ) and not integer ( state . inventory_layout_version , 1 , 1 ) : return "背包版本无效。"
 if not state . equipment is Array or not state . equipped is Dictionary : return "装备记录无效。"
 var all_equipment : Array = state . equipment . duplicate ( )
 for equipment in [ state . get ( "storage_equipment" , [ ] ) , state . get ( "pouch_equipment" , [ ] ) , reserve . get ( "equipment" , [ ] ) ] :
  if not equipment is Array : return "仓库或教学暂存装备记录无效。"
  all_equipment . append_array ( equipment )
 if state . get ( "storage_equipment" , [ ] ) . size ( ) + InventoryService . cell_count ( state . get ( "storage_inventory" , { } ) ) > InventoryService . MAX_CELLS :
  return "仓库内容超过十页容量。"
 var uids : Dictionary = { }
 var largest_uid = 0
 for item in all_equipment :
  var reason = equipment_error ( item )
  if not reason . is_empty ( ) : return reason
  if uids . has ( int ( item . uid ) ) : return "装备实例编号重复。"
  uids [ int ( item . uid ) ] = item
  largest_uid = maxi ( largest_uid , int ( item . uid ) )
 if int ( state . next_item_id ) <= largest_uid : return "装备分配编号与背包冲突。"
 for slot in state . equipped :
  var uid = state . equipped [ slot ]
  if not slot is String or not integer ( uid , 1 ) or not uids . has ( int ( uid ) ) : return "穿戴记录缺少对应装备。"
  if not state . equipment . any ( func ( item ) : return int ( item . uid ) == int ( uid ) ) : return "仓库或暂存装备不能同时穿戴。"
  if str ( int ( library . row ( 2 , int ( uids [ int ( uid ) ] . id ) ) . values [ 11 ] ) ) != slot : return "装备穿戴槽位无效。"
 for key in [ "skills" , "souls" , "quests" , "purchases" , "bag_unlocked" ] :
  if not numeric_map ( state . get ( key , { } ) ) : return "存档记录无效：" + key
 for mapping in [ [ "skills" , 6 ] , [ "souls" , 14 ] , [ "quests" , 20 ] ] :
  for id in state [ mapping [ 0 ] ] :
   if not str ( id ) . is_valid_int ( ) or not row_id ( mapping [ 1 ] , int ( id ) ) : return "存档引用不存在：" + mapping [ 0 ]
 var side_rewards : Variant = state . get ( "pending_side_rewards" , { } )
 if not side_rewards is Dictionary : return "支线领奖记录无效。"
 for id in side_rewards :
  if not id is String or not id . is_valid_int ( ) or id != str ( int ( id ) ) or not row_id ( 20 , int ( id ) ) or not QuestRules . is_side_quest ( library , int ( id ) ) or QuestRules . status ( state , int ( id ) ) != 100 or not integer ( side_rewards [ id ] ) :
   return "支线领奖记录无效。"
 if not _soul_progress ( state ) : return "斗魂培养或出战记录无效。"
 var skill_error = SkillRules . validate_slots ( library , state )
 if not skill_error . is_empty ( ) : return skill_error
 if state . has ( "prologue_loans" ) and not _training_loans ( state ) : return "序章试炼装备或技能记录无效。"
 for key in [ "system_vars" , "hero_info" ] :
  if not numeric_map ( state . get ( key , { } ) , true ) : return "剧情变量无效。"
 if not state . settings is Dictionary : return "设置记录无效。"
 for key in ProfileCatalog . FRONTEND_KEYS :
  if state . settings . has ( key ) and not state . settings [ key ] is bool : return "设置开关无效。"
 if not integer ( state . settings . get ( "frame_limit" , 60 ) , 1 , 240 ) : return "帧率设置无效。"
 if state . settings . has ( "stage_options" ) and not StageRules . valid_shared_options ( state . settings . stage_options ) :
  return "关卡通用设置无效。"
 if state . has ( "money_coins" ) and not integer ( state . money_coins ) : return "招财金币记录无效。"
 if state . settings . has ( "control_layout" ) and not ControlLayoutRules . valid ( state . settings . control_layout ) : return "按键布局无效。"
 if not state . receipts is Dictionary : return "礼包订单记录无效。"
 if state . receipts . has ( HeroUnlockStore . TOWN_RECEIPT ) and not HeroUnlockStore . has_town_purchase ( state ) :
  return "职业礼包订单记录无效。"
 for key in state . receipts :
  var receipt = state . receipts [ key ]
  if not receipt is Dictionary or not receipt . get ( "offer" ) is String or not receipt . get ( "rewards" ) is Array : return "礼包订单内容无效。"
  if not number ( receipt . get ( "timestamp" , 0 ) , 0 ) : return "礼包订单时间无效。"
  if not integer ( receipt . get ( "quantity" , 1 ) , 1 , PurchaseService . MAX_SHOP_QUANTITY ) : return "订单购买数量无效。"
  for reward in receipt . rewards :
   if not reward is Dictionary or not reward . get ( "kind" ) is String or not integer ( reward . get ( "quantity" ) ) : return "礼包奖励记录无效。"
 if not state . completed_stages is Array : return "关卡进度无效。"
 for id in state . completed_stages :
  if not integer ( id ) : return "关卡进度编号无效。"
 var stage = state . get ( "active_stage" , { } )
 if not stage is Dictionary : return "当前关卡记录无效。"
 if not stage . is_empty ( ) :
  if not integer ( stage . get ( "id" ) ) or not stage . get ( "name" ) is String : return "当前关卡记录不完整。"
  for key in [ "return_scene" , "entry_scene" ] :
   if stage . has ( key ) and not scene_id ( stage [ key ] ) : return "关卡场景引用无效。"
  if stage . get ( "kind" ) == MoneyStageRules . KIND :
   if not row_id ( 45 , stage . id ) or not stage . has_all ( [ "entry_scene" , "return_scene" ] ) or stage . name != MoneyStageRules . NAME :
    return "招财关卡记录无效。"
   var values : Array = library . row ( 45 , int ( stage . id ) ) . values
   if int ( stage . entry_scene ) != int ( values [ 5 ] ) or int ( state . get ( "scene_id" , 1 ) ) != int ( stage . entry_scene ) or int ( library . read_json ( "scenes/%d.json" % int ( stage . return_scene ) ) . flags ) != 1 or not MoneyStageRules . is_unlocked ( state ) or int ( state . level ) < int ( values [ 0 ] ) :
    return "招财场景或入场条件无效。"
  if stage . get ( "kind" ) == GodFightRules . KIND and not GodFightRules . valid_stage ( library , state , stage ) :
   return "斗神关卡记录无效。"
  if stage . get ( "kind" ) == BossRushRules . KIND and not BossRushRules . valid_stage ( library , state , stage ) :
   return "连战楼层、首领顺序或入场属性无效。"
  if stage . has ( "entry_tile" ) and not pair ( stage . entry_tile ) : return "关卡入口位置无效。"
  if stage . has ( "quest_id" ) and not row_id ( 20 , stage . quest_id ) : return "关卡任务不存在。"
  if stage . has ( "spawn_options" ) and not StageRules . valid_spawn_options ( library , stage ) : return "关卡出怪倍率无效。"
  if stage . has ( "difficulty" ) and not StageRules . valid_difficulty ( library , stage ) : return "关卡难度无效。"
  if stage . has ( "floors" ) :
   if not stage . floors is Array : return "镇妖塔记录无效。"
   for floor_data in stage . floors :
    if not floor_data is Dictionary or not scene_id ( floor_data . get ( "scene" ) ) or not integer ( floor_data . get ( "floor" ) , 1 ) or not floor_data . get ( "complete_quests" ) is Array : return "镇妖塔楼层无效。"
    for quest in floor_data . complete_quests :
     if not row_id ( 20 , quest ) : return "镇妖塔任务不存在。"
 var runtime = state . get ( "script_runtime" , { } )
 if not runtime is Dictionary or not numeric_map ( runtime . get ( "cursors" , { } ) ) : return "剧情检查点无效。"
 if not runtime . is_empty ( ) and not scene_id ( runtime . get ( "scene" ) ) : return "剧情场景无效。"
 var transition = state . get ( "pending_transition" , { } )
 if not transition is Dictionary : return "转场记录无效。"
 if not transition . is_empty ( ) and ( not scene_id ( transition . get ( "scene" ) ) or not pair ( transition . get ( "tile" ) ) or not integer ( transition . get ( "facing" ) , -1 , 1 ) ) : return "转场目标无效。"
 var story = state . get ( "pending_story" , [ ] )
 if not story is Array : return "对白记录无效。"
 for line in story :
  if not line is Dictionary or not line . get ( "text" ) is String or not line . get ( "name" ) is String or not line . get ( "hero" ) is bool or not integer ( line . get ( "mode" ) , 0 , 2 ) : return "对白内容无效。"
  if not pair ( line . get ( "portrait" ) ) : return "对白头像无效。"
  var portrait = line . portrait
  if not integer ( portrait [ 0 ] , -1 ) or not integer ( portrait [ 1 ] , -1 ) : return "对白头像编号无效。"
  if int ( line . mode ) != 2 and int ( portrait [ 0 ] ) >= 0 and int ( portrait [ 1 ] ) >= 0 :
   if not _animation_exists ( int ( portrait [ 0 ] ) ) : return "对白头像资源不存在。"
   if not integer ( portrait [ 1 ] , 0 , library . animation ( int ( portrait [ 0 ] ) ) . action_lengths . size ( ) - 1 ) : return "对白头像动作不存在。"
 if state . has ( "scene_playback" ) and not _scene_playback ( state . scene_playback , int ( state . get ( "scene_id" , 1 ) ) , story . size ( ) ) :
  return "序章演出检查点无效。"
 if state . has ( "menu_script" ) and not _menu_script ( state ) :
  return "城镇或地图教学检查点无效。"
 if not LotteryRules . valid_result ( library , state ) : return "聚宝结果检查点无效。"
 if state . has ( "training_step" ) :
  var guide = int ( ScriptService . TRAINING_GUIDES . get ( int ( state . get ( "scene_id" , 1 ) ) , -1 ) )
  var lessons : Dictionary = library . read_json ( "teach/steps.json" )
  if not lessons . has ( str ( guide ) ) or not integer ( state . training_step , 0 , lessons [ str ( guide ) ] . size ( ) - 1 ) or int ( state . get ( "system_vars" , { } ) . get ( "97" , 0 ) ) != 0 :
   return "序章教学检查点无效。"
 if state . has ( "soul_guide_step" ) and ( int ( state . get ( "scene_id" , -1 ) ) != ScriptService . SOUL_BATTLE_SCENE or not state . has ( "active_soul" ) or QuestRules . status ( state , 4 ) != 5 or not integer ( state . soul_guide_step , 0 , 1 ) ) :
  return "斗魂战斗教学检查点无效。"
 var combat_error = _combat ( state . get ( "combat" , { } ) , int ( state . get ( "scene_id" , 1 ) ) , state )
 if not combat_error . is_empty ( ) : return combat_error
 if not SettlementRules . valid_record ( library , state ) : return "关卡结算检查点无效。"
 return ""
func _scene_playback ( history : Variant , scene : int , pending_lines : int ) -> bool :
 if not history is Array or history . is_empty ( ) : return false
 var scripts : Array = library . read_json ( "logic/scripts.json" ) [ scene ] . scripts
 var seen : Dictionary = { }
 for index in history . size ( ) :
  var record : Variant = history [ index ]
  if not record is Array or record . size ( ) not in [ 3 , 4 ] or not integer ( record [ 0 ] , 0 , scripts . size ( ) - 1 ) : return false
  var blocks : Array = scripts [ int ( record [ 0 ] ) ]
  if not integer ( record [ 1 ] , 0 , blocks . size ( ) - 1 ) : return false
  var key = Vector2i ( int ( record [ 0 ] ) , int ( record [ 1 ] ) )
  var commands : Array = blocks [ key . y ] . commands
  var guided = ScriptService . has_menu_guide ( scene , commands )
  if seen . has ( key ) or not ScriptService . plays_prologue ( scene , commands ) or ( record . size ( ) == 4 ) != guided : return false
  if guided and ( not integer ( record [ 3 ] , 0 , commands . size ( ) ) or not _menu_boundary ( scene , commands , int ( record [ 3 ] ) ) ) : return false
  var end = int ( record [ 3 ] ) if guided else commands . size ( )
  if not integer ( record [ 2 ] , 0 , end ) : return false
  seen [ key ] = true
  var cursor = int ( record [ 2 ] )
  if cursor == end : continue
  if index != history . size ( ) - 1 : return false
  if cursor > 0 and int ( commands [ cursor - 1 ] . opcode ) != 10 and ( not guided or ScriptService . menu_guide ( scene , commands [ cursor ] ) < 0 ) : return false
  var remaining = commands . slice ( cursor , end ) . filter ( func ( command ) : return int ( command . opcode ) == 10 ) . size ( )
  if remaining != pending_lines : return false
 return true
func _menu_boundary ( scene : int , commands : Array , cursor : int ) -> bool :
 return cursor == commands . size ( ) or ScriptService . menu_guide ( scene , commands [ cursor ] ) >= 0 or ( cursor > 0 and int ( commands [ cursor - 1 ] . opcode ) == 10 and int ( commands [ cursor ] . opcode ) != 10 )
func _soul_progress ( state : Dictionary ) -> bool :
 var ranks : Variant = state . get ( "soul_stars" , { } )
 if not numeric_map ( ranks ) : return false
 for key in state . souls :
  var row = SoulService . linked_row ( library , int ( key ) )
  if not row . is_empty ( ) and int ( state . souls [ key ] ) > SoulService . max_level ( row ) : return false
 for key in ranks :
  if not str ( key ) . is_valid_int ( ) or SoulService . level ( state , int ( key ) ) < 0 : return false
  var row = SoulService . linked_row ( library , int ( key ) )
  if row . is_empty ( ) or int ( ranks [ key ] ) > int ( row [ 55 ] ) : return false
 if not state . has ( "active_soul" ) : return true
 var active = state . active_soul
 return row_id ( 14 , active ) and SoulService . level ( state , int ( active ) ) >= 0 and not SoulService . linked_row ( library , int ( active ) ) . is_empty ( )
func _menu_script ( state : Dictionary ) -> bool :
 var scene = int ( state . get ( "scene_id" , 1 ) )
 var record : Variant = state . menu_script
 if not ScriptService . MENU_GUIDES . has ( scene ) or not record is Dictionary or not record . has_all ( [ "actor" , "script" , "block" , "command" , "step" ] ) or state . has ( "training_step" ) :
  return false
 var scripts : Array = library . read_json ( "logic/scripts.json" ) [ scene ] . scripts
 var actors : Array = library . read_json ( "scenes/%d.json" % scene ) . actors
 if not integer ( record . actor , 0 , actors . size ( ) - 1 ) or not integer ( record . script , 0 , scripts . size ( ) - 1 ) : return false
 var source : Array = actors [ int ( record . actor ) ] . values
 if int ( source [ 5 ] ) != int ( record . script ) or ( int ( source [ 2 ] ) & 32 ) != 0 : return false
 var blocks : Array = scripts [ int ( record . script ) ]
 if not integer ( record . block , 0 , blocks . size ( ) - 1 ) : return false
 var commands : Array = blocks [ int ( record . block ) ] . commands
 if not ScriptService . has_menu_guide ( scene , commands ) or not integer ( record . command , 0 , commands . size ( ) - 1 ) or not _menu_boundary ( scene , commands , int ( record . command ) ) :
  return false
 var expected_item = -1
 var reserved = false
 for command in commands . slice ( 0 , int ( record . command ) ) :
  if int ( command . opcode ) == 16 and int ( command . args [ 0 ] ) == 73 :
   reserved = int ( command . args [ 2 ] ) == 1
   expected_item = -1
  elif reserved and int ( command . opcode ) == 39 and int ( command . args [ 1 ] ) == 2 :
   expected_item = int ( command . args [ 2 ] )
 if reserved != record . has ( "reserve" ) or ( expected_item >= 0 ) != record . has ( "equipment_uid" ) :
  return false
 if reserved and not record . reserve . has_all ( [ "inventory" , "equipment" ] ) : return false
 if expected_item >= 0 and ( not integer ( record . equipment_uid , 1 ) or not state . equipment . any ( func ( item ) : return int ( item . uid ) == int ( record . equipment_uid ) and int ( item . id ) == expected_item ) ) :
  return false
 var guide = ScriptService . menu_guide ( scene , commands [ int ( record . command ) ] )
 if state . has ( "lottery_result" ) and guide != 18 : return false
 if guide >= 0 :
  var lessons : Array = library . read_json ( "teach/steps.json" ) [ str ( guide ) ]
  if not integer ( record . step , 0 , lessons . size ( ) - 1 ) : return false
  if int ( record . step ) > 0 and not state . get ( "pending_story" , [ ] ) . is_empty ( ) : return false
  if guide == 7 and QuestRules . status ( state , 1 if scene == 3 else 64 ) != 1 : return false
  if guide == 9 and ( QuestRules . status ( state , 1 ) != 1 or int ( state . get ( "system_vars" , { } ) . get ( "0" , 0 ) ) != 25 ) : return false
  if guide == 6 :
   if SoulService . level ( state , 0 ) < 0 and ( int ( record . step ) >= 3 or SoulService . fragment_count ( state , 0 ) < 10 ) : return false
   if int ( record . step ) >= 5 and int ( state . get ( "active_soul" , -1 ) ) != 0 : return false
  if guide == 18 :
   if not MoneyStageRules . is_unlocked ( state ) or ( int ( record . step ) == 2 ) != state . has ( "lottery_result" ) : return false
   if int ( record . step ) == 2 :
    var result : Variant = state . lottery_result
    if not result is Dictionary or result . get ( "currency" ) != "coins" or result . get ( "count" ) != 10 : return false
  if guide == 13 and not MoneyStageRules . is_unlocked ( state ) : return false
  if guide == 12 and ( int ( state . get ( "system_vars" , { } ) . get ( "23" , 0 ) ) != 1 or int ( state . level ) < 20 ) : return false
 elif not integer ( record . step , -1 , -1 ) :
  return false
 if ScriptService . plays_prologue ( scene , commands ) :
  var history : Array = state . get ( "scene_playback" , [ ] )
  if history . is_empty ( ) or history [ -1 ] . size ( ) != 4 or int ( history [ -1 ] [ 0 ] ) != int ( record . script ) or int ( history [ -1 ] [ 1 ] ) != int ( record . block ) or int ( history [ -1 ] [ 3 ] ) != int ( record . command ) :
   return false
 var runtime : Dictionary = state . get ( "script_runtime" , { } )
 return int ( runtime . get ( "scene" , -1 ) ) == scene and int ( runtime . get ( "cursors" , { } ) . get ( str ( int ( record . actor ) ) , -1 ) ) == ( int ( record . block ) + 1 ) % blocks . size ( )
func _training_loans ( state : Dictionary ) -> bool :
 var loans : Variant = state . prologue_loans
 if not loans is Dictionary or not loans . get ( "equipment" ) is Array or not loans . get ( "skill_indices" ) is Array :
  return false
 if not numeric_map ( loans . get ( "equipped" ) ) or not numeric_map ( loans . get ( "skills" ) ) or not numeric_map ( loans . get ( "slots" ) ) :
  return false
 for uid in loans . equipment :
  if not integer ( uid , 1 , int ( state . next_item_id ) - 1 ) : return false
 for slot in loans . equipped :
  if not slot is String or not slot . is_valid_int ( ) or not integer ( loans . equipped [ slot ] , 1 , int ( state . next_item_id ) - 1 ) : return false
  if CombatRules . has_id ( loans . equipment , int ( loans . equipped [ slot ] ) ) : return false
 for index in loans . skill_indices :
  if not integer ( index ) or SkillRules . base_id ( library , int ( state . hero ) , int ( index ) ) < 0 : return false
 for row in loans . skills :
  if not str ( row ) . is_valid_int ( ) or not row_id ( 6 , int ( row ) ) : return false
 return SkillRules . validate_slots ( library , { "hero" : state . hero , "skills" : loans . skills , "skill_slots" : loans . slots } ) . is_empty ( )
func _animation_exists ( id : int , ui : bool = false ) -> bool :
 var relative = ( "ui/" if ui else "" ) + "animations/%d" % id
 return FileAccess . file_exists ( LegacyLibrary . COMPILED_ROOT + relative + ".bin" if library . use_compiled else LegacyLibrary . ROOT + relative + ".json" )
func _combat ( value : Variant , scene : int , state : Dictionary ) -> String :
 if not value is Dictionary : return "战斗检查点无效。"
 var stage : Dictionary = state . get ( "active_stage" , { } )
 var money = stage . get ( "kind" ) == MoneyStageRules . KIND
 var god_fight = stage . get ( "kind" ) == GodFightRules . KIND
 if value . is_empty ( ) :
  if money or god_fight or BossRushRules . active ( state ) : return "活动缺少战斗检查点。"
  if stage . has ( "spawn_options" ) : return "关卡缺少出怪检查点。"
  return ""
 if not integer ( value . get ( "scene" ) , scene , scene ) or not value . get ( "cleared" ) is bool or not value . get ( "fighters" ) is Array : return "战斗场景不匹配。"
 if not value . get ( "rng_state" ) is String or not value . rng_state . is_valid_int ( ) or value . rng_state . length ( ) > 20 : return "战斗随机状态无效。"
 if value . has ( "daily_kills" ) :
  var kills : Variant = value . daily_kills
  if not kills is Dictionary or not integer ( kills . get ( "day" ) , 19700101 , 99991231 ) or not integer ( kills . get ( "bosses" ) , 0 , 20 ) or not integer ( kills . get ( "enemies" ) , 0 , 500 ) : return "日常击杀检查点无效。"
 if money :
  if not integer ( value . get ( "money_ticks" ) , 0 , MoneyStageRules . duration ( library , stage ) ) or value . cleared != ( int ( value . money_ticks ) == 0 ) or value . cleared != value . has ( "victory_ticks" ) :
   return "招财计时检查点无效。"
 elif value . has ( "money_ticks" ) : return "招财计时场景无效。"
 var limit = GodFightRules . duration ( library , stage ) if god_fight else -1
 if limit > 0 :
  if not integer ( value . get ( "god_fight_ticks" ) , 0 , limit ) or ( value . has ( "victory_ticks" ) and int ( value . god_fight_ticks ) != 0 ) :
   return "斗神计时检查点无效。"
 elif value . has ( "god_fight_ticks" ) : return "斗神计时场景无效。"
 if value . has ( "victory_ticks" ) and ( not value . cleared or not integer ( value . victory_ticks , 0 , SettlementRules . VICTORY_TICKS ) ) :
  return "战斗结算计时无效。"
 if value . has ( "level_stats" ) :
  var stats : Variant = value . level_stats
  if not stats is Array or stats . size ( ) != 4 or not integer ( stats [ 2 ] ) or not integer ( stats [ 0 ] , 0 , int ( stats [ 2 ] ) ) or not integer ( stats [ 1 ] , 0 , SettlementRules . COMBO_WINDOW ) or not integer ( stats [ 3 ] ) :
   return "战斗连击或被击统计无效。"
 if value . has ( "camera_shake" ) and not BattleVisualRules . valid_camera_shake ( value . camera_shake ) : return "震屏检查点无效。"
 var links : Variant = value . get ( "skill_links" , [ ] )
 if not links is Array or links . size ( ) > 8 : return "战斗精修衔接记录无效。"
 var linked_keys : Dictionary = { }
 for link in links :
  if SkillRules . saved_link ( library , state , link ) . is_empty ( ) or linked_keys . has ( int ( link . key ) ) :
   return "战斗精修衔接技能、键位或计时无效。"
  linked_keys [ int ( link . key ) ] = true
 var animations = { -1 : int ( library . row ( 3 , int ( state . hero ) ) . values [ 19 ] [ 0 ] ) }
 var definitions : Array = library . read_json ( "scenes/config.json" ) . object_types
 var boss_ids : Dictionary = { }
 var protection_boss_ids : Dictionary = { }
 var room : Dictionary = BossRushRules . room ( library , scene , state )
 var slots = StageRules . spawn_slots ( library , stage , room , scene )
 var scheduled_ids : Dictionary = { }
 var spawn_index = 0
 var options : Array = stage . get ( "spawn_options" , [ 1 , 1 ] )
 var amount = int ( options [ 0 ] )
 var speed = int ( options [ 1 ] )
 var elapsed = 0
 if not slots . is_empty ( ) :
  var last_spawn = StageRules . spawn_due ( slots . size ( ) * amount - 1 , amount , speed )
  if not integer ( value . get ( "spawn_elapsed" ) , 0 , last_spawn ) or ( value . cleared and int ( value . spawn_elapsed ) != last_spawn ) :
   return "出怪进度无效。"
  elapsed = int ( value . spawn_elapsed )
 elif value . has ( "spawn_elapsed" ) :
  return "出怪场景无效。"
 var gate_expected = SpawnGate . applies ( library , scene , room , state , stage )
 var gate : SpawnGate = null
 if gate_expected :
  var gate_saved : Variant = value . get ( "spawn_gate" , SpawnGate . default_snapshot ( ) )
  var gate_error = SpawnGate . validate_snapshot ( library , scene , gate_saved )
  if not gate_error . is_empty ( ) : return gate_error
  gate = SpawnGate . create ( library , scene , room , state , stage )
 elif value . has ( "spawn_gate" ) :
  return "出怪门控场景无效。"
 var soul_animation = -1
 var soul_enemies : Dictionary = { }
 var spent_souls : Dictionary = { }
 var role_animation = int ( animations [ -1 ] )
 if value . has ( "soul" ) :
  if int ( room . flags ) != 4 or not _combat_soul ( value . soul , state ) : return "斗魂战斗检查点无效。"
  soul_animation = int ( SoulService . linked_row ( library , int ( state . active_soul ) ) [ 30 ] [ 0 ] )
  if int ( value . soul . phase ) == CombatSoul . Phase . ACTIVE : animations [ -1 ] = soul_animation
 for actor in room . actors :
  if int ( definitions [ int ( actor . values [ 0 ] ) ] [ 4 ] ) == 4 and int ( actor . values [ 14 ] ) >= 0 :
   var clear_excluded : bool = gate != null and gate . is_clear_excluded ( int ( actor . id ) )
   var scheduled = slots . has ( int ( actor . id ) )
   for copy in amount if scheduled else 1 :
    if scheduled :
     spawn_index += 1
     if StageRules . spawn_due ( spawn_index - 1 , amount , speed ) > elapsed : continue
    var id = StageRules . spawn_id ( int ( actor . id ) , copy )
    if scheduled : scheduled_ids [ id ] = true
    animations [ id ] = int ( actor . values [ 6 ] )
    if soul_animation >= 0 : soul_enemies [ id ] = int ( actor . values [ 14 ] )
    if not clear_excluded and int ( actor . values [ 22 ] ) == 2 : boss_ids [ id ] = true
    if not clear_excluded and StageRules . boss_actor ( actor . values , library . row ( 4 , int ( actor . values [ 14 ] ) ) . values ) : protection_boss_ids [ id ] = true
 var check_victory : bool = value . has ( "victory_ticks" ) and not money
 if check_victory and ( boss_ids . is_empty ( ) or not SettlementRules . stage_has_room ( library , state . get ( "active_stage" , { } ) , scene ) ) :
  return "战斗结算场景无效。"
 var seen : Dictionary = { }
 for fighter in value . fighters :
  if not fighter is Dictionary or not integer ( fighter . get ( "id" ) , -1 ) or not animations . has ( int ( fighter . id ) ) or seen . has ( int ( fighter . id ) ) : return "战斗对象无效或重复。"
  seen [ int ( fighter . id ) ] = animations [ int ( fighter . id ) ]
  scheduled_ids . erase ( int ( fighter . id ) )
  if not pair ( fighter . get ( "position" ) ) or not number ( fighter . get ( "facing" ) , -1 , 1 ) : return "战斗对象位置无效。"
  if fighter . has ( "group" ) and not integer ( fighter . group , -1 , 4 ) : return "战斗对象阵营无效。"
  for key in [ "hp" , "resource" , "age" , "elapsed" , "cursor" ] :
   if not integer ( fighter . get ( key ) ) : return "战斗对象数值无效：" + key
  for key in [ "death_time" , "ticks_left" ] :
   if not number ( fighter . get ( key ) ) : return "战斗计时无效。"
  for key in [ "dead" , "entered" , "playing" , "looped" , "finished" ] :
   if not fighter . get ( key ) is bool : return "战斗状态无效。"
  if fighter . has ( "basic_energy_awarded" ) and ( int ( fighter . id ) != -1 or int ( state . hero ) != 2 or not fighter . basic_energy_awarded is bool ) :
   return "普攻回能检查点无效。"
  if check_victory and boss_ids . has ( int ( fighter . id ) ) :
   if not fighter . dead or int ( fighter . hp ) != 0 : return "尚未击败关卡首领。"
   boss_ids . erase ( int ( fighter . id ) )
  if check_victory and protection_boss_ids . has ( int ( fighter . id ) ) and not fighter . dead : return "尚未击败关卡首领。"
  if fighter . has ( "air" ) and ( fighter . dead or not ProjectileRules . valid_air ( fighter . air ) ) : return "受击浮空检查点无效。"
  if fighter . has ( "impact" ) and ( fighter . dead or not pair ( fighter . impact ) ) : return "受击位移检查点无效。"
  if fighter . has ( "protection" ) :
   var protection : Variant = fighter . protection
   var protection_limit = 25 if int ( fighter . id ) == -1 else 50
   if fighter . dead or ( int ( fighter . id ) != -1 and not protection_boss_ids . has ( int ( fighter . id ) ) ) or not protection is Array or protection . size ( ) != 3 : return "连击保护记录无效。"
   if not integer ( protection [ 0 ] , 0 , protection_limit - 1 ) or not integer ( protection [ 1 ] , 0 , CombatFighter . PROTECTION_TICKS ) or not integer ( protection [ 2 ] , 0 , CombatFighter . PROTECTION_TICKS ) : return "连击保护计数无效。"
   if ( int ( protection [ 2 ] ) > 0 and ( int ( protection [ 0 ] ) != 0 or int ( protection [ 1 ] ) != 0 ) ) or ( int ( protection [ 0 ] ) > 0 and int ( protection [ 1 ] ) == 0 ) : return "连击保护状态无效。"
  if fighter . has ( "controls" ) and ( fighter . dead or not CombatControlRules . valid_checkpoint ( fighter . controls , animations , int ( state . hero ) if int ( fighter . id ) == -1 else -1 ) ) :
   return "装备控制状态检查点无效。"
  if not integer ( fighter . get ( "frame_extension" , 0 ) , 0 , LegacyActor . MAX_FRAME_EXTENSION ) : return "命中帧时长无效。"
  if fighter . has ( "loot_pickup_wait" ) and not integer ( fighter . loot_pickup_wait , 0 , 100 ) :
   return "拾取计时检查点无效。"
  if fighter . has ( "carried_loot" ) :
   var carried : Variant = fighter . carried_loot
   if fighter . dead or int ( fighter . id ) == -1 or not carried is Array or carried . size ( ) > GroundLootRules . MAX_CHECKPOINT_DROPS :
    return "敌人携带的物品记录无效。"
   for good in carried :
    if not GroundLootRules . valid_good ( library , good ) : return "敌人携带的物品记录无效。"
  if fighter . has ( "blood_drop" ) :
   var blood : Variant = fighter . blood_drop
   if int ( fighter . id ) == -1 or not blood is Array or blood . size ( ) != 2 or not integer ( blood [ 0 ] , 0 , 100 ) or not integer ( blood [ 1 ] , 0 , 100 ) :
    return "血球掉落检查点无效。"
  if fighter . has ( "soul_drop" ) :
   var id = int ( fighter . id )
   if not soul_enemies . has ( id ) : return "掉魂来源无效。"
   var enemy : Array = library . row ( 4 , int ( soul_enemies [ id ] ) ) . values
   var drops = _spent_soul_drops ( fighter . soul_drop , int ( enemy [ 33 ] ) , int ( enemy [ 34 ] ) )
   if drops <= 0 : return "掉魂阈值或剩余数量无效。"
   spent_souls [ id ] = drops
  if not fighter . get ( "state" ) is String or not fighter . get ( "previous" ) is String or not numeric_map ( fighter . get ( "context" ) , true , false ) : return "战斗逻辑状态无效。"
  if not numeric_map ( fighter . get ( "cooldowns" ) , false , false ) or not fighter . get ( "attack_groups" ) is Array : return "战斗技能状态无效。"
  for group in fighter . attack_groups :
   if not integer ( group , -1 ) : return "战斗分组无效。"
  if not integer ( fighter . get ( "active_skill" ) , -1 ) or ( int ( fighter . active_skill ) >= 0 and not row_id ( 6 , fighter . active_skill ) ) : return "战斗技能不存在。"
  for key in fighter . cooldowns :
   if not str ( key ) . is_valid_int ( ) or not row_id ( 6 , int ( key ) ) : return "冷却技能不存在。"
  var at_zero : Variant = fighter . get ( "cooldowns_at_zero" , [ ] )
  if not at_zero is Array : return "冷却就绪状态无效。"
  var zero_rows : Dictionary = { }
  for row in at_zero :
   if not row_id ( 6 , row ) : return "冷却就绪技能不存在。"
   var id = int ( row )
   if zero_rows . has ( id ) or fighter . cooldowns . get ( str ( id ) , fighter . cooldowns . get ( id , -1 ) ) != 0 :
    return "冷却就绪状态无效。"
   zero_rows [ id ] = true
  var record : Dictionary = library . animation ( animations [ int ( fighter . id ) ] )
  if not integer ( fighter . get ( "action" ) , 0 , record . action_lengths . size ( ) - 1 ) : return "战斗动作不存在。"
  if LegacyLibrary . action_frame_count ( record , int ( fighter . action ) , true ) <= 0 : return "战斗动作没有可恢复的帧。"
 if check_victory and not boss_ids . is_empty ( ) : return "战斗结算缺少首领记录。"
 if not scheduled_ids . is_empty ( ) : return "出怪检查点缺少已出现的怪物。"
 if value . has ( "soul" ) and not _soul_motes ( value . soul . get ( "motes" , [ ] ) , state , spent_souls ) :
  return "飞行灵球检查点无效。"
 var bullets : Variant = value . get ( "projectiles" , [ ] )
 if seen . has ( -1 ) : seen [ -1 ] = role_animation
 if not ProjectileRules . valid_collection ( library , bullets , seen , soul_animation ) : return "弹体施法者、状态或动画计时无效。"
 var shadows : Variant = value . get ( "shadows" , [ ] )
 if not CombatShadow . valid_collection ( library , shadows , role_animation ) : return "残影姿态或计时无效。"
 var drop_limit = MoneyStageRules . drop_checkpoint_limit ( library , stage ) if money else GroundLootRules . MAX_CHECKPOINT_DROPS
 if not GroundLootRules . valid_checkpoint ( library , value . get ( "ground_drops" , [ ] ) , drop_limit ) : return "地面掉落检查点无效。"
 return ""
func _spent_soul_drops ( saved : Variant , interval : int , total : int ) -> int :
 if interval <= 0 or total <= 0 or not saved is Array or saved . size ( ) != 2 :
  return -1
 if not integer ( saved [ 0 ] , 0 , 100 - interval ) or not integer ( saved [ 1 ] , 0 , total - 1 ) : return -1
 var passed = 100 - int ( saved [ 0 ] )
 var spent = total - int ( saved [ 1 ] )
 return spent if passed % interval == 0 and spent == mini ( passed / interval , total ) else -1
func _soul_motes ( saved : Variant , state : Dictionary , spent : Dictionary ) -> bool :
 if not saved is Array : return false
 if saved . is_empty ( ) : return true
 var row = SoulService . linked_row ( library , int ( state . active_soul ) )
 var flight : Array = library . row ( 7 , int ( row [ 32 ] [ 1 ] ) ) . values [ 2 ]
 var record = library . animation ( int ( flight [ 0 ] ) )
 var last_frame = LegacyLibrary . action_frame_count ( record , int ( flight [ 1 ] ) , false ) - 1
 for mote in saved :
  if not mote is Dictionary or not integer ( mote . get ( "source" ) ) : return false
  var id = int ( mote . source )
  if int ( spent . get ( id , 0 ) ) <= 0 or not pair ( mote . get ( "position" ) ) : return false
  if not number ( mote . get ( "height" ) , -10000000 , 10000000 ) or not number ( mote . get ( "depth" ) , 1 , 10000000 ) : return false
  if not number ( mote . get ( "facing" ) , -1 , 1 ) or not integer ( mote . get ( "heading" ) , -90 , 359 ) : return false
  if not integer ( mote . get ( "cursor" ) , 0 , last_frame ) or not number ( mote . get ( "ticks_left" ) , 0 , 64 ) : return false
  spent [ id ] = int ( spent [ id ] ) - 1
 return true
func _combat_soul ( saved : Variant , state : Dictionary ) -> bool :
 if not saved is Dictionary or not state . has ( "active_soul" ) or not integer ( saved . get ( "fragment" ) , int ( state . active_soul ) , int ( state . active_soul ) ) :
  return false
 if not integer ( saved . get ( "phase" ) , CombatSoul . Phase . CHARGING , CombatSoul . Phase . RETURNING ) : return false
 var phase = int ( saved . phase )
 var row = SoulService . linked_row ( library , int ( state . active_soul ) )
 var effects = SoulService . evolution_effects ( row , SoulService . stars ( state , int ( state . active_soul ) ) )
 var base_duration = int ( row [ 5 ] ) + int ( effects . duration )
 if saved . has ( "duration_multiplier" ) and not number ( saved . duration_multiplier , 0.001 , 1000.0 ) : return false
 var saved_multiplier = float ( saved . get ( "duration_multiplier" , 1.0 ) ) if saved . has ( "duration_multiplier" ) else 1.0
 var current_multiplier = RewardBoostRules . DOUHUN_DURATION_MULTIPLIER
 var duration_limit = RewardBoostRules . scale_soul_duration ( base_duration , maxf ( saved_multiplier , current_multiplier ) )
 if not integer ( saved . get ( "charge" ) , 0 , int ( row [ 4 ] ) ) or not integer ( saved . get ( "remaining" ) , 0 , duration_limit ) :
  return false
 if not integer ( saved . get ( "max_health" ) , 1 ) or not integer ( saved . get ( "health" ) , 0 , int ( saved . max_health ) ) : return false
 if phase != CombatSoul . Phase . ACTIVE and int ( saved . remaining ) != 0 : return false
 if phase in [ CombatSoul . Phase . IGNITING , CombatSoul . Phase . READY ] and int ( saved . charge ) != int ( row [ 4 ] ) : return false
 if phase not in [ CombatSoul . Phase . ENTERING , CombatSoul . Phase . ACTIVE ] and int ( saved . health ) != 0 : return false
 if phase == CombatSoul . Phase . ENTERING and int ( saved . health ) != int ( saved . max_health ) : return false
 if phase == CombatSoul . Phase . ACTIVE and int ( saved . health ) == 0 and int ( saved . remaining ) != 0 : return false
 if saved . has ( "recovery" ) and not _soul_recovery ( saved . recovery , row , SoulService . level ( state , int ( saved . fragment ) ) ) :
  return false
 var skill : Variant = saved . get ( "skill" , -1 )
 var cooldowns : Variant = saved . get ( "cooldowns" , { } )
 if not integer ( skill , -1 ) or not numeric_map ( cooldowns ) or cooldowns . size ( ) > 4 : return false
 if phase != CombatSoul . Phase . ACTIVE and ( int ( skill ) != -1 or not cooldowns . is_empty ( ) ) : return false
 if int ( skill ) >= 0 or not cooldowns . is_empty ( ) :
  var available : Dictionary = { }
  for index in 4 :
   var link : Array = row [ 14 + index * 2 ]
   if int ( link [ 0 ] ) != 12 or int ( link [ 1 ] ) < 0 : continue
   var values : Array = library . row ( 12 , int ( link [ 1 ] ) ) . values
   if SoulService . level ( state , int ( saved . fragment ) ) >= int ( values [ 3 ] ) : available [ int ( link [ 1 ] ) ] = int ( values [ 5 ] ) + 1
  if int ( skill ) >= 0 and not available . has ( int ( skill ) ) : return false
  for key in cooldowns :
   if not str ( key ) . is_valid_int ( ) or not available . has ( int ( key ) ) or not integer ( cooldowns [ key ] , 1 , int ( available [ int ( key ) ] ) ) :
    return false
 var spirit : Variant = saved . get ( "spirit" )
 if not spirit is Array or spirit . size ( ) != 8 or not pair ( spirit . slice ( 0 , 2 ) ) or not number ( spirit [ 2 ] , -1 , 1 ) or not integer ( spirit [ 3 ] , 0 , 3 ) or not number ( spirit [ 5 ] , -1 , 64 ) or not spirit [ 6 ] is bool or not spirit [ 7 ] is bool :
  return false
 var record = library . animation ( int ( row [ 2 ] [ 0 ] ) )
 if not integer ( spirit [ 4 ] , 0 , LegacyLibrary . action_frame_count ( record , int ( spirit [ 3 ] ) , false ) - 1 ) : return false
 var follow : Variant = saved . get ( "follow" )
 return follow is Array and follow . size ( ) == 2 and follow [ 0 ] is bool and integer ( follow [ 1 ] , 0 , 15 )
func _soul_recovery ( saved : Variant , row : Array , level : int ) -> bool :
 var link : Array = row [ 18 ]
 if int ( link [ 0 ] ) != 12 or not row_id ( 12 , link [ 1 ] ) : return false
 var skill : Array = library . row ( 12 , int ( link [ 1 ] ) ) . values
 if level < int ( skill [ 3 ] ) or int ( skill [ 2 ] [ 0 ] ) != 93 or int ( skill [ 2 ] [ 1 ] ) != 57 : return false
 var effect : Array = library . row ( 5 , CombatSoul . RECOVERY_ROW ) . values
 if not saved is Dictionary or not integer ( saved . get ( "remaining" ) , 1 , int ( effect [ 6 ] ) ) : return false
 if not saved . has ( "frame" ) : return true
 var frame : Variant = saved . frame
 var reference : Array = effect [ 10 ]
 var record = library . animation ( int ( reference [ 0 ] ) )
 return frame is Array and frame . size ( ) == 2 and integer ( frame [ 0 ] , 0 , LegacyLibrary . action_frame_count ( record , int ( reference [ 1 ] ) , false ) - 1 ) and number ( frame [ 1 ] , 0 , 64 )
