# 跨线程讨论第 1 轮 · B 线程质证意见（只读，未改源码）

- 仓库：`/home/user/XYDS_work/final/DSWS_01_源代码`（`feature/easy-yuanbao-exp20`，HEAD `ceb9e0a`）
- 对照报告：`A_data_audit.md`（数据）、`C_runtime_repro.md`（运行时复现）、`D_tower_audit.md`（塔专项）、本线程 `B_runtime_code_audit.md`
- 约束：仅只读代码核对与静态/headless 探针结论引用；未改源码、未 commit/push、未启动游戏、未触发构建。
- 对账口径：三路一致的硬锁量 = 主线 536 + 塔 367 = **903** 只（A §2.2 / C §1 / D §6.1 闭合）。

---

## 1. 对"根因 = Round10 owner gate + Round12 owner-blocked 排除"的质证

### 1.1 共识部分（三路一致，代码可证）

1. 代码对所有章节同一套 `SpawnGate`，无章节 if 分支；章节差异来自数据结构（A §2.1、D §6.2）：前两章普通房以单 CF 为主（owner 必然命中 hero raw19），第 3 章后与塔房为多 CF，一场仅 1 个 CF 命中 raw19。
2. owner 早退在几何判定之前（`spawn_gate.gd:413-414`），不匹配 CF 不置触发位，其子怪在 `_enemy_should_show` 父级判定处恒隐（`spawn_gate.gd:487-495`）。
3. R12 把这些子怪排除出 `remaining` 与首领登记（`combat_arena.gd:398-405, 548-556, 676, 1936-1937`；`save_validator.gd:393, 403-404`），owner 链清完即 `remaining=0` 提前 cleared（`combat_arena.gd:789-792`）。
4. 塔 27/27 层多 CF、mode5=0、可达集合 wave2plus=0（D §1、§7），与"只有第一波"吻合。

### 1.2 质证点一：owner gate 的原版证据是否足够？——**不足，不能当成已证实原版规则**

代码事实：
- 代码默认 `CF_HERO_OWNER_GATE_DEFAULT := true`（`spawn_gate.gd:41`），全仓生产代码无调用方关闭它（grep 仅测试与 `create()` fail-open L152-153）。
- 但 r8-1 数据契约 `defaults.cf_hero_owner_gate=false`、`cf_hero_rec19_source=runtime_unknown`（A §7.2、C §8）；归属门是 Round10 新增，Round8 基线无此逻辑。
- 归属比对值 hero raw19 的语义未闭环：A §7.4 已标注"hero raw 长度 20，19 为末槽，r8 字段清单不含 [19]，语义为反推"；原始 `.so` 中 attr19 写者未找到（仅 3 个只读点，hook 0xab3407 / 0x9b9a8a 未闭环，C §9.1、D §8.2 H1）。
- Round10 取证来自单点二进制 + 32 房/64 只设备观测；无原版运行时轨迹、原版实机录像或原版存档行为对照（A §7.3 H1/H2、D §8.2）。

结论：**"非 owner CF 永不触发"目前是移植层裁决，不是已证实原版语义**。H5（本线程 B 报告）维持：owner gate 忠实性需原版对照闭环；在闭环前，默认关回旁路是与 r8-1 数据契约一致的保守方向。

### 1.3 质证点二：非 owner 组是否可能"原版本就不出现"？两种解释与反证

**解释 A（装饰/他方阵营组，原版即隐藏）**：多 CF 房里不命中 raw19 的组是场景装饰或他方阵营，原版本就不参战；原版清房规则同样不统计它们。若如此，R12 排除是忠实取舍，后期/塔"漏刷"是原版原貌，不是移植 bug。

**解释 B（并行可触发组，被归属门误压）**：多 CF 各组是并行波次/分区战斗，原版按各自几何框/击杀链触发，归属门是过度解读。

代码与数据形态倾向 B 的线索（均为间接证据，非定论）：
- 非 owner CF 自带几何框、`rec15` 触发口径、子怪挂接、kind44 出口槽，authored 形态与 owner CF 无差别（A §2.3、D §4.2）；纯装饰组通常不挂战斗子怪与出口槽。
- 被压怪以 mode1（纯父 CF 门，零几何）为主（A §4.2：阻塞 m1 352/塔）；mode1 组在原版若要隐藏，不需要给整组配父 CF 门。
- 塔 27 个出口全部挂在非 owner CF 槽位（D §4.5、§7）：装饰组不应独占通关出口。
- 反证缺口：A §7.3 H3/H4、D §8.2 H3 均未排除"他方阵营组"；raw19 也可能是出生/绑定 CF 或编辑器残留字段（H2）。

**若解释 A 成立，为何用户仍反馈后期章/塔"漏刷 + 提前过关"？** 代码上有两条不依赖归属门也会导致"提前过关"的独立路径，需在对照中一并排查：
- 清房计数的名字前缀条件：`counts_for_clear = (not clear_excluded) and (boss_actor or 机器名以 "e" 开头)`（`combat_arena.gd:555`；`stage_rules.gd:119-120` `regular_enemy` 同口径）。非 boss、机器名不以 "e" 开头的普通怪，即使未被门控排除也不计 `remaining`。
- legacy 倍率槽出怪：`_spawn_total = slots.size()*amount`，`remaining += _spawn_total`（`combat_arena.gd:368-376`）；槽内怪由 `_advance_spawns` 按 `spawn_due` 补出，与门控无关。
- 即："提前过关"可能同时来自 ①归属门压制 + R12 排除；②名字前缀漏计；③legacy 槽位未补出。三者需探针分离，不能只归因 owner gate。

### 1.4 逐项排查：除 owner gate 外，还有哪些代码路径会造成"该刷不刷"

| # | 嫌疑路径 | 代码证据 | 触发条件 | 现状判断 |
|---|---|---|---|---|
| O1 | mode2 父触发 + 自身框入框，一次性闩 | `spawn_gate.gd:500-502, 436-437, 444-445`；`mode2_rehide_on_leave=false` 默认 | 英雄走位进不到自身 2D 框 → 不显；闩后离框不重隐 | 几何可达性未静态覆盖（C §4.2 条件门未证实）；非归属门缺陷 |
| O2 | mode3 目标不在 HP 表 → fail-closed 隐藏 | `spawn_gate.gd:509-510` | 目标 actor 未入 fighters 表（波次顺序/数据悬空） | 低概率；需时序探针确认目标何时入表 |
| O3 | dual 父怪死亡才触发 | `spawn_gate.gd:489-491` | 父怪被排除/隐藏且永不死亡 → dual 子怪不显 | 与 R12 排除联动；撤销排除后应一并恢复 |
| O4 | 无父级/非 real_cf/非 dual 孤儿怪 fail-closed | `spawn_gate.gd:492-493` | 数据挂接缺失（raw16 为空） | 仅 hidden orphan 应恒隐；需核对是否有非 orphan 孤儿被误压 |
| O5 | entry grace 96px 挂起全部 CF 触发 | `spawn_gate.gd:404-406, 246-249`；`combat_arena.gd:429-431` | 英雄进房后走位不足 96px，owner/非 owner CF 一律不 armed；窄房/碰撞约束下可能永不达标 | 对所有房同等生效，非章节差异；建议 P7 探针 |
| O6 | rec15=1 相机矩形相交 | `spawn_gate.gd:419-420, 639-647`；视口/zoom 喂数 `main.gd:176, 411` | 视口/zoom/黑边计算偏差 → 相机门 CF 永不相交 | 静态扫点近似，宽屏边界未实测（D §8.3 P2） |
| O7 | `applies()` 误分类导致门控不建 | `spawn_gate.gd:93-107`：flags≠4 / spawn_options / special kind / boss_rush / trial / training / prologue/ending / find_scene 空 | 普通房被归入试练/训练/序章/结尾，或 runtime 缺场景行 | 本轮 226 场 flags 均为 4；s318 ENDING 为数据级行、运行时不建门控（B 报告 §2.1） |
| O8 | 名字前缀漏计清房 | `combat_arena.gd:555`；`stage_rules.gd:119-120` | 非 boss 且机器名不以 "e" 开头 → 不计 `remaining` | 独立于归属门；需探针统计未计入怪的机器名分布 |
| O9 | 快照恢复只补一步 evaluate | `combat_arena.gd:1967-1970`；`restore_state` `spawn_gate.gd:548-609` | 恢复时链式波次/闩状态若陈旧，单步评估可能未补显 | 塔层接力未模拟（C §9.5、D §8.3 P5） |
| O10 | mode1 零几何整组同帧，父不触发则全隐 | `spawn_gate.gd:497-499` | 父 CF 被归属门/几何门压住 | 归属门联动；撤销门控后回到几何判定 |

小结：除 owner gate 外，**O5（entry grace）、O6（相机矩形）、O8（名字前缀漏计）、O9（恢复单步）** 是应在统一方案后单独复测的候选缺陷；O1/O2/O3/O4/O10 多为门控联动或几何条件，撤销归属门后随父级恢复。

---

## 2. 倒计时 / 特殊模式路径代码核查（不能简单归为"不归门控管"）

### 2.1 机制总览（代码定位）

| 模式 | 场景 | 门控 | 生成/结算代码 |
|---|---|---|---|
| 招财 money | s287–291（表 45） | 不建（`applies` L97-98） | 房间直出怪；`_money_wave` 补发；`money_ticks` 倒计时 |
| 仙魔战/避敌/双鬼 god_fight | s224/227/230/233–242/274/277–280/320/323–326（表 33/34） | 不建 | 房间直出 Boss；`god_fight_ticks` 倒计时；跨房链 |
| 斗神连战 boss_rush | s239 | 不建 | `BossRushRules.room()` 过滤原 type4，按 `rounds[round]` 注入 Boss |

三路共识：这些场景与 226 场门控清单零重叠（A §6.3、C §2、D §6.3）。但"不走归属门"不等于"无独立漏刷/提前过关缺陷"，以下按模式列出代码层候选问题。

### 2.2 招财 money（s287–291）

机制：
- 加载：房间直出怪；`counts_for_clear` 为真的怪进 `_money_wave`（`combat_arena.gd:406`）。
- 补发：`money_ticks>0 && remaining==0 && !hero.dead && !_money_wave.is_empty()` → `_respawn_money_wave()`（`combat_arena.gd:793-794`）。
- 补发实现：清掉死亡且可计数的 fighters（`685-689`），整组重放 `_money_wave`，每只 `remaining += 1`（`690-692`）。
- 超时：`money_ticks` 归 0 → `victory_ticks`、`cleared=true`、刷新出口、`room_cleared`（`700-709`）；之后 `money_ticks==0` 提前 return（`710-714`）。

候选缺陷（代码层，未运行证实）：
- **M1 补发清单不泄空**：`_money_wave` 不 drain，每波补发都整组重放；若清单内混入已死亡但不可计数怪（见 O8 名字前缀）， fighters 列表与 `remaining` 账可能漂移。需核对补发前后 fighters 数 / remaining 账是否闭合。
- **M2 清单为空则不补发**：初始直出怪若都因名字前缀/首领规则未进 `_money_wave`，击杀后无补发；且 `money_ticks>0` 时 L789 普通清房被跳过，玩家只能等超时。
- **M3 超时即胜**：L702-709 倒计时归 0 无条件 `cleared=true`，即使场上仍有未击杀怪——这是招财设计口径，但实机可能被感知为"提前过关"。
- 探针建议：用真实 `MoneyStageRules.entry_plan` 状态（kind=money、id、entry_scene）加载 s287，记录初始 `remaining`、`_money_wave.size()`、每只怪 `counts_for_clear`/机器名前缀；模拟击杀第一波，核对第二波是否补出、`remaining` 是否恢复、账是否闭合；长时 tick 到超时核对结算。

### 2.3 仙魔战 / 避敌 / 双鬼 god_fight（表 33/34）

机制：
- `god_fight_ticks = GodFightRules.duration(...)`（`combat_arena.gd:348`）；时长取表 34 map 行 `values[2]` 帧数换算，`frames=0 → -1`（`god_fight_rules.gd:44-46`）。
- tick 递减 `715-717`；`god_fight_timed_out() = ticks==0 && victory_ticks<0`（`839-840`），超时后 tick 开头即 return（`697`）。
- Boss 为房间直出演员；跨房链仅 mode0（仙魔战）`has_room`：scene ∈ [entry, entry+2]（`god_fight_rules.gd:40-43`）；mode1/2 单房。
- `entry_plan` 写入 `map_row/entry_scene/return_scene`（`god_fight_rules.gd:34-35`）。

候选缺陷：
- **G1 时长 0 无计时**：map 行帧数 0 → ticks=-1，不走超时结算，清房完全依赖 `remaining`/首领闸；若首领登记异常（见 R2 同类问题），可能卡死或误清。
- **G2 状态缺 map_row**：探针合成状态未带 `map_row` 时 ticks=-1（C §6.6）；真实 `entry_plan` 会写入，但需核对跨房链 `entry_scene → +2` 房间的 Boss 演员是否随转移正确加载。
- **G3 跨房链出口/接力**：链式房间依赖 `pending_transition` 与出口标记；若转移状态未延续，下一间房 Boss 不出。
- 探针建议：复现真实 `offer`（等级匹配 mode）→ `pick_map` 权重 → `entry_plan` 全字段；核对 map 行帧数与 ticks 初值、Boss 演员数量、超时结算、mode0 三房间连锁转移。

### 2.4 斗神连战 boss_rush（s239）

机制：
- `BossRushRules.room()`（`boss_rush_rules.gd:89-131`）：非 rush 状态或场景≠239 返回原房；rush 状态下**过滤掉原房 type4 演员**（`94`），按 `rounds[round]` 注入本轮 Boss（`111-130`），id=100+，`v[22]=2`。
- 首领识别：`boss_actor = actor[22]==2 or enemy row[3][0]>=0`（`stage_rules.gd:117-118`）；注入 Boss `v[22]=2` → `boss_actor=true`。
- 回合推进：出口 `rush_exit` 标记触发；非终回合 `round+1` 重载 s239，终回合回城（`main.gd:1775-1781`）。

候选缺陷：
- **R1 注入依赖状态字段**：注入循环读 `state.active_stage.rounds[round]`（`boss_rush_rules.gd:111`）；合成/旧档状态缺 `rounds/round` 时，原 type4 已被过滤而注入为空 → 房内仅英雄，`remaining=0`、开局即 cleared（与 C §6.7 探针 s239 `fighters=1, remaining=0, cleared=true` 一致；探针缺真实 rush route，需真实状态复核）。
- **R2 首领登记**：注入 Boss 虽 `boss_actor=true`，但 `_bosses_registered/_bosses_remaining` 还受 `_settlement_enabled` 与 `loot_type==2` 闸（`combat_arena.gd:548-551`）；若注入 Boss 未被登记，`_finish_boss_victory` 不触发，回合推进只靠出口。
- **R3 回合推进标记**：`rush_exit` 出口标记缺失时不推进回合，重载仍为 round 0；需核对 s239 出口演员标记来源。
- 探针建议：复现真实 `entry_plan`（mode、`route(...)` 生成 rounds、round=0、attributes），核对注入 Boss 数 = `group_size(mode)`、`boss_actor`/`loot_type`/首领登记、`remaining`、击杀后出口与 `round+1` 重载；终回合结算。

### 2.5 特殊路径探针清单（只读 headless）

- P-S1 money：真实 entry_plan 状态加载 s287，逐波记录 `fighters/remaining/_money_wave`，验证补发账闭合与超时结算。
- P-S2 god_fight：真实 `entry_plan`（含 map_row）加载 s224 及 mode0 链房，核对 Boss 出场、ticks 初值/递减、超时与跨房转移。
- P-S3 boss_rush：真实 `route(...)` 状态加载 s239，核对注入数量、首领登记、回合推进与终回合回城。
- P-S4 反查表 34 缺失行：C §9.7 记录 1 行 `scene=-1` 房间缺失，核对是否对应不可达/空房。

---

## 3. 统一方案改动清单（默认关 owner gate + 撤销 R12 owner-blocked 排除）

> 前提：共识确认前不动源码。以下为待裁决清单；方案保留开关与显式测试，便于后续若 H5 被证实为真时切回。

### 3.1 `domain/spawn_gate.gd`

| 项 | 当前位置 | 改动 | 保留/删除 |
|---|---|---|---|
| 归属门默认值 | L41 `CF_HERO_OWNER_GATE_DEFAULT := true` | 改为 `false`；L52 成员默认随常量 | 改：默认旁路；`set_cf_hero_owner_gate()`（L227-228）开关保留，供显式 ON 测试 |
| owner 早退 | L413-414 | 代码路径保留在 `cf_hero_owner_gate` 开关后；默认 false 时不早退 | 保留开关、改默认行为 |
| `is_cf_owner_blocked` | L331-336 | 谓词保留（显式 ON 档与测试使用）；开关关时返回 false | 保留 |
| `is_owner_blocked_enemy` | L339-347 | 谓词保留；不再参与清房/出口排除 | 保留谓词、断开排除链路 |
| `is_clear_excluded` | L353-354 | 删除 `or is_owner_blocked_enemy(...)`，仅保留 `is_default_hidden(...)` | 改：撤销 R12 清房排除 |
| `is_exit_released` | L360-371 | 删除 L368-371 全 blocked 派生释放循环；出口仅在无 CF 槽（L361-362）或 `_released` 命中（L363-364）时放行；共享/独占出口一律等 owning CF 关门释放 | 改：撤销 R12 出口派生 |
| mode2 一次性闩 | L436-437, 444-445, 622-629 | 不动 | **保留 R10 mode2 latch** |
| 相机世界矩形 rec15=1 | L419-420, 639-647 | 不动 | **保留 R10 相机视口** |
| entry grace 96 | L46, 246-249, 404-406 | 不动（0.0 忠实档选项已存在） | **保留 R11 起步门**；建议复测 O5 |
| 快照 v5 / 兼容 | L523-609 | 不动版本号与 v1–v4 迁移（`entry_armed` 强制 armed、闩迁移） | **保留 R11 快照兼容** |
| 闩谓词 | L612-629 | 现状只排除 hidden override，未排除 owner-blocked；核对无需改 | 保留 |

### 3.2 `presentation/combat_arena.gd`

| 项 | 当前位置 | 改动 |
|---|---|---|
| `gate_excluded` 计算 | L398-399 | 语义收窄为仅 hidden override；`_add_enemy` 尾参 plumbing 保留 |
| 排除怪 meta | L400-403 | `counts_for_clear=false` 仅用于 hidden override；排除怪不再统一 `hide()` 挂起（非 owner 子怪交回几何/击杀链） |
| 首领登记 | L548-551 | 去掉 `not clear_excluded` 闸，`loot_type==2` 正常登记首领 |
| 清房计数 meta | L555 | `counts_for_clear` 回到 `boss_actor or 机器名前缀 e`，去掉 `not clear_excluded` 前置 |
| `spawn_excluded` meta | L556 | 仅 hidden override 置位（或随 R12 移除该 meta） |
| `_has_live_boss` | L676 | 去掉 `spawn_excluded` 跳过 |
| 恢复首领登记 | L1936-1937 | 去掉 `spawn_excluded` 跳过 |
| 快照写入/恢复 | L1824, 1967-1970 | 不动 |

### 3.3 `services/save_validator.gd`

| 项 | 当前位置 | 改动 |
|---|---|---|
| 排除判定 | L393 | `clear_excluded` 收窄为 hidden override |
| 首领 id 登记 | L403-404 | 去掉 `not clear_excluded` 条件，`loot_type==2` / `boss_actor` 正常进 `boss_ids`/`protection_boss_ids` |
| 非门控房带 gate 快照拒存 | L381-382 | 不动 |

### 3.4 测试与快照兼容

- **测试更新**（`docs/spawn_rework/tests/`）：
  - `test_gate_unit.gd:619-637`（R12 s20/s75/s20-off 断言）、`test_arena_integration.gd:397-402`（14 只 counts=false/spawn_excluded 断言）、`test_all_scenes_runtime.gd:316-325`（owner-blocked 排除扫描）：断言改为"仅 hidden override 被排除"；**保留一组显式 `set_cf_hero_owner_gate(true)` 用例**覆盖归属门 ON 行为，避免开关能力失去覆盖。
- **快照兼容**：
  - 快照格式仍 v5，字段不变，无需数据迁移；v1–v4 旧档继续按现有迁移恢复。
  - 旧档在 gate=true 运行时落盘，可能把现已 eligible 的 CF 记为 triggered/closed/released；恢复后 `_step_spawn_gate()` 单步重评（L1967-1970）。需复测：旧档重载后出口是否被陈旧 `_released` 误放、被压子怪是否按几何正常出场。
  - 斗士快照记录 hp/位置/状态/技能等，不持久化 `spawn_excluded`/`counts_for_clear` meta，故 meta 改动不影响旧档读取。
- **回退路径**：开关 `set_cf_hero_owner_gate(true)` + 恢复 R12 排除谓词即可回到当前行为；建议改动以开关两侧可切为前提。

### 3.5 规则保留 / 删除 / 修改汇总

| 轮次规则 | 处置 |
|---|---|
| R10 owner gate 默认 ON | **改**：默认 OFF，开关保留 |
| R10 mode2 一次性闩（离框不重隐） | **保留** |
| R10 rec15=1 相机世界矩形 | **保留** |
| R11 entry grace 96px 起步门 | **保留**（复测窄房可达性 O5） |
| R11 快照 v5 + v1–v4 兼容 / entry_armed 恢复 | **保留** |
| R12 owner-blocked 清房排除 | **删/改**：`is_clear_excluded` 仅留 hidden override |
| R12 owner-blocked 首领登记排除 | **删/改**：首领正常登记 |
| R12 全 blocked 独占出口派生释放 | **删/改**：出口等 owning CF 关门 |
| R12 owner-blocked 锁存排除 | 现状不存在，无需删（已核对 L612-629） |
| hidden orphan / dead_hidden 恒隐与排除 | **保留** |

### 3.6 风险与回退

- 若后续原版对照证实归属门忠实（H5 为真），撤销 R12 排除会重新引入 R12 要解决的软锁（被压组永不出生、`remaining` 不归零、出口卡死）；开关与显式 ON 测试就是为此预留回退。
- 撤销排除后，非 owner 组怪会计入 `remaining`/首领数，清房必须等这些波次实际出场并被击杀；若几何可达性存在 O1/O5/O6 缺陷，可能从"提前过关"变为"卡住不过关"，需与几何可达性探针一起验收。
- 旧存档边界：gate=true 期间落盘的检查点在新逻辑下重载，需按 §3.4 复测。

---

## 4. 本轮尚未闭环的事项（不下定论）

1. owner gate 是否原版忠实（H5）、hero raw19 字段语义（H2）、非 owner 组是否另有开门路径（H3）、多 CF 组设计意图（H4）——需原版运行对照 / 反汇编 `0xab3406` 复核（A §9.3-1、D §8.3-1）。
2. 条件门怪（mode2 进框、mode3 血量、dual 父死）真实走位/击杀链下的可达性，静态扫点未覆盖（C §4.2、§9.2）。
3. money/god_fight/boss_rush 三条特殊路径的补波、超时、回合推进缺陷，需真实 entry_plan 状态探针（§2.5）。
4. 塔层间接力（快照/锁存恢复、`pending_transition`）未模拟（C §9.5、D §8.3-5）。
5. 宽屏/4:3/zoom/黑边下相机矩形与 96px 起步门可达性（O5/O6）。
6. 名字前缀 `e` 漏计清房的怪占比（O8），需机器名分布探针。

## 5. 产物

- 本讨论稿：`/home/user/XYDS_work/audit_20261220/discussion_B.md`
- 引用数据：`scene_rows.json`、`gate_audit.json`、`arena_probe.json`、`sim.json`、`timed.json`、`tower_floor_table.json`（同目录）
