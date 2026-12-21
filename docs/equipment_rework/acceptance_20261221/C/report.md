# 任务C 验收报告：装备掉落职业条件概率口径修正（BossRush / 普通地面 / forced / 抽卡）

> 分支：正常 `work_03_normal`（feature/original-spawn-system 37c7e06）、低难度 `work_02_easy`（feature/easy-yuanbao-exp20 eb2a3b3）。
> 工作根：`/home/user/XYDS_work/equip_20261221`；仅改动隔离副本 `accept/C/work_03_normal`、`accept/C/work_02_easy`；未改规范基线、未改 `equip_docs`、未改 `tables.bin`，未执行 git commit/push，未启动游戏实机。

## 0. 结论先行

- 口径修正：原实现"装备只掉当前本职业"（BossRush 仅 q5/q6/q7 硬过滤本职业；普通地面 forced 硬过滤本职业、非 forced 本职业 ×3 权重；抽卡池 `_pool` 硬过滤本职业装备），本轮统一改为：**条件于装备（表 2）掉落发生之后**，本职业 **1/2**、其余三职业各 **1/6** 的条件概率抽职业，再在该职业候选内按原规则选件。
- 覆盖三条装备路径：① 斗神连战 `BossRushRules.select_good`；② 普通地面掉落 `GroundLootRules.select_good`（含 forced 与非 forced）；③ 抽卡 `LotteryRules._pool / _pick_lottery / valid_result`。
- 概率口径保持：品质/类别概率常量、合计 100、装备相对非装备/碎片的总掉率**一律不变**；职业权重只作用于"装备内的职业选择"，不乘到掉率上。
- 双分支测试全部跑通：

| 测试脚本 | 正常 `work_03_normal` | 低难度 `work_02_easy` |
|---|---|---|
| `test_boss_rush_drop_acceptance.gd` | **36 passed / 0 failed** | **36 passed / 0 failed** |
| `test_equipment_expansion_unit.gd` | **65 passed / 0 failed** | **65 passed / 0 failed** |
| `test_ground_lottery_drop_unit.gd`（新增） | **15 passed / 0 failed** | **15 passed / 0 failed** |

### 口径修正声明（重要）

- 条件概率，不是先验掉率：1/2 与 1/6×3 只在"已经判定掉落一件装备（表 2）"之后分配职业；不改变任何品质（q3/q4/q5/q6/q7）出现概率、不改变类别（绿/粉/碎片/金/橙/红）概率、不改变装备 vs 非装备（表 1 / 表 14 碎片）的总概率。
- 职业权重 3:1:1:1：本职业权 3、其余各 1，总权 6 ⇒ 本职业 3/6=1/2，其余各 1/6。某职业无候选时跳过，并在在场职业之间归一化。
- 未拥有优先在"职业内"做：先按职业抽签，再在命中职业候选内做未拥有优先（有未拥有只抽未拥有，全拥有才回退该职业随机）；不先做全局未拥有过滤导致"全拥有职业"从职业抽签中消失。
- 非装备类别（碎片 14、表 1 道具）链路完全不动。

## 1. 改动依据 / 证据 / 影响对照

| # | 路径（证据 file:line） | 基线原状 | 本轮改动 | 用户明确要求依据 | 影响边界（保原逻辑） |
|---|---|---|---|---|---|
| 1 | 斗神连战 `domain/boss_rush_rules.gd:171-206` `select_good` | 仅 q5/q6/q7 硬过滤本职业；q3/q4 不过滤；未拥有优先只作用 q5/q6/q7 且为全局过滤 | 全部装备品质 q3/q4/q5/q6/q7 走两阶段：先按在场职业 3:1:1:1 抽职业（缺候选跳过、在场职业归一化），再在该职业候选内做未拥有优先；传给 `GroundLootRules` 的是单一已选职业候选，避免二次加权 | 用户明确"BossRushRules.select_good 所有装备品质 3/4/5/6/7 统一先按在场职业 3:1:1:1 抽职业，再职业内未拥有优先" | `category()` 类别 roll、两套概率合计 100、等级窗口、碎片 14 链路不动；职业权重不乘到掉率 |
| 2 | 普通地面 `domain/ground_loot_rules.gd:47-115` `select_good` | forced：跨职业装备被剔除（只出本职业）；非 forced：本职业件 weight×3，跨职业件 weight×1；各职业权重和不等时并不等价精确 1/2+1/6×3 | 两阶段精确化：非装备（表 1/表 14）权重原样；装备按职业分组，装备总权 `equip_total = Wown`（forced）或 `3*Wown+Wothers`（非 forced），与基线聚合权值一致，P(装备) 不漂移；装备桶内再按 3:1:1:1 抽职业、职业内按原权值选件；forced 不再排除其他职业 | 用户明确"如其它装备掉落路径也存在只过滤本职业逻辑，一并改为该职业概率口径"，forced 正是只过滤本职业路径；裁决第 1 条保留 | 装备 vs 非装备总概率保持原口径；`later` 高等级件(q>=3)排除规则保留；非装备/碎片/later 原逻辑不变；`equip_total=0` 但有装备候选时按在场装备权值归一化兜底 |
| 3 | 抽卡 `domain/lottery_rules.gd`：`_pool:29-31`、`_own_equip_count:36-41`、`_pick_lottery:42-83`、`draw:84-122`、`valid_result:123-168` | `_pool` 表 2 装备按 `values[8]==role` 硬过滤本职业；表 1 道具保留 | `_pool` 放开全职业装备；抽取先保持原装备 vs 道具总概率/总预算（预算初始=原本职业装备数），再以 1/2,1/6,1/6,1/6 条件概率分配职业，职业内按原均匀规则抽；无放回；`valid_result` 镜像同一套预算/职业合法性，兼容旧记录与跨职业装备 | 用户明确"LotteryRules 抽卡池属其它只过滤本职业路径，按同一口径修正"；裁决第 2 条保留并要求跨调用维护装备预算 | 装备 vs 道具总概率与无放回语义不变；成员/数量/uid/库存校验保留；预算在每个 pool 内跨多次抽取扣减，每抽中一件装备（无论职业）扣 1，道具数取当前剩余 |
| 4 | 结算路径 `domain/settlement_rules.gd:110-116` | boss_rush 分支调用 `select_good` 未传 `owned`（基线漏传） | boss_rush 分支 `owned = owned_item_ids(state)` 传入 `select_good`；同批抽中表 2 件回写 `owned` 去重；非 boss_rush 分支保持原 `GroundLootRules` 调用不变 | 用户明确"保留 settlement 传入 owned 与同批回写（未拥有优先交接的结算路径漏传修复）" | 非连战结算链路未改；不引入额外容错 |

## 2. 斗神连战（BossRush）实现细节

位置 `domain/boss_rush_rules.gd:171-206`。

- 类别判定 `chosen = category(roll)`（`:173`），与基线一致；`chosen==14` 只收碎片链接（`:176-177`），其余表 2 行按品质过滤（`:178-181`）。
- 两阶段职业抽选（`:182-205`）：
  - `by_role` 按装备职业分组（`:185-189`）；
  - 本职业 `w=3`、其余 `w=1`（`:193-196`），`ticket` 在权重上累加命中 `picked_role`（`:197-201`）；
  - 命中职业候选 `role_candidates`（`:202`）；职业内未拥有优先：`unowned` 非空则用未拥有，否则回退整组（`:203-205`）。
- 传给地面选择器：`GroundLootRules.select_good(library, {"links": candidates}, role, false, random)`（`:206`），候选为单一已选职业，地面内不会再次改变职业分布。
- 测试 C 段：4 职业各 20000 次抽样，条件于装备掉落，本职业占比落在 0.42–0.58，其余三职业各落在 0.10–0.24，符合 1/2+1/6×3；单职业可用池按在场职业归一化，不抽到不存在职业。

## 3. 普通地面掉落（GroundLootRules，含 forced / 非 forced）实现细节

位置 `domain/ground_loot_rules.gd:47-115`。

### 3.1 权值与总概率口径（与基线聚合一致）

- 非装备（表 1 / 表 14）：`non_equip` / `non_equip_total`，权重取 `values[8]`（表 14）或 `values[3]`（表 1），原样保留（`:71-76`）。
- 装备（表 2）：按职业存入 `equip_by_role`，累计 `equip_own_total`（本职业权值和 `Wown`）与 `equip_others_total`（跨职业权值和 `Wothers`）（`:60-70`）。
- 装备总权（`:77-78`）：
  - forced：`equip_total = Wown`（基线 forced 仅本职业有效权值）；
  - 非 forced：`equip_total = 3*Wown + Wothers`（基线非 forced 本职业 ×3、跨职业 ×1 的聚合权值）。
- `grand_total = non_equip_total + equip_total`（`:84`）；先按总权决定装备 vs 非装备（`:87-93`），装备总概率不因职业重分配而漂移。
- 兜底：`equip_total<=0` 且确有装备候选时，按在场装备权值和归一化（`:79-83`）。

### 3.2 装备桶内两阶段职业抽选

- `role_keys` 分组（`:95`）；本职业 `w=3`、其余 `w=1`（`:98-101`）；`ticket2` 命中 `picked_role`（`:102-106`）。
- 职业内按原权值选件：`role_entries` 权值和 `role_base`，`ticket3` 命中具体装备（`:107-114`）。
- forced 放开跨职业：基线 `forced and values[8]!=role` 的剔除条件已移除；forced 仍保持原 `Wown` 装备总概率口径。

### 3.3 测试断言（`test_ground_lottery_drop_unit.gd` A 段）

- (a) 池总权重与装备总掉率不变：构造池按 `3*Wown+Wothers` 解析期望装备占比，20000 次抽样与分析值偏差 ≤3%；forced 按 `Wown` 口径核对。
- (b) 条件职业分布：条件于选中装备，本职业 ~1/2（0.42–0.58），其余各 ~1/6（0.10–0.24）；覆盖全部真实地面池（表 17，含 9 个职业权重不等的池）与单职业池归一化；跨池抽样不抽到该池不存在的职业。
- (c) forced 不再只出本职业：样本中跨职业装备 >0；装备总概率仍保持原 `Wown` 口径（≤3%）。

## 4. 抽卡（LotteryRules）实现细节

### 4.1 池候选与预算

- `_pool`（`:29-31`）：返回表 1 + 表 2 全量链接，不再按本职业过滤表 2；`role` 形参保留以兼容调用点。
- `_own_equip_count`（`:36-41`）：统计池中本职业表 2 件数，作为装备预算初始值（与基线旧池装备数量口径一致）。
- `_pick_lottery`（`:42-83`）：
  - 表 2 按职业入 `equip_by_role`，表 1 入 `non_equip`（`:46-53`）；
  - `item_total = non_equip.size()`（道具取当前剩余）；`equip_total = budget["equip"]`（`:54-55`）；预算为 0 且确有装备候选时按全量装备数兜底（`:56-57`）；
  - `grand_total = item_total + equip_total`（`:58`），先按总概率决定装备 vs 道具；
  - 道具：从剩余 `non_equip` 均匀取一件并 `pool.erase`（`:61-65`）；
  - 装备：3:1:1:1 抽职业（`:66-77`），职业内均匀取一件（`:78-80`），`pool.erase` 无放回（`:81`），**预算 `equip` 扣 1（无论抽到哪个职业）**（`:82`）。
- `draw`（`:84-122`）：rare/normal 池分别初始化预算（`:108-109`）；按 `count` 连抽，预算跨调用维护；奖励 uid、`PurchaseService.grant`、`lottery_result` 回写保持基线逻辑。

### 4.2 valid_result 兼容与校验

- `valid_result`（`:123-168`）：镜像 `_pool` 全职业池与两套预算（`:142-145`）；逐件在当前池内查找并 `remove_at`（无放回）（`:154-157`）；表 2 奖励若预算已尽则拒绝，再扣减预算（`:160-162`）；uid 去重、库存匹配、name/kind 复核保留（`:163-167`）。
- 兼容旧记录：旧档记录的装备职业即便与当前 `hero` 不同，只要在池内、预算与 uid 合法即通过；不破坏既有存档校验。

### 4.3 测试断言（B 段）

- `_pool` 含全部职业装备（表 2 数量与原行一致，不按本职业过滤）。
- 装备总概率与原口径一致（≤3%）；条件职业分布本职业 ~1/2、其余 ~1/6。
- 10 连预算一致性：多批 10 连，装备占比与旧池口径一致（≤4%）；证明预算跨调用扣减、无放回语义下装备总数/总概率不漂移。
- `draw` count=1 与 count=10 返回 ok，`valid_result` 校验通过（兼容跨职业装备、预算/职业合法）。

## 5. 结算路径 owned 传递（保留项）

位置 `domain/settlement_rules.gd:110-116`。

- `boss_rush = record.get("kind") == BossRushRules.KIND`（`:110`）；`owned = owned_item_ids(state)`（`:111`）。
- boss_rush 分支调用 `BossRushRules.select_good(..., owned)`（`:113`）；非 boss_rush 分支保持原 `GroundLootRules.select_good` 调用（`:113`）。
- 同批抽中表 2 件回写 `owned`（`:116`），供同批后续抽取去重。
- 测试 E 段：静态断言两调用点均传 `owned`；结算 `all` 多箱同批表 2 装备不重复；预填一件本职业套装件后，结算开出的表 2 装备不落在已拥有集合内。

## 6. 未触碰项 / 固定保底 / 剩余风险与待确认

### 6.1 未改动（基线原样，未做顺手修复/重构）

- `owned_item_ids`（`boss_rush_rules.gd:165-170`）：已回退基线原样。上一轮曾加的 `null` 跳过、Dictionary 容器 `.values()` 取值等容错加固**已移除**；相应"null/字典容器不崩"等超范围断言一并移除。
- 品质/类别概率常量、合计 100、等级窗口、碎片倍率、`later` 排除、展示颜色等均保持基线。
- 本轮未做任何与装备掉落无关的重构、顺手修复或推测性改动。

### 6.2 固定保底本职业过滤（不在本次改动范围，保留原语义）

以下为"固定规则保底发本职业适用装备"，非概率装备池，按用户要求保持原样；若产品要求放开跨职业，需单独确认：

- `signin_rules.gd:16`（签到固定奖励）
- `reward_rules.gd:28`（通关固定奖励）
- `quest_rules.gd:64`（任务固定奖励）

### 6.3 预存在环境性失败（基线复现，非本轮引入）

以下在规范基线 `work_03_normal` / `work_02_easy` 上复现同样结果，与本轮改动无关：

- `test_arena_integration`：s4 门控 2 项失败。
- `test_soul_fragment_drop_unit`：validator/JSON 往返 2 项失败。
- `test_level_uncap_unit`：旧档 validator/往返 6 项失败。
- `test_soul_upgrade_hold_integration`：培养入口装配 1 项失败。
- `test_soul_fragment_drop_integration`：脚本 `bind_scene` 越界（out of bounds index 3）后中止；其前面的连战地面池/结算宝箱碎片与非碎片装备断言均 PASS。
- 低难度 `test_easy_boost_unit`：10 项 validator/往返失败；`test_easy_boost_integration` 退出码 1。
- 运行时大量 "Failed to compile depended scripts" 级联自缺失资产 preload，基线绿测时同样存在，忽略。

### 6.4 待确认 / 剩余风险

- 无需要用户新拍板的阻塞项；裁决 5 条均已落地。
- 抽卡 rare 池（表 28）仅装备、无道具，预算与无放回按同一套 `_pick_lottery` 路径处理；若后续产品对稀有池保底另有规则，需单独核对。

## 7. 双分支差异保留核对

| 差异点 | 正常 `work_03_normal` | 低难度 `work_02_easy` | 状态 |
|---|---|---|---|
| 碎片倍率 `SOUL_FRAGMENT_DROP_MULTIPLIER` | 2（`ground_loot_rules.gd:10`） | 5（`ground_loot_rules.gd:6`） | 保留，未被覆盖 |
| 击杀经验 | `GroundLootRules.experience(...)` | `GroundLootRules.kill_experience(...)`（`RewardBoostRules.scale_kill_experience`） | 保留，easy 专属方法在位 |
| `reward_boost_rules.gd` | 无 | 有（低难度专属） | 保留 |
| 英雄成长常量 | 表线性 | +20/+5/HP÷50（`combat_rules.gd:3-5`） | 保留 |
| 斗魂长按节奏 | 0.05/50ms | 0.01/10ms | 保留（未触碰） |

- 共享源码 `boss_rush_rules.gd` / `settlement_rules.gd` / `lottery_rules.gd` 双分支逐字节一致；`ground_loot_rules.gd` 两分支差异仅为倍率（2 vs 5）与 easy 专属 `kill_experience` 方法。

## 8. 改动文件清单

### 正常 `accept/C/work_03_normal`

- `domain/boss_rush_rules.gd`：全品质两阶段职业抽选 + 职业内未拥有优先；`owned_item_ids` 回退基线原样。
- `domain/settlement_rules.gd`：结算路径传入 `owned`、同批回写去重。
- `domain/ground_loot_rules.gd`：地面/forced 两阶段精确口径；装备总权保持原聚合口径。
- `domain/lottery_rules.gd`：抽卡池放开全职业；跨调用装备预算；无放回；`valid_result` 兼容跨职业装备。
- `docs/spawn_rework/tests/test_equipment_expansion_unit.gd`：职业断言由"只掉本职业"改为"本职业占比 ~1/2"。
- `docs/spawn_rework/tests/test_boss_rush_drop_acceptance.gd`（新增）：BossRush 全套验收断言。
- `docs/spawn_rework/tests/test_ground_lottery_drop_unit.gd`（新增）：地面/forced/抽卡概率与预算断言。

### 低难度 `accept/C/work_02_easy`

- 同上 7 个文件；共享源码与正常分支逐字节一致，地面仅保留 easy 专属倍率 5 与 `kill_experience`。

## 9. 测试命令与通过数

Godot：`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`

```bash
# 正常分支
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/C/work_03_normal \
  -s res://docs/spawn_rework/tests/test_boss_rush_drop_acceptance.gd --quit
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/C/work_03_normal \
  -s res://docs/spawn_rework/tests/test_equipment_expansion_unit.gd --quit
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/C/work_03_normal \
  -s res://docs/spawn_rework/tests/test_ground_lottery_drop_unit.gd --quit

# 低难度分支
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/C/work_02_easy \
  -s res://docs/spawn_rework/tests/test_boss_rush_drop_acceptance.gd --quit
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/C/work_02_easy \
  -s res://docs/spawn_rework/tests/test_equipment_expansion_unit.gd --quit
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/C/work_02_easy \
  -s res://docs/spawn_rework/tests/test_ground_lottery_drop_unit.gd --quit
```

| 测试脚本 | 正常分支 | 低难度分支 |
|---|---|---|
| `test_boss_rush_drop_acceptance.gd` | **36 passed / 0 failed** | **36 passed / 0 failed** |
| `test_equipment_expansion_unit.gd` | **65 passed / 0 failed** | **65 passed / 0 failed** |
| `test_ground_lottery_drop_unit.gd` | **15 passed / 0 failed** | **15 passed / 0 failed** |

## 10. 交付物

- `accept/C/out/report.md`（本文件）
- `accept/C/out/patch_normal.diff`（基线 `work_03_normal` ↔ 副本，`diff -ruN --exclude=.godot --exclude=.git`）
- `accept/C/out/patch_easy.diff`（基线 `work_02_easy` ↔ 副本，同命令）
- `accept/C/out/changed_files.txt`（改动文件清单）
- `accept/C/out/test_commands.txt`（测试命令与通过数）
