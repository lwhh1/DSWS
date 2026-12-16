# D_源码分析_关卡存档读表（DSWS 源码只读分析）

- 分析对象：`C:\Users\Administrator\Desktop\项目\小程序\XYDS\DSWS-完整开发包\DSWS-完整开发包`
  - 源码根：`01_源代码`（Godot 4.7.2 / GDScript，反编译重建工程；`project.godot:9` 声明 `features=PackedStringArray("4.7", ...)`）
  - 资源根：`03_游戏资源\assets\assets\compiled`（1512 个 `.bin`，54.26 MB）
  - 可运行工程：`C:\Users\Administrator\Desktop\11\XYDS\build\dsxy`（9 个关键 `.gd` 与源码 SHA256 完全一致；`assets\compiled` 1512 文件同名同数，`tables.bin` 哈希一致）
- 分析方式：只读检索 + Python 内联探针（经 stdin 执行，未在项目目录落盘任何文件）；未启动游戏 GUI、未修改任何文件。
- 纪律声明：本文件只依据源码与资源结构；未读取 `spawn_rework` 目录下其他代理产物（`A_出怪逻辑_文档分析.md` 等），供后续交叉核对。
- 行号均对应当前 `01_源代码` 内文件；反编译代码空格风格（如 `file . get_32 ( )`）在摘录中保留原貌或做轻微压缩，语义不变。

---

## 一、摘要（15 条，带行号）

1. **读表唯一入口是 `LegacyLibrary.read_json()`**：`content/legacy_library.gd:289-322`。逻辑名 `read_json("logic/stages.json")` 在 compiled 模式下映射到 `res://assets/compiled/logic/stages.bin`（`:292`，`trim_suffix(".json") + ".bin"`）；非 compiled 模式才读 `res://assets/legacy/logic/stages.json`（`:292` else 分支）。
2. **compiled 容器格式（YXSD v2）**：`legacy_library.gd:300-307` 校验 16 字节头——`u32 魔数 1146312793`（小端字节 `59 58 53 44` = ASCII `YXSD`）、`u32 版本 2`、`u64 原始 JSON 字节数`（`:304`），其后全部字节用 Godot `bytes_to_var()` 解码（`:305-307`），即 **Godot Variant 二进制序列化，不是 JSON**。
3. **`use_compiled` 在当前源码中硬编码为 `true`**：`legacy_library.gd:31`（`var use_compiled : bool = true`）；根路径常量 `ROOT="res://assets/legacy/"`、`COMPILED_ROOT="res://assets/compiled/"` 在 `:11-12`。
4. **compiled 目录无任何清单/哈希/索引文件**：递归核对 1512 个文件全部为 `.bin`，无隐藏文件、无 manifest/index/hash；运行时按逻辑路径直接 `FileAccess.open`（`legacy_library.gd:293`），内存缓存字典 `_json`（`:19`、`:290`、`:307/311`）。新增 `.bin` 不需要同步清单，但路径必须与 `read_json` 逻辑名一一对应。
5. **compiled 现状盘点（1512 文件 / 54.26 MB）**：根 `tables.bin`（3,297,364 B，58 张表）；`scenes/` 347（`config.bin` + `0..345.bin` 共 346 场景）；`maps/` 348（`0..345` + `tilesets.bin` + `spritesets.bin`）；`logic/` 根 7（`ai/map_art/quests/scripts/sound_effects/stages/ui_art`）+ `logic/ai/` 75（`0..74.bin`）；`animations/` 126；`graphics/ani/` 377 + `graphics/map/` 127（共 504）；`ui/` 根 4 + `ui/animations/` 23 + `ui/graphics/` 69（共 96）；`particles/` 3、`spine/` 4、`teach/` 1。
6. **抽样合法性**：Python 探针全量校验 1512 个文件头，魔数/版本全部合法；`scenes/maps/logic/tables/ui/graphics/particles/spine/teach` 全部可完整解码；仅 `animations/` 126 个因手写探针不支持其新变体类型（类型号 51 等）未完整消费，文件头合法且工程可运行，判定为探针限制而非损坏（见第八节）。
7. **58 张数据表**（`tables.bin` 为数组，每项 `{id,name,schema,rows}`），与出怪/关卡直接相关：表 3 `role`(4 行)、表 4 `enemy`(408 行)、表 6 `skill`(289)、表 14 `soul_scrap`(16)、表 17 `enemy_drop`、表 19 `fuben`(77 行)、表 20 `task`(115)、表 33 `BOSSmodelfubeng`(11)、表 34 `BOSSfubengMap`(24)、表 45 `MoneyModel`(5)、表 46 `TowerData`。`load_tables()` 在 `legacy_library.gd:323-326` 读取并扩展表 1/表 2；`row(table_id,row_id)` 在 `:327-328` 直接索引。
8. **场景类型由 `scenes/<id>.bin` 的 `flags` 位域决定，实测仅 1/2/4 三值**：`flags=1` 城镇/菜单 10 个 `[0,1,3,5,6,7,8,144,335,336]`；`flags=2` 大地图仅 `2`；`flags=4` 战斗房 335 个（`4,9..345` 中除 335/336 外）。代码语义：`combat_arena.gd:362/374/608`、`main.gd:1088/1533`、`save_validator.gd:156`。
9. **关卡目录 `logic/stages.bin`**：11 个 `regions`（`kind=0` 普通关卡区；`kind=1` 入口区，带 `entry{scene,tile,facing}`；`kind=2` 镇妖塔区，`id=10, quest_id=92`），共 75 个 catalog stage；stage 字段含 `id/name/quest_id/selection/entry_scene/entry_tile/facing/reward_drop/rooms`；`tower.floors` 27 层（`floor/scene/values/complete_quests`）。
10. **关卡→场景没有独立映射表**，映射分散在：catalog stage 的 `entry_scene` + `rooms[]`（场景 id 数组）、塔 `floors[].scene`、特殊模式表（招财表 45 `values[5]`、斗神表 34 `values[0]`、连战固定场景 239）、教学常量（`script_service.gd:3-12`）。回查函数 `StageRules.catalog_stage()` 用 `(id, quest_id)` 双键匹配 `logic/stages.json`（`domain/stage_rules.gd:95-101`）。
11. **现有出怪系统是"场景演员 + 运行时倍率"模型**：`StageRules.spawn_slots()` 从场景 `actors` 中筛 `object_types[def][4]==4`（敌人类型）且 `values[14]>=0`（敌人表行 id）的演员，再按 boss/普通怪过滤（`stage_rules.gd:121-134`）；`spawn_options=[amount 1..5, speed∈{1,3,5,8,12,16}]` 是**运行时字段，catalog 中不存在**（`:77-85`）；复制体 id 公式 `1000 + source*(5-1) + copy-1`（`:135-138`）；波次时间公式 `spawn_due()`（`:139-140`，`WAVE_TICKS=48`、`SPAWNS_PER_TICK=2`，`:9-10`）。
12. **出怪运行时在 CombatArena**：`load_room()` 读 `state.active_stage` 初始化 `_spawn_slots/_spawn_total/_spawn_amount/_spawn_speed`（`presentation/combat_arena.gd:339-372`）；`tick()` 每物理帧调 `_advance_spawns(_spawn_elapsed+1)`（`:658-661`，实现 `:545-553`）；招财模式另有 `_respawn_money_wave()`（`:618-632`，tick 内 `:732-733` 触发）。
13. **关卡进入主链**：`main.gd:1140` picker `stage_chosen → _start_stage`（`:1410`）→ `StageRules.entry_plan()`（`stage_rules.gd:27-53`，校验/扣费/写 `system_vars["1"]` 与 `active_stage`）→ `_load_challenge_room()`（`main.gd:1455`，预载美术 `CombatArena.room_resource_paths` `:1478`）→ `_open_room()`（`main.gd:1504-1588`：快照旧房 `:1508`、`QuestRules.enter_room` `:1535`、`world.load_room` `:1541`、跨房继承 `carry_hero_to_next_room` `:1548`、`next.combat=world.snapshot()` `:1554`、`saves.commit` `:1555`）。
14. **存档体系**：`SaveStore.SCHEMA=1`（`services/save_store.gd:3`），磁盘 `user://profiles/<槽位>/save_0.json|save_1.json` 双槽轮换，信封 `{revision,payload,digest}` + SHA256（`:17-36`、`:64-113`）；**本地 `commit()` 只校验 schema 与 7 个必备键，不跑 SaveValidator**（`:71`），启动 `saves.open()`（`main.gd:130`）同样只做信封/摘要/结构校验。`SaveValidator.validate(value)->String` 是**纯校验、不清洗、不删除未知字段**（`save_validator.gd:52-203`，返回空串=通过），仅在导入/导出链路被调用（`save_transfer.gd:46/91/133`）。
15. **战斗检查点 `_combat()` 是出怪数据的强校验闭环**：`save_validator.gd:316-475`。它用 `StageRules.spawn_slots()` 重算槽位（`:358`）、用 `spawn_due()` 重算 `spawn_elapsed` 上限（`:366-371`），遍历场景演员重建"应出现 id 集合" `scheduled_ids`（`:380-392`），要求每个 fighter 的 id 必须在动画表内且不重复（`:397-400`），最后要求 `scheduled_ids` 清空（`:465`，"出怪检查点缺少已出现的怪物"）。**任何改变出怪 id/调度/字段的新系统，都必须同步改这里，否则导入导出被拒。**

---

## 二、读表机制与 compiled 资源现状

### 2.1 加载与解析（`content/legacy_library.gd`）

常量与状态（`:11-12`、`:18-19`、`:31`）：

```gdscript
11 const ROOT = "res://assets/legacy/"
12 const COMPILED_ROOT = "res://assets/compiled/"
18 var tables : Array = [ ]
19 var _json : Dictionary = { }
31 var use_compiled : bool = true
```

`read_json()` 全文要点（`:289-322`，关键摘录）：

```gdscript
289 func read_json ( relative : String ) -> Variant :
290  if not _json . has ( relative ) :
291   var started = Time . get_ticks_usec ( )
292   var path = COMPILED_ROOT + relative . trim_suffix ( ".json" ) + ".bin" if use_compiled else ROOT + relative
293   var file = FileAccess . open ( path , FileAccess . READ )
294   var opened = Time . get_ticks_usec ( ) if profile_loading else 0
295   if file == null :
296    push_error ( "缺少内容文件：" + path )
297    return null
298   var source_bytes = file . get_length ( )
299   var read_at : int = 0
300   if use_compiled :
301    if source_bytes < 20 or file . get_32 ( ) != 1146312793 or file . get_32 ( ) != 2 :
302     push_error ( "编译内容版本无效：" + relative )
303     return null
304    source_bytes = file . get_64 ( )
305    var payload = file . get_buffer ( file . get_length ( ) - 16 )
306    read_at = Time . get_ticks_usec ( ) if profile_loading else 0
307    _json [ relative ] = bytes_to_var ( payload )
308   else :
309    var source = file . get_as_text ( )
310    read_at = Time . get_ticks_usec ( ) if profile_loading else 0
311    _json [ relative ] = JSON . parse_string ( source )
...
322  return _json [ relative ]
```

要点：

- **逻辑名 → 物理路径**：`"logic/stages.json"` → `res://assets/compiled/logic/stages.bin`；`"scenes/4.json"` → `res://assets/compiled/scenes/4.bin`；`"ui/forms.json"` → `res://assets/compiled/ui/forms.bin`。即**去掉 `.json` 后缀、加 `.bin`**，目录结构原样保留。
- **容器头 16 字节**（与探针实测 `tables.bin` 前 16 字节 `59 58 53 44 02 00 00 00 9d 16 13 00 00 00 00 00` 完全吻合）：
  - 偏移 0：`u32 LE` 魔数 `1146312793 = 0x44535859`，ASCII 即 `YXSD`（注意不是 DSWY）；
  - 偏移 4：`u32 LE` 版本 `2`；
  - 偏移 8：`u64 LE` 原始 JSON 字节数（`tables.bin` 为 `0x13169d = 1,250,973`，与编译前 JSON 体积对应）；
  - 偏移 16 起：Godot 4 Variant 二进制载荷（`bytes_to_var`，引擎 4.7.2）。
- **缺表/坏表行为**：文件打不开 → `push_error("缺少内容文件："+path)` 并 `return null`（`:295-297`）；魔数/版本不符 → `push_error("编译内容版本无效："+relative)` 并 `return null`（`:301-303`）。**调用方大多不判空**，例如 `stage_rules.gd:97` 的 `library.read_json("logic/stages.json").regions`、`stage_rules.gd:126` 的 `.object_types`，缺表会在运行时抛空引用；唯一显式容错是 `map_art()`（`:201-205`，文件不存在返回 `{}`）。
- **缓存**：`_json` 以带 `.json` 的逻辑名为键（`:290`），进程内只解码一次；`release_scene_cache()`（`:551-577`）切场景时保留 `tables.json`、所有 `logic/*`、`scenes/config.json`（`:572`），并按当前场景保留 `scenes/<id>.json`、`maps/tilesets.json`、`maps/spritesets.json`、相关 `animations/*`、`graphics/*`（`:574-576`），其余清除。
- **AI 机读表的特殊两级结构**：`ai_machine(id)`（`:329-336`）——若 `logic/ai.json` 含 `machines` 数组则直接索引；否则按 `machine_count` 校验后读 `logic/ai/<id>.json`。实测当前 `logic/ai.bin` 键为 `{schemas, consumed_bytes, machine_count=75}`（无 `machines`），故运行时走 `logic/ai/0..74.bin`（每个文件 `{id,name,states}`）。

### 2.2 表装载与行访问

```gdscript
323 func load_tables ( ) -> void :
324  tables = read_json ( "tables.json" )
325  GemRules . extend_table ( tables [ 1 ] )
326  PinkEquipmentRules . extend_tables ( tables )
327 func row ( table_id : int , row_id : int ) -> Dictionary :
328  return tables [ table_id ] . rows [ row_id ]
```

`tables.bin` 解码后是 **58 个表对象的数组**，每个表 `{id, name, schema, rows[]}`，行对象 `{id, values[]}`（部分表另有 `links[]`，如表 19/17/3）。表名清单（探针实测，索引即 `table_id`）：

| id | name | 行数 | id | name | 行数 |
|---|---|---|---|---|---|
|0|game_config|1|29|skillshow|—|
|1|goods|—|30|Reward|—|
|2|equipment|—|31|equipmentShow|—|
|3|role|4|32|bagSpace|—|
|4|enemy|408|33|BOSSmodelfubeng|11|
|5|rare_attribute|—|34|BOSSfubengMap|24|
|6|skill|289|35|startPresent|—|
|7|bullet|—|36|firstPresent|—|
|8|partical_spine|—|37|helpInformation|—|
|9|pet|—|38|withInformation|—|
|10|pet_skill|—|39|MoneyPoint|—|
|11|soul|—|40|Tips|—|
|12|soul_skill|—|41|IngotPay|—|
|13|suitAttribute|—|42|GodWeapon|—|
|14|soul_scrap|16|43|BuyPresent|—|
|15|strengthenInfomation1|—|44|goodsPresent|—|
|16|strengthenInfomation2|—|45|MoneyModel|5|
|17|enemy_drop|—|46|TowerData|—|
|18|scene|—|47|leijiqiandao0|—|
|19|fuben|77|48|PKZoneData|—|
|20|task|115|49|PKMapData|—|
|21|suitAttribute2|—|50|PKRoleAI|—|
|22|music|—|51|PKSoulAI|—|
|23|equipmentSet|—|52|leijiqiandao|—|
|24|NPC|—|53|DemoMapData|—|
|25|ingotShop|—|54|tongqianlibao|—|
|26|rechargeShop|—|55|yuanbaolibao|—|
|27|lottery|—|56|UI_ID|—|
|28|specialLottery|—|57|UI_load|—|

> 注：表 18 名为 `scene`（旧场景表），全源码未发现 `row(18,...)`/`tables[18]` 引用（grep 0 命中）；现行场景数据走 `scenes/<id>.bin`。

### 2.3 compiled 目录明细（`03_游戏资源\assets\assets\compiled`）

| 目录/文件 | 数量 | 命名规则 | 备注 |
|---|---:|---|---|
| `tables.bin` | 1 | 固定名 | 58 表总表，3.30 MB |
| `scenes/` | 347 | `config.bin` + `0..345.bin` | `config.scene_count=346`、`object_types=155` |
| `maps/` | 348 | `0..345.bin` + `tilesets.bin` + `spritesets.bin` | 与场景同 id 段 |
| `logic/` 根 | 7 | `ai/map_art/quests/scripts/sound_effects/stages/ui_art .bin` | 对应 `logic/*.json` |
| `logic/ai/` | 75 | `0..74.bin` | 单机 AI 状态机 |
| `animations/` | 126 | 编号不连续（22..148 段内有缺号） | 探针未完整解码，见第八节 |
| `graphics/ani/` | 377 | `0..376.bin` | 动画图集索引 |
| `graphics/map/` | 127 | `0..126.bin` | 地图图块 |
| `ui/` 根 | 4 | `forms/hero_names/strings/title_particles .bin` | |
| `ui/animations/` | 23 | `0..22.bin` | |
| `ui/graphics/` | 69 | 编号 .bin | |
| `particles/` | 3 | | |
| `spine/` | 4 | | |
| `teach/` | 1 | `steps.bin` | 教学步骤表 |
| **合计** | **1512** | | **54.26 MB**，无任何非 `.bin` 文件/隐藏文件 |

`build\dsxy\assets\compiled` 与资源包**文件名集合零差异**（各 1512，Compare-Object 双向 0 差异），`tables.bin` SHA256 一致；`build\dsxy\assets\legacy` 仅含媒体目录（audio/eff/fonts/graphics/hud/music/num/particles/sound/soundAdd/spine/storytitle/ui）与 2 个 `.import`，**没有 logic/scenes 的 JSON 源表**——即 JSON 回退分支在可运行工程里无数据可读。

### 2.4 场景文件内部结构（探针抽样）

`scenes/<id>.bin` 解码为字典，键含 `flags / tileset_id / spriteset_id / artwork_path / actors[]`；`actors[]` 每项 `{id, values[]}`，`values` 是按 `scenes/config.json` 的 `object_types` 定义排列的数组。实测：

- `scenes/4.bin`（战斗房）中敌人演员：`values[0]=4`（object_type 索引）、`values[6]`=动画 id、`values[8]/[9]`=坐标、`values[14]`=表 4 enemy 行 id、`values[22]`=loot/boss 标记（`2` 为 boss，见 `stage_rules.gd:118`）。
- `scenes/239.bin`（斗神连战固定场景）5 个演员：`(id=0,type=22)`、`(1,27)`、`(2,44)`、`(3,33,enemy=292)`、`(4,34,enemy=291)`——后两个为连战首领演员，其余为出口/装饰类型。
- `scenes/config.bin`：`scene_count=346`、`object_types` 长度 155；`object_types[def][4]` 是类型大类（代码中：`3`=英雄出生点 `combat_arena.gd:384`、`4`=敌人 `:390`、`44`=出口 `:397`、`24`=城镇 NPC 见 `:406` 附近）。

---

## 三、场景/关卡标识与映射

### 3.1 场景 id 与 flags（实测 + 代码语义）

探针全量统计 346 个场景的 `flags`：

| flags | 数量 | 场景 id | 代码语义 |
|---|---:|---|---|
| 1 | 10 | `0,1,3,5,6,7,8,144,335,336` | 城镇/菜单类房间（`main.gd:1088` 城镇刷任务图标；`save_validator.gd:156` 招财返回场景必须 flags=1） |
| 2 | 1 | `2` | 大地图（`main.gd:1079/1084` 特判；`_show_world_map` 打开 `LegacyWorldMap`） |
| 4 | 335 | `4,9..345`（除 335/336） | 战斗房间（`combat_arena.gd:362/374/608`、`main.gd:1510/1992` 均以 `flags==4` 判定战斗） |

注意：`flags` 是**场景资源字段**（`scenes/<id>.bin`），不是存档字段；存档里的 `scene_id`/`map_id` 引用它（`save_validator.gd:62` 用 `scene_id()` 校验存在性）。

### 3.2 城镇与特殊场景常量

- 主线城镇：`StageRules.TOWNS = [3,5,6,7,8,144]`（`domain/stage_rules.gd:3`）。
- 城镇返回白名单（含场景 0/1 与教学菜单房 335/336）：`main.gd:1975` 与 `main.gd:1533` 均使用 `StageRules.TOWNS + [0,1,2,335,336]`。
- 城镇交接任务映射：`StageRules.TOWN_HANDOFF_QUESTS = {14:61, 20:62, 32:63, 55:65, 137:67, 110:68, 273:69}`（`stage_rules.gd:4`），用于 `completion_destination()` 决定通关后是否留在原城镇（`:24-25`）。
- 特殊出口场景：`StageRules.completion_destination()`（`stage_rules.gd:12-26`）——场景 11→12、23→24、17→18、318→319 有条件直通；其余城镇按任务状态决定留城或回大地图 2（`:26`）。

### 3.3 四类特殊玩法的识别方式（`active_stage.kind` 字符串 + 专用规则文件）

| 玩法 | kind 常量 | 识别/数据来源 | 关键行 |
|---|---|---|---|
| 招财（铜钱副本） | `MoneyStageRules.KIND="money"`，`NAME="招财"`，解锁任务 `"86"`、免费次数任务 `"98"` | 表 45 `MoneyModel` 5 行；`values[5]`=入场场景（实测 287/288/289/290/291），`values[0]`=等级要求；`entry_plan()` 构造 stage，`duration()` 给倒计时，`is_unlocked()` 判任务 | `domain/money_stage_rules.gd:3-7,8,17,19,21,43,45`；入口 `main.gd:1262 _enter_money_stage`；校验 `save_validator.gd:152-157` |
| 斗神（仙魔战等 3 模式） | `GodFightRules.KIND="god_fight"`，`NAMES=["仙魔战","避敌锋芒","双鬼敲门"]` | 表 33 `BOSSmodelfubeng` 11 行（offer，`offer()` `:6`）；表 34 `BOSSfubengMap` 24 行（`values[0]`=入场场景，实测 224/227/230…，`pick_map()` `:12`）；`entry_plan()` `:22`、`valid_stage()` `:47` | `domain/god_fight_rules.gd:3-5,6,12,22,40,44,47`；入口 `main.gd:1221 _enter_god_fight`；校验 `save_validator.gd:158-159` |
| 斗神连战（BOSS Rush） | `BossRushRules.KIND="boss_rush"`，`NAMES=["斗神连战","双神连战","三神连战","四神连战","五神连战","大满贯"]`，`SCENE=239`，`ENTRY_INGOTS=50` | 固定场景 239；`room()` 按 `stage.round/mode` 用 239 场景演员动态替换（`:89-131`）；`entry_plan()` `:61`、`valid_stage()` `:173-187`（校验 mode/round/首领顺序/入场属性）；`spawn_point()` `:132` | `domain/boss_rush_rules.gd:3-7,17-25,27,61,80,89,132,173`；校验 `save_validator.gd:160-161`；arena 特判 `combat_arena.gd:402`（rush_exit）、`save_validator.gd:322` |
| 教学/序章/斗魂教学 | 无 kind，靠场景 id 常量 | `ScriptService.TRAINING_GUIDES={220:0,243:10,328:21,332:22}`、`TRAINING_EXIT_ROOMS=[222,223,330,334]`、`OPENING_SCENES=[245,246,327,331]`、`PROLOGUE_SCENES=OPENING+[221,244,329,333,222,223,330,334]`、`ENDING_SCENE=318`、`MENU_GUIDES={0:[2,7],1:[2,7],335:[2,7],336:[2,7],3:[...],2:[9],6:[12]}`、`SOUL_BATTLE_SCENE=15` | `services/script_service.gd:3-12`；消费 `main.gd:1956-1967`（training_step）、`combat_arena.gd:359-360`（prologue/ending）、`save_validator.gd:193-199` |

### 3.4 关卡 id / 塔层 / 关卡→场景映射

- **catalog 关卡**：`logic/stages.json` 的 `regions[].stages[]`（75 个），字段 `id/name/quest_id/selection/entry_scene/entry_tile/facing/reward_drop/rooms`。`StageRules.catalog_stage()` 用 `(id, quest_id)` 双键回查（`stage_rules.gd:95-101`）：

```gdscript
95 static func catalog_stage ( library : LegacyLibrary , stage : Dictionary ) -> Dictionary :
96  if not str ( stage . get ( "kind" , "" ) ) . is_empty ( ) or not stage . has_all ( [ "id" , "quest_id" ] ) : return { }
97  for region in library . read_json ( "logic/stages.json" ) . regions :
98   for entry in region . stages :
99    if int ( entry . id ) == int ( stage . id ) and int ( entry . quest_id ) == int ( stage . quest_id ) :
100     return entry
101 return { }
```

- **表 19 `fuben`（77 行）是另一套 id 空间**：`StageRules.stage_info()` 用 `library.row(19, int(stage.id)).links` 取掉落链接（`stage_rules.gd:147`），即 stage.id 同时被当作表 19 行 id 使用；两者靠 `id` 数值对齐但来源不同（catalog 75 vs 表 77），改造时需注意不要混为一谈。
- **镇妖塔**：`logic/stages.json` 顶层 `tower` 对象（`id=10, kind=2, quest_id=92, entry_scene/entry_tile/facing/return_scene/entry_cost` + `floors[27]`）。`floors[]` 字段 `floor/scene/values/complete_quests`；`StageRules.floor_number(tower, scene)` 反查层号（`:59-62`）、`tower_quest()` 判任务是否在某层完成列表（`:54-57`）。地图区 `kind=2` 直接 `_start_stage(catalog.tower)`（`main.gd:1115`）。
- **普通关卡→场景**：`stage.rooms`（场景 id 数组，`StageRules.spawn_slots` 与 `stage_info` 都遍历它，`stage_rules.gd:125/149`）+ `stage.entry_scene`/`entry_tile`/`facing`（`main.gd:1424-1426`）。
- **区域 kind 分发**（`main.gd:1103-1115`）：`kind=0` → `_show_stages(region.id, true)` 选关面板；`kind=1` → 直接 `_open_room(entry.scene, entry.tile*32, next)`；`kind=2` → 塔 `_start_stage(tower)`。
- **flags/模式字段在代码中的体现**：
  - 场景级：`scene.flags`（1/2/4，见 3.1）；
  - 关卡实例级：`active_stage.kind`（`""` 主线 / `"money"` / `"god_fight"` / `"boss_rush"` / `"tower"`）、`active_stage.spawn_options=[amount,speed]`、`active_stage.difficulty`、`active_stage.floors`（塔）、`active_stage.round/mode`（连战）；
  - 全局设置级：`state.settings.stage_options={amount,speed,difficulty}`（`stage_rules.gd:102-113`，选关面板 `main.gd:1142-1145` 写入）；
  - 剧情变量：`state.system_vars["1"]=stage.selection`（`stage_rules.gd:48`），`system_vars` 为有符号数值 map（校验 `save_validator.gd:123-124`）。

---

## 四、关卡进入流程

### 4.1 启动恢复链（`main.gd._ready`，`:123-203`）

```gdscript
126 content . profile_loading = true
128 content . load_tables ( )
130 if not profile_opened and not saves . open ( ) :
131  push_error ( saves . last_error )
132  startup_completed . emit ( )
133  return
134 if not ProfileService . prepare ( content , saves ) :
...
166 current_scene = int ( saves . state . get ( "scene_id" , 1 ) )
167 script_service . bind_scene ( current_scene )
168 var checkpoint : Dictionary = saves . state . get ( "combat" , { } )
...
172 world . load_room ( content , current_scene , saves . state , Vector2 ( saves . state . position [ 0 ] , saves . state . position [ 1 ] ) , startup_art )
173 active_stage = saves . state . get ( "active_stage" , { } )
...
182 await world . restore ( checkpoint , restore_tree )
```

切换存档/重进时走 `_apply_profile(store, keep_page)`（`main.gd:950-989`），同样是 `world.load_room(...)`（`:970`）+ `world.restore(saves.state.get("combat",{}))`（`:971`）。

### 4.2 选关→进入战斗链

1. 大地图 `_show_world_map()`（`main.gd:1078-1082`）：场景 2 打开 `LegacyWorldMap`；`region_chosen → _choose_world_region`（`:1095`、`:1103-1115`）。
2. 选关面板 `_show_stages()`（`main.gd:1116-1145`）：`picker.stage_chosen.connect(_start_stage)`（`:1140`）；面板内倍率/难度改动写 `settings.stage_options` 并立即 `saves.commit`（`:1142-1145`）。
3. `_start_stage(stage)`（`main.gd:1410-1427`）：

```gdscript
1417 var plan = StageRules . entry_plan ( content , saves . state , stage )
1418 if not plan . ok :
1419  _notice ( plan . message )
1420  return
...
1424 var id = int ( stage . entry_scene )
1425 var facing = 1 if int ( stage . facing ) == 1 else -1
1426 if await _load_challenge_room ( id , Vector2 ( stage . entry_tile [ 0 ] * 32 , stage . entry_tile [ 1 ] * 32 ) , plan . state , facing , stage ) :
1427  _notice ( str ( stage . name ) )
```

`StageRules.entry_plan()`（`stage_rules.gd:27-53`）做：前置任务 `QuestRules.stage_open`（`:28`）→ `spawn_options/difficulty` 合法性（`:30-33`）→ 应用共享倍率 `apply_options`（`:34-35`）→ 入场消耗扣费（`:37-46`）→ `QuestRules.prepare_stage_selection`（`:47`）→ 写 `next.system_vars["1"]=stage.selection`（`:48`）→ **`next.active_stage = stage.duplicate(true)`**（`:49`）→ 清 `pending_xp/settlement/revive_count`（`:50-52`）。
4. `_load_challenge_room(id, entry, prepared, facing, stage)`（`main.gd:1455-1503`）：headless 直接 `_open_room`（`:1457-1458`）；否则显示加载页，`CombatArena.room_resource_paths(content,id,state,false,true)` 预计算美术路径（`:1478`，静态函数 `combat_arena.gd:100-119+`，内部也调 `BossRushRules.room` 与 `scenes/config.json`），`content.prepare_room_resources(...)` 预载（`:1483`），最后 `_open_room(..., art)`（`:1488`）。
5. `_open_room(id, entry, prepared, facing, art)`（`main.gd:1504-1588`）核心：

```gdscript
1508 var previous_combat = world . snapshot ( )
1510 var carry_battle = prepared . is_empty ( ) and id != previous_scene and int ( world . scene . flags ) == 4 and not active_stage . is_empty ( ) and int ( saves . state . get ( "pending_transition" , { } ) . get ( "scene" , -1 ) ) == id
1511 var rush_advance = BossRushRules . active ( prepared ) and active_stage . get ( "kind" ) == BossRushRules . KIND and int ( prepared . active_stage . round ) == int ( active_stage . round ) + 1
...
1526 var next = ( saves . state if prepared . is_empty ( ) else prepared ) . duplicate ( true )
...
1535 QuestRules . enter_room ( content , next , id )
1536 _checkpoint_daily ( next )
...
1541 world . load_room ( content , id , next , entry , art )
...
1547 if carry_battle and int ( world . scene . flags ) == 4 :
1548  world . carry_hero_to_next_room ( previous_combat , mote_power )
...
1550 next . map_id = world . map_id
1551 next . position = [ world . hero . position . x , world . hero . position . y ]
1552 if id in StageRules . TOWNS :
1553  next . last_town = id
1554 next . combat = world . snapshot ( )
1555 if not saves . commit ( next ) :
1556  world . load_room ( content , previous_scene , saves . state )
1557  world . restore ( previous_combat )
...
1567 current_scene = id
1568 script_service . bind_scene ( id )
1571 active_stage = next . active_stage
```

### 4.3 传给 CombatArena 的是什么

**不是专用参数对象，而是 5 个位置参数**（`combat_arena.gd:265`）：

```gdscript
265 func load_room ( library : LegacyLibrary , id : int , state : Dictionary , entry : Vector2 = Vector2 ( -1 , -1 ) , prepared_art : Dictionary = { } ) -> void :
```

- `library`：`LegacyLibrary` 单例（`main.gd:31` `var content = LegacyLibrary.new()`）；
- `id`：场景 id（`scenes/<id>.bin`）；
- `state`：**整个存档字典**（`saves.state` 或 `plan.state`/`prepared` 副本）；arena 在 `:322` 执行 `profile = state`（profile setter 见 `:65-68`，会刷新技能链接），并从中读取：`hero`（`:308`）、`active_stage`（`:339`）、`trial_skill_ids`（`:357`）、`active_soul`（`:361`）、`settings`（经 `CombatRules.hero_stats`/装备外观）、`position`（entry 缺省时用）等；
- `entry`：出生点 `Vector2`（由 `entry_tile*32` 或转场 tile 换算，`main.gd:1426/1113/1973`）；
- `prepared_art`：预载美术字典。

`load_room()` 内部出怪初始化（`combat_arena.gd:339-372`）：

```gdscript
339 var stage : Dictionary = state . get ( "active_stage" , { } )
340 _enemy_stat_percent = StageRules . difficulty_percent ( content , stage , id )
341 _settlement_enabled = not state . has ( "trial_skill_ids" ) and SettlementRules . stage_has_room ( content , stage , id )
342 money_ticks = MoneyStageRules . duration ( content , stage ) if _settlement_enabled and stage . get ( "kind" ) == MoneyStageRules . KIND else -1
343 god_fight_ticks = GodFightRules . duration ( content , stage ) if _settlement_enabled and stage . get ( "kind" ) == GodFightRules . KIND else -1
...
363 var queued = StageRules . spawn_slots ( content , stage , scene , id )
364 _spawn_slots = queued . values ( )
365 _spawn_elapsed = 0
366 _spawned = 0
367 var options : Array = stage . get ( "spawn_options" , [ 1 , 1 ] )
368 _spawn_amount = int ( options [ 0 ] )
369 _spawn_speed = int ( options [ 1 ] )
370 _spawn_total = _spawn_slots . size ( ) * _spawn_amount
371 remaining += _spawn_total
```

场景演员遍历（`:379-404`）：类型 3=英雄出生点（`:384`）；类型 4 且 `values[14]>=0`=敌人，**若在 `queued`（动态出怪槽位）中则跳过初始生成**（`:390-391`，交给 `_advance_spawns` 按波次生成），否则立即 `_add_enemy`（`:392`）；类型 44=出口（`:397-402`）。

### 4.4 战斗内转场与退出链

- 转场数据 `pending_transition={scene,tile,facing}`：由 `ScriptService` 剧情命令写入（`services/script_service.gd:275` `next.pending_transition = transition`），`QuestRules.enter_room` 初始化/清空（`domain/quest_rules.gd:151`）。
- 消费点 `main._resume_story()`（`main.gd:1968-1999`）：取 `transition.scene`，城镇/特殊场景走结算准备（`:1975-1991`，含 `StageRules.completion_destination` 改道），目标 `flags==4` 走 `_load_challenge_room`（`:1992-1993`），否则 `_open_room`（`:1995`）。
- 清房：`world.room_cleared → _on_room_cleared`（连接 `main.gd:193`；函数 `:1613`）；出口倒计时 `_tick_stage_exit()`（`:1660`）→ `_finish_stage_exit()`（`:1686`，处理城镇返回、连战下一轮 `:1701` 附近、剧情脚本结果 `:1705` 附近）；`_return_to_town()`（`:1601`，试玩档走 `_finish_trial` `:1602-1603`）。
- 死亡/复活：`world.hero_defeated → _on_defeat`（`main.gd:192`、`:2462-2465`，先 `_save_position()` 再弹复活页）；原地复活 `_revive_in_place()`（`:2480-2507`，`world.snapshot()` `:2486` → `_position_checkpoint(result.state)` `:2488` → `saves.commit` → `world.profile=saves.state` `:2492`）；放弃复活 `_leave_defeated_room()`（`:2508-2515`，教学房重开训练或 `_return_to_town(true)`）。

---

## 五、存档结构与 save_validator 校验现状

### 5.1 磁盘格式与写入（`services/save_store.gd`）

- 目录：`SaveStore.new(ProfileCatalog.active_directory())`（`main.gd:32`），`active_directory()="user://profiles/"+active_slot_name()`（`profile_catalog.gd:56-61`，槽位名存 `active_slot.txt`，默认 `main`）。
- 双槽文件：`save_0.json` / `save_1.json`（`save_store.gd:45`、`:80`），按 `revision` 取新（`:44-49`）；写入用 `revision+1` 轮换文件名 + `.tmp` 原子写 + 写后字节比对（`:79-106`、`:114-115`）。
- 信封：`{revision:int, payload:JSON字符串, digest:sha256(payload)}`（`:83`）；读取校验摘要（`:27`）、`schema==1`（`:32`）、必备键 `["inventory","equipment","receipts","purchases","hero","coins","ingots"]`（`:34`）。
- `SCHEMA=1`（`:3`）；`fresh_state()` 定义 21 个初始键（`:11-16`）：

```gdscript
11 static func fresh_state ( ) -> Dictionary :
12  return { "schema" : SCHEMA , "hero" : 1 , "level" : 1 , "xp" : 0 , "coins" : 0 , "ingots" : 0 ,
13   "inventory" : { } , "equipment" : [ ] , "equipped" : { } , "skills" : { } , "skill_points" : 0 , "souls" : { } ,
14   "completed_stages" : [ ] , "quests" : { } , "purchases" : { } , "receipts" : { } ,
15   "unlocked_heroes" : HeroUnlockStore . ALL_HEROES . duplicate ( ) , "map_id" : 0 , "position" : [ 360 , 590 ] , "next_item_id" : 1 ,
16   "settings" : { "music" : true , "sound" : true , "frame_limit" : 60 , "auto_pickup" : false } }
```

  注意：`scene_id / active_stage / combat / pending_transition / system_vars / hero_name / revive_count / settlement / training_step` 等都**不在 fresh_state 中**，是运行时按需追加的键。
- **本地提交不做全量校验**（`:64-73`）：

```gdscript
64 func commit ( next_state : Dictionary ) -> bool :
...
71  if int ( next_state . get ( "schema" , -1 ) ) != SCHEMA or not next_state . has_all ( [ "inventory" , "equipment" , "receipts" , "purchases" , "hero" , "coins" , "ingots" ] ) :
72   last_error = "写入内容未通过校验，未提交奖励。"
73   return false
```

### 5.2 校验器总览（`services/save_validator.gd`，45.5 KB / 550 行）

- 构造：`SaveValidator.new(content)`（`save_transfer.gd:16`、`boss_rush_rules.gd:204`），持有 `library`。
- 入口 `validate(value) -> String`（`:52-203`）：**返回错误文案，空串=通过；纯函数，不修改 value，不删除未知键**。
- 版本与必备键（`:55-56`）：

```gdscript
55 if not integer ( state . get ( "schema" ) , 1 , 1 ) : return "存档版本不受支持，请使用对应版本的游戏。"
56 if not state . has_all ( SaveStore . fresh_state ( ) . keys ( ) ) : return "存档缺少必要数据。"
```

  即 schema 必须恰为 1（**无版本迁移链**），且必须包含 fresh_state 全部 21 键；但**额外未知顶层键不会被拒绝、不会被清洗**，随 JSON 原样落盘/导出。
- 校验分段（行号）：基础数值/位置 `:57-65`；奖励/签到/日常 `:66-75`；解锁英雄 `:76-78`；教学暂存 `:79-82`；背包/仓库/装备/UID `:83-108`；技能/魂/任务/购买 map 与表引用 `:109-113`；支线奖励 `:114-118`；斗魂 `:119`、技能槽 `:120-121`、序章借贷 `:122`；`system_vars/hero_info` 有符号数值 map `:123-124`；设置（前端键、帧率、`stage_options` 走 `StageRules.valid_shared_options`、`money_coins`、按键布局）`:125-132`；收据 `:133-142`；`completed_stages` 整数数组 `:143-145`；**`active_stage` 关卡实例 `:146-171`**；`script_runtime` `:172-174`；`pending_transition` `:175-177`；`pending_story` `:178-187`；`scene_playback` `:188-189`；`menu_script` `:190-191`；聚宝 `:192`；`training_step` `:193-197`；`soul_guide_step` `:198-199`；**`combat` 战斗检查点 `:200-201`**；`settlement` 结算 `:202`。
- `active_stage` 校验要点（`:146-171`）：必须是 Dictionary；非空时 `id` 整数、`name` 字符串（`:149`）；`return_scene/entry_scene` 必须是合法场景（`:150-151`）；按 `kind` 分流：money 查表 45 且场景/等级/解锁条件一致（`:152-157`）、god_fight 走 `GodFightRules.valid_stage`（`:158-159`）、boss_rush 走 `BossRushRules.valid_stage`（`:160-161`）；`entry_tile` 坐标对（`:162`）；`quest_id` 必须存在于表 20（`:163`）；`spawn_options` 走 `StageRules.valid_spawn_options`（`:164`）；`difficulty` 走 `valid_difficulty`（`:165`）；塔 `floors[]` 结构与任务引用（`:166-171`）。

### 5.3 战斗检查点 `_combat()`（`save_validator.gd:316-475`）——新出怪系统最关键的同步点

- 空检查点的准入条件（`:321-324`）：

```gdscript
321 if value . is_empty ( ) :
322  if money or god_fight or BossRushRules . active ( state ) : return "活动缺少战斗检查点。"
323  if stage . has ( "spawn_options" ) : return "关卡缺少出怪检查点。"
324  return ""
```

  即：只要 `active_stage.spawn_options` 存在（或处于三种特殊玩法），`combat` 就不允许为空。
- 基础字段：`scene` 必须等于当前 `scene_id`、`cleared` bool、`fighters` 数组、`rng_state` 为 ≤20 字符整数字符串（`:325-326`）；`daily_kills` 结构（`:327-329`）；招财/斗神/胜利计时（`:330-340`）；`level_stats` 4 元组（`:341-344`）；震屏（`:345`）；技能链接 ≤8（`:346-352`）。
- **出怪调度重算（`:353-371`）**：

```gdscript
353 var animations = { -1 : int ( library . row ( 3 , int ( state . hero ) ) . values [ 19 ] [ 0 ] ) }
354 var definitions : Array = library . read_json ( "scenes/config.json" ) . object_types
355 var boss_ids : Dictionary = { }
356 var protection_boss_ids : Dictionary = { }
357 var room : Dictionary = BossRushRules . room ( library , scene , state )
358 var slots = StageRules . spawn_slots ( library , stage , room , scene )
359 var scheduled_ids : Dictionary = { }
360 var spawn_index = 0
361 var options : Array = stage . get ( "spawn_options" , [ 1 , 1 ] )
362 var amount = int ( options [ 0 ] )
363 var speed = int ( options [ 1 ] )
364 var elapsed = 0
365 if not slots . is_empty ( ) :
366  var last_spawn = StageRules . spawn_due ( slots . size ( ) * amount - 1 , amount , speed )
367  if not integer ( value . get ( "spawn_elapsed" ) , 0 , last_spawn ) or ( value . cleared and int ( value . spawn_elapsed ) != last_spawn ) :
368   return "出怪进度无效。"
369  elapsed = int ( value . spawn_elapsed )
370 elif value . has ( "spawn_elapsed" ) :
371  return "出怪场景无效。"
```

- **演员 id 闭环（`:380-400`、`:465`）**：遍历 `room.actors`，对每个敌人演员按 `amount` 展开复制体，用 `StageRules.spawn_due()` 判断该波次是否已到点（`:383-388`），到点的动态槽位 id 记入 `scheduled_ids`，并把 `id→动画id` 放入 `animations`（`:389`）；随后逐个校验存档 `fighters`：id 必须在 `animations` 内、不得重复（`:397-399`），每匹配一个就从 `scheduled_ids` 删除（`:400`）；最后 `if not scheduled_ids.is_empty(): return "出怪检查点缺少已出现的怪物。"`（`:465`）。
- 每个 fighter 的字段校验：位置/朝向/阵营（`:401-402`）、hp/resource/age/elapsed/cursor（`:403-404`）、死亡计时（`:405-406`）、状态 bool（`:407-408`）、boss 击杀（`:411-414`）、浮空/位移/保护/控制/帧扩展/拾取/携带掉落/血球/魂掉落（`:415-444`）、大脑状态与 context（`:445`）、冷却/攻击组/技能（`:446-460`）、动作与帧合法性（`:461-463`）；另有 `soul/projectiles/shadows/ground_drops` 子校验（`:466-474`）。
- **对新系统的含义**：校验器不拒绝未知键，但它**按现有出怪模型重建"应存在的 fighter id 与 spawn_elapsed 范围"**。若新出怪数据改变了槽位来源、复制体 id 规则、波次公式或 `spawn_elapsed` 语义，旧校验会直接拒绝导入/导出（本地游玩不经过它，但跨档传输会）。

### 5.4 战斗快照的写入与恢复（`presentation/combat_arena.gd`）

- 写：`snapshot(excluded_drops=[], hero_hp=-1)`（`:1722-1788`）产出 `{scene, cleared, fighters[], rng_state, daily_kills?, spawn_elapsed?, soul?, money_ticks?, god_fight_ticks?, victory_ticks?, level_stats?, camera_shake?, projectiles?, shadows?, ground_drops?, skill_links?}`；其中 `spawn_elapsed` 仅在 `_spawn_total>0` 时写入（`:1762`）。
- 落盘路径：`main._position_checkpoint()`（`main.gd:996-1004`）把 `world.snapshot()` 整体赋给 `next_state.combat`（`:1003`），并写 `map_id/scene_id/position/active_stage/pending_xp`；`_checkpoint_daily()`（`:1005-1012`）复制 combat 字典后仅覆盖 `scene/daily_kills`，**保留其他键**。调用方：`_save_position()`（`:992-995`，暂停/失焦 `:2544`）、`_open_room`（`:1554`）、复活（`:2488`）、序章完成（`:1856/1892`）等。
- 读：`restore(saved, tree=null)`（`combat_arena.gd:1789-1906`）：场景不符直接返回（`:1790-1791`）；先按 `spawn_elapsed` 补生成到点怪物（`:1795-1802`，同样用 `StageRules.spawn_due`），再按 id 匹配恢复每个 fighter（`:1804-1877`），恢复 cleared/rng/统计/震屏/弹体/残影/掉落/技能链接（`:1882-1906`）。

### 5.5 导入/导出与迁移（`services/save_transfer.gd`、`profile_service.gd`）

- 传输文件格式：`FORMAT="dsxy-offline-save"`（`:3`）；明文信封 `version=1`（`:4`）、加密信封 `version=2`（`:5`，魔数 `DSXYSAV2`，AES-256-CBC + HMAC-SHA256，密钥硬编码 `:12`）；32 MB 上限（`:6`）。
- `inspect(path)`（`:19-49`）：解密/解析 → 校验 format/version/digest → **`validator.validate(parser.data)`（`:46`）**，失败返回中文原因。
- `write(path,state)`（`:90-121`）：**先 `validator.validate(state)`（`:91`）**，通过后 JSON 序列化、加密、`.tmp` 原子写、写后 `inspect()` 回读校验（`:108`）、`.previous` 备份轮换（`:111-120`）。
- `write_profile(path,store,profile)`（`:122-130`）：导出前 `erase(SharedWarehouse.COMMIT_KEY)`，合并公用仓库快照为 `BACKUP_KEY`（`:124-129`）。
- `import_confirmed(store,candidate,expected_revision)`（`:131-156`）：revision 乐观锁（`:132`）→ **`validator.validate(candidate)`（`:133`）** → `HeroUnlockStore.preserve_before_replacing`（`:135`）→ 仓库合并（`:139-145`）→ **`ProfileService.complete(library, prepared)`（`:146`）** → 旧档备份 `before_import.sav`（`:147-151`）→ 仓库提交或 `store.commit(prepared)`（`:152-155`）。
- 迁移：`ProfileService.prepare()`（`profile_service.gd:31-33`，启动时 `main.gd:134` 调用）复制 state 后调 `complete()`，有变更才 commit；`complete()`（`:34-58`）**只做两件事**：① 首次进入补发序章装备并置 `intro_received=true`（`:36-53`）；② 装备实例补全（`EquipmentRules.complete_instance`，`:54-57`）。**没有 schema 版本升级链**——schema≠1 直接被 `SaveStore._read_slot`（`:32`）与 validator（`:55`）拒绝。
- 试玩存档：`TrialSaveStore extends SaveStore`（`services/trial_save_store.gd:1-10`），目录 `memory://trial`，`state` 为内存字典，`open()` 不读盘、`commit()` 只更新内存与 revision；试玩入口 `ProfileService.trial()`（`profile_service.gd:12-30`，由 `main.gd:920` 调用），其 state 带 `trial_skill_ids`，validator 在 `save_validator.gd:59` 明确拒绝该字段导入正式档。
- 账号级旁路文件（与战斗字段无关，改造时勿混淆）：
  - `HeroUnlockStore`：`user://profiles/hero_unlocks_0.json|1.json`，独立信封 + `format="dsxy-hero-unlocks" version=1`（`hero_unlock_store.gd:26,46,88-94`），导入前 `preserve_before_replacing` 保护（`:78-82`）；
  - `SharedWarehouse`：每槽位公用仓库文件，校验 `shared_warehouse.gd:29-39`、记录信封 `:126`；
  - 槽位设置 `slots.json`（`profile_catalog.gd:41-46`）、前端偏好 `frontend_settings.cfg`（`:62-69`）。

### 5.6 新增战斗状态字段的同步清单（结论）

若新出怪系统要在存档里新增/修改战斗状态字段，需要同步的位置：

1. **写**：`combat_arena.gd:1722-1788 snapshot()` 增加键；`main.gd:996-1004 _position_checkpoint()` 整体透传（无需改 main 即可落盘）；若字段需要在切房时保留，确认 `_checkpoint_daily()`（`main.gd:1005-1012`）的复制逻辑不丢键（它是 duplicate 后覆盖两个键，其他键保留）。
2. **读**：`combat_arena.gd:1789-1906 restore()` 增加恢复；启动 `main.gd:168-182` 与切档 `main.gd:970-971` 自动传入，无需改调用方。
3. **校验（必改）**：`save_validator.gd:316-475 _combat()` 增加对应校验；若改变出怪调度/ id 规则，必须同步重写 `:353-392` 的重建逻辑与 `:465` 闭环，否则导入/导出（`save_transfer.gd:46/91/133`）被拒。
4. **迁移/默认值**：schema 仍为 1、无迁移框架；旧档缺键时读取侧必须用 `.get(默认值)`（现有代码普遍如此）；若新字段为必填且旧档没有，需在 `ProfileService.complete()`（`profile_service.gd:34-58`）补默认值，否则旧档导入会被 validator 拒。
5. **导入导出**：`save_transfer.gd` 三处 validate 自动覆盖；payload 是整个 state 的 JSON 透传，新字段无需改序列化代码，但必须过 validator；`write_profile`/`import_confirmed` 的仓库备份逻辑与战斗字段无关。
6. **试玩**：`TrialSaveStore` 内存档同样走 snapshot/restore，无需额外存储；但试玩 state 含 `trial_skill_ids`，不能导入正式档（`save_validator.gd:59`）。
7. **本地存档**：`SaveStore.commit()` 不跑 validator，本地写入不会因新字段被拦；但要注意 `:71` 的 schema/必备键检查仍在。

---

## 六、资源打包 / CI 流程

### 6.1 `ci/materialize.gd` 的真实职责（不是 .bin 编译器）

`ci/materialize.gd`（26,341 B，与 `04_工具/tool_materialize.gd` 同尺寸副本）头部注释（`:1-10`）明确：

```gdscript
1 extends SceneTree
2 # ============================================================================
3 # tool_materialize.gd  --  rebuild original asset SOURCE files from the
4 # imported artifacts (*.ctex / *.fontdata / *.mp3str / *.sample / *.oggvorbisstr)
5 # so that the project can be re-imported and re-exported to APK.
6 #
7 #   godot --headless --path <proj> --script res://tool_materialize.gd
8 #
9 # Never touches .gd logic. Never overwrites an existing source file.
10 # ============================================================================
```

- 入口 `_initialize()`（`:40-43`）→ `_run()`（`:57-81`）：递归扫描 `res://` 下所有 `.import` stub（`_scan()` `:90-109`，跳过 `.godot` 与 `_mat_backup*`），解析 `[remap] importer/type/path` 与 `[deps] source_file`（`_parse_stub()` `:111-142`），去重后逐个 `_materialize()`（`:145-170`）。
- 分发（`:156-170`）：`texture`→`_do_texture`（PNG/WebP/SVG，`:176/212`）、`font_data_dynamic`→`_do_font_dynamic`（TTF，`:293`）、`font_data_bmfont`→`_do_font_bmfont`（`:314`）、`mp3/wav/oggvorbisstr`→音频还原（`:408/427/613`，含 QOA 解码表 `:12-29`）。
- **它完全不读取、不生成、不校验 `assets/compiled/*.bin`**；`01_源代码/ci/` 目录下也只有这一个文件（+`.uid`）。

### 6.2 .bin 从哪来：包内无编译器

- 全交付包 grep `1146312793 / YXSD / var_to_bytes / store_32`：**没有任何写入端**；`04_工具/scripts/yxbin.py` 是只读解析器（`04_工具/工具说明.md:22-27`："yxbin.py —— YXSD 数据表解析器：`assets/compiled/*.bin` 是游戏自定义表格式：`YXSD` 魔数 + u32 版本 + u64 长度 + Godot Variant 序列化"）。
- 现有 `.bin` 源自原版 APK 解包：`03_游戏资源/assets/` 即 APK 的 `assets/` 目录（含 `assets.sparsepck`、`project.binary`、`_cl_`、`content|domain|presentation|services` 下 6 个 `.gdc`+`.remap` 编译脚本）；`04_工具/scripts/build_project.py` 把 APK 解包的 `assets/` 复制进 `build/dsxy`（`:12-21`，跳过 `.gdc/.gd.remap/.tscn.remap/project.binary/_cl_/assets.sparsepck`），再覆盖反编译 `.gd`（`:24-33`），并把旧反编译版里的 `use_compiled` 平台判断补丁为 `true`（`:35-42`；当前 `01_源代码` 已直接硬编码 `true`，该补丁针对旧版），最后生成 `project.godot`（`:44-85`，无 `[autoload]` 段）与 3 个场景（`:87-95`）。
- 因此**新数据进入游戏的两条路径**：
  - **路径 A（推荐，与现网一致）**：按 YXSD v2 容器生成 `.bin`，放到 `assets/compiled/<逻辑相对路径>.bin`（例如新表 `logic/spawn_226.json` → `assets/compiled/logic/spawn_226.bin`），`read_json("logic/spawn_226.json")` 零改动可读。容器写法：`u32 LE 1146312793` + `u32 LE 2` + `u64 LE 原始 JSON 字节数` + `var_to_bytes(数据)`（Godot 4.7.2 Variant 编码；Python 侧需自行实现等价编码或用 Godot headless 生成）。**包内没有现成生成器，需新建工具并保证与引擎编码一致。**
  - **路径 B（仅调试/兜底）**：把 JSON 放到 `res://assets/legacy/<相对路径>.json` 并把 `legacy_library.gd:31` 改为 `false`（走 `:308-311` 的 `JSON.parse_string`）。但 `build/dsxy/assets/legacy` 现无 logic/scenes JSON，CI 与导出均以 compiled 为准，不适合作为交付形态。

### 6.3 清单/哈希/索引同步要求

- compiled 目录**没有任何清单、哈希或索引文件**（实测无隐藏/非 bin 文件），`read_json` 按路径直读 + 内存缓存，因此**新增 `.bin` 不需要更新任何 manifest**；但要注意：
  1. 文件名必须与 `read_json` 的逻辑名严格对应（`.json`→`.bin` 映射，`legacy_library.gd:292`）；
  2. 若新表需要在启动时加载，需在 `load_tables()`（`:323-326`）或对应业务函数里显式 `read_json`（现有 `tables.json` 只在启动加载一次，`logic/stages.json`、`scenes/*.json` 等均为按需读取并缓存）；
  3. 导出配置：iOS preset 显式 `include_filter="*.bin"`（`export_presets.cfg:50-51`，`export_filter="all_resources"`）；Android preset 为 `export_filter="all_resources"` + `include_filter=""`（`export_presets.cfg:9-10`），**未显式包含 `*.bin`**，是否随 all_resources 进包未实测（见第八节）。

### 6.4 CI 流水线（`build/dsxy/.github/workflows/ios.yml`）

- 触发：手动 `workflow_dispatch`（`assets_tag` 默认 `assets-v0.13`、`skip_import`）或 push main（`:3-15`）；macOS runner + Godot 4.7.2（`:24-27,47-69`）。
- 步骤：
  1. `:71-87` 从 Release 下载 12 个 `apk-part-*` 分片，拼接为 `dsxy.apk`，校验 SHA256 与 zip 完整性，解出 `assets/*`；
  2. `:89-107` 组装工程：APK `assets/` 复制到 `$GAME`，删除 `*.gdc/*.gd.remap/*.tscn.remap` 与 `project.binary/assets.sparsepck/_cl_`（`:96-99`），再把仓库源码 rsync 覆盖（排除 `.git/.github/build/ci-logs`，`:100-101`），复制 `ci/materialize.gd`（`:102-103`），断言 `.gd` 数 ≥141（`:105`）；
  3. `:109-115` 运行 `ci/materialize.gd` 还原媒体源文件（可跳过）；
  4. `:117-125` 清 `.godot/imported、uid_cache.bin、global_script_class_cache.cfg` 后 `--import` 重新导入；
  5. `:127-137` `--export-release "iOS"` 生成 Xcode 工程；
  6. `:139-163` xcodebuild 无签名编译 + 打 `DSWS-unsigned.ipa`；
  7. `:165-176` 上传 Release。
- 含义：**新 `.bin` 若只放进仓库 `assets/compiled/`，rsync 会覆盖进 `$GAME`（`:100-101`），但 APK 分片里的旧 `assets/compiled` 已先复制，同名文件会被仓库版本覆盖、新增文件会保留**；若新数据只存在于 APK 分片 Release 而仓库没有，则需重新发布分片。CI 不做 `.bin` 编译/校验，只做媒体还原与 Godot 导入。

### 6.5 可运行工程 `build/dsxy` 与源码工程差异（核对结论）

- `build/dsxy/project.godot`（43 行）由 `build_project.py:45-84` 模板生成：`config/name="斗神西游之日月同辉"`、`run/main_scene="res://presentation/startup/intro.tscn"`、`custom_user_dir_name="DSXYOffline"`、**无 `[autoload]` 段**；而 `01_源代码/project.godot:24-26` 有 `StartupDiagnostics="*res://diagnostics/startup_diagnostics.gd"`（该 autoload 脚本不涉及存档/读表，grep 无 save 引用）。
- `build/dsxy/main.tscn` 与 `01_源代码/main.tscn` 均指向 `res://presentation/offline_application.gd`（`OfflineApplication`，存档槽位选择 + 启动 `main` 场景的外壳；`offline_application.gd:32-33` 自建 `LegacyLibrary` 与 `SaveStore`）。
- 9 个关键 `.gd`（legacy_library/stage_rules/save_validator/save_store/save_transfer/trial_save_store/main/combat_arena）与 `01_源代码` SHA256 **全部一致**；`ci/materialize.gd` 不一致（build 内为旧副本，另有 `tool_materialize.gd` 等探测脚本），不影响读表/存档结论。
- `build/dsxy/.godot/` 含 `global_script_class_cache.cfg、imported、exported、uid_cache.bin`（已导入缓存），可直接用 `04_工具/Godot-4.7.2-win64/Godot_v4.7.2-stable_win64.exe` 打开运行（工具说明 `04_工具/工具说明.md:64-70` 提示：先放好 assets 再用编辑器打开，避免缺源文件导致 `.import` 被清）。

---

## 七、接入接触点清单（文件:行 | 函数 | 签名 | 作用 | 调用方）

### 7.1 读表 / 资源

| 文件:行 | 函数/位置 | 签名 | 作用 | 调用方 |
|---|---|---|---|---|
| `content/legacy_library.gd:11-12` | 常量 | `ROOT/COMPILED_ROOT` | 两套资源根路径 | 全库 |
| `content/legacy_library.gd:31` | 变量 | `use_compiled: bool=true` | compiled/JSON 开关（硬编码） | `read_json:292` |
| `content/legacy_library.gd:289-322` | `read_json` | `func read_json(relative: String) -> Variant` | 唯一读表入口；`.json`→`compiled/*.bin`；YXSD 头校验 + `bytes_to_var`；缺表 push_error+null | 全源码（`load_tables:324`、`stage_rules`、`combat_arena`、`main`、`save_validator` 等） |
| `content/legacy_library.gd:323-326` | `load_tables` | `func load_tables() -> void` | 启动加载 `tables.json` 并扩展表 1/2 | `main.gd:128`、`offline_application.gd` |
| `content/legacy_library.gd:327-328` | `row` | `func row(table_id:int, row_id:int) -> Dictionary` | 按表/行取记录 | 全源码 |
| `content/legacy_library.gd:329-336` | `ai_machine` | `func ai_machine(id:int) -> Dictionary` | AI 机：`logic/ai.json` 索引或 `logic/ai/<id>.json` | `stage_rules.gd:116`、`combat_arena.gd:348` |
| `content/legacy_library.gd:201-205` | `map_art` | `func map_art() -> Dictionary` | 地图美术清单，缺文件容错返回 `{}` | `room_art_path:206-208` |
| `content/legacy_library.gd:551-577` | `release_scene_cache` | `func release_scene_cache(keep:Dictionary={}) -> void` | 切场景清 `_json` 缓存（保留 logic/tables/config 与当前场景） | 场景切换流程 |
| `ci/materialize.gd:57-81` | `_run` | `func _run() -> void` | 媒体源文件还原主流程（不碰 bin） | `_initialize:40-43` |
| `ci/materialize.gd:145-170` | `_materialize` | `func _materialize(e:Dictionary) -> void` | 按 importer 类型分发还原 | `_run:76` |
| `export_presets.cfg:9-10` | Android preset | `export_filter="all_resources"; include_filter=""` | Android 导出配置（未显式含 bin） | Godot 导出 |
| `export_presets.cfg:50-51` | iOS preset | `export_filter="all_resources"; include_filter="*.bin"` | iOS 显式打包所有 bin | CI `ios.yml:132` |
| `.github/workflows/ios.yml:89-125` | 组装/还原/导入 | — | APK 分片→assets→rsync 源码→materialize→import | GitHub Actions |
| `04_工具/scripts/build_project.py:12-42` | 组装脚本 | — | APK assets + 反编译 gd 组装 build/dsxy，补丁 use_compiled | 本地逆向重建 |

### 7.2 场景 / 关卡 / 出怪规则

| 文件:行 | 函数/常量 | 签名 | 作用 | 调用方 |
|---|---|---|---|---|
| `domain/stage_rules.gd:3` | `TOWNS` | `const [3,5,6,7,8,144]` | 主线城镇 id | `completion_destination:13`、`main.gd:1975/1533/1552` |
| `domain/stage_rules.gd:4` | `TOWN_HANDOFF_QUESTS` | `const {14:61,...}` | 城镇交接任务映射 | `completion_destination:24` |
| `domain/stage_rules.gd:5-11` | 出怪常量 | `SPAWN_AMOUNTS/SPAWN_SPEEDS/WAVE_TICKS/SPAWNS_PER_TICK/FIRST_EXTRA_ENEMY_ID` | 倍率档、波次节拍、复制体 id 基数 | 校验器/arena/UI |
| `domain/stage_rules.gd:12-26` | `completion_destination` | `static func (state,stage,scene,original)->int` | 通关后场景改道（11/23/17/318/城镇） | `main.gd:1987` |
| `domain/stage_rules.gd:27-53` | `entry_plan` | `static func (library,state,stage)->Dictionary` | 关卡入场计划：校验/扣费/写 system_vars 与 active_stage | `main.gd:1417` |
| `domain/stage_rules.gd:54-62` | `tower_quest/floor_number` | `(tower,quest)->bool` / `(tower,scene)->int` | 塔层任务/层号反查 | 塔流程 |
| `domain/stage_rules.gd:64-73` | `quest_stage` | `static func (library,state,quest)->Dictionary` | 按任务找 catalog 关卡 | 任务追踪 |
| `domain/stage_rules.gd:77-85` | `valid_spawn_options` | `static func (library,stage)->bool` | 校验 `[amount,speed]` 与 catalog 存在性 | `entry_plan:30`、`save_validator.gd:164` |
| `domain/stage_rules.gd:86-94` | `valid_difficulty/difficulty_percent` | `(library,stage)->bool` / `(library,stage,scene)->int` | 难度合法性与血量倍率 | `entry_plan:32`、`combat_arena.gd:340`、validator `:165` |
| `domain/stage_rules.gd:95-101` | `catalog_stage` | `static func (library,stage)->Dictionary` | `(id,quest_id)` 回查 logic/stages.json | 多个规则函数 |
| `domain/stage_rules.gd:102-113` | `valid_shared_options/shared_options/apply_options` | — | 全局共享倍率读写与应用 | `entry_plan:34-35`、`main.gd:1142`、validator `:129` |
| `domain/stage_rules.gd:114-120` | `enemy_machine/boss_actor/regular_enemy` | — | 敌人 AI 机/ boss/普通怪判定 | `spawn_slots:132`、`stage_info:156` |
| `domain/stage_rules.gd:121-134` | **`spawn_slots`** | `static func (library,stage,room,scene)->Dictionary` | 从场景演员筛动态出怪槽位（id→actor） | `combat_arena.gd:363`、`save_validator.gd:358` |
| `domain/stage_rules.gd:135-140` | `spawn_id/spawn_source_id/spawn_due` | `(source,copy)->int` / `(editor_id)->int` / `(index,amount,speed)->int` | 复制体 id 编码/解码、波次到点 tick 公式 | `combat_arena.gd:552/1798`、validator `:366/386` |
| `domain/stage_rules.gd:141-177` | `stage_info` | `static func (library,stage,role)->Dictionary` | 选关预览：敌人/掉落聚合 | 选关面板 `legacy_stage_info.gd` |
| `domain/money_stage_rules.gd:3-45` | 招财规则 | `KIND/NAME/UNLOCK/FREE_ENTRIES`、`selected_row/is_unlocked/free_entries/entry_plan/duration/drop_checkpoint_limit` | 招财关卡（表 45，场景 287-291） | `main.gd:1262`、arena `:342`、validator `:152-157/330-332/473` |
| `domain/god_fight_rules.gd:3-47` | 斗神规则 | `KIND/NAMES`、`offer/pick_map/entry_plan/has_room/duration/valid_stage` | 斗神三模式（表 33/34，场景 224+） | `main.gd:1221`、arena `:343`、validator `:158-159/334-338` |
| `domain/boss_rush_rules.gd:3-187` | 连战规则 | `KIND/SCENE=239/NAMES`、`room/entry_plan/valid_stage/spawn_point/active/final_round` 等 | 斗神连战（固定场景 239，按 round 换演员） | `main.gd:1511`、arena `:306/402`、validator `:160-161/322/357` |
| `services/script_service.gd:3-12` | 场景常量 | `TRAINING_GUIDES/TRAINING_EXIT_ROOMS/OPENING_SCENES/PROLOGUE_SCENES/ENDING_SCENE/MENU_GUIDES/SOUL_BATTLE_SCENE` | 教学/序章/结局/斗魂场景 id 表 | `main.gd:1962`、arena `:359-360`、validator `:194/198` |
| `services/script_service.gd:275` | 转场写入 | `next.pending_transition = transition` | 剧情命令写转场目标 | 剧情脚本执行 |
| `domain/quest_rules.gd:151` | 转场初始化 | `next.pending_transition={}` | 进入房间时清空转场 | `QuestRules.enter_room`（`main.gd:1535`） |

### 7.3 关卡进入 / 战斗运行时

| 文件:行 | 函数 | 签名 | 作用 | 调用方 |
|---|---|---|---|---|
| `presentation/main.gd:31-36` | 节点/服务变量 | `content/saves/world` | `LegacyLibrary`、`SaveStore(active_directory())`、`CombatArena` | 全 main |
| `presentation/main.gd:123-203` | `_ready` | `func _ready() -> void` | 启动：load_tables→open→prepare→load_room→restore | 场景启动 |
| `presentation/main.gd:950-989` | `_apply_profile` | `func _apply_profile(store:SaveStore, keep_page:bool) -> void` | 切档后重载房间与战斗快照 | 存档页 `profile_imported` 等 |
| `presentation/main.gd:992-1012` | `_save_position/_position_checkpoint/_checkpoint_daily` | 见左 | 战斗快照落盘前的状态组装（combat 整体赋值在 `:1003`） | 暂停/失焦/转场/复活 |
| `presentation/main.gd:1078-1115` | `_show_world_map/_choose_world_region` | `( )` / `(region:Dictionary)` | 大地图与 region kind 0/1/2 分发 | 地图 UI |
| `presentation/main.gd:1116-1145` | `_show_stages` | `func _show_stages(region_id:int=-1, from_map:bool=false) -> LegacyStagePicker` | 选关面板；`stage_chosen→_start_stage`（`:1140`）；倍率设置落盘 | 地图/任务追踪 |
| `presentation/main.gd:1221-1260` | `_enter_god_fight` | `func _enter_god_fight(mode:int, page:LegacyGodFight) -> void` | 斗神入口：`GodFightRules.entry_plan`→`_load_challenge_room` | 斗神页 |
| `presentation/main.gd:1262-1280` | `_enter_money_stage` | `func _enter_money_stage() -> void` | 招财入口：`MoneyStageRules.entry_plan`→`_load_challenge_room` | 招财页 |
| `presentation/main.gd:1410-1427` | `_start_stage` | `func _start_stage(stage:Dictionary) -> void` | 普通/塔关卡入口：entry_plan→_load_challenge_room | picker 信号 `:1140`、任务追踪 `:2443` |
| `presentation/main.gd:1455-1503` | `_load_challenge_room` | `func _load_challenge_room(id:int, entry:Vector2, prepared:Dictionary, facing:int, stage:Dictionary) -> bool` | 加载页 + 美术预载 + `_open_room` | `_start_stage:1426`、转场 `:1993` |
| `presentation/main.gd:1504-1588` | `_open_room` | `func _open_room(id:int, entry:Vector2=Vector2(-1,-1), prepared:Dictionary={}, facing:int=0, art:Dictionary={}) -> bool` | 房间切换总装：快照/转场/load_room/继承/快照/commit | 全场景切换 |
| `presentation/main.gd:1601-1611` | `_return_to_town` | `func _return_to_town(from_defeat:bool=false, from_portal:bool=false) -> void` | 回城（试玩走 `_finish_trial`） | 出口/死亡/地图关闭 |
| `presentation/main.gd:1613-1659` | `_on_room_cleared` | `func _on_room_cleared() -> void` | 清房信号处理（结算/出口） | `world.room_cleared` 连接 `:193` |
| `presentation/main.gd:1660-1720` | `_tick_stage_exit/_finish_stage_exit` | `( )` / `(scene:int, portal:Dictionary, selected:Dictionary)` | 出口倒计时与离房结算（连战下一轮/剧情） | 物理帧 |
| `presentation/main.gd:1907-1999` | `_resume_story` | `func _resume_story() -> void` | 剧情/教学/转场消费（`pending_transition` 在 `:1968-1999`） | 多处 call_deferred |
| `presentation/main.gd:2462-2515` | `_on_defeat/_revive_in_place/_leave_defeated_room` | 见左 | 死亡存档、原地复活、放弃复活 | `hero_defeated` 信号 `:192` |
| `presentation/combat_arena.gd:100-119` | `room_resource_paths` | `static func (library,id,state,restore_checkpoint:bool,full_battle:bool=false) -> Dictionary` | 预计算房间所需美术路径 | `main.gd:1478` |
| `presentation/combat_arena.gd:265-436` | `load_room` | `func load_room(library,id,state,entry=Vector2(-1,-1),prepared_art={}) -> void` | 房间装载：`profile=state`(`:322`)、出怪初始化(`:363-372`)、演员生成(`:379-404`) | `main.gd:172/970/1541/1556` |
| `presentation/combat_arena.gd:501-544` | `_add_enemy` | `func _add_enemy(actor:Dictionary, definition:Array, copy:int=0, restoring:bool=false) -> CombatFighter` | 按演员生成敌人（含复制体 id） | `_advance_spawns:552`、`load_room:392`、`_respawn_money_wave:631` |
| `presentation/combat_arena.gd:545-553` | `_advance_spawns` | `func _advance_spawns(elapsed:int, limit:int=-1, restoring:bool=false) -> void` | 按 `spawn_due` 波次补怪 | `tick:659`、`restore:1799` |
| `presentation/combat_arena.gd:618-632` | `_respawn_money_wave` | `func _respawn_money_wave() -> void` | 招财模式清场后重刷一波 | `tick:733` |
| `presentation/combat_arena.gd:634-738` | `tick` | `func tick(direction:Vector2, opening_profile:Variant=null, trace_dense:bool=false) -> void` | 战斗主 tick；`:658-661` 驱动出怪，`:728-733` 清房/招财重刷 | main 物理帧 |
| `presentation/combat_arena.gd:1707-1721` | `carry_hero_to_next_room` | `func carry_hero_to_next_room(previous:Dictionary, mote_power:int) -> void` | 跨房继承英雄状态/灵球 | `main.gd:1548` |
| `presentation/combat_arena.gd:1722-1788` | `snapshot` | `func snapshot(excluded_drops:Array=[], hero_hp:int=-1) -> Dictionary` | 战斗检查点序列化（含 spawn_elapsed `:1762`） | `main.gd:1003/1508/1554/2486` |
| `presentation/combat_arena.gd:1789-1906` | `restore` | `func restore(saved:Dictionary, tree:SceneTree=null) -> void` | 战斗检查点恢复（含补怪 `:1795-1802`） | `main.gd:182/971/1557` |

### 7.4 存档 / 校验 / 传输

| 文件:行 | 函数 | 签名 | 作用 | 调用方 |
|---|---|---|---|---|
| `services/save_store.gd:3` | `SCHEMA` | `const=1` | 存档版本号（硬校验） | `_read_slot:32`、`commit:71`、validator `:55` |
| `services/save_store.gd:11-16` | `fresh_state` | `static func -> Dictionary` | 新档 21 键默认值 | `open:58`、validator `:56`、`profile_service:4` |
| `services/save_store.gd:17-36` | `_read_slot` | `func _read_slot(path:String) -> Dictionary` | 读单槽：信封/摘要/schema/必备键 | `open:47` |
| `services/save_store.gd:37-63` | `open` | `func open(create_if_missing:bool=true) -> bool` | 双槽取新；空则建 fresh_state 并 commit | `main.gd:130`、`offline_application` |
| `services/save_store.gd:64-113` | `commit` | `func commit(next_state:Dictionary) -> bool` | 双槽轮换原子写（仅 schema+7 键校验） | 全游戏 |
| `services/trial_save_store.gd:3-10` | `_init/open/commit` | 见左 | 内存试玩档（`memory://trial`） | `main.gd:920` 附近 |
| `services/save_validator.gd:52-203` | `validate` | `func validate(value:Variant) -> String` | 全量校验，返回错误文案（空=通过），不清洗 | `save_transfer:46/91/133`、`boss_rush_rules:204` |
| `services/save_validator.gd:146-171` | active_stage 校验 | （validate 内联） | 关卡实例/特殊玩法/倍率/塔校验 | validate |
| `services/save_validator.gd:316-475` | **`_combat`** | `func _combat(value:Variant, scene:int, state:Dictionary) -> String` | 战斗检查点 + 出怪闭环校验 | `validate:200` |
| `services/save_transfer.gd:19-49` | `inspect` | `func inspect(path:String) -> Dictionary` | 导入预检（解密+validate `:46`） | `legacy_save_page.gd:358` |
| `services/save_transfer.gd:90-121` | `write` | `func write(path:String, state:Dictionary) -> Dictionary` | 导出加密写（validate `:91`，写后回读） | `write_profile:130` |
| `services/save_transfer.gd:122-130` | `write_profile` | `func write_profile(path,store,profile) -> Dictionary` | 导出带仓库快照 | `legacy_save_page.gd:208/237/277`、导入备份 `:150` |
| `services/save_transfer.gd:131-156` | `import_confirmed` | `func import_confirmed(store,candidate,expected_revision) -> Dictionary` | 导入：validate `:133`→仓库合并→complete→commit | `legacy_save_page.gd:384` |
| `services/profile_service.gd:12-30` | `trial` | `static func (library,hero)->Dictionary` | 试玩档构造（带 trial_skill_ids） | `main.gd:920`、`offline_application.gd:191` |
| `services/profile_service.gd:31-33` | `prepare` | `static func (library,store)->bool` | 启动迁移入口（complete 后 commit） | `main.gd:134` |
| `services/profile_service.gd:34-58` | `complete` | `static func (library,next)->bool` | 唯一迁移点：序章奖励 + 装备实例补全 | `prepare:33`、`save_transfer:146`、`legacy_save_page.gd:427` |
| `services/hero_unlock_store.gd:40-107` | 账号解锁存储 | `open/merge_profile/preserve_before_replacing/_commit` | 独立账号文件 `hero_unlocks_0/1.json` | `save_transfer:135`、存档页 |
| `services/shared_warehouse.gd:29-39,126` | 公用仓库 | `valid_snapshot/...` | 跨槽位仓库快照校验/记录 | `save_transfer:125/139`、validator `:85` |
| `presentation/legacy_save_page.gd:204-226` | `_export/_import` | `func _export()/_import()` | 存档页导出/导入入口 | 存档 UI |
| `presentation/legacy_save_page.gd:357-389` | `_inspect_import/_confirm_import` | 见左 | 预检确认与导入提交 | 存档页 |

---

## 八、未确认点 / 读不通的地方

1. **`animations/` 126 个 `.bin` 未被手写探针完整解码**：探针在变体类型号 51 等处抛出 `bad variant`（`animations/100.bin` 等），但全部文件头魔数/版本合法，且 `build/dsxy` 工程可运行、`combat_arena` 正常 `content.animation(id)` 读取（`combat_arena.gd:578` 等），判断为探针解码器未覆盖 Godot 4.7 新变体类型（或资源内嵌对象），**不是文件损坏**。如需 100% 确认，可用 `04_工具/Godot-4.7.2-win64/Godot_v4.7.2-stable_win64_console.exe --headless --path build/dsxy --script <探针>` 走引擎 `bytes_to_var` 复核（本次按"只读、必要时才用 headless"原则未执行）。
2. **Android 导出是否真的包含 `*.bin` 未实测**：`export_presets.cfg:9-10` Android 为 `all_resources` + 空 `include_filter`，而 iOS 在 `:51` 显式 `include_filter="*.bin"`。Godot 4 对非资源文件（`.bin` 无导入器）在 `all_resources` 下的打包行为需以实际 APK 为准；原版 APK 内确实存在 `assets/assets/compiled/`（`03_游戏资源/assets/assets/compiled` 即解包所得），但那是原版构建管线产物，重建工程的 Android preset 是否等价未验证。
3. **YXSD v2 写入端不在交付包内**：全包无 `var_to_bytes`/魔数写入代码，`yxbin.py` 仅解析；新数据 `.bin` 的生成器需自建，且必须与 Godot 4.7.2 的 `bytes_to_var` 默认 Variant 编码严格一致（注意 Godot 4 变体编码含 64 位标志位 `0x10000`、字符串对齐 4 字节等细节，`yxbin.py` 可作解码参照但不能直接当编码器）。
4. **`03_游戏资源/assets/assets.sparsepck`（363 KB）、`project.binary`、`_cl_` 的角色未深挖**：CI 组装时明确删除这三个文件（`ios.yml:99`），运行时 `res://` 数据来自松散的 `assets/` 目录（含 `compiled/`、`legacy/` 等）；推测 `assets.sparsepck` 是原版脚本/资源分包，不影响本次读表结论，但未做二进制级确认。
5. **`ci/materialize.gd` 源码与 build 副本不一致**：`01_源代码/ci/materialize.gd` 与 `build/dsxy/ci/materialize.gd` SHA256 不同（build 内另有 `tool_materialize.gd`），未逐行 diff；两者职责（媒体还原）一致，不影响读表/存档分析。
6. **表 18 `scene`（旧场景表）无代码引用**：grep `row(18,...)`/`tables[18]` 0 命中；现行场景完全由 `scenes/<id>.bin` 承载。该表是否仅为历史遗留未确认。
7. **`logic/stages.bin` 中 `regions[].entry` 与 `stage.entry_scene` 的优先级**：`kind=1` 区域直接用 `region.entry.scene/tile/facing`（`main.gd:1112-1113`），而 `kind=0` 关卡用 `stage.entry_scene/entry_tile/facing`（`main.gd:1424-1426`）；两类字段在 catalog 数据中都存在，改造时需按 kind 区分，本文件未逐一核对 75 个 stage 的字段完整性。
8. **"226 场景权威出怪数据"的具体形态按分工未解读**：本文件只确认现有出怪数据的两个载体——① `scenes/<id>.bin` 的 `actors[]`（演员/敌人行/动画/坐标/标记）；② `logic/stages.bin` 的 `regions[].stages[].rooms[]` 与运行时 `spawn_options`。新数据是替换演员表、新增独立表（如 `logic/spawn_226.json`）还是扩展 `stages.json`，需与文档分析代理（A）交叉核对后再定；源码侧的接入接触点已在第七节列全。
9. **`SaveValidator` 对未知字段"不拒绝也不清洗"是基于代码逐段阅读的结论**：`validate()` 全函数无 `erase`/白名单重建逻辑，`_combat()` 对 fighter 未知键同样只校验已知键；但 `SaveStore.commit()` 与 `SaveTransfer.write()` 都是整体 JSON 序列化，未知键会原样保留。若后续改造希望"严格模式拒绝未知字段"，需要新增白名单逻辑（当前不存在）。
10. **`build/dsxy` 工程无 `[autoload]` 而源码工程有 `StartupDiagnostics`**：两者 `project.godot` 由不同来源生成（build 为 `build_project.py` 模板，源码为恢复版）；若用 build 工程做 headless 探针，autoload 差异不影响 `LegacyLibrary`/`SaveStore` 等纯类，但需知晓。

---

## 附：关键路径速查

- 源码根：`C:\Users\Administrator\Desktop\项目\小程序\XYDS\DSWS-完整开发包\DSWS-完整开发包\01_源代码`
- 资源根：`C:\Users\Administrator\Desktop\项目\小程序\XYDS\DSWS-完整开发包\DSWS-完整开发包\03_游戏资源\assets\assets\compiled`
- 可运行工程：`C:\Users\Administrator\Desktop\11\XYDS\build\dsxy`（`assets\compiled` 与资源包同名同数）
- Godot 编辑器：`C:\Users\Administrator\Desktop\项目\小程序\XYDS\DSWS-完整开发包\DSWS-完整开发包\04_工具\Godot-4.7.2-win64\Godot_v4.7.2-stable_win64.exe`
- 本分析输出：`C:\Users\Administrator\Desktop\11\XYDS\analysis\spawn_rework\D_源码分析_关卡存档读表.md`
