class_name RewardBoostRules
extends RefCounted
## 福利分支（feature/easy-yuanbao-exp20）唯一可调配置处。
## 所有数值集中在此文件；不使用任何战斗/敌人/掉落/出怪倍率。
## 恢复原版数值：把 KILL_EXP_MULTIPLIER 改为 1，把 WELFARE_YUANBAO_AMOUNT 改为 0，
## 把 DOUHUN_DURATION_MULTIPLIER 改为 1.0 即可停用/恢复对应福利。

# 击败敌怪经验倍率：仅作用于 CombatArena.fighter_died 的击杀经验信号。
# 原版 = 1；本福利分支默认 = 20。
const KILL_EXP_MULTIPLIER = 20
const KILL_EXP_SAFE_CAP = 1000000000

# 斗魂变身持续时长倍率：只作用于 CombatSoul 的总变身时长（基础时长 + 星级追加时长），单位 tick（40 tick = 1 秒）。
# 原版 = 1.0（基础 1400 tick = 35 秒）；本福利分支默认 = 10.0（基础 14000 tick = 350 秒）。
const DOUHUN_DURATION_MULTIPLIER = 10.0
const DOUHUN_DURATION_SAFE_CAP = 1000000000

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

## 把斗魂变身总时长（基础 row[5] + 星级追加 effects.duration，单位为 tick）乘以倍率。
## base<=0 返回 0；非正/非有限倍率按 1.0 处理；乘法前做安全上限判断，结果始终是整数 tick。
static func scale_soul_duration ( base_ticks : int , multiplier : float = DOUHUN_DURATION_MULTIPLIER ) -> int :
 if base_ticks <= 0 : return 0
 var safe_multiplier = multiplier if is_finite ( multiplier ) and multiplier > 0.0 else 1.0
 var safe_base = mini ( base_ticks , DOUHUN_DURATION_SAFE_CAP )
 if safe_multiplier >= float ( DOUHUN_DURATION_SAFE_CAP ) / float ( safe_base ) : return DOUHUN_DURATION_SAFE_CAP
 return clampi ( roundi ( float ( safe_base ) * safe_multiplier ) , 1 , DOUHUN_DURATION_SAFE_CAP )

## 存档迁移：旧存档没有记录倍率（视为 1.0）时把 remaining 换算到当前倍率；
## 若存档本身已经记录了当前倍率则保持原值；再切换倍率（如改回 1.0）也能按比例换算。
static func rescale_soul_remaining ( remaining : int , saved_multiplier : float , current_multiplier : float = DOUHUN_DURATION_MULTIPLIER ) -> int :
 if remaining <= 0 : return 0
 var safe_saved = saved_multiplier if is_finite ( saved_multiplier ) and saved_multiplier > 0.0 else 1.0
 var safe_current = current_multiplier if is_finite ( current_multiplier ) and current_multiplier > 0.0 else 1.0
 if is_equal_approx ( safe_saved , safe_current ) : return clampi ( remaining , 0 , DOUHUN_DURATION_SAFE_CAP )
 var scaled = round ( float ( remaining ) * safe_current / safe_saved )
 if not is_finite ( scaled ) or scaled >= float ( DOUHUN_DURATION_SAFE_CAP ) : return DOUHUN_DURATION_SAFE_CAP
 return clampi ( int ( scaled ) , 0 , DOUHUN_DURATION_SAFE_CAP )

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