# A · 出怪逻辑资料包文档分析（仅文档角度）

> 分析对象：`C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\` 内 3 份文档 + 2 份 JSON（下称「资料包」），以及同目录协作规范 `00_背景与协作规范.md`。
> 分析方式：三份 md 逐节通读全文；`spawn_runtime.json`（2.48 MB）未整读，用只读 Python 脚本遍历 226 个场景做结构/计数/抽样复核（脚本仅存于系统临时目录，未写入项目，未修改任何源码/资源，未启动游戏）。
> 引用简称：
> - 【总结】= `出怪系统_移植总结_终版.md`（305 行，第 7 轮终版）
> - 【未定项】= `可玩方案_未定项.md`（318 行，第 6 轮终稿）
> - 【schema】= `data\spawn_runtime_schema.md`（195 行，schema r7-1）
> - 【定稿JSON】= `data\可玩方案_默认定稿.json`（767 行，schema r6-1）
> - 【00规范】= `C:\Users\Administrator\Desktop\11\XYDS\analysis\spawn_rework\00_背景与协作规范.md`（39 行）
> - 【runtime.json】= `data\spawn_runtime.json`（schema r7-1，226 scenes）
>
> 数据复核结论先行：本次独立遍历得到 enemies 2290（stage 1794 + 塔 496）、真 CF 439（353+86）、有效父链 2187（1692+495）、ok 槽 228（201+27）、excluded 7、runtime_override 分布 none 2267 / hidden_orphan 16 / dual_gated 5 / dead_hidden 2，与【schema】§6、【总结】§3 全部一致；2187 条边表与 enemies 父链接交叉比对 0 条不一致，场景内 `n_enemies/n_cfs` 与数组长度 0 条不符。

---

## 一、摘要（15 条，每条一句话，带出处）

1. **原版根本不「刷」怪**：进房瞬间一次性建齐该场景全部 actor 且所有 dt4 敌人初始隐藏，之后 40Hz 每帧逐对象重算显隐，对象不新建、不删除，只切 `visible`【总结 L12、L27-28；未定项 L190】。
2. **敌人仅 `data_type==4` 走四模式**：mode1 父 CF 触发即显；mode2 父 CF 触发且英雄坐标点进入自身框；mode3 父 CF 触发且目标 HP ≤ 绝对阈值（th=0 即目标已死）；mode5 未死亡时总是显示；**没有 mode4**【总结 L13、L67-73；schema L84-96】。
3. **真 CF 判定**：`kind∈{26,27} 且 data_type≠4`；表内共 439 个（stage 353 + 塔 86），其中 rec15=0 英雄点入框 372 个、rec15=1 相机矩形相交 67 个【总结 L81；schema L35、L132-133；runtime.json 遍历复核】。
4. **CF 是「触发锁 + 存活计数」组门**：触发置一次性锁 `+0x3a5=1`（本场景不复位），名下子怪 `alive_count`（`+0x3a0`）归零且已触发、未死（`+0x258==0`）、无 UI 占用（`+0x14d==0`）时关场：CF 自隐，对 `rec18..22` 五槽中 `status=="ok"` 的对象 `clearFlag(0x80000020)+setFlag(0x80000008)` 显形【总结 L15、L48-51、L86-89；schema L119-122】。
5. **每帧固定顺序 A→B→C→D**：A 触发 CF → B 按 mode 判敌人 → C 组门结算 → D 子怪死亡回调扣 `alive_count=max(0,−1)`；同帧被判定的对象同帧一起显隐，没有「延迟一帧」【总结 L35-53、L59】。
6. **判定几何是「英雄坐标点」不是英雄矩形**：`containsPoint` 四边闭区间（压线算进）、`trigger_padding_px=0`；唯一的矩形相交是 rec15=1 时相机 1280×720 实时视口 Rect ∩ CF 框【总结 L57-58、L248；schema L39、L168-170】。
7. **逻辑与相机统一 40Hz（25ms/tick）**：30px/tick = 1200px/s，插值 0.5、死区 0.1、变帧率 `α=1−pow(0.5,dt·40)`，墙钟 dt>0.2s 钳为 1/60s；进房先 snap 到 `clamp(hero+(0,−200)−(640,360), [0,W−1281]×[0,H−721])`【总结 L16、L95-101；未定项 L30-39；schema L162-167】。
8. **运行时唯一数据源是 `spawn_runtime.json`（schema r7-1）**：顶层 12 键、226 场景（199 stage_room + 27 tower_floor）、25 个 defaults、12 条读表铁律；文档明确要求运行时直接读它，不要自己从 raw 拼【总结 L119-122；schema L17-29、L33-51】。
9. **权威数量（本次独立复核一致）**：2290 敌（stage 1794 = m1 845/m2 185/m3 684（th0 395+th>0 289）/m5 80；塔 496 = 481/2/13/0）；有效父链 2187（stage 1692 = group 1017 + mode3 675；塔 495 = 482+13）；excluded 7；ok 槽 228（201+27，全部指向 kind44 门）【schema L128-140；总结 L219-228；runtime.json counts 与遍历】。
10. **隐藏/覆盖分四类**（runtime_override 实测）：`none` 2267、`hidden_orphan` 16（父槽 -1，原版恒隐）、`dead_hidden` 2（s306/a8、a9 门父孤儿，默认不显）、`dual_gated` 5（s296/a9,a10、s341/a23-25，随 dual 父条件满足后显形）；`dead_link` 只是导出审计旗，禁止「dead_link=true → 永不显示」一刀切【schema L46、L95、L98；总结 L134、L174-177；runtime.json 遍历】。
11. **dual 双身份对象默认按 `dual` 处理**：stage 内 2 个（s296/a4 kind60、s341/a22 kind73；另有 canonical s19/a3、s317/a22 不在 226 表内）既是可打可死的怪（有 HP）又是门组件，**不是 CF**、不跑 checkActive/initLinked【总结 L133；schema L45、L179；未定项 L54-80】。
12. **`+0x3a4` 英雄归属匹配锁默认旁路**（`cf_hero_owner_gate=false`）：照抄 true 时文档估算 353 个 CF 中仅 199 个可武装、154 个永不武装（全在 88 个多 CF 房），536 只子怪不挂、47/88 房主组不出、88 个有效槽永不释放【总结 L83-85、L171；schema L48、L172】。
13. **接入范围默认保守**：主线 = 199 房 + 塔 27 层 + 三枢纽 s3/s6/s144；26 场 BOSS/fuben 默认仅 GM（`fuben_unlock_whitelist=false`）；关外 946 条 group 边休眠、190 条悬空边不建（`wire_outer_group_edges=false`）【未定项 L16、L94-96、L127、L138；总结 L180】。
14. **文档明确留 hook 的未定项**：首帧相机焦点支、dual 运行时类、hero.attr19 运行时写者、真机有效帧率、渲染层 AABB 剔除、存档/GM 请求层等；文档立场是「默认值全部可直接照抄，未定的只是真机数值/类名」【总结 L259-272；未定项 W1-W5 各节】。
15. **资料包未覆盖的主题**：`波次/wave`、`spawn_options/倍率模式`、`waiting_for_activation`、`remaining` 统计、全局胜负判定、出怪状态的存档序列化/恢复字段——这些词在三份 md 与 runtime.json 中**0 命中**，仅【00规范】L23/L25 从 DSWS 源码侧提及，必须留待源码分析交叉核对（详见第六节）。

---

## 二、规则模型（字段 / 机制 / 流程，逐项定义，带出处）

### 2.1 数据范围与场景类型

- **226 个场景 = 199 个 `stage_room` + 27 个 `tower_floor`**【总结 L120；schema L29、L59】。
  - stage_room：`stage_id` 为 0..76 去掉 4、5（共 75 关，实测 stage_id 集合 75 个），`room_index` 为关内房号；房间结构「3 间×58 关 / 2 间×8 关 / 1 间×9 关 = 199 房零复用」【总结 L224；runtime.json 复核】。
  - tower_floor：`tower_floor` 1..27，`stage_id=null`、`room_index=0`、`stage_name="镇妖塔"`；映射 floor1–3 = s217/s218/s219，floor4–27 = s145..168【总结 L120、L226；schema L61-62；runtime.json 复核】。
- **不纳入本表**（`not_included`）：其余 canonical 场——145 个 canonical 中 27 个塔层已纳入、余 118 个不纳入；canonical 双身份 s19/a3、s317/a22；三枢纽 s3/s6/s144。实测 scene_id 19/317/3/6/144 均不在 226 内【schema L28、L142；runtime.json `not_included` 与场景集合复核】。
- **145 个关卡外场景的两套分类轴**（仅用于可达性/入口决策，不进 runtime 出怪表）：
  - 入口轴（第 6 轮）：塔 27 + 枢纽 s6 1 + 脚本传送 52（含 s3/s144）+ 表/弱引用 39（3 fuben + 23 BOSSfubengMap + 13 纯 drop）+ 全源零引用 26 = 145【未定项 L88；定稿JSON L293-375】。
  - 门轴（第 5 轮锁定）：27/12/76/13/17 = 145，本包未展开 12/76/17 的定义，指向资料包外《出怪机制与出怪量.md》【未定项 L5、L89】。
  - 文档明确「两轴并存：入口轴给入口注册表用，门轴给出怪状态机用」【未定项 L89】。
- **场景对象 16 个字段**：`role / scene_id / stage_id / stage_name / room_index / tower_floor / n_actors / n_enemies / n_cfs / enemies[] / cfs[] / non_cf_candidates[] / dual_objects[] / group_edges[] / mode3_edges[] / excluded_edges[]`【总结 L121；schema L57-71；runtime.json 实测 226 场景全部含齐】。

### 2.2 顶层结构与条目结构

- 顶层 12 键：`schema_version("r7-1") / generated_at("2026-12-16") / source_round(7) / title / description / sources / read_rules[12] / defaults(25) / counts / history_flags / not_included / scenes[226]`【schema L17-29；runtime.json 实测一致】。
- **敌人条目 24 个字段**（每敌必含，实测无缺）：`actor_index, actor_id, kind, data_type, enemy_id, name, hp, mode, threshold, target_slot, target_actor, target_kind, parent_slot_v16, parent_actor, parent_kind, parent_class, box, x, y, flag_word_v2, dead_link, dead_link_class, runtime_override, visible_rule`【schema L77-96；runtime.json 字段并集复核】。
- **CF 条目 14 个字段**：`actor_index, kind, data_type, rec15, geometry, box, x, y, flag_word_v2, slots[5], slot_ok_count, linked_children[], linked_count, owner_gate{hero_attr19_must_equal, default_gate, note}`【schema L104-117；runtime.json 复核】。
- **槽位条目 5 字段**：`slot(18..22), raw, status("ok"/"empty"/"oob"/"null"), target_actor, target_kind`【schema L113】。
- **三类边表**：
  - `group_edges[] = {child, parent_cf, mode, threshold}`：mode1/2 且父为真 CF 的活边（stage 1017 = 832 m1 + 185 m2；塔 482）【schema L69、L136】。
  - `mode3_edges[] = {child, parent_cf, target, threshold}`：mode3 且父为真 CF（stage 675；塔 13）【schema L70、L137】。
  - `excluded_edges[] = {child, parent_slot, parent_kind, parent_class, mode, reason}`：v16≥0 但父不是真 CF（stage 7 = 5 挂 dual + 2 挂 kind44 门；塔 0）【schema L71、L138】。

### 2.3 敌人条目字段含义（逐项）

| 字段 | 含义与规则 | 出处 |
|---|---|---|
| `actor_index` / `actor_id` | actor 号 = actorId；`actor_id=raw_values[1]`，6584/6584 相等 | schema L79-80、L38 |
| `kind` / `data_type` | 原型号；敌人恒 `data_type=4`（dt4），只有 dt4 走五模式 | schema L81-82；未定项 L198 |
| `enemy_id` / `name` / `hp` | 敌人表字段；`hp = enemy_hp_col12` 原值，**不得再减 73**（`0x977fe6 subs #0x49` 是运行时目标字段去混淆，不是 HP 列换算） | schema L83、L50；总结 L138；未定项 L223 |
| `mode` | = `raw_values[18]`，仅 1/2/3/5，无 4 | schema L84；总结 L13 |
| `threshold` | = `raw_values[21]`，**仅 mode3 有意义**；0 = 目标死了才出，>0 = 残血绝对 HP 阈值。非 mode3 也可能带残留值（如 s188/a10 m1 带 40、s341/a22 m2 带 40），判定时不使用 | schema L85；runtime.json 抽样 |
| `target_slot` | = `raw_values[20]`，mode3 看谁的血；可为任意 actor（不限 boss）；mode2 不用 | schema L86；总结 L74；未定项 L202 |
| `target_actor` / `target_kind` | 解析后的目标 actor 与 kind；不存在为 null（表内 697 条 mode3 无 null） | schema L87；runtime.json 复核 |
| `parent_slot_v16` | = `raw_values[16]`，指向同场景父 actor_index；**-1 = 无父**（实测 96 只：80 只 m5 + 14 只 m1 + 2 只 m3 孤儿） | schema L88；总结 L75；runtime.json 复核 |
| `parent_actor/kind/class` | 解析后的父；`parent_class ∈ {"real_cf","dual","other",null}`（实测 real_cf 2187、dual 5、other 2、null 96） | schema L89；runtime.json 复核 |
| `box` | `[x1,y1,x2,y2]`，由 `raw_values[10..13]` 按 min/max 归一（倒框、零宽已处理）；mode2 用敌人自身框，CF 用 CF 框 | schema L90；未定项 L203、L208 |
| `x` / `y` | = `raw_values[8..9]`，是**演员锚点/出生点**，不是 box 中心；box 中心须用 `(x1+x2)/2,(y1+y2)/2` 现算 | schema L91、L50；总结 L138 |
| `flag_word_v2` | 可见资格旗，bit3=0x8；引擎 set/testFlag 时 `bic #0xc0000000` 剥 bit30/31，逻辑 `0x80000008` 实际只测 bit3。实测全敌取值 0/8/12/13/15（13 最多 1465 只） | schema L92；未定项 L148；runtime.json 复核 |
| `dead_link` | 导出层审计旗（true 仅说明 rec16 没指向真 CF），**不是隐藏开关** | schema L93、L46；总结 L134 |
| `dead_link_class` | `null` / `dual_gated`(5) / `door_parent_orphan`(2) / `orphan_rec16_neg1`(16) | schema L94、L46；runtime.json 复核 |
| `runtime_override` | `"none"` / `"dual_gated"` / `"dead_hidden"` / `"hidden_orphan"`（实测 2267/5/2/16） | schema L95；runtime.json 复核 |
| `visible_rule` | 人类可读显示规则，四种基础规则 + override 前缀 | schema L96 |

### 2.4 控制场 CF（组门）模型

1. **谁是真 CF**：`kind∈{26,27} 且 data_type≠4`。stage 356 条 cf_index 候选 = 353 真 CF + 3 非候选：s296/a4、s341/a22 是 dt4 双身份（同时进 `dual_objects[]` 与 `non_cf_candidates[]`），s306/a2 是 kind44 门【总结 L81；schema L35】。**禁止用 `data_type==-1` 过滤**（会漏掉 2 个 dt4 双身份）【schema L36】。
2. **触发几何 rec15 = `raw_values[15]`**：`0` = `hero_point_in_box`（英雄坐标点 ∈ CF.box，闭区间 `containsPoint@0xdb5464`）；`1` = `camera_rect_intersects`（相机实时 Rect ∩ CF.box，`intersectsRect@0xdb5534`）；缺失/其它 = null（无几何分派）。**不存在「英雄矩形相交」**【schema L39；总结 L131】。注意：dt4 双身份对象自身的 raw[15] 不是 rec15（如 s341/a22 在 non_cf_candidates 里 rec15=1 只是原值），只有真 CF 才读 rec15。
3. **`+0x3a5` 一次性触发锁**：命中几何即置 1，本场景生命周期内不复位；换房重建【总结 L86；未定项 L116】。
4. **`+0x3a4` 英雄归属匹配锁**（不是「武装位」）：`hero.attr19 == CF.actorId` 才置 1，粘性，换房清 0；为 0 不挂子。运行时写者在 .so 中找不到（仅 3 个只读点）→ 留 hook；移植默认 `cf_hero_owner_gate=false` 旁路【总结 L83-85；schema L48；未定项 L120】。
5. **挂接（只做一次）**：遍历 dt4 敌人，`parent_slot_v16 == CF.actor_index` 即挂到该 CF 名下，`alive_count++`；`+0x39d` 幂等守卫保证只挂一次；挂接数量无上限（5 个 rec18..22 是**显形槽**不是挂怪上限；实测单 CF 最多 linked 14，s110/a2）【总结 L87、L189；schema L115-116、L121；未定项 L130；runtime.json 复核】。**关键：挂接不分 mode**——`linked_children` 包含该 CF 下全部 mode 的子怪（如 s9/a2 的 7 只里含 4 只 mode3），`group_edges`/`mode3_edges` 只是按 mode 分类的边视图；1692 = 1017 + 675 即全部有效挂接。
6. **`+0x3a0` alive_count**：挂接 +1，子怪死亡回调 `max(0,−1)`【总结 L52；未定项 L118】。
7. **关场四条件（`checkFieldClosed@0xab3130`）**：`alive_count==0 且 triggered(+0x3a5)≠0 且 !dead(+0x258) 且 !ui_busy(GM+0x14d)` → 置 dead=1、CF 自身隐身、`doUnLockScreenLogic`、对五槽中 `status=="ok"` 的对象 `clearFlag(0x80000020)+setFlag(0x80000008)`，再由 `doCheckBasicVisbleLogic@0x97317c` 见 0x80000008 置 visible【总结 L48-51、L88；schema L122；未定项 L124】。
8. **五槽解析规则**：槽 = `raw_values[18..22]`，槽值即 actorId（`raw_values[1]==actor_index` 6584/6584）；`raw<=0`（含 -1、0）→ `empty` 跳过（引擎 `ble` 指令）；`raw≥n_actors` → `oob`（target=null，不崩）；字段缺失 → `null`；**只有 `status=="ok"` 关场时放行**【schema L38、L174-175；总结 L130】。表内 2195 个槽位（439×5）实测 ok 228（stage 201 + 塔 27，全部 target_kind=44）、empty 1967，无 oob/null（2 个越界样例 s138/a1、s140/a1 在表外，s138/s140 均不在 226 内）；s71/a1 有两个 ok 槽（slot18、19 都指向 a13），故「200 个有槽 CF / 201 个 ok 槽」【schema L144、L154；runtime.json 复核】。
9. **`ui_busy`（GameManager `+0x14d`）**：结算/弹窗界面打开时为真，期间不关场；关闭后下一帧关场【总结 L89、L147；未定项 L121、L232】。
10. **每帧调用序**：`checkActive → initLinkedObjData → checkFieldClosed → doShowTransformObjLogic`【总结 L61；schema L119；未定项 L112】。

### 2.5 每帧判定流程（A→B→C→D）

```
每 tick（逻辑 40Hz）：
  A. 每个真 CF：if not triggered:
       rec15==0 → 英雄坐标点 ∈ cf.box（闭区间）→ triggered=true
       rec15==1 → 相机实时 Rect ∩ cf.box（闭区间）→ triggered=true
       （+0x3a5 一次性锁，本场景不复位；归属门默认旁路）
  B. 每个 dt4 敌人按 mode：
       m1: 父CF.triggered
       m2: 父CF.triggered 且 英雄坐标点 ∈ 自身.box（闭区间）
       m3: 父CF.triggered 且 target.hp ≤ threshold（th==0 = 目标已死）
       m5: 未死亡(+0x258==0)时总是显示（不等父/不看相机/不看英雄）
  C. 每个 CF 组门结算：
       triggered 且 alive_count==0 且 !dead 且 !ui_busy
       → dead=true、CF 自隐；五槽 ok 对象置 0x80000008 显形
  D. 子怪死亡回调：parent_cf.alive_count = max(0, alive_count-1)
```
【总结 L35-53；未定项 L212-230；定稿JSON `integration_plan.frame_order` L567-572】

- **同帧统一结算**：同帧被多个怪同时判定的，同帧一起 `setVisible(1)`，无「一只延迟一帧」【总结 L59；未定项 L233】。
- **非 dt4 对象**（装饰/机关/NPC/主角）走另一套「相机矩形 ∩ 激活框 + 区域掩码」，与敌人无关，禁止混入【总结 L60；未定项 L234】。

### 2.6 四种敌人模式细则与数量

| mode | 条件 | stage 数量 | 塔数量 | 关键细节 |
|---|---|---:|---:|---|
| 1 | 父 CF 已触发 | 845 | 481 | 「走到触发框，一批怪出现」 |
| 2 | 父 CF 触发 **且** 英雄坐标点 ∈ 自身框 | 185 | 2 | 框全是窄竖条；本次实测全 226 场 187 只框宽 18–102（中位 49）、高 321–767（中位 460） |
| 3 | 父 CF 触发 **且** 目标 HP ≤ 阈值 | 684（th0 395 + th>0 289） | 13（th0 9 + th>0 4） | 阈值是**绝对 HP**：stage 正阈值样本 289 条中位 18000、min 40、max 100000；若把 th=0 计入则中位为 0（口径见五-C5） |
| 5 | 未死亡时总是显示 | 80 | 0 | 血球/木桶/香炉等；80 只 flag 全含 0x8（实测 38 只=0x8、31 只=0xC、11 只=0xD，与未定项 L148 一致） |

【总结 L67-73、L220、L227；schema L130-131；未定项 L259；runtime.json 复核】

- **mode5 外层调度（W5）**：`doActivateLogic@0x977d18` 三个调用者外层均无相机/距离预筛；dt4 在 `0x977da6 beq 0x977e0e` 直接进五模式机，跳过非敌对象的「自身矩形 ∩ 相机矩形」几何块；case5（`rec18=5 → 0x977e2e`）无条件 `setVisible(1)` 并置 `+0x2a0=1` 锁存；`doCheckBasicVisbleLogic` 只看 `+0x2a0≠0 且 +0x258==0` 与 flag 0x8，无相机/距离判断。结论：**进房即 active、每帧 tick/显示，像素交引擎 1280×720 裁剪，屏外不冻结、走进镜头立即见、不重置**【未定项 L145-153、L162；schema L47、L185】。
- **mode3 阈值链可多级**：如 s188 白无常 19965 → HP≤15000 出 2 夜游鬼 → ≤10000 出 2 恶灵犬 → 恶灵犬 ≤40 出对应小鬼（二级链）【总结 L211；未定项 L282-299】。

### 2.7 隐藏 / 激活 / 覆盖机制（对应任务中的「等待激活」）

资料包**没有**名为 `waiting_for_activation` 的状态/字段（全文与 JSON 0 命中），其语义由以下机制承担：

1. **初始全隐**：进房所有 dt4 敌人 `visible=false`（mode5 下一帧即被置 true）【总结 L28、L143；未定项 L238】。
2. **每帧重算显隐**：不新建/不删除，只切 visible【总结 L12】。
3. **`runtime_override` 四类覆盖**（实测 23 只非 none，完整清单）：
   - `hidden_orphan` 16 只（stage 15 + 塔 s164/a11）：父槽 -1，引擎 mode1/mode3 先读父指针 `+0x2dc`，父空 → 隐藏；默认恒隐，`playable_show_dead_links=false` 时不强显【schema L98、L181；总结 L134、L177】。清单：s35/a23,a24；s85/a21；s89/a19；s90/a5；s97/a18；s98/a19；s99/a22；s101/a21；s105/a20；s107/a20；s115/a16；s136/a12；s202/a12；s209/a20；s164/a11。
   - `dead_hidden` 2 只：s306/a8、a9（57 级玄女，v16=2 指向 kind44 门 a2，`parent_class=other`，excluded_edges 2 条）；默认不显示，`s306_orphan_force_show=true` 时绕过父门直接按 mode3 阈值（target=a6）显形——**可玩增强、非忠实**【schema L98、L180；总结 L176；runtime.json 抽样】。
   - `dual_gated` 5 只：s296/a9,a10、s341/a23,a24,a25；父是 dual 对象（`parent_class=dual`，excluded_edges 5 条），初始隐藏，dual 父死亡/条件满足后按 mode3 显形【schema L46、L98；总结 L134；未定项 L71】。
   - 其余 2267 只 `none`，按基础四模式判定。
4. **`dead_link` 三分类分流**（审计旗，不是开关）：`dual_gated` 5 / `door_parent_orphan` 2 / `orphan_rec16_neg1` 16（表内 23 = stage 22 + 塔 1；全库 30 = 表内 23 + 表外 7，**禁止重复加总**）【schema L46、L51、L142；总结 L139、L234-238】。
5. **dual 双身份**：四父（s19/a3 HP328、s296/a4 HP20905、s317/a22 HP22780、s341/a22 HP150000）= 可打可死的怪 + 门组件；9 子（1+2+3+3）初始隐藏、父死后按 mode3 th0 显形；不能纯 CF（不死则 alive_count 不归零→卡关）也不能纯怪（9 子父门控挂在 CF 组件上→丢怪）【未定项 L56-66、L72】。
6. **「等待」的对应物**：CF 等几何触发（`+0x3a5`）、mode2 等英雄点入框、mode3 等目标 HP、组门等 alive_count 归零、关场等 `ui_busy` 解除、mode5 进房即 active 不等任何门【总结 L35-53；未定项 L153】。

### 2.8 计时与相机规则

- 引擎启动请求 40Hz/25ms（`setAnimationInterval(0.025)`），全库无 30Hz 合成常量；帧驱动无 dt 形参（帧计数），相机与出怪在同一帧链【总结 L95-96；schema L162-163】。
- 相机每 tick：`target=(clamp(hero.x−640,0,W−1281), clamp(hero.y−200−360,0,H−721))` → 主导轴 30px 限速（次轴等比）→ 0.1 死区 → 0.5 插值 → 写 `+0x38/+0x3c`；30px 是插值前上限，单帧步进分量 ≤15px；到 95% 需 4.322 帧 = 108.06ms@40Hz（72.0ms@60fps 仅显示口径）【总结 L97-98；未定项 L30-31、L37】。
- 变帧率归一：`α=1−pow(0.5,dt·40)`，限速 1200px/s；墙钟 dt>0.2s 改用 1/60s（切后台不瞬移）【总结 L98-99；schema L164-167】。
- 震屏只进渲染偏移（GameManager `+0x10c/+0x110`），不进相机基底【总结 L100；未定项 L39】。
- 进房 snap：`cam_pos=clamp(hero+(0,−200)−(640,360), [0,W−1281]×[0,H−721])`，s9/s15 英雄 entry y=544 → (0,0)；首帧实际走哪条焦点支（英雄跟随支 −200 → (0,0)，还是 `+0x48` 脚本焦点支无 −200 → (0,47)）静态不可判，留 hook，默认按跟随支 snap【总结 L29；未定项 L25、L32、L44-47；schema L184】。
- 相机单例跨房残留，`onEnter/onExit/initGameScene` 不写 `+0x38/+0x3c`，ctor 置 (0,0)，`stopEffect` 才清零【未定项 L28】。

### 2.9 数量口径（对外唯一，别改）

| 口径 | stage_room 199 房 | 塔 27 层 | 合计/全库 |
|---|---:|---:|---:|
| actors / enemies | 3814 / **1794** | 805 / **496** | 表内 4619 / **2290** |
| mode 1/2/3/5 | 845/185/684/80 | 481/2/13/0 | 1326/187/697/80 |
| 真 CF（rec15 0/1） | 353（300/53） | 86（72/14） | 439（372/67） |
| 有槽 CF / ok 槽 | 200 / 201（全 kind44） | 27 / 27 | 227 / 228 |
| group_edges（m1/m2） | 1017（832/185） | 482 | 1499 |
| mode3_edges | 675 | 13 | 688 |
| excluded_edges | 7（5 dual+2 门） | 0 | 7 |
| 有效父链 = group+mode3 | **1692**（原始非空 1699） | 495（原始 495） | 2187 |
| dead_link（类） | 22（15 orphan+5 dual+2 door） | 1（orphan） | 表内 23 |

【schema L128-144；总结 L219-238；runtime.json `counts` 与本次遍历一致】

- 全库历史口径（不动）：6584 actor / 3009 敌 / 603 控制场（597 模板）/ 死链 30 = 19 orphan + 11 特殊 / 槽 314 = 312 kind44 + 2 越界（s138/a1、s140/a1，n=3，零引用 canonical，表外）【总结 L232；schema L144】。
- 边的全库口径：1963 条 `target_is_cf=true` 合法边（557 个父 CF，每父 1–12 子；1711 m1 + 252 m2）= 房内 1017 + 关外 canonical 111 场 946；另有 190 条 `target_is_cf=false` 全悬空（`target_exists=false`、`src=None`）；1963 中恰 4 条 dst 为四 dual 父【未定项 L111】。

### 2.10 触发/放行条件汇总（一张表）

| 条件 | 判定 | 出处 |
|---|---|---|
| CF 触发（rec15=0） | 英雄坐标点 ∈ CF.box，闭区间，padding=0 | 总结 L39、L57 |
| CF 触发（rec15=1） | 相机实时 Rect（原点 `+0x38/+0x3c`、1280×720）∩ CF.box，闭区间 | 总结 L40、L58 |
| m1 显示 | 父 CF.triggered | 总结 L43 |
| m2 显示 | 父 CF.triggered 且 英雄坐标点 ∈ 自身 box | 总结 L44 |
| m3 显示 | 父 CF.triggered 且 target.hp ≤ threshold（th=0 即 target 死亡） | 总结 L45-46 |
| m5 显示 | `+0x258==0`（未死亡）时总是显示 | 总结 L47 |
| 组门关闭 | triggered 且 alive_count==0 且 !dead 且 !ui_busy | 总结 L49 |
| 槽放行 | 仅 `status=="ok"` 的槽，置 0x80000008 | 总结 L51、L88 |
| 归属门（默认旁路） | `hero.attr19 == CF.actorId` 才允许挂子 | 总结 L83-85 |
| 挂接 | `parent_slot_v16 == CF.actor_index`，仅一次（+0x39d） | 总结 L145；schema L121 |

### 2.11 胜负判定 / remaining / 跳关 / 重进 / 存档恢复（资料包覆盖情况）

- **全局胜负判定：资料包没有**。唯一接近「关卡完成」的是**房间级** CF 组门关闭→kind44 门显形（清场放门），它不是全局胜负/通关规则；文档未定义通关结算、奖励、失败条件【总结 L15、L88；未定项 L133】。
- **`remaining` 统计：资料包 0 命中**。最接近的概念是 CF 的 `alive_count`（`+0x3a0`，组内存活计数，挂接 +1/死亡 −1，归零触发关场），但它是**组内计数**，不是关卡剩余敌人数【总结 L52、L88】。【00规范】L23 提到 DSWS 侧「18 只默认永久隐藏敌人中 5 只原本计入 remaining 需处理」，该口径来自源码侧，资料包无定义、无法复核（见五-C8）。
- **跳关**：无出怪状态层面的跳关规则；只有可达性/入口决策——主线 229 场（199+27+3）、26 场 BOSS/fuben 默认仅 GM、13 drop+26 零引用仅 GM、v1 不做隐藏关；`loadScene@0x989a58` 是唯一加载原语漏斗，存档 `loadGame` 走同一漏斗，请求层（存档/GM/活动）未闭合留 hook【未定项 L87、L94-96、L101】。
- **重进/换房**：文档只有碎片语义——`+0x3a4` 归属锁换房重建清 0；`+0x3a5` 触发锁本场景生命周期不复位（即换房重建）；相机单例跨房残留；进房由 `initAllGameObjectsInSceneEditor@0x97c2ec` 一次建齐【总结 L27、L83、L86；未定项 L28】。**文档未显式定义「重进已清场房间」时 triggered/alive_count/dead/visible 如何重置**；按「进房重建 + 全隐 + 状态新建」可推断为全新状态，但这是推断，不是文档明文。
- **存档恢复**：仅「存档 loadGame 仍走同一加载漏斗」一句【未定项 L87】；**没有**任何出怪运行时状态（triggered/alive_count/dead/visible/attached/owner/ui_busy）的序列化字段或恢复流程。【00规范】L25 要求「快照/恢复/校验需覆盖新增出怪状态」，但资料包 schema §6 的 `counts/history_flags` 是**静态统计快照**（导出期数字），不是运行时存档快照。

### 2.12 波次 / spawn_options / 倍率模式

- 三份 md 与 runtime.json 全文检索 `波次/wave/spawn_options/倍率` 均 **0 命中**。
- 资料包的「组」= CF 组门（触发锁 + alive_count + 五槽）；「分批出现」由 mode1/2/3 条件链与 CF 门产生（如 s188 残血链），**不存在独立 wave 数据结构或波次编号字段**。
- `spawn_options`、「倍率模式」仅在【00规范】L25 出现（「带 spawn_options 的倍率模式应保留原波次逻辑」），属 DSWS 源码现有机制，资料包无对应数据/规则，需源码分析交叉核对。

---

## 三、未定项与文档推荐结论

> 编号沿用文档体系：U1–U5（第 5 轮遗留，W1–W5 闭合）、W1–W5（第 6 轮）、X1–X6（第 7 轮勘误）；U6/U7、V1–V6 在资料包内仅被引用、无条目内容。

| 编号 | 问题 | 文档给的默认 / 推荐 | 出处 |
|---|---|---|---|
| U1/W1-a | 进房首帧相机走哪条焦点支：英雄跟随支（−200，s9/s15 钳后 (0,0)）还是 `+0x48` 脚本焦点支（无 −200，钳后 (0,47)） | 推荐「进房 snap + 房内平滑」，`camera_snap_on_enter=true`；另一支留 hook `updateCamera@0x970838` 入口/出口 | 未定项 L25、L44-47；总结 L268；定稿JSON L52、L100-105 |
| W1-b | 房内相机参数与帧率 | 固定 40Hz 逻辑 tick：30px/帧限速、0.1 死区、0.5 插值、α 公式、dt 钳 0.2→1/60；30Hz 仅作显式 A/B 档 | 未定项 L37-39；schema L162-167；总结 L167-168 |
| W1-c | 震屏是否进相机基底 | 不进；只加渲染偏移（`+0x10c/+0x110`），震后 cam_pos 归位 | 未定项 L39；定稿JSON L80 |
| U2/W2 | 四个双重身份对象的运行时 C++ 类（工厂 9 槽运行时表，静态不可判） | 默认 `special_runtime_class="dual"`（怪+门组件）；`monster`=纯怪不挂门→9 子永不出（丢怪），`cf`=纯触发不可死→卡关，二者仅 A/B；hook `create@0xab4754` 读 `[r0]==0x1ad5f20` | 未定项 L54、L68-72、L79-80；总结 L267；schema L179 |
| W2-子 | 9 子显形时机 | 初始隐藏，四父被击杀后按 mode3 th=0 显形（**注意 s296 目标数据与文档叙述不一致，见五-C1**） | 未定项 L71、L74；定稿JSON L266 |
| U3/W3-a | 26 场 BOSS/fuben 表场是否进主线 | 默认 `fuben_unlock_whitelist=false`，仅 `gm_load_scene=<id>` 强载；待副本入口/解锁/k44 返回三项齐备后再置 true | 未定项 L95、L104；总结 L269；schema L182；定稿JSON L380-385 |
| W3-b | 13 纯 drop + 26 零引用场 | 仅 GM 强载、不挂入口；v1 不做隐藏关（无出口/任务/平衡依据） | 未定项 L96；定稿JSON L384-385 |
| W3-c | 存档/GM/活动等请求层入口 | 静态未闭合（加载原语唯一漏斗已闭合）；留 hook `doLoading@0xa9a5d5` 打 scene id+栈；存档 loadGame 同漏斗 | 未定项 L87；总结 L269 |
| U4/W4-a | 关外 946 条 group 边是否实例化 | 默认 `wire_outer_group_edges=false` 休眠（数据照导、不实例化）；190 条悬空边不建触发器、标 dangling 备查；房内 1017 条做活组门 | 未定项 L127、L138；总结 L180、L270；schema L183 |
| W4-b | 逐条 group 边是否都被 checkFieldClosed 消费 | 数据层 1963/1963 已确认；运行时留 hook 读 `+0x3a0/+0x3a5/+0x258/+0x14d` | 总结 L270；未定项 L111、L135 |
| U5/W5-a | mode5 外层调度（是否加相机预筛） | 进房即 active、未死亡每帧总是 tick/显示；**无开关**，不要加相机门；像素交引擎裁剪、屏外不冻结 | 未定项 L153、L162；schema L185；总结 L178 |
| W5-b | 渲染层 AABB 视觉剔除、`flag_word_v2→+0x25c` 拷贝指令 | 逻辑全激活、绘制交引擎；hook 读 `+0x25c` 终值/渲染层，确认剔除不反作用于逻辑 | 未定项 L150、L162；总结 L271 |
| X1 | 英雄碰撞盒宽高 / 压线是否算命中 | 不需要碰撞盒：点判定、`trigger_padding_px=0`、闭区间压线算进；真机 hook `containsPoint@0xdb5464` 入口验证 | 总结 L263、L275；schema L168-170 |
| X2 | hero.attr19 运行时值与写者 | `cf_hero_owner_gate=false` 旁路；`cf_hero_rec19_source="runtime_unknown"`；hook `0xab3407` 入参 / `0x9b9a8a` 调用点 | 总结 L264；schema L172-173 |
| X3 | 真机有效帧率（40Hz 是否成立） | 逻辑 tick 按 40Hz 实现；hook `GameRunScene::update@0xaa22e8` 时间戳 / `calculateDeltaTime@0xe5366c` | 总结 L265；schema L162 |
| 杂项 | s306/a2、s49/a0 的 C++ 类名 | 不影响「非 CF」定性（s306/a2=kind44 门 `door_transform`；s49/a0=`scene_root` kind22，其下 a29 贪财鬼 mode5）；hook 工厂 vptr | 总结 L251、L266 |
| 开关 | `s306_orphan_force_show` | 默认 **false**；true = 绕过父门直接按 mode3 阈值强显 s306/a8,a9（可玩增强，非忠实） | schema L180；总结 L176 |
| 开关 | `playable_show_dead_links` | 默认 **false**；true = 强显 rec16=-1 孤儿（仅调试；表内 16、全库 19 另含表外 3） | schema L181；总结 L177 |
| 开关 | `trigger_padding_px` | 默认 **0**（忠实）；仅可玩加宽时 >0（只外扩英雄点判定） | schema L170；总结 L169 |
| 开关 | `camera_snap_on_enter` | 默认 **true**；false = 纯平滑（首帧从残留位置滑入），仅 A/B | schema L184；未定项 L47、L91-98 |
| 轮次 | U6/U7、V1–V6（任务完成度来源、锁屏消费端等） | 资料包称与出怪层无关、按原文档 hook；**资料包内无条目内容**，索引指向资料包外《裁决\_总裁定_轮3/4.md》（本次按范围未读） | 总结 L4、L272、L294 |
| 缺口 | 出怪运行时状态的存档快照/恢复字段 | **资料包未定义、无默认值**；【00规范】L25 要求快照/恢复/校验覆盖新增出怪状态，需改造时拍板 | 00规范 L25；schema §6 仅静态计数 |
| 缺口 | `waiting_for_activation` / `spawn_options` 倍率 / `remaining` 衔接 | **资料包无**；仅【00规范】L23、L25 从 DSWS 源码侧提及，需 C/D 源码分析后交叉核对 | 00规范 L23、L25 |

> 文档自述闭合状态：第 5/6/7 轮五角色共板辩论 U1–U7、V1–V6、W1–W5、X1–X6 全部 5/5 全票闭合；「无法静态判定的地方一律留 hook，没有猜」【总结 L4】。

---

## 四、对游戏接入的硬性要求清单

| 编号 | 要求 | 出处 |
|---|---|---|
| R1 | **运行时直接读 `data/spawn_runtime.json`（schema r7-1，226 场景）**，不要从 spawn_master/cf_index/scenes_raw 自己拼；数据契约字段以 schema 为准 | 总结 L122；schema L3-5、L17 |
| R2 | **读表前确认编译产物机制**：【00规范】要求把 JSON 编译为 `assets/compiled/spawn_runtime.bin` 供 `LegacyLibrary.read_json("spawn_runtime.json")` 读取（并标注「需确认实际读表机制/资源格式」）；**资料包正文未提 .bin 编译步骤**，schema §9 只给了 `tools\build_spawn_runtime.py` 重新生成 JSON 的自检命令，不是 bin 编译 | 00规范 L24；schema L191-195 |
| R3 | 严格执行 **12 条读表铁律**：真 CF 过滤（kind∈{26,27} 且 data_type≠4，禁用 data_type==-1）；五槽只读真 CF；槽解析（≤0 empty、≥n oob→null 不崩、仅 ok 放行）；rec15 几何；父链接分类；dual 视图；dead_link 仅审计旗；mode5 规则；owner 门旁路；视图按 (scene_id,actor_index) 去重；锚点/HP 口径；死链加总 | schema L33-51；总结 L124-139 |
| R4 | **进房一次建齐全部 actor（敌人+非敌），所有 dt4 敌人初始 `visible=false`**（mode5 下一帧由判定置 true）；对象全程不新建、不删除 | 总结 L143；未定项 L238；总结 L12 |
| R5 | 每个真 CF 建一条状态记录：`{triggered, geometry(rec15), alive_count, dead, slots[5], box, owner_match, attached}`（对应 +0x3a5/+0x3a8/+0x3a0/+0x258/+0x3a4/+0x39d） | 总结 L144；未定项 L239、L128 |
| R6 | **挂接只做一次**：遍历 enemies，`parent_slot_v16==cf.actor_index` → 记 `enemy.parent_cf`、`cf.alive_count=linked_count`（stage 合计 1692、塔 495）；挂接幂等、无上限；**不分 mode**，m1/m2/m3 子怪都计入 alive_count | 总结 L145、L87；schema L115-116、L121 |
| R7 | **统一 40Hz 逻辑 tick**，相机与出怪同一帧链；不得使用 30Hz/900px/s/144.1ms 旧口径；30Hz 仅允许显式 A/B 档 | 总结 L16、L95-101、L193；schema L162-163 |
| R8 | 每帧严格按 **A（CF 触发）→ B（敌人 mode 判定）→ C（组门结算）** 顺序，D 在子怪死亡回调执行；同帧统一结算，禁止逐只延迟一帧 | 总结 L35-53、L59、L146；未定项 L212-233 |
| R9 | 触发几何只用**英雄坐标点**（闭区间、`trigger_padding_px=0`）与 rec15=1 的**相机实时 Rect**；禁止英雄矩形相交；相机 Rect 原点取 `+0x38/+0x3c`、尺寸 1280×720 每帧重建 | 总结 L57-58、L131；schema L39、L168-170 |
| R10 | 敌人只按 mode 1/2/3/5 判定；mode3 用**绝对 HP** 阈值（th=0 即目标死亡），HP 取 `enemy_hp_col12` 原值，**禁止减 73**；非 mode3 的 threshold 残留值不得使用 | 总结 L71、L138、L190；schema L50、L83；未定项 L223 |
| R11 | **mode5 不进相机/父门判定**：未死亡时总是显示，进房即 active、屏外不冻结；渲染裁剪不得反作用于逻辑状态 | 总结 L135、L178；未定项 L145-162 |
| R12 | **非 dt4 对象不进敌人五模式**，走「相机矩形 ∩ 激活框 + 区域掩码」另一套 | 总结 L60；未定项 L234、L243 |
| R13 | 组门关闭必须同时满足四条件 `alive_count==0 && triggered && !dead && !ui_busy`；关场动作 = 置 dead、CF 自隐、对 ok 槽 `clearFlag(0x80000020)+setFlag(0x80000008)`；**仅 status=ok 槽放行** | 总结 L48-51、L88；schema L122；未定项 L124 |
| R14 | **ui_busy 门**：结算/弹窗（GameManager `+0x14d`）打开期间不关场，关闭后下一帧才允许关场 | 总结 L89、L147；未定项 L232 |
| R15 | 死亡回调必须扣减 `parent_cf.alive_count=max(0, alive_count-1)`，并保证每只子怪只扣一次 | 总结 L52、L146；未定项 L229 |
| R16 | **归属门默认旁路** `cf_hero_owner_gate=false`；`owner_gate.hero_attr19_must_equal` 仅作 hook 对照，不得默认启用 | 总结 L83-85、L136、L171；schema L48、L172 |
| R17 | **dual 双身份按 dual 实现**（怪 + 门组件，不跑 CF 逻辑）：s296/a4、s341/a22（+表外 s19/a3、s317/a22）；5 只 dual_gated 子怪初始隐藏、随 dual 父条件显形；禁止把 dual 当纯 CF 或纯怪 | 总结 L133、L175；schema L45、L179；未定项 L68-80 |
| R18 | **隐藏敌人按 override 分流，禁止一刀切**：16 只 hidden_orphan 恒隐；2 只 dead_hidden（s306/a8,a9）默认隐（`s306_orphan_force_show=false`）；5 只 dual_gated 条件显形；`playable_show_dead_links=false` 时不得强显孤儿 | schema L46、L98、L180-181；总结 L134、L148、L176-177 |
| R19 | **范围保守**：主线只接房内 1017 条 group 边 + 675 条 mode3 边（1692 有效父链）；关外 946 条休眠不实例化、190 悬空边不建触发器；26 场 BOSS/fuben 默认仅 GM（`fuben_unlock_whitelist=false`），13 drop+26 零引用仅 GM、不做隐藏关 | 未定项 L94-96、L127、L138；总结 L180 |
| R20 | **相机按 W1 公式实现**：进房 snap、房内 30px 限速/0.1 死区/0.5 插值/α 公式/dt 钳；震屏只进渲染偏移 | 未定项 L34-39；schema L164-167、L184、L187 |
| R21 | **数据校验**：以 `build_spawn_runtime.py` 断言口径自检（stage 3814/1794/845/185/684/80、353 CF、201 ok 槽、dead_link 22、1017/675/7、塔 496/86）；接入后用 s9、s188 两个对照例与 4 条高信号肉眼验收（s9 压线、CF 框、s306 第一眼、JSON 桌面核对） | schema L191-195；总结 L199-213、L274-278 |
| R22 | **快照/恢复/校验必须覆盖新增出怪状态**（triggered/alive_count/dead/visible/attached/owner_match/ui_busy 等）；资料包未给字段，需在改造设计中补齐并与 DSWS 现有存档/remaining/spawn_options 机制交叉核对 | 00规范 L25；schema §6（仅静态计数，非运行时快照） |
| R23 | **协作纪律**：只读阶段不得修改 `01_源代码`、`03_游戏资源`、`build\dsxy`；所有结论给证据（文件+行号/JSON 路径/脚本输出）；禁止启动游戏 GUI，验证只用 Godot `--headless`；各人只写自己的输出文件 | 00规范 L28-32 |

---

## 五、文档间矛盾 / 模糊点与我的判断

### C1. s296/a9,a10 的 mode3 目标：W2 文档叙述与 runtime.json 数据不一致（重要）

- **文档说法**：【未定项】L15、L64、L71 称四 dual 父的「9 子」均为 mode3 th=0、**目标=四父**（s296 应为 a4）；L71 明确「四父被击杀（HP≤0）→ 其门下 9 子按 mode3（th=0，目标=四父）显形」。
- **数据实测**：【runtime.json】s296 中 a9/a10（55级天兵弓手）`target_slot=20 → target_actor=6`（a6 是另一只普通 kind60 天兵守卫，mode1、v16=1 挂真 CF a1），**不是 dual 父 a4**；同场 a3 目标也是 a6、a7/a8 目标是 a5。而 s341/a23-25 实测 target=22（=dual 父 a22），与文档一致；s19/s317 不在表内无法复核。
- **我的判断**：runtime.json 是 schema r7-1 权威运行时契约（【总结】L122 要求运行时直接读它），**实现应先按 JSON 数据驱动**（s296 a9/a10 等 a6 死亡）；但因原始 `spawn_master.json` 不在资料包内，无法判定是 W2 第 6 轮叙述笔误还是 JSON 导出解析偏差，**需 B 数据分析用 raw 源复核**，并在改造方案中拍板「s296 弓手到底等 a4 还是 a6 死」（二者同 kind 同 HP 20905，但死亡时序不同，直接影响出怪节奏）。在拍板前，代码应保留 target 字段驱动、不要硬编码「目标=dual 父」。

### C2. 两个「26」指代完全不同的集合，极易混淆

- W3 中「**26 场 BOSS/fuben 表场**」= 3 fuben（13/22/31）+ 23 BOSSfubengMap（224/227/230/233-242/274/277-280/320/323-326），默认 `fuben_unlock_whitelist=false` 仅 GM【未定项 L88、L95；定稿JSON L300-330】。
- 「**26 场全源零引用场**」= 126/138/140/141/142/169-178/287-291/316/319/327/331/343/344，默认仅 GM【未定项 L88；定稿JSON L347-374】。
- 【未定项】L16 把「26 场 BOSS/fuben 默认不进；13 纯 drop + 26 零引用仅 GM」并列，数字相同但集合不同。**判断**：实现时必须分两张表、两个开关语义，禁止合并成「52 场」或互相套用。

### C3. 两套 145 场分类轴并存，数字不同

- 第 5 轮门轴「27/12/76/13/17」（【未定项】L5）与第 6 轮入口轴「27/1/52/39/26」（【未定项】L88）都是 145 但构成不同；文档 L89 已声明「两轴并存、用途不同」。**判断**：出怪判定层只消费 runtime.json 的 226 场；145 场分类仅服务入口/可达性，门轴 12/76/17 的定义在资料包内缺失（指向包外《出怪机制与出怪量.md》），不得把它们当出怪场景数或写进实现断言。

### C4. rec15 数量存在两套口径

- 【未定项】L205 写「rec15：0=英雄入框（474）；1=相机相交（123 模板 / 126 全量）」，这是**全库 603 CF（597 模板）历史口径**；runtime 表内 439 真 CF 实测为 372/67（stage 300/53 + 塔 72/14）。**判断**：接入与校验以 runtime.json 为准；474/123/126 仅作历史背景，不得用于 226 场断言。

### C5. mode3 阈值「中位 18000/15000」省略了样本口径

- 【总结】L71 称 stage 阈值中位 18000；本次实测 stage 684 条 mode3 中 395 条 th=0，**全样本中位为 0**；仅 th>0 的 289 条中位才是 18000（全 226 场 th>0 共 293 条，中位 15000，与【未定项】L259 一致）。**判断**：文档数字本身正确，但引用时必须注明「仅正阈值样本」，否则校验脚本若对全样本求中位会误判为 0。

### C6. 「在屏/屏外 1226/568」无判定方法

- 【未定项】L5 锁定 199 房 1794 敌「在屏/屏外 1226/568」，但三份文档未给「在屏」定义（按进房首帧相机？按 CF 框？）与计算脚本；runtime.json 敌人条目也没有 onscreen 字段（24 字段实测无）。W5 仅给 room0 15 只中 11 在屏/4 屏外的例子（s9 a21、s84 a20、s104 a19、s104 a22）【未定项 L149】。**判断**：该数仅作历史锁定口径，不参与运行时判定；运行时可见性由每帧规则决定，不要在 Godot 侧新增静态在屏标记。

### C7. 【00规范】「全部场景 flags==4」在资料包内无对应

- 【00规范】L22 称「全部场景 `flags == 4`；与招财/斗神/斗神连战/教学场景无重叠（需自己确认含义）」。但 runtime.json 场景对象**没有 flags 字段**（16 字段实测），敌人 `flag_word_v2` 取值为 0/8/12/13/15（无 4），资料包也未出现「招财/斗神/斗神连战/教学」场景名。**判断**：这是 DSWS 源码侧的场景标志概念，不能用资料包证实/证伪，留待 C/D 源码分析；严禁把敌人 `flag_word_v2` 与场景 `flags` 混为一谈。

### C8. 「18 只永久隐藏中 5 只原本计入 remaining」无法从资料包验证，且数字易与 dual_gated 混淆

- 【00规范】L23 的 18 只 = 16 hidden_orphan + 2 dead_hidden，与 runtime.json 实测完全一致；但「其中 5 只原本计入 remaining」在资料包无任何字段支持（remaining 0 命中）。注意资料包另有 **5 只 dual_gated**（s296 a9/a10、s341 a23-25），它们是**条件满足后显形**而非永久隐藏，数字同为 5 但集合不同。**判断**：remaining 统计口径属 DSWS 源码侧，需 C 分析核对；资料包能提供的是 18 只隐藏清单与 5 只 dual_gated 清单，改造时不得把两者合并或互相替代。

### C9. 重进/跳关/存档恢复只有碎片语义，无完整状态机

- 文档仅给出：换房重建（+0x3a4 清 0、+0x3a5 不复位）、相机单例残留、存档 loadGame 走同一加载漏斗【总结 L83、L86；未定项 L28、L87】；没有定义出怪状态的序列化、重进重置、跳关继承。【00规范】L25 又要求快照/恢复/校验覆盖新增状态。**判断**：这是改造设计必须新拍板的缺口，不能从资料包推出原版存档行为；建议在 P 方案中显式定义「进房=全新建齐+全隐+状态归零」的重进语义，并把 triggered/alive_count/dead/visible/attached 纳入存档快照（具体字段待与 D 源码分析对齐）。

### C10. 「波次 / spawn_options / 倍率 / waiting_for_activation」在资料包完全缺失

- 三份 md + runtime.json 全文检索 0 命中；资料包的「组」是 CF 组门、「分批」是条件链，没有 wave 结构。**判断**：移植时不得假设资料包存在波次/倍率/等待激活字段；若 DSWS 现有 spawn_options 倍率逻辑要保留（【00规范】L25），属源码侧改造决策，需与 C 分析交叉核对后在 P 方案中明确「保留原波次逻辑」的具体边界。

### C11. 「1692 父链 / 1017 组门边 / 675 mode3 边」的挂接范围易被误读

- 【总结】L159 P3 行写「1692 条父链接全挂；1017 条 m1/m2 组门边 + 675 条 m3 父链」，而【未定项】L252 P3 只写「1017 条边」。**判断**：三者不矛盾——挂接按 v16 对全部子怪（1692 条有效边，stage），`group_edges`/`mode3_edges` 只是按 mode 分类的边视图；CF 的 `alive_count` 对**所有**挂接子怪计数（含 mode3，如 s9/a2 挂的 7 只含 4 只 m3），组门关闭由 alive_count 驱动，与边表分类无关。实现时不要只挂 1017 条 group 边而漏挂 675 条 mode3 子怪，否则 alive_count 永不归零、门不开。

### C12. W2 文档 L69 与同节表格自相矛盾（rec15 取值）

- 【未定项】L69 写「四父……`rec15` 取该行 v15：s19/s296 = 1，s317/s341 = 1」，但同节 L58-61 表格列的**同场真 CF（kind27）rec15 全部为 0**，runtime.json 中四个真 CF（s19/a4、s296/a1、s317/a20、s341/a20）也均为 rec15=0（s341/a22 自身 raw[15]=1 是 dt4 原值，不是 CF 几何）。**判断**：L69 这句疑似笔误（把 dual 父自身 raw[15] 与真 CF rec15 混写）；几何触发一律读**真 CF** 的 rec15（表内均为 0），dt4 双身份的 raw[15] 不得当 rec15（与铁律 2 同理）。

### C13. s306 强显开关的语义需要在实现时细化

- 【schema】L180 称 `s306_orphan_force_show=true` 时「绕过父门直接按 mode3 阈值显形」；但 s306/a8,a9 的父是 kind44 门 a2（`parent_class=other`），其 mode3 目标是 a6（仙鹤精英）。**判断**：该开关下「绕过父门」具体指跳过 CF triggered 条件、只保留 target.hp≤threshold 判定（与文档措辞一致），但文档未说明此时它们是否计入 CF a1 的 alive_count（实测它们 v16=2 不挂 a1，故不计入）；实现应保持「不挂 CF、不影响组门」，仅改变自身显隐。

### C14. 文档对「mode3 目标可为任意 actor」的运行时 HP 读取只给原则

- 【总结】L74 明确目标可任意 actor（不限 boss），但未说明 Godot 侧目标死亡/HP 读取的统一接口（目标可能是门、机关、dual 父、其他怪）。**判断**：这是实现层缺口，需在 C 源码分析后定义统一的 `get_hp(target_actor)` 与死亡事件订阅；资料包只保证数据层 `target_actor` 已解析（表内无 null）。

---

## 六、未确认或文档没说的点

1. **`waiting_for_activation` / `spawn_options` / 倍率模式 / `remaining` / 波次 / 全局胜负判定**：资料包三份 md 与 runtime.json 全部 0 命中；仅【00规范】L23、L25 从 DSWS 源码侧提及，含义与现状必须由 C（战斗出怪流程）/D（关卡存档读表）源码分析确认。
2. **出怪运行时状态的存档快照与恢复字段、重进/跳关语义**：资料包无定义；schema §6 只是导出期静态计数快照。【00规范】L25 要求覆盖，需改造设计新拍板（见五-C9）。
3. **场景级 `flags==4` 与「招财/斗神/斗神连战/教学场景」**：资料包无此字段/场景名，无法复核【00规范】L22。
4. **18 只隐藏敌人中「原本计入 remaining 的 5 只」具体是哪 5 只**：资料包无字段；不要与 5 只 dual_gated 混淆（见五-C8）。
5. **s296/a9,a10 目标矛盾（C1）**：需用包外原始 `spawn_master.json`/`cf_index.json` 或 B 数据分析复核，才能判定是文档笔误还是导出解析问题。
6. **U6/U7、V1–V6 的具体条目**：资料包仅在【总结】L4、L272 引用（任务完成度来源、锁屏消费端等），内容在资料包外《裁决\_总裁定_轮3/4.md》；该裁决目录实际位于 `C:\Users\Administrator\Desktop\11\XYDS\目前进度\10_出怪系统\裁决`（资料包内未复制），本次按「仅资料包文档」范围未读取。
7. **真机 hook 项全部未闭环**：hero.attr19 运行时值与写者（X2）、真机有效帧率（X3）、四 dual 运行时类 vtable（W2）、首帧相机焦点支（W1）、渲染 AABB 剔除与 `+0x25c` 拷贝（W5）、存档/GM/活动请求层（W3）、逐条边消费（W4）。
8. **「在屏/屏外 1226/568」的判定方法**：无定义、无脚本（见五-C6）。
9. **`spawn_runtime.bin` 编译产物与 `LegacyLibrary.read_json` 实际读表机制**：资料包未提编译；【00规范】L24 自己标注「需确认」，需 D 源码分析核实资源格式与读取链路。
10. **非 dt4 对象的「相机矩形 ∩ 激活框 + 区域掩码」具体字段与实现**：资料包只给原则（【总结】L60），未给字段表。
11. **塔层重进/塔内跨层与 canonical 场景复用关系**：资料包只给 floor→scene 映射（f1-3=s217/218/219，f4-27=s145..168），未说明同一 canonical 场景承载多层时的状态隔离与重进规则。
12. **mode3 任意目标的 HP/死亡统一接口**：数据层已解析 target_actor，运行时如何取 HP、订阅死亡未定义（见五-C14）。
13. **`s169–180`（12 场 221 敌）等 145 场外场景的资源/入口现状**：文档只给「已解析通道零引用/弱引用」结论与 GM 策略，未给 DSWS 工程内这些场景资源是否齐备的信息。
14. **【00规范】L21 的「226 场景 dt4 共 2290 只与 enemies 完全一致」已由本次脚本独立复核为真**；但同条「flags==4」（L22）无法复核（见第 3 点）。

---

## 七、改造设计时必须遵守的约束（10 条）

1. **唯一数据源**：运行时只读 `spawn_runtime.json`（r7-1，226 场景），禁止从 raw 自行拼表；`dual_objects[]/non_cf_candidates[]` 是视图不是额外 actor，跨数组按 `(scene_id, actor_index)` 去重，统计以 `counts` 为准、三数组不得相加【总结 L122、L137；schema L49】。
2. **12 条读表铁律不可违反**：真 CF 过滤、五槽只读真 CF、槽位三态解析、rec15 几何、父链接三分类、dual 视图、dead_link 仅审计旗、mode5 规则、owner 门旁路、去重、锚点/HP 原值、死链 23/30 不加总【schema §2】。
3. **建齐 + 全隐 + 每帧重算**：进房一次建齐全部 actor 且 dt4 全隐；每帧 A→B→C→D 同帧统一结算，不新建/删除对象、不逐只延迟【总结 L12、L35-53、L59】。
4. **40Hz 统一 tick 与相机口径**：30px/tick=1200px/s、0.1 死区、0.5 插值、α 公式、dt 钳 0.2→1/60、进房 snap、震屏只进渲染偏移；禁止沿用 30Hz/900px/s 旧口径【总结 L95-101、L250；未定项 L34-39】。
5. **默认开关照抄、改动必须显式留痕**：owner 门 false、dead_link 不自动隐藏、dual、s306 不强显、孤儿不强显、26 场不进、946 边不接、snap=true、padding=0【schema §8；总结 §2.6】。
6. **隐藏敌人按 override 分流**：16 orphan 恒隐、2 dead_hidden 默认隐、5 dual_gated 随 dual 父条件显形；禁止 `dead_link==true → 永不显示` 一刀切，也禁止把 5 只 dual_gated 当永久隐藏【schema L98；总结 L148、L174-177】。
7. **组门计数与放行**：alive_count 对全部 v16 子怪（含 mode3）计数、死亡回调 `max(0,−1)`；关场四条件 + ui_busy 门；仅 ok 槽放行并置 0x80000008；五槽是显形槽不是挂怪上限【总结 L48-52、L88-89；未定项 L124】。
8. **范围保守、不做无依据扩展**：主线 199+27+3；关外 946 边休眠、190 悬空不建、26 表场与 39 弱/零场仅 GM；v1 不做隐藏关、不接无入口副本【未定项 W3/W4】。
9. **未定项留 hook/开关、不猜**：真机数值与类名类问题（attr19、帧率、vtable、首帧分支、AABB、请求层）一律 hook 对照；验证只用 Godot headless，不启动游戏、不改源码与资源【总结 L259-272；00规范 L28-30】。
10. **新增出怪状态必须纳入快照/恢复/校验设计**：triggered/alive_count/dead/visible/attached/owner_match/ui_busy 等状态的存档序列化、重进重置、跳关语义需在 P 方案中显式定义；与 DSWS 现有 remaining、spawn_options 倍率、waiting_for_activation 机制的衔接，必须等 C/D 源码分析结论后再拍板，不得用资料包外推【00规范 L23-25；本文件第六节】。

---

> 附：本次复核所用只读 Python 脚本（遍历 226 场景、核对 counts/字段并集/边交叉一致性/隐藏清单/阈值口径）存于系统临时目录 `%TEMP%\a_doc_sample*.py`，未写入项目目录；所有数据结论均可由 `data\spawn_runtime.json` 重新遍历复现。
