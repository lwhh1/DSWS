# 轮9 v8 综合包：高等级（1000+）斗神连战卡死/闪退修复 + easy 战魂碎片再×10（2026-12-29）

> **v8 在 v7 基础上只做两类改动**：① 修复 `EquipmentLevelRules` 高周期动态生成性能缺陷，使 1000+ 等级进入斗神连战（含地面预览）在可控时间/内存内完成；② easy 分支斗魂碎片掉落倍率在旧 easy=5 的基础上再×10 改为 **50**（normal 保持 2）。v7 的 BossRush 两阶段并集掉落口径、Boss 等级=主角/出战等级、v6 装备矩阵与旧档迁移 version=7、主线原版 37c7e06 掉落/经验全部保持不变。


## 1. 高等级进斗神连战卡死/闪退：根因与修复

### 1.1 根因（已用 headless 探针复现）
入口路径：进入 BossRush 场景 → `CombatArena` 初始化 → `LegacyGroundDrop.collect_room_art` → `_collect_boss_rush_room_art` → `BossRushRules.loot_pool` → `LootPoolRules.monster_drop_equipment_links` → `EquipmentLevelRules.ensure_for_level(library, max(cur_tier, next_tier))`。

- 对 L=1000，需要 `ensure_for_level(1010)`，生成 cycles 1..16；模板 2632 行。`_ensure_cycles` 对每个模板行调用 `_identity_exists`，而旧 `_identity_exists` **每次线性扫描 `baseline_size()=2744` 行**，每周期约 7.2M 次字典/数组比较，16 周期约 **115M 次比较**。
- 同时生成 42,016 行深拷贝装备行（`duplicate(true)`）+ 表5效果副本，共 44,760 行；headless 探针 60 秒仍未完成、RSS 已升至 417MB 且继续上涨，iOS 上表现为“进不去、等一会闪退”（watchdog/OOM）。
- **为什么之前没事**：easy 在 d87d758 移除 88 级上限（`MAX_LEVEL=1,000,000`）且击杀经验×20，玩家可轻松升到 1000+；此前 88 上限最多只触及 cycle1（仅 2632 行）。`EquipmentLevelRules` 的 O(cycles×templates×baseline) 设计自基线就存在，v7 未改该文件，不是 v7 两阶段池引入；但高等级把潜在缺陷暴露出来，本次实际修掉。

### 1.2 修复（`domain/equipment_level_rules.gd`，normal/easy 同一实现）
1. **基线身份哈希索引**：新增 `_identity_key(level,quality,role,slot,set_id)` 与 `_baseline_identity_index(library)`，首次 O(2744) 构建 `state.baseline_identity_index`；`_identity_exists` 改为 O(1) 查表。匹配字段与原实现完全一致（level/quality/role/slot/set_id，忽略 set link type）。
2. **生成 ID O(1) 查找**：新增 `_generated_lookup(library)` 维护 `"source:cycle" -> new_id`；`generated_id_for` 优先查表，未命中时从 `state_generated` 重建一次索引，兼容旧存档/测试直接写状态。动态 ID 仍按原顺序追加，确定性布局不变。
3. **降低复制开销**：`_build_generated` 改为 `duplicate(false)` + `values` 浅拷贝，仅对嵌套小数组 idx 7/30/33 复制；`links` 仅复制外层（内容只读）。`_append_effect_copy` 同样改为字典/values 浅拷贝并逐项复制嵌套数组/字典、复制 links 外层。
4. **斜率向量缓存**：新增 `_row_slope_vector(library, source_row, own_slope, gold_slope)`，按源行 id 缓存 18 列每周期步长到 `state.source_slope_vectors`；`_build_generated` 主循环与 q6/q7 boost 链改用 `_row_slope_vector` + `_extrapolate_with_slopes`，去掉每列重复 key/字典查询；**属性公式完全不变**（own slope 仅无套装行；q5+ 用金斜率×`1.15^(q-4)`；q6/q7 boost 链不变）。

### 1.3 确定性与性能实测（v8 代码，Godot headless）
- 基线 `load_tables`：255ms，rows=2744，模板=2632。
- 确定性布局样例：cycle1 生成 2536 行（静态 65 碰撞跳过 96），cycle2+ 每周期 2632 行；`id(source=5, cycle=1)=2744`、`id(source=5, cycle=16)=42133`；`row(source=5, cycle=1)` 的 level=70 / `level_rule_cycle=1` / `level_rule_source=5`。与优化前布局一致。
- 性能（同一 headless 进程，双分支并行测试时的实测值略高但均远低于阈值）：

| 场景 | 优化前 | 优化后（normal/easy 实测范围） |
|---|---:|---:|
| L=1000 首次 `ensure_for_level(1010)` | >60s 未完成，RSS≥417MB 且上涨 | **1738–1759ms**；rows=44760，generated=42016，cycle_done=16 |
| L=1030 增量 `ensure_for_level(1040)`（cycle17） | — | **103–114ms**；rows=47392，cycle_done=17 |
| L=1000 地面预览 `collect_room_art` | 卡在 ensure | **131–136ms**，paths=5 |
| L=5000 极端 `ensure_for_level(5010)` | — | **约 5.1s（单独）～8.5s（与另一分支并行测试）**；rows=221104，generated=218360，cycle_done=83，仍低于 15s 验收阈值 |

L=1000/1005/1020/1021 进入斗神连战合计约 1.4–2.0s（ensure + loot_pool + 预览），满足“最好 <2–3s、内存可控、不卡死、无重复生成”。L=5000 为极端压力档，保留全周期生成语义，耗时约 5–8.5s、行数确定不重复。

> 一句话带走：旧卡死是“16 周期 × 2632 模板 × 逐次扫描 2744 基线行”的 115M 次查重；基线身份哈希索引把查重降为 O(1)，ID 布局与属性公式保持不变。


## 2. 斗神连战口径复核（未改口径，v8 新增高等级精确验证）

- **Boss 等级 = 主角/出战等级**：`BossRushRules.loot_monster_level` 直接取 `stage.attributes.level`；v8 测试对 L=1000/1005/1020/1021 遍历全部 Boss 索引断言 `loot_monster_level == L`，并断言 `loot_enemy` 等级字段==L、经验=`20×L`（含 easy 20 倍击杀经验在击杀外层结算，`loot_enemy` 基础值仍为 20×L）。
- **装备掉落 = 本阶段不低于英雄等级装备 + 下一阶段装备（10 级一阶段）**：沿用 v7 两阶段并集（`BossRushRules.loot_pool` → `LootPoolRules.monster_drop_equipment_links`）：本阶段 `cur_tier/cur_band/cur_cycle`、窗口 `cur_tier-10 < reqlv <= cur_tier` 且 `reqlv >= L`，套装 `row_set_band==cur_band`；下一阶段 probe `L+10` 的 `target tier/band/cycle`、窗口 `target_tier-10 < reqlv <= target_tier`，套装 `row_set_band==target_band`；q4–q7、无 q3、高周期只取对应 cycle 生成行（排除静态 Lv65 旧行）、按 item id 去重；保留碎片 links。
- v8 高等级精确并集（独立参考 `boss_rush_pool_reference.gd` 逐项比对，且 `filter_pool_for_monster_drop` 同口径）：

| L | 装备件数（并集） | 本阶段件数 / req 档位 | 下一阶段件数 / req 档位 | pool links 总数（含 2 碎片） |
|---:|---:|---|---|---:|
| 1000 | 396 | 140 / 1000（本阶段仅 1000） | 256 / 1005,1010 | 398 |
| 1005 | 560 | 244 / 1005,1010 | 316 / 1015,1020 | 562 |
| 1020 | 456 | 248 / 1020 | 208 / 1025,1030 | 458 |
| 1021 | 464 | 208 / 1025,1030 | 256 / 1035,1040 | 466 |
| 5000 | 420 | 128 / 5000 档 | 292 / 下一档 | 422 |

  （原表/动态行 required level 以 5 级/档位成行，动态生成 target_level 可落在 1003/1007、1013/1017、1021 等同档位内，均严格位于 `L <= lv <= next_tier` 与对应阶段窗口内。）
- 实际路径验证：
  - `BossRushRules.select_good`：L=1005 抽样 2000 次（seed 20261229），开出装备全部在并集内、`1005<=lv<=1020`、无 q3；L=1021 抽样同理。
  - `SettlementRules.plan(lib,state,"all")`：L=1021 结算开箱装备全部属于并集且无 q3。
  - `LegacyGroundDrop.collect_room_art`：L=1000 地面预览走两阶段并集，131–136ms 完成、paths 非空。
- 低等级 v7 精确并集（13 个边界）与 6 模式×13 Boss、职业/权重/owned/套装 band 口径均由 v7 测试全量回归通过，未出现回归。
- **用户“掉落不是本阶段和下阶段”的可能原因**：若实机装的是 v6 easy，则 v6 仅掉下一阶段；v7/v8 源码与测试已证明池与实际 select_good/结算/预览输出均为两阶段并集。v8 云端包与 iOS 构建对应双分支 v8 提交。


## 3. easy 战魂碎片掉落倍率 5→50（仅 easy 分支）

- `easy/domain/ground_loot_rules.gd`：`SOUL_FRAGMENT_DROP_MULTIPLIER = 5 → 50`（当前 easy 基础上再×10）；注释更新为“normal=2；easy=50（旧 easy=5 再×10）；改 1 恢复原版”。
- normal 保持 `SOUL_FRAGMENT_DROP_MULTIPLIER = 2`；`scale_soul_fragment_quantity/drop` 逻辑不变：仅表 14 生效、安全上限 9007199254740990、不改掉率/其他道具/装备/经验。
- easy 测试期望同步：`test_soul_fragment_drop_unit.gd`（1→50、2→100、3→150、5→250、1000→50000，drop/reward/quest/signin/背包叠加/JSON 等全部更新）46/0；`test_soul_fragment_drop_integration.gd`（普通 Boss 1→50、两次 100、base2→100、BossRush 地面 1→50、宝箱 1→50、script base10→500、quest98 5→250、signin 5→250、存档往返等）27/0。


## 4. 改动文件（normal/easy 与 thread3_acceptance 双副本一致）

| 文件 | 分支 | 改动 |
|---|---|---|
| `domain/equipment_level_rules.gd` | normal/easy | 基线身份哈希索引、generated lookup、浅拷贝构造、slope vector 缓存、effect copy 优化（公式/ID 布局不变） |
| `domain/ground_loot_rules.gd` | easy | `SOUL_FRAGMENT_DROP_MULTIPLIER` 5→50（normal 不改，仍为 2） |
| `docs/spawn_rework/tests/test_v8_high_level_boss_rush_pool.gd` | normal/easy | 新增高等级性能/确定性/精确并集/Boss 等级/实际掉落路径/极端 L5000 验收（50 断言） |
| `docs/spawn_rework/tests/test_soul_fragment_drop_unit.gd` | easy | 期望改为 50 倍 |
| `docs/spawn_rework/tests/test_soul_fragment_drop_integration.gd` | easy | 期望改为 50 倍 |
| 本文档 + v6 矩阵附件第 8 节 | normal/easy | v8 说明 |

## 5. 双分支全量测试结果（Godot headless 实跑，failed=0，exit=0）

| 测试 | normal | easy |
|---|---|---|
| test_v8_high_level_boss_rush_pool（新增） | 50/0 | 50/0 |
| test_v7_boss_rush_two_stage_pool | 124/0 | 124/0 |
| test_v5_boss_rush_drop_stage | 162/0 | 162/0 |
| test_boss_rush_drop_acceptance | 43/0 | 43/0 |
| test_equipment_drop_level_acceptance | 196/0 | 196/0 |
| test_v6_equipment_stat_system | 28/0 | 28/0 |
| test_acceptance_red_equipment | 45/0 | 45/0 |
| test_suit_tier_dynamic_acceptance | 22/0 | 22/0 |
| test_weapon_special_effects_unit | 71/0 | 71/0 |
| test_equipment_expansion_unit | 72/0 | 72/0 |
| test_equipment_level_migration_unit | 96/0 | 96/0 |
| test_equipment_level_progression_unit | 42/0 | 42/0 |
| test_equipment_level_slope_range_unit | 19/0 | 19/0 |
| test_enemy_drop_exp_unit | 24/0 | 25/0 |
| test_ground_lottery_drop_unit | 15/0 | 15/0 |
| test_round4_independent_tier_and_legacy | 32/0 | 31/0 |
| test_non_set_suit_rules_unit | 1876/0 | 1876/0 |
| test_xp_immediate | 70/0 | 70/0 |
| test_soul_fragment_drop_unit | 46/0 | 46/0 |
| test_battle_levelup_full_heal | 49/0 | 49/0 |
| test_soul_fragment_drop_integration（easy 专项） | — | 27/0 |

- 日志：`out/verification/v8_logs/v8_{normal,easy}__<test>.log`，摘要 `out/verification/v8_tests_summary.md`；原始日志 `v8/out/`。
- headless 图集/绘制/resources still in use 为既有噪音，以断言与 exit=0 为准；**未启动实机**。

## 6. 交付

- 双分支提交并 push `https://github.com/lwhh1/DSWS.git`：normal `feature/original-spawn-system`、easy `feature/easy-yuanbao-exp20`（commit 见 STATUS.md / verification_summary.json / branch_info.json）。
- 文档：本文件（双分支 `docs/equipment_rework/`）、v6 矩阵附件第 8 节、变更清单 `out/XYDS_equip_20261222_cloud_bundle_v8_变更清单.md`。
- 云端包：`out/XYDS_equip_20261222_cloud_bundle_v8.tar.gz` + `.sha256`（含 normal/、easy/ 完整工作树、STATUS/verification_summary 快照、verification/v8_tests_summary + v8_logs、变更清单_v8、manifest.json/manifest.sha256）。
- iOS 构建：`gh workflow_dispatch` 触发 `.github/workflows/ios.yml`（macos-26）normal/easy 双分支，run id / 结果见 STATUS.md 与最终汇报。
