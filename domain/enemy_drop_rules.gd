class_name EnemyDropRules
extends RefCounted
## 怪物掉落与经验补全（运行时，不改 tables.bin）：
## 1) 修复所有指向空掉落池/无掉落池的怪，沿用同等级普通怪的现有材料池；
## 2) 贪财鬼等物品掉率 0 的怪补为普通怪标准 8%，金币配置原样保留；
## 3) 怪物经验基础值统一为 20×等级（用户口径：基础值20，不除以2；1级=20，20级=400，100级=2000，0级=0）。
const EXP_PER_LEVEL = 20
const DEFAULT_ITEM_DROP_CHANCE = 8
const EMPTY_POOL_TEMPLATE = {
 0 : 2 , 1 : 2 ,
 319 : 67 , 320 : 67 , 321 : 67 , 322 : 67 ,
 332 : 78 , 333 : 78 , 334 : 78 , 335 : 78 ,
 377 : 2 , 378 : 5 , 379 : 5 , 380 : 21 , 381 : 32 ,
 418 : 56 , 419 : 56 ,
 571 : 67 , 572 : 67 , 573 : 67 , 574 : 67 , 575 : 67 , 576 : 67 ,
 577 : 78 , 578 : 78 , 579 : 78 ,
 187 : 78 , 188 : 78 , 189 : 78 , 190 : 78 , 580 : 78
}
const SPECIAL_NO_POOL_FALLBACK = { 173 : 75 , 265 : 75 , 405 : 75 , 406 : 75 }
static func extend_tables ( tables : Array ) -> void :
 if int ( tables [ 4 ] . get ( "enemy_drop_rule_applied" , 0 ) ) >= 1 : return
 var pools : Array = tables [ 17 ] . rows
 for pool_id in EMPTY_POOL_TEMPLATE :
  if int ( pool_id ) < pools . size ( ) and pools [ int ( pool_id ) ] . links . is_empty ( ) :
   _copy_pool ( pools , int ( pool_id ) , int ( EMPTY_POOL_TEMPLATE [ pool_id ] ) )
 for row in tables [ 4 ] . rows :
  var values : Array = row . values
  var level = maxi ( 0 , int ( values [ 2 ] ) )
  if int ( values [ 18 ] ) <= 0 : values [ 18 ] = DEFAULT_ITEM_DROP_CHANCE
  var pool_id = - 1
  var link : Variant = values [ 19 ]
  if link is Array and link . size ( ) >= 2 and int ( link [ 0 ] ) == 17 : pool_id = int ( link [ 1 ] )
  if pool_id < 0 or pool_id >= pools . size ( ) or pools [ pool_id ] . links . is_empty ( ) :
   var fallback_id = int ( SPECIAL_NO_POOL_FALLBACK . get ( int ( row . id ) , _pool_for_level ( level ) ) )
   if pool_id >= 0 and pool_id < pools . size ( ) and pools [ pool_id ] . links . is_empty ( ) :
    _copy_pool ( pools , pool_id , fallback_id )
   else :
    values [ 19 ] = [ 17 , fallback_id ]
  values [ 22 ] = experience_base ( level )
 tables [ 4 ] [ "enemy_drop_rule_applied" ] = 1
static func experience_base ( level : int ) -> int :
 return maxi ( 0 , level ) * EXP_PER_LEVEL
static func _pool_for_level ( level : int ) -> int :
 if level <= 5 : return 2
 if level <= 12 : return 5
 if level <= 17 : return 14
 if level <= 23 : return 21
 if level <= 27 : return 27
 if level <= 33 : return 32
 if level <= 39 : return 38
 if level <= 44 : return 50
 if level <= 50 : return 56
 if level <= 57 : return 67
 return 78
static func _copy_pool ( pools : Array , pool_id : int , template_id : int ) -> void :
 if template_id < 0 or template_id >= pools . size ( ) : return
 var template : Dictionary = pools [ template_id ]
 if template . links . is_empty ( ) : return
 var target : Dictionary = pools [ pool_id ]
 target . links = template . links . duplicate ( true )
 target . values = template . values . duplicate ( true )