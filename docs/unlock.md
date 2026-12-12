# 解锁说明（去掉"只能玩前 5 关"）

原版是"卡密 + 设备绑定"的离线授权：`GameLicense.TRIAL_MAIN_STAGES = [0,1,2,3,61]`，
其余主线关与斗神会弹激活页。数据表里没有任何 `locked/trial` 字段，所以墙只在代码里。

本工程改动（均为"恒真/恒假"，不删除任何功能）：

| 位置 | 改动 |
|---|---|
| `services/game_license.gd` → `is_active()` | `return true` |
| `services/game_license.gd` → `stage_is_protected()` | `return false` |
| `services/game_license.gd` → `requires_activation_for_stage()` | `return false` |
| `services/game_license.gd` → `needs_upgrade()` | `return false` |
| `presentation/main.gd` → `_god_fight_requires_license()` | `return false` |
| `content/legacy_library.gd` → `use_compiled` | `true`（桌面/iOS 也读 `.bin` 数据表） |

运行时校验（在工程内加载 `logic/stages.bin` 逐关跑真实判定）：

```
STAGES total=75 protected=0 blocked=0
license is_active=true needs_upgrade=false has_session=false
MODE god_fight / money_stage / tower: protected=false blocked=false
```

即：无需输入任何激活码，75 关 + 斗神 + 金币本 + 塔全部可进。
