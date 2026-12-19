# 子线程 D：镇妖塔专项只读审计报告（出怪波次 / CF 链 / 归属门）

## 0. 元信息与约束

| 项 | 值 |
|---|---|
| 仓库 | `/home/user/XYDS_work/final/DSWS_01_源代码` |
| 分支 / HEAD | `feature/easy-yuanbao-exp20` / `ceb9e0a2fd0a01af92f62a8f3dacf0a29a28bdcf`（工作树干净，未改源码） |
| Godot | `/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`（4.7.2 stable，headless） |
| 测试工程 | `/home/user/XYDS_work/build/dsxy`（与源码 compiled bins 一致） |
| 探针目录 | `/home/user/XYDS_work/build/dsxy/_audit_20261220/` |
| 本报告产物 | `/home/user/XYDS_work/audit_20261220/D_tower_audit.md`；机器可读 `tower_floor_table.json`、`arena_d.json`、`sim.json`、`timed.json` |
| 操作约束 | 只读审计 + headless 探针；**未改仓库源码、未 commit/push、未启动图形游戏、未触发构建**。真机表现由用户自行启动验证。 |

### 0.1 口径（按范围更正后）

- **正常参考样本**：仅前两章普通章节（regions 东海龙宫 quest 1–6、地府 quest 7–14，`kind=""` 首通房）。
- **问题范围**：前两章计时/挑战房 + 第 3 章以后全部普通章节 + 倒计时章节（money / god_fight / boss_rush）+ 镇妖塔。前两章计时章节**不计入正常样本**。
- **用户波次定义（本报告沿用）**：最先刷出的为第一波；由第一波状态/条件判定触发的怪为第二波；第 3/4 波同理链式判定。代码侧对应：父 CF 触发 → mode1 整组 / mode2 自身框 / mode3 目标 HP 或死亡；mode3 的目标链即链式波次。

---

## 1. 主结论（先看这里）

**镇妖塔复用的是通用 `SpawnGate` CF 条件链，不存在塔专用波次生成器。** 塔内 27 层全部建立了门控（`applies=true`），每层 3–4 个真 CF（22 层 3 CF、5 层 4 CF）；在当前默认**归属门 ON**（`cf_hero_owner_gate=true`）口径下，每层只有 `owner_index == 英雄 raw[19]` 的那一组 CF 可被触发，其余 2–3 组 CF 在几何判定之前被永久早退，其子怪恒隐。

| 指标（塔 27 层，runtime r8-1 复算） | 值 |
|---|---:|
| 塔层场景数 | 27（s217/218/219 + s145…168） |
| 门控敌人总数 | 496 |
| 归属门可达（owner 组） | 128（25.8%） |
| 归属门压制（非 owner 组） | **367（74.0%）** |
| 默认隐藏（hidden_orphan） | 1（s164 a11「虾兵测试」，orphan_rec16_neg1） |
| 真 CF 总数 | 86 = owner 27 + 非 owner 59 |
| mode5 恒显怪 | **0**（塔内没有进场即出的兜底怪） |
| mode 分布 | mode1 481 / mode2 2 / mode3 13 / mode5 0；15 只非 mode1 **全部**挂在被锁组 |
| 每层出口 | 27 层各 1 个 kind44 出口，全部挂在非 owner CF 槽位上 |

**与实机反馈的对应**：塔内第一波可见怪 = owner CF 组（英雄走进该 CF 框后同帧触发的 mode1）；用户所说"第二、三、四波"= 同层其余非 owner CF 组，归属门 ON 下**永不触发、永不出生**；owner 组清完后被锁组本就不计入清房，`remaining` 提前归零，房间 cleared，出口按派生规则放行。这与"只有第一波怪出来，后续波次全部不出"的现象在静态数据与 headless 真实 `load_room` 复现两层均吻合。

**一句话带走**：塔不是另一套出怪代码，而是同一套 CF 链；第 3 章以后与塔房的数据结构从"单 CF 且 owner 匹配"变成"多 CF、多数组不匹配"，归属门 ON 把不匹配组整组压住——代码无章节分支，差异在数据归属。

> 关键保留（见 §8 H1）：归属门是否"忠实原版"证据尚未闭环。若原版后期章节/塔的非 owner CF 本应触发，则 Round 10 归属门 + Round 12 清房排除共同构成本 bug；在真机/原版对照闭环前，不能把"非 owner 子怪永不出生"当成已证实的原版语义。

---

## 2. 镇妖塔定位：入口、场景、脚本链

### 2.1 入口与目录

- 关卡目录：`logic/stages.json` → `tower` 段；`id=1003`，`kind="tower"`，`quest_id=92`，`entry_scene=217`，入口格 `[1,0]`（探针 `dump_raw.json` → `tower` 段）。
- 塔层清单 27 层：F1 s217、F2 s218、F3 s219、F4 s145、F5 s146、F6 s147、F7 s148、F8 s149、F9 s150、F10 s151、F11 s152、F12 s153、F13 s154、F14 s155、F15 s156、F16 s157、F17 s158、F18 s159、F19 s160、F20 s161、F21 s162、F22 s163、F23 s164、F24 s165、F25 s166、F26 s167、F27 s168（`tower.floors[*].scene`）。
- 入口代码：
  - `presentation/main.gd:1194` — 主菜单分支 `2 : _start_stage(content.read_json("logic/stages.json").tower)`。
  - `presentation/main.gd:2513-2514` — `StageRules.tower_quest(catalog.tower, id)` 命中后 `_start_stage(catalog.tower)`。
  - `presentation/main.gd:1489-1505` — `_start_stage` → `StageRules.entry_plan(...)` 写 `active_stage` → `_load_challenge_room(id, entry, plan.state, facing, stage)`。
  - `presentation/main.gd:1617-1618` — 塔房清层接力：`active_stage.kind=="tower" and world.cleared and pending_transition.scene==id` 记每日击杀。
  - `domain/stage_rules.gd:54-60` — `tower_quest()` / `floor_number()` 仅按 `floors[*].complete_quests` 与 scene 反查，**不出怪、不生成波次**。
- 塔层之间的接力走通用脚本转移（opcode 2 场景转移 → `pending_transition`），无塔专用出怪脚本。

### 2.2 机制判定：普通 CF 链，不是专用波次生成器

塔房与主线房共用同一条出怪链路，没有独立的塔层生成器/计时器/补波器：

| 出怪路径 | 代码位置 | 塔房是否走 |
|---|---|---|
| CF 条件链门控（`SpawnGate`） | `presentation/combat_arena.gd:378` `spawn_gate = SpawnGate.create(...)`；`domain/spawn_gate.gd:92-154` | **是**（27/27 层 gate 在场，探针 `arena_d.json` / `arena_probe.json` 实测） |
| spawn_options 倍率槽（定时补怪） | `combat_arena.gd:368-377`、`452-483`；`StageRules.spawn_slots` | 否（塔 stage 无 `spawn_options`） |
| 招财金币波补出 `_respawn_money_wave` | `combat_arena.gd:678-692`、`793-794` | 否（塔 `money_ticks=-1`，探针实测） |
| 训练房激活链 `_prepare_training_activations` | `combat_arena.gd:425`、`569-591` | 否（塔场景不在 `ScriptService.TRAINING_GUIDES`） |
| 连战 BossRush 回合 | `domain/boss_rush_rules.gd`；`combat_arena.gd:311` | 否（塔 `active_stage.kind="tower"`，非 `boss_rush`） |

---

## 3. 门控建立条件逐项核对（`SpawnGate.applies`）

源码 `domain/spawn_gate.gd:92-107`；塔房逐条实测结论：

| 条件 | 行号 | 塔房实测 |
|---|---|---|
| `room.flags != 4` 不建 | L93-94 | 27 层 flags 均为 4 → 不排除 |
| stage 带 `spawn_options` 不建 | L95-96 | 塔 stage 无此字段 → 不排除 |
| `kind ∈ {money, god_fight, boss_rush}` 不建 | L97-98 | 塔 `kind="tower"`，**不在 `SPECIAL_KINDS`** → 不排除 |
| `BossRushRules.active(state)` 不建 | L99-100 | 否 → 不排除 |
| `trial_skill_ids` 试练不建 | L101-102 | 否 → 不排除 |
| 训练房 / 序章 / 结尾不建 | L103-106 | 塔场景不在 `TRAINING_GUIDES{220,243,328,332}`、不在 `PROLOGUE_SCENES`、≠`ENDING_SCENE=318` → 不排除 |
| `find_scene` 为空（runtime 无此场景）不建 | L107 | 27 层均在 `spawn_runtime.json` 226 场清单内 → 不排除 |

结论：**塔房 `applies=true`，`create()` 返回非空门控**（`spawn_gate.gd:141-154`）。探针 `arena_d.json` 对 s217/s145 实测 `gate_created=true, gate_cf_count=3`。

---

## 4. 初始状态 / Owner-Parent / 触发模式 / 条件 / 重置 / 出口清房

### 4.1 初始状态（进房首帧）

- 门控敌人在 `load_room` 阶段即被隐藏并挂起：`combat_arena.gd:398-403` —— `gate_excluded = has_enemy(...) and is_clear_excluded(...)`；`_add_enemy(..., gate_excluded)`；门控怪 `enemy.waiting_for_activation=true`、`enemy.hide()`。
- 被锁子怪同时被排除出清房计数：`combat_arena.gd:400-405` —— 被排除者置 meta `counts_for_clear=false`；`remaining` 仅在 `counts_for_clear` 为真时 +1。
- 进场起步门（Round 11，可玩默认，非原版忠实）：`combat_arena.gd:429-431` `begin_entry(hero.position)`；`spawn_gate.gd:246-249` 距入口锚点 < `entry_grace_distance=96px` 内所有 CF 触发挂起，移动达标后永久 armed；`entry_grace_distance=0` 为原版忠实档（首帧即可触发）。

### 4.2 CF Owner / Parent 归属

- **英雄归属值**：`SpawnGate.hero_owner_index_from_room`（`spawn_gate.gd:112-138`）在房间演员中找 `object_types[type][4]==3`（英雄大类）的演员，读其 `values[19]`；找不到回退 id=0 的 `values[19]`；再缺返回 -1。全库 226 场均命中本房某 CF（Round 10 §1.5 复核）。
- **CF owner**：`spawn_gate.gd:180-189` —— CF 默认 `owner_index=cf_id`；若 runtime `owner_gate.hero_attr19_must_equal` 存在则覆盖。
- **父子链接**：`spawn_gate.gd:197-200` —— `parent_class=="real_cf"` 且 `parent_actor` 指向本房 CF 时，加入该 CF 的 `children`。
- **归属判定早退**：`spawn_gate.gd:413-414` —— `if cf_hero_owner_gate and cf.owner_index != hero_owner_index: continue`，在几何判定之前跳过；谓词 `is_cf_owner_blocked` L331-336、`is_owner_blocked_enemy` L339-347。
- **fail-open**：`spawn_gate.gd:152-153` —— 仅当 `owner_index < 0`（数据缺口）时关闭归属门，防整房封死；塔房 raw19 均在 1–16，不触发 fail-open。

### 4.3 触发模式与触发条件（evaluate A/B/C 三段，`spawn_gate.gd:397-475`）

**A 段 CF 一次性触发**（L407-422）：
- 归属匹配通过后，按 `rec15` 选几何：`rec15=0` 英雄点包含 CF 框（L417-418）；`rec15=1` 相机矩形与 CF 框相交（L419-420）。命中即写 `_triggered[cf_id]=true`，粘性，本场景生命周期不复位。
- 塔内 rec15 分布：72 个点门 + 14 个相机门（runtime 复算）。

**B 段逐怪可见规则**（L427-451，谓词 `_enemy_should_show` L478-512）：

| mode | 可见条件 | 锁存 | 源码 |
|---|---|---|---|
| 5 恒显 | 存活即显 | 每帧重算 | L483-484 |
| 1 | 父 CF 已触发（零几何，整组同帧出） | 每帧重算 | L497-499 |
| 2 | 父 CF 触发 **且** 英雄点进入自身激活框 | 首次命中一次性闩（`_mode2_latched`，离框不重隐） | L500-502、L436-437、L444-445 |
| 3 | 父 CF 触发 **且** 目标死亡或目标 HP ≤ 阈值（含 0=死亡） | 一次性闩（`_mode3_latched`，目标回血不重隐） | L503-511、L438-439、L442-443 |
| dual | 父怪死亡（怪物+门一体） | — | L489-491 |
| hidden_orphan / dead_hidden | 默认恒隐，不进锁存 | — | L321-325、L433-434、L480-481 |

**C 段关门与出口释放**（L453-468）：CF 已触发、非 ui_busy、全部子怪死亡 → 关门，释放自身 ok 槽位的 kind44 出口。

### 4.4 状态重置与存档

- 进房重建：`setup()` L157-200 重建 CF/子怪表；`_reset_runtime_state()` L203-209 清空 triggered/closed/released/锁存。
- 存档快照 v5：`snapshot()` L523-545；`restore_state()` L548-609 兼容 v1–v5，旧档 v1–v4 恢复后 `entry_armed=true`；`combat_arena.gd:1967-1970` 恢复门控状态并重绑入口锚点、补一步 `_step_spawn_gate()`。
- 存档校验：`services/save_validator.gd:374-382` 门控场景缺 `spawn_gate` 用空档再校验；非门控场景携带 `spawn_gate` 拒存；L393 被排除怪不计首领。

### 4.5 出口 / 清房判定

- 清房条件：`combat_arena.gd:789-792` —— 非计时房 `remaining==0` → `cleared=true` 并刷新出口；`exits_available()` L671-673：`cleared` 且（`remaining==0` 或 `money_ticks==0`）且无存活首领。
- 首领闸：`_has_live_boss()` L674-677 只看 `boss_actor and not dead and not spawn_excluded`；被锁首领已在 Round 12 排除登记。
- 出口谓词：`combat_arena.gd:627-629` → `SpawnGate.is_exit_released` `spawn_gate.gd:360-371`：无 CF 槽的出口恒放行；槽位释放表 `_released` 命中放行；**某出口所有归属 CF 均被归属门压制时，派生为已释放**（不经过关门事件）；若有任一可触发 owner CF 持有，仍由该 CF 关门释放。
- 塔内 27 个出口全部由非 owner CF 独占（Round 12 §1.1：塔 27 槽均非 owner），故按派生规则放行，不构成出口死锁；但这属于"为防卡死的工程取舍"，不是原版明文语义（见 §8 H1/H2）。

---

## 5. headless 复现记录（真实 `CombatArena.load_room` + 逻辑层模拟）

### 5.1 真实 Arena 抽样（探针 `probe_arena_d.gd` → `arena_d.json`）

状态：`ProfileService.new_hero(lib, 2, ...)`，`active_stage` 按样本注入；门控起步门设 D=0（忠实档，避免 96px 宽限掩盖触发）；脚本化英雄沿房间横向扫掠 + 击杀非锁定链怪后读回状态。

| 场景 | 分类 | gate | CF 数 | hero19 | 初始 remaining | 扫掠后触发 CF | 扫掠后可见（owner 组） | 被锁隐藏 | 出口 | 击杀后 remaining / cleared |
|---|---|---|---:|---:|---:|---|---|---|---|---|
| s9 | 前两章普通（参考） | 是 | 1 | 2 | 7 | [2] | a3、mode5 a20/a21 | 0 锁定；a4/a5/a6/a7/a8/a15 待 mode2/mode3 条件 | a9 放行 | 0 / true |
| s111 | 第 3 章后普通（异常） | 是 | 3 | 1 | 2 | [1] | a5、a6 | 6（a7/a10/a11/a12/a13/a14），waiting、counts=false | a15 派生放行 | 0 / true |
| s217 | 塔 F1 | 是 | 3 | 9 | 4 | [9] | a3、a4、a13、a14 | 10（a5/a6/a7/a10/a11/a12/a15/a16/a17/a18），waiting、counts=false | a19 派生放行 | 0 / true |
| s145 | 塔 F4 | 是 | 3 | 7 | 4 | [7] | a3、a4、a11、a12 | 11（a5/a8/a9/a10/a13/a15/a16/a17/a18/a19/a20） | a14 派生放行 | 0 / true |

读回要点（s217 实例）：
- 扫掠后 `triggered=[9]`（owner CF9 触发），`closed=[]`，`exits_released=[19]`；owner 组 4 只 `visible=true, waiting=false, counts=true`；10 只被锁组 `visible=false, waiting=true, counts=false`。
- 击杀 owner 组后 `remaining=0, cleared=true`；被锁组从未出生、从未计入清房。
- 另一并行冒烟探针 `arena_probe.json`（静态英雄 tick 120 帧）旁证：s217/s218 `fighters=15/16, remaining=4, gate=true`；s111 `remaining=2`；招财 s287 `gate=false, remaining=14, money_ticks=1600`；仙魔战 s224 `gate=false, remaining=1`；连战 s239 `gate=false, remaining=0, cleared=true`。

### 5.2 逻辑层模拟：归属门 ON vs 旁路对照（探针 `probe_sim.gd` → `sim.json`）

对同一批样本分别以 `cf_hero_owner_gate=true`（当前默认）与 `false`（回归基线）建门控，扫点位 + 击杀链：

| 场景 | ON 可见 | ON 隐藏 | 旁路（OFF）可见 | 旁路隐藏 |
|---|---|---|---|---|
| s217 塔 F1 | 3,4,13,14 | 5,6,7,10,11,12,15,16,17,18 | 3,4,5,6,10,11,12,13,14,15,16,17,18,7 | 0 |
| s145 塔 F4 | 3,4,11,12 | 5,8,9,10,13,15,16,17,18,19,20 | 3,4,8,9,10,11,12,13,15,16,17,18,19,20,5 | 0 |
| s111 万妖洞1 | 5,6 | 7,10,11,12,13,14 | 7,10,11,12,13,14,5,6 | 0 |
| s157 塔 F16 | 12,13,14 | 3,4,8,9,10,11,15,16,17,18,19,20,21,22,23,24,25,26,28,29,30,31 | 4,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,28,29,30,31 | 3 |
| s9 陈塘村1 | 20,21,3,4,15,5,6 | 7,8 | 20,21,3,4,15,5,6 | 7,8 |

旁路口径下被锁组全部进入可达集合；ON 口径下被锁组整组缺席。s9 残留隐藏的 7/8 为 mode2/mode3 条件门，探针扫点/击杀近似未覆盖其真实走位条件，归"条件门未证实"，不等于确认漏刷（§8 P2）。

### 5.3 复现命令

```bash
cd /home/user/XYDS_work/build/dsxy
GODOT=/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64
$GODOT --headless --path . --script res://_audit_20261220/probe_arena_d.gd
$GODOT --headless --path . --script res://_audit_20261220/probe_sim.gd
$GODOT --headless --path . --script res://_audit_20261220/probe_timed.gd
```

---

## 6. 前两章普通 vs 第 3 章后普通 vs 倒计时 vs 塔（对照）

### 6.1 全库静态复算（226 门控候选；与并行 A/B/C 线程口径对账）

| 分类 | 房间数 | 门控敌 | 归属门压制 | 压制占比 | 含压制怪房间 |
|---|---:|---:|---:|---:|---:|
| 前两章普通（参考） | 46 | 384 | 32 | 8.3% | 3 |
| 第 3 章以后普通（异常） | 153 | 1401 | 504 | 36.0% | 84 |
| 倒计时·招财 money（表 45，s287–291，5 行） | 5 | — | 0 | 门控不建 | 0 |
| 倒计时·仙魔战 god_fight（表 34，23 行） | 23 | — | 0 | 门控不建 | 0 |
| 连战 boss_rush（s239） | 1 | — | 0 | 门控不建 | 0 |
| 镇妖塔（异常） | 27 | 496 | **367** | **74.0%** | 27/27 |

对账：主线压制 32+504=536，塔 367，合计 **903**，与仓库文档 `docs/spawn_rework/09_低难度分支说明_20261218.md` §1.4 记录的 903 只 owner 排除怪一致。

### 6.2 章节差异的来源：数据结构，不是代码分支

- **代码侧**：前两章房与第 3 章后房、塔房走同一 `SpawnGate` 链路，无章节 if 分支。
- **数据侧**：
  - 前两章普通房以**单 CF** 为主，CF owner 恰等于英雄 baked raw19，整组挂在可触发组下（46 房仅 3 个多 CF 例外：s20、s41、s47）。
  - 第 3 章后房多 CF 占比升高（84/153，其中 58 房 3 CF），非 owner 组占敌数约三成。
  - 塔房 27/27 全部多 CF，非 owner 组占敌数七成四；且 mode5 恒显怪为 0，没有进场兜底波。
- **前置例外**：前两章并非绝对干净——s20（龙宫前殿3）、s41（黄泉路1）、s47（枉死城1）也存在被锁组；"前两章正常"是首通单 CF 房的多数现象，数据上不存在硬的第 2/3 章截断边界。

### 6.3 倒计时章节：另一条 legacy 直出链路（不走门控）

- `applies()` L97-98 按 `kind ∈ SPECIAL_KINDS` 排除；探针实测 s287–291、s224…s326、s239 均 `gate_present=false`，runtime 清单内无这些场景。
- 招财：敌人房间内直出，`money_ticks=MoneyStageRules.duration(...)`（s287=1600 tick）；`remaining==0` 且倒计时未结束时 `_respawn_money_wave()` 补下一金币波（`combat_arena.gd:678-692, 793-794`）。
- 仙魔战：`god_fight_ticks` 计时，`god_fight_timed_out()` L839-840 归 0 即胜；跨房连锁 Boss 链依赖 `GodFightRules.entry_plan` 写入的 `map_row/entry_scene/return_scene`，探针合成状态未复现该段（§8 P3）。
- 若倒计时章节实机也有"后续波次不出"，其排查点在 money 补波/god 超时与连战路线状态，**不在**归属门链路。

---

## 7. 镇妖塔 27 层逐层证据表

字段：hero19=英雄 `values[19]`；owner CF=匹配组；blocked CF=归属门压制组；owner/blocked 子怪数；出口 kind44 actor。全表机器可读 `tower_floor_table.json`。

| 层 | 场景 | hero19 | owner CF | 被锁 CF | owner 子怪 | 被锁子怪 | 出口 |
|---|---|---:|---|---|---:|---:|---|
| F1 | s217 | 9 | CF9 | CF2,8 | 4 | 10 | a19 |
| F2 | s218 | 12 | CF12 | CF2,11 | 4 | 11 | a6 |
| F3 | s219 | 7 | CF7 | CF4,6 | 4 | 11 | a5 |
| F4 | s145 | 7 | CF7 | CF2,6 | 4 | 11 | a14 |
| F5 | s146 | 8 | CF8 | CF2,7 | 6 | 11 | a4 |
| F6 | s147 | 7 | CF7 | CF4,6 | 4 | 10 | a5 |
| F7 | s148 | 8 | CF8 | CF4,6,7 | 5 | 17 | a5 |
| F8 | s149 | 7 | CF7 | CF2,6 | 4 | 10 | a3 |
| F9 | s150 | 6 | CF6 | CF3,5 | 4 | 11 | a4 |
| F10 | s151 | 4 | CF4 | CF1,3 | 5 | 10 | a2 |
| F11 | s152 | 5 | CF5 | CF1,3,4 | 4 | 13 | a2 |
| F12 | s153 | 7 | CF7 | CF4,6 | 6 | 12 | a5 |
| F13 | s154 | 6 | CF6 | CF2,5 | 4 | 15 | a3 |
| F14 | s155 | 5 | CF5 | CF3,4 | 5 | 12 | a2 |
| F15 | s156 | 5 | CF5 | CF1,3,4 | 3 | 19 | a2 |
| F16 | s157 | 7 | CF7 | CF1,5,6 | 3 | 22 | a2 |
| F17 | s158 | 4 | CF4 | CF2,3 | 4 | 16 | a1 |
| F18 | s159 | 4 | CF4 | CF2,3 | 4 | 14 | a1 |
| F19 | s160 | 5 | CF5 | CF2,3,4 | 5 | 16 | a1 |
| F20 | s161 | 4 | CF4 | CF2,3 | 4 | 15 | a1 |
| F21 | s162 | 4 | CF4 | CF2,3 | 5 | 13 | a1 |
| F22 | s163 | 16 | CF16 | CF2,14 | 4 | 15 | a11 |
| F23 | s164 | 2 | CF2 | CF13,14 | 7 | 16 | a10 |
| F24 | s165 | 2 | CF2 | CF4,5 | 6 | 16 | a3 |
| F25 | s166 | 2 | CF2 | CF4,5 | 6 | 13 | a3 |
| F26 | s167 | 1 | CF1 | CF3,4 | 7 | 12 | a2 |
| F27 | s168 | 1 | CF1 | CF3,4 | 7 | 16 | a2 |

补充：
- 另有 1 只默认隐藏怪：s164 a11「虾兵测试」`runtime_override=hidden_orphan`（orphan_rec16_neg1），不挂任何 CF，恒隐，不计入 owner/被锁两组。
- 塔内 15 只非 mode1 全部在被锁组：F1 s217 a7（mode2，父 CF8）；F4 s145 a5（mode2，父 CF6）；F16 s157 a3/a28/a29/a30/a31（mode3）；F23 s164 a21/a22/a23/a24/a33/a34（mode3）；F25 s166 a25/a26（mode3）。owner 组在塔内全为 mode1，无 mode2/mode3 条件链。
- 被锁组内的 mode3 链式目标（如 s157 a28-31→t3、s164 a21-34→t19/20）随父 CF 一起被压，目标死亡也不会触发。

---

## 8. 事实 / 假设 / 待交叉验证分层

### 8.1 已证实事实（仓库源码 + compiled 数据 + headless 实测）

1. 塔房走通用 `SpawnGate` CF 链，无塔专用出怪生成器、无塔内补波计时器（§2.2、§3）。
2. 27 层 `applies=true`、门控在场；每层 1 个 owner CF、2–3 个非 owner CF；owner 组 3–7 只、被锁组 10–22 只（§5.1、§7）。
3. 归属门判定在几何之前：`spawn_gate.gd:413-414`；不匹配 CF 不置触发位、不武装，其子怪恒隐（§4.2、§4.3）。
4. 被锁子怪 `counts_for_clear=false`、不计首领登记；owner 组清完 `remaining=0` 提前 cleared（`combat_arena.gd:398-405, 789-792`；探针实测 s217/s145/s111 击杀后 `remaining=0, cleared=true`）。
5. 塔 27 个出口全部由非 owner CF 独占，按 Round 12 派生规则视为已放行，不构成出口死锁（`spawn_gate.gd:360-371`；探针 `exits_released` 非空）。
6. 塔内 mode5=0；非 mode1 共 15 只全部挂被锁组（runtime 复算）。
7. 倒计时 money/god_fight/boss_rush 在 `applies()` 被 `SPECIAL_KINDS` 排除，门控不建，走 legacy 直出/计时流程（§6.3）。
8. 全库归属门压制合计 903 只（主线 536 + 塔 367），与仓库既有文档记录闭合。

### 8.2 假设 / 推断（证据不足，需裁决）

- **H1 归属门忠实性**：当前默认 `CF_HERO_OWNER_GATE_DEFAULT=true`（`spawn_gate.gd:41`）来自 Round 10 P1/P2 裁决（依据 0xab3406/0xab3418 反汇编 + 设备观测 32 房开/64 只、13 房归零）。但更早的移植基线 schema（r8-1，R16）记录归属门默认应为**旁路** `false`，原因是原始 `.so` 中 `hero.attr19` 的运行时写者未找到（仅 3 个只读点，hook 0xab3407 / 0x9b9a8a 未闭环）。**"非 owner CF 永不触发"是忠实复刻还是移植偏严，仓库内证据不能定论**；这是本轮最需要真机/原版对照裁决的点。
- **H2 被锁组排除清房的取舍**：Round 12 将被锁子怪排除出 remaining/首领/出口，是"保证通关不卡死 + 最小偏离已证实规则"的工程取舍；原版全局清房是否统计非 owner 子怪、被锁门是否另有独立开门路径，资料包无明文（Round 12 §1.3 已标注证据缺口）。
- **H3 多 CF 房的设计意图**：同层多 CF 可能是"他方阵营/分区怪"，原版是否本就只让 owner 组参战、其余组作为场景装饰，数据层无法确认。

### 8.3 待交叉验证（本轮 headless 未覆盖）

1. **真机/原版对照**（由用户启动游戏，本线程不代启）：在 `gate=true` 与 `gate=false` 两种配置下各走一间前段单 CF 房（s9）、一间后段多 CF 房（s111/s75）、一层塔（s157），记录出生波次、`remaining`、出口开放时机与是否提前 cleared。
2. **条件门可达性**：mode2 进自身框、mode3 目标 HP/死亡、dual 父怪死亡的子怪，在真实走位/击杀链下是否可达；探针静态扫点只做近似，"条件门未证实"不等于确认漏刷。
3. **仙魔战跨房链与连战路线**：探针缺真实 `entry_plan` 状态（`map_row`、rush route、`return_scene`），其内部出怪与连锁 Boss 未复现；表 34 有 1 行 `scene=-1` 房间缺失。
4. **倒计时归 0 结算分支**：未做长时 tick 模拟，倒计时归 0 后的补波/结算/出口行为需真机复核。
5. **塔层间接力**：清层后下一层的快照/锁存恢复（`restore_state` v5）与 `pending_transition` 接力未在本轮模拟。
6. **早期例外房**：s20/s41/s47 的被锁组是设计如此还是数据错配，需结合原版对照。
7. **数据缺口**：场景 plain JSON、actor 文本字段不在仓库文本数据内，部分归属只能从 runtime/compiled 推知。

---

## 9. 产物清单

| 文件 | 说明 |
|---|---|
| `/home/user/XYDS_work/audit_20261220/D_tower_audit.md` | 本报告 |
| `/home/user/XYDS_work/audit_20261220/tower_floor_table.json` | 27 层逐层 owner/被锁 CF、子怪、出口机器可读表 |
| `/home/user/XYDS_work/audit_20261220/arena_d.json` | 真实 `load_room` 抽样（s9/s111/s217/s145）扫掠+击杀读回状态 |
| `/home/user/XYDS_work/audit_20261220/sim.json` | 逻辑层门控 ON/OFF 对照模拟 |
| `/home/user/XYDS_work/audit_20261220/timed.json` | 倒计时 money/god/boss_rush 场景 actor 清单 |
| `/home/user/XYDS_work/audit_20261220/dump_raw.json` | 全库目录 + 场景演员 raw 值转储 |
| 探针脚本 | `/home/user/XYDS_work/build/dsxy/_audit_20261220/`：`probe_arena_d.gd`、`probe_sim.gd`、`probe_timed.gd`、`probe_dump.gd`（含并行线程既有探针，只读复用） |

> 说明：本报告结论与并行 A（数据）、B（代码）、C（运行时复现）线程产物相互对账；主线压制 536 + 塔 367 = 903 只口径一致。共识确认前未改任何源码、未提交版本控制。
