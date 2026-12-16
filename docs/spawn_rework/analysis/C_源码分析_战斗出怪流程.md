# C 源码分析：战斗场景敌人的生成 / 驱动 / 统计 / 结束（DSWS 只读）

- 分析日期：2026-12-16
- 分析方式：仅静态阅读源码文本（PowerShell 只读检索 + Read），未修改任何文件，未启动游戏 / Godot GUI，未运行 headless 探针。
- 源码根（下文所有相对路径均相对此根）：
  `C:\Users\Administrator\Desktop\项目\小程序\XYDS\DSWS-完整开发包\DSWS-完整开发包\01_源代码\`
  注意：任务书给的根是 `...\DSWS-完整开发包\01_源代码`，实际磁盘上多嵌套了一层 `DSWS-完整开发包`，真实根如上（见第八节第 1 条）。
- 主要文件：`presentation/combat_arena.gd`（1976 行，战斗场景/房间总控）、`presentation/combat_fighter.gd`（775 行，战斗个体）、`domain/stage_rules.gd`（183 行，出怪倍率/槽位/时刻公式）、`domain/combat_rules.gd`、`domain/boss_rush_rules.gd`、`domain/god_fight_rules.gd`、`domain/money_stage_rules.gd`、`domain/settlement_rules.gd`、`domain/legacy_ai.gd`、`domain/legacy_ai_program.gd`、`content/legacy_library.gd`、`services/save_validator.gd`、`presentation/main.gd`（约 2600 行，全局驱动/存档/UI）。

---

## 一、摘要（15 条，均带行号）

1. 战斗总控节点是 `CombatArena`（`presentation/combat_arena.gd:1-2`，`extends Node2D`），由 `main.gd:36` `var world = CombatArena.new()` 创建、`main.gd:156` `add_child(world)`；`_init()` 只建 `map_view` 与 `actors`（Node2D，开 y_sort）两个子节点（`combat_arena.gd:95-99`），英雄/敌人/弹体/掉落等全部挂到 `actors` 下（如 `combat_arena.gd:347、532`）。
2. 房间唯一初始化入口是 `load_room(library, id, state, entry=Vector2(-1,-1), prepared_art={})`（`combat_arena.gd:265`），`id` 即场景 id；调用方只有 `main.gd:172`（启动读档）、`main.gd:970`（切换存档档）、`main.gd:1541`（`_open_room` 进房）、`main.gd:1556`（提交失败回滚）。
3. 敌人数据的唯一来源是**场景文件里手工摆放的 actor 列表** `scene.actors`：场景经 `BossRushRules.room()` 取（`combat_arena.gd:306`；普通模式原样返回 `library.read_json("scenes/%d.json" % scene)`，`boss_rush_rules.gd:89-91`），再由 `LegacyLibrary.read_json()` 读取（`content/legacy_library.gd:289-322`，编译版读 `res://assets/compiled/scenes/<id>.bin`，实测 `03_游戏资源\assets\assets\compiled\scenes\` 下有 347 个 `.bin`）。
4. 敌人判定：`definition[4] == 4` 且 `actor.values[14] >= 0`（敌人表行 id）（`combat_arena.gd:390`）；`definition[4]==3` 是英雄出生点（`combat_arena.gd:384`），`type==44` 是出口传送阵（`combat_arena.gd:397`）。**不存在独立的"出怪表/波次表"**。
5. 现有"波次/批次"只是**玩家可选的同场景 actor 复制倍率**：`StageRules.spawn_slots()` 从场景 actor 中筛出可复制的普通怪（`domain/stage_rules.gd:121-134`），`stage.spawn_options=[amount,speed]`（`combat_arena.gd:367-369`），`_spawn_total = 槽位数 × amount`（`combat_arena.gd:370`）。
6. 延迟时刻由纯公式 `StageRules.spawn_due(index, amount, speed)` 决定（`stage_rules.gd:139-140`，常量 `WAVE_TICKS=48` 在 `stage_rules.gd:9`）；每物理帧由 `tick()` 调 `_advance_spawns(_spawn_elapsed+1)` 推进（`combat_arena.gd:658-659`，实现 `combat_arena.gd:545-553`）。
7. **没有同时存活上限、没有随机出生点、没有出生演出**：出生坐标就是 actor 的 `values[8]/values[9]`（`combat_arena.gd:510`），副本仅做左右交替 45px 偏移（`combat_arena.gd:511-513`）；`spawn_options` 缺失时 `spawn_slots` 返回空，所有敌人在 `load_room` 当帧立即生成（`combat_arena.gd:391-392`）。
8. 属性缩放：难度百分比 `StageRules.difficulty_percent()`（`stage_rules.gd:88-94`，`[100,150,200,250,300,350,400]`，`stage_rules.gd:8`）在 `combat_arena.gd:340` 取出、`combat_arena.gd:523-525` 只对 boss（`loot_type==2`）或普通怪生效；斗神连战 boss 改用 `BossRushRules.boss_stats()` 整体覆盖（`combat_arena.gd:526`，`boss_rush_rules.gd:75-79`）。
9. 敌人个体 `CombatFighter`（`presentation/combat_fighter.gd:1-2`，`extends LegacyActor`）：`setup()` 初始化（`combat_fighter.gd:126-152`）→ `tick()` 每帧更新（`combat_fighter.gd:175-248`）→ AI 由数据驱动状态机 `LegacyAI` 驱动（`combat_fighter.gd:201`；`domain/legacy_ai.gd:58-100`），条件/动作通过 `ai_condition()`（`combat_fighter.gd:480-506`）与 `ai_action()`（`combat_fighter.gd:507-562`）回调。
10. 死亡链路：`receive_damage()` 扣血到 0 → `dead=true`、`brain.change("die1")`、`arena.fighter_died()`（`combat_fighter.gd:637-668`）；`fighter_died()` 做计数/掉落/信号（`combat_arena.gd:1365-1402`）。**敌人死亡后不从 `fighters` 数组移除、节点不 free**，只播死亡动画并渐隐（`combat_fighter.gd:178-180、249-255`），直到下次 `load_room` 清空 `actors` 子节点并 `fighters.clear()`（`combat_arena.gd:271-274`）。
11. 剩余计数 `remaining`（`combat_arena.gd:50`，public 无下划线）：进房时 `+= _spawn_total`（`combat_arena.gd:371`）与立即怪 `+=1`（`combat_arena.gd:393-394`）；敌人死亡 `-=1`（`combat_arena.gd:1369-1370`）；恢复时按"未出怪数 + 存活可计数怪"重算（`combat_arena.gd:1807、1872-1873`）。
12. 胜利/失败判定：普通关 `remaining==0 且 money_ticks<0` → `cleared=true` 并 emit `room_cleared`（`combat_arena.gd:728-731`）；boss 关由 `_finish_boss_victory()` 进入 206 tick 胜利演出并秒杀残血普通怪（`combat_arena.gd:1403-1411`，触发点 `660-661、1373-1374`）；招财关倒计时到 0 直接通关（`combat_arena.gd:642-649`）；英雄死亡 emit `hero_defeated`（`combat_arena.gd:1366-1367`）。
13. **`remaining` 没有任何外部文件读取**（全源码检索 `world.remaining / battle.remaining / arena.remaining` 0 命中）；HUD 不显示剩余敌人数，只有 boss 血条（`presentation/legacy_hud.gd:473-482`，由 `main.gd:198` 连接 `enemy_hit` 信号驱动）；`remaining` 仅用于 arena 内部通关判定、出口可见性（`combat_arena.gd:611-613`）、弹体帧门控（`combat_arena.gd:1292`）、日志（`combat_arena.gd:435`）与性能快照 `encounter_timing()`（`combat_arena.gd:1341-1344`，消费方 `presentation/battle_timing.gd:86-87`）。
14. 特殊模式统一靠 `state.active_stage.kind` 字符串区分：招财 `money`（`domain/money_stage_rules.gd:3`）、斗神 `god_fight`（`domain/god_fight_rules.gd:3`）、斗神连战 `boss_rush`（`domain/boss_rush_rules.gd:3`）；教学靠场景 id 集合 `ScriptService.TRAINING_GUIDES`（`services/script_service.gd:3`）+ 隐藏/激活机制（`combat_arena.gd:554-576`）；塔层 `tower` **没有独立出怪代码**，走普通 `load_room`（`kind=="tower"` 仅出现在结算/计数/祝福分支，如 `domain/settlement_rules.gd:14`、`main.gd:1538`）。
15. 快照 `snapshot()`（`combat_arena.gd:1722-1788`）只存 `spawn_elapsed`（`1762`），**不存 `_spawned/_spawn_total/remaining`**；恢复 `restore()`（`combat_arena.gd:1789-1906`，async）先按 `spawn_elapsed` 补出到期怪（`1795-1802`），再重算 `remaining`（`1807、1872-1873`）；存档提交前 `SaveValidator._combat()` 用同一套 `spawn_slots/spawn_due/spawn_id` 强校验（`services/save_validator.gd:316-475`，关键 `358-371、380-400、465`）。全源码检索 `dt4`、`spawn_runtime` **0 命中**，不存在读取"226 场景权威出怪数据"的现成加载器。

---

## 二、战斗启动与敌人生成时间线（函数链）

### 2.1 启动链路（从主场景到第一帧）

```
main.gd:36   var world = CombatArena.new()          # 脚本变量初始化时即创建节点
main.gd:123  func _ready()
main.gd:156  add_child(world)
main.gd:166  current_scene = saves.state.scene_id
main.gd:168  checkpoint = saves.state.get("combat", {})
main.gd:172  world.load_room(content, current_scene, saves.state, 出生点, startup_art)
main.gd:182  await world.restore(checkpoint, restore_tree)
main.gd:192  world.hero_defeated.connect(_on_defeat)
main.gd:193  world.room_cleared.connect(_on_room_cleared)
main.gd:198  world.enemy_hit.connect(legacy_hud.focus_boss)
```

运行期驱动：`main.gd:376 _physics_process(delta)` → `main.gd:408 world.tick(direction, opening_profile, trace_dense)`。项目物理帧率为 40（`project.godot` 中 `physics_ticks_per_second=40`），与 `CombatArena.TICK_RATE=40`（`combat_arena.gd:3`）一致，即 `tick()` 每物理帧调用一次，`ticks` 每帧 +1（`combat_arena.gd:638`）。

进入战斗房间的另外三条路径（最终都汇到 `load_room`）：

- 普通关卡：`main.gd:1140` picker 的 `stage_chosen` 连 `_start_stage`（`main.gd:1410`）→ `StageRules.entry_plan()`（`main.gd:1417`；`stage_rules.gd:27-53`，其中 `34-35` 把全局 `settings.stage_options` 经 `apply_options()` 注入 stage）→ `_load_challenge_room()`（`main.gd:1426` 调用，定义 `main.gd:1455`；headless 直接 `_open_room`，`1457-1458`；否则预载美术 `1478-1485` 后 `_open_room`，`1488`）→ `_open_room()`（`main.gd:1504`）→ `world.load_room`（`main.gd:1541`）。
- 读档切换：`_apply_profile()`（`main.gd:950`）内 `main.gd:970` `world.load_room(...)`、`main.gd:971` `world.restore(saves.state.get("combat", {}))`。
- 换房/回滚：`_open_room` 内 `main.gd:1541` 加载新房；若 `saves.commit(next)` 失败，`main.gd:1556-1557` 用旧 scene 重新 `load_room` 并 `restore(previous_combat)`。

### 2.2 `load_room()` 内部时间线（`combat_arena.gd:265-435`）

1. `271-274`：清空旧 `actors` 子节点、`fighters.clear()`、`projectiles/shadows/ground_drops/exits` 等数组重置。
2. `306`：`var next_scene = BossRushRules.room(library, id, state)` —— 取场景字典；斗神连战会改写（见第五节），其余原样。
3. `334-343`：重置 `remaining=0 / cleared=false / victory_ticks=-1 / _bosses_*=0`；取 `stage = state.active_stage`（`339`）；算难度百分比（`340`）、结算开关（`341`）、招财/斗神倒计时（`342-343`）。
4. `345-351`：创建英雄 `CombatFighter`，`setup(..., CombatRules.hero_stats(...), true)`，加入 `actors` 与 `fighters`。
5. `359-362`：序章/结局/斗魂标记；`_room_has_soul` 判定（`scene.flags==4` 且有激活斗魂）。
6. **`363-371`：出怪系统初始化（核心接触点）**，原文：

```gdscript
# combat_arena.gd:363-371
var queued = StageRules.spawn_slots(content, stage, scene, id)
_spawn_slots = queued.values()
_spawn_elapsed = 0
_spawned = 0
var options : Array = stage.get("spawn_options", [1, 1])
_spawn_amount = int(options[0])
_spawn_speed = int(options[1])
_spawn_total = _spawn_slots.size() * _spawn_amount
remaining += _spawn_total
```

7. `379-412`：遍历 `scene.actors` 摆放：

```gdscript
# combat_arena.gd:384-396（节选）
if int(definition[4]) == 3:                      # 英雄出生点
    room_spawn = Vector2(v[8], v[9])
    if entry.x < 0: hero.position = room_spawn
    ...
if int(definition[4]) == 4 and int(v[14]) >= 0: # 敌人
    if queued.has(int(actor.id)): continue       # 命中延迟槽位 → 跳过，等 tick 补出
    var enemy = _add_enemy(actor, definition)    # 否则立即生成
    if enemy.get_meta("counts_for_clear"):
        remaining += 1
        if money_ticks > 0: _money_wave.append({"actor": actor, "definition": definition})
```

8. `397-403`：`type==44` 出口传送阵（斗神连战加 `rush_exit` 标记，`402`）；`404-407` 装饰/NPC；`408-412` 序章/结局脚本 actor 映射。
9. `413-414`：若场景 id ∈ `ScriptService.TRAINING_GUIDES`（`script_service.gd:3`：220/243/328/332），调 `_prepare_training_activations()` 隐藏教学怪。
10. `415` 之后：英雄位置约束、地图/出口/斗魂等收尾（`416-435`）。

### 2.3 延迟生成（"波次/批次"）的完整函数链与时刻公式

每物理帧：

```
main.gd:408 world.tick(...)
└─ combat_arena.gd:658-659
   if _spawned < _spawn_total:
       _advance_spawns(_spawn_elapsed + 1)
       if _spawned == _spawn_total and _bosses_registered > 0 and _bosses_remaining == 0:
           _finish_boss_victory()          # 660-661
```

`_advance_spawns()`（`combat_arena.gd:545-553`）原文：

```gdscript
func _advance_spawns(elapsed: int, limit: int = -1, restoring: bool = false) -> void:
    _spawn_elapsed = elapsed
    if _spawned == _spawn_total or StageRules.spawn_due(_spawned, _spawn_amount, _spawn_speed) > elapsed: return
    var definitions: Array = content.read_json("scenes/config.json").object_types
    var end = _spawn_total if limit < 0 else mini(_spawned + limit, _spawn_total)
    while _spawned < end and StageRules.spawn_due(_spawned, _spawn_amount, _spawn_speed) <= elapsed:
        var actor: Dictionary = _spawn_slots[_spawned / _spawn_amount]
        _add_enemy(actor, definitions[int(actor.values[0])], _spawned % _spawn_amount, restoring)
        _spawned += 1
```

时刻公式（`stage_rules.gd:139-140`）：

```gdscript
static func spawn_due(index: int, amount: int, speed: int) -> int:
    return 1 + ((index / amount) * WAVE_TICKS + speed - 1) / speed + (index % amount) / SPAWNS_PER_TICK
# WAVE_TICKS = 48（stage_rules.gd:9）；SPAWNS_PER_TICK = 2（stage_rules.gd:10）
```

按 GDScript 整数除法推导（`index` 为第几个副本，从 0 开始；`amount` 为每槽位复制份数 1~5，`speed` 为档位 1/3/5/8/12/16）：

- `index / amount` = 源 actor 槽位序号（同一槽位的 `amount` 个副本共享一个"波次块"）；
- 波次块基础延迟 = `ceil(槽位序号 × 48 / speed)` tick（speed 越大波次间隔越短）；
- 同槽位内副本按 `(index % amount) / 2` 每 2 个错 1 tick（amount≤2 时不错峰）；
- 首个副本在 `elapsed=1`（进房后第 1 个物理帧）到期。
- 例：`amount=2, speed=3` 时，槽位 0 的两个副本在 tick 1 出，槽位 1 在 tick 17 出，槽位 2 在 tick 33 出（`1+ceil(48/3)=17`、`1+ceil(96/3)=33`）。

**没有"同时上限"**：`_spawn_total` 个副本最终全部生成，`_advance_spawns` 只按时间放行，不检查场上存活数。**没有随机出生点**：位置固定为 actor 坐标，仅副本偏移（见 2.4）。

### 2.4 单个敌人的实例化 `_add_enemy()`（`combat_arena.gd:501-544`）

关键步骤与行号：

- `503-504`：敌人表行 `content.row(4, values[14])`（表 4 = 敌人表）。
- `505`：AI 机 `StageRules.enemy_machine()`（`stage_rules.gd:114-116`：优先敌人行 `values[25]`，否则 `definition[1]-1`；`LegacyLibrary.ai_machine()` 读 `logic/ai.json` 的 `machines[id]` 或 `logic/ai/<id>.json`，`legacy_library.gd:329-336`）。
- `508`：`editor_id = StageRules.spawn_id(actor.id, copy)`（`stage_rules.gd:135-136`：copy=0 用原 actor id；copy>0 用 `1000 + source*4 + copy-1`，`FIRST_EXTRA_ENEMY_ID=1000`，`stage_rules.gd:11`）。
- `510-513`：坐标取 `values[8]/values[9]`；copy>0 时 `((copy+1)/2)*45` 左右交替偏移（奇数 copy 向左），再经 `constrain_position` 夹到地图内。
- `515-516`：`loot_type = values[22]`；`boss_actor = StageRules.boss_actor(values, enemy_row)`（`stage_rules.gd:117-118`：`values[22]==2` 或敌人行 `values[3][0]>=0`）。
- `517`：基础属性 `CombatRules.enemy_stats()`（`domain/combat_rules.gd:18-22`：hp/max_hp=敌人行 `[12]`、attack=`[13]`、defense=`[14]`、hit=`[15]`、dodge=`[16]`、critical=`[17]`、level=`[2]`）。
- `518-522`：敌人装备 link（表行 `links` 中 type 5）合并进属性。
- `523-525`：难度缩放（仅 `loot_type==2` 的 boss 或 `regular_enemy`）：

```gdscript
if _enemy_stat_percent != 100 and (enemy.loot_type == 2 or StageRules.regular_enemy(machine, enemy.loot_type)):
    for stat in ["hp", "max_hp", "attack", "defense"]:
        stats[stat] = int(stats[stat]) * _enemy_stat_percent / 100
```

- `526`：斗神连战覆盖为 `BossRushRules.boss_stats()`（以英雄属性 × 3.5/1.0/2.0，`boss_rush_rules.gd:23-24、75-79`）。
- `528`：`enemy.setup(self, values[6] 动画id, machine, stats, false)`；`530` boss 法阵；`531` `enemy.visible = not restoring`（恢复路径先隐藏）；`532` 入树；`534-537` 结算启用且 `loot_type==2` 时 `_bosses_registered/_bosses_remaining++`；`538-540` 血球/魂球余量；`541` `counts_for_clear = boss_actor or AI 机名以 "e" 开头`；`542` `fighters.append(enemy)`。

### 2.5 哪些场景 actor 会进入延迟槽位（`spawn_slots()`，`stage_rules.gd:121-134`）

```gdscript
static func spawn_slots(library, stage, room, scene) -> Dictionary:
    var slots: Dictionary = {}
    if not stage.has("spawn_options"): return slots                 # 123：无倍率 → 空（全部立即出）
    var entry = catalog_stage(library, stage)
    if entry.is_empty() or not CombatRules.has_id(entry.rooms, scene): return slots  # 124-125：仅主线 catalog 关卡且本场景在 rooms 内
    ...
    for actor in room.actors:
        ...
        if int(definition[4]) != 4 or int(values[14]) < 0: continue # 130：只要敌人
        var enemy = library.row(4, int(values[14])).values
        if not boss_actor(values, enemy) and regular_enemy(enemy_machine(...), int(values[22])):
            slots[int(actor.id)] = actor                            # 133：非 boss 且 loot_type∈{0,1} 且机名以 e 开头
    return slots
```

`regular_enemy` 定义在 `stage_rules.gd:119-120`（`loot_type in [0,1] and machine.name.begins_with("e")`）。即：**boss、非 e 前缀 AI 机（如物件类）、loot_type 非 0/1 的敌人永远立即生成**；只有"普通怪"在玩家开启倍率后才被复制并延迟错峰。

`spawn_options` 的来源：关卡信息页 `legacy_stage_info.gd:134-161`（×1~×5 份数、×1/3/5/8/12/16 速度、7 档难度；`_challenge()` 在 `159-161` 调 `StageRules.apply_options()`）→ picker `legacy_stage_picker.gd:149-151` emit `stage_chosen` → `main.gd:1140` `_start_stage`；全局设置持久化在 `main.gd:1142-1144`（`settings.stage_options`），入场时 `entry_plan` 再注入（`stage_rules.gd:34-35、104-113`）。合法性校验：`stage_rules.gd:77-85`（份数 1~5、速度必须在档位内、`[1,1]` 非法，`83`）。

### 2.6 其他生成入口（非主波次）

- **招财波次重生**：`_respawn_money_wave()`（`combat_arena.gd:618-632`）：先清敌方弹体/斗魂灵球，再把已死的可计数敌人从 `fighters` 移除并 `free()`（`625-629`），然后按进房时记录的 `_money_wave`（`combat_arena.gd:395`）逐个 `_add_enemy` 并 `remaining += 1`（`630-632`）；触发点 `combat_arena.gd:732-733`（招财计时中 `remaining==0` 且英雄存活）。
- **斗神连战 boss 注入**：`BossRushRules.room()`（`boss_rush_rules.gd:89-131`）先删掉场景内全部 type-4 敌人（`94`），再按当前轮次 `stage.rounds[round]`（`27-54` 路由）从硬编码 `BOSSES` 表（`9-13`，13 个 boss 的源场景 id + 源 actor id）拷贝 actor（`111-116`），改 `actor.id=100+index`（`117`）、`v[22]=2`（`129`）、按 `spawn_point()`（`132-136`）摆位后 append（`130`）。
- **教学隐藏怪激活**：见第三节 3.6。
- **英雄复活**：`CombatFighter.enter_reborn()`（`combat_fighter.gd:677-696`），不是新敌人。

### 2.7 数据来源结论（对接新出怪系统的关键事实）

- 全源码检索 `dt4`、`spawn_runtime` **0 命中**；未发现任何读取"226 场景权威出怪数据"的加载器/表名/字段。
- 现有出怪 = 场景 JSON（编译 bin）内手工 actor + 玩家可选的"同 actor 复制倍率 + 时间公式"，**没有按波次表刷不同怪、没有独立出怪配置文件**。
- `compiled` 资源目录实测只有 `tables.bin` 与 `scenes/`（347 个场景 bin）、`logic/`、`ui/`、`art/` 等子目录，没有 spawn 相关 bin。

---

## 三、combat_fighter 生命周期与状态机

### 3.1 创建与初始化

- 英雄：`combat_arena.gd:345-351`；敌人：`combat_arena.gd:506-542`（`CombatFighter.new()` 后 `setup()`）。
- `setup()`（`combat_fighter.gd:126-152`）：存 `arena/stats`、`hero_controlled`、`group_id`（英雄 2 / 敌人 1，`130`）；`configure()` 播动画（`135`，`combat_fighter.gd:120-125`）；`brain.configure(machine, self, random)`（`139`，`LegacyAI.configure`，`legacy_ai.gd:18-39`，默认进 `stand` 状态，`legacy_ai.gd:39`）；建地面阴影（`144-148`）与敌人血条 `HealthDisplay`（`149-152`，默认隐藏，受击时 `refresh_health_display()` 显示，`combat_fighter.gd:673`）。

### 3.2 激活与每帧更新

`CombatArena.tick()` 遍历 `fighters`（`combat_arena.gd:688-694`）：

```gdscript
for fighter in fighters:
    if fighter.waiting_for_activation or (cinematic_actors and not fighter.visible): continue  # 689
    if fighter.age == 0 and not fighter.hero_controlled and absf(fighter.position.x - hero.position.x) > 1250:
        continue                                                                                # 690-691 远距离延迟激活
    ...
    fighter.tick(TICK_SECONDS, fighter_timing, animation_step)                                  # 694
```

`CombatFighter.tick()`（`combat_fighter.gd:175-248`）要点：

- `176` `age += 1`；`178-180` 已死亡则只推进死亡动画并 return（死亡后不再跑 AI/移动）。
- `181-190` 保护期、控制状态（冻结/定身/眩晕）、变身锁定。
- `193-195` 浮空物理；`196` 主动技能收尾；`197-198` 英雄输入/AI 当前状态。
- `199-201` 未锁定时 `brain.tick()` 驱动 AI；`202-212` 减速/位移；之后是动画推进（`223` 附近 `advance`）、动画帧事件入队 `pending_frames`（`229-230`，由 `arena.process_frame()` 消费，`combat_arena.gd:817`）、阴影/血条/boss 法阵刷新（`235-246`）。

### 3.3 AI 状态机（数据驱动，非硬编码行为树）

- `LegacyAI.configure()`（`legacy_ai.gd:18-39`）：把 `machine.states[].blocks[]` 编译成 `runtime_states`（`21-32`）；若 `compiled_enabled` 还会经 `LegacyAIProgram.build()`（`domain/legacy_ai_program.gd:49`）编译成 GDScript 函数（`legacy_ai.gd:34-36`）。
- `change(next)`（`legacy_ai.gd:46-57`）：切状态、记 `previous/current/elapsed/entered`。
- `tick()`（`legacy_ai.gd:58-100`）：逐 block 判条件——内置条件 type 0/1/2/3/4/5/8（`72-78`），其余回调 `host.ai_condition(type, args)`（`79`）；通过后执行动作——内置 type 0 切状态、3 停止、7 写变量、22 累加变量（`87-92`），其余回调 `host.ai_action(type, args)`（`93`）。
- 索敌：`CombatFighter._target_distance()`（`combat_fighter.gd:468-479`）→ `arena.nearest_target()`（`combat_arena.gd:792-806`，按 `group_id` 阵营过滤、`is_combat_active()` 过滤、取最近）。
- 条件回调 `ai_condition()`（`combat_fighter.gd:480-506`）：覆盖动作完成、移动/按键、距离（type 9/14/18）、同高度、属性比较（11/12）、身体相交（13）、可拾取（15）、年龄（16）、技能（19）等。
- 动作回调 `ai_action()`（`combat_fighter.gd:507-562`）：播动画（1）、攻击组（2）、移动（4/5/18）、转向（6/9）、朝目标移动（8）、巡逻（10）、定点移动（11）、改阵营（12）、放技能（13）、资源/武器模式（14）、透明度（16）、闪白（17）、拾取移动（19）、拾取（20）、切状态（21）。

### 3.4 受击 → 死亡

- 近战入口 `receive_melee_frame()`（`combat_fighter.gd:725-733`）、弹体入口 `receive_projectile_damage()`（`combat_fighter.gd:716-724`），二者都调 `receive_damage()`。
- `receive_damage()`（`combat_fighter.gd:637-676`）关键段：

```gdscript
# combat_fighter.gd:637-668（节选）
func receive_damage(amount, event, react=true, attacker=null) -> int:
    if dead or phase_ticks > 0 or (hero_controlled and arena.soul_entering()): return 0
    ...
    stats.hp = maxi(0, int(stats.hp) - amount)          # 644
    ...
    if int(stats.hp) == 0:
        if breakable_prop: arena.break_scene_prop(self)
        dead = true                                      # 652
        ...
        brain.change("die1")                             # 664
        brain.tick()
        if action == 10: play_ai(28, false)
        arena.fighter_died(self, attacker, death_height, was_airborne)  # 668
    elif react and int(event.flags[0]) in [1,2,3]:
        _react_to_melee(int(event.flags[0]))              # 669-670
    ...
    if amount > 0 and attacker != null and boss_actor: arena.enemy_hit.emit(self)  # 674
```

- `arena.fighter_died()`（`combat_arena.gd:1365-1402`）：英雄走 `hero_defeated`（`1366-1367`）；敌人 `counts_for_clear` 则 `remaining -= 1`（`1369-1370`）；boss 计数（`1371-1372`）；boss 全灭且全部出完则 `_finish_boss_victory()`（`1373-1374`）；随后掉落/经验/金币/日常击杀统计（`1375-1402`）。

### 3.5 移除方式与节点留存（重要）

- **普通敌人死亡后不从 `fighters` 数组移除、不 `queue_free`**：`fighter_died()` 没有任何 remove 操作；节点留在 `actors` 下，`tick()` 中 `dead` 分支只推进死亡动画（`combat_fighter.gd:178-180`），死亡动画结束后渐隐（`combat_fighter.gd:249-255`）。
- 回收时机：下次 `load_room()` 开头清空 `actors` 子节点并 `fighters.clear()`（`combat_arena.gd:271-274`）。
- 唯一的主动移除：招财波次重生时 `_respawn_money_wave()` 对已死可计数怪 `fighters.remove_at(index); fighter.free()`（`combat_arena.gd:625-629`）；可破坏物件死亡时 `break_scene_prop()` 调 `fighter.hide()`（`combat_arena.gd:1358-1364`，`1363`）。

### 3.6 已存在的"隐藏 / 未激活"状态（可复用）

1. **教学延迟激活**：`CombatFighter.waiting_for_activation`（`combat_fighter.gd:28`）。`_prepare_training_activations()`（`combat_arena.gd:554-567`）扫描场景 actor，`values[18]==3` 且能找到父 actor（`values[20]`）的怪被置 `waiting_for_activation=true` 并 `hide()`（`565-566`），登记 `[父怪, 血量阈值 values[21]]`（`567`）；`_activate_training_fighters()`（`568-576`）在父怪当前 hp ≤ 阈值时解除并 `show()`；`tick()` 对其跳过（`689`），`is_combat_active()` 返回 false（`combat_fighter.gd:116-117`），因此不会被 `nearest_target()` 选中（`combat_arena.gd:798-800`）。
2. **恢复中隐藏**：`_add_enemy(restoring=true)` 时 `visible=false`（`combat_arena.gd:531`）；异步恢复（`tree != null`）在恢复循环末尾对新补出的怪 `show()`（`combat_arena.gd:1877`）。
3. **剧情电影化隐藏**：`tick()` 中 `cinematic_actors and not fighter.visible` 时跳过（`combat_arena.gd:677、689`）。
4. **远距离延迟激活（不隐藏）**：`age==0` 且距英雄 >1250px 的敌人跳过 tick（`combat_arena.gd:690-691`），节点仍可见、AI 状态不推进。
5. **死亡隐藏**：可破坏物件死亡即 `hide()`（`combat_arena.gd:1363`）；普通怪死亡后靠透明度渐隐而非隐藏。

### 3.7 英雄复活（个体级，非敌人）

`enter_reborn()`（`combat_fighter.gd:677-696`）：满血/满资源、`dead=false`、清控制/浮空/技能/输入、`brain.change("reborn")`；调用方 `main.gd:2487`（`_revive_in_place`，`main.gd:2480`）。

---

## 四、存活统计 / 胜利判定 / remaining 现状

### 4.1 计数变量与全部维护点

| 变量 | 声明 | 写入/维护位置 |
|---|---|---|
| `remaining`（public） | `combat_arena.gd:50` | 重置 `334`；加未出怪总数 `371`；加立即生成的可计数怪 `393-394`；招财重生 `632`；死亡减 1 `1369-1370`；恢复重算 `1807`（未出）+`1872-1873`（存活可计数） |
| `cleared` | `combat_arena.gd:51` | 重置 `335`；普通通关 `729`；招财超时 `644`；恢复 `1882` |
| `victory_ticks` | `combat_arena.gd:52`（-1 未开始） | 重置 `336`；boss 胜利 `1405`；招财通关 `643`；每帧递减 `639`；恢复 `1809、1901-1903` |
| `money_ticks` | `combat_arena.gd:53`（-1 非招财） | 初始化 `342`；递减 `640-641`；恢复 `1899-1901` |
| `god_fight_ticks` | `combat_arena.gd:55` | 初始化 `343`；递减 `655-656`；超时清零 `1406`；恢复 `1898` |
| `_bosses_registered / _bosses_remaining` | `combat_arena.gd:61-62` | 重置 `337-338`；注册 `534-537`；死亡减 `1371-1372`；恢复重算 `1808、1874-1875` |
| `_spawned / _spawn_total / _spawn_amount / _spawn_speed / _spawn_slots / _spawn_elapsed` | `combat_arena.gd:83-88` | 初始化 `364-370`；推进 `545-553`；快照仅存 `_spawn_elapsed`（`1762`） |

`counts_for_clear` 元数据在 `_add_enemy` 末尾设置（`combat_arena.gd:541`）：`boss_actor or AI 机名以 "e" 开头`。注意它**不是**"场上存活数"：死亡瞬间即减 1（`1369-1370`），与节点是否还在播死亡动画无关。

### 4.2 胜利 / 失败判定（三条胜利路径 + 一条失败路径）

1. **普通关**（`combat_arena.gd:728-731`）：

```gdscript
if not cleared and money_ticks < 0 and remaining == 0:
    cleared = true
    _refresh_exits()
    room_cleared.emit()
```

2. **boss 关**：`_finish_boss_victory()`（`combat_arena.gd:1403-1407`）——无存活 boss（`_has_live_boss()`，`614-617`）时 `victory_ticks = SettlementRules.VICTORY_TICKS`（=206，`domain/settlement_rules.gd:5`）、斗神计时清零、`_defeat_regulars_after_boss()`（`1408-1411`，对所有存活的非 boss 普通怪直接造成等于其 hp 的伤害，经 `receive_damage → fighter_died` 扣 `remaining`）。触发点两处：全部出完且 boss 计数归零（`660-661`）、boss 死亡时（`1373-1374`）。
3. **招财关**：`money_ticks` 倒计时到 0 直接 `cleared=true` 并 emit（`combat_arena.gd:642-649`），不看 `remaining`；倒计时期间 `remaining==0` 会触发波次重生（`732-733`）。
4. **失败**：英雄死亡 → `hero_defeated`（`combat_arena.gd:1366-1367`）→ `main.gd:192` `call_deferred(_on_defeat)` → `main.gd:2462-2465`（先 `_save_position()` 存档，再弹复活页）。
5. **斗神超时**：`god_fight_timed_out()`（`combat_arena.gd:778-779`：`god_fight_ticks==0 and victory_ticks<0`）；`tick()` 入口与递减后早退（`637、657`）；`main.gd:413` 每物理帧检查 → `_show_god_fight_timeout()`（`main.gd:1255-1261`，存档 + 面板 55 + 回城）。

### 4.3 出口与通关后的流转

- `exits_available()`（`combat_arena.gd:611-613`）：`cleared` 且（`remaining==0` 或 `money_ticks==0`）且无存活 boss；`_refresh_exits()` 据此显隐传送阵（`607-610`）。
- `next_exit()`（`combat_arena.gd:1700-1706`）：英雄站在出口矩形内返回该出口字典；`main.gd:1687` `_finish_stage_exit()` 校验后分流：斗神连战 `rush_exit`（`main.gd:1695-1701`，末轮回城结算，否则 `round+1` 重载场景 239）、招财 `money_exit`（`1702-1703`）、普通走脚本结算 `_commit_script_result`（`1704-1705`）。
- `room_cleared` 信号 → `main.gd:1613 _on_room_cleared()`：结算经验/升级、`main.gd:1625` 再存一次 `world.snapshot()`、提交存档（`1626`），`victory_ticks<0` 时提示"敌人已清除，前往传送阵"（`1631`）。

### 4.4 `remaining` 的全部消费点（含 UI 现状）

- `combat_arena.gd:612` 出口可见性；`728` 普通通关；`732` 招财重生条件；`1292` 冰盾帧事件门控（`remaining==0` 时不再处理该帧）；`435` `DSXY_ROOM` 日志；`1343` `encounter_timing()` 性能字典（`fighters/spawned/planned/spawn_elapsed/remaining/bosses_remaining`，消费方 `battle_timing.gd:86-87`）。
- **没有任何外部文件读 `world.remaining`**（全源码检索 0 命中）；`legacy_hud.gd` 无敌人计数/剩余数 UI，唯一战斗目标 UI 是 boss 血条 `focus_boss()`（`legacy_hud.gd:473-482`，由 `combat_fighter.gd:674` 发射 `enemy_hit` 信号、`main.gd:198` 连接）。
- 结算页不读 `remaining`：`main.gd:1772 _prepare_exit_settlement()` / `1786 _maybe_show_settlement()` 用的是 `world.victory_ticks / max_combo / hits_received / cleared` 等；`SettlementRules` 只认 `victory_ticks` 与 stage 配置（`domain/settlement_rules.gd:21-29`）。

---

## 五、特殊模式分支

统一区分字段：`state.active_stage.kind`（字符串）；普通主线 `kind==""`（`stage_rules.gd:74-76 is_mainline`）。

| 模式 | 判定字段/常量 | 入场与参数 | 出怪/场景差异 | 结束/结算差异 |
|---|---|---|---|---|
| 普通主线 | `kind==""`，`stage_rules.gd:74-76` | `main.gd:1410 _start_stage` → `entry_plan`（`stage_rules.gd:27-53`）；场景来自 `logic/stages.json` 的 `regions[].stages[]`，`entry_scene` 为场景 id | 走第二节通用流程；仅当 stage 带 `spawn_options`（玩家倍率或数据自带）才延迟复制 | `room_cleared` → 出口 → 脚本/结算（`main.gd:1613、1686-1705`） |
| 招财（money） | `MoneyStageRules.KIND="money"`（`money_stage_rules.gd:3`）；`combat_arena.gd:342` | `entry_plan`（`money_stage_rules.gd:27-42`，表 45 选档、`entry_scene=values[5]`）；`main.gd:1262 _enter_money_stage` | 场景内敌人全部立即生成并记入 `_money_wave`（`combat_arena.gd:395`）；`remaining==0` 时全量重建波次（`618-632、732-733`）；`money_ticks` 时长 = 表 45 `values[3]` 秒 ×40（`money_stage_rules.gd:43-44`） | 倒计时到 0 直接通关（`combat_arena.gd:642-649`）；出口 `money_exit` 直接回城（`main.gd:1702-1703`）；结算走表 45（`settlement_rules.gd:10-11、36、60-62`） |
| 斗神（god_fight） | `GodFightRules.KIND="god_fight"`（`god_fight_rules.gd:3`）；`combat_arena.gd:343` | `main.gd:1221 _enter_god_fight`；`entry_plan`（`god_fight_rules.gd:22-39`，表 33 选档、表 34 地图、`entry_scene=map.values[0]`、`return_scene` 城镇） | 场景为普通摆放，无改写；`god_fight_ticks` = 表 34 `values[2]` 帧换算（`god_fight_rules.gd:44-46`）；`has_room()` 允许 mode 0 跨 entry..entry+2 三场景（`40-43`） | 超时 `main.gd:1255` 弹面板回城；结算走表 33/34（`settlement_rules.gd:12-13、24、63-65`） |
| 斗神连战（boss_rush） | `BossRushRules.KIND="boss_rush"`（`boss_rush_rules.gd:3`）；`active()` `25-26` | `entry_plan`（`boss_rush_rules.gd:61-74`）：固定场景 `SCENE=239`（`6`）、`rounds=route(mode,random)`（`27-54`）、`round=0`、`attributes` 快照（`55-60`） | `BossRushRules.room()` 删光原敌人并按轮次注入硬编码 BOSSES（`89-131`，见 2.6）；boss 属性用英雄属性 ×倍率覆盖（`526`）；`spawn_slots` 对该模式为空（`catalog_stage` 因 kind 非空返回 `{}`，`stage_rules.gd:96`），故 boss 全部立即生成 | 出口 `rush_exit`（`combat_arena.gd:402`）；`main.gd:1695-1701` 末轮回城结算、否则 `round+1` 重载 239；跨轮英雄状态由 `carry_hero_to_next_room()`（`combat_arena.gd:1707-1721`，调用 `main.gd:1548`）携带；结算 `settlement_rules.gd:12-13、25、58-59` |
| 教学（training） | 场景 id ∈ `ScriptService.TRAINING_GUIDES={220:0,243:10,328:21,332:22}`（`script_service.gd:3`） | 普通关卡入口；引导 UI 是 `legacy_tutorial.gd`（仅界面步骤，不参与出怪） | 教学怪 `values[18]==3` 时隐藏，父怪血量阈值激活（`combat_arena.gd:554-576`）；`main.gd:1637-1640` 教学期间跳过部分脚本 | 教学场景出口 `TRAINING_EXIT_ROOMS`（`script_service.gd:4`）；无独立结算分支 |
| 塔层（tower） | `kind=="tower"` 字符串 | 塔数据在 `logic/stages.json` 的 `tower` 字段（`main.gd:1117` 读 catalog；`main.gd:1116 _show_stages`；顶层场景读取 `main.gd:1984`）；任务跳转 `main.gd:2423 _travel_quest` | **无独立出怪代码**：房间仍走 `load_room` 通用流程 | `SettlementRules.available()` 对 tower 直接 false（`settlement_rules.gd:14`）；通关计数 `main.gd:1538`；顶层通关祝福分支 `main.gd:1983-1986` |
| 序章 / 结局 | `ScriptService.PROLOGUE_SCENES`（`script_service.gd:6`，含 `OPENING_SCENES` `5`）、`ENDING_SCENE=318`（`7`） | 启动/剧情流程 | 不改出怪规则；影响 `script_actors` 映射（`combat_arena.gd:359-360、408-412`）与美术预载清单 `room_resource_paths()`（`combat_arena.gd:100` 起，序章/结局分支 `203-216`） | 剧情脚本驱动，不走普通通关提示 |

---

## 六、快照 / 恢复现状

### 6.1 `snapshot()` 保存了什么（`combat_arena.gd:1722-1788`）

- 每个 fighter 一条记录（`1724-1759`）：`id=editor_id`、坐标/朝向、hp/resource、`dead/death_time/age`、AI 状态机 `current/previous/elapsed/entered/context`、动画 `action/cursor/ticks_left/playing/looped/finished`、攻击组/主动技能/冷却、保护/控制/浮空/受击位移、携带掉落、血球/魂球余量、阵营等。
- 顶层字典（`1760-1787`）：`scene`、`cleared`、`fighters`、`rng_state`、`daily_kills`（`1761`）、**`spawn_elapsed`（仅 `_spawn_total>0` 时，`1762`）**、`soul`（`combat_soul.checkpoint()`，`1763`）、`money_ticks/god_fight_ticks/victory_ticks`（`1764-1766`）、`level_stats`（`1767`）、`camera_shake`（`1768-1770`）、`projectiles`（`1771-1774`）、`shadows`（`1775-1778`）、`ground_drops`（`1779-1783`）、`skill_links`（`1784-1787`）。
- **明确不保存**：`_spawned/_spawn_total/_spawn_amount/_spawn_speed/_spawn_slots`（恢复时由 `load_room` 依据当前 stage+scene 重建）、`remaining`（恢复时重算）、`_money_wave`（`load_room` 重新扫描 scene.actors 重建，`combat_arena.gd:395`）、`_bosses_registered`（按 `loot_type==2` 重新计数，`534-537`）、`_training_activations`（`load_room` 末尾重新登记，`413-414`）。

### 6.2 `restore()` 恢复流程（`combat_arena.gd:1789-1906`，async，含 `await tree.process_frame`）

1. `1790-1791`：`saved.scene != scene_id` 直接返回。
2. `1795-1802`：若还有未出怪，按 `saved.spawn_elapsed` 调 `_advance_spawns()` 补出所有到期副本；`tree != null` 时分批 `limit=4` 并每 6ms 让出一帧（`1800-1802`）。注意第三参 `restoring = tree != null`（`1799`）：同步路径（tree=null）以 `restoring=false` 补怪，新怪直接可见（`531`）。
3. `1803`：恢复斗魂快照；`1804-1806` 建 `by_id`。
4. `1807`：`remaining = _spawn_total - _spawned`（先放未出怪数）；`1808-1809` boss 计数与胜利计时重置。
5. `1811-1877`：遍历当前 `fighters`，按 `editor_id` 匹配快照逐条恢复（位置/血量/AI/动画/控制/冷却/掉落等）；`1872-1873` 对存活的可计数怪 `remaining += 1`；`1874-1875` 重算 `_bosses_remaining`；`1876-1877` 可破坏物件死亡隐藏，异步路径对新补出的怪 `show()`。
6. `1881`：`_activate_training_fighters(true)` 恢复教学激活状态；`1882` `cleared`；`1883` rng；`1884-1894` 统计/震屏；`1895-1897` 弹体/残影/掉落；`1898-1904` 三种计时与 boss 胜利状态恢复（boss 全灭时重放 `_defeat_regulars_after_boss()`，`1902-1904`）；`1905` 刷新出口；`1906` 恢复技能衔接。

### 6.3 快照 / 恢复的全部调用点

- 保存（`world.snapshot()`）：`main.gd:1003`（`_position_checkpoint()`，每次存档提交组装 `next_state.combat`）、`main.gd:1508`（`_open_room` 进房前留底，用于回滚/跨房携带）、`main.gd:1554`（进房后写入新存档）、`main.gd:1625`（`_on_room_cleared` 通关存档）、`main.gd:2486`（`_revive_in_place` 复活前留底）。
- 恢复（`world.restore()`）：`main.gd:182`（启动读档，带 `restore_tree` 异步分批）、`main.gd:971`（`_apply_profile` 切档，tree=null 同步）、`main.gd:1557`（换房提交失败回滚）、`main.gd:2489`（复活提交失败回滚）。
- 斗魂子快照：`presentation/combat_soul.gd:266 checkpoint()`、`304 restore_checkpoint()`、`283 carry_to_next_room()`（arena 在 `1763/1803` 调用前两者）。
- 离线预览：`presentation/offline_application.gd:137` 只调静态 `room_resource_paths()` 预载美术，不涉及战斗快照。

### 6.4 存档校验器对出怪的强耦合（改造必看）

`services/save_validator.gd:316 _combat(value, scene, state)` 在每次存档提交前校验：

- `321-324`：活动模式（招财/斗神/连战）或 stage 带 `spawn_options` 时，战斗检查点不能为空。
- `358-371`：用 `StageRules.spawn_slots()` 独立重算槽位，用 `spawn_due()` 算最后一个副本的到期 tick（`366`），校验 `spawn_elapsed` 合法区间；`cleared` 时必须等于最后时刻（`367`）；无槽位却带 `spawn_elapsed` 判无效（`370-371`）。
- `380-400`：遍历 `room.actors` 重建"应有 fighter id 集合"（副本 id 由 `spawn_id()` 生成，`383-389`），逐条校验存档 fighter 记录的 id 合法且不重复（`397-399`），并从 `scheduled_ids` 中擦除已出现的 id（`400`）。
- `464-465`：boss 胜利必须有 boss 记录；`scheduled_ids` 非空时报"出怪检查点缺少已出现的怪物"。

---

## 七、接入接触点清单（文件:行 | 函数 | 签名 | 作用 | 调用方 / 可见性）

> 可见性按 GDScript 约定：下划线开头为"约定私有"（语言层面仍可跨文件调用），其余为公开。

| 文件:行 | 函数 | 签名 | 作用 | 调用方 / 可见性 |
|---|---|---|---|---|
| presentation/combat_arena.gd:265 | load_room | `(library: LegacyLibrary, id: int, state: Dictionary, entry: Vector2=Vector2(-1,-1), prepared_art: Dictionary={}) -> void` | 房间初始化：取场景、建英雄、算槽位、摆 actor、教学登记 | main.gd:172/970/1541/1556；公开 |
| presentation/combat_arena.gd:501 | _add_enemy | `(actor: Dictionary, definition: Array, copy: int=0, restoring: bool=false) -> CombatFighter` | 单个敌人实例化、属性缩放、注册计数、入树 | 内部 392、552、631；约定私有（新出怪系统最直接的"造怪"出口） |
| presentation/combat_arena.gd:545 | _advance_spawns | `(elapsed: int, limit: int=-1, restoring: bool=false) -> void` | 按 due 时刻补出延迟副本 | 内部 659、1799；约定私有 |
| presentation/combat_arena.gd:554 | _prepare_training_activations | `() -> void` | 教学隐藏怪登记 | load_room 414；私有 |
| presentation/combat_arena.gd:568 | _activate_training_fighters | `(restoring: bool=false) -> void` | 父怪血量阈值激活隐藏怪 | tick 713、restore 1881；私有 |
| presentation/combat_arena.gd:634 | tick | `(direction: Vector2, opening_profile: Variant=null, trace_dense: bool=false) -> void` | 每物理帧主循环：出怪推进、个体更新、通关判定 | main.gd:408；公开 |
| presentation/combat_arena.gd:618 | _respawn_money_wave | `() -> void` | 招财波次全量重建 | tick 733；私有 |
| presentation/combat_arena.gd:607 | _refresh_exits | `() -> void` | 按条件显隐出口 | load_room 435 附近、tick 648/730、restore 1905；私有 |
| presentation/combat_arena.gd:611 | exits_available | `() -> bool` | 出口可用条件（cleared+remaining+boss） | _refresh_exits 610；公开 |
| presentation/combat_arena.gd:614 | _has_live_boss | `() -> bool` | 是否存在存活 boss | exits_available 613、_finish_boss_victory 1404、restore 1902；私有 |
| presentation/combat_arena.gd:778 | god_fight_timed_out | `() -> bool` | 斗神超时判定 | tick 637/657、main.gd:413；公开 |
| presentation/combat_arena.gd:792 | nearest_target | `(source: CombatFighter, groups: Array) -> CombatFighter` | AI 索敌（阵营/激活/距离） | combat_fighter.gd:473；公开 |
| presentation/combat_arena.gd:817 | process_frame | `(source: CombatFighter, frame: Dictionary) -> void` | 动画帧事件（攻击判定/弹体/状态） | combat_fighter.gd:229-230；公开 |
| presentation/combat_arena.gd:1365 | fighter_died | `(fighter: CombatFighter, attacker: CombatFighter, height: float, was_airborne: bool) -> void` | 死亡结算：计数/掉落/经验/信号 | combat_fighter.gd:668；公开（由个体回调） |
| presentation/combat_arena.gd:1403 | _finish_boss_victory | `() -> void` | boss 全灭后胜利计时+清场 | 661、1374、1904；私有 |
| presentation/combat_arena.gd:1408 | _defeat_regulars_after_boss | `() -> void` | 秒杀剩余普通怪（走 receive_damage） | 1407、1904；私有 |
| presentation/combat_arena.gd:1700 | next_exit | `() -> Dictionary` | 英雄是否站在出口矩形内 | main.gd:1687；公开 |
| presentation/combat_arena.gd:1707 | carry_hero_to_next_room | `(previous: Dictionary, mote_power: int) -> void` | 跨房携带英雄状态（连战） | main.gd:1548；公开 |
| presentation/combat_arena.gd:1722 | snapshot | `(excluded_drops: Array=[], hero_hp: int=-1) -> Dictionary` | 战斗快照 | main.gd:1003/1508/1554/1625/2486；公开 |
| presentation/combat_arena.gd:1789 | restore | `(saved: Dictionary, tree: SceneTree=null) -> void`（async） | 快照恢复（含补出怪/重算计数） | main.gd:182/971/1557/2489；公开 |
| presentation/combat_arena.gd:100 | room_resource_paths（static） | `(library: LegacyLibrary, id: int, state: Dictionary, restore_checkpoint: bool, ...) -> Dictionary` | 进房美术预载清单 | main.gd:1478、offline_application.gd:137；公开静态 |
| presentation/combat_arena.gd:1341 | encounter_timing | `() -> Dictionary` | 出怪/计数性能快照 | battle_timing.gd:87；公开 |
| presentation/combat_fighter.gd:126 | setup | `(battle: CombatArena, animation: int, machine: Dictionary, initial: Dictionary, is_hero: bool) -> void` | 个体初始化（属性/AI/阴影/血条） | combat_arena.gd:348、528；公开 |
| presentation/combat_fighter.gd:175 | tick | `(delta: float, timing: Variant=null, animation_step: float=1.0) -> void` | 个体帧更新（AI/移动/动画/帧事件） | combat_arena.gd:694；公开 |
| presentation/combat_fighter.gd:116 | is_combat_active | `() -> bool` | 可被索敌/统计判定 | combat_arena.gd:798/800/811；公开 |
| presentation/combat_fighter.gd:480 | ai_condition | `(type: int, a: Array) -> bool` | AI 条件回调（15 类） | legacy_ai.gd:79；公开（AI 引擎回调） |
| presentation/combat_fighter.gd:507 | ai_action | `(type: int, a: Array) -> void` | AI 动作回调（21 类） | legacy_ai.gd:93；公开 |
| presentation/combat_fighter.gd:637 | receive_damage | `(amount: int, event: Dictionary, react: bool=true, attacker: CombatFighter=null) -> int` | 扣血/死亡唯一入口 | combat_arena.gd:1037/1288/1411；combat_fighter.gd:721/729；公开 |
| presentation/combat_fighter.gd:716 | receive_projectile_damage | `(amount: int, event: Dictionary, source_x: float, attacker: CombatFighter=null) -> int` | 弹体受击 | combat_arena.gd:1145 `projectile_hit_frame` 流程；公开 |
| presentation/combat_fighter.gd:725 | receive_melee_frame | `(amount: int, event: Dictionary, attacker: CombatFighter, reacts: bool, source_x: float=INF) -> int` | 近战受击 | combat_arena.gd:817 `process_frame` 流程；公开 |
| presentation/combat_fighter.gd:677 | enter_reborn | `() -> void` | 英雄原地复活 | main.gd:2487；公开 |
| domain/stage_rules.gd:121 | spawn_slots（static） | `(library, stage, room: Dictionary, scene: int) -> Dictionary` | 计算延迟出怪槽位（actor.id→actor） | combat_arena.gd:363、save_validator.gd:358；公开静态（**新数据最可能替换/扩展的函数**） |
| domain/stage_rules.gd:135 | spawn_id（static） | `(source: int, copy: int) -> int` | 副本 editor_id 编码 | combat_arena.gd:508、save_validator.gd:387；公开静态 |
| domain/stage_rules.gd:137 | spawn_source_id（static） | `(editor_id: int) -> int` | 反解源 actor id | 暂无外部调用（工具函数）；公开静态 |
| domain/stage_rules.gd:139 | spawn_due（static） | `(index: int, amount: int, speed: int) -> int` | 第 index 个副本到期 tick 公式 | combat_arena.gd:547/550/1798、save_validator.gd:366/386；公开静态 |
| domain/stage_rules.gd:114 | enemy_machine（static） | `(library, definition: Array, row: Array) -> Dictionary` | 选择 AI 机 | combat_arena.gd:505、spawn_slots:132；公开静态 |
| domain/stage_rules.gd:117 | boss_actor（static） | `(actor: Array, enemy: Array) -> bool` | boss 判定 | combat_arena.gd:516、spawn_slots:132、save_validator.gd:392；公开静态 |
| domain/stage_rules.gd:119 | regular_enemy（static） | `(machine: Dictionary, loot_type: int) -> bool` | 普通可复制怪判定 | combat_arena.gd:523、spawn_slots:132；公开静态 |
| domain/stage_rules.gd:88 | difficulty_percent（static） | `(library, stage, scene: int) -> int` | 难度属性缩放百分比 | combat_arena.gd:340；公开静态 |
| domain/stage_rules.gd:27 | entry_plan（static） | `(library, state, stage) -> Dictionary` | 入场校验、注入 spawn_options/difficulty、写 active_stage | main.gd:1417；公开静态 |
| domain/stage_rules.gd:107 | apply_options（static） | `(stage: Dictionary, options: Dictionary) -> Dictionary` | 把玩家倍率写入 stage | legacy_stage_info.gd:160、entry_plan:35；公开静态 |
| domain/stage_rules.gd:77 | valid_spawn_options（static） | `(library, stage) -> bool` | 倍率合法性 | entry_plan:30；公开静态 |
| domain/boss_rush_rules.gd:89 | room（static） | `(library, scene: int, state: Dictionary) -> Dictionary` | 斗神连战场景改写（删怪+注入 boss） | combat_arena.gd:306、save_validator.gd:357；公开静态 |
| domain/boss_rush_rules.gd:25 | active（static） | `(state: Dictionary) -> bool` | 斗神连战模式判定 | combat_arena.gd:526/529、main.gd:1511/1695 等；公开静态 |
| domain/boss_rush_rules.gd:75 | boss_stats（static） | `(library, stage: Dictionary) -> Dictionary` | 连战 boss 属性覆盖 | combat_arena.gd:526；公开静态 |
| domain/god_fight_rules.gd:44 | duration（static） | `(library, stage) -> int` | 斗神倒计时 tick 数 | combat_arena.gd:343、save_validator.gd:334；公开静态 |
| domain/money_stage_rules.gd:43 | duration（static） | `(library, stage) -> int` | 招财倒计时 tick 数 | combat_arena.gd:342、save_validator.gd:331；公开静态 |
| domain/settlement_rules.gd:21 | stage_has_room（static） | `(library, stage, scene: int) -> bool` | 该场景是否属于可结算战斗房 | combat_arena.gd:341、save_validator.gd:394；公开静态 |
| content/legacy_library.gd:289 | read_json | `(relative: String) -> Variant` | 场景/表/AI/配置统一读取（bin/json 双格式+缓存） | 全项目；公开 |
| content/legacy_library.gd:327 | row | `(table_id: int, row_id: int) -> Dictionary` | 读 tables.json 行 | combat_arena.gd:503 等；公开 |
| content/legacy_library.gd:329 | ai_machine | `(id: int) -> Dictionary` | 读 AI 状态机数据 | combat_arena.gd:348/505、combat_fighter.gd:173；公开 |
| domain/legacy_ai.gd:18 | configure | `(machine: Dictionary, owner_object: CombatFighter, generator: RandomNumberGenerator) -> void` | AI 状态机初始化/编译 | combat_fighter.gd:139；公开 |
| domain/legacy_ai.gd:46 | change | `(next: String) -> bool` | 切换 AI 状态 | combat_fighter.gd 多处；公开 |
| domain/legacy_ai.gd:58 | tick | `() -> void` | AI 每帧决策 | combat_fighter.gd:201；公开 |
| services/save_validator.gd:316 | _combat | `(value: Variant, scene: int, state: Dictionary) -> String` | 战斗检查点校验（出怪进度/id 集合/计时） | 存档提交链路（SaveStore 调用）；约定私有但属强耦合接触点 |
| presentation/main.gd:376 | _physics_process | `(delta: float) -> void` | 每物理帧驱动 world.tick 与超时检查 | Godot 引擎回调；私有 |
| presentation/main.gd:1410 | _start_stage | `(stage: Dictionary) -> void` | 普通关卡入场总入口 | legacy_stage_picker.gd:1140 信号；私有 |
| presentation/main.gd:1455 | _load_challenge_room | `(id, entry, prepared, facing, stage) -> bool` | 挑战房加载（预载→_open_room） | main.gd:1426、1701；私有 |
| presentation/main.gd:1504 | _open_room | `(id, entry=..., prepared={}, facing=0, art={}) -> bool` | 实际换房：快照/load_room/提交/回滚 | main.gd:1458/1488；私有 |
| presentation/main.gd:1613 | _on_room_cleared | `() -> void` | 通关结算、存档、提示 | room_cleared 信号 main.gd:193；私有 |
| presentation/main.gd:2462 | _on_defeat | `() -> void` | 失败存档+复活页 | hero_defeated 信号 main.gd:192；私有 |
| presentation/main.gd:2480 | _revive_in_place | `() -> void` | 原地复活（快照留底/回滚） | 复活页按钮；私有 |
| presentation/main.gd:996 | _position_checkpoint | `(next_state: Dictionary, excluded_drops: Array=[], hero_hp: int=-1) -> Dictionary` | 组装存档 `combat` 字段 | `_save_position` main.gd:992、`_revive_in_place` 2488 等；私有 |
| presentation/combat_soul.gd:266 / 304 | checkpoint / restore_checkpoint | `() -> Dictionary` / `(saved: Dictionary) -> void` | 斗魂战斗状态快照/恢复 | combat_arena.gd:1763/1803；公开 |

---

## 八、未确认点 / 读不通的地方

1. **源码根路径与任务书不一致**：任务书写 `...\DSWS-完整开发包\01_源代码`，实际存在的是 `...\DSWS-完整开发包\DSWS-完整开发包\01_源代码`（多一层同名目录）；本报告全部行号基于实际路径。
2. **场景 actor `values[]` 下标语义为代码反推**：已确认的有 `[0]` 类型、`[2]` 标志位、`[5]` 脚本 id、`[6]` 动画 id、`[7]` 动作 id、`[8]/[9]` 坐标、`[10..13]` 矩形、`[14]` 敌人表行 id、`[18]` 教学激活类型、`[20]` 父 actor id、`[21]` 血量阈值、`[22]` 掉落类型（loot_type）；未对照原始编辑器字段名/资料包，个别下标（如 `[1]` 在 boss 注入时被改写为 actor.id，`boss_rush_rules.gd:119`）语义需交叉核对。
3. **未解码编译资源**：`scenes/<id>.json` 实际为 `assets/compiled/scenes/<id>.bin`（Godot `bytes_to_var` 变体格式，magic 1146312793/version 2，`legacy_library.gd:301-307`），本次未用 Godot headless 探针解码，因此没有逐场景核对 226 个场景各自的 actor 数量与摆放；"347 个场景 bin"是目录实测计数。
4. **新出怪数据在源码侧无加载器**：`dt4`、`spawn_runtime` 关键字全源码 0 命中，也没有按"波次表/出怪组/生成点表"读取的代码；若 226 权威数据在资料包中，接入时需要新增读取层，并决定与 `StageRules.spawn_slots/spawn_due` 这套倍率系统的替换/并存关系。
5. **`restore()` 是 async 但部分调用未 await**：`main.gd:971`（`_apply_profile`）、`main.gd:1557`（换房回滚）、`main.gd:2489`（复活回滚）均未 `await world.restore(...)`；tree=null 同步路径下 `_advance_spawns(..., restoring=false)`（`combat_arena.gd:1799`）使补出怪直接可见（`531`），与 tree!=null 路径"先隐藏、恢复末尾 show"（`1877`）不同；该同步路径的首帧表现未实测，建议改造时一并验证。
6. **`remaining` 无 UI、不持久化**：它只是 arena 内部通关判定量；新系统若要在 HUD/结算显示"剩余敌人/波次进度"，目前没有现成外部通道（HUD 仅有 boss 血条 `legacy_hud.gd:473`），需要新增。
7. **现有"波次"语义与新系统可能不同**：`spawn_options` 是"同一批场景 actor 复制 N 份 + 按公式错峰"，不是"按波次表刷不同怪"；且 `[1,1]` 被视为不启用（`stage_rules.gd:83、111`），默认关卡全部立即生成。新数据若按波次/批次/生成点组织，无法直接复用 `spawn_slots` 的筛选与 `spawn_due` 的时刻模型。
8. **无同时上限 / 无随机点 / 无出生演出**：唯一的"延迟"是时间公式与 1250px 外跳过 tick（`combat_arena.gd:690-691`，不隐藏、不冻结）；新系统若需要上限、排队、出生点选择、入场动画，均需新增逻辑。
9. **招财波次重建模型特殊**：`_respawn_money_wave()`（`combat_arena.gd:618-632`）每轮 `remaining==0` 就把 `_money_wave` 全量重建一遍，不记录已重生次数、不区分波次；与新出怪系统的波次/配额模型可能冲突，需重点交叉核对。
10. **存档校验器强耦合现有出怪规则**：`save_validator.gd:358-400、465` 依赖 `spawn_slots/spawn_due/spawn_id` 与 `spawn_elapsed` 字段；若新系统改变 id 编码、时刻公式、持久化字段或"已出现怪物"集合，必须同步修改 `_combat()`，否则旧/新存档会被判"出怪进度无效/缺少已出现的怪物"。
11. **敌人节点回收依赖换房**：死亡敌人不 free（除招财重生），`fighters` 数组与 `actors` 子节点在 `load_room` 开头才统一清空（`combat_arena.gd:271-274`）；长战斗的节点/数组增长靠换房回收，新系统若引入大量延迟副本需评估同屏节点数（已有 `DENSE_FIGHTER_COUNT=40` 阈值与美术预热/分批恢复机制，`combat_arena.gd:7、527、170、1799`）。
12. **斗神连战 boss 表硬编码**：`BossRushRules.BOSSES`（`boss_rush_rules.gd:9-13`）与 `spawn_point()`（`132-136`）是源码内固定配置，与 226 权威出怪数据无关；塔层 `tower` 无独立出怪路径（仅 `settlement_rules.gd:14`、`main.gd:1538` 等分支识别 kind），改造时不要误判为"已有塔层出怪系统"。
13. **未运行 Godot headless 探针**：按任务要求本阶段只做静态阅读；`combat_arena.gd` 中 `DSXY_ROOM`/`DSXY_BATTLE` 日志（如 `combat_arena.gd:435、1343` 附近）可作为后续运行时核对入口，但本次未执行。
