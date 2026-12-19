# B 线程：运行时 / 门控代码只读审计报告

- 审计对象仓库：`/home/user/XYDS_work/final/DSWS_01_源代码`（当前分支 `feature/easy-yuanbao-exp20`，与 `feature/original-spawn-system` 已逐文件 diff 核对）
- 审计范围：`domain/spawn_gate.gd`、`presentation/combat_arena.gd`、`services/save_validator.gd`，以及 `presentation/main.gd` 中相机/门控喂数路径、存档/场景加载链路
- 操作约束：只读审计 + 必要 headless 探针；未改仓库源码、未 commit/push、未启动游戏、未触发构建。
- 复用的静态探针产物（同目录，由并行线程产出，本报告仅只读引用）：`scene_rows.json`（226 场分章/分桶汇总）、`gate_audit.json`（逐场 CF/子怪可达性静态复算）、`arena_probe.json`（真实 Arena 空载 ticks 样本）、`catalog.json`（关卡目录与 kind/spawn_options）、`group_summary.json`（本线程分组汇总）。
- 数据基线：`docs/spawn_rework/analysis/spawn_runtime.json`（schema r8-1，226 场景）与 `assets/compiled/spawn_runtime.bin`；本轮未改数据。

## 0. 用户反馈与口径校正

用户反馈：
1. 前两章（龙宫、地狱）普通章节正常；
2. 第 3 章以后普通章节、倒计时章节：后续波次怪不刷，但房间提前过关；
3. 镇妖塔只有第一波。

口径校正（已纳入）：**正常参考仅限前两章普通章节**；前两章里的计时/挑战章节同样属于问题范围，不得标为正常。问题范围 = 前两章计时/挑战房 + 第 3 章以后全部普通章节 + 倒计时（money/god_fight/boss_rush）章节 + 镇妖塔。

用户波次定义（本报告沿用）：最先刷出的为第一波；由第一波状态/条件判定触发的怪为第二波；第 3/4 波同理链式触发。代码侧对应：父 CF 触发 → mode1 整组 / mode2 自身框 / mode3 目标 HP 或死亡；mode3 的目标链即链式波次。

---

## 1. 主结论（主表）

### 1.1 分组静态复算（226 门控候选场景；`group_summary.json` / `scene_rows.json`）

| 分组 | 房间数 | 门控敌总数 | owner 链可达 | 被压制（非 owner 子怪） | 被压制占比 | 含被压制怪的房间 |
|---|---:|---:|---:|---:|---:|---:|
| 前两章普通 | 30 | 256 | 214 | 18 | 7.0% | 2 / 30 |
| 挑战房（runtime 内 kind="" 的"挑战"场景） | 46 | 385 | 317 | 61 | 15.8% | 9 / 46 |
| 第 3 章以后普通 | 123 | 1153 | 625 | 457 | 39.6% | 75 / 123 |
| 镇妖塔 | 27 | 496 | 128 | 367 | 74.0% | 27 / 27 |

补充（`gate_audit.json` class_totals）：计时房 `timed_money` 3 场、`timed_godfight` 24 场、`timed_bossrush` 1 场 **gate_present=0**（门控不建，走 legacy 生成）；塔场可达 128 只全部是第一波（wave1=128，wave2plus=0）。

### 1.2 一句话根因链（待运行证据闭环，见 §6）

1. 默认 owner 门（Round 10）把 `CF.actor_index != 英雄 raw[19]` 的 CF 永久挡在触发外（`spawn_gate.gd:413-414`）；
2. 这些非 owner CF 的 real_cf 子怪恒隐，且链式 mode3 波次随父 CF 一并不显示（`spawn_gate.gd:487-511`）；
3. Round 12 又把这些被压制子怪排除出清房计数与首领登记（`combat_arena.gd:398-405, 548-556, 676, 1934-1937`），owner 链杀完后 `remaining` 即归零，房间提前 cleared（`combat_arena.gd:789-792`）；
4. 数据分布上，前两章普通房几乎所有怪都挂在 owner CF 下，后期普通房约四成、塔约七成挂在非 owner CF 下——同一套代码，数据结构从第 3 章起发生变化，这是"前两章正常、后续漏刷"的直接静态对应。

> 关键保留：owner 门判定本身是否忠实原版，证据尚不充分（见 H5）。若原版后期章节/塔的非 owner CF 本应触发，则 Round 10 owner 门 + Round 12 清房排除共同构成了本 bug；在原版对照闭环前，不能把"非 owner 子怪永不出生"当成已证实语义。

---

## 2. 门控触发链重建（代码路径）

### 2.1 门控是否建立（`SpawnGate.applies`，`spawn_gate.gd:92-107`）

| 条件 | 行号 | 结果 |
|---|---|---|
| `room.flags != 4` | L93-94 | 不建门控 |
| stage 带 `spawn_options`（legacy 倍率波次） | L95-96 | 不建门控 |
| stage kind ∈ {money, god_fight, boss_rush} | L97-98 | 不建门控 |
| `BossRushRules.active(state)` | L99-100 | 不建门控 |
| `trial_skill_ids` 试练 | L101-102 | 不建门控 |
| 训练房 / 序章 / 结尾 | L103-106 | 不建门控 |
| `find_scene` 为空（runtime 无此场景） | L107 | 不建门控 |

实测对照（`gate_audit.json`）：s287（money）、s224（god_fight）、s239（boss_rush）均 `gate_present=false, reason=special_kind, legacy_direct=14/1/2`，即倒计时章节根本不走本门控代码。

### 2.2 门控创建与 owner 注入（`spawn_gate.gd:141-200`）

- `create()` L141-154：取 `hero_owner_index = hero_owner_index_from_room(...)`（L148）；**owner_index < 0 时 fail-open 到 `cf_hero_owner_gate=false` 基线**（L152-153），防止数据缺口封死整房。
- `hero_owner_index_from_room` L112-138：在 room actors 里找 `object_types[type][4]==3`（英雄大类）的演员，读 `values[19]`；找不到回退 `id==0` 演员的 `values[19]`；都没有返回 -1。
- `setup()` L157-200：
  - CF owner 取值：默认 `cf_id`；若 CF 带 `owner_gate.hero_attr19_must_equal` 则覆盖（L180-183）；
  - ok 槽收集 `status=="ok"` 且 `target_actor != null` 的目标（L171-179），同时登记 `_cf_of_exit` / `_exit_cfs`；
  - 子怪挂接：`parent_class=="real_cf"` 且父 actor 在 `_cfs` 中，追加到父 CF `children`（L197-200）。

### 2.3 每 tick 评估（`evaluate`，`spawn_gate.gd:397-475`）

**A 段 · CF 一次性触发**（L408-422）：
- 起步门未 armed 时整段跳过（L404-406，详见 §2.5）；
- 已触发过的 CF 跳过（L410-411）；
- **owner 早退**：`cf_hero_owner_gate && owner_index != hero_owner_index` 直接 `continue`（L413-414），不进几何判定、不置触发位；
- `rec15==0`：英雄点 ∈ CF 框（闭区间，L417-418, `box_contains` L515-516）；
- `rec15==1`：相机世界矩形 ∩ CF 框（L419-420, `box_intersects` L519-520）；
- 命中写 `_triggered[cf_id]=true`（L421-422）。

**B 段 · 逐怪显隐**（L427-451）：
- 死亡跳过（L429, L431）；`hidden_orphan / dead_hidden` 恒隐（L432-433, L480-481）；
- mode2 已一次性闩 → 直接 visible（L436-437）；mode3 已闩 → 直接 visible（L438-439）；
- 否则 `_enemy_should_show`（L440）；命中后 mode3 写 `_mode3_latched`（L442-443），mode2 在非 rehide 时写 `_mode2_latched`（L444-445）；
- 显隐差分写入 `show/hide`（L446-451）。

**`_enemy_should_show` 父级与 mode 规则**（L478-512）：

| mode | 判定 | 行号 |
|---|---|---|
| 5 | 非死即显（不看父级） | L483-484 |
| 1 | 父 real_cf 已触发（零几何，整组同帧） | L487-488, L497-499 |
| 2 | 父已触发 + 英雄点 ∈ 自身 2D 框（闭区间） | L500-502 |
| 3 | 父已触发 + 目标死亡 或 目标当前 HP ≤ threshold（含等号；th=0 即目标死亡） | L503-511 |
| dual 父 | 父怪死亡即触发 | L489-491 |
| 无父级 | fail-closed 隐藏 | L492-493 |

mode3 细节：`target_actor==null` → false（L504-505）；目标已死 → true（L507-508）；`hp_by_actor` 缺目标键 → **fail-closed false**（L509-510）；否则比 HP（L511）。

**C 段 · 关门与出口释放**（L453-468）：
- 已闭 / 未触发 / `ui_busy` → 跳过（L454）；
- 任一子怪未死 → 不关（L456-461）；
- 全死 → `_closed[cf_id]=true`（L463-464），遍历本 CF slots 写 `_released[target]`（L465-468）；**关门只释放本 CF ok 槽，不建 CF→CF 接力边**。

### 2.4 清房统计 / 首领登记 / 出口（`combat_arena.gd`）

- 加载建怪：`gate_excluded = has_enemy(id) && is_clear_excluded(id)`（L398-399）；排除怪 `waiting_for_activation=true` 并 `hide()`（L400-403）；只有 `counts_for_clear` 为真才计入 `remaining`（L404-405），并在 money 房进 `_money_wave`（L406）。
- `_add_enemy` L515-559：首领登记 `_bosses_registered/_bosses_remaining` 仅在 `!clear_excluded && loot_type==2` 时（L548-551）；`counts_for_clear` = `(not clear_excluded) && (boss_actor || 机器名以 "e" 开头)`（L555）；`clear_excluded` 时写 `spawn_excluded=true`（L556）。
- 死亡递减：`counts_for_clear` 才 `remaining -= 1`（L1430-1431）；`loot_type==2` 才 `_bosses_remaining -= 1`（L1432-1433）；首领清零且出怪完毕 → `_finish_boss_victory`（L1434-1435）。
- 出口可用：`exits_available()` = `cleared` 且 `remaining==0`（money_ticks==0 除外）且无存活首领（L671-673）；`_has_live_boss` 跳过 `spawn_excluded` 首领（L674-677）。
- 出口释放判定：`_exit_released` → `spawn_gate.is_exit_released(actor)`（L627-629）；`is_exit_released`（`spawn_gate.gd:360-371`）：无 CF 槽 → 已释放；已 `_released` → 已释放；**仅当所有 owning CF 都 owner-blocked 才派生已释放**；任一可触发 owner CF 持有则仍 gated。
- 清房置位：非 money 房 `remaining==0` → `cleared=true` 并刷新出口（L789-792）；money 房 `remaining==0` 且 `_money_wave` 非空 → 补一波（L793-794, `_respawn_money_wave` L678-692）。

### 2.5 起步门（entry grace，Round 11）与相机视口

- 常量：`ENTRY_GRACE_DISTANCE_DEFAULT=96.0`（`spawn_gate.gd:46`）；`0.0` 为原版忠实档（L45 注释）。
- 状态：`_entry_anchor/_entry_anchor_bound/_entry_armed`（L57-59）；`begin_entry(hero_point)` 绑锚点，`armed = grace<=0`（L246-249）；`set_entry_anchor` 只重绑锚点、不改 armed（L253-255）；`entry_anchor_reset` 重置为 armed=true（L238-241）。
- `evaluate` 开头：已绑锚点且未 armed 时，英雄距锚点 ≥96px 才置 armed（L404-406）；armed 前 A 段整段挂起；B 段 mode5 / override 不受起步门影响（L427-451 无 armed 判据）。
- 加载喂数：`load_room` 在 `constrain_position` 后 `camera_center=hero.position; begin_entry(hero.position)`（L429-431）。
- 相机矩形：`set_camera_view` 接收真实视口/zoom，非法值回退 1280×720 / zoom1（L630-638）；`camera_world_rect()` 按 `half = view_size/(2*zoom)` 推世界矩形（L639-647）；`main.gd` 每帧在 `world.tick` 前同步（`main.gd:411`），恢复路径在 `world.restore` 前同步（`main.gd:176`）。

### 2.6 快照 v5 / 恢复 / 校验

- 快照字段：`version/triggered/closed/mode3_latched/mode2_latched/entry_armed`（`snapshot` L523-545）；版本常量 L34-38。
- 恢复 `restore_state` L548-609：版本须为 1–5（L557）；数组键类型严格（L559-561）；`entry_armed` 非 bool 拒绝（L562-563）；v5 读 `entry_armed`，v1–v4 一律强制 armed=true（L567）；`closed` 重建时连带置 `triggered`（L574-580）并重建出口释放（L581-583）；v5/v4 恢复 mode3/mode2 闩（L584-591），v3 仅 mode3（L592-596），v2 从 `spawned` 迁移（L597-608）。
- 校验 `validate_snapshot` L633-712：白名单按版本；触发/关门 id 必须存在于场景、不重复、`closed⊆triggered`；闩 id 必须是对应 mode 且非 hidden override（L715-740）。**校验不复核该 CF 是否 owner 可触发**。
- Arena 恢复：`restore_state(saved.spawn_gate ?? default)` → `set_entry_anchor(hero.position)` → `_step_spawn_gate()`（`combat_arena.gd:1967-1970`）；快照写入 L1824。
- 存档校验侧：`gate_expected = SpawnGate.applies(...)`（`save_validator.gd:374`）；门控场景缺 `spawn_gate` 用默认快照再校验（L377-379）；非门控场景带 `spawn_gate` 拒绝（L381-382）；登记首领 id 时跳过 `is_clear_excluded` 演员（L393, L403-404）。

---

## 3. 样本逐字段走查

### 3.1 早期正常样本：s9 陈塘村副本1（第 1 章普通，hero raw19=2）

来源：`gate_audit.json` / `scene_rows.json`；静态复算 `en=9, ow=7, no=0`。

- CF：`CF2 owner=2, blocked=false, rec15=0, 槽→出口9, 子=[3,4,5,6,7,8,15]`。
- 子怪：

| actor | mode | 父 | 目标 | 阈值 | 静态可达 | 说明 |
|---|---|---|---|---|---|---|
| a3 | 2 | CF2 | — | 0 | 待自身框 | owner 链 mode2 |
| a4 | 2 | CF2 | — | 0 | 待自身框 | owner 链 mode2 |
| a15 | 2 | CF2 | — | 0 | 可达 | owner 链 mode2 |
| a5 | 3 | CF2 | a3 | 0 | 可达 | 第二波：a3 死/低血后显 |
| a6 | 3 | CF2 | a4 | 0 | 可达 | 第二波 |
| a7 | 3 | CF2 | a15 | 0 | 可达 | 第二波 |
| a8 | 3 | CF2 | a15 | 0 | 可达 | 第二波 |
| a20 | 5 | — | — | — | 可达 | 恒显 |
| a21 | 5 | — | — | — | 可达 | 恒显 |

状态链：进房 → 起步门 96px 后 armed → 英雄点进 CF2 框 → CF2 触发 → a15 等 mode2 进框显形 → 击杀 a3/a4/a15 后 mode3 第二波按死亡/低血显形。整链都在 owner CF2 下，无被压制怪。`arena_probe.json` 空载样本 s9：remaining=7、119 ticks 后可见 [20,21]（mode5；探针未走位触发 CF2，mode2/3 未显形属探针限制，不代表实机）。

### 3.2 后期普通样本 A：s111 万妖洞1（第 5 章普通，hero raw19=1）

静态复算 `en=18, ow=2, no=6`（`gate_audit.json`）。

| CF | owner | blocked | rec15 | 槽 | 子怪 |
|---|---|---|---|---|---|
| CF1 | 1 | 否 | 0 | — | 5, 6 |
| CF8 | 8 | **是** | 0 | — | 7, 10, 11 |
| CF9 | 9 | **是** | 0 | 15 | 12, 13, 14 |

- 可达：a5/a6（CF1 下 mode2）。
- 被压制且排除清房：a7/a10/a11（CF8 mode1）、a12/a13/a14（CF9 mode1），原因 `owner_blocked_parent`（`spawn_gate.gd:339-347, 353-354`）。
- 出口 15 只由 blocked CF9 持有 → 按 Round 12 派生已释放（`spawn_gate.gd:360-371`）。
- 代码状态：CF8/CF9 在 A 段 owner 早退（L413-414）永不 `_triggered`；其子怪 B 段父级未触发（L494-495）恒隐；加载时 `is_clear_excluded=true` → 不计 `remaining`、不登记首领（`combat_arena.gd:398-405, 548-556`）。owner 链 a5/a6 清完后 `remaining` 归零，房间提前 cleared，6 只怪全程未刷。

### 3.3 后期普通样本 B：s247 万妖集结1（第 6 章普通，hero raw19=1）

| CF | owner | blocked | 子怪 | 槽 |
|---|---|---|---|---|
| CF1 | 1 | 否 | 3, 6 | — |
| CF4 | 4 | 是 | 2, 8, 9 | — |
| CF5 | 5 | 是 | 7, 10, 11 | 12 |

静态 `reachable=2, excluded=6`；出口 12 由 blocked CF5 派生释放。结构与 s111 同型。

### 3.4 镇妖塔样本：s217 塔1 层（hero raw19=9）、s218 塔2 层（hero raw19=12）

s217：

| CF | owner | blocked | 子怪 | 槽 |
|---|---|---|---|---|
| CF9 | 9 | 否 | 3, 4, 13, 14 | — |
| CF2 | 2 | 是 | 5, 6, 12, 15, 18 | 19 |
| CF8 | 8 | 是 | 7, 10, 11, 16, 17 | — |

- 可达仅 a3/a4/a13/a14（owner CF9 mode1，第一波）；其余 10 只被压制排除。
- s218：owner CF12 子 9,10,15,16（可达 4）；blocked CF2 子 7,8,17,18,19,20（槽 6）、blocked CF11 子 3,4,5,13,14（排除 11）。
- 与"塔只有第一波"吻合：可达集合里没有任何 mode3 链式第二波（`gate_audit.json` 塔场 wave1=128 / wave2plus=0）。塔 27/27 房都含被压制怪，被压制占比 74.0%。

### 3.5 倒计时章节样本（gate 不建，legacy 路径）

| 场景 | kind | gate | legacy 直达怪 | 说明 |
|---|---|---|---|---|
| s287 | money | false | 14 | `money_ticks=1600`（`arena_probe.json`）；走房间直出怪 + `_money_wave` 补波（`combat_arena.gd:406, 678-692, 793-794`） |
| s224 | god_fight | false | 1 | 斗神计时房，legacy 生成 |
| s239 | boss_rush | false | 2 | 连战房，`BossRushRules.room` 注入首领（`boss_rush_rules.gd:89-131`） |

结论：倒计时房的波次问题**不在本门控代码内**；若实机表现为漏刷，需另查 legacy 直出怪、`spawn_slots/spawn_due`（`stage_rules.gd:121-140`）、money 波次登记与 `remaining` 联动（见 §5 P4）。

### 3.6 反例与保留项（前两章已带同款数据结构）

不能把"owner 压制"说成只在后期出现：

- s47 枉死城1（第 2 章普通，hero=24）：CF1/CF23 blocked，14 只被压制；owner CF24 仅 6 只可达。
- s41 黄泉路1（第 2 章普通，hero=13）：CF6 blocked，4 只被压制。
- s20 龙宫前殿3（第 1 章，hero=29）：CF8/CF22 blocked，14 只被压制；owner CF29 仅 6 只可达（Round 12 文档主样本）。

即早期普通房也存在少量非 owner 组；差异是**占比与波及面**（7.0% vs 39.6% vs 74.0%），而非早期完全没有。用户感知"前两章正常"可能与被压制怪多为杂兵、不挡通关有关，这点需运行探针确认（§5）。

---

## 4. 假设清单（含置信度与证据）

| # | 假设 | 状态 | 代码/数据证据 | 置信度 |
|---|---|---|---|---|
| H1 | owner 门默认 true 下，非 owner CF 永不触发，其 real_cf 子怪恒隐 | 代码成立；分布由静态数据支持 | `spawn_gate.gd:413-414, 487-495`；分组占比 §1.1 | 高（代码+静态） |
| H2 | Round 12 排除使被压制子怪不计清房/不计首领，owner 链清完即提前过关 | 代码成立 | `combat_arena.gd:398-405, 548-556, 676, 1430-1433, 1934-1937`；清房 L789-792 | 高（代码+静态） |
| H3 | 链式 mode3 波次挂在父 CF 上；父 CF 被压制则整条第二/三波不显示 | 代码成立；后期/塔表现吻合静态复算 | `spawn_gate.gd:487-511`；塔 wave2plus=0 | 中高（静态，未真机击杀链复现） |
| H4 | 起步门 96px 在进房首帧挂起全部 CF 触发；窄房/走位不足时 owner CF 一直不 armed | 代码成立 | `spawn_gate.gd:46, 404-406, 246-249`；`combat_arena.gd:429-431` | 中（对所有房同等生效，非章节差异来源） |
| H5 | **owner 门语义本身可能不忠实原版**：后期章节/塔的非 owner CF 在原版或许本应触发；当前判定来自单点二进制取证，资料包未明文 | 未证实，是首要根因候选 | 取证口径见 `06_第10轮…md` §1.1；证据缺口见 `08_第12轮…md` §1.3 | 低-中（待原版运行对照） |
| H6 | 倒计时（money/god_fight/boss_rush）房漏刷来自 legacy 生成路径，与门控无关 | 代码上 gate 不建已证实；具体 legacy 漏刷点未查 | `spawn_gate.gd:97-100`；`gate_audit.json` special_kind；`stage_rules.gd:121-140` | 中（路径分离已证实，根因未定位） |
| H7 | mode3 目标不在 `hp_by_actor` 时 fail-closed 隐藏；目标怪尚未入 fighters 时可能误隐藏后续波 | 代码观察 | `spawn_gate.gd:509-510` | 低（需运行时序探针） |
| H8 | `ui_busy`（菜单/overlay 打开）期间 CF 不关门、不释放出口 | 代码观察 | `spawn_gate.gd:454`；喂数 `main.gd:412` | 中 |
| H9 | 快照校验不复核 owner 资格；被压制 CF 若落盘为 triggered，恢复后仍会显子怪 | 代码观察 | `spawn_gate.gd:633-712`（无 owner 复核）；恢复 L568-583 | 低-中（探针可证伪） |
| H10 | 早期普通房被压制杂兵不影响用户通关感知，故"前两章正常" | 推断 | s47/s41/s20 反例 §3.6 | 低（需真机对照） |

---

## 5. 判别性探针建议（只读、headless，不改源码）

1. **P1 · 门控双轨逐房可达性复算**（最高优先）：对 226 场景分别以 `gate=true`（默认）与 `gate=false`（基线，`set_cf_hero_owner_gate(false)`）建真实 `CombatArena`，模拟走位进入每个 CF 框（rec15=0 点框 / rec15=1 相机框），逐 tick 记录 `triggered/visible/remaining/cleared/exit_released`。对比两轨：若 `gate=false` 后期房/塔后续波次正常显形且清房计数恢复，即坐实 H1/H2；同时复核 s47/s41/s20 早期反例。
2. **P2 · raw19 / owner 判定复核**：dump 每房 a0（cat3 演员）`values[0]/values[19]`、各 CF `actor_index` 与 `owner_gate.hero_attr19_must_equal`，核对 `hero_owner_index_from_room` 未在类型表缺失、id=0 回退、多英雄演员等情况下取错 owner（`spawn_gate.gd:112-138`）。
3. **P3 · 原版对照（闭环 H5）**：在原版包/原版存档上观测后期普通房（万妖洞、昆仑、兜率宫）与塔层里非 owner CF 子怪是否显示、是否计入清房；记录原版 CF 触发位（+0x3a4）与子怪显隐。这是判断 owner 门应保留还是回退的决定性证据。
4. **P4 · 计时房 legacy 波次探针**：对 s287/s224/s239 走 legacy 流程，记录 `_spawn_total/_spawned/_spawn_elapsed`、`_money_wave` 内容、`remaining` 逐 tick 变化、补波是否触发；核对 `StageRules.spawn_slots/spawn_due` 与房间直出怪是否漏排（`stage_rules.gd:121-140`，`combat_arena.gd:368-376, 560-568, 678-692, 793-794`）。
5. **P5 · 快照 owner 资格探针**：人为把 blocked CF 写入 `triggered` 落 v5 快照，过 `validate_snapshot` 与 `restore_state`，观察其子怪是否显形（验证 H9）；另测 v1–v4 旧档 `entry_armed` 强制 armed 路径。
6. **P6 · 相机/宽屏探针**：在 1280×720、1560×720、1600×720、1280×960/zoom1.176 下计算 rec15=1 CF 的世界矩形相交边界，核对 `camera_world_rect`（`combat_arena.gd:639-647`）与真机视口/黑边。
7. **P7 · 起步门可达性探针**：逐房记录 entry 锚点到各 owner CF 框的最短水平距离与 96px 关系；窄房/碰撞约束下是否存在走位不足 96px 导致永不 armed（验证 H4）。

---

## 6. 尚无运行证据的结论（不得当作已证实）

- 后期普通房/塔"提前过关、后续波次不刷"的真机时序与 `remaining/cleared/出口` 取值：云主机探针仅空载 ticks，未模拟走位与击杀链；`arena_probe.json` 中后期房 `remaining=2/2/2`、塔 `remaining=4/4` 是空载初值，不代表清房终态。
- 塔 27 层逐层波次行为、被压制怪的首领/杂兵属性分布。
- 倒计时房（money/god_fight/boss_rush）漏刷的具体 legacy 根因；本报告只确认它们不走门控。
- owner 门是否为原版忠实语义（H5）：缺原版运行期对照；Round 10 结论基于二进制单点取证与静态快照。
- 宽屏/4:3/真机 zoom、黑边、碰撞走位方向、帧序与 `ui_busy` 窗口对触发的影响（静态模拟未覆盖，与 `07_第11轮…md` §5 风险一致）。
- 早期普通房被压制杂兵是否被用户感知为"正常"（H10）。

---

## 7. Round 10 / 11 / 12 规则逐项裁决建议

| 轮次 | 规则 | 代码位置 | 当前判断 | 建议 |
|---|---|---|---|---|
| R10 | owner 门（`cf_hero_owner_gate=true`，非 owner CF 不触发不接力） | `spawn_gate.gd:413-414, 331-336` | **忠实性证据不足**；静态数据显示后期/塔大量怪挂非 owner CF，是漏刷首要嫌疑 | 先跑 P1/P3 闭环；若原版非 owner CF 可触发，应撤销 owner 早退或修正 owner 判定；闭环前可按场景/开关临时回退 `gate=false` 基线对照 |
| R10 | mode2 一次性闩（离框不重隐） | `spawn_gate.gd:436-437, 444-445` | 有原版取证，语义明确 | 保留；`mode2_rehide_on_leave=true` 仅作基线开关 |
| R10 | rec15=1 真实相机世界矩形 | `spawn_gate.gd:419-420`; `combat_arena.gd:639-647` | 实现正确 | 保留；P6 复核宽屏边界 |
| R11 | entry grace 96px 起步门 | `spawn_gate.gd:46, 404-406`; `combat_arena.gd:429-431` | 可玩默认，非原版还原；对所有房同等生效 | 保留但跑 P7 验证窄房可达；忠实档置 0.0 |
| R11 | 快照 v5 + `entry_armed` + v1–v4 兼容 | `spawn_gate.gd:523-609, 633-712` | 结构自洽 | 保留；补 P5 快照探针 |
| R12 | 非 owner 子怪排除清房/首领登记（`counts_for_clear=false/spawn_excluded`） | `combat_arena.gd:398-405, 548-556, 676, 1934-1937`; `save_validator.gd:393, 403-404` | 防卡死工程取舍；在 owner 门未证实前，它把"漏刷"掩盖成"提前过关" | 若 R10 判定回退，应同步撤销该排除，让这些怪回到清房计数并走正常触发；排除谓词本身（hidden override）保留 |
| R12 | 全 blocked 独占出口派生释放；共享出口仍 gated | `spawn_gate.gd:360-371` | 逻辑与 R10 联动；共享出口保护正确 | 随 R10 结论联动；共享出口规则保留 |
| R12 | 非 owner 子怪不进锁存/不参与 mode3 目标判定 | `spawn_gate.gd:612-629` | 与排除一致 | 随 R10 联动 |

---

## 8. 分支差异核对（easy `feature/easy-yuanbao-exp20` vs `feature/original-spawn-system`）

`git diff feature/original-spawn-system feature/easy-yuanbao-exp20`：

- `domain/spawn_gate.gd`：**0 行差异**，门控规则两分支完全一致。
- `presentation/combat_arena.gd`：1 行差异（L1450 击杀经验改用 `GroundLootRules.kill_experience`），与出怪门控、清房计数、出口释放无关。
- `services/save_validator.gd`：9 行差异（元宝领取字段停用注释；斗魂时长 `duration_multiplier` 校验），不涉及 `spawn_gate` 快照校验路径（L374-404 两分支一致）。
- `presentation/main.gd`：78 行差异，grep 门控/相机/起步门相关项仅命中元宝入口 `_show_coin_gift_entry`，无相机同步或门控改动（`main.gd:176, 411-412` 两分支一致）。
- 其余差异为 easy 难度数值、斗魂时长倍率、元宝/充值、UI 文案与对应测试，不影响出怪链。

结论：**出怪相关门控代码在 easy 与 original 分支之间没有分叉**；本报告的代码结论对两分支同样成立。

---

## 9. 审计局限

- 未启动游戏、未跑真机；所有"可达/被压制"为静态复算 + headless 空载探针，未做走位/击杀链时序复现。
- 场景 plain JSON 与部分 actor 文本字段不在仓库文本数据内（沿用 `08_第12轮…md` §5 数据缺口说明）；出口物理必经路径由关卡图决定，代码层无法完全确认。
- 分组标签（early/late/challenge/tower）基于 `scene_rows.json` 章节名与场景名启发式归类；`gate_audit.json` 的 class 标签与之略有出入，引用时以场景号为准。
