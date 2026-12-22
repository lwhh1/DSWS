# 线程C 独立验收报告（round4 · 高周期递增 / 毒灼百分比 / 历史需求回归）

- 验收时间：2026-12-22（Asia/Shanghai）
- 验收目录：`/home/user/XYDS_work/equip_20261222/thread_c/{normal,easy}`（隔离副本，未改任何生产文件；未启动实机）
- Godot：`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`，headless 运行
- 基线：normal `feature/original-spawn-system` @ `75e4121`；easy `feature/easy-yuanbao-exp20` @ `eea0820`；本轮待验收改动已由 final_git 同步进副本
- 独立测试脚本（`test_round4_independent_*`，不复制既有测试断言，独立编写）：
  - `docs/spawn_rework/tests/test_round4_independent_cycle_effects.gd`
  - `docs/spawn_rework/tests/test_round4_independent_poison_burn.gd`
  - `docs/spawn_rework/tests/test_round4_independent_tier_and_legacy.gd`
- 全量回归日志：`out/full_regression_normal.txt`、`out/full_regression_easy.txt`；明细：`out/regression_normal_detail.log`、`out/regression_easy_detail.log`

## 0. 总体结论

| 类别 | 结论 |
|---|---|
| 高周期套装属性递增（types 1-9，逐周期严格递增、跨档 61-70>51-60、2/3/4 累加、显示=实战） | **PASS**（双分支） |
| 高周期机制类时长递增（21-28/39，每周期 +40 tick；概率/强度/间隔不改；反伤 type14 比例不变） | **PASS**（双分支） |
| 中毒/灼烧 1% 最大生命百分比（取整保底 1、双目标、多跳累计、双分支、文案/旧固定值/间隔） | **PASS**（双分支） |
| 品阶套装档位（≤4/档、q5=q6=q7、分布对齐） | **BLOCKED · 待动态重分配补丁后重验**（当前副本未含重分配补丁；独立统计与 thread_b 一致） |
| 其余历史需求（掉落等级跟随/去 60 上限/旧 ID/红金补齐/武器特效/掉率/经验/斗魂时长/升级回满血） | **PASS**（双分支全量回归 0 失败） |

> 说明：品阶档位项按用户最新最终口径（每角色每品阶 q5/q6/q7 各 25 套、档位分布 `[4,4,4,4,4,5]`、q5=q6=q7 同档一致、旧套 0..143 不变、红防具全部入有效套）在补丁合入后重验；本报告先记录当前副本独立统计事实，不将其判为通过。

## 1. 高周期套装效果递增（口径1）— PASS

证据：`test_round4_independent_cycle_effects.gd`（normal 27/0，easy 27/0）；既有 `test_equipment_suit_cycle_effects_unit.gd` 双分支 40/0 佐证。

### 1.1 属性数值类 types 1-9 严格递增
- 全量扫描 248 套 × 2/3/4 件档 × cycle1/2/3：属性引用 `attr_refs=2334`，每条满足 `cycle1 > 基线`、`cycle2 > cycle1`、`cycle3 > cycle2`（`cv[5]` 严格大于上一周期）。
- 跨档核对：同类型同品质下，61-70 档（cycle1 生成副本）属性最小值 > 51-60 档基线最大值，命中 21 个 `type:quality` 键全部通过。
- 描述同步：周期属性描述文本包含新数值；`merge_effects` 合并 `numbers.y` == 新表5值（实战链路一致）。
- 数值按基线斜率外推：`equipment_level_rules.gd:409-419`（ATTR_TYPES `:23`，斜率外推 `new_value = base + slope*cycle*12`）。

### 1.2 机制类时长递增 + 反伤比例不变
- 持续类 `DURATION_TYPES=[21,22,23,24,25,26,27,28,39]` 引用 `dur_refs=744`：时长每周期 `+40 tick（+1 秒）`，高周期 > 低周期；概率 v3、强度 v5/v7、间隔 v8 与基线一致；描述同步为「持续N秒」；合并 `numbers.z` == 新时长。
- 反伤 type14：`reflect_refs=27`，周期效果复用基线原行（`cyc_id == src_id`，整行相等），反弹比例 v5、概率 v3 保持不变，未被百分比膨胀。
- 其余非属性/非时长机制 `mech_refs=216` 全部复用基线行，未误改。
- 基线表5/表2 行在周期生成后逐行快照比对未被改写；重复 `ensure` 幂等（ID 与效果行数不变）。

### 1.3 2/3/4 件累加与显示=实战
- 取 cycle1 四件套装：1 件无效果；2 件激活 tier2；3 件 = tier2+tier3；4 件 = tier2+tier3+tier4；合并 `static_stats` 逐 type 求和与周期档位值一致。
- 图鉴/物品详情（LegacyEquipmentWiki）标签文本与表5描述逐字一致，未复用基线旧文案。
- 实战控制计时：cycle1 套装中毒时长 440 tick（11 秒）进入 `control_attacks`；存档校验 `valid_checkpoint` 接受 440；cycle2=480（12 秒）；基线原件仍为 400（10 秒）。

## 2. 中毒/灼烧最大生命百分比（口径2）— PASS

证据：`test_round4_independent_poison_burn.gd`（normal 25/0，easy 25/0）；既有 `test_periodic_percent_damage_unit.gd` 双分支 25/0 佐证。

### 2.1 取整规则与结算入口
- `CombatControlRules.periodic_damage(type, max_hp)`（`combat_control_rules.gd:31-36`）：中毒(21)/灼烧(24) 每跳 `max(1, floor(max_hp * 1%))`；其他类型返回 0。
- 取整用例：maxHP 100000→1000、999→9、100→1、99→1、200→2、199→1、1→1、0→1、19999→199，全部通过。
- 真实战斗入口 `CombatArena.apply_control_pulse`（`combat_arena.gd:1333-1335`）：中毒/灼烧覆盖传入旧固定值，按目标自身 `max_hp` 重算；旧固定跳伤字段不再参与伤害。

### 2.2 双目标 / 多跳累计 / 叠加
- 敌怪：maxHP 100000 中毒/灼烧单跳 1000（旧 500/1000 被忽略）；maxHP 99 保底 1；缩放后 150000→1500。
- 英雄：maxHP 5000 单跳 50。
- 多跳：敌怪中毒 200 tick/40 间隔/100000 → 5 跳均 1000；英雄灼烧 120 tick/40/5000 → 3 跳均 50；累计 = 跳数 × 单跳。
- 中毒+灼烧并存：200(5 跳)+120(3 跳) 独立结算，累计 (5+3)×1000，互不干扰。
- 高周期延长时长后仍每秒 1%：cycle1 中毒 440 tick=11 跳、cycle2 480 tick=12 跳，每跳均 1000；cycle2 跳数 > cycle1。

### 2.3 文案 / 旧固定值 / 间隔清洗
- 表5 全部中毒/灼烧行（`rows=25`，含套装与武器特效追加行）：描述含「每秒损失1%最大生命值」；无「点伤害」「每3秒」旧文案；旧固定强度 v7=0；间隔 v8=40（每秒一跳）。
- 武器专属 SPECS 中毒/灼烧（`specs=5`）：文案百分比、`iv=40`、无固定跳伤。
- 其他控制/持续类型（22/23/25/26/27/28/39）未被改成百分比文案。
- 清洗入口：`CombatControlRules.normalize_periodic_effects`（`combat_control_rules.gd:39-50`），在武器特效追加之后执行（`content/legacy_library.gd:330-331`）。

### 2.4 残留备注（非阻塞）
- `PULSE_INTERVALS`（`combat_control_rules.gd:29`）灼烧仍保留历史间隔 `[40,120]` 作为旧存档校验白名单；当前所有生产中毒/灼烧行 v8 已为 40，不存在 120 间隔的现行数据；120 仅用于兼容旧存档恢复，不影响现行伤害（伤害恒为 1% maxHP）。建议后续清理该校验白名单，但本轮不改动生产。

## 3. 品阶套装档位 — BLOCKED · 待动态重分配补丁后重验

> 当前副本**未含** thread_b 动态重分配补丁。以下为线程C独立统计事实（脚本 `test_round4_independent_tier_and_legacy.gd`），与 thread_b 报告交叉核对一致；最终口径达标情况留待补丁合入后重跑。

### 3.1 当前副本独立统计（normal=easy，基线表2 2218 行 / 表13 248 套）
- 每角色 q7=25 套、q5=12、q6=12；q7 超限 8 格（band2=5、band5=6 × 4 角色）；q5/q6/q7 同档不一致 24 格；band1（11-20）q5/q6=0。
- 超限 q7 set_id（独立复算，与 thread_b 一致）：
  - 神将：band2 [88,89,108,153,155]；band5 [94,95,96,140,165,167]
  - 灵猴：band2 [97,98,109,179,181]；band5 [103,104,105,141,191,193]
  - 妖狐：band2 [110,111,120,205,207]；band5 [116,117,118,142,217,219]
  - 骨魅：band2 [121,122,131,231,233]；band5 [127,128,129,143,243,245]
- 非套防具（基线）：q4=208、q5=208、q6=208、q7=416，游离非套 q4/q5/q6/q7 均为 0；q4/q7 高品武器 110 把，均可解析到有效武器特效行。

### 3.2 补丁合入后需重验的最终口径（待办）
1. 每角色每品阶 q5/q6/q7 各 25 套；档位分布 `[4,4,4,4,4,5]`（1-10/11-20/21-30/31-40/41-50 各 4，51-60 为 5）。
2. 同角色同档 q5=q6=q7 一一对应；同品阶每档 ≤4（51-60 允许 5）。
3. 旧套 0..143 ID/成员/组链接不变；新增/档位调整优先动新增套；等级/属性/穿戴需求/掉落/周期同步。
4. 所有红防具归入有效套、四部位齐全、2/3/4 件实战生效、跨 60 周期同档可掉落对应副本。
5. 补齐 52 绿 + 52 粉副本；不合并、不删任何红补套。
6. 重跑本线程 tier 独立脚本与受影响回归（装备扩展/红装/掉落等级/品阶矩阵相关既有测试）。

## 4. 历史需求回查（双分支全量回归佐证）

| 需求项 | 结论 | 证据脚本（normal / easy） |
|---|---|---|
| 装备掉落等级跟随怪物/Boss（普通/GodFight/抽卡/地面/连战斗神）；取消 60 上限；套装按 10 级档+60 周期过滤；非套 10 级窗口；高周期动态副本；旧套 ID 保留 | PASS | `test_equipment_drop_level_acceptance` 122/0；`test_equipment_level_progression_unit` 40/0；`test_ground_lottery_drop_unit` 15/0；`test_level_uncap_unit` 53/0；`test_level_uncap_integration` 25/0；独立脚本 legacy ID/窗口/周期映射断言通过 |
| 红 q7 非套防具 / 金 q4 补 104 套四部位完整；2/3/4 累加真实战斗；旧套 ID 不变；武器详情面板不显示防具套装 | PASS | `test_acceptance_red_equipment` 44/0；`test_non_set_suit_rules_unit` 1876/0；`test_equipment_expansion_unit` 75/0；独立脚本：武器槽 0 不进防具套装激活、110 武器特效行可解析 |
| 52 条武器专属特效绑定 q4/q7 武器且真实战斗生效（反伤/吸血/眩晕等） | PASS | `test_weapon_special_effects_unit` 44/0；独立脚本 SPECS=52、高品武器全部解析有效 |
| 斗神挑战/连战移除橙装 q3；掉率绿/粉/金/红均分（单人 20.25/13.25/36/20.25/10.25；多人 20/15/35/20/10）；UI 文案同源 | PASS | `test_boss_rush_drop_acceptance` 43/0；常量 `boss_rush_rules.gd:14,19,20` |
| 敌怪经验基础 20 不除 2 = 20×等级（1 级 20 / 20 级 400 / 100 级 2000 / 0 级 0）；统一全来源；低难度外层 ×20（20 级击杀 8000），非击杀内层 400；不按英雄差折减 | PASS | `test_enemy_drop_exp_unit` normal 82/0、easy 83/0；独立脚本 `experience_base` 1/20/100/0 全通过、英雄等级 1 vs 60 经验相等；easy `kill_experience` 外层 ×20=8000 且不二次翻倍 |
| 正常版斗魂时长 ×3（1400→4200，含星级追加）；低难度保持自身倍率；存档校验同步；HUD 比例一致 | PASS | normal `test_soul_duration_x3_unit` 17/0、`test_soul_duration_x3_integration` 18/0；easy `test_easy_boost_unit` 90/0、`test_easy_boost_integration` 83/0（easy 倍率 10.0，1400→14000）；独立脚本 normal ×3 / easy 自身倍率断言通过 |
| 战斗升级回满血（三条战斗升级提交链路）；非战斗奖励/结算退出不回满；死亡不复活 | PASS | `test_battle_levelup_full_heal` 49/0（双分支） |

## 5. 全量 headless 回归结果

运行方式（每脚本）：
```
XDG_DATA_HOME=$PWD/.xdg timeout 150 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 \
  --headless --path . -s res://docs/spawn_rework/tests/<test>.gd --quit
```

### 5.1 normal（29 个脚本，合计 passed=3588 failed=0）

| 脚本 | passed | failed |
|---|---|---|
| test_acceptance_red_equipment.gd | 44 | 0 |
| test_all_scenes_runtime.gd | 11 | 0 |
| test_arena_integration.gd | 123 | 0 |
| test_battle_levelup_full_heal.gd | 49 | 0 |
| test_boss_rush_drop_acceptance.gd | 43 | 0 |
| test_bulk_scenes.gd | 21 | 0 |
| test_enemy_drop_exp_unit.gd | 82 | 0 |
| test_equipment_drop_level_acceptance.gd | 122 | 0 |
| test_equipment_expansion_unit.gd | 75 | 0 |
| test_equipment_level_progression_unit.gd | 40 | 0 |
| test_equipment_suit_cycle_effects_unit.gd | 40 | 0 |
| test_gate_unit.gd | 217 | 0 |
| test_ground_lottery_drop_unit.gd | 15 | 0 |
| test_level_uncap_integration.gd | 25 | 0 |
| test_level_uncap_unit.gd | 53 | 0 |
| test_non_set_suit_rules_unit.gd | 1876 | 0 |
| test_normal_hero_level_stats_unit.gd | 360 | 0 |
| test_periodic_percent_damage_unit.gd | 25 | 0 |
| test_round4_independent_cycle_effects.gd | 27 | 0 |
| test_round4_independent_poison_burn.gd | 25 | 0 |
| test_round4_independent_tier_and_legacy.gd | 21 | 0 |
| test_soul_duration_x3_integration.gd | 18 | 0 |
| test_soul_duration_x3_unit.gd | 17 | 0 |
| test_soul_fragment_drop_integration.gd | 27 | 0 |
| test_soul_fragment_drop_unit.gd | 46 | 0 |
| test_soul_upgrade_hold_integration.gd | 70 | 0 |
| test_soul_upgrade_hold_unit.gd | 18 | 0 |
| test_spawn_wave_chain_integration.gd | 54 | 0 |
| test_weapon_special_effects_unit.gd | 44 | 0 |

### 5.2 easy（30 个实跑脚本，合计 passed=3689 failed=0；3 个 normal-only 脚本 N/A）

| 脚本 | passed | failed | 备注 |
|---|---|---|---|
| test_acceptance_red_equipment.gd | 44 | 0 | |
| test_all_scenes_runtime.gd | 11 | 0 | |
| test_arena_integration.gd | 123 | 0 | |
| test_battle_levelup_full_heal.gd | 49 | 0 | |
| test_boss_rush_drop_acceptance.gd | 43 | 0 | |
| test_bulk_scenes.gd | 21 | 0 | |
| test_enemy_drop_exp_unit.gd | 83 | 0 | 含 easy 外层 ×20 断言 |
| test_equipment_drop_level_acceptance.gd | 122 | 0 | |
| test_equipment_expansion_unit.gd | 75 | 0 | |
| test_equipment_level_progression_unit.gd | 40 | 0 | |
| test_equipment_suit_cycle_effects_unit.gd | 40 | 0 | |
| test_gate_unit.gd | 217 | 0 | |
| test_ground_lottery_drop_unit.gd | 15 | 0 | |
| test_level_uncap_integration.gd | 25 | 0 | |
| test_level_uncap_unit.gd | 53 | 0 | |
| test_non_set_suit_rules_unit.gd | 1876 | 0 | |
| test_periodic_percent_damage_unit.gd | 25 | 0 | |
| test_round4_independent_cycle_effects.gd | 27 | 0 | |
| test_round4_independent_poison_burn.gd | 25 | 0 | |
| test_round4_independent_tier_and_legacy.gd | 20 | 0 | 档位项 BLOCKED（见 §3） |
| test_easy_boost_integration.gd | 83 | 0 | easy 专属 |
| test_easy_boost_unit.gd | 90 | 0 | easy 专属 |
| test_hero_level_stats_integration.gd | 26 | 0 | easy 专属 |
| test_hero_level_stats_unit.gd | 217 | 0 | easy 专属 |
| test_soul_fragment_drop_integration.gd | 27 | 0 | |
| test_soul_fragment_drop_unit.gd | 46 | 0 | |
| test_soul_upgrade_hold_integration.gd | 150 | 0 | |
| test_soul_upgrade_hold_unit.gd | 18 | 0 | |
| test_spawn_wave_chain_integration.gd | 54 | 0 | |
| test_weapon_special_effects_unit.gd | 44 | 0 | |
| test_normal_hero_level_stats_unit.gd | N/A | — | easy 分支无此脚本；等价 `test_hero_level_stats_unit` 217/0 |
| test_soul_duration_x3_unit.gd | N/A | — | easy 分支无；easy 斗魂倍率由 `test_easy_boost_unit` 覆盖 |
| test_soul_duration_x3_integration.gd | N/A | — | easy 分支无；由 `test_easy_boost_integration` 覆盖 |

## 6. 噪声与过程备注（非代码缺陷）

- **headless 渲染噪声**：无头环境下 `legacy_actor.gd` 偶发 `rp_texture null` / `Canvas RID leaked` 日志，既有测试同样出现；不影响断言计数，明细日志已过滤该类行。
- **早期后台 runner 中断原因**：首版 `run_regression.sh` 以后台任务方式运行，在第 5 个脚本（boss_rush 43/0）完成后被工具/会话生命周期终止，未触达 `test_bulk_scenes`；非测试失败——`test_bulk_scenes` 手工复跑 21/0。后续改用前台分批 `run_batch.sh` 完成全部回归，无 rc!=0 实跑脚本。
- **easy 分支脚本差异**：easy 无 normal 专属的 `test_normal_hero_level_stats_unit`、`test_soul_duration_x3_*`，对应等价脚本见 §5.2 N/A 行；其余公共脚本双分支一致。
- 未发现生产 bug 需要在本轮直接修复；品阶档位冲突属待口径决策/补丁范围（§3），未改生产代码。

## 7. 证据文件清单（绝对路径）

- 独立测试：
  - `/home/user/XYDS_work/equip_20261222/thread_c/docs/spawn_rework/tests/test_round4_independent_cycle_effects.gd`
  - `/home/user/XYDS_work/equip_20261222/thread_c/docs/spawn_rework/tests/test_round4_independent_poison_burn.gd`
  - `/home/user/XYDS_work/equip_20261222/thread_c/docs/spawn_rework/tests/test_round4_independent_tier_and_legacy.gd`
  - （normal/easy 副本内各一份，路径同名 `docs/spawn_rework/tests/`）
- 回归日志：`/home/user/XYDS_work/equip_20261222/thread_c/out/full_regression_normal.txt`、`full_regression_easy.txt`、`regression_normal_detail.log`、`regression_easy_detail.log`
- 线程B 交叉核对：`/home/user/XYDS_work/equip_20261222/thread_b/out/evidence_report.md`
- 生产取证位置：`thread_c/normal/domain/combat_control_rules.gd`、`combat_arena.gd`、`equipment_level_rules.gd`、`enemy_drop_rules.gd`、`boss_rush_rules.gd`、`weapon_special_effect_rules.gd`；easy `domain/reward_boost_rules.gd`
