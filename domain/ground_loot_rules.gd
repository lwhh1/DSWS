class_name GroundLootRules
extends RefCounted
const SOUL_FRAGMENT_TABLE = 14
## 斗魂碎片掉落物数量倍率：仅作用于斗魂碎片（表 14），不改掉率、不改其它道具。
## 低难度分支 = 5；正常分支 = 2。
const SOUL_FRAGMENT_DROP_MULTIPLIER = 5
const SOUL_FRAGMENT_SAFE_CAP = 9007199254740990
const GOOD = "good"
const COINS = "coins"
const HEAL = "heal"
const MAX_CHECKPOINT_DROPS = 1024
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
 var base = int ( enemy [ 22 ] ) + bonus
 match hero_level - int ( enemy [ 2 ] ) :
  1 : return int ( PackedFloat32Array ( [ base * 0.6 ] ) [ 0 ] )
  2 : return int ( PackedFloat32Array ( [ base * 0.4 ] ) [ 0 ] )
  3 : return int ( PackedFloat32Array ( [ base * 0.2 ] ) [ 0 ] )
 return base if hero_level <= int ( enemy [ 2 ] ) else 1
## 仅击杀敌怪信号调用；原版 experience() 公式保持不变，倍率集中由 RewardBoostRules 管理。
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
static func select_good ( library : LegacyLibrary , row : Dictionary , role : int , later : bool ,
  random : RandomNumberGenerator , forced : bool = false ) -> Dictionary :
 var candidates : Array = [ ]
 var total = 0
 for link in row . links :
  var table = int ( link [ 0 ] )
  if not table in [ 1 , 2 , 14 ] :
   continue
  var item = int ( link [ 1 ] )
  var values : Array = library . row ( table , item ) . values
  var weight = int ( values [ 8 if table == 14 else 3 ] )
  if table == 2 :
   if ( forced and int ( values [ 8 ] ) != role ) or ( later and int ( values [ 2 ] ) >= 3 ) :
    continue
   if not forced and int ( values [ 8 ] ) == role :
    weight *= 3
  if weight <= 0 :
   continue
  total += weight
  candidates . append ( [ table , item , total ] )
 if total == 0 :
  return { }
 var ticket = roll ( random , total )
 for candidate in candidates :
  if ticket < int ( candidate [ 2 ] ) :
   var seed = random . randi ( ) if int ( candidate [ 0 ] ) == 2 else 0
   return { "kind" : GOOD , "table" : int ( candidate [ 0 ] ) , "item" : int ( candidate [ 1 ] ) , "seed" : seed }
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
