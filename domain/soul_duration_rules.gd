class_name SoulDurationRules
extends RefCounted
## 正常分支（feature/original-spawn-system）斗魂变身维持时长唯一计算处。
## 口径：把原版整段原值（基础时长 row[5] + 星级/进化追加 effects.duration，单位 tick，40 tick = 1 秒）整体乘以倍率常量。
## 不改斗魂的其它效果、消耗、冷却与触发逻辑；低难度分支（feature/easy-yuanbao-exp20）使用其自身 RewardBoostRules，不走本文件。

# 斗魂变身总时长倍率：作用对象 = row[5] + effects.duration 的整段原值。原版 = 1；正常分支默认 = 3。
const NORMAL_DURATION_MULTIPLIER = 3
const DOUHUN_DURATION_SAFE_CAP = 1000000000

## 输入整段原值（基础 + 星级追加，tick），返回 ×3 后的整数 tick。base<=0 返回 0；乘法前做安全上限判断，避免溢出。
static func normal_duration ( base_ticks : int , multiplier : int = NORMAL_DURATION_MULTIPLIER ) -> int :
 if base_ticks <= 0 : return 0
 var safe_multiplier = maxi ( 1 , multiplier )
 var safe_base = mini ( base_ticks , DOUHUN_DURATION_SAFE_CAP )
 if safe_multiplier >= DOUHUN_DURATION_SAFE_CAP / safe_base : return DOUHUN_DURATION_SAFE_CAP
 return mini ( safe_base * safe_multiplier , DOUHUN_DURATION_SAFE_CAP )
