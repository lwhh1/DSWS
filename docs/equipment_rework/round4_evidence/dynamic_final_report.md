# thread_b 套装档位动态重分配 + 绿/粉配套补齐 — 最终报告

日期：2026-12-22 ｜ 分支：normal / easy ｜ 工作目录：`/home/user/XYDS_work/equip_20261222/thread_b`

## 1. 最终口径（用户裁定）

- 不合并、不删除、不裁撤任何红补套；保留全部 52 金(q4) + 52 红(q7)。
- 为 52 个新增族各补 1 套绿(q5) + 1 套粉(q6)，共新增 52 绿 + 52 粉。
- 每角色每档 q5=q6=q7，目标分布 band0..5 = [4,4,4,4,4,5]（1-10/11-20/21-30/31-40/41-50 各 4 套，51-60 档 5 套）。
- 旧套 0..143 的 set id、成员、表2 旧行、表21 旧行、既有逻辑全部不动；金 q4 套不参与重分配。
- 高周期（>60 级）按基础等级映射，跨周期副本同档掉落正确，无低档怪掉高装。

## 2. 实现方案

### 2.1 调用链（`LegacyLibrary.load_tables`）

`GemRules → PinkEquipmentRules → RedEquipmentRules → EquipmentExpansionRules → NonSetSuitRules → SuitRedistributionRules（新增） → WeaponSpecialEffectRules → CombatControlRules → EnemyDropRules`

新规则 `domain/suit_redistribution_rules.gd`（class_name `SuitRedistributionRules`）幂等：新增套装行带 `redist_companion` 哨兵，重复调用直接返回。

### 2.2 档位映射 RELEVEL

```
const RELEVEL := { 65 : 15, 55 : 20 }
```

- 每角色 2 套红补族被移动：源等级 65(band0) → 目标 15(band1)；源等级 55(band5) → 目标 20(band1)。共 4 角色 × 2 套 = **8 套红补（32 件）**。
- 其余 11 族/角色等级保持不变。

> 与任务文本假设的偏差说明：任务文本按旧分布 `[1,0,3,2,2,4]` 推导移动 25/55；实测运行时旧套分布为 `[2,0,2,2,2,4]`（旧绿套 23/30/33/40/43/50/53/60/60/1/1/1/1/60 等，按真实归档统计）。为使合计达到目标 `[4,4,4,4,4,5]`，新增族必须落 `[2,4,2,2,2,1]`，故实际移动对为 **65→15、55→20**；25 级族留在 band2。

### 2.3 数值与名称处理

- **被移动红件**：`gold_source` 重指目标等级同职业同槽位原始 q4 模板件；属性列 12..29 = boost(模板)；`v[5]` 改目标等级；套名等级文本同步替换。
- **绿副本**：以金套同槽位成员克隆（保留原家族装备名/描述/theme），基础数值 12..29 覆盖为目标等级 q4 模板行数值（不二次放大）；`gold_source` 指向目标等级模板。
- **粉副本**：克隆绿件 ×1.15（boost 关系），`green_source` 指回绿件；组拷贝自旧粉源套（3 级控制档）。
- **分组**：绿组拷自旧绿源套（1 级控制档 332..340）；粉组拷自旧粉源套（3 级控制档 350..358）；红组沿用 NonSetSuitRules 建的 5 级控制档（368..376）。表5 效果 id 原样复用，不新造效果行。
- **金套/q4 原始行**：未做任何等级、属性、链接改写。

## 3. 最终矩阵与总数

### 3.1 套装矩阵（每角色；q5=q6=q7）

| band | 等级段 | q4 金套 | q5 绿 | q6 粉 | q7 红 |
|------|--------|---------|-------|-------|-------|
| 0 | 1-10   | 3 | 4 | 4 | 4 |
| 1 | 11-20  | 2 | 4 | 4 | 4 |
| 2 | 21-30  | 2 | 4 | 4 | 4 |
| 3 | 31-40  | 2 | 4 | 4 | 4 |
| 4 | 41-50  | 2 | 4 | 4 | 4 |
| 5 | 51-60  | 2 | 5 | 5 | 5 |

- 旧套分布：`[2,0,2,2,2,4]`；新增族分布：`[2,4,2,2,2,1]`；合计 `[4,4,4,4,4,5]`。
- 每角色 q5=q6=q7=25 套；q4=13 套。

### 3.2 表计数（normal=easy）

| 表 | 数量 | 说明 |
|----|------|------|
| 表13 套装 | **352** | q4=52，q5=100（48 旧绿 + 52 配套），q6=100（48 旧粉 + 52 配套），q7=100（48 旧红 + 52 新红） |
| 表2 装备件 | **2634** | q4=263，q5=416，q6=416，q7=471 |
| 表21 套装组 | **1056** | 每套 2/3/4 件三组；全部非空 |

## 4. 改动文件清单

### normal
- `domain/suit_redistribution_rules.gd`（新增，规则实现）
- `content/legacy_library.gd`（hook：NonSetSuitRules 之后调用 SuitRedistributionRules）
- `docs/spawn_rework/tests/test_suit_tier_dynamic_acceptance.gd`（新增动态验收测试）
- `docs/spawn_rework/tests/test_non_set_suit_rules_unit.gd`（硬编码计数更新；raw pipeline 补调 SuitRedistributionRules）
- `docs/spawn_rework/tests/test_equipment_expansion_unit.gd`（套数/件数/家族/每角色绿套数断言更新）
- `docs/spawn_rework/tests/test_acceptance_red_equipment.gd`（表2/表13 计数、品质分布、绿套数更新；旧家族链反查段排除配套族）

### easy
- 与 normal 同名文件一一镜像（规则、hook、4 个测试文件）。既有分支差异未改动：easy `ground_loot_rules.gd` 碎片掉率 5、`settlement_rules.gd` 经验路径。

未触碰：`final_git/`、`round3/`、`thread_a/`、`thread_c/`、`thread_d/`；`assets/`、`.godot/`、`.xdg/` 运行时资产保留。

## 5. 测试结果（双分支一致，日志见 `out/dynamic/`）

| 测试 | normal 通过/失败 | easy 通过/失败 |
|------|------------------|----------------|
| test_non_set_suit_rules_unit | 1876 / 0 | 1876 / 0 |
| test_equipment_expansion_unit | 75 / 0 | 75 / 0 |
| test_acceptance_red_equipment | 44 / 0 | 44 / 0 |
| test_equipment_level_progression_unit | 40 / 0 | 40 / 0 |
| test_boss_rush_drop_acceptance | 43 / 0 | 43 / 0 |
| test_equipment_drop_level_acceptance | 122 / 0 | 122 / 0 |
| test_suit_tier_dynamic_acceptance（新增） | 22 / 0 | 22 / 0 |

### 新验收测试覆盖项

- 每角色每档 q5=q6=q7 = [4,4,4,4,4,5]；q4 各档 ≤3。
- 每套四部位（槽 1/2/3/4）齐全；红防具全部归入有效套，红非套防具 0。
- 旧 0..143 套成员整套行不变；其余既有行（含上一轮指入新金套的 q4 防具）等级/属性/词缀链接不变；仅 8 套被移动红补允许重标。
- 配套族：红/绿/粉成员等级一致；粉件 = boost(绿件)；绿件基础值取目标等级模板；成员名去前缀后与金套同槽位一致、描述保留原家族；无双前缀。
- 分组控制档：绿=1 级（332..340）、粉=3 级（350..358）、红=5 级（368..376）。
- 2/3/4 件组非空，表5 效果 id 全部有效可解析。
- 掉落池代表等级 5/15/25/35/45/55/60/61/65/71/101/121：套装件档位与怪物档位一致，非套件在等级窗口内，池内无 q3 橙装。
- 跨 60 周期：生成件等级 = 基础等级 + 60×周期；生成档位模 6 回到源档位；高周期套装成员完整；被移动红族周期 1 副本落在目标档位。

## 6. 旧行不变证据

- 快照基线：raw pipeline 跑至 NonSetSuitRules 后，对全部既有表2 行/表13 套做深拷贝快照；再跑 SuitRedistributionRules 后逐行比对。
- 结果：旧 144 套成员整套行（含套装链接、词缀链接）0 处差异；非被移动的既有行 0 处差异；差异仅出现在 32 件被移动红补成员（8 套 × 4 件），属本轮明确允许的重标。
- 表13 旧行 0..143 的 id/名称/成员/组链接未偏移；新增配套套行追加在表尾。

## 7. 未解决风险 / 待复验项

1. **RELEVEL 映射与任务文本假设不同**：实测旧分布为 `[2,0,2,2,2,4]`（非文本假设的 `[1,0,3,2,2,4]`），因此移动对为 65→15、55→20；若 organizer 复核后要求按 25/55 移动，需同步调整目标档位与测试矩阵。
2. **被移动红件 gold_source 重指**：高周期外推基准已切到目标等级模板；绿件 gold_source 同样指向模板。周期映射/boost 关系由 level_progression 与 dynamic 测试覆盖，但未对每件生成副本做逐字段数值人工抽检。
3. **配套族反查不经过旧家族映射**：`RedEquipmentRules.red_id_by_pink` 等映射只覆盖旧家族；配套绿/粉/红链路由 dynamic 测试按族元数据（source_set/green_source）核验，未注册进旧反查表。
4. **配套绿件基础值取目标等级 q4 模板**，与原家族主题等级脱钩；若后续要求配套件数值按原等级缩放，需另行调整 boost 链。
5. easy 分支既有掉率/经验差异未动；两分支矩阵与测试结果一致。
