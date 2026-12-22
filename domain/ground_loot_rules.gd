class_name GroundLootRules
extends RefCounted
const GOOD = "good"
const COINS = "coins"
const HEAL = "heal"
const MAX_CHECKPOINT_DROPS = 1024
const SOUL_FRAGMENT_TABLE = 14
## 斗魂碎片掉落物数量倍率：仅作用于斗魂碎片（表 14），不改掉率、不改其它道具。
## 正常分支 = 2；改 1 恢复原版。
const SOUL_FRAGMENT_DROP_MULTIPLIER = 5
const SOUL_FRAGMENT_SAFE_CAP = 9007199254740990
static func is_soul_fragment_table ( table : int ) -> bool :
 return table == SOUL_FRAGMENT_TABLE
static func scale_soul_fragment_quantity ( base_quantity : int , multiplier : int = SOUL_FRAGMENT_DROP_MULTIPLIER ) -> int :
 if base_quantity <= 0 : return 0
 var safe_base = mini ( base_quantity , SOUL_FRAGMENT_SAFE_CAP )
 var safe_multiplier = maxi ( 1 , multiplier )
 if safe_base > SOUL_FRAGMENT_SAFE_CAP / safe_multiplier : return SOUL_FRAGMENT_SAFE_CAP
 return safe_base * safe_multiplier
## 仅对斗魂碎片（表 14）放大量；其它表/道具原样返回。
static func scale_soul_fragment_drop ( table : int , base_quantity : int , multiplier : int = SOUL_FRAGMENT_DROP_MULTIPLIER ) -> int :
 if not is_soul_fragment_table ( table ) : return base_quantity
 return scale_soul_fragment_quantity ( base_quantity , multiplier )
static func roll ( random : RandomNumberGenerator , width : int , lower : int = 0 ) -> int :
 return EquipmentRules . scaled_roll ( lower , lower + width - 1 , int ( random . randi ( ) >> 1 ) )
static func experience ( enemy : Array , hero_level : int , bonus : int = 0 ) -> int :
 ## 经验只由怪物等级决定：基础值 20 × 怪物等级（1级=20，20级=400，100级=2000，0级=0），不再按英雄等级差折减；低难度击杀外层倍率由 kill_experience 单独保留。
 return maxi ( 0 , EnemyDropRules . experience_base ( int ( enemy [ 2 ] ) ) + bonus )
static func kill_experience ( enemy : Array , hero_level : int , bonus : int = 0 ) -> int :
 return RewardBoostRules . scale_kill_experience ( experience ( enemy , hero_level , bonus ) )
static func coin_drop ( enemy : Array , boss : bool , random : RandomNumberGenerator , chance_bonus : int = 0 ) -> Vector2i :
 if roll ( random , 101 ) >= int ( enemy [ 20 ] ) + chance_bonus :
  return Vector2i . ZERO
 var total = _coin_total ( int ( enemy [ 21 ] ) , random )
 random . randi ( )
 var count = roll ( random , 6 , 10 ) if boss else roll ( random , 5 , 1 )
 return Vector2i ( count , total / count )
static func hit_coin_drop ( base : int , random : RandomNumberGenerator ) -> Vector2i :
 var total = _coin_total ( base , random )
 var count = roll ( random , 3 , 1 )
 return Vector2i ( count , total / count )
static func _coin_total ( base : int , random : RandomNumberGenerator ) -> int :
 var spread = base / 20
 return base + roll ( random , spread * 2 + 1 ) - spread
static func draw_count ( row : Dictionary , random : RandomNumberGenerator ) -> int :
 var minimum = maxi ( 1 , int ( row . values [ 1 ] ) )
 var width = maxi ( 1 , int ( row . values [ 0 ] ) ) - minimum + 1
 return maxi ( 0 , roll ( random , width , minimum ) ) if width != 0 else 0
## level：被击杀怪物自身等级（0=不过滤）；装备按“下一 10 级阶段”过滤（L+10 探针），不看玩家等级。
static func select_good ( library : LegacyLibrary , row : Dictionary , role : int , later : bool ,
  random : RandomNumberGenerator , forced : bool = false , level : int = 0 ) -> Dictionary :
 var source = row
 if level > 0 :
  source = LootPoolRules . filter_pool_for_monster_drop ( library , row , level )
 var non_equip : Array = [ ]
 var non_equip_total = 0
 var equip_by_role : Dictionary = { }
 var equip_own_total = 0
 var equip_others_total = 0
 for link in source . links :
  var table = int ( link [ 0 ] )
  if not table in [ 1 , 2 , 14 ] :
   continue
  var item = int ( link [ 1 ] )
  var values : Array = library . row ( table , item ) . values
  if table == 2 :
   if later and int ( values [ 2 ] ) >= 3 :
    continue
   var w = int ( values [ 3 ] )
   if w <= 0 :
    continue
   var link_role = int ( values [ 8 ] )
   if not equip_by_role . has ( link_role ) : equip_by_role [ link_role ] = [ ]
   equip_by_role [ link_role ] . append ( [ item , w ] )
   if link_role == role : equip_own_total += w
   else : equip_others_total += w
  else :
   var weight = int ( values [ 8 if table == 14 else 3 ] )
   if weight <= 0 :
    continue
   non_equip . append ( [ table , item , weight ] )
   non_equip_total += weight
 ## 原装备总权口径：非forced = 3*本职业权 + 跨职业权；forced = 本职业权。保持装备 vs 非装备总概率不变。
 var equip_total = equip_own_total if forced else ( 3 * equip_own_total + equip_others_total )
 if equip_total <= 0 and not equip_by_role . is_empty ( ) :
  var all_equip = 0
  for entry_list in equip_by_role . values ( ) :
   for entry in entry_list : all_equip += int ( entry [ 1 ] )
  equip_total = all_equip
 var grand_total = non_equip_total + equip_total
 if grand_total == 0 :
  return { }
 var ticket = roll ( random , grand_total )
 if ticket < non_equip_total :
  for entry in non_equip :
   if ticket < int ( entry [ 2 ] ) :
    return { "kind" : GOOD , "table" : int ( entry [ 0 ] ) , "item" : int ( entry [ 1 ] ) , "seed" : 0 }
   ticket -= int ( entry [ 2 ] )
  return { }
 # 装备：两阶段职业抽选 3:1:1:1（缺候选职业跳过，在在场职业间归一化），职业内按原权重选件。
 var role_keys : Array = equip_by_role . keys ( )
 var weights : Array = [ ]
 var role_total = 0
 for link_role in role_keys :
  var w = 3 if int ( link_role ) == role else 1
  weights . append ( w )
  role_total += w
 var ticket2 = roll ( random , role_total )
 var picked_role = int ( role_keys [ 0 ] )
 for i in role_keys . size ( ) :
  if ticket2 < int ( weights [ i ] ) : picked_role = int ( role_keys [ i ] ) ; break
  ticket2 -= int ( weights [ i ] )
 var role_entries : Array = equip_by_role [ picked_role ]
 var role_base = 0
 for entry in role_entries : role_base += int ( entry [ 1 ] )
 var ticket3 = roll ( random , role_base )
 for entry in role_entries :
  if ticket3 < int ( entry [ 1 ] ) :
   return { "kind" : GOOD , "table" : 2 , "item" : int ( entry [ 0 ] ) , "seed" : random . randi ( ) }
  ticket3 -= int ( entry [ 1 ] )
 return { }
static func icon ( library : LegacyLibrary , item : Dictionary ) -> Array :
 match str ( item . kind ) :
  COINS :
   var amount = int ( item . amount )
   var column = 4 if amount < 100 else ( 5 if amount < 500 else ( 6 if amount < 1000 else 7 ) )
   return library . row ( 0 , 0 ) . values [ column ]
  HEAL :
   return library . row ( 1 , int ( item . item ) ) . values [ 4 ]
 var table = int ( item . table )
 return library . row ( table , int ( item . item ) ) . values [ { 1 : 4 , 2 : 7 , 14 : 2 } [ table ] ]
static func valid_good ( library : LegacyLibrary , item : Variant ) -> bool :
 if not item is Dictionary or item . get ( "kind" ) != GOOD :
  return false
 if not SaveValidator . integer ( item . get ( "table" ) ) or not int ( item . table ) in [ 1 , 2 , 14 ] :
  return false
 var table = int ( item . table )
 if not SaveValidator . integer ( item . get ( "item" ) , 0 , library . tables [ table ] . rows . size ( ) - 1 ) or not SaveValidator . integer ( item . get ( "seed" ) , 0 , 4294967295 if table == 2 else 0 ) :
  return false
 return _valid_icon ( library , item )
static func _valid_icon ( library : LegacyLibrary , item : Dictionary ) -> bool :
 var reference = icon ( library , item )
 var animation = int ( reference [ 0 ] )
 var action = int ( reference [ 1 ] )
 return animation >= 0 and action >= 0 and LegacyLibrary . action_frame_count ( library . animation ( animation ) , action , true ) > 0
static func valid_checkpoint ( library : LegacyLibrary , items : Variant , max_drops : int = MAX_CHECKPOINT_DROPS ) -> bool :
 if not items is Array or items . size ( ) > max_drops :
  return false
 for saved in items :
  if not saved is Dictionary or not saved . get ( "item" ) is Dictionary or not saved . get ( "floating" ) is bool :
   return false
  var item : Dictionary = saved . item
  match item . get ( "kind" ) :
   GOOD :
    if not valid_good ( library , item ) : return false
   COINS :
    if not SaveValidator . integer ( item . get ( "amount" ) , 1 , 100000000 ) : return false
   HEAL :
    if not SaveValidator . integer ( item . get ( "item" ) , 0 , library . tables [ 1 ] . rows . size ( ) - 1 ) : return false
    if not SaveValidator . integer ( item . get ( "amount" ) , 1 , 100 ) or int ( item . amount ) != int ( library . row ( 1 , int ( item . item ) ) . values [ 32 ] ) :
     return false
    if not _valid_icon ( library , item ) : return false
   _ : return false
  if not SaveValidator . pair ( saved . get ( "position" ) ) or not SaveValidator . number ( saved . get ( "height" ) , -8192 , 8192 ) :
   return false
  var motion : Variant = saved . get ( "motion" )
  if not motion is Array or motion . size ( ) != 4 : return false
  for component in motion :
   if not SaveValidator . number ( component , -8192 , 8192 ) : return false
  if not SaveValidator . integer ( saved . get ( "cursor" ) , 0 , 10000 ) or not SaveValidator . number ( saved . get ( "ticks_left" ) , -128 , 128 ) :
   return false
 return true
