# C 线程 · 讨论第 1 轮：交叉质证 + owner gate 反事实复算 + 计时/特殊场次专项复现

- 线程：C（运行时模拟/复现，headless 探针，不改源码、不 commit/push、不启动图形游戏、不触发构建）
- 仓库：`/home/user/XYDS_work/final/DSWS_01_源代码`（分支 `feature/easy-yuanbao-exp20`，HEAD `ceb9e0a2`）
- 工程：`/home/user/XYDS_work/build/dsxy`；Godot：`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`
- 探针目录：`/home/user/XYDS_work/build/dsxy/_audit_20261220/`；本目录：`/home/user/XYDS_work/audit_20261220/`
- 配套机器可读：`discussion_C.json`（分组主表 + 反事实总量）、`discussion_C_samples.json`（抽样逐怪日志）、`off_gate_audit.json`（226 场 ON/OFF 双轨）、`special_probe.json`、`special_arena_probe.json`

## 0. 口径（按用户两次更正，已重新分组）

- **正常参考样本 N_ref**：主线 quest 1–14 普通房（东海龙宫 quest1–6、地府 quest7–14），kind=""。
- **异常范围**：
  - **E_chal 前两章挑战房**：quest 98–102「龙王/白无常/黑无常/黑白无常/阎王挑战」，场景 183–197；kind=""，走门控，但**不是**计时房，单列一类。
  - **L_late 第 3 章以后主线普通房**：其余 kind="" 主线房（含 quest107 龙宫前殿3 s20 早期反例）。
  - **T_tower 镇妖塔**：s217/218/219 + s145–168，27 层。
  - **X_special 计时/特殊场次**：money（287–291）、god_fight（224/227/230/233–238/274/277–280/320/323–326）、boss_rush（239）。
- 波次定义（用户口径）：最先刷出=第 1 波；由第 1 波状态/条件触发=第 2 波；第 3/4 波同理链式触发。
- 本轮未改任何源码；所有结论来自真实 `SpawnGate`/`CombatArena`/规则类的 headless 探针与源码行核对。

## 1. 可复现命令

```bash
# 1) 226 场 ON（当前默认）/ OFF（cf_hero_owner_gate=false，r8-1 基线）双轨反事实
cd /home/user/XYDS_work/build/dsxy
/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . \
  --script res://_audit_20261220/probe_off_gate.gd \
  -- /home/user/XYDS_work/audit_20261220/off_gate_audit.json

# 2) 特殊场次真实 entry_plan 规则级重建（money/god/rush）
/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . \
  --script res://_audit_20261220/probe_special.gd \
  -- /home/user/XYDS_work/audit_20261220/special_probe.json

# 3) 特殊场次真实状态 -> CombatArena 加载/短 tick 读回
/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . \
  --script res://_audit_20261220/probe_special_arena.gd \
  -- /home/user/XYDS_work/audit_20261220/special_arena_probe.json
```

## 2. 主表：分组量化（ON 当前 vs OFF 反事实）

门控驱动共 226 场、2281 怪；X_special 不走门控，单独列。ON/OFF 取自同一套双轨扫掠（`off_gate_audit.json`），口径一致。计数口径：ON reach=静态扫掠可达；归属门锁=owner 谓词早退锁定（根因锁，与扫掠无关，按原因串统计）；ON 其余未中=模式框/击杀链静态扫掠未命中（探针噪声，非锁）；OFF reach=关门前题下扫掠可达；OFF pending=关门后仍未由静态扫掠证实的 mode3 连锁；OFF 隐藏=默认隐藏 override（设计隐藏）；off-lost=ON 可达而 OFF 反而不可达（回归）。

| 分组 | 场数 | 怪数 | ON 可达 | ON 归属门锁 | ON 其余未中 | OFF 可达 | OFF 待证连锁 | OFF 默认隐藏 | OFF 回归丢失 | 清房排除 | CF 数 | 被锁 CF |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| N_ref 前两章普通（参考） | 30 | 256 | 227 | 18 | 11 | 245 | 9 | 2 | **0** | 20 | 33 | 3 |
| E_chal 前两章挑战房 | 15 | 108 | 101 | **0** | 7 | 101 | 7 | 0 | **0** | 0 | 15 | 0 |
| L_late 第 3 章后主线 | 154 | 1421 | 830 | **518** | 73 | 1348 | 58 | 15 | **0** | 533 | 303 | 150 |
| T_tower 镇妖塔 | 27 | 496 | 128 | **367** | 1 | 494 | 1 | 1 | **0** | 368 | 86 | 59 |
| X_special 计时/特殊 | 27 | — | — | — | — | — | — | — | — | — | 0 | 0 |
| **合计（门控）** | **226** | **2281** | **1286** | **903** | **92** | **2188** | **75** | **18** | **0** | **921** | **437** | **212** |

读数：
- 归属门锁定 **903 只**（N 18 + E 0 + L 518 + T 367），与仓库文档 `docs/spawn_rework/09_低难度分支说明_20261218.md` §1.4 基线 903 对账一致。
- 关门（OFF）后可达 2188 只，较 ON 的 1286 恢复 **902 只**（含扫掠未中在关门后被框/链证实的部分）；**off-lost=0**：关门没有把任何 ON 可达的怪变成不可达，前两章普通房未出现新增漏刷或额外提前 cleared。
- 清房排除 921 = 归属门锁 903 + 默认隐藏 18；被锁组不计入 `remaining`、不登记首领（`combat_arena.gd:398-405, 548-556`），owner 链清完即 `remaining=0` 提前 cleared（`combat_arena.gd:789-792`）。
- 几何框审计（OFF 下 437 个 CF）：**0 个空框/退化框/扫不到框**；rec15=0 点框均可被 Actor 锚点/CF 角点包含，rec15=1 相机框均可被扫掠相机矩形相交。（A 路统计 439 个 CF，差 2 个，疑为非 runtime 场景的孤儿 CF，见 §8 未确认项。）

## 3. 主结论：为什么前两章普通能刷后续波次，后几章同一套代码刷不出

### 3.1 代码没有章节分支，差异在数据结构与 owner 命中

- `SpawnGate.applies()`（`domain/spawn_gate.gd:92-107`）只按 flags=4、有无 spawn_options、特殊 kind、boss_rush、trial、序言/结局、runtime 记录存在性判断；**没有任何 quest/章节分支**。门控链 `create → setup → evaluate(A/B/C) → mode 规则 → 清房/首领/出口` 对所有普通房是同一套代码（B 路逐行重建已对账）。
- 真正决定一组 CF 子怪是否被锁的是归属门谓词 `is_cf_owner_blocked`（`spawn_gate.gd:331-336`）：`cf_hero_owner_gate=true` 且 `CF.owner_index != hero_owner_index` 即永久早退；其 `real_cf` 子怪恒隐，并被 `is_clear_excluded`（`:353-354`）排除出清房计数与首领登记。
- 每房 hero 是唯一 CAT3(def[4]==3) actor（id=0），其 raw19 经 `hero_owner_index_from_room`（`:112-138`）取为 owner 参照；CF 的 `owner_index` 取自构造时填入的该 CF 自身 actor_index（A 路结论：CF raw19 不是 owner 字段，438/439 为 -1）。

### 3.2 前两章普通（N_ref）：命中组即第 1 波，未命中组占比低

- N_ref 30 房 256 怪，归属门锁仅 18 只（占 7.0%），被锁 CF 仅 3 个；其余 CF 与 hero owner 匹配，父 CF 触发后 mode1 整组同框刷出、mode2 进自身框、mode3 目标死亡/低血刷出，形成可见的第 2/3 波。
- 抽样 s9（hero owner=2，CF2 匹配）：第 1 波 a20/a21（mode5 恒显），第 2 波 a5/a6/a7/a8/a15（CF2 触发）；a3/a4 为 mode2 静态扫掠未中，OFF 下证实可达。
- **早期反例**（不能据此说锁只在后期）：s41（hero13，锁 CF6，4 只）、s47（hero24，锁 CF1/23，14 只）、s20（quest107 龙宫前殿3，hero29，锁 CF8/22，16 只）也在前两章地图内；差异是**占比与波及面**，不存在硬的第 2/3 章截断边界。

### 3.3 第 3 章后主线（L_late）：多 CF 分组，未命中组成为后续波次

- L_late 154 房 1421 怪，归属门锁 **518 只**（占 36.5%），被锁 CF 150 个；多 CF 房占比显著升高（A 路：84/153 多 CF，58 房 3 CF）。
- 结构上：匹配 hero 的那一组 CF 作为第 1 波刷出；**其余 CF 组本应是第 2/3 波**，但 owner 不匹配被归属门永久锁死，其子怪恒隐、不计 remaining。玩家清掉可见的第 1 波后 `remaining=0`，房间提前 cleared，被锁的后续波次永不刷出。
- 抽样 s111（hero1，CF1 匹配；CF8/CF9 锁）：可见 a5/a6（CF1，第 1 波）；锁组 a7/a10/a11（CF8）、a12/a13/a14（CF9）共 6 只 OFF 下全部恢复可达。

### 3.4 镇妖塔（T_tower）：每层多 CF 全锁，仅第 1 波

- 27 层 496 怪，归属门锁 **367 只**（占 74.0%），被锁 CF 59 个；塔内 mode5 恒显怪=0。
- 抽样 s217（F1，hero9，CF9 匹配；锁 CF2/CF8）：第 1 波 a3/a4/a13/a14（CF9）；锁组 a5/a6/a12/a15（CF2）、a7/a10/a11/a16/a17/a18（CF8）共 10 只 OFF 下恢复。塔无专用出怪器/补波计时器（D 路已核），接力走通用脚本转移，故表现为「仅第一波」。

### 3.5 数据/层级/owner/状态链定位（哪一项从第 3 章开始变化）

- **代码层**：无变化（同一条门控链）。
- **数据层**：后期房 CF 数量与分组增多，每房 owner 能命中的 CF 比例下降；未命中 CF 组的子怪在数据上就是后续波次。
- **owner 判定层**：归属门把「CF.owner_index != hero owner」判定为永久不可触发；这是锁的直接开关。
- **状态链层**：父 CF 未触发 → 子怪 `_enemy_should_show=false`（`spawn_gate.gd:487-495`）→ 隐藏等待激活 → `counts_for_clear=false` 不计 remaining/不登记首领 → owner 链清空后 `remaining=0` 提前 cleared → 锁组永不进入 `show` 事件。
- 一句话带走：**代码不挑章节，挑的是「CF owner 是否等于 hero」；后期多 CF 房里没被命中的 CF 组本是后续波次，被归属门整组压成隐藏排除项，清完可见第一波就提前过关。**

## 4. 抽样场景详细日志（节选，全量见 `discussion_C_samples.json`）

### s9（N_ref 参考，hero owner=2）
| actor | mode | 父 CF | 父锁 | ON 可达 | ON 原因 | OFF 可达 |
|---:|---:|---:|---:|---:|---|---:|
| 20 | 5 | — | 否 | 是 | mode5 恒显 | 是 |
| 21 | 5 | — | 否 | 是 | mode5 恒显 | 是 |
| 5 | 3 | 2 | 否 | 是 | 链触发 | 是 |
| 6 | 3 | 2 | 否 | 是 | 链触发 | 是 |
| 7 | 3 | 2 | 否 | 是 | 链触发 | 是 |
| 8 | 3 | 2 | 否 | 是 | 链触发 | 是 |
| 15 | 2 | 2 | 否 | 是 | 进框 | 是 |
| 3 | 2 | 2 | 否 | 否 | mode2 框未扫到（探针） | 是 |
| 4 | 2 | 2 | 否 | 否 | mode2 框未扫到（探针） | 是 |

### s111（L_late，hero owner=1）
| actor | mode | 父 CF | 父锁 | ON 可达 | OFF 可达 |
|---:|---:|---:|---:|---:|---:|
| 5 | 2 | 1 | 否 | 是 | 是 |
| 6 | 2 | 1 | 否 | 是 | 是 |
| 7 | 1 | 8 | 是 | 否（owner_blocked_parent） | 是 |
| 10 | 1 | 8 | 是 | 否 | 是 |
| 11 | 1 | 8 | 是 | 否 | 是 |
| 12 | 1 | 9 | 是 | 否 | 是 |
| 13 | 1 | 9 | 是 | 否 | 是 |
| 14 | 1 | 9 | 是 | 否 | 是 |

### s217（T_tower F1，hero owner=9）
可见第 1 波：a3/a4/a13/a14（CF9）；锁组 OFF 恢复：CF2 → a5/a6/a12/a15；CF8 → a7/a10/a11/a16/a17/a18（共 10 只，明细见 JSON）。

### s41 / s47（N_ref 内早期反例）
- s41：hero13，CF13 匹配可见 a7/a8/a11/a12；锁 CF6 → a14/a15/a16/a17，OFF 全恢复。
- s47：hero24，CF24 匹配可见 a25/a26/a27/a28/a29/a30；锁 CF1 → a5–a12，锁 CF23 → a31–a35，OFF 全恢复。

## 5. 计时/特殊场次专项复现

### 5.1 这些场次根本不走 SpawnGate（可证伪证据）

- 源码：`applies()` 在 `spawn_gate.gd:97-100` 按 `SPECIAL_KINDS=[money, god_fight, boss_rush]` 排除，`BossRushRules.active(state)` 再排除一次；`combat_arena.gd:378` 仅在 `spawn_gate != null` 时挂门控。
- 探针实测（真实 `entry_plan` 重建状态后加载 Arena）：money 289、god 227/233、rush 239 的 `gate_present` 全部为 **false**；X_special 分组 CF 数=0、门控敌人=0。
- 结论：**归属门/R12 排除对 money、god_fight、boss_rush 不生效**；用户感知的「倒计时章节后续怪不刷/提前过关」若出现在这些场次，根因不在 owner gate，需另查计时结算/波次注入/回合推进。

### 5.2 真实 entry_plan + Arena 读回（`special_arena_probe.json`）

| 场次 | kind | 场景 | 计时器 | 场上可计敌人 | gate | 补波/回合机制 |
|---|---|---:|---:|---:|---:|---|
| 招财 | money | 289 | money_ticks=1600（≈26.7s） | 19 | false | 剩余归零且 `_money_wave` 非空 → `_respawn_money_wave()` 补波（`combat_arena.gd:793-794, 678-692`）；补波快照只收 `counts_for_clear=true` 的怪 |
| 仙魔战 m0 | god_fight | 227 | god_ticks=-1（表34 row1 frames=0） | 1 | false | 无生存计时，按击杀 remaining=0 清房 |
| 避敌锋芒 m1 | god_fight | 233 | god_ticks=4267（≈71s） | 1 | false | 生存倒计时；超时 `god_fight_timed_out()`（`:839-840`），main.gd:418/1992 弹超时结算 |
| 斗神连战 m0 | boss_rush | 239 | 无 | 1（注入 boss a100） | false | 按 `rounds[round]` 注入当前回合首领；出口 rush_exit，末回合回城，否则 `round+1` 重载 239（`main.gd:1775-1781`） |
| 大满贯 m5 | boss_rush | 239 | 无 | 13（a100–a112） | false | 同上场，单场 13 首领 |

### 5.3 规则要点（源码核对）

- **money**：表 45，`entry_plan(lib,state,town)`；`duration=values[3]*TICK_RATE/60`（`money_stage_rules.gd:43-44`）；计时归零即 `cleared=true`（`combat_arena.gd:700-709`），与击杀数无关。
- **god_fight**：表 33 选 row、表 34 选 map；`entry_plan(lib,state,town,mode,rng)` 写 `entry_scene/return_scene/map_row`（`god_fight_rules.gd:34-35`）；时长读表 34 `values[2]`，frames=0 → -1（` :44-46`）。m0 地图 224/227/230/274/280/320 frames=0（击杀清房），m1 地图 233–238/277–279/323–324 frames=6400（生存计时）。
- **boss_rush**：表 239 固定场景；`entry_plan` 写 `rounds/round/attributes/map_row=9`（`boss_rush_rules.gd:68-70`）；`room()` 过滤原 type4 后按当前回合注入首领（id 100+，v22=2）。
- **挑战房 E_chal**（183–197）：kind="" 走门控，但本轮复算 **owner-block=0、排除=0**；其 ON 未中 16 只全为 mode2/mode3 静态扫掠未中，OFF 待证 7 只。未发现归属门锁证据。

### 5.4 用户所述「计时章节」最可能对应场景（按代码映射）

- 限时生存/倒计时：money 287–291；god m1 的 233–238、277–279、323–324；boss_rush 239 连战回合。
- 限时击杀（描述文案「规定时间内击败 BOSS」，表33 row3/4/7/9）：god m1 上述地图。
- 多 BOSS 同场（无计时，击杀清房）：god m0 的 224/227/230/274/280/320。
- 挑战房（非计时，主线支线入口）：183–197。
- 本轮 headless 探针**未在 money/god/rush 复现到「后续怪不刷/提前过关」**：探针不做真实走位与击杀链，补波/回合推进都依赖击杀事件，静态 tick 下 remaining 不归零、不触发补波；这是探针局限，不能反证真机无此问题（见 §8）。

## 6. 对 A/B/D 三路报告的交叉质证

- **对 A（数据）**：同意 226 场=199 主线+27 塔、439 真 CF、2290 怪、903 只非 owner 子怪、114 个非 owner 独占出口 + 1 共享出口（s75/a14）。C 路门控驱动复算 2281 怪（差 9，疑为孤儿/重复 actor，待核）；CF 437 vs A 439，差 2。A 提出的 H1（owner 门是否忠实原版未闭环、hero attr19 运行时写者在 .so 未找到）C 路**无法在 headless 内闭环**，维持「未确认」。
- **对 B（代码）**：同意门控链三段评估、mode 规则、清房/首领/出口派生与分支 diff（easy 与 original-spawn-system 在 spawn_gate.gd 0 行差异）。B 的 H5（owner 门语义可能不忠实原版，置信低-中）与 C 路反事实一致：关门后 0 回归、几何全可达，从行为侧支持「旁路口径更稳」，但仍需原版真机对照才能定论。
- **对 D（塔专项）**：同意 27 层逐层表、塔无专用出怪器/补波计时器、27 出口全由非 owner CF 独占、15 只非 mode1 全在被锁组。D 的 5 样本 ON/OFF 旁路口径与 C 路全库复算方向一致；C 路已把塔样本级对照扩到全 27 层（496 怪，OFF 可达 494，1 只默认隐藏）。
- **分歧/补充**：A 把挑战房 183–197 与前两章普通混在 46 场一类；按用户口径 C 路已拆为 E_chal（15 场/108 怪/owner 锁 0）与 N_ref（30 场/256 怪/owner 锁 18），建议汇总表采用此拆分。

## 7. 统一方案投票：关闭 owner gate + 撤销 R12 排除是否足够

### 7.1 C 路反事实指标（门控 226 场）

| 指标 | V_ON（当前默认） | V_OFF（关门，owner 排除随谓词自动撤销） |
|---|---:|---:|
| 扫掠可达怪 | 1286 | 2188 |
| 归属门锁怪 | 903 | 0（谓词恒 false） |
| 默认隐藏怪（设计隐藏） | 18 | 18（保留） |
| 静态扫掠未中/待证连锁（mode2 框、mode3 等） | 92 | 75 |
| 关门新增回归丢失 | — | **0** |
| 几何框不可达 CF | — | **0 / 437** |
| 前两章普通房新增漏刷/额外提前 cleared | — | **未观察到** |

- 机制核对：R12 排除不是独立开关，而是 `is_clear_excluded = 默认隐藏 OR is_owner_blocked_enemy`（`spawn_gate.gd:353-354`）；关门后 `is_owner_blocked_enemy` 恒 false，owner based 排除随之一并撤销，无需单独改排除计数。默认隐藏 override（18 只）仍按设计隐藏。
- **投票倾向**：就「消除归属门导致的后续波次压锁、提前 cleared」这一已复现根因，**关闭 owner gate 足够覆盖 903 只锁怪**；反事实下无回归、几何全可达。但这是 headless 静态扫掠结论，**不等于可直接合入**，须经 §7.2 人工实机项复核。

### 7.2 仍需人工实机验证项（headless 无法闭环）

1. **原版语义对照**：owner 门在原版 .so 中的真实语义（H1/H5 未闭环）；关门是否改变原版本应存在的分组/分支设计。
2. **mode2 走位框**：自身 2D 框静态点扫可能漏判，需实机走入框内确认触发（N 37 + L 138 只扫掠未中里的 mode2 部分）。
3. **mode3 击杀连锁**：75 只待证连锁依赖真实击杀顺序与目标 HP 阈值；探针强制目标死亡仍未完全复现链式闩锁，需实机按序击杀验证。
4. **相机宽屏/zoom/视口**：rec15=1 相机框相交以固定 VIEW_SIZE 估算，实机分辨率/缩放可能改变框命中。
5. **塔层接力**：round/层间转移、出口派生与每日击杀登记（`main.gd:1617-1618`）需实机走层确认。
6. **计时结算**：money 归零补波、god 超时结算、rush 回合推进与回城，需实机击杀/超时全流程观察。
7. **挑战房 183–197**：是否存在非门控的限时/首领机制，需实机确认。
8. **18 只默认隐藏 override**：关门后是否应保持隐藏，需对照原版数据意图。

## 8. headless 噪声边界与尚不能确认点

- 缺 `room-*.png` 地图图与 atlas png，`map_view.configure` 空纹理 `get_size`、`rp_texture null`、`draw_texture_rect_region` 报错；门控状态机、remaining、出口、计时等逻辑计数在报错后仍可读回。**可见性列表（visible）受 hide()/美术缺失影响，不作刷出判定依据**；刷出判定以逻辑层 reachable + remaining 为准。
- 探针静态/扫点位，未做真实走位、AI 交战与击杀链时序；mode2 框命中、mode3 连锁、补波/回合推进均未在动态中证实。
- 未确认：owner 门是否忠实原版；hero raw19/attr19 原始语义；非 owner CF 是否另有独立开门路径；多 CF 房各组是并行波次还是分支设计；CF 437/439 与怪 2281/2290 的差额来源。
- 本轮未修改仓库工作树，未 commit/push，未启动图形游戏，未触发构建。

## 9. 产物路径

- 报告：`/home/user/XYDS_work/audit_20261220/discussion_C.md`（本文件）
- 分组主表/反事实总量：`/home/user/XYDS_work/audit_20261220/discussion_C.json`
- 抽样逐怪日志：`/home/user/XYDS_work/audit_20261220/discussion_C_samples.json`
- 226 场双轨原始：`/home/user/XYDS_work/audit_20261220/off_gate_audit.json`
- 特殊场次规则重建：`/home/user/XYDS_work/audit_20261220/special_probe.json`
- 特殊场次 Arena 读回：`/home/user/XYDS_work/audit_20261220/special_arena_probe.json`
- 探针：`/home/user/XYDS_work/build/dsxy/_audit_20261220/probe_off_gate.gd`、`probe_special.gd`、`probe_special_arena.gd`、`debug_mode3.gd`、`debug_tables.gd`
- 初轮产物（复用对账）：`C_runtime_repro.md/.json`、`gate_audit.json`、`arena_probe.json/.log`
