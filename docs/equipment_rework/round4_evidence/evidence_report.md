# thread_b 品阶套装档位核对 — 只读取证报告（基线，未改任何生产/测试代码）

- 取证时间：2026-12-22（Asia/Shanghai）
- 取证目录：`/home/user/XYDS_work/equip_20261222/thread_b/{normal,easy}`（隔离副本，与基线提交 normal `75e4121` / easy `eea0820` 源码一致）
- 运行方式：headless Godot 4.7.2，未启动实机；全部为只读探针，未修改表数据。
- 双分支一致性：`assets/compiled/tables.bin` md5 两分支相同（`e244f36f…53`）；矩阵 / 家族配对 / 非套防具 / 掉落池四份 TSV 经 `diff` 完全一致。下文矩阵 normal = easy。

## 1. 口径与表基线

### 1.1 口径（与现有实现一致，见 `domain/loot_pool_rules.gd`、`domain/equipment_level_rules.gd`）

- 角色 `role`：0=神将，1=灵猴，2=妖狐，3=骨魅。
- 10 级基础档 `band = ((max(1,level)-1) % 60) / 10`：0=1-10，1=11-20，2=21-30，3=31-40，4=41-50，5=51-60。
- 高周期映射：`cycle = floor((level-1)/60)`；61-70 回 band0，71-80 回 band1，101-110 回 band4，121-130 回 band0（cycle2）。高周期套装由基线模板 1:1 动态生成，套装档位按模板（基线成员）归档，故高周期各档套数与基线同档相同。
- 品阶：q4 金（单独统计）、q5 绿、q6 粉、q7 红。
- 套装档位以表13该套装全部成员的**最大基础等级**归档（旧集合同 set_id 高低两组归同一档，见 8 件套 20/21/32/43）。
- 防具件槽位 1=胸、2=肩、3=腰、4=鞋；武器槽位 0 不计防具件数。

### 1.2 表基线统计（两分支一致）

| 表 | 行数 | 说明 |
|---|---|---|
| t2 装备 | 2218 | 防具 q4=208、q5=208、q6=208、q7=416；武器 q4=55、q7=55，无 q5/q6 武器；q4..q7 非套装防具 = 0 |
| t13 套装 | 248 | q4=52，q5=48，q6=48，q7=100 |
| t21 套装 2/3/4 件组 | 744 | = 248 套 × 3 档；被引用组全部非空 |
| t5 效果 | 864 | 套装组引用效果全部可解析 |
| t17 掉落池 | 582 | 链接全部可解析 |
| t19 关卡 | 77 | 链接全部可解析 |
| t27 抽卡 | 22 | 链接全部可解析 |
| t28 抽卡特殊 | 35 | 链接全部可解析 |

链接完整性：t17/19/27/28 共抽查 16491 条链接，未解析 = 0；套装成员缺失 = 0；表5 效果越界 = 0。

## 2. 完整矩阵（角色 × 档位 × 品阶套数；normal=easy）

### 2.1 每角色矩阵（4 个角色完全相同）

| band | 档位 | q4 金 | q5 绿 | q6 粉 | q7 红 | q7 超限? |
|---|---|---|---|---|---|---|
| 0 | 1-10 | 3 | 1 | 1 | 4 | 否（=4） |
| 1 | 11-20 | 2 | 0 | 0 | 2 | 否 |
| 2 | 21-30 | 2 | 3 | 3 | **5** | **是（>4）** |
| 3 | 31-40 | 2 | 2 | 2 | 4 | 否（=4） |
| 4 | 41-50 | 2 | 2 | 2 | 4 | 否（=4） |
| 5 | 51-60 | 2 | 4 | 4 | **6** | **是（>4）** |
| 合计/角色 | — | 13 | 12 | 12 | 25 | — |

- 全角色合计：q4=52，q5=48，q6=48，q7=100。
- 明细见 `tier_matrix_normal.tsv` / `tier_matrix_easy.tsv`（含每格 set_id 列表）；每套成员部位/等级/档位/周期见 `set_detail_normal.tsv` / `set_detail_easy.tsv`。

### 2.2 超限单元格（R1：同品阶每 10 级档 ≤4）

| 角色 | band | 品阶 | 套数 | 超限 set_id |
|---|---|---|---|---|
| 0 神将 | 2 (21-30) | q7 | 5 | 88, 89, 108, 153, 155 |
| 0 神将 | 5 (51-60) | q7 | 6 | 94, 95, 96, 140, 165, 167 |
| 1 灵猴 | 2 | q7 | 5 | 97, 98, 109, 179, 181 |
| 1 灵猴 | 5 | q7 | 6 | 103, 104, 105, 141, 191, 193 |
| 2 妖狐 | 2 | q7 | 5 | 110, 111, 120, 205, 207 |
| 2 妖狐 | 5 | q7 | 6 | 116, 117, 118, 142, 217, 219 |
| 3 骨魅 | 2 | q7 | 5 | 121, 122, 131, 231, 233 |
| 3 骨魅 | 5 | q7 | 6 | 127, 128, 129, 143, 243, 245 |

- q4 / q5 / q6 全部单元格 ≤4，无超限。
- 高周期口径：动态生成副本与基线模板 1:1（见 `test_equipment_level_progression_unit` 38/0 通过），故 cycle1/cycle2 同档套数与上表一致，超限同样存在。

### 2.3 对应一致性（R2：同角色同档 q5=q6=q7）

- q5 与 q6 全部 24 格一一相等（绿粉同源克隆，平衡）。
- q7 与 q5/q6 **全部 24 格均不一致**：

| band | q5/角色 | q6/角色 | q7/角色 | 差额(q7−q5) |
|---|---|---|---|---|
| 0 | 1 | 1 | 4 | +3 |
| 1 | 0 | 0 | 2 | +2 |
| 2 | 3 | 3 | 5 | +2 |
| 3 | 2 | 2 | 4 | +2 |
| 4 | 2 | 2 | 4 | +2 |
| 5 | 4 | 4 | 6 | +2 |

- 档位覆盖对照见 `band_coverage_normal.tsv` / `band_coverage_easy.tsv`；家族配对见 `family_pairs_normal.tsv` / `family_pairs_easy.tsv`。

## 3. 成因归因（逐套来源拆解）

套装 ID 区间：旧套 **0..143**（144 套，ID 保留未动）；上一轮新增 **144..247**（104 套，哨兵 `non_set_suit`）。

### 3.1 旧基线家族（0..131）：绿粉红一一对应，平衡

- 44 绿（0..43）→ 44 粉（44..87）→ 44 红（88..131），家族映射 `绿 i → 粉 i+44 → 红 i+88`。
- 每角色 11 套绿/粉/红，档位分布：band0=1，band1=0，band2=3，band3=2，band4=2，band5=3。
- 旧家族在每一档绿/粉/红数量一致。

### 3.2 上一轮扩展 4 套 60 级家族（132..143）：绿粉红一一对应，平衡

- 绿 132..135 → 粉 136..139 → 红 140..143，每角色 1 套，全部 band5。
- 与旧家族合并后：每角色绿 12、粉 12、红 12，档位分布 band0=1、band1=0、band2=3、band3=2、band4=2、band5=4。

### 3.3 上一轮新增 52 金 + 52 红非套补套（144..247）：只补金/红，无绿/粉配套

- 来源：208 件 q4 金防具 + 208 件 q7 红非套防具（带 `gold_source`）按同职业同等级四部位编组，每组 1 金套 + 1 红套；共 52 金套 + 52 红套。
- 每角色 13 金 + 13 红，档位分布：band0=3，band1=2，band2=2，band3=2，band4=2，band5=2（成员等级 5/10/65、15/20、25/30、35/40、45/50、55/60）。
- **这是 q7 相对 q5/q6 多出 13 套/角色（合计 52 套）的唯一来源**；也是 q7 band2、band5 超限的来源之一。
- 配对明细：金套 144/146/168 ↔ 红套 145/147/169 …（见 `family_pairs_normal.tsv` 的 `new_gold_red` 行）。

### 3.4 原始数据缺口：11-20 档（band1）绿/粉无套

- 四个角色 band1 的 q5=0、q6=0，无任何绿/粉套装；旧基线绿/粉/红均跳过 11-20 档（旧红 band1 亦为 0）。
- band1 现有套装仅来自新补套：q4=2/角色、q7=2/角色（成员等级 15、20）。
- 该缺口为原始数据既有状态，本轮未补造；证据见 `band_coverage.tsv` 与 `family_pairs.tsv`（旧行无 band1）。

## 4. 冲突数学证明（保留现有全部套与旧 ID 前提下，新口径不可同时满足）

### 4.1 R1（≤4）鸽巢证明

- 每角色 q7 共 **25** 套，分布在 6 个档位；上限容量 = 6 × 4 = **24**。
- 即使把 25 套在 6 档间完全重新均匀分布，也必有至少一档 ≥5 套；当前数据 band2=5、band5=6 已超限。
- 结论：**在不删除任何 q7 套装、不重排旧套 ID 的前提下，R1 数学上不可满足**。要让 q7 ≤4/档，必须减少每角色 q7 套数至 ≤24（即至少裁撤 1 套/角色；当前超限格共需减少 band2 1 套/角色、band5 2 套/角色）。

### 4.2 R2（q5=q6=q7）证明

- 每角色 q5=q6=12，q7=25，差额 13/角色（合计 52 套）。
- 不删套前提下，R2 只能通过**新增 13 绿 + 13 粉/角色（合计 52 绿 + 52 粉）**对齐 q7；或反向裁撤 13 红/角色对齐绿粉。

### 4.3 与上一轮已验收要求的约束

- 已验收：红非套防具全部入套（q7 非套防具 = 0，416 红防具全部在 100 红套内）；208 金防具全部入 52 金套；旧 144 套 ID/名称/成员/组链接不变；新 104 套追加表尾；表21 组与表5 效果复用不新造数值（补套部分）。
- 裁撤红套将使对应 4 件红防具重新游离为非套，直接违反“红非套防具补齐套装”验收。

## 5. 其它核查项结果（本轮只读，均通过基线）

### 5.1 四部位完整性

- 248 套全部通过：槽 1/2/3/4 齐全；4 件套每槽 1 件，8 件套（20/21/32/43 及其粉/红家族）每槽 2 件；无重复件、缺件；武器未计入防具件数。结构异常 = 0。

### 5.2 套装 2/3/4 档累加（表21）

- 每套 2/3/4 三件组链接表21 合法、组非空、效果 id 均在表5 范围内；表21 共 744 组全部被引用且非空。
- 既有测试 `test_non_set_suit_rules_unit`（1876/0）、`test_equipment_expansion_unit`（75/0）验证 2pc/3pc/4pc 累加生效、混穿/单件不触发。

### 5.3 旧套 ID 保留

- 旧套 ID 0..143 连续保留；新增套 144..247 追加表尾；表2 旧行 ID 未偏移（`test_non_set_suit_rules_unit` 基线快照比对通过）。

### 5.4 掉落池按品阶分别过滤 / 档位与周期过滤

证据：`pool_quality_normal.tsv` / `pool_quality_easy.tsv`（21 个代表等级）。

- 套装件按套装档位归档过滤：所有采样等级 `band_bad=0`；非套装按 10 级窗口 `(tier-10, tier]` 过滤：`window_bad=0`；池内无橙装 q3：`q3=0`。
- 高周期映射：61/65/70→band0，71/80→band1，101/110→band4，121/130→band0（cycle2），生成副本 cycle 标记正确；旧周期低等级件不入高等级池。
- 品阶配额：掉落类别先按 `DROP_CATEGORIES=[5,6,14,4,7]` 权重抽选，再在候选内按品阶过滤（`BossRushRules.select_good` / `GroundLootRules.select_good`），未把不同品阶配额合并。
- 抽卡路径（t27/t28）经 `LootPoolRules.filter_pool_for_level` 同口径过滤；结算/地面/连战路径均路由同一过滤规则（`settlement_rules.gd`、`lottery_rules.gd`、`ground_loot_rules.gd`）。
- 既有验收：`test_boss_rush_drop_acceptance` 43/0、`test_equipment_drop_level_acceptance` 122/0、`test_acceptance_red_equipment` 44/0，两分支均通过。

## 6. 可选方案（待决策；本轮未实施任何代码改动）

| 方案 | 做法 | 满足 R1≤4? | 满足 R2 一致? | 代价 / 与上一轮验收的冲突 |
|---|---|---|---|---|
| A. 补绿/粉配套对齐 52 红新套 | 参照 `EquipmentExpansionRules.extend_set_family`，为 52 新红套克隆生成 52 绿套 + 52 粉套（含 208+208 件、表21 组、表5 效果克隆），追加表尾、旧 ID 不动 | **否**：q7 仍 25 套/角色，band2=5、band5=6 仍超限 | 是（对齐后绿=粉=红=25/角色） | 属补造数据；现有断言（q5/q6 件各 208、套数 52/48/48/100）需同步更新；需用户明确批准 |
| B. 裁撤部分新红套至 ≤4 并对齐绿粉 | 退役 13 红套/角色（合计 52 套），使 q7=12/角色并压到 ≤4 档 | 是（需重排档位分布后 ≤4） | 是（对齐 12/角色） | 直接违反“保留全部 52 红新套”与“红非套防具全部入套”验收；对应红防具重新游离；不推荐 |
| C. 口径分轨：52 金+52 红补套单列“补套轨道”，不纳入 q5/q6/q7 对应与 ≤4 计数 | 不改数据；仅在统计/测试口径上把补套与旧绿粉红家族分列 | 旧/extra 轨道 ≤4 且一一对应；补套轨道单列报告 | 旧/extra 轨道满足；补套轨道不参与三品阶对应 | 需用户确认新口径允许 q7 分轨；任务原文要求 q7 属三品阶对应，需上级/用户裁定 |
| D. 调整档位归类/映射规则 | 如跨档 8 件套按低成员档归类、高周期另算 | 否：q7 总数 25/角色不变，鸽巢仍成立 | 否 | 会破坏掉落档位既有验收；不能单独解决 R1 |
| E. C + 旧轨道核验 | 分轨后只对旧 44 家族 + extra 4 家族执行 R1/R2 断言；band1 缺口仅报告不补 | 旧轨道 ≤4 且一一对应 | 旧轨道满足 | 同 C，需口径批准 |

### 6.1 待决策点

1. 是否允许方案 A 补造 52 绿 + 52 粉配套（即便如此 R1 仍不满足，需另裁红或分轨）？
2. 是否接受方案 C/E 把 52 金+52 红补套单列轨道、不纳入三品阶 ≤4 与对应计数？
3. band1（11-20）绿/粉原始缺口：确认保留现状只报告，不补造？

## 7. 证据文件清单（绝对路径）

矩阵与明细：
- `/home/user/XYDS_work/equip_20261222/thread_b/out/tier_matrix_normal.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/tier_matrix_easy.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/set_detail_normal.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/set_detail_easy.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/family_pairs_normal.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/family_pairs_easy.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/band_coverage_normal.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/band_coverage_easy.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/nonset_armor_matrix_normal.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/nonset_armor_matrix_easy.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/pool_quality_normal.tsv`
- `/home/user/XYDS_work/equip_20261222/thread_b/out/pool_quality_easy.tsv`

探针脚本（只读，两分支各一份）：
- `docs/spawn_rework/tests/probe_suit_tier_matrix.gd`
- `docs/spawn_rework/tests/probe_suit_evidence.gd`
- `docs/spawn_rework/tests/probe_pool_quality.gd`
- `docs/spawn_rework/tests/probe_table_integrity.gd`

## 8. 基线回归结果（未改动代码前，两分支 headless）

| 测试 | normal | easy |
|---|---|---|
| test_non_set_suit_rules_unit.gd | passed=1876 failed=0 | passed=1876 failed=0 |
| test_equipment_level_progression_unit.gd | passed=38 failed=0 | passed=38 failed=0 |
| test_equipment_expansion_unit.gd | passed=75 failed=0 | passed=75 failed=0 |
| test_acceptance_red_equipment.gd | passed=44 failed=0 | passed=44 failed=0 |
| test_boss_rush_drop_acceptance.gd | passed=43 failed=0 | passed=43 failed=0 |
| test_equipment_drop_level_acceptance.gd | passed=122 failed=0 | passed=122 failed=0 |

## 9. 未决项

- 按当前口径（R1 ≤4 且 q5=q6=q7、q7 纳入三品阶对应），现有数据**不满足**，且在保留全部 52 红新套与旧套 ID 前提下数学上不可满足；需先在方案 A/B/C/E 间决策，再实施最小修复与独立验收测试。
- 本轮尚未新增 `test_suit_tier_correspondence_acceptance.gd`；待口径决策后按选定方案编写（断言将区分“旧/extra 轨道”与“补套轨道”或按批准后的口径计数）。
