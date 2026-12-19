# D 路交叉质证 · 讨论第 1 轮（镇妖塔 / 清房出口 / 倒计时专项）

> 审计线程：并行子线程 D（镇妖塔专项）
> 仓库：`/home/user/XYDS_work/final/DSWS_01_源代码`（分支 `feature/easy-yuanbao-exp20`，HEAD `ceb9e0a2fd0a01af92f62a8f3dacf0a29a28bdcf`）
> 时间：2026-12-20；全程只读：未改源码、未 commit/push、未启动图形游戏、未触发构建。
> 上游报告（只读引用）：`A_data_audit.md`、`B_runtime_code_audit.md`、`C_runtime_repro.md`；D 路前序：`D_tower_audit.md`、`tower_floor_table.json`、`arena_d.json`、`sim.json`、`timed.json`、`d2.json`、`d2_raw.txt`。
> 本轮新增探针：`build/dsxy/_audit_20261220/probe_d2.gd`（塔 + 倒计时场景敌人 machine / boss / 清房计数分类，只读）。

---

## 0. 口径与对账范围

- 正常参考仅限**前两章普通章节**；问题范围 = 前两章计时/挑战房 + 第 3 章后所有普通章节 + 倒计时章节（money / god_fight / boss_rush）+ 镇妖塔。前两章计时章节**不计入正常样本**。
- 波次定义：最先刷出 = 第一波；由第一波状态/条件判定触发 = 第二波；第 3/4 波同理链式。
- 本稿分层标注：**【事实】**= 源码 file:line 或探针直读数据可闭环；**【假设】**= 静态推演/推断；**【待验】**= 需真机或补探针闭环。

### 0.1 与 A/B/C 三路对账一致点

1. 代码路径全章节相同，差异来自数据结构：前两章普通房几乎单 CF，唯一 CF 必然命中 hero 归属；第 3 章后多 CF 占比上升，一场仅 1 个 CF 命中 hero.raw[19]，其余 CF 整组被归属门压制（A §2、B §1.2、D 第一轮一致）。
2. 全库 226 场 = 199 主线 + 27 塔；439 真 CF、2290 怪；被归属门挡住 903 只（主线 536 + 塔 367）；114 个非 owner 独占出口 + 1 个共享出口（A §2、D 第一轮对账一致）。
3. 倒计时特殊模式（money/god_fight/boss_rush）与 226 场零重叠，`SpawnGate.applies()` 按 SPECIAL_KINDS 排除，门控不建（`spawn_gate.gd:97-100`；B §2.1、A §6.3 一致）。
4. R12 排除把被挡子怪移出 `remaining` 与首领登记，owner 链清完即提前 cleared（`combat_arena.gd:398-405, 548-551, 555-556, 671-677, 1430-1435`；B §1.2 一致）。

### 0.2 对上游报告的两处更正 / 补充

- **更正 A §6.2 / B §3.4「塔 27 层全部 3 CF」**：【事实】逐层复核 `tower_floor_table.json`：22 层 3 CF，**5 层 4 CF** —— s148（F7）、s152（F11）、s156（F15）、s157（F16）、s160（F19）。塔 CF 合计 86 = owner 27 + 非 owner 59，与 A §4.1 总数一致。
- **补充 B §6 未闭环项**：塔内 mode5 = 0（无恒显兜底怪）；塔非 mode1 怪共 15 只（m2 2 + m3 13），全部挂在被锁组；owner 组内 128 只全为 m1（第一波），无任何 m3 链式第二波，与 C「塔 wave1=128 / wave2plus=0」一致。

---

## 1. 专项问题 1：关闭 owner gate 后，塔 495 只（除 1 只 orphan）是否都能按 mode1/2/3 链式出现并计入清房？

### 1.1 静态分层结论

| 口径 | 数量 | 说明 |
|---|---:|---|
| 塔怪总数 | 496 | `tower_floor_table.json` + `d2.json` 直读 |
| hidden_orphan（恒隐，gate 任何状态不刷） | 1 | s164 a11「虾兵测试」，`runtime_override=hidden_orphan`（`spawn_gate.gd:321-325`） |
| 其余可触发候选 | 495 | gate OFF 后归属门早退失效（`spawn_gate.gd:413-414` 旁路） |
| 静态可链式出现（mode 规则层） | 495 | 见 1.2 逐层核查；几何/相机/时序约束见 1.3，尚未真机闭环 |
| 撤销排除后计入 `remaining` | 493 | 3 只不计入清房（见 §2.1）；2 只 b 系重怪可刷出但不计数，1 只为 orphan 道具 |

**一句话带走：gate OFF 在规则层 495 只都具备出现条件；但「是否全部在实机走到/刷出/被击杀」受几何框、相机视口、m3 目标链阈值约束，静态模拟不能等同于实机全显（与 A §8 保留意见一致）。**

### 1.2 mode2 / mode3 逐层核查（【事实】，数据源：runtime JSON `enemies[]` + `d2.json`）

塔内非 mode1 共 15 只，父 CF 与目标链全部**组内闭环**，无跨 CF 目标依赖：

| 层 / scene | actor | mode | 父 CF | 目标 | 阈值 | 目标自身 mode / 父组 | 核查结论 |
|---|---|---|---|---|---|---|---|
| F1 s217 | a7 | 2 | CF8 | — | 0 | — | 自身框非空且与父 CF 框相交（`_enemy_should_show` m2 `spawn_gate.gd:500-502`）；框不合法时代码回退到父框内 48px 锚点 |
| F4 s145 | a5 | 2 | CF6 | — | 0 | — | 同上，框有效 |
| F16 s157 | a3 | 3 | CF1 | a4 | 0（目标死亡） | a4 m1 / CF1 | 组内链：CF1 触发 → a4 显 → a3 在 a4 死后显 |
| F16 s157 | a28/a29/a30/a31 | 3 | CF1 | a3 | 40000（HP ≤ 阈值） | a3 m3 / CF1 | 组内链：a3 出场后 HP 降到 40000 阈值以下显；**【待验】** a3（bDakulou）最大 HP 与 40000 阈值的相对关系需查 row4 HP 行确认是否可达 |
| F23 s164 | a21 | 3 | CF13 | a19 | 0（目标死亡） | a19 m1 / CF13 | 组内闭环 |
| F23 s164 | a22/a23/a33/a34 | 3 | CF13 | a20 | 0 | a20 m1 / CF13 | 组内闭环 |
| F23 s164 | a24 | 3 | CF13 | a19 | 0 | a19 m1 / CF13 | 组内闭环 |
| F25 s166 | a25 | 3 | CF4 | a22 | 0 | a22 m1 / CF4 | 组内闭环 |
| F25 s166 | a26 | 3 | CF4 | a21 | 0 | a21 m1 / CF4 | 组内闭环 |

核查要点：

- **mode3 目标全部存在于本场**，无 `target_actor` 缺失；目标怪均与 m3 子怪同属一个 CF 组，不存在「目标挂在另一组、该组不触发则链断」的跨组依赖（`spawn_gate.gd:503-511`，目标缺失/HP 字典缺键 fail-closed false，L504-510）。
- **mode2 自身框可达性**：2 只 m2 的框均非空且与父 CF 框相交；代码层另有兜底——框空或不交父框时，锚点钳制到父 CF 框内并取 48px 半框（`spawn_gate.gd` m2 判定前的回退逻辑），不存在「框不可达导致恒隐」的静态阻塞。
- **mode1（481 只）**：触发条件仅为父 CF 已触发（`spawn_gate.gd:497-499`），零自身几何；父 CF 触发后整组同帧显形。

### 1.3 额外阻塞排查清单（gate OFF 后仍可能卡住的点）

| # | 排查项 | 代码/数据证据 | 结论与置信度 |
|---|---|---|---|
| 1 | **entry grace 96px 起步门**：窄房走位不足 96px 则永不 armed，A 段 CF 触发整段挂起 | 常量 `ENTRY_GRACE_DISTANCE_DEFAULT=96.0`（`spawn_gate.gd:46`）；armed 判定 L246-249；evaluate 开头 L404-406；进房绑定 L429-431 | 【待验】塔房横向跨度 1360–1720px（CF 框 x 区间 50..1747），英雄出生 x 72..163，向右移动 ≥96px 即可 armed；从坐标看不构成窄房阻塞。但起步门对所有房同等生效，需真机走位复核（B H4 / P7） |
| 2 | **rec15=1 相机框相交**：CF 触发用相机世界矩形 ∩ CF 框 | `spawn_gate.gd:419-420`；相机矩形 `combat_arena.gd:639-647` | 【待验】塔内 14 个 rec15=1 CF（s149 CF2、s163 CF2/14、s164 CF2/13/14、s165 CF4/5、s166 CF4/5、s167 CF3/4、s168 CF3/4）；框横向覆盖大部分房间，相机随走位扫掠预期相交；宽屏/zoom/黑边边界需 P6 探针复核 |
| 3 | **mode2 框不可达** | 见 1.2 | 【事实】静态无阻塞；兜底回退存在 |
| 4 | **mode3 目标链要求目标先死** | `spawn_gate.gd:503-511` | 【事实】13 只 m3 目标均组内存在；s157 阈值 40000 的 HP 条件【待验】 |
| 5 | **共享门 / 共享出口** | 全库唯一共享出口 s75 a14（owner CF1 + 非 owner CF16）；塔内 27 个出口全部由非 owner CF 独占槽位 | 【事实】塔内无共享出口；共享出口问题不影响塔层（详见 §2.3） |
| 6 | **s168（F27）CF1 几何异常** | CF1 框 `[310,-279,1693,436]`，英雄出生 y=466；该框底边 436 在英雄地面线之上；CF1 子怪 y 254..379 | 【待验 / 静态疑点】rec15=0 用英雄点入框判定（`spawn_gate.gd:417-418`），英雄 y=466 不在 CF1 框内垂向范围；若实机英雄点始终进不去，owner CF1 组（a15/a16/a23/a27/a32/a36/a38）可能也不触发。此异常与归属门无关，gate ON/OFF 都需单独复核；建议真机或几何探针沿地面线核对 CF 框垂向覆盖 |
| 7 | **CF 框起点与出生点** | 多数 CF 框 x 起点 170..364，英雄出生 x 72..163 | 【假设】向右走位进入框内；未见出生点即被框覆盖的房间，不构成出生即触发差异 |

### 1.4 小结（问题 1）

- 【事实】规则层：gate OFF 后 495 只候选无归属阻塞；m2 框有效、m3 目标链组内闭环；唯一恒隐为 s164 a11 orphan。
- 【待验】实机可达性：entry grace armed、rec15=1 相机相交、s168 CF1 垂向框、s157 m3 阈值 40000 四项需补 headless 几何探针或真机走位闭环；在闭环前不能断言「495 只实机全部刷出」。
- 【假设】若上述四项均无阻塞，gate OFF 后塔层链式波次可按 m1 → m2/m3 顺序完整显形；旧「只有第一波」现象将消失。

---

## 2. 专项问题 2：撤销 Round12 owner-blocked 排除后，清房 remaining 是否覆盖全部 495 只？是否重现旧「卡页面 / 出口不开」？

### 2.1 remaining 覆盖分类（【事实】，探针 `probe_d2.gd` 直读 row4 / ai_machine）

清房计数谓词（`combat_arena.gd:555`）：

```
counts_for_clear = (not clear_excluded) and (boss_actor or machine.name 以 "e" 开头)
```

`boss_actor` = loot_type==2 或 enemy row[3][0]>=0（`stage_rules.gd:117-118`）；regular = loot∈{0,1} 且 machine 名以 e 开头（`stage_rules.gd:119-120`）。

塔 496 只分类结果：

| 分类 | 数量 | 明细 |
|---|---:|---|
| 撤销排除后计入 `remaining` | **493** | owner 组 128 只全部计数；非 owner 组计数 365 只 |
| 不计入清房 | 3 | ① s150 a7 `bHeiwuchang`（blocked，loot0，boss_actor=false，名 b 前缀）；② s164 a11 `dJiutanzi`（orphan 道具，breakable_prop）；③ s219 a22 `bLongwangHard`（blocked，loot0，boss_actor=false，名 b 前缀） |

- **【事实】撤销 R12 排除后，remaining 不会覆盖全部 495 只**：493/496 计数；上述 3 只中 2 只 b 系重怪即便刷出也不计 `remaining`、不卡清房，1 只为恒隐道具。
- **被挡首领登记**：非 owner 组内有 **11 只 `boss_actor=true`**（s148 a12、s151 a5/a6、s152 a6、s154 a4、s157 a3/a4、s160 a6、s163 a26、s166 a33、s168 a30）。R12 下它们被排除出首领登记（`combat_arena.gd:548-551`，`_has_live_boss` 跳过 `spawn_excluded` L674-677）；撤销排除后需回到首领登记，击杀计数 `_bosses_remaining`（L1432-1435），首领不清零则不触发 `_finish_boss_victory`。

### 2.2 CF 关门 → 出口释放路径复核（【事实】）

- 关门条件：CF 已触发且全部子怪死亡（`spawn_gate.gd:456-461`）；关门后遍历本 CF ok 槽写 `_released[target]`（L463-468）。**关门只释放本 CF 自己的槽位，不建 CF→CF 接力边**（B §2.3 C 段一致）。
- 出口释放判定 `is_exit_released`（`spawn_gate.gd:360-371`）：无 CF 槽 → 已释放；已 `_released` → 已释放；**仅当所有持有 CF 都 owner-blocked 才派生已释放**；任一可触发 CF 持有则仍 gated。
- **塔层出口**：27 个出口全部挂在非 owner CF 的 ok 槽（owner-CF 出口槽 = 0，D 第一轮程序化验证）。gate ON 下这些 CF 永不触发/关门，槽位恒锁，靠 R12「全 blocked 派生释放」放行；**gate OFF 后**，对应非 owner CF 随子怪击杀关门，槽位按 L465-467 正常释放，出口释放路径成立。
- **清房置位**：非 money 房 `remaining==0` → `cleared=true` 并刷新出口（`combat_arena.gd:789-792`）；出口可用 = cleared 且 remaining==0 且无存活首领（L671-677）。

### 2.3 共享出口 s75 a14（全库唯一）

- 【事实】s75 出口 a14 同时挂在 owner CF1（槽 18→14）与非 owner CF16（槽 18→14）；CF15 无 ok 槽。
- 释放时序：任一方 CF 关门即写 `_released[14]=true`（`spawn_gate.gd:465-467` 按目标 actor 写表，共享目标先到先得）；另一方后续关门不重复写。gate OFF 下两条链均可独立走到关门，共享出口不会被任一侧永久卡住。
- R12 现状：共享出口仍由可触发的 owner CF1 持有，不适用「全 blocked 派生释放」（`spawn_gate.gd:368-370`）；此保护逻辑在 gate OFF 下保留即可，无需改动。

### 2.4 旧「卡页面 / 出口不开」回退风险评估

旧卡死（R12 之前）的机制：被挡子怪计入 remaining 但永不出生/不死，remaining 不归零；其持有出口永不释放，门卡住。撤销 R12 排除后是否重现，取决于 gate OFF 后这些怪能否被实际触发并击杀：

| 风险点 | 机制 | 评估 |
|---|---|---|
| **counting 怪所在 CF 不触发** → 怪不出生、不死 → remaining 不归零 | m1 子怪仅靠父 CF 触发；若几何框/相机/起步门未满足，父 CF 不触发，整组 m1 恒隐 | 【待验】即 §1.3 四项几何疑点；若任一 counting 组卡在触发前，其计数怪会堵 remaining，旧 soft-lock 回归。这是撤销 R12 排除前必须先跑几何/走位探针的原因 |
| **m3 链断** → 目标不死则后续波次不显 | 目标组内闭环（§1.2）；若目标怪自身未触发，m3 子怪不显示也不死 | 【待验】同 §1.3；静态无跨组断链 |
| **首领未登记/未击杀** → `_bosses_remaining` 不清零，boss victory 不触发 | 11 只被挡首领撤销排除后回到登记 | 【事实】撤销排除需同步恢复首领登记；只恢复 remaining 计数、不恢复首领登记，仍会卡在首领判定 |
| **出口槽所属 CF 组未清完** → 出口仍 gated | 关门释放本 CF 槽（L463-468） | 【事实】塔出口随各组关门释放；若某组 counting 怪堵死，其出口槽不释放，对应出口不开——与旧卡死同源 |
| **money 补波循环** | money 房 remaining==0 且 `_money_wave` 非空时补发一波（`combat_arena.gd:678-692, 793-794`） | 【不适用塔层】见 §3.1 |

**小结（问题 2）**：

- 【事实】撤销 R12 排除后 remaining 计数 493/496（3 只不计数）；11 只被挡首领需同步恢复首领登记。
- 【事实】出口释放代码路径在 gate OFF 下成立：塔出口随非 owner CF 关门释放；共享出口 s75 任一侧关门即释放。
- 【假设 / 风险】旧「卡页面/出口不开」不会自动重现，**前提是** §1.3 几何触发链全部可达；若存在 counting 组触发不了，remaining 与出口槽会同时堵死，回归旧 soft-lock。建议修复顺序：先几何/清房探针确认可达 → 再回退归属门 → 同步撤销 R12 排除（含首领登记与出口派生排除），不要单独只撤排除。

---

## 3. 专项问题 3：倒计时 special（money / god_fight / boss_rush）是否存在真实漏刷？

### 3.0 前置事实

- 三类模式 `applies()` 排除，门控不建（`spawn_gate.gd:97-100`）；场景与 226 场零重叠。
- 探针现状缺口：此前 headless 探针以空载/合成 stage 进入，缺少 `active_stage` 的 kind/id/map_row/rounds/round 等字段，导致 ticks 为 -1、注入怪未生成；**下列「是否漏刷」均不能在现有探针结果上定论**。

### 3.1 招财 money（s287–291，表 45）

**场景数据（【事实】，`d2.json`）**：

| scene | 直出怪 | machine | boss | 计数 |
|---|---:|---|---|---|
| 287 | 14 | eGebuling | 否 | 全部计数 |
| 288 | 19 | eGebuling | 否 | 全部计数 |
| 289 | 19 | eGebuling | 否 | 全部计数 |
| 290 | 23 | eGebuling | 否 | 全部计数 |
| 291 | 24 | eGebuling | 否 | 全部计数 |

**代码路径（【事实】）**：

- 入口 `MoneyStageRules.entry_plan` 写 `active_stage={kind:"money", id:row, entry_scene, return_scene}`（`money_stage_rules.gd:21-42`）；时长 `money_ticks = 表45 row.values[3] × TICK_RATE/60`（L43-44）。
- 加载时计数怪进 `_money_wave`（`combat_arena.gd:404-406`）；清完一波 remaining==0 且波次清单非空 → `_respawn_money_wave()` 清空已死计数 fighter 后按清单重发（L678-692, L793-794）。
- tick 归零 → `cleared=true` 结算（L700-709）；money 房出口为系统补的 money_exit（L432-437）。

**是否漏刷**：

- 【事实】场景直出怪全部为计数 regular，无首领、无空壳槽；静态数据未见「排了怪但未进波次清单」的缺口。
- 【待验】补发循环是否逐波落地、`_spawn_total/_spawned/_spawn_elapsed`（L368-376, L560-562, L718-719）是否存在延迟/漏排，需带真实 `active_stage.kind="money"` 状态长时 tick 模拟。
- **验证所需状态 / 步骤**：
  1. 构造 `active_stage={kind:"money", id:<表45 row id>, entry_scene:287..291, return_scene:<城镇>}`，level 满足行等级要求；
  2. `load_room` 后逐 tick 记录 `remaining/_spawned/_spawn_total/_money_wave.size()/money_ticks`；
  3. 每击杀一波检查是否补发、补发数量与清单一致；跑到 ticks=0 结算；
  4. 对照原版录像核对波次数量与金币收益。

### 3.2 仙魔战 / 避敌 / 双鬼 god_fight（23 场景，表 33/34）

**场景数据（【事实】，`d2.json`）**：每场 1–2 只首领（boss_actor=true），无常规杂兵；场景清单 224/227/230/233/234/235/236/237/238/239/240/241/242/274/277/278/279/280/320/323/324/325/326。

**代码路径（【事实】）**：

- 入口 `GodFightRules.entry_plan` 写 `active_stage={kind:"god_fight", id:表33 row, map_row:表34 row, entry_scene, return_scene}`（`god_fight_rules.gd:22-39`）；时长 `god_fight_ticks = 表34 row.values[2] 帧`（L44-46）。
- 多房链：`has_room` 限定 scene ∈ [entry, entry+(2 if mode0 else 0)]（L40-43）；房内首领由场景 actor 直出；首领清零后 `_finish_boss_victory` 把 god_fight_ticks 置 0（`combat_arena.gd:1464-1467`），超时判定 `god_fight_ticks==0 and victory_ticks<0`（L839-840）。
- 跨房推进走脚本服务 / 出口传送（`main.gd:1733-1750, 1785`）。

**是否漏刷**：

- 【事实】单场场景内首领 actor 齐全；「后续怪不刷」在 god_fight 里更可能对应**跨房链未推进**（下一房首领未加载）或**下一房入口状态缺失**，而非单房内漏排。
- 【待验】探针此前合成 stage 缺 `map_row`，`duration()` 取不到表34 行 → `god_fight_ticks=-1`，超时/胜利分支未走；跨房 `has_room` 边界、出口脚本绑定是否正确，均未闭环。
- **验证所需状态 / 步骤**：
  1. 按 `offer(level,mode)` 选表33 行、`pick_map` 滚表34 行，构造完整 `active_stage`（含 map_row/entry_scene/return_scene）；
  2. 加载 entry 房，记录首领 ID/remaining/`_bosses_remaining`；击杀后检查是否按 `has_room` 边界推进到下一房、下一房首领是否生成；
  3. 逐房记录 god_fight_ticks 递减、超时结算与胜利结算分支；
  4. 对照原版录像核对房数、首领顺序与时限。

### 3.3 斗神连战 boss_rush（s239）

**代码路径（【事实】）**：

- 入口 `BossRushRules.entry_plan` 写 `active_stage={kind:"boss_rush", mode, rounds:route(mode), round:0, attributes, entry_scene:239, map_row:9}`（`boss_rush_rules.gd:61-74`）。
- `room()` 在 active 状态下**先过滤掉场景原生 type4 怪**，再按 `rounds[round]` 注入首领（actor id 100+，loot_type=2）（`boss_rush_rules.gd:89-131`）；原生 eBaiwuchang/bHeiwuchang 在真实 rush 中被剥离。
- 回合推进：出口 portal 标 `rush_exit`（`combat_arena.gd:413`）；`_finish_stage_exit` 非 final_round 时 `round += 1` 并重载 239（`main.gd:1775-1781`）；final_round 回城镇（L1776-1777）。
- 掉落按 `rounds[round][editor_id-100]` 取首领池（`combat_arena.gd:1492-1494`）。

**是否漏刷**：

- 【事实】s239 场景原生 2 只怪在真实 rush 下被剥离；注入首领来自 `rounds[round]`，**不在场景 actor 数据里**。探针不带 `rounds/round/attributes` 时看到的原生怪是剥离前状态，注入首领不可见，不能据此判断漏刷。
- 【待验】可能漏刷点：① `rounds`/`round` 缺失或 route 生成异常 → 注入首领为空；② rush_exit 出口未标识 → 回合不推进、停在首层；③ `attributes` 缺失导致 `boss_stats` 异常（`boss_rush_rules.gd:75-79`）。
- **验证所需状态 / 步骤**：
  1. 用 `entry_plan` 等价逻辑构造完整 rush state（mode/rounds/round=0/attributes/map_row=9）；
  2. 加载 239，核对注入首领 id 100+ 数量 = `rounds[0].size()`、data_id 与 BOSSES 表一致；
  3. 击杀后检查 rush_exit 出现、`round` 递增、下一轮首领替换；逐轮跑到 final_round 结算；
  4. 核对首领顺序、血量倍率（`hp_multiplier` L23-24）与掉落碎片。

### 3.4 倒计时专项小结

| 模式 | 静态数据缺口 | 现有探针能否判定漏刷 | 定性 |
|---|---|---|---|
| money | 无静态缺口；补发循环未模拟 | 不能 | 【待验】需带 money active_stage 长时 tick |
| god_fight | 单房首领齐全；跨房链/时限未模拟 | 不能 | 【待验】需完整 map_row stage 走多房链 |
| boss_rush | 注入首领不在场景数据；回合推进未模拟 | 不能 | 【待验】需完整 rounds/round state 验证注入与推进 |

**明确结论：现有仓库证据不足以认定 money/god_fight/boss_rush 存在真实漏刷；也不足以排除。** 三类模式走独立生成/结算路径，与主线 owner gate 是两套机制；在补齐上述真实 stage 状态探针前，不得把倒计时问题归因到归属门，也不得在报告里写成「已证实漏刷」。

---

## 4. 统一根因与修复投票（D 路立场）

### 4.1 根因分层

| 层级 | 结论 | 置信度 | 证据 |
|---|---|---|---|
| **主因（代码 + 静态数据，高置信）** | R10 owner gate 默认 true（`spawn_gate.gd:413-414`）把 `actor_index != hero.raw[19]` 的 CF 整组永久压制，其子怪恒隐；链式 m3 波次随父 CF 一并不显 | 高（代码 + 静态复算 + 真实 Arena 抽样 s111/s217/s145） | `spawn_gate.gd:331-347, 413-414, 487-511`；`arena_d.json`；`sim.json`；A §4、B §1.2 |
| **掩盖层（代码成立）** | R12 把被挡子怪排除出 remaining/首领登记/出口派生，owner 链清完即提前 cleared，表现为「怪没刷完就过关」 | 高（代码 + 静态） | `combat_arena.gd:398-405, 548-551, 555-556, 671-677, 1430-1435` |
| **未决前提（不能当事实）** | 归属门是否为原版忠实规则；hero.raw[19] 语义；非 owner CF 是否另有开门路径 | 低-中，待原版对照 | r8-1 数据契约 `cf_hero_owner_gate=false`、`cf_hero_rec19_source=runtime_unknown`；A §7.3 H1-H4；B H5 |
| **独立待查路径** | 倒计时三类模式的补发/跨房/回合推进 | 未定位 | §3 全节 |

### 4.2 D 路修复投票

| 投票项 | 主张 | 前置条件 | D 路意见 |
|---|---|---|---|
| **V1 · 回退归属门到基线（gate=false）** | 按 r8-1 数据契约旁路 owner 早退（`spawn_gate.gd:413-414` 开关置 false），并**同步**撤销 R12 排除：清房计数、首领登记、出口派生排除一并恢复 | 先跑 §1.3 几何/清房探针确认 counting 组可达，避免旧 soft-lock 回归 | **倾向赞成（第一候选）**。与数据契约默认值一致；可解释前两章正常（单 CF 两口径等价）与后期/塔漏刷（多 CF 被挡）。闭环 H1/H5 前以开关对照，不删门控代码 |
| **V2 · 保留归属门，修正 owner 判定** | 仅当原版对照证实归属门真实存在，再按正确字段/语义修正 owner 匹配 | 反汇编 0xab3406/+0x3a4 复核 + 原版实机轨迹 | **暂不投票**；现有证据不支持保留强制门 |
| **V3 · 倒计时专项独立闭环** | 不动门控代码；按 §3.1/3.2/3.3 步骤补 money/god/rush 真实 stage 探针，定位是否漏刷后再修 | 补齐 active_stage 状态构造 | **赞成**；与 V1 并行，不互相阻塞 |
| **V4 · 快照校验补 owner 资格复核** | `validate_snapshot` 不复核 CF 是否 owner 可触发（B H9）；被压制 CF 若落盘 triggered，恢复后仍显子怪 | 低优先 | **赞成补充**，随 V1 联动复核 |

**修复顺序建议（D 路）**：

1. 先补几何/清房可达性探针（塔 27 层 + 后期多 CF 房 s75/s79 等），确认 gate OFF 下 counting 组可触发、可击杀、出口可释放；
2. 开关级回退 owner gate=false，同步撤销 R12 三项排除（remaining / 首领 / 出口派生），真机走前段单 CF 房、后期多 CF 房、塔一层对照；
3. 并行推进 V3 倒计时专项探针；
4. 原版对照闭环 H1/H5 后，再决定归属门代码保留或删除。

---

## 5. 已证实事实 / 假设 / 待交叉验证清单

### 5.1 已证实事实

1. 塔 27 层 496 怪：owner 组 128、非 owner 组 367 + orphan 1；86 CF（22 层 3 CF、5 层 4 CF）；m5=0；owner 组内无 m3 链式波次。
2. gate OFF 规则层：m2 两只框有效；13 只 m3 目标均组内存在、无跨组依赖；orphan s164 a11 恒隐。
3. 撤销 R12 排除后塔 remaining 计数 493/496；不计数 3 只（s150 a7、s164 a11、s219 a22）；11 只被挡首领需恢复首领登记。
4. 塔 27 出口全由非 owner CF 槽位持有；gate OFF 下随 CF 关门释放；全库唯一共享出口 s75 a14，任一侧关门即释放。
5. 倒计时三模式门控不建；场景静态数据：money 全 eGebuling 计数杂兵；god 每场 1–2 首领；rush 注入首领不在场景数据、原生 type4 被剥离。
6. 出怪门控代码在 easy 与 original 分支无分叉（B §8 已核）。

### 5.2 假设

- gate OFF 且几何可达时，塔层链式波次可完整显形、清房与出口正常（§1.4、§2.4）。
- 后期普通房漏刷与塔同因（owner 压制 + R12 排除），数据占比随章节后移扩大（A §4.1）。
- 前两章被挡杂兵不影响通关感知，故用户感知「前两章正常」（B H10）。

### 5.3 待交叉验证（不得写成已证实）

1. 归属门是否原版强制规则（H1/H5）；hero.raw[19] 字段语义（H2）；非 owner CF 是否另有开门路径（H3）；多 CF 是否并行波次设计（H4）；挑战房是否限时（H5）。
2. 塔几何疑点：entry grace armed、rec15=1 相机相交、s168 CF1 垂向框、s157 m3 阈值 40000 与 a3 HP 关系。
3. 倒计时：money 补发波次落地、god_fight 跨房链与时限、boss_rush 首领注入与回合推进，是否真实漏刷。
4. 宽屏/zoom/黑边、碰撞走位方向、帧序、`ui_busy` 窗口对触发的影响（静态模拟未覆盖）。
5. 早期例外房 s20/s41/s47 的被挡组在原版是否本应并行触发。

### 5.4 产物路径

- 本稿：`/home/user/XYDS_work/audit_20261220/discussion_D.md`
- 分类数据：`/home/user/XYDS_work/audit_20261220/d2.json`（塔/money/god 敌人 machine/boss/计数分类）
- 探针：`/home/user/XYDS_work/build/dsxy/_audit_20261220/probe_d2.gd`
- 复现命令：
  ```bash
  /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless \
    --path /home/user/XYDS_work/build/dsxy \
    --script res://_audit_20261220/probe_d2.gd
  ```
