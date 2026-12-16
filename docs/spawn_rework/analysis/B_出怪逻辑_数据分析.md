# B · 出怪逻辑资料包 —— spawn_runtime.json 数据实证分析

> 分析角度：**仅从「出怪逻辑资料包的数据实证」独立统计与核实**，供后续交叉核对与改造讨论。
> 主数据源：`C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json`（2,483,030 字节，约 2.37 MiB；文件内 `generated_at=2026-12-16`、`schema_version="r7-1"`、`source_round=7`）。
> 旁证源（只读，用于回答「flags / remaining / 特殊场景」等资料包内无字段的问题）：DSWS 源码 `01_源代码\` 与编译资源 `03_游戏资源\assets\assets\compiled\`（347 个 `scenes/*.bin`、`tables.bin`、`logic/stages.bin`、`logic/ai/*.bin`）。
> 复跑脚本：`scripts\01_explore_structure.py` … `10_final_numbers.py`（Python 3.13）；`godot_dump\dump.gd` / `dump2_hp.gd` / `build_bin_proof.gd`（Godot 4.7.2 headless 解码 .bin）；中间输出 `scripts\out_*.txt`、`out_03_scenes.csv`、`out_godot\dump.json`（6.8 MB 全量解码）、`out_godot\spawn_runtime.sample.bin`（编译格式验证件）。
> 纪律：未修改任何源码/资源，未启动游戏；Godot 仅以 `--headless --script` 只读解码。用户本轮另传两张截图（存档选择/导出存档界面与手机键盘），属存档导出 UI，未附 `.sav` 数据，与本统计无关，不影响结论。

---

## 一、摘要（15 条，均带数字与验证方式）

1. **顶层 12 个 key、`scenes` 是长度 226 的数组**（不是 schema 文档 §1 所写的 `obj[226]`）；场景对象 16 个 key、敌人条目 24 个 key、真 CF 条目 14 个 key。验证：`01_explore_structure.py`、`10_final_numbers.py`。
2. **226 场景 = 199 个 `stage_room`（关卡房）+ 27 个 `tower_floor`（镇妖塔层）**；关卡房覆盖 75 个 stage_id（0–76 中缺 4、5），`room_index` 分布 0:75 / 1:66 / 2:58；塔层 `tower_floor=1..27` 唯一，映射 scene 为 1→s217、2→s218、3→s219、4..27→s145..s168（非单调）。验证：`03_full_audit.py`。
3. **敌人总数 2290 = 关卡 1794 + 塔 496**；mode 分布全局 `1:1326 / 2:187 / 3:697 / 5:80`（关卡 845/185/684/80，塔 481/2/13/0）。验证：`03` 与顶层 `counts` 块逐项对账，**全部 OK**。
4. **「2290 只敌人与 dt4 一致」成立，且经第二来源独立验证**：JSON 内 2290 条敌人 `data_type` 全为 4；用 Godot 解码 226 个 `scenes/<id>.bin` + `scenes/config.bin` 的 object_types，按 `definition[4]==4` 重数，原始 dt4 actor 合计**恰好 2290**，逐场景 0 不一致。验证：`04_remaining_check.py` A/B 节。
5. **「全部 flags==4」要分三层看，不能混为一谈**：① JSON 内**没有** `flags` 字段（全文 `flags` 仅命中 `history_flags` 这个 key 名 1 次）；② 敌人 `data_type` 恒为 4（CF 恒为 -1），但敌人 `flag_word_v2` 取值为 **13×1465、12×783、8×40、15×1、0×1，没有任何一只等于 4**；③ DSWS 源码使用的场景级 `scene.flags`（`combat_arena.gd:362/374/406/608`）在 **226 个纳入场景中 226/226=4**，但全库 347 个场景 bin 中另有 **11 个非 4**（10 个 flags=1：s0/1/3/5/6/7/8/144/335/336；1 个 flags=2：s2），它们均不在 226 内。验证：`04` A 节、`07_hp_and_flags.py`。
6. **18 只默认永久隐藏敌人真实存在**：`runtime_override=hidden_orphan` 16 只（关卡 15 + 塔 s164/a11）+ `dead_hidden` 2 只（s306/a8、a9）；与 `dead_link=true`（23 只）、`dead_link_class`（orphan 16 / dual_gated 5 / door 2）完全对应。验证：`03` 第 5 节全清单。
7. **「18 只中有 5 只会被现网 DSWS 算法错误计入 remaining」已定位到具体场次与 actor**：s90/a5、s136/a12、s202/a12、s306/a8、s306/a9。算法：`combat_arena.gd:390-394` 对每个 dt4 且 `v[14]>=0` 的 actor 建怪，`_add_enemy` 末尾 `counts_for_clear = boss_actor or AI 机名以 "e" 开头`（`:541`），命中则 `remaining += 1`（`:393-394`），死亡才 `-=1`（`:1369-1370`）。18 只均非 boss（`v22∈{0,-1}`、敌人表 `row[3][0]=-1`），其中 5 只 AI 机名为 `eJiguanshou2 / eBianfuguai / eBianfuguai / eXiannv / eXiannv`；其余 13 只机名为 `dJiutanzi`×11（可破坏酒坛，`:507`）与 `trapdici`×2（陷阱），不计入。验证：`05_remaining_and_modes.py` + `out_godot/dump.json`（AI 机器名来自 `logic/ai/*.bin` 75 台）。
8. **注意区分另一组数字同为 5 的 `dual_gated`**：s296/a9,a10、s341/a23,a24,a25 是「条件满足后显形」的双身份门控怪，**不是**永久隐藏，与第 7 条的 5 只集合不同，禁止合并。验证：`03` 第 5 节。
9. **与招财/斗神/斗神连战/教学场景的重叠结论（数据层 + 源码规则层双口径）**：JSON 的 `stage_name` 全文扫描，招财/教学/连战/仙魔/避敌/双鬼均 **0 命中**，「斗神」仅 3 条（s340/s341/s342，stage 67「斗神归来三（挑战）」三个房间，属主线挑战房，不是 DSWS 的斗神玩法）；源码规则集与 226 的交集全部为 **0**：招财入口 s287–291（表 45 `values[5]`）、斗神地图 23 张（表 34 `values[0]`：224/227/230/233–242/274/277–280/320/323/324/325/326）、斗神连战固定场 s239、教学 s220/243/328/332（出口 222/223/330/334 同 0）。**例外**：斗神连战注入用的 13 个 boss 源场景（32/38/44/55/74/95/110/122/137/264/273/309/318）**全部在 226 内**——它们是普通主线房，运行时才被拷贝进 s239。验证：`05` 第 3 节、`07`。
10. **`spawn_options`/倍率模式在本 JSON 中 0 命中**（原始文本与 key 并集双重确认），`stages.bin` 的 75 个关卡目录中也 **0 个静态 `spawn_options`**；它是 DSWS 运行时/存档层字段 `state.settings.stage_options={amount:1..5, speed∈{1,3,5,8,12,16}, difficulty}`，入场时写入 `stage.spawn_options=[amount,speed]`（仅非默认时），由 `StageRules.spawn_slots()` 选普通怪复制。验证：`08_misc.py`、`stage_rules.gd:77-134`、`combat_arena.gd:363-371`、`main.gd:1142-1144`。
11. **没有「波次/wave」结构**：JSON 无 wave 层；所谓「组」是 CF 组门（`group_edges` 1499 条 = mode1 1312 + mode2 187），「分批」是 mode3 条件链（`mode3_edges` 688 条）。空波次不存在；226 场景敌人/CF 数组均非空，`group_edges` 也全部非空；`mode3_edges` 为空的有 94 个场景（正常）。
12. **引用完整性 0 硬伤**：场景内 `(scene_id, actor_index)` 无重复、敌人与 CF 编号不相交；1499+688+7 条边端点全部可解析且 mode 与敌人一致；CF `linked_children` 与敌人 `parent_slot_v16` 双向一致（0 不符）；228 个 ok 槽全部指向 kind=44 门、无 null、无越界（`target_actor ≤ n_actors`）；`n_actors` 与编译 bin 实际 actor 数 226/226 一致。验证：`03` 第 6 节、`06_final_checks.py`。
13. **228 个 ok 槽的门对象有 227 个未导出**：JSON 只导出敌人 + 真 CF + 3 个非 CF 候选（含 s306/a2 门），其余 kind44 门只存在于场景 bin（计入 `n_actors`）；消费方若要门坐标必须回读 legacy 场景数据。
14. **异常值均为「设计内/口径差」，未发现损坏型脏数据**：HP 有 30 个实例与 DSWS `tables.bin` 敌人表 col12 不一致（26 个 s340–342 挑战怪统一 150000、s342/a25 为 3,500,001；4 个塔 boss s160/a6=150 万、s163/a26=250 万、s166/a33=300 万、s168/a30=500 万；其余 2260 只完全一致）；`flag_word_v2=0` 仅 s115/a16（隐藏孤儿）、`=15` 仅 s4/a5（普通 mode3）；982/2290 个敌人锚点 `(x,y)` 不在自身 box 内（锚点≠盒中心，schema 已声明）；box 超出 1280×720/含负坐标是房间坐标系正常现象（无 x1>x2/y1>y2 反转）。
15. **可直接编译进 Godot**：`LegacyLibrary.read_json("spawn_runtime.json")` 在 `use_compiled=true` 时读 `res://assets/compiled/spawn_runtime.bin`，容器格式为 `u32 magic=1146312793("YXSD") + u32 ver=2 + u64 source_bytes + var_to_bytes(payload)`（`legacy_library.gd:289-307`）；已用 Godot 4.7.2 生成 `spawn_runtime.sample.bin`（2,564,880 字节）并回读成功（226 场景、首场景 s4）。但现网源码全库检索 `spawn_runtime`/`dt4` **0 命中**，尚无加载器，需新写接入代码。

---

## 二、数据结构逐层说明 + 样例

### 2.1 顶层（12 个 key）

| key | 类型 | 内容/实测 |
|---|---|---|
| `schema_version` | str | `"r7-1"` |
| `generated_at` | str | `"2026-12-16"` |
| `source_round` | int | `7` |
| `title` / `description` | str | 契约标题与 X1–X6 裁定摘要（111 字） |
| `sources` | dict(5) | 导出源：spawn_master.json、cf_index.json、出怪量分解_逐关.csv、stages_full.json、debate 裁决目录（**这 5 个源文件不在本资料包副本内**） |
| `read_rules` | list[12] | 读表规则（真 CF 判定、五槽、父链、dual、死链、mode5、去重等，权威语义） |
| `defaults` | dict(25) | 运行时默认值（40Hz、触发谓词、槽空规则、hp 来源、mode5 规则等） |
| `counts` | dict(3) | `stage_room` / `tower` / `all` 三块静态统计（见 §3.7，与实算全部一致） |
| `history_flags` | dict(2) | `round5_numbers_locked`（轮 5 锁定数，口径含全 canonical 场，如 group_edges_all=1963、dead_link_all=30、cf_index_all=603）与 `round7_added`（轮 7 增补数）；**是审计快照，不是当前 226 场的计数** |
| `not_included` | dict(4) | 排除说明：145 canonical 场中 27 塔层已纳入、余 118 场不纳入；`canonical_dual_objects=[s19/a3,s317/a22]`；`hubs=[s3,s6,s144]` |
| `scenes` | **list[226]** | 场景对象数组（schema 文档 §1 写 `obj[226]`，与实际不符，以实际为准） |

### 2.2 场景层（`scenes[]`，16 个 key，226 个对象）

| key | 类型 | 说明 |
|---|---|---|
| `scene_id` | int | 原始场景 id，4..342，226 个唯一（347 个 bin 中另有 121 个不在表内） |
| `role` | str | `"stage_room"`×199 / `"tower_floor"`×27 |
| `stage_id` | int/null | 关卡 id；关卡房 0..76（缺 4、5，共 75 个），塔层全 null |
| `stage_name` | str | 关卡名；去重 76 个（75 个关卡名 + 27 塔层共用的「镇妖塔」） |
| `room_index` | int | 关卡内房间序号 0/1/2（分布 75/66/58）；塔层恒 0 |
| `tower_floor` | int/null | 塔层 1..27；关卡房 null |
| `n_actors` | int | 该场景原始 actor 总数（含未导出的 NPC/门/装饰），7..40；与编译 bin 实际 actor 数 226/226 一致 |
| `n_enemies` / `n_cfs` | int | 与 `enemies[]` / `cfs[]` 长度逐一相等（0 不符） |
| `enemies[]` | list[24] | 敌人条目（dt4），见 2.3 |
| `cfs[]` | list[14] | 真 CF（kind=27、data_type=-1），见 2.4 |
| `group_edges[]` | list[4] | mode1/mode2 父链边，见 2.5 |
| `mode3_edges[]` | list[4] | mode3 条件链边，见 2.5 |
| `excluded_edges[]` | list[6] | 父非真 CF 的 7 条边（dual 父 5 + kind44 门父 2） |
| `non_cf_candidates[]` | list[8] | 3 个非真 CF 候选（s296/a4、s341/a22 双身份 dt4；s306/a2 kind44 门） |
| `dual_objects[]` | list[10] | 2 个双身份对象视图（s296/a4、s341/a22），是 `enemies[]` 的视图，**勿累加** |

### 2.3 敌人条目（`enemies[]`，24 个 key，共 2290 条）

`actor_index`(= `actor_id`，2290/2290 相等，场景内唯一，最大 39)、`kind`(对象类型，54 种)、`data_type`(恒 4)、`enemy_id`(敌人表行 id，308 种，0..395)、`name`、`hp`、`mode`(1/2/3/5)、`threshold`、`target_slot`、`target_actor`、`target_kind`、`parent_slot_v16`、`parent_actor`、`parent_kind`、`parent_class`(`real_cf`/`dual`/`other`/null)、`box[4]`、`x`、`y`、`flag_word_v2`、`dead_link`(bool)、`dead_link_class`、`runtime_override`、`visible_rule`（人类可读规则串，8 种）。

### 2.4 真 CF 条目（`cfs[]`，14 个 key，共 439 条）

`actor_index`、`kind`(恒 27)、`data_type`(恒 -1)、`rec15`(0×372 / 1×67)、`geometry`(`hero_point_in_box`×372 / `camera_rect_intersects`×67)、`box[4]`、`x`、`y`、`flag_word_v2`(恒 68)、`slots[5]`（五槽，每槽 5 key：`slot`=18..22、`raw`、`status`=`ok`/`empty`、`target_actor`、`target_kind`）、`slot_ok_count`、`linked_children[]`、`linked_count`、`owner_gate`（恒 `{default_gate:false, hero_attr19_must_equal: actor_index, note}`）。

### 2.5 边与视图

- `group_edges[]`（1499）：`{child, parent_cf, mode, threshold}`，mode 仅 1（1312）/2（187）。
- `mode3_edges[]`（688）：`{child, parent_cf, target, threshold}`，child 全为 mode3。
- `excluded_edges[]`（7）：`{child, parent_slot, parent_kind, parent_class, mode, reason}`；s296 两条 `parent_is_dual`（父 a4 kind60）、s341 三条 `parent_is_dual`（父 a22 kind73）、s306 两条 `parent_is_kind44_door`（父 a2 kind44）。
- `non_cf_candidates[]`（3）：`{actor_index, kind, data_type, rec15, box, runtime_class_uncertain, class_guess, note}`。
- `dual_objects[]`（2）：`{actor_index, kind, hp, enemy_id, name, mode, threshold, parent_slot_v16, flag_word_v2, special_runtime_class, control_field_shares_real_cf_slot}`。

> **没有「波次/组批次」嵌套层**：场景下直接是敌人/CF/三类边；「组」= CF 与其 `linked_children` 构成的组门，「分批」= mode3 的 target+threshold 条件链。

### 2.6 完整样例（精简自 `out_godot/sample_s4.json`，s4「枉死城2」stage13 room0，n_actors=9）

```json
{
 "scene_id": 4, "role": "stage_room", "stage_id": 13, "stage_name": "枉死城2",
 "room_index": 0, "tower_floor": null, "n_actors": 9, "n_enemies": 5, "n_cfs": 1,
 "enemies": [
  {"actor_index":3,"actor_id":3,"kind":34,"data_type":4,"enemy_id":104,"name":"17级黑无常","hp":23340,
   "mode":3,"threshold":16000,"target_slot":4,"target_actor":4,"target_kind":33,
   "parent_slot_v16":1,"parent_actor":1,"parent_kind":27,"parent_class":"real_cf",
   "box":[1191,556,1221,586],"x":1201,"y":566,"flag_word_v2":13,
   "dead_link":false,"dead_link_class":null,"runtime_override":"none",
   "visible_rule":"parent_cf.triggered and target.hp <= threshold (th==0 = target dead)"},
  {"actor_index":4,"kind":33,"enemy_id":105,"name":"17级白无常","hp":23340,"mode":1,
   "threshold":0,"target_slot":-1,"target_actor":null,"parent_slot_v16":1,"parent_actor":1,
   "parent_class":"real_cf","flag_word_v2":13,"runtime_override":"none",
   "visible_rule":"parent_cf.triggered"}
 ],
 "cfs": [
  {"actor_index":1,"kind":27,"data_type":-1,"rec15":0,"geometry":"hero_point_in_box",
   "box":[208,44,1663,684],"x":965,"y":429,"flag_word_v2":68,
   "slots":[
     {"slot":18,"raw":2,"status":"ok","target_actor":2,"target_kind":44},
     {"slot":19,"raw":-1,"status":"empty","target_actor":null,"target_kind":null},
     {"slot":20,"raw":-1,"status":"empty","target_actor":null,"target_kind":null},
     {"slot":21,"raw":-1,"status":"empty","target_actor":null,"target_kind":null},
     {"slot":22,"raw":-1,"status":"empty","target_actor":null,"target_kind":null}],
   "slot_ok_count":1,"linked_children":[3,4,5,7],"linked_count":4,
   "owner_gate":{"hero_attr19_must_equal":1,"default_gate":false}}
 ],
 "group_edges":[{"child":4,"parent_cf":1,"mode":1,"threshold":0}],
 "mode3_edges":[
   {"child":3,"parent_cf":1,"target":4,"threshold":16000},
   {"child":5,"parent_cf":1,"target":3,"threshold":8000},
   {"child":7,"parent_cf":1,"target":4,"threshold":6000}],
 "excluded_edges":[],"non_cf_candidates":[],"dual_objects":[]
}
```

隐藏/门父样例（精简自 `out_godot/sample_s306_hidden.json`，s306「兜率宫5」stage72 room2）：CF a1 挂 7 个真子怪 `[3,4,5,6,7,10,11]`；a8/a9 两只 57 级玄女 `mode=3、target=6、th=0、parent_slot_v16=2`，父 a2 是 kind44 门（在 `non_cf_candidates`，不在 `cfs`），故进 `excluded_edges`（reason=`parent_is_kind44_door`），`runtime_override=dead_hidden`。

---

## 三、全量统计表

### 3.1 场景分类（验证：`03` 第 0/3 节）

| 维度 | stage_room | tower_floor | 合计 |
|---|---:|---:|---:|
| 场景数 | 199 | 27 | 226 |
| 原始 actor 数（n_actors 求和） | 3814 | 805 | 4619 |
| 敌人 enemies | 1794 | 496 | **2290** |
| 真 CF | 353 | 86 | 439 |
| mode1 / mode2 / mode3 / mode5 | 845 / 185 / 684 / 80 | 481 / 2 / 13 / 0 | 1326 / 187 / 697 / 80 |
| group_edges（mode1+2） | 1017 | 482 | 1499 |
| mode3_edges | 675 | 13 | 688 |
| excluded_edges | 7 | 0 | 7 |
| non_cf_candidates / dual_objects | 3 / 2 | 0 / 0 | 3 / 2 |
| CF rec15=0 / =1 | 300 / 53 | 72 / 14 | 372 / 67 |
| ok 槽（有槽 CF 数） | 201（200） | 27（27） | 228（227） |
| dead_link（orphan/dual/door） | 22（15/5/2） | 1（1/0/0） | 23（16/5/2） |

- 关卡房：75 个 stage_id（0–76 缺 4、5）；room_index 0/1/2 = 75/66/58；每场景敌人数 2..25（8 只的场景最多，89 个），每场景 CF 数 1..4（1 个×111、2×25、3×82、4×8）。
- 塔层：floor 1..27 唯一；floor→scene 为 1→217、2→218、3→219、4..27→145..168；每层敌人 14..25、CF 3..4。

### 3.2 敌人字段出现次数与取值域（2290 条，验证：`02`/`03`/`07`/`09`/`10`）

| 字段 | 出现 | 取值域 / Top 分布 |
|---|---:|---|
| actor_index / actor_id | 2290 | 相等 2290/2290；场景内唯一；范围 1..39（随 n_actors） |
| kind | 2290 | 54 种；Top：60×192、72×160、61×127、39×122、101×103、104×101、137×99、103×96、135×84、76×82、56×80 |
| data_type | 2290 | 恒 4 |
| enemy_id | 2290 | 308 种，0..395；Top：59×53、41×45、61×41、51×35、50×34、73×33、329×33、60×31、72×31、25×29、53×28、0×27 |
| name | 2290 | Top：50级天兵守卫×53、35级机关乙型×45、50级玄女×41、43级昆仑守卫×35、43级昆仑猪妖×34、55级天兵守卫×33、53级昆仑守卫（镇妖塔）×33、50级天兵弓手×31、55级天兵弓手×31、23级骨蛛×29、45级昆仑猪妖×28、虾兵测试×27 |
| hp | 2290 | min 262 / max 5,000,000；中位 16,405；p90 22,780；p99 150,000；0/负数 0；30 条与 tables.bin 敌人表 col12 不同（见 §5.4） |
| mode | 2290 | 1×1326、2×187、3×697、5×80 |
| threshold | 2290 | 0×1327（mode1 758 / mode2 150 / mode3 404 / mode5 15）、40×708、500×25、1000×21、50000×21、25000×19、10000×16、40000×16、15000×14、100000×12；范围 0..150000 |
| target_slot | 2290 | -1×1567；≥0×723（范围 -1..32） |
| target_actor | 2290 | null×1567；非空 723；mode3 的 697 条全部解析到同场景敌人（0 例外） |
| target_kind | 2290 | null×1567；非空 Top：60×54、56×40、72×36、38×35、62×27、105×26、41×25、39×24、61×24、75×23、106×22（共 42 种） |
| parent_slot_v16 | 2290 | -1×96（=mode5 80 + hidden_orphan 16，精确分解）；≥0×2194（范围 -1..29） |
| parent_actor | 2290 | null×96；其余与 parent_slot_v16 相等（0 不符） |
| parent_kind | 2290 | 27×2187、null×96、73×3（s341 dual 父）、60×2（s296 dual 父）、44×2（s306 门父） |
| parent_class | 2290 | real_cf×2187、null×96、dual×5、other×2 |
| box[4] | 2290 | 全部 4 元组且无 x1>x2/y1>y2 反转；分量 min [-885,-44,-845,260]、max [2873,717,2904,959] |
| x / y（锚点） | 2290 | x 33..1868；y 245..730；982 条锚点不在自身 box 内（锚点≠盒中心，非脏数据） |
| flag_word_v2 | 2290 | 13×1465、12×783、8×40、15×1（s4/a5）、0×1（s115/a16）；bit3(0x8) 置位 2289 |
| dead_link | 2290 | false×2267 / true×23 |
| dead_link_class | 2290 | null×2267、orphan_rec16_neg1×16、dual_gated×5、door_parent_orphan×2 |
| runtime_override | 2290 | none×2267、hidden_orphan×16、dual_gated×5、dead_hidden×2 |
| visible_rule | 2290 | 8 种：`parent_cf.triggered`×1312；`parent_cf.triggered and target.hp<=threshold(th0=目标死)`×688；`parent_cf.triggered and hero_point_in_box(own_box)`×187；`visible_when_not_dead(+0x258==0) always`×80；`hidden_orphan(parent_cf.triggered)`×14；`dual_gated(...)`×5；`hidden_orphan(mode3 条件)`×2；`dead_hidden(mode3 条件)`×2（合计 2290） |

### 3.3 真 CF 字段分布（439 条）

- `kind` 恒 27、`data_type` 恒 -1、`flag_word_v2` 恒 68。
- `rec15`：0×372（geometry=`hero_point_in_box`）、1×67（`camera_rect_intersects`）。
- box 无反转；分量 min [16,-279,1428,436]、max [576,120,2015,830]；锚点 x 689..1280、y 111..505。
- 五槽共 439×5=**2195**：`ok` 228（**全部 target_kind=44**、target 非 null、无越界）、`empty` 1967（raw 恒 -1）；`slot_ok_count`：0×212、1×226、2×1（仅 1 个 CF 有 2 个 ok 槽）。
- `linked_children` 总条数 2187（=real_cf 父链数）；`linked_count` 分布：0×2、1×2、2×41、3×125、4×66、5×34、6×38、7×27、8×77、9×16、10×8、11×1、12×1、14×1。
- `owner_gate` 439 条全部 `{default_gate:false, hero_attr19_must_equal: actor_index}`。

### 3.4 边 / 视图 / 槽汇总

| 结构 | 条数 | 关键字段 | 校验 |
|---|---:|---|---|
| group_edges | 1499 | child/parent_cf/mode/threshold | child∈enemies、parent∈cfs、mode 与敌人一致：0 不符 |
| mode3_edges | 688 | child/parent_cf/target/threshold | 同上且 child 全 mode3、target∈场景 actor：0 不符 |
| excluded_edges | 7 | +parent_slot/parent_kind/parent_class/reason | s296×2、s306×2、s341×3 |
| non_cf_candidates | 3 | 见 2.5 | s296/a4、s341/a22（dt4 双身份）、s306/a2（kind44 门） |
| dual_objects | 2 | 见 2.5 | 是 enemies 视图，去重 |
| ok 槽 | 228 | slot 18..22 / raw / target | 全 kind44；227 个门对象未在 JSON 导出 |

### 3.5 与顶层 `counts` 块对账（验证：`03` 第 1 节）

`counts.stage_room`、`counts.tower`、`counts.all` 中 scenes/actors/enemies/modes/real_cfs/rec15/slot_ok/cfs_with_slot/dead_link_class/group/mode3/excluded/non_cf/dual 共 30+ 项与脚本实算**逐项 OK，无 MISMATCH**。`counts.all` 仅含 4 个汇总字段（scenes 226 / actors 4619 / enemies 2290 / real_cfs 439）。

---

## 四、前期结论逐条复核

### 4.1 「2290 只敌人与 dt4 一致」——**成立（双源验证）**

- JSON 内：2290 条敌人 `data_type=4`，无例外；`non_cf_candidates` 中 2 个 dt4 双身份对象（s296/a4、s341/a22）本就包含在 2290 内，不额外计数；s306/a2 是 kind44、data_type=-1，不计入。
- 编译资源旁证：Godot 解码 226 个场景 bin，按 `scenes/config.bin` 的 `object_types[v0][4]==4` 重数，原始 dt4 actor 合计 **2290**，逐场景与 `n_enemies` 0 差异（`04` B 节）。
- 注意：`n_actors` 合计 4619 是场景全部 actor（含门/NPC/装饰），不是敌人数；JSON 实际导出的唯一 actor 记录 = 2290 敌人 + 439 CF + 1 个门（s306/a2）= 2730，其余 1889 个 actor 未导出。

### 4.2 「全部场景 flags==4」——**修正：仅对 226 个纳入场景成立；JSON 内无此字段，且 flag_word_v2 从不等于 4**

- 资料包 JSON：场景对象 16 个 key 中**没有 `flags`**；全文检索 `flags` 仅 1 次（`history_flags` 键名）。敌人侧最接近的两个字段：`data_type`（敌人恒 4、CF 恒 -1）与 `flag_word_v2`（13/12/8/15/0，**无 4**）。**严禁把 `flag_word_v2` 当场景 flags**（与 A 报告 C7 一致）。
- DSWS 源码侧的场景级 `scene.flags`（`combat_arena.gd:362` 战斗房判定、`:374` 控制技能预热、`:406` 城镇 NPC、`:608` 出口）：解码 `compiled/scenes/*.bin` 顶层 `flags` 实测——
  - **226 个纳入场景：226/226 = 4**；
  - 全库 347 个 bin：flags=4 共 335 个；flags=1 共 10 个（s0、s1、s3、s5、s6、s7、s8、s144、s335、s336，均不在 226，属城镇/枢纽/特殊场）；flags=2 共 1 个（s2）。
- 结论：背景规范 L22「全部场景 flags==4」在**本资料包覆盖的 226 个战斗房范围内成立**；若理解为游戏全部 347 个场景则不成立（11 个非 4）。

### 4.3 「18 只默认永久隐藏（16 hidden_orphan + 2 dead_hidden），其中 5 只原本计入 remaining」——**存在性成立；5 只已定位，算法已复现**

**识别字段（三重一致）**：`runtime_override` 权威标记 + `dead_link=true`/`dead_link_class` + 父链形态（orphan：`parent_slot_v16=-1`；door：父为 kind44 门）。

**16 只 hidden_orphan 清单（场次/actor/名称/机名）**：

| 场景 | actor | 名称 | mode | AI 机名 | 计入 remaining |
|---|---:|---|---:|---|:---:|
| s35 九幽府1 | 23,24 | 12级恶灵犬 | 1 | trapdici | 否 |
| s85 金山寺1 | 21 | 虾兵测试 | 1 | dJiutanzi | 否 |
| s89 金山寺2 | 19 | 虾兵测试 | 1 | dJiutanzi | 否 |
| s90 藏经阁1 | 5 | 35级机关乙型 | 1 | **eJiguanshou2** | **是** |
| s97 金山寺之围1 | 18 | 虾兵测试 | 1 | dJiutanzi | 否 |
| s98 金山寺之围1 | 19 | 虾兵测试 | 1 | dJiutanzi | 否 |
| s99 金山寺之围2 | 22 | 虾兵测试 | 1 | dJiutanzi | 否 |
| s101 金山寺之围2 | 21 | 金山寺香炉(eid277) | 1 | dJiutanzi | 否 |
| s105 妖神之战2 | 20 | 虾兵测试 | 1 | dJiutanzi | 否 |
| s107 妖神之战2 | 20 | 金山寺香炉(eid277) | 1 | dJiutanzi | 否 |
| s115 万妖洞2 | 16 | 虾兵测试（flag=0） | 1 | dJiutanzi | 否 |
| s136 万妖洞9 | 12 | 30级蝙蝠怪（target a10/th40） | 3 | **eBianfuguai** | **是** |
| s202 骨妖挑战 | 12 | 30级蝙蝠怪（挑战）（target a10/th40） | 3 | **eBianfuguai** | **是** |
| s209 二郎神挑战 | 20 | 虾兵测试 | 1 | dJiutanzi | 否 |
| s164 镇妖塔(floor23) | 11 | 虾兵测试 | 1 | dJiutanzi | 否 |

**2 只 dead_hidden**：s306 兜率宫5 a8、a9（57级玄女，mode3，target=a6，th=0，父 a2=kind44 门，机名 **eXiannv**）→ **均计入**。

**5 只计入 remaining 的算法（源码实证）**：
1. 进房 `combat_arena.gd:379-394` 遍历 `scene.actors`：`definition[4]==4 且 v[14]>=0` 的 actor，若不在 `queued`（倍率槽）则 `_add_enemy()`；
2. `_add_enemy` 末尾 `:541` 设 `counts_for_clear = enemy.boss_actor or machine.name.begins_with("e")`（boss 判定 `:516` = `v[22]==2 or 敌人表 row[3][0]>=0`，见 `stage_rules.gd:117-118`）；
3. 命中则 `remaining += 1`（`:393-394`）；死亡时 `fighter_died()` 才 `remaining -= 1`（`:1369-1370`）；普通关通关条件 `remaining==0 且 money_ticks<0`（`:728-731`）。
4. 18 只的 `v22∈{0,-1}`、敌人表 `row[3][0]=-1`，均非 boss；机名经 `logic/ai/*.bin`（75 台）解码：5 只 e 开头，其余 13 只为 `dJiutanzi`（11，`combat_arena.gd:507` 明确是可破坏酒坛）与 `trapdici`（2，陷阱）。
5. **风险含义**：现网 DSWS 端口尚未实现资料包的隐藏态（`enemy.visible = not restoring`，`:531`，进房全部可见），若直接沿用 remaining 口径而不先排除/隐藏这 5 只，它们永不死亡 → remaining 永不归零 → 普通关无法通关、出口不显现（`:611-613`）。
6. **倍率模式下的变体**：这 5 只 `regular_for_spawn=True`（v22∈[0,1] 且 e 机名），若玩家开启 `spawn_options`，它们会被 `StageRules.spawn_slots()`（`stage_rules.gd:121-134`）选入复制队列、在初始循环被 `continue` 跳过，改由 `_spawn_total=槽位数×amount`（`:370-371`）一次性计入 remaining——净效果仍是计入，且会被复制出副本。默认无 `spawn_options` 时走第 1–3 步。

**易混点**：另有 5 只 `dual_gated`（s296/a9、a10；s341/a23、a24、a25）是 dual 父死亡/条件满足后显形的**条件隐藏**，不是永久隐藏，也不在上述 5 只内；两套「5 只」必须分开。

### 4.4 与招财 / 斗神 / 斗神连战 / 教学场景是否重叠——**数据层 0 重叠（除 3 个同名主线挑战房），规则层入口集全部不相交**

**数据层（spawn_runtime.json 全文 + stage_name 扫描，验证：`08`/`07`）**：

| 关键词 | 命中 | 说明 |
|---|---:|---|
| 招财 / 教学 / 连战 / 仙魔 / 避敌 / 双鬼 | 0 | 无任何场景名/字段命中 |
| 斗神 | 3 | s340/s341/s342，stage_id=67「斗神归来三（挑战）」room 0/1/2，是主线挑战房（含 26 只 150000 HP 挑战怪），**不是** DSWS 的 god_fight/boss_rush 玩法 |

**规则层（解码 `tables.bin` + 源码常量，验证：`05` 第 3 节）**：

| 特殊模式 | 权威场景集 | 与 226 的交集 |
|---|---|---:|
| 招财 `MoneyStageRules`（kind=`money`，表 45 选档，`entry_scene=values[5]`） | s287、288、289、290、291 | **0** |
| 斗神 `GodFightRules`（kind=`god_fight`，表 33 选档、表 34 地图 `values[0]`） | 23 张有效地图：224、227、230、233–242、274、277–280、320、323、324、325、326（表 34 id21 的 entry=-1 未用） | **0** |
| 斗神连战 `BossRushRules`（kind=`boss_rush`，固定 `SCENE=239`） | 竞技场 s239 | **0** |
| 斗神连战注入源 `BOSSES`（13 个源场景） | 32、38、44、55、74、95、110、122、137、264、273、309、318 | **13/13 全在 226**（普通主线房，运行时被拷贝进 s239 并删改原 actor） |
| 教学 `ScriptService.TRAINING_GUIDES` | s220、243、328、332（引导序号 0/10/21/22） | **0** |
| 教学出口 `TRAINING_EXIT_ROOMS` | 222、223、330、334 | 0 |
| 序章 `PROLOGUE_SCENES` / 枢纽 | 245、246、327、331、221、244、329、333 等；s3、s6、s144 | 0 |

**判断方法（供后续复用）**：① 数据层：对 `stage_name` 做关键词扫描（只能发现同名，不能证明玩法归属）；② 规则层：从 DSWS 源码取各 Rules 的 kind/常量与 `tables.bin` 对应表的入口场景列，做 scene_id 集合交集；③ 注意「源场景在 226 内」≠「特殊玩法场在 226 内」（斗神连战的 13 个 boss 源房即反例）。

---

## 五、特殊机制与脏数据清单

### 5.1 spawn_options / 倍率模式（资料包内不存在，源码侧机制已查清）

- spawn_runtime.json 原始文本与全部 key 并集：`spawn_options`、`倍率`、`wave`、`波次`、`remaining` 均 **0 命中**；`stages.bin` 的 75 个关卡目录（`regions[].stages[]`，字段 id/name/quest_id/rooms/entry_scene 等）中 **0 个静态 spawn_options**。
- DSWS 现网机制（源码实证）：
  - 来源：全局设置 `state.settings.stage_options={amount, speed, difficulty}`（`main.gd:1142-1144` 持久化；关卡信息页 `legacy_stage_info.gd:134-161` 选择份数 ×1–5、速度 ×1/3/5/8/12/16、7 档难度）；
  - 校验：`StageRules.valid_shared_options()`（`stage_rules.gd:102-103`）、`valid_spawn_options()`（`:77-85`，`[1,1]` 非法）；
  - 注入：入场 `apply_options()`（`:107-113`）仅在 amount≠1 或 speed≠1 时写 `stage.spawn_options=[amount,speed]`；
  - 消费：`combat_arena.gd:367-371` 读 `[amount,speed]`，`_spawn_total=spawn_slots.size()*amount` 并先计入 remaining；`StageRules.spawn_slots()`（`:121-134`）从场景 actor 中筛 `definition[4]==4、v[14]>=0、非 boss、regular_enemy（v22∈[0,1] 且机名 e 开头）`；`spawn_due()`（`:139-140`）按 40Hz tick 排期；
  - 适用范围：`catalog_stage()` 要求 stage 是 `regions` 目录内主线关（`kind==""` 且 quest 1–60 或 107，`stage_rules.gd:74-76、95-101`）；塔层与特殊玩法 kind 非空时 `spawn_slots` 返回空。
- **结论**：不存在「哪些场景是倍率场」的静态清单——它是玩家可选的运行时修饰，理论上可作用于任何主线目录关；资料包数据无需为其增加字段，但移植时必须决定是否保留该机制及其与新出怪层的边界（与 C 报告 §2.12 一致）。

### 5.2 隐藏 / 激活 / 等待激活在数据中的表达

| 机制 | 数据表达（spawn_runtime.json） | DSWS 现网实现 |
|---|---|---|
| 永久隐藏（孤儿） | `runtime_override=hidden_orphan`（16），父槽 -1，`visible_rule` 文本 | 未实现；进房 `visible=true`（`:531`） |
| 门父孤儿隐藏 | `runtime_override=dead_hidden`（2，s306/a8,a9），父为 kind44 门 | 未实现 |
| 条件显形（dual 门控） | `runtime_override=dual_gated`（5），`parent_class=dual`，mode3 条件链 | 未实现（仅教学场有激活逻辑） |
| 条件激活（mode3 看血） | mode3 + target + threshold（697 条），th=0 表示目标死亡后显形 | 仅 `TRAINING_GUIDES` 四场（220/243/328/332，均不在 226）由 `_prepare_training_activations()`（`:554-567`）实现 `waiting_for_activation`+hide，`_activate_training_fighters()`（`:568-576`）按父血阈值 show；226 场内无此调用路径 |
| mode5 常显 | mode=5（80），`visible_when_not_dead` | 无专门分支（按普通怪创建） |
| 触发几何 | CF `rec15=0` 英雄点∈box 闭区间（372）；`rec15=1` 相机矩形∩box（67） | 新出怪层待实现 |

### 5.3 空波次 / 重复 id / 缺失引用 / 异常值清单

| 检查项 | 结果 | 验证 |
|---|---|---|
| 空场景（enemies/cfs 为空） | **0**（226 场全部至少 1 敌 1 CF） | `06` 第 7 节 |
| 空 group_edges | 0（226 场全非空） | 同上 |
| 空 mode3_edges | 94 场（正常，无 mode3 链） | 同上 |
| 空 excluded/non_cf/dual | 223/223/224 场（仅 s296/s306/s341 等 3 场有特殊对象） | 同上 |
| 场景内重复 actor_index | 0；敌人/CF 编号相交 0 | `03` 第 6 节、`10` |
| 边端点缺失/模式不符 | 0（1499+688+7 全解析） | `03` 第 6 节 |
| CF linked_children 双向不一致 | 0（与 enemy.parent_slot_v16 互算一致） | `03` 第 6 节 |
| 槽引用缺失/越界 | ok 槽 228 全部 target_kind=44、非 null、`target_actor≤n_actors`；empty 槽 raw 恒 -1 | `06` 第 1 节 |
| 重复 enemy_id | 跨场景重复属正常（308 种 id 对应 2290 只实例）；同场景同 id 多只也正常（如 s340 多只 eid378） | `07` |
| 0/负数异常 | hp/x/y/box 无 0 或负锚点；threshold 无负数；仅 box 坐标可负（房间坐标系） | `02`/`10` |
| 超界 | 无 actor_index 超 n_actors；无槽越界；box 超 1280×720 属触发区设计（CF box 宽可达 1455、敌人 box 最大 x2=2904） | `02`/`06` |
| 坐标语义异常 | 982/2290 锚点不在自身 box（锚点 raw[8..9] 与盒是两套坐标，schema 已声明，非脏数据） | `06` 第 6 节 |
| 特殊值 | flag=0×1（s115/a16 隐藏孤儿）、flag=15×1（s4/a5 普通 mode3）；`enemy_id=0`×27（虾兵测试，敌人表 row0 有效） | `04` F 节、`07` |
| HP 跨源不一致 | **30 条**：s340×8、s341×9、s342×9（挑战怪 JSON=150000，s342/a25=3,500,001；DSWS 表 col12 均为 23905/191240）；塔 boss s160/a6=150万、s163/a26=250万、s166/a33=300万、s168/a30=500万（表 col12 为 114180/120930/125430/125430）；actor 原始 values 不含 hp（v14 仅为敌人表行 id，30/30 匹配），差异来自导出源表与 DSWS 现表版本差，**移植前需裁定以哪份为准** | `07`、`dump2_hp.gd`/`hp_probe.json` |
| 其他边界 | 2 个 CF 有 ok 门槽但 linked_count=0（s318/a26、s342/a26，开门无挂怪）；212 个 CF 无 ok 槽（无门释放）；26 只 mode1/2 敌人带非空 target_slot（raw[20] 复用，mode1/2 语义不读，其中 s101/a9 指向 CF a20） | `09`、`04` D 节 |

---

## 六、接入最小字段集与可预处理结构建议

### 6.1 运行时最小字段集（按消费路径裁剪）

**场景路由（每场景 6 字段）**：`scene_id`、`role`、`stage_id`、`room_index`、`tower_floor`、`n_actors`（边界校验）。

**敌人（每只 13 个必需字段）**：
`actor_index`（场景内唯一键）、`kind`、`enemy_id`（查敌人表/AI）、`hp`（注意 30 条跨源差异）、`mode`、`threshold`、`target_actor`（mode3 条件目标；可由 target_slot 解析）、`parent_actor`（可由 parent_slot_v16 解析）、`parent_class`、`x`、`y`、`box`、`flag_word_v2`；
**隐藏/分流必需 2 字段**：`runtime_override`（或 `dead_link_class`）、`visible_rule`（建议预处理成枚举码，避免运行时解析字符串）。

**真 CF（每个 9 字段）**：`actor_index`、`rec15`、`geometry`（可由 rec15 推导）、`box`、`x`、`y`、`slots[5]`（`raw/status/target_actor/target_kind`）、`linked_children`、`owner_gate.default_gate`（v1 默认旁路，可只留常量 false）。

**边（可由敌人字段推导，建议预处理成邻接表）**：`group_edges`（child→parent_cf，mode1/2）、`mode3_edges`（child→(parent_cf,target,threshold)）、`excluded_edges`（7 条，用于审计/隐藏分流）。

**视图去重**：`dual_objects[]`、`non_cf_candidates[]` 仅用于去重与特殊处理，不参与计数累加。

**可丢弃字段（运行时）**：`name`（调试用）、`visible_rule` 长文本（改枚举）、`owner_gate.note`、`non_cf_candidates.note/class_guess`、顶层 `sources/read_rules/defaults/history_flags`（编译期保留即可）。

### 6.2 建议的索引结构（编译期预处理）

1. **场景主表**：按 `scene_id` 升序的紧凑数组（226 项），每项含路由字段 + 敌人/CF/边数组偏移量；另建 `scene_id → 下标` 字典（Godot Dictionary）。
2. **全局 actor 索引**：`(scene_id, actor_index) → 敌人/CF/门记录`，供边解析与槽 target 解析 O(1)。
3. **CF 邻接表**：`cf_actor_index → linked_children[]`（已在 JSON 中，直接用）；反向 `enemy → parent_cf`（由 parent_slot_v16 生成）。
4. **mode3 条件表**：`child_actor → {target_actor, threshold}`；threshold=0 约定为「目标死亡后显形」。
5. **隐藏/排除集合**（编译期固化，避免运行时字符串判断）：
   - `permanent_hidden`：18 个 `(scene_id, actor_index)`（16 orphan + 2 dead_hidden）；
   - `dual_gated`：5 个；
   - `counts_for_clear_exclude`：13 个非 e 机名隐藏怪（dJiutanzi×11、trapdici×2）——若沿用 DSWS remaining 口径，这 13 只本就不计；真正需要处理的是 **5 只 e 机名隐藏怪**（见 §4.3）。
6. **特殊模式排除集**：招财 287–291、斗神 23 图、连战 239、教学 220/243/328/332（及出口）、枢纽 3/6/144——这些 scene_id 不进入主线出怪层；斗神连战 13 个源房保留为普通房。
7. **关卡→场景映射**：从 `logic/stages.bin` 的 `regions[].stages[].rooms[]` 生成 `stage_id → [scene_id,...]`（已验证 199 关卡房全覆盖、stage_id 与 JSON 0 不一致）；塔层用 `tower.floors[].scene`（27 个）。

### 6.3 编译期产物格式（已验证可行）

- 现网读取通道：`LegacyLibrary.read_json("spawn_runtime.json")` 在 `use_compiled=true`（默认）时实际打开 `res://assets/compiled/spawn_runtime.bin`（`legacy_library.gd:289-292`），容器格式（`:300-307`）：
  - `u32 magic = 1146312793`（小端即 `"YXSD"`）、`u32 version = 2`、`u64 source_bytes`（仅记录，读取时不校验）、剩余字节为 `var_to_bytes(variant)` 载荷；
  - `use_compiled=false` 时改读 `res://assets/legacy/spawn_runtime.json` 明文。
- 已用 Godot 4.7.2 headless 生成验证件 `scripts/out_godot/spawn_runtime.sample.bin`（2,564,880 字节，头部合法、回读 226 场景、首场景 s4），打包脚本 `godot_dump/build_bin_proof.gd` 可复跑。**注意**：Godot 把 JSON 数字解码为 float（与现有 compiled bin 一致，游戏内均 `int()` 转换）；若要做紧凑二进制（PackedInt32Array 等），建议另写预处理脚本并在 Godot 侧用 `bytes_to_var` 回读校验。
- 现网源码全库检索 `spawn_runtime`、`dt4` **0 命中**（C 报告 §2.15 同结论）：没有现成加载器，接入需新增读取/校验代码；在切换前，游戏仍走 `scene.actors` 旧漏斗（`combat_arena.gd:379-414`）。

### 6.4 接入时必须同步决策的三个口径

1. **remaining 口径**：沿用 DSWS 现网 `counts_for_clear`（boss 或 e 机名）还是改用资料包的 CF `alive_count` 组计数（+0x3a0，组内归零触发关场）；若沿用现网口径，必须先把 §4.3 的 5 只永久隐藏怪排除出 `remaining`（或实现隐藏态后再计数），否则普通关无法通关。
2. **HP 权威源**：30 条跨源差异（§5.4）以 spawn_runtime.json 还是 DSWS `tables.bin` 为准，需在改造讨论中裁定（建议以资料包导出值为新出怪层权威，旧表仅作 AI/掉落关联）。
3. **倍率模式去留**：`spawn_options` 是运行时复制机制，与资料包的「组/条件链」正交；保留则需让 `spawn_slots()` 能识别新数据结构并跳过永久隐藏怪，不保留则在入口 UI 禁用。

---

## 七、未确认点

1. **`scene.flags` 的原始引擎语义**：本报告的 226/226=4 来自 DSWS 编译 bin 旁证（资料包 JSON 无此字段）；DSWS 源码仅把它当战斗房/城镇判定使用，原版引擎中 flags 各位的完整含义未从原始逆向资料核实。11 个非 4 场景（s0/1/2/3/5/6/7/8/144/335/336）的具体场景名未在 `stages.bin` 中（均不在关卡目录），仅能从 bin 与源码推断为城镇/枢纽/特殊场。
2. **「5 只计入 remaining」的性质**：数字与身份是按**现网 DSWS 算法**复现的；原版游戏自身的通关计数是 CF 组 `alive_count`（+0x3a0），并非全局 remaining。「错误计入」是移植风险判断（现网端口未实现隐藏态 + remaining 归零才通关），不是资料包内的直接结论；最终口径需改造讨论拍板。
3. **30 条 HP 跨源差异的成因**：已确认 actor 原始 values 不含 hp（v14 仅为敌人表行 id，30/30 匹配），差异存在于 spawn_runtime.json 导出值与 DSWS `tables.bin` row4 col12 之间；资料包引用的 `spawn_master.json` 不在本副本，无法确认是导出源表版本不同、塔/挑战 Boss 缩放还是 DSWS 侧重平衡。移植前需对照原始导出源或游戏内实测。
4. **227 个 kind44 门对象未导出**：228 个 ok 槽的目标门只有 s306/a2 在 JSON 的 `non_cf_candidates` 中，其余 227 个门的坐标/状态需回读 `scenes/<id>.bin`；若新出怪层要实现「开门显怪」，门数据不能只靠本 JSON。
5. **26 只 mode1/2 敌人携带非空 `target_slot`**：raw[20] 在 mode1/2 下被填充（17 只 mode1、9 只 mode2，其中 s101/a9 指向 CF a20），但 schema 与 DSWS 现网逻辑均只在 mode3/教学激活中使用 v[20]；原版引擎是否在 mode1/2 复用该字段未确认，建议视为冗余 raw 字段，不参与判定。
6. **`history_flags` 与当前 counts 的口径差**：`round5_numbers_locked` 中 group_edges_all=1963、dead_link_all=30、cf_index_all=603 等是轮 5 全 canonical 场口径，与本文件 226 场的 1499/23/439 不可直接比较；其与 `not_included` 所述「145 canonical 中 27 塔层纳入、余 118 不纳入」的精确对应关系未逐场复核（347 bin − 226 = 121 = 118 + 3 枢纽，算术吻合，但 118 清单未在资料包内给出）。
7. **倍率模式的 UI 适用范围**：已确认静态目录无 spawn_options、运行时全局设置可注入主线目录关；但关卡信息页对塔层/挑战关是否开放倍率选择、`difficulty` 7 档与新出怪层的叠加关系未逐行追踪（C 报告引 `legacy_stage_info.gd:134-161`）。
8. **982 个锚点在 box 外**：schema 声明 x/y=raw[8..9] 为演员锚点、box 为触发/碰撞盒，二者本就不同坐标系；但锚点具体是脚底/中心/左上角未从逆向确认，不影响触发判定（触发用 box），影响的是出生点摆放与复制偏移（`combat_arena.gd:511-513` 仅做左右 45px 偏移）。
9. **编译 bin 头部 `source_bytes`（u64）语义**：现网读取时不校验该值（`legacy_library.gd:304` 读出后未使用），`build_bin_proof.gd` 写入的是 JSON 字符数；与官方 materialize 工具写入值是否一致未核对（不影响加载）。
10. **用户本轮上传的两张截图**（存档选择/导出存档对话框，文件名「斗神无双西游_存档1_2026-12-16T17-06-37.sav」；另一张为手机键盘）：仅为界面截图，未提供 `.sav` 文件，无法用于存档结构分析；若后续需要核对 `snapshot()/restore()` 与出怪状态序列化，需用户提供实际 `.sav` 导出文件。

---

### 附：复跑方式

```powershell
# 全量统计（Python 3.13，只读 JSON）
python C:\Users\Administrator\Desktop\11\XYDS\analysis\spawn_rework\scripts\03_full_audit.py
python C:\Users\Administrator\Desktop\11\XYDS\analysis\spawn_rework\scripts\05_remaining_and_modes.py
python C:\Users\Administrator\Desktop\11\XYDS\analysis\spawn_rework\scripts\06_final_checks.py
# 编译 bin 旁证（Godot 4.7.2 headless，只读游戏资源，输出到 analysis 目录）
& "C:\Users\Administrator\Desktop\项目\小程序\XYDS\DSWS-完整开发包\DSWS-完整开发包\04_工具\Godot-4.7.2-win64\Godot_v4.7.2-stable_win64_console.exe" `
  --headless --path "C:\Users\Administrator\Desktop\11\XYDS\analysis\spawn_rework\godot_dump" --script res://dump.gd
```

脚本编号 01–10 对应探查→字段→审计→remaining→特殊模式→收尾→HP/flags→杂项→末批→取数；`out_03_scenes.csv` 为 226 场景逐场指标表，可直接用 Excel 打开（UTF-8 BOM）。
