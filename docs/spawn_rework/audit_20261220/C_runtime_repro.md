# 子线程 C：运行时模拟 / 复现报告（headless 探针与可达流模拟）

## 0. 元信息

| 项 | 值 |
|---|---|
| 仓库 | `/home/user/XYDS_work/final/DSWS_01_源代码` |
| 分支 / HEAD | `feature/easy-yuanbao-exp20` / `ceb9e0a2fd0a01af92f62a8f3dacf0a29a28bdcf` |
| Godot | `/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`（4.7.2 stable） |
| 测试工程 | `/home/user/XYDS_work/build/dsxy`（与源码 compiled bins 一致，md5 相同） |
| 探针目录 | `/home/user/XYDS_work/build/dsxy/_audit_20261220/` |
| 产物 | 本报告 `C_runtime_repro.md`；机器可读结果 `C_runtime_repro.json` |
| 约束遵守 | 未改仓库源码、未 commit/push、未启动图形游戏、未触发构建；仅 headless 运行探针与真实逻辑模拟 |

## 1. 主结论（先看这张表）

口径已按范围更正：**参考样本 = 前两章普通章节**；**异常 = 前两章计时/特殊场次 + 第 3 章以后所有普通章节 + 倒计时场次 + 镇妖塔**。前两章计时场次归入异常单独列类，未当参考。

| 分类 | 场景数 | 门控在场 | 门控怪总数 | 硬锁漏刷(owner 不匹配) | 条件门未证实 | 默认隐藏 | 可达 | 被排除清房 | 被锁 CF 数 | 第 1 波 | 第 2 波及以后 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A 前两章普通（参考） | 46 | 46 | 384 | 32 | 55 | 2 | 295 | 34 | 5 | 117 | 178 |
| B 第 3 章以后普通（异常） | 153 | 152 | 1401 | **504** | 136 | 15 | 746 | **519** | 148 | 382 | 364 |
| C1 倒计时·招财（money） | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | — | — |
| C2 倒计时·仙魔战（god_fight） | 24 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | — | — |
| C3 连战（boss_rush） | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | — | — |
| D 镇妖塔（异常） | 27 | 27 | 496 | **367** | 0 | 1 | 128 | **368** | 59 | 128 | **0** |

对账：主线硬锁 32 + 504 = **536**，塔 367，合计 **903**；与仓库文档 `docs/spawn_rework/09_低难度分支说明_20261218.md` §1.4 记录的 903 只 owner 排除怪一致。

一句话带走：**代码是同一套；早期首通房基本是单 CF 且 owner 与英雄归属匹配，整组刷出；第 3 章以后与塔房多为多 CF，归属门打开状态下只有 owner==英雄 raw19 的那一组可触发，其余组被锁、子怪不计入清房，主人组清完即 `remaining=0` 提前过关，被锁波次永不刷出。**

## 2. 分类口径与判定依据

- **A 前两章普通**：regions 东海龙宫（quest 1–6）、地府（quest 7–14），`kind=""` 的普通战斗房。
- **B 第 3 章以后普通**：万妖洞、金山寺、南天门、昆仑山、兜率宫及 quest 98–114 挑战循环，`kind=""`。
- **C 倒计时/特殊场次**：
  - money（招财）：场景 287/288/289，表 45 驱动；
  - god_fight（仙魔战/避敌锋芒/双鬼敲门）：表 34 地图 224/227/230/233 等 24 场；
  - boss_rush（连战）：场景 239。
  - 三类在 `SpawnGate.applies()` 中被 `SPECIAL_KINDS` 排除（`spawn_gate.gd:97`），走 legacy 直出/路线流程，不挂出怪门控。
- **D 镇妖塔**：catalog `tower.floors` 27 层（217…168），`kind="tower"`，不在 `SPECIAL_KINDS` 内，挂出怪门控。
- 注：仓库主线 stages 内**没有**独立的“主线倒计时”字段；仓库内可识别的倒计时机制只存在于 money / god_fight 两类 `ticks` 倒计时。

## 3. 可复现命令

工程根目录 `/home/user/XYDS_work/build/dsxy`，Godot 二进制见 §0。所有探针 `extends SceneTree`，headless 直接跑，不改源码。

```bash
cd /home/user/XYDS_work/build/dsxy
GODOT=/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64

# 3.1 目录与阶段目录转储（regions / tower / 特殊场次 / runtime 概览）
$GODOT --headless --path . --script res://_audit_20261220/dump_catalog.gd \
  -- /home/user/XYDS_work/audit_20261220/catalog.json

# 3.2 全库门控可达性模拟（主表数据源 gate_audit.json）
$GODOT --headless --path . --script res://_audit_20261220/analyze_gates.gd \
  -- /home/user/XYDS_work/audit_20261220/gate_audit.json

# 3.3 抽样场景原始链路由（hero raw19 / CF owner_gate / enemy mode-parent-target）
$GODOT --headless --path . --script res://_audit_20261220/dump_detail.gd \
  > /home/user/XYDS_work/audit_20261220/detail_dump.txt

# 3.4 特殊/塔房间 actor 清单
$GODOT --headless --path . --script res://_audit_20261220/dump_special.gd \
  > /home/user/XYDS_work/audit_20261220/special_dump.txt

# 3.5 真实 CombatArena.load_room headless 冒烟（计数/清房/出口/计时）
$GODOT --headless --path . --script res://_audit_20261220/probe_arena.gd \
  -- /home/user/XYDS_work/audit_20261220/arena_probe.json \
  > /home/user/XYDS_work/audit_20261220/arena_probe.log 2>&1

# 3.6 汇总为 C_runtime_repro.json（纯本地 Python，不依赖 Godot）
python3 /home/user/XYDS_work/build/dsxy/_audit_20261220/consolidate.py
```

## 4. 探针方法与噪声边界（务必区分）

### 4.1 两层模拟

1. **逻辑层可达流模拟**（主依据）：对每个目标场景读取真实房间数据 `scenes/<id>.json` 与真实 `spawn_runtime.json`，调用真实 `SpawnGate.create(lib, id, room, state, stage)` 建门控；用房间 actor 点位 + CF 框角点 + 子怪框角点构成候选英雄走位集，相机矩形按 1280×720 随点位扫掠；分三阶段评估：
   - 阶段 A：几何/触发扫掠，无击杀 → 记为第 1 波；
   - 阶段 B：击杀阶段 A 怪、强制 mode3 目标死亡，重扫 → 记为第 2 波；
   - 阶段 C：再杀阶段 B 怪，重扫 → 记为第 3/4 波。
   逐怪记录：mode、parent_class、parent、parent 是否被锁、target、threshold、激活框、runtime_override、是否被排除清房、可达性、波次、未达原因。
2. **真实 load_room 冒烟**（辅证）：`ProfileService.new_hero` 建状态，真实 `CombatArena.load_room`，读回 `fighters / remaining / cleared / exits / money_ticks / god_fight_ticks`，静态英雄 tick 120 帧记录清房与出口时机。

### 4.2 headless / 缺美术噪声（不计入逻辑结论）

- 日志中 `res://assets/map_art/rooms/room-*.png`、`res://assets/sprite_hd/atlas/*.png` 缺失、`rp_texture null`、`draw_texture_rect_region` 报错，均为 headless 缺美术/图集噪声；`map_view.configure` 在空纹理上 `get_size` 会抛脚本错误，但门控状态机、`remaining`、出口、计时等**逻辑计数在报错后仍被读取**。
- 探针 `visible_after_load` 可见性列表受 `hide()` 与美术缺失影响，**不作为“是否刷出”的依据**；刷出判定以逻辑层 `reachable` 与 `remaining` 为准。
- 探针英雄为静态/扫点位，不操作真实走位与攻击；mode2（进框）、mode3（目标血量阈值）、dual（父怪死亡）类条件门在探针内只做扫点近似，其未达原因归为“条件门未证实”，不等于“确认漏刷”。

## 5. 全库量化明细（按区域）

| 区域 / 分类 | 场景 | 门控怪 | 硬锁 | 条件门未证实 | 排除清房 | 被锁 CF |
|---|---:|---:|---:|---:|---:|---:|
| A 东海龙宫（quest 1–6） | 16 | 139 | 14 | 24 | 14 | 2 |
| A 地府（quest 7–14） | 30 | 245 | 18 | 31 | 20 | 3 |
| B 万妖洞 | 31 | 294 | 138 | 8 | 141 | 42 |
| B 金山寺 | 31 | 309 | 56 | 47 | 66 | 15 |
| B 南天门 | 33 | 257 | 62 | 41 | 62 | 19 |
| B 昆仑山 | 27 | 285 | 173 | 2 | 173 | 49 |
| B 兜率宫 | 31 | 256 | 75 | 38 | 77 | 23 |
| D 镇妖塔 | 27 | 496 | 367 | 0 | 368 | 59 |

补充结构事实：

- CF 数量分布：A 类 43/46 为单 CF，仅 3 个多 CF；B 类 84/153 为多 CF（其中 58 房 3 CF）；D 类 27/27 全部 3–4 CF。
- B 类有 **9 个场景在探针扫掠下 0 可达**（256、69、292、293、294、297、299、300、318），即门控怪在当前归属门配置下整组未触发。
- 早期区域并非绝对干净：s20（quest 107 挑战循环“龙宫前殿3”）、s41（黄泉路1）、s47（枉死城1）也存在硬锁组；“前两章正常”是首通单 CF 房的多数现象，数据上不存在硬的第 2/3 章截断边界。

## 6. 抽样场景详细日志

### 6.1 参考：s9（quest 1 陈塘村副本1，东海龙宫）

- 真实房间：英雄 raw19=2；CF a2，owner=2（与英雄匹配），rec15=0，框 [290,-76,1673,639]，5 个 ok 槽位全空。
- 门控 9 怪：可达 7，硬锁 0，排除清房 0；第 1 波 3、第 2 波 4。
- 真实 load_room：fighters=10，**remaining=7**，exit 1，未清房；主人组链完整计入清房。

### 6.2 异常：s111（quest 15 万妖洞1，万妖洞）

- 真实房间：英雄 raw19=1；CF a1 owner=1（匹配）；**CF a8 owner=8、CF a9 owner=9 均不匹配被锁**。
- 子怪链：
  - a5/a6（mode2，父 a1）→ 主人组，可达；
  - a7/a10/a11（父 a8）、a12/a13/a14（父 a9）→ **硬锁 6 只**，全部排除清房。
- 门控 8 怪：可达 2，硬锁 6，排除清房 6；第 2 波 0。
- 真实 load_room：fighters=9，**remaining=2**（仅主人组 a5/a6 计入），exit 1；被锁 6 只从未计入清房。

### 6.3 异常：s256（风雪昆仑1，昆仑山）

- 英雄 raw19=2；CF a3 owner=3、CF a4 owner=4 均不匹配；门控 8 怪**可达 0**，硬锁 6，排除清房 6。

### 6.4 异常：塔 s217（第 1 层）/ s218（第 2 层）

- s217：英雄 raw19=9；CF a2 owner=2、CF a8 owner=8 被锁；14 怪中可达 4，硬锁 10，排除清房 10，第 2 波 0。
- s218：英雄 raw19=12；CF a2 owner=2、CF a11 owner=11 被锁；15 怪可达 4，硬锁 11。
- 真实 load_room：fighters=15/16，**remaining=4**（仅匹配组计入），exit 1；塔内 27 层第 2 波及以后合计 **0**——与“镇妖塔仅第一波”现象一致。

### 6.5 倒计时：s287（招财 money）

- 门控不挂（special_kind）；13 只金币怪（type91，v14=349）房间内直出；真实 load_room fighters=15，remaining=14，**money_ticks=1600**（约 40s 倒计时），tick 内按帧递减（1599→1480）。
- 后续金币波次由 `_money_wave` 在 `remaining==0` 且倒计时未结束时 `_respawn_money_wave()` 补出；本探针静态 tick 未触发击杀补波，该分支未长时模拟。

### 6.6 倒计时：s224（仙魔战 god_fight）

- 门控不挂；房间 1 名 Boss（v14=279）+ 装饰；fighters=2，remaining=1。
- 探针局限：合成 stage 未带 `map_row`，`god_fight_ticks` 解析为 -1；真实 `GodFightRules.entry_plan` 会写入 `map_row/entry_scene/return_scene`，探针未复现该状态，仙魔战跨房连锁 Boss 链未在本轮模拟。

### 6.7 特殊：s239（连战 boss_rush）

- 门控不挂；真实 load_room fighters=1，**remaining=0，tick 0 即 cleared=true、exit 可用，exits=0**。探针缺真实 rush 路线状态（`active_stage` rush route），房间内 2 名 Boss（a3 v14=292、a4 v14=291）的注册/出怪未被复现；“开局即清”需在真实连战入口状态下二次核实。

## 7. 机制链与代码证据（文件:行号）

1. **归属门默认打开**：`spawn_gate.gd:41` `CF_HERO_OWNER_GATE_DEFAULT := true`；`:52` 成员默认取该值；`create()` `:141-154` 仅在 `owner_index < 0` 时 fail-open 旁路（`:152-153`）。
2. **owner 匹配判定**：`evaluate()` `:413` `if cf_hero_owner_gate and owner_index != hero_owner_index: continue`；锁组谓词 `is_cf_owner_blocked()` `:331-336`。注意：runtime 数据里的 `owner_gate.default_gate` 字段在本源码中**未被读取**，锁组只由代码开关 + owner 比较决定。
3. **被锁子怪排除清房**：`combat_arena.gd:398` `gate_excluded = spawn_gate.has_enemy(...) and is_clear_excluded(...)`；`:401` 置 `counts_for_clear=false`；`:404-405` `remaining` 仅在 `counts_for_clear` 时 +1。`is_clear_excluded()` = 默认隐藏 ∪ owner 锁组子怪（`spawn_gate.gd:353-354`）。
4. **提前过关 / 出口释放**：非计时房 `combat_arena.gd:789` `remaining==0 → cleared=true`，`:791` 刷新出口；出口谓词 `is_exit_released()` `:360-371`——某出口所有归属 CF 均被锁时视为已释放。被锁组不计入 remaining，主人组清完即满足 `remaining==0`。
5. **计时提前过关**：money `:700-709` `money_ticks` 归 0 → `cleared=true` + 出口刷新 + `room_cleared`；god_fight `:715-717` 与 `:839-840` `god_fight_ticks==0` 超时即胜。
6. **入口宽限（entry grace）**：`spawn_gate.gd:246-249`，距入口锚点 <96px 内不触发任何 CF；`combat_arena.gd:429-431` 加载后 `begin_entry`。
7. **视口门**：rec15=0 走英雄点包含（`:417-418`），rec15=1 走相机矩形相交（`:419-420`）。
8. **子怪可见规则**：mode5 常驻；mode1 父 CF 触发即整组出；mode2 父触发 + 进自身框（一次性锁存）；mode3 父触发 + 目标血量≤阈值（一次性锁存）；dual 父怪死亡（`spawn_gate.gd:478-512`）。

## 8. 初步根因（共识前不改源码）

- **直接触发链**：归属门 ON → 多 CF 房中非匹配 CF 组锁死 → 其子怪 `counts_for_clear=false` 不计入 `remaining` → 匹配组清完 `remaining=0` → `cleared` 提前成立、出口释放，锁组波次永不刷出。塔房额外表现为第 2 波及以后为 0。
- **章节差异的来源是数据结构而非代码分支**：早期首通房以单 CF 为主，CF owner 恰等于房间英雄 baked raw19；后期/塔房多 CF，CF `owner_index` 编译自 `owner_gate.hero_attr19_must_equal`（=CF actor id），与房间英雄 raw19 多数不相等。
- **待裁决的配置层疑点**：移植基线文档（`spawn_runtime_schema.md:48`、`出怪系统_移植总结_终版.md:83-85`）记录归属门默认应为旁路 `cf_hero_owner_gate=false`，原因是原始 `.so` 中 `hero.attr19` 运行时写者未找到（`runtime_unknown`，hook 0xab3407）；而本 easy 分支源码默认值为 `true`（faithful ON），且全仓无调用方关闭它。该开关取值与“原版是否真的锁多 CF 组”是本轮最需要在真机/原版对照上裁决的点。

## 9. 尚不能确认点

1. **原版真实行为**：归属门在原始 Android 运行时是否对多 CF 房生效，取决于 `hero.attr19` 运行时值；仓库内只有 3 个只读点，写者未知，无法仅凭仓库判定“锁组”是忠实复刻还是移植偏差。
2. **条件门可达性**：mode2 进框、mode3 血量阈值、dual 父怪死亡的子怪，在真实走位/击杀链下是否可达，headless 静态扫点未完整覆盖；表中“条件门未证实”不是确认漏刷。
3. **仙魔战跨房链与连战路线**：探针缺真实 `entry_plan` 状态（`map_row`、rush route、`return_scene`），未复现其内部出怪与连锁 Boss。
4. **计时归零结算分支**：未做长时 tick 模拟，倒计时归 0 后的补波/结算/出口行为需真机复核。
5. **塔层间接力**：塔房清层后进入下一层的状态接力（快照/锁存恢复）未在本轮模拟。
6. **早期例外房**：s20/s41/s47 的锁组是设计如此（他方英雄组）还是数据错配，需结合原版对照。
7. **数据缺口**：god_fight 表 34 地图链中有 1 行 `scene=-1`（房间缺失，探针记 `room_missing`），已计入 C2 的 24 场内。

## 10. 产物清单

| 文件 | 说明 |
|---|---|
| `/home/user/XYDS_work/audit_20261220/C_runtime_repro.md` | 本报告 |
| `/home/user/XYDS_work/audit_20261220/C_runtime_repro.json` | 机器可读全量结果（分类汇总 / 逐场景 / arena 抽样 tick） |
| `/home/user/XYDS_work/audit_20261220/gate_audit.json` | 全库门控可达性原始模拟结果 |
| `/home/user/XYDS_work/audit_20261220/arena_probe.json` | 真实 `load_room` 冒烟计数与 tick 记录 |
| `/home/user/XYDS_work/audit_20261220/arena_probe.log` | 冒烟完整日志（含缺美术噪声行） |
| `/home/user/XYDS_work/audit_20261220/detail_dump.txt` | 抽样场景原始链路明细 |
| `/home/user/XYDS_work/audit_20261220/special_dump.txt` | 倒计时/塔房间 actor 清单 |
| `/home/user/XYDS_work/audit_20261220/catalog.json` | 阶段目录与 runtime 概览 |
| `/home/user/XYDS_work/build/dsxy/_audit_20261220/` | 全部探针脚本（`analyze_gates.gd`、`probe_arena.gd`、`dump_catalog.gd`、`dump_detail.gd`、`dump_special.gd`、`peek_keys.gd`、`peek_regions.gd`、`consolidate.py`） |
