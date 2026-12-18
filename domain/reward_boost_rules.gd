class_name RewardBoostRules
extends RefCounted
## 福利分支（feature/easy-yuanbao-exp20）唯一可调配置处。
## 所有数值集中在此文件；不使用任何战斗/敌人/掉落/出怪倍率。
## 恢复原版数值：把 KILL_EXP_MULTIPLIER 改为 1，把 WELFARE_YUANBAO_AMOUNT 改为 0
## （或将 WELFARE_YUANBAO_DAILY_LIMIT 改为 0）即可停用对应福利。

# 击败敌怪经验倍率：仅作用于 CombatArena.fighter_died 的击杀经验信号。
# 原版 = 1；本福利分支默认 = 20。
const KILL_EXP_MULTIPLIER = 20
const KILL_EXP_SAFE_CAP = 1000000000

# 元宝获得入口：本地存档每日免费领取。
# 金额对齐 DailyQuestRules 单次日常奖励（100 元宝）。
const WELFARE_YUANBAO_AMOUNT = 100
const WELFARE_YUANBAO_DAILY_LIMIT = 1
const WELFARE_YUANBAO_SAFE_CAP = 9007199254740990
const WELFARE_DAY_KEY = "welfare_yuanbao_day"
const WELFARE_USED_KEY = "welfare_yuanbao_used"

static func scale_kill_experience ( base : int , multiplier : int = KILL_EXP_MULTIPLIER ) -> int :
 if base <= 0 : return 0
 var safe_base = mini ( base , KILL_EXP_SAFE_CAP )
 var safe_multiplier = maxi ( 1 , multiplier )
 if safe_base > KILL_EXP_SAFE_CAP / safe_multiplier : return KILL_EXP_SAFE_CAP
 return safe_base * safe_multiplier

static func validate_day ( day : int ) -> bool :
 return day >= 19700101 and day <= 99991231

static func welfare_yuanbao_status ( state : Dictionary , day : int ) -> Dictionary :
 var amount = int ( WELFARE_YUANBAO_AMOUNT )
 var limit = maxi ( 0 , int ( WELFARE_YUANBAO_DAILY_LIMIT ) )
 var balance = int ( state . get ( "ingots" , 0 ) )
 var saved_day = int ( state . get ( WELFARE_DAY_KEY , 0 ) )
 var used = int ( state . get ( WELFARE_USED_KEY , 0 ) ) if saved_day == day else 0
 used = maxi ( 0 , used )
 var remaining = maxi ( 0 , limit - used )
 var cap_reached = balance >= WELFARE_YUANBAO_SAFE_CAP
 var valid = validate_day ( day ) and balance >= 0 and amount > 0 and limit > 0
 return {
  "day" : day ,
  "amount" : amount ,
  "limit" : limit ,
  "used" : used ,
  "remaining" : remaining ,
  "claimed_today" : remaining <= 0 ,
  "cap_reached" : cap_reached ,
  "can_claim" : valid and remaining > 0 and not cap_reached ,
 }

## 在 next 字典上完成入账；只有成功时才修改 next。
## 返回 { ok, reason, message, amount, balance, used, remaining }。
static func claim_welfare_yuanbao ( next : Dictionary , day : int ) -> Dictionary :
 var status = welfare_yuanbao_status ( next , day )
 if not validate_day ( day ) : return { "ok" : false , "reason" : "bad_day" , "message" : "日期无效。" }
 var balance = int ( next . get ( "ingots" , 0 ) )
 if balance < 0 : return { "ok" : false , "reason" : "bad_balance" , "message" : "元宝数据异常。" }
 if int ( status . limit ) <= 0 or int ( status . amount ) <= 0 : return { "ok" : false , "reason" : "disabled" , "message" : "福利元宝入口已关闭。" }
 if not bool ( status . can_claim ) :
  if bool ( status . cap_reached ) : return { "ok" : false , "reason" : "cap" , "message" : "元宝已达上限。" }
  return { "ok" : false , "reason" : "claimed" , "message" : "今日已领取福利元宝。" }
 var amount = int ( status . amount )
 var after = mini ( WELFARE_YUANBAO_SAFE_CAP , balance + amount )
 if after <= balance : return { "ok" : false , "reason" : "cap" , "message" : "元宝已达上限。" }
 next [ "ingots" ] = after
 next [ WELFARE_DAY_KEY ] = day
 next [ WELFARE_USED_KEY ] = int ( status . used ) + 1
 return {
  "ok" : true ,
  "reason" : "" ,
  "message" : "" ,
  "amount" : after - balance ,
  "balance" : after ,
  "used" : int ( status . used ) + 1 ,
  "remaining" : maxi ( 0 , int ( status . limit ) - int ( status . used ) - 1 ) ,
 }