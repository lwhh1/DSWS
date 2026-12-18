class_name RewardBoostRules
extends RefCounted
## 福利分支（feature/easy-yuanbao-exp20）唯一可调配置处。
## 所有数值集中在此文件；不使用任何战斗/敌人/掉落/出怪倍率。
## 恢复原版数值：把 KILL_EXP_MULTIPLIER 改为 1，把 WELFARE_YUANBAO_AMOUNT 改为 0 即可停用对应福利。

# 击败敌怪经验倍率：仅作用于 CombatArena.fighter_died 的击杀经验信号。
# 原版 = 1；本福利分支默认 = 20。
const KILL_EXP_MULTIPLIER = 20
const KILL_EXP_SAFE_CAP = 1000000000

# 元宝获得入口：本地存档免费领取，不限次数，每次入账 WELFARE_YUANBAO_AMOUNT。
# 金额对齐 DailyQuestRules 单次日常奖励（100 元宝）。
const WELFARE_YUANBAO_AMOUNT = 100
const WELFARE_YUANBAO_DAILY_LIMIT = 0 # 0 = 不限次数；不写/不读每日计数，仅保留集中配置说明
const WELFARE_YUANBAO_SAFE_CAP = 9007199254740990

static func scale_kill_experience ( base : int , multiplier : int = KILL_EXP_MULTIPLIER ) -> int :
 if base <= 0 : return 0
 var safe_base = mini ( base , KILL_EXP_SAFE_CAP )
 var safe_multiplier = maxi ( 1 , multiplier )
 if safe_base > KILL_EXP_SAFE_CAP / safe_multiplier : return KILL_EXP_SAFE_CAP
 return safe_base * safe_multiplier

static func welfare_yuanbao_status ( state : Dictionary ) -> Dictionary :
 var amount = int ( WELFARE_YUANBAO_AMOUNT )
 var balance = int ( state . get ( "ingots" , 0 ) )
 var cap_reached = balance >= WELFARE_YUANBAO_SAFE_CAP
 return {
  "amount" : amount ,
  "balance" : balance ,
  "unlimited" : int ( WELFARE_YUANBAO_DAILY_LIMIT ) == 0 ,
  "cap_reached" : cap_reached ,
  "can_claim" : amount > 0 and balance >= 0 and not cap_reached ,
 }

## 在 next 字典上完成入账；只有成功时才修改 next。
## 不依赖、不写入 welfare_yuanbao_day / welfare_yuanbao_used 等旧字段（旧档字段原样保留且被忽略）。
## 返回 { ok, reason, message, amount, balance, unlimited }。
static func claim_welfare_yuanbao ( next : Dictionary ) -> Dictionary :
 var status = welfare_yuanbao_status ( next )
 var balance = int ( next . get ( "ingots" , 0 ) )
 if balance < 0 : return { "ok" : false , "reason" : "bad_balance" , "message" : "元宝数据异常。" }
 if int ( status . amount ) <= 0 : return { "ok" : false , "reason" : "disabled" , "message" : "福利元宝入口已关闭。" }
 if bool ( status . cap_reached ) : return { "ok" : false , "reason" : "cap" , "message" : "元宝已达上限。" }
 var amount = int ( status . amount )
 var after = mini ( WELFARE_YUANBAO_SAFE_CAP , balance + amount )
 if after <= balance : return { "ok" : false , "reason" : "cap" , "message" : "元宝已达上限。" }
 next [ "ingots" ] = after
 return {
  "ok" : true ,
  "reason" : "" ,
  "message" : "" ,
  "amount" : after - balance ,
  "balance" : after ,
  "unlimited" : bool ( status . unlimited ) ,
 }