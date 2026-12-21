# Task F 审计报告：双分支同步 / 存档兼容 / UI 漏改 / 全量单测复跑 / 硬约束越界核对

- 审计日期：2026-12-21
- 审计角色：只读审计与复跑。未修改任何源码/规范基线/tables.bin/equip_docs；未执行 git commit/push；未启动游戏实机。
- 工具：Godot v4.7.2-stable（`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`），headless。

## 0. 结论（先行）

**总体判定：条件 NO-GO。** 阻塞 2 个（B1 新测试脚本解析失败双分支；B2 候选代码中两处路径的职业口径属"需求未明确、已先行改动"，须待确认后定夺回退或保留），风险 4 个，待确认口径 5 项。

本次审计覆盖两棵快照（均为只读副本，源码未被 F 线程改动）：

| 快照 | 正常副本 | 低难度副本 | 说明 |
| --- | --- | --- | --- |
| 基线快照（F） | `accept/F/work_03_normal`（37c7e06） | `accept/F/work_02_easy`（eb2a3b3） | 与顶层基线 `work_03_normal`/`work_02_easy` diff 为 0；用于双分支同步、存档兼容、UI 漏改基线核对。 |
| C 候选快照 | `accept/C/work_03_normal` | `accept/C/work_02_easy` | C 线程修改后的最终候选；用于职业口径实现核对、硬约束越界核对与全量复跑。 |

- 阻塞项：
  - **B1** `test_ground_lottery_drop_unit.gd:125` 解析错误，双分支均无法加载（`Cannot infer the type of "pool_count"`），新地面/抽卡掉落逻辑无断言覆盖。属 C 线程新测试脚本缺陷，分派 C 修复。
  - **B2** C 候选把跨职业加权抽选扩到了普通地面掉落（`ground_loot_rules.gd`）与抽卡（`lottery_rules.gd`）；这两处路径在需求文档中属"未明确/产品待拍板"（00 共识 §5-2、R3/R10；C 报告 §6-1/§6-2 移交项），按最高优先级硬约束不应在未确认前改动原游戏逻辑。须先确认口径：保留新实现或回退为原职业过滤，确认前合并检查不通过。
- 风险项：4 个（.uid 侧车缺失 R1、红装守卫耦合基线行数 R2、测试自证缺口 R3、礼包辉光未覆盖红粉 R4）。
- 已通过项：双分支共享装备代码哈希一致；品质色/名表 8 项齐全；存档 Schema=1 往返兼容（两分支各 16/0）；连战路径职业口径已按 1/2+1/6×3 实现且品质/类别概率与总掉率未动；C 候选可运行断言全部通过（除 B1 解析阻塞与基线环境噪声）。

### 0.1 单测复跑汇总（headless，明细见 test_summary.tsv 与 test_summary_C.tsv）

**基线快照（F）**

| 分支 | 脚本数 | 通过断言 | 失败 | 超时 | 非零退出 | 备注 |
| --- | --- | --- | --- | --- | --- | --- |
| 正常 | 13 | 970 | 0 | 0 | 0 | 含 normal_hero_level_stats 240 |
| 低难度 | 16 | 1224 | 0 | 0 | 0 | 含 easy_boost 83/88、hero_stats 217 |

**C 候选快照（fresh 复跑）**

| 分支 | 脚本数 | 通过断言 | 失败 | 解析阻塞 | 基线噪声 NO_SUMMARY | 备注 |
| --- | --- | --- | --- | --- | --- | --- |
| 正常 | 15 | 911 | 0 | 1（ground_lottery） | 2（level_uncap_int、soul_hold_int） | 连战验收 36/0 |
| 低难度 | 18 | 976 | 5（hero_stats_int 21/5） | 1（ground_lottery） | 3（easy_boost_int、level_uncap_int、soul_hold_int） | 连战验收 36/0；hero_stats_int 5 项失败在基线快照复现，非本轮回归（见 §4.3） |

- 跳过的非断言脚本：`compile_spawn_runtime.gd`、`probe_keyboard.gd`，TSV 标注 SKIP。
- 复跑命令模板：`timeout 240 <godot> --headless --path <临时工程> -s res://docs/spawn_rework/tests/<脚本>.gd --quit`（全场景/批量场景 300s）。

### 0.2 硬约束合规核对（按用户最高优先级硬约束逐项）

硬约束：只改与新增装备/红装/绿粉红套装/明确指定的掉落经验与成长数值直接相关且明确要求的代码；既有逻辑、非装备问题、需求未明确的点不改，只记录；职业条件概率仅按"已掉装备后本职业 1/2、其余各 1/6"，不改装备掉率与其他游戏逻辑；禁止重构、顺手修复、推测替代原逻辑；必须改时先暂停说明证据与影响等待确认。

| 核对项 | 结论 | 证据与说明 |
| --- | --- | --- |
| 1. 改动是否仅限装备/明确数值范围 | 部分越界 | 连战 `boss_rush_rules.gd`、结算 `settlement_rules.gd` 属装备掉落范围内改动；`ground_loot_rules.gd`（普通地面怪掉落）与 `lottery_rules.gd`（抽卡）的职业放开在需求中未明确授权，列入 B2 待确认。 |
| 2. 既有逻辑/非装备问题是否被顺手改 | 未发现顺手修复 | A/B/D/E 副本相对基线无非测试源码改动；C 候选 4 个源文件 diff 逐行核对，未触及金币/经验/碎片倍率/存档校验等既有非装备逻辑（地面/抽卡的非装备权重保持原值）。 |
| 3. 职业概率口径（1/2+1/6×3，不动掉率） | 连战路径合规；地面/抽卡待确认 | 连战：两阶段权重 3:1:1:1，职业内未拥有优先；`category()` 与 DROP_PERCENTAGES/SINGLE_DROP_PERCENTAGES 未改，权重只在候选票池内，未乘到掉率层。地面/抽卡按同模式实现，但适用范围待确认（B2）。 |
| 4. 是否发生重构 | 未见结构性重构 | 地面/抽卡选择函数由单池加权改为"非装备/装备分流 + 两阶段职业抽选"，属实现重写；其边际装备/非装备概率通过 `equip_total`/`budget` 口径保持原值，但改动面超出"小修"，须随 B2 一并确认。 |
| 5. 未明确点是否先暂停待确认 | 未完全遵守 | 4 项未决口径（地面怪、抽卡、forced 保底池、金橙散件 q3/q4、第 4 英雄套装）在 C 候选中已有实现或默认取值，须回退到确认状态（见 §5.3）。 |

### 0.3 核心结论速览

| 审计项 | 结论 | 证据 |
| --- | --- | --- |
| 共享新增/修改文件双分支哈希一致 | 已通过 | branches_diff.txt §A；373 个共享文件 SHA256 一致；C 候选 boss_rush/settlement/lottery 三文件双侧哈希一致，ground_loot 仅分支常量分叉 |
| 本轮装备改动未只落一边 | 已通过 | equipment_rules/boss_rush/pink/red/expansion/enemy_drop 等双分支同哈希 |
| 分支专属参数保留完整 | 已通过 | 倍率 2/5、hero +10/+5 vs +20/+5、HP 线性 vs ÷50、soul 50ms vs 10ms、×20/元宝福利、reward_boost_rules 仅低难度 |
| 新规则 .uid 缺失 | 风险 | 低难度侧 3 新规则 +18 测试脚本 +1 着色器缺 .uid（见 §1.4） |
| 存档兼容（旧档/新字段/新容器/红粉行号/往返） | 已通过 | save_compat.log，两分支 SAVE_COMPAT 16/0（基线快照） |
| UI 品质分支/颜色/跑马灯/背包/镶嵌/精炼/强化/结算/图鉴/战力/礼包/商店/抽卡 | 已通过（B2 两处路径除外） | §3 |
| 全量单测 | 条件通过 | 见 §0.1、§4 |

---

## 1. 双分支同步核对（基线快照）

### 1.1 比对方法
- 逐文件递归比对两棵树，排除 `.godot/ .git/ assets/ compiled/ tables.bin`。
- 统计：正常侧 473 文件、低难度侧 419；共享 406（哈希一致 373、内容不同 33）；仅正常 67；仅低难度 13。完整清单 `branches_diff.txt`，原始列表 `_tools/{n_list,e_list,shared,shared_same,shared_diff,only_normal,only_easy}.txt`。

### 1.2 共享改动一致性（已通过）
本轮装备相关共享文件双分支 SHA256 一致（branches_diff.txt §A）：
- 规则：`domain/equipment_rules.gd`、`boss_rush_rules.gd`、`pink_equipment_rules.gd`、`red_equipment_rules.gd`、`equipment_expansion_rules.gd`、`enemy_drop_rules.gd`、`god_fight_rules.gd`、`settlement_rules.gd`、`quest_rules.gd`。
- UI/服务：`legacy_inventory.gd`、`legacy_inlay.gd`、`legacy_refine.gd`、`legacy_strengthen.gd`、`legacy_settlement.gd`、`legacy_actor.gd`、`legacy_equipment_wiki.gd`、`legacy_god_fight.gd`、`equipment_service.gd`、`inventory_service.gd`。
- 三个新增规则文件内容哈希双分支一致：`enemy_drop_rules.gd`、`equipment_expansion_rules.gd`、`red_equipment_rules.gd`。

### 1.3 分叉保留核对（已通过，逐项见 branches_diff.txt §B）
| 维度 | 正常分支 | 低难度分支 | 证据 |
| --- | --- | --- | --- |
| 碎片倍率（表14 数量） | 2 | 5 | ground_loot_rules.gd:10（正常）/ 低难度:6 |
| reward_boost_rules | 无 | 有（击杀经验×20、斗魂时长×10、元宝入账） | 仅低难度 domain/reward_boost_rules.gd |
| 英雄攻击/防御成长 | +10 / +5 | +20 / +5 | combat_rules.gd:3-6（正常）/ 低难度:3 |
| HP 成长 | 线性 v[2]+v[3]×level | 原成长×level÷50 | combat_rules.gd:35 / 低难度 hero_base_max_hp |
| 长按升级间隔 | 50ms / 20 级每秒 / 补帧 40 | 10ms / 100 级每秒 / 补帧 200 | legacy_souls.gd:13-17 |
| 击杀经验 | 原经验公式 | 击杀经验×20（kill_experience 包装） | combat_arena.gd:1450 / ground_loot_rules.gd:30 |
| 斗魂时长 | 原值 | ×10，存档记录 duration_multiplier 并 rescale | combat_soul.gd:36/271/313；save_validator.gd:518-523 |
| 元宝福利/礼包入口 | 无 | HUD 元宝"+"、铜钱礼包、批量购买、货币安全上限 | main.gd、legacy_hud.gd:255、legacy_confirmation.gd、purchase_service.gd、legacy_store.gd |
| 存档目录 | DSXYOffline | DSXYOfflineEasy | project.godot:12 |

未发现"该同步的共享装备改动只落在一边"的情况；低难度专属保留项齐全。C 候选快照中，`boss_rush_rules.gd`/`settlement_rules.gd`/`lottery_rules.gd` 三文件双侧哈希一致；`ground_loot_rules.gd` 双侧 diff 仅剩倍率常量与 kill_experience 包装（预期分叉）。

### 1.4 .uid 侧车核对（风险，非阻塞）
- 低难度侧缺 .uid 共 28 项（`_tools/uid_missing_easy.txt`）：本轮 3 个新规则（`enemy_drop_rules.gd`、`equipment_expansion_rules.gd`、`red_equipment_rules.gd`）、18 个测试脚本、`red_equipment_glow.gdshader`、若干 tscn/tres。
- 正常侧缺 .uid 5 项（`_tools/uid_missing_normal.txt`）：main.tscn、两份 glow.tres、startup/intro.tscn、loading.tscn。
- 影响评估：全库 grep 无 `uid://` 引用；新规则以 `class_name` 全局类名被引用，不依赖 .uid；headless 运行时 `global_script_class_cache.cfg` 由导入扫描重建，本次解析与执行未受阻。
- 建议：两分支分别 `--import` 生成并提交 .uid 侧车（fixes_suggested.md §2）。
- 新 shader/tres 引用路径核对（已通过）：`red_equipment_glow.tres`/`pink_equipment_glow.tres` 的 ext_resource 指向同目录 `.gdshader`，文件双侧存在且哈希一致。

---

## 2. 存档兼容（已通过，基线快照）

### 2.1 静态核对
- Schema：`SaveStore.SCHEMA = 1`，无迁移逻辑；`_read_slot` 校验 schema=1 且必备键齐全（services/save_store.gd:14,33-40）。
- 行号上界：`SaveValidator.row_id(table,value)` 按 `tables[table].rows.size()-1` 运行时判定（services/save_validator.gd:12-13），新红/粉/套装行追加在表尾，旧档静态 ID 0..1706 不偏移。
- 旧档缺新字段：`EquipmentRules.complete_instance` 回填 `stats/base_stats/socket_count/rare_attributes/strengthen_qualities/generation_version/gems`（domain/equipment_rules.gd:89-109）；缺容器 `storage_equipment/pouch_equipment` 时各处 `.get(field, [])` 兜底。
- 实例 uid+id：`equipment_error` 要求 uid、id、level 齐全（save_validator.gd:32-50）；`next_item_id` 须大于最大 uid（save_validator.gd:95-103）。
- 强化/镶嵌/词条：`strengthen_qualities` 取值 0..3；`gems` 4 槽；`rare_attributes` 数组校验。套装等级不按实例存储，由表13/表21 运行时链接计算。
- 低难度专属字段：`duration_multiplier` 数值校验，旧档缺失按 1.0 处理；旧福利字段 `welfare_yuanbao_day/used` 兼容放行（save_validator.gd:75-77,518-523）。
- C 候选新增的 owned 扫描只读 `equipment/storage_equipment/pouch_equipment` 既有容器，未引入新存档字段，Schema 不变；合并后建议重跑一次存档往返（见 §6-4）。

### 2.2 headless 往返验证（save_compat.log）
临时审计脚本 `out/_tools/audit_save_compat.gd`（置于临时工程 tests/ 下，未提交）：
1. 构造旧档：仅最早一代实例字段、缺 socket_count/rare_attributes/strengthen_qualities/gems、缺 storage/pouch 容器 → validator 放行；`ProfileService.complete` 回填全部新字段，宝石槽补到 4。
2. 粉装 id1523、红装 id1707 运行时行号实例 → `equipment_error` 放行（未按静态 1707 截断）。
3. `SaveStore.commit` → 重开 → 再校验通过；实例 uid/id 往返保持；静态旧行 650/1133/1513/1522 品质未被改写。
- 结果：正常 `SAVE_COMPAT passed=16 failed=0`；低难度 `SAVE_COMPAT passed=16 failed=0`。

### 2.3 未覆盖/限制
- 完整资源工程/真机下的存档画面未验证；旧档真实历史样本（含教学暂存 reserve、公用仓库备份 backup）未在本次合成样本中逐一构造，建议补一档真实旧档往返（fixes_suggested.md §4）。

---

## 3. UI / 全库漏改扫描

### 3.1 品质色 / 名表（已通过）
- `InventoryService.QUALITY_NAMES` 8 项：白/蓝/紫/橙/金/绿/粉/红（services/inventory_service.gd:8）。
- `LegacySundryWiki.QUALITY_COLORS` 8 项（presentation/legacy_sundry_wiki.gd:3）；`EquipmentService.RUNNING_LIGHT_COLORS` 8 项（services/equipment_service.gd:4）。
- 背包/图鉴/辉光读取品质均 clamp 到表大小，无越界；红粉辉光材质：`RED_GLOW/PINK_GLOW`（legacy_inventory.gd:3-4,230；legacy_actor.gd:211）。

### 3.2 各界面品质分支核对（已通过）
- 背包 `legacy_inventory.gd:221`：q4/q5/q6/q7 出辉光，q7 红、q6 粉，其余 null。
- 镶嵌 `legacy_inlay.gd:288`、精炼 `legacy_refine.gd:332`、强化 `legacy_strengthen.gd:276`：徽章覆盖 q4-q7。
- 结算弹窗 `legacy_settlement.gd:380-384`：quality>=6 上色，q7 红/q6 粉，辉光材质区分。
- 图鉴 `legacy_equipment_wiki.gd:29-30,153-154`：品质色与套装色 q7 红/q6 粉。
- 战力 `legacy_hero_power.gd`：HP 战力口径随分支成长（分叉已核对，见 §1.3）。
- 连战海报文案 `legacy_god_fight.gd:112`：与 `DROP_PERCENTAGES=[15,10,35,15,20,5]`、`SINGLE_DROP_PERCENTAGES=[15,8,36,15,21,5]` 一致（mode0=单人 SINGLE，其余=多首领 DROP），无旧"金装20%/红装5%/×1.15"残留文案。
- 抽卡 `lottery_rules.gd`、商店 `legacy_store.gd`、礼包 `legacy_first_gift.gd`/`legacy_relic_gift.gd`：路径已扫描；礼包辉光仅 q4/q5（低风险，见 §5-R4）。

### 3.3 表读取位置兼容性（已通过）
- 表2 装备、表4 怪物、表13 套装、表17 掉落池、表21 件组、表5 效果：读取均按运行时行号/行集合遍历，未发现硬编码静态行数（1523/1707/2218/44/88/144/408 等）写死在 UI/服务层；规则层的 1523/1707/44/88 为扩展基线常量（见 §5-R2 风险说明）。
- 套装链接 `values[30]` 读取（图鉴/战力/套装效果/扩展规则）均判断 `[0]==13` 且 `[1]>=0`，新增套装链接可解析。

### 3.4 职业口径：两快照对照与残留扫描

**基线快照（F）——旧实现残留（已被 C 候选取代，留存作历史证据）**
- `boss_rush_rules.gd:182`：`if chosen in [5,6,7] and int(row.values[8]) != role: continue`——绿/粉/红套装件与红装按当前职业硬过滤。
- `lottery_rules.gd:29-31`：抽卡池 `_pool` 硬过滤 `values[8]==role`。
- `ground_loot_rules.gd:59`：forced 分支硬过滤本职业；非强制分支本职业 ×3、其余 ×1。
- 旧测试 `test_equipment_expansion_unit.gd:207-220` 断言 "q5/q6/q7 only own role"。

**C 候选快照——实现现状（逐行核对）**
- 连战 `boss_rush_rules.gd:182-206`：移除硬过滤；候选按职业分组，权重本职业 3、其余各 1（总权 6，缺候选职业跳过并在在场职业间归一化）；命中职业内未拥有优先，全拥有回退整组。`category()` 与两张百分比表未改；职业权重仅作用于候选票池，未乘到掉率层。
- 结算 `settlement_rules.gd:110-116`：连战路径传入 `owned`（扫描三容器），开出装备后回写 owned；非连战路径不变。
- 地面 `ground_loot_rules.gd:50-108`：非装备权重原值；装备分流两阶段职业抽选 3:1:1:1，职业内按原权重选件；`equip_total` 非 forced=3×本职业权+跨职业权、forced=本职业权，保持装备 vs 非装备总概率不变；forced 仍只在本职业内抽。
- 抽卡 `lottery_rules.gd:29-78,105-116,141-162`：池含全部职业；装备预算按本职业装备计数（保持原装备/非装备份额）；两阶段职业 3:1:1:1，职业内均匀；`valid_result` 校验与新池口径一致。
- 测试：`test_boss_rush_drop_acceptance.gd` 36/0（分布、去重、等级窗口、owned 边界、结算回写、文案对账）；`test_equipment_expansion_unit.gd:225-226` 旧断言已改为本职业份额 ≈1/2（0.35–0.65 区间）。

**概率三条口径核对（用户补充）**
- (a) 品质/类别概率未被改动：`category()` 仍走 DROP_PERCENTAGES/SINGLE_DROP_PERCENTAGES，职业抽签不参与类别/总掉率。
- (b) 条件职业分布：连战实现为 1/2 + 1/6×3；地面/抽卡同模式，但适用范围见 B2。
- (c) 权重未乘到掉率：三处权重均只在候选票池/职业抽签内使用；装备 vs 非装备份额由 equip_total/budget 口径保持原值。

**残留扫描（C 候选，正常侧）**
- `boss_rush`/`ground_loot`/`lottery` 候选池内已无 `values[8] == role` 硬过滤；`lottery_rules.gd:39` 的 `== role` 仅用于 `_own_equip_count` 预算计数，不是过滤。
- `legacy_equipment_wiki.gd:49` 的 `== profile.hero` 是图鉴文字颜色（本职业棕色/其余红色），属展示层，非掉落过滤。

---

## 4. 单测全量复跑

### 4.1 基线快照（F）执行方式
- 测试工程：F 副本源码 + 临时挂载 build 资产（F 副本 assets 仅含 tables.bin/spawn_runtime.bin，美术与场景 .bin 已裁剪；审计期间在临时工程复跑，审计结束后已清理，F 副本源码未被改动）。
- 每脚本独立 headless 进程，XDG_DATA_HOME 隔离；记录退出码、passed/failed、耗时。明细：`test_summary.tsv`；日志：`normal_tests.log`、`easy_tests.log`。

### 4.2 基线快照结果（全部通过）
**正常分支（13 脚本，970 passed / 0 failed / 0 超时）**

| 脚本 | exit | passed | failed |
| --- | --- | --- | --- |
| test_all_scenes_runtime.gd | 0 | 11 | 0 |
| test_arena_integration.gd | 0 | 123 | 0 |
| test_bulk_scenes.gd | 0 | 21 | 0 |
| test_equipment_expansion_unit.gd | 0 | 65 | 0 |
| test_gate_unit.gd | 0 | 217 | 0 |
| test_level_uncap_integration.gd | 0 | 25 | 0 |
| test_level_uncap_unit.gd | 0 | 53 | 0 |
| test_normal_hero_level_stats_unit.gd | 0 | 240 | 0 |
| test_soul_fragment_drop_integration.gd | 0 | 27 | 0 |
| test_soul_fragment_drop_unit.gd | 0 | 46 | 0 |
| test_soul_upgrade_hold_integration.gd | 0 | 70 | 0 |
| test_soul_upgrade_hold_unit.gd | 0 | 18 | 0 |
| test_spawn_wave_chain_integration.gd | 0 | 54 | 0 |

**低难度分支（16 脚本，1224 passed / 0 failed / 0 超时）**

| 脚本 | exit | passed | failed |
| --- | --- | --- | --- |
| test_all_scenes_runtime.gd | 0 | 11 | 0 |
| test_arena_integration.gd | 0 | 123 | 0 |
| test_bulk_scenes.gd | 0 | 21 | 0 |
| test_easy_boost_integration.gd | 0 | 83 | 0 |
| test_easy_boost_unit.gd | 0 | 88 | 0 |
| test_equipment_expansion_unit.gd | 0 | 65 | 0 |
| test_gate_unit.gd | 0 | 217 | 0 |
| test_hero_level_stats_integration.gd | 0 | 26 | 0 |
| test_hero_level_stats_unit.gd | 0 | 217 | 0 |
| test_level_uncap_integration.gd | 0 | 25 | 0 |
| test_level_uncap_unit.gd | 0 | 53 | 0 |
| test_soul_fragment_drop_integration.gd | 0 | 27 | 0 |
| test_soul_fragment_drop_unit.gd | 0 | 46 | 0 |
| test_soul_upgrade_hold_integration.gd | 0 | 150 | 0 |
| test_soul_upgrade_hold_unit.gd | 0 | 18 | 0 |
| test_spawn_wave_chain_integration.gd | 0 | 54 | 0 |

### 4.3 日志噪声判定（非本轮回归）
- 噪声来源：`legacy_library.gd:454/472` 帧命令越界、`legacy_map.gd:41` get_size null、`legacy_sprite_art.gd:39` 模块恢复；集中在 arena/bulk/wave/boost 等需构造场景节点的集成测试。
- 判定依据：基线 02_测试报告.md §6.1/§7 已记录 headless 缺美术媒体时同类 `get_size on null` 噪声；C 候选复跑中，`test_hero_level_stats_integration.gd` 低难度 5 项失败（21/5）已在基线低难度快照同环境复现（/tmp 基线复跑 5 项相同失败），属环境/素材缺口，非本轮代码回归。
- NO_SUMMARY 脚本（level_uncap_integration、soul_upgrade_hold_integration、easy_boost_integration）：因预加载字体/图片在裁剪工程缺失导致解析/场景构造中断，无 passed/failed 汇总；基线同类脚本同现象。
- 限制：画面渲染、动画、音频未在 headless 验证，需完整资源工程或真机回归。

### 4.4 C 候选快照复跑结果（test_summary_C.tsv / normal_tests_C.log / easy_tests_C.log）

**正常（15 脚本，911 passed / 0 failed / 1 解析阻塞 / 2 基线噪声）**

| 脚本 | exit | passed | failed | 状态 |
| --- | --- | --- | --- | --- |
| test_all_scenes_runtime.gd | 0 | 11 | 0 | PASS |
| test_arena_integration.gd | 0 | 123 | 0 | PASS |
| test_boss_rush_drop_acceptance.gd | 0 | 36 | 0 | PASS |
| test_bulk_scenes.gd | 0 | 21 | 0 | PASS |
| test_equipment_expansion_unit.gd | 0 | 65 | 0 | PASS |
| test_gate_unit.gd | 0 | 217 | 0 | PASS |
| test_ground_lottery_drop_unit.gd | 1 | - | - | **B1 解析阻塞** |
| test_level_uncap_integration.gd | 0 | - | - | 基线噪声 NO_SUMMARY |
| test_level_uncap_unit.gd | 0 | 53 | 0 | PASS |
| test_normal_hero_level_stats_unit.gd | 0 | 240 | 0 | PASS |
| test_soul_fragment_drop_integration.gd | 0 | 27 | 0 | PASS |
| test_soul_fragment_drop_unit.gd | 0 | 46 | 0 | PASS |
| test_soul_upgrade_hold_integration.gd | 0 | - | - | 基线噪声 NO_SUMMARY |
| test_soul_upgrade_hold_unit.gd | 0 | 18 | 0 | PASS |
| test_spawn_wave_chain_integration.gd | 0 | 54 | 0 | PASS |

**低难度（18 脚本，976 passed / 5 failed（基线复现）/ 1 解析阻塞 / 3 基线噪声）**

| 脚本 | exit | passed | failed | 状态 |
| --- | --- | --- | --- | --- |
| test_all_scenes_runtime.gd | 0 | 11 | 0 | PASS |
| test_arena_integration.gd | 0 | 123 | 0 | PASS |
| test_boss_rush_drop_acceptance.gd | 0 | 36 | 0 | PASS |
| test_bulk_scenes.gd | 0 | 21 | 0 | PASS |
| test_easy_boost_integration.gd | 0 | - | - | 基线噪声 NO_SUMMARY |
| test_easy_boost_unit.gd | 0 | 88 | 0 | PASS |
| test_equipment_expansion_unit.gd | 0 | 65 | 0 | PASS |
| test_gate_unit.gd | 0 | 217 | 0 | PASS |
| test_ground_lottery_drop_unit.gd | 1 | - | - | **B1 解析阻塞** |
| test_hero_level_stats_integration.gd | 1 | 21 | 5 | 基线复现失败（非回归） |
| test_hero_level_stats_unit.gd | 0 | 217 | 0 | PASS |
| test_level_uncap_integration.gd | 0 | - | - | 基线噪声 NO_SUMMARY |
| test_level_uncap_unit.gd | 0 | 53 | 0 | PASS |
| test_soul_fragment_drop_integration.gd | 0 | 27 | 0 | PASS |
| test_soul_fragment_drop_unit.gd | 0 | 46 | 0 | PASS |
| test_soul_upgrade_hold_integration.gd | 0 | - | - | 基线噪声 NO_SUMMARY |
| test_soul_upgrade_hold_unit.gd | 0 | 18 | 0 | PASS |
| test_spawn_wave_chain_integration.gd | 0 | 54 | 0 | PASS |

### 4.5 测试自证缺口（建议，详见 fixes_suggested.md §4）
- 连战/扩展单元测试断言均验真行为（表行数/副本链接/属性倍率/套装控制/池构成/掉落/幂等/分布/去重/回写），非自桩；但 `test_ground_lottery_drop_unit.gd` 因 B1 解析失败，地面与抽卡新逻辑无断言覆盖。
- 未覆盖：UI 品质色与辉光渲染、新红粉装实例存档往返、普通关卡全路径掉落、低难度×20 与正常线性成长的跨分支对照。
- 低难度 ×20/×10 由 easy_boost 系列覆盖；正常线性成长由 normal_hero_level_stats 覆盖；保持分支覆盖边界标注。

---

## 5. 阻塞 / 风险 / 待确认清单

### 5.1 阻塞项（合并前必须完成）

- **B1** 新测试脚本解析失败（双分支）：`test_ground_lottery_drop_unit.gd:125` `var pool_count: int = lib.tables[17].rows.size()`，Godot 4.7 无法对 Variant RHS 做显式类型推断，报 `Cannot infer the type of "pool_count"`，脚本加载失败、地面/抽卡新逻辑零断言。修复方向（分派 C，F 不改源码）：去掉显式类型标注改为 `var pool_count = ...`，或用 `int(...)` 包裹 RHS；修复后两分支复跑该脚本并核对分布/装备份额断言。
- **B2** 未明确授权路径的职业放开（待确认后定夺回退或保留）：
  - 普通地面掉落 `ground_loot_rules.gd:50-108`：原实现为单池加权（本职业 ×3），C 候选改为非装备/装备分流 + 两阶段职业抽选；边际装备/非装备概率经 equip_total 口径保持，但选择结构属重写，且普通怪掉落不在连战口径的明确授权范围内。
  - 抽卡 `lottery_rules.gd:29-78`：原实现池内仅本职业装备，C 候选放开为全职业 + 3:1:1:1；00 共识 §5-2、R3/R10 明确"抽卡是否含红装/跨职业"为产品待拍板项。
  - 处置：确认前按硬约束回退这两处到基线实现（或在候选中标注为未生效实验代码）；确认保留后补分布与装备份额断言。

### 5.2 风险项（建议合并前/近期处理）
- **R1** 低难度侧 3 个新规则及 18 测试脚本、1 着色器缺 .uid；两分支 tscn/tres 缺 .uid。建议 `--import` 生成并提交。
- **R2** `red_equipment_rules.gd:13` 幂等守卫强依赖表2 行数恰为 1707，基线偏离时红装静默不生成；`red_equipment_rules.gd:15` 硬编码 44 套、`equipment_expansion_rules.gd:172-173` 按位置推算新套号，耦合较强。建议改为按标记反查/加告警。
- **R3** 测试自证缺口：UI 渲染、新红粉装存档往返、全路径掉落缺覆盖；B1 修复前地面/抽卡路径无断言。
- **R4** 礼包/遗物赠品辉光仅 q4/q5，若未来出 q6/q7 缺专属辉光（当前赠品配置不含红粉装）。

### 5.3 必须改但应等待确认（硬约束第 5 条，单列；F 不代为决策）

| 编号 | 待确认点 | 当前候选状态 | 证据 |
| --- | --- | --- | --- |
| P1 | 普通怪物地面掉落是否按 1/2+1/6×3 放开跨职业 | 已改为放开（两阶段加权） | ground_loot_rules.gd:50-108；01 改造说明 §5.2 仅明确连战口径 |
| P2 | 抽卡池是否放开跨职业；10 连保底是否计入红装/跨职业装备 | 已放开跨职业；保底装备计数按本职业数 | lottery_rules.gd:29-78,105-116；00 共识 §5-2、R3/R10 |
| P3 | forced 定向保底池（combat_arena.gd:1460 force_id）是否保留本职业保证 | 保留本职业保证 | ground_loot_rules.gd:81 forced 分支 |
| P4 | q3/q4 金橙散件是否纳入职业加权 | 连战 [3,4,5,6,7] 统一参与两阶段抽选 | boss_rush_rules.gd:182；01 说明 §5.1 原口径为金橙散件仅未拥有去重、不做职业权重 |
| P5 | 第 4 名英雄是否计入套装归属 | 未决，代码按 4 职业口径 | 00 共识 §5-1 |

### 5.4 已通过 / 无需修改
- 共享装备代码双分支哈希一致；品质色名表 8 项齐全；连战池构成与三容器 owned 扫描；掉落百分比文案与常量一致；存档 Schema=1 往返兼容；连战新口径可运行断言通过；C 候选未发现非装备既有逻辑（金币/经验/碎片倍率/存档校验）被顺手修改。

---

## 6. 给 Organizer 的合并检查单

1. **B1 修复验收**：`test_ground_lottery_drop_unit.gd` 双分支可加载、断言通过；覆盖地面/抽卡的装备份额不漂移与条件职业分布 ≈1/2+1/6×3。
2. **B2 口径确认**：地面掉落、抽卡两处路径是否纳入新职业口径，由产品/需求明确；确认前回退基线实现；forced 保底池、金橙散件、第 4 英雄三项（P3–P5）一并在文档定调。
3. **连战口径验收（已实现，待回归）**：当前职业 1/2、其余 1/6×3；职业内未拥有优先；品质/类别概率与总掉率不变；权重不进掉率；大样本分布断言与未拥有优先/集齐回退断言通过（acceptance 36/0）。
4. **.uid 入库**：两分支 `--import` 后提交全部 .uid 侧车；grep 确认无 uid:// 悬空引用。
5. **红装扩展健壮性**：去除 1707 精确行数隐式依赖，改幂等标记判断 + 告警；新套号按 green_source/pink_source 反查。
6. **存档测试沉淀**：把 audit_save_compat 类检查（旧档缺字段回填、红粉行号放行、往返 uid/id 保持）固化为正式单测；C 候选合并后重跑一次存档往返；补一档真实历史旧档。
7. **UI 回归**：完整资源工程/真机核对背包、图鉴、镶嵌、精炼、强化、结算、礼包中红粉品质颜色与辉光；确认礼包赠品品质范围。
8. **硬约束复核**：逐文件核对合并 diff，确认除装备/明确数值相关改动外，既有战斗/成长/存档/商店逻辑未被重构或顺手修复；未决口径不得以推测实现入库。
9. **文档同步**：在装备系统改造说明/复核共识中记录职业口径（1/2+1/6×3）、各路径适用范围（连战/地面/抽卡/保底）、低难度×20/×10 与正常线性成长的分支边界、headless 测试限制。
10. **回归基线**：合并后两分支重跑 `docs/spawn_rework/tests/` 全量；正常与低难度脚本 0 失败、0 解析阻塞；记录新断言数。
11. **禁止事项复核**：未 commit/push、未改 tables.bin/基线/equip_docs、未启游戏实机；合并检查时确认工作区无临时工程残留混入源码目录。

---

## 7. 环境与限制说明
- F 副本为裁剪快照（assets 仅 compiled/tables.bin、spawn_runtime.bin），本次在临时工程挂载 `/home/user/XYDS_work/build/dsxy_normal`（正常）/`build/dsxy`（低难度）美术与场景资产复跑；复跑脚本与审计脚本保留在 `out/_tools/`，临时工程已在审计后清理，均不属于交付源码。
- 未在本环境执行真机/iOS/Swift 编译；未访问 GitHub Actions。
- 报告中"已通过"均指 headless 规则/数据/校验层与可自动化覆盖路径；画面、动画、音频、真实旧档需完整资源环境复核。
- C 候选副本在审计期间仍有并发写入，本报告统计以本次复跑快照（test_summary_C.tsv 对应时刻）为准；合并前须以最终合入代码重新复跑。
