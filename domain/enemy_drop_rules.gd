class_name EnemyDropRules
extends RefCounted
## v5 口径（用户 2026-12-23）：主线只保留掉落经验改动。
## 怪物经验基础值统一为 20×等级（1级=20，20级=400，100级=2000，0级/负数=0）；
## 不改主线怪物掉落池、不掉率、不做空池补全/8%补丁/无池兜底（主线掉落逻辑恢复原版 37c7e06）。
const EXP_PER_LEVEL = 20
static func extend_tables ( tables : Array ) -> void :
 if int ( tables [ 4 ] . get ( "enemy_drop_rule_applied" , 0 ) ) >= 1 : return
 for row in tables [ 4 ] . rows :
  var values : Array = row . values
  var level = maxi ( 0 , int ( values [ 2 ] ) )
  values [ 22 ] = experience_base ( level )
 tables [ 4 ] [ "enemy_drop_rule_applied" ] = 1
static func experience_base ( level : int ) -> int :
 return maxi ( 0 , level ) * EXP_PER_LEVEL
