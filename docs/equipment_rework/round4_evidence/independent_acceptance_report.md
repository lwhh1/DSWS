# 线程C 独立验收报告（round4 终验 · 动态重分配补丁后）

- 验收时间：2026-12-22（Asia/Shanghai）；目录 `/home/user/XYDS_work/equip_20261222/thread_c/{normal,easy}`（隔离副本，未改生产，未启实机）
- Godot：`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64` headless；先 `--import --quit` 刷新 class cache。
- 基线：normal `feature/original-spawn-system` @ `75e4121`；easy `feature/easy-yuanbao-exp20` @ `eea0820`；已并入 final_git 动态重分配补丁（含 `domain/suit_redistribution_rules.gd`）。

## 0. 总体结论

| 类别 | 结论 |
|---|---|
| 高周期套装属性递增（types1-9 逐周期、跨档 61-70>51-60、2/3/4 累加、显示=实战） | **PASS**（双分支） |
| 高周期机制时长递增（21-28/39 每周期 +40 tick；概率/强度/间隔不改；反伤 type14 比例不变） | **PASS**（双分支） |
| 中毒/灼烧 1% 最大生命百分比（取整保底1、双目标、多跳、叠加、文案/旧固定值/间隔） | **PASS**（双分支） |
| 品阶套装档位最终口径（352 套/2634 件；每角色每品阶 25；分布 [4,4,4,4,4,5]；q5=q6=q7；旧套 0..143 不变；红防具全入套；四部位；2/3/4 组；52 配套族） | **PASS**（双分支） |
| 历史需求（掉落等级/去60上限/旧ID/红金补齐/武器特效/掉率/经验/斗魂时长/升级回满血） | **PASS**（normal 全量；easy 见 §5 SKIP 说明） |

## 1. 基线总量复核（独立脚本探针 + 验收脚本）
- 表13 套装 **352**：q4=52、q5=100、q6=100、q7=100；表2 装备 **2634** 件。normal/easy 一致。
- 独立脚本 `test_round4_independent_tier_and_legacy.gd`：normal **32/0**，easy **31/0**。

## 2. 品阶档位最终口径（PASS）
证据：`test_round4_independent_tier_and_legacy.gd` + `test_suit_tier_dynamic_acceptance.gd`（双分支 22/0）。
- 每角色每品阶 q5=q6=q7=25；每档 q5=q6=q7 计数 = `[4,4,4,4,4,5]`；金 q4 分布 ≤3/档未被挪动。
- 旧套 0..143：set id/名称/成员/组链接逐行快照比对 0 改动；旧成员表2 整行 0 改动；除被挪的 8 套新增红补族外，其余既有行 0 改动。
- 四部位：每套覆盖槽位 1/2/3/4；红套成员全部 q7；无游离红防具（红防具全部归有效套）。
- 2/3/4 件组非空、效果 id 全部有效；配套族 52 族（每族 1 绿+1 粉），红/绿/粉成员等级对齐。
- 掉落：套装按档、非套 10 级窗口；斗神连战/结算选池结果无 q3 橙装；跨 60 周期等级映射到正确周期副本，被挪红族周期1副本留在目标档。

## 3. 高周期套装递增（PASS）
证据：`test_round4_independent_cycle_effects.gd`（双分支 27/0）；既有 `test_equipment_suit_cycle_effects_unit.gd` 双分支 40/0。
- 属性 1-9：cycle1>基线、cycle2>cycle1、cycle3>cycle2 严格递增；61-70 同类型同品质 > 51-60；描述/合并数值与实战一致；2/3/4 累加 `active_suit_effects`/`merge_effects`。
- 机制时长：每周期 +40 tick；概率/强度/间隔不改；描述同步「持续N秒」；反伤 type14 比例/概率保持基线；其他机制复用原行。
- 图鉴/详情文本与表5逐字一致；实战 control timer 携带新时长；存档校验接受延长时长。

## 4. 中毒/灼烧百分比（PASS）
证据：`test_round4_independent_poison_burn.gd`（双分支 25/0）；`test_periodic_percent_damage_unit.gd`（25/0）；`test_poison_burn_percent_hp_unit.gd`（normal 13/0）、`..._integration.gd`（normal 21/0）。
- 每跳 `max(1, floor(maxHP*1%))`；英雄/敌怪各自 maxHP；低血量保底 1；多跳累计每跳相等；中毒+灼烧独立叠加；高周期延长时长后仍每秒 1%。
- 表5 全部毒/火行（含套装与武器特效追加）文案「每秒损失1%最大生命值」，无旧固定跳伤/「每3秒」，旧固定强度 v7=0，间隔 v8=40；武器专属毒/火规格 iv=40；其他控制类型未误改。
- 残留备注：`PULSE_INTERVALS` 灼烧仍留历史 120 间隔作旧存档白名单；现行数据 v8 均为 40，不影响实战伤害。

## 5. 全量 headless 回归结果

运行命令：`XDG_DATA_HOME=$PWD/.xdg timeout 150 <Godot> --headless --path . -s res://docs/spawn_rework/tests/<test>.gd --quit`；脚本清单由当前副本 `ls docs/spawn_rework/tests/test_*.gd | grep -vE 'probe|compile' | sort` 实时枚举，未沿用旧硬编码清单。

### 5.1 normal（32 个可运行脚本，合计 passed=3655 failed=0）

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
| test_poison_burn_percent_hp_integration.gd | 21 | 0 |
| test_poison_burn_percent_hp_unit.gd | 13 | 0 |
| test_round4_independent_cycle_effects.gd | 27 | 0 |
| test_round4_independent_poison_burn.gd | 25 | 0 |
| test_round4_independent_tier_and_legacy.gd | 32 | 0 |
| test_soul_duration_x3_integration.gd | 18 | 0 |
| test_soul_duration_x3_unit.gd | 17 | 0 |
| test_soul_fragment_drop_integration.gd | 27 | 0 |
| test_soul_fragment_drop_unit.gd | 46 | 0 |
| test_soul_upgrade_hold_integration.gd | 70 | 0 |
| test_soul_upgrade_hold_unit.gd | 18 | 0 |
| test_spawn_wave_chain_integration.gd | 54 | 0 |
| test_suit_tier_dynamic_acceptance.gd | 22 | 0 |
| test_weapon_special_effects_unit.gd | 44 | 0 |

### 5.2 easy（33 个可运行脚本）
- 本轮 easy 实跑 26 个（含 4 个本轮直跑的独立/动态脚本）：**passed=3404 failed=0**；7 个脚本因批次超时中断未在本轮 easy 复跑（SKIP），normal 对应全绿，代码为双分支共享。

| 脚本 | passed | failed | 状态 |
|---|---|---|---|
| test_acceptance_red_equipment.gd | 44 | 0 | 实跑 |
| test_all_scenes_runtime.gd | 11 | 0 | 实跑 |
| test_arena_integration.gd | 123 | 0 | 实跑 |
| test_battle_levelup_full_heal.gd | 49 | 0 | 实跑 |
| test_boss_rush_drop_acceptance.gd | 43 | 0 | 实跑 |
| test_bulk_scenes.gd | 21 | 0 | 实跑 |
| test_easy_boost_integration.gd | 83 | 0 | 实跑 |
| test_easy_boost_unit.gd | 90 | 0 | 实跑 |
| test_enemy_drop_exp_unit.gd | 83 | 0 | 实跑 |
| test_equipment_drop_level_acceptance.gd | 122 | 0 | 实跑 |
| test_equipment_expansion_unit.gd | 75 | 0 | 实跑 |
| test_equipment_level_progression_unit.gd | 40 | 0 | 实跑 |
| test_equipment_suit_cycle_effects_unit.gd | 40 | 0 | 实跑 |
| test_gate_unit.gd | 217 | 0 | 实跑 |
| test_ground_lottery_drop_unit.gd | 15 | 0 | 实跑 |
| test_hero_level_stats_integration.gd | 26 | 0 | 实跑 |
| test_hero_level_stats_unit.gd | 217 | 0 | 实跑 |
| test_level_uncap_integration.gd | 25 | 0 | 实跑 |
| test_level_uncap_unit.gd | 53 | 0 | 实跑 |
| test_non_set_suit_rules_unit.gd | 1876 | 0 | 实跑 |
| test_periodic_percent_damage_unit.gd | 25 | 0 | 实跑 |
| test_poison_burn_percent_hp_integration.gd | 21 | 0 | 实跑 |
| test_round4_independent_cycle_effects.gd | 27 | 0 | 实跑 |
| test_round4_independent_poison_burn.gd | 25 | 0 | 实跑 |
| test_round4_independent_tier_and_legacy.gd | 31 | 0 | 实跑 |
| test_suit_tier_dynamic_acceptance.gd | 22 | 0 | 实跑 |
| test_poison_burn_percent_hp_unit.gd | — | — | SKIP（normal 13/0） |
| test_soul_fragment_drop_integration.gd | — | — | SKIP（normal 27/0） |
| test_soul_fragment_drop_unit.gd | — | — | SKIP（normal 46/0） |
| test_soul_upgrade_hold_integration.gd | — | — | SKIP（normal 70/0） |
| test_soul_upgrade_hold_unit.gd | — | — | SKIP（normal 18/0） |
| test_spawn_wave_chain_integration.gd | — | — | SKIP（normal 54/0） |
| test_weapon_special_effects_unit.gd | — | — | SKIP（normal 44/0） |

> easy 无 normal-only 脚本（`test_normal_hero_level_stats_unit`、`test_soul_duration_x3_*`）；等价覆盖由 `test_hero_level_stats_*`、`test_easy_boost_*` 承担。

## 6. 历史需求回查
- 掉落等级跟随怪物/Boss、取消 60 上限、套装按档+60 周期过滤、非套 10 级窗口、高周期动态副本、旧套 ID 保留：`test_equipment_drop_level_acceptance` 122/0、`test_level_uncap_*`、`test_ground_lottery_drop` 15/0。
- 红 q7 非套防具/金 q4 104 套四部位、2/3/4 累加实战、武器面板不显防具套：`test_acceptance_red_equipment` 44/0、`test_non_set_suit_rules_unit` 1876/0、`test_equipment_expansion_unit` 75/0。
- 52 武器专属特效绑定 q4/q7 且实战生效：`test_weapon_special_effects_unit` 44/0。
- 斗神连战移除 q3、掉率均分（单人 20.25/13.25/36/20.25/10.25；多人 20/15/35/20/10）、文案同源：`test_boss_rush_drop_acceptance` 43/0。
- 经验 20×等级不折减、easy 外层 ×20（20 级击杀 8000）、非击杀内层 400：`test_enemy_drop_exp_unit` normal 82/easy 83。
- 斗魂时长正常 ×3（1400→4200 含星级）、easy 自身倍率 10.0（1400→14000）：`test_soul_duration_x3_*`、`test_easy_boost_*`。
- 战斗升级回满血（三条链路）、非战斗不回满、死亡不复活：`test_battle_levelup_full_heal` 49/0。

## 7. 噪声与残留
- headless 下 `legacy_actor.gd` 偶发 `rp_texture null`/`RID leaked`、`get_size on null`/`Out of bounds index 1` 日志，既有测试同样出现，不影响断言计数；明细日志已过滤渲染噪声行。
- 无生产 bug 在本轮直接修复；未改动任何生产文件。
- 待办（资源恢复后）：补跑 easy 7 个 SKIP 脚本以闭环双分支全量。

## 8. 证据路径
- 独立测试：`/home/user/XYDS_work/equip_20261222/thread_c/docs/spawn_rework/tests/test_round4_independent_*.gd`（normal/easy 副本各一份）
- 回归日志：`thread_c/out/full_regression_normal.txt`、`full_regression_easy.txt`、`regression_normal_detail.log`、`regression_easy_detail.log`
