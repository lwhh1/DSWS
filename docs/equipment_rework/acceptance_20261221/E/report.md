# 任务E：正常版升级成长 完整验收 / 修复 / 补测报告

> 验收日期：2026-12-21
> 工作根：`/home/user/XYDS_work/equip_20261221`
> 隔离副本：`accept/E/work_03_normal`（正常分支）、`accept/E/work_02_easy`（低难度分支）
> 规范基线：`work_03_normal`、`work_02_easy`（未改动）；`equip_docs`、`tables.bin` 未改动；未做 git commit/push；未启动游戏实机。
> Godot：`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`（headless）。

---

## 一、结论先行

- **领域源码缺陷：0 处。** 正常分支 `domain/combat_rules.gd`、`presentation/legacy_hero_power.gd` 的升级攻防成长实现与需求一致，无需改领域源码。
- **本次发现并处理的问题：2 类（均在隔离副本内闭环，未触碰基线）**
  1. 低难度副本缺少 `.godot` 全局脚本类缓存，单测在解析阶段即报 `Identifier "CombatRules"/"LegacyLibrary" ... not declared`；已在隔离副本内用 headless 编辑器扫描生成 `.godot` 缓存（diff 已排除 `.godot`，不计入源码改动）。
  2. 正常分支原单测存在覆盖缺口：未校验 `hero_stats` 全字段完整性、未直接核对旧存档 schema/等级谓词、带装备/斗魂时未做面板战力与战斗属性的一致性分解；已补强到同一测试脚本并跑通。
- **两分支测试通过数**
  - 正常分支 `test_normal_hero_level_stats_unit.gd`：**360 通过 / 0 失败**。
  - 低难度分支 `test_hero_level_stats_unit.gd`：**217 通过 / 0 失败**（无回归）。
- **改动文件清单**：仅 1 个源码/测试文件被修改（正常分支测试脚本补强）；低难度分支源码 0 改动，`patch_easy.diff` 为空。

---

## 二、验收逐项核对

### 1) 正常分支 `domain/combat_rules.gd` 常量与公式 —— 通过

证据（`accept/E/work_03_normal/domain/combat_rules.gd`）：

| 验收点 | 结论 | 证据（文件:行号） |
|---|---|---|
| 攻击成长常量 = 10 | 通过 | `combat_rules.gd:6` `const HERO_LEVEL_ATTACK_GAIN = 10` |
| 防御成长常量 = 5 | 通过 | `combat_rules.gd:7` `const HERO_LEVEL_DEFENSE_GAIN = 5` |
| 基础攻击 = 原表列 + 常量 × max(0, level) | 通过 | `combat_rules.gd:28-29` `hero_base_attack`：`int(row[29]) + HERO_LEVEL_ATTACK_GAIN * maxi(0, level)` |
| 基础防御 = 原表列 + 常量 × max(0, level) | 通过 | `combat_rules.gd:30-31` `hero_base_defense`：`int(row[31]) + HERO_LEVEL_DEFENSE_GAIN * maxi(0, level)` |
| 原表成长列 v[30]/v[32] 是否为 0（4 英雄核对） | 通过 | 测试断言 4 英雄 `row[29..32]` 全为 0（`test_normal_hero_level_stats_unit.gd:51-55`），日志全部 PASS |
| 负等级不倒扣 | 通过 | `maxi(0, level)` 保护；测试 `level=-3` 等于基础值（`test_...gd:77-78`） |
| 不重复叠加装备/宝石/词条/套装/斗魂 | 通过 | 基础攻防只取 `hero_base_attack/defense`；装备/灵石/套装/斗魂在 `combat_rules.gd:42-68` 叠加一次，测试 10 级带装备+斗魂复核（见下） |
| `hero_stats` 返回 attack/defense/hp/defense_percent/max_resource 等字段正确 | 通过 | `combat_rules.gd:35-41`；补强测试逐字段核对 4 英雄 × 等级 1/10/88/100 |
| 正常版 HP 保持原线性成长，不被低难度 ÷50 污染 | 通过 | `combat_rules.gd:35` `max_hp = int(v[2]) + int(v[3]) * level`；全文件无 `HERO_LEVEL_HP_GROWTH_DIVISOR` / `hero_base_max_hp` 残留（grep 无命中） |

数值核对（正常版，基础成长，不含装备/斗魂）：

| 等级 | 基础攻击 | 基础防御 | 日志 |
|---|---|---|---|
| 1 | 10 | 5 | `atk=10 def=5` |
| 10 | 100 | 50 | `atk=100 def=50` |
| 88 | 880 | 440 | `atk=880 def=440` |
| 89 | 890 | 445 | `atk=890 def=445` |
| 100 | 1000 | 500 | `atk=1000 def=500` |
| 1000000 | 10000000 | 5000000 | `atk=10000000 def=5000000` |

### 2) `presentation/legacy_hero_power.gd` 面板战力与其他直读 row 排查 —— 通过

证据（`accept/E/work_03_normal/presentation/legacy_hero_power.gd`）：

- `base_value()` 攻击/防御已改走 `CombatRules.hero_base_attack/defense`：`legacy_hero_power.gd:6-7`。
- `value()` 读取英雄表（表3）行：`legacy_hero_power.gd:17`；面板与战斗属性共用同一 `hero_base_*` 函数，口径一致。
- **全库直读 row[29..32] 排查结果**：对 `domain/ presentation/ services/ content/` 全量 grep `[29]/[30]/[31]/[32]`，除 `combat_rules.gd:29/31` 与 `legacy_hero_power.gd`（经由上述函数）外，其余命中均属于：
  - 怪物/Boss 表（`boss_rush_rules.gd:146`、`combat_arena.gd:552-553/1505/1513-1515/1739/1749` 等）；
  - 装备表（`equipment_expansion_rules.gd:43/61/138/197/198`、`equipment_rules.gd:158`、`pink_equipment_rules.gd:14/53`、`red_equipment_rules.gd:25`）；
  - 斗魂表（`combat_soul.gd:33/47/48/173/175`、`combat_arena.gd:128/144/147/232/2021`、`save_validator.gd:387/497`）；
  - 宝石/物品/任务/技能表（`gem_rules.gd:23`、`ground_loot_rules.gd:113`、`quest_rules.gd:53`、`skill_rules.gd:74/98/114/136`）；
  - UI 节点下标（`legacy_hud/legacy_souls/legacy_refine/...` 系列）。
  - **以上均不参与人物攻防/战力计算。** 表3（英雄表）其余读取点仅列 19（动作）、20（入场场景）、36（头像），不涉及攻防/战力。
- 战斗属性消费方（`combat_arena.gd:118/353`、`legacy_inventory.gd:127`、`legacy_souls.gd:391/441/463`、`main.gd:629/694/1075`、`boss_rush_rules.gd:76`）全部经由 `CombatRules.hero_stats(...)`，未发现第二处自算英雄攻防/战力的漏改点。

面板与实际一致性补强（4 英雄 × 等级 1/10/88，干净状态 + 带装备/斗魂组合）：

- 干净状态：`LegacyHeroPower.value()` == `base_value()`。
- 组合状态：面板战力 = 基础战力 + 装备 `instance_power` + 斗魂 `fight_power` + 套装效果，逐项只加一次；日志示例（英雄 0，1 级）：`panel=977 expected=977 base=82 gear=11 soul=884 set=0`。

### 3) 真实升级链路与旧存档兼容 —— 通过

- **真实升级 1→2 级（4 英雄）**：经 `Progression.add_xp` + `Progression.settle` 升级，攻击 10→20（+10）、防御 5→10（+5）。日志：
  - `normal hero 0 real level-up 1->2 ... atk=10->20 def=5->10`（英雄 1/2/3 同值）。
- **10 级带装备+斗魂精确值**（`test_...gd:145-152`）：
  - 攻击 = 基础 100 + 装备 7 + 斗魂 168 = **275**；
  - 防御 = 基础 50 + 装备 3 + 斗魂 480 = **533**；
  - 原始 HP = 基础 HP + 装备 100 + 斗魂 HP，再过 `health_limit`：`combo=17210 expected=17210`。
- **高等级线性**：88/89/100/1000000 攻击 = 10×等级、防御 = 5×等级，逐级增量恰好 +10/+5（连续 1..50 级步进校验通过）。
- **旧存档实时生效、无需迁移、不新增字段**：
  - 存档 schema（`save_store.gd:11-16`）不含 attack/defense/hp/resource 字段；本次改动未写入任何新持久化字段。
  - 补强测试核对：旧风格存档保留全部必要 schema 字段、等级通过 `SaveValidator.integer(level, 1, Progression.MAX_LEVEL)` 区间校验；重复计算两次结果一致且仍由等级推导。
  - 说明：完整 `SaveValidator.validate` 的场景/位置校验依赖 `assets/compiled/scenes/config.bin`，本快照未携带（见移交项 1）；本次直接核对了升级改动触及的 schema 字段与等级谓词。

### 4) 低难度分支不受污染 —— 通过

两分支关键常量逐项比对（`accept/E/work_02_easy/domain/combat_rules.gd`）：

| 项 | 低难度（easy） | 正常（normal） | 证据 |
|---|---|---|---|
| 每级攻击 | +20 | +10 | easy `combat_rules.gd:3`；normal `combat_rules.gd:6` |
| 每级防御 | +5 | +5 | easy `combat_rules.gd:4`；normal `combat_rules.gd:7` |
| HP 成长 | 原每级成长 ÷50 | 原线性 `v[2]+v[3]*level` | easy `combat_rules.gd:5/29-31/41`；normal `combat_rules.gd:35` |
| 斗魂长按 | 10ms（100 级/秒，catch-up 200） | 50ms（20 级/秒，catch-up 40） | easy `legacy_souls.gd:13-17`；normal `legacy_souls.gd:13-17` |
| 碎片倍率 | 5 | 2 | easy `ground_loot_rules.gd:6`；normal `ground_loot_rules.gd:10` |
| `reward_boost_rules` | 存在 | 不存在 | easy `domain/reward_boost_rules.gd`；normal 目录无此文件 |
| 击杀经验倍率 | ×20（`KILL_EXP_MULTIPLIER=20`） | 无此加成 | easy `reward_boost_rules.gd:10` |

- `combat_rules.gd` 两分支 diff 仅为：攻击常量 20→10、HP ÷50 专属函数移除并恢复线性；`legacy_hero_power.gd` 两分支 diff 仅 HP 取法（easy 走 `hero_base_max_hp`，normal 走线性 `v[2]+v[3]*level`）。正常分支的修改未回灌低难度专属常量。
- 低难度副本源码与基线逐文件比对：`patch_easy.diff` 为空（0 行），无源码覆盖。

### 5) 测试补强与两分支跑通 —— 通过

- 原正常单测覆盖：常量、4 英雄多等级线性、负等级、成长列替换而非叠加、`hero_stats` 攻防/HP/defense_percent/max_resource、`LegacyHeroPower` 基础值/战力、`Progression.settle` 真实升级、装备+斗魂只叠一次、敌人独立。
- 本次补强（`test_normal_hero_level_stats_unit.gd`，追加 3 段）：
  1. `hero_stats` 全字段完整性与行公式核对（攻击/防御/HP/defense_percent/max_resource/resource/hit/dodge/critical/attack_percent/speed_percent），4 英雄 × 等级 1/10/88/100；
  2. 旧存档：无持久化战斗属性字段、schema 字段齐全、等级区间校验、重复计算一致且等级推导；
  3. 面板战力一致性分解：干净状态 `value()==base_value()`，组合状态 `value()` == 基础 + 装备 + 斗魂 + 套装（各一次）。
- 低难度回归：运行 `test_hero_level_stats_unit.gd`，**217 通过 / 0 失败**，未受本次改动影响。

---

## 三、测试命令与通过数

Godot 二进制：`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`

### 正常分支（work_03_normal）

```bash
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 \
  --headless --path /home/user/XYDS_work/equip_20261221/accept/E/work_03_normal \
  -s res://docs/spawn_rework/tests/test_normal_hero_level_stats_unit.gd --quit
```

结果：**NORMAL_HERO_LEVEL_STATS_UNIT passed=360 failed=0**（日志：`out/normal_hero_level_stats_unit.log`）

同分支既有领域单测复核（环境缺口见第五节）：

| 测试脚本 | 通过/失败 | 备注 |
|---|---|---|
| `test_equipment_expansion_unit.gd` | 65 / 0 | 装备扩展，不受影响 |
| `test_soul_upgrade_hold_unit.gd` | 18 / 0 | 斗魂长按，不受影响 |
| `test_soul_fragment_drop_unit.gd` | 44 / 2 | 2 项失败源于缺 `scenes/config.bin`；基线同样 44/2，非本次引入 |
| `test_level_uncap_unit.gd` | 47 / 6 | 6 项失败源于缺 `scenes/config.bin`；基线同样 47/6，非本次引入 |
| `test_gate_unit.gd` | 未跑出汇总 | 缺 `scenes/4.bin`，解析后即报错；基线同样无法跑出汇总 |

### 低难度分支（work_02_easy）

```bash
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 \
  --headless --path /home/user/XYDS_work/equip_20261221/accept/E/work_02_easy \
  -s res://docs/spawn_rework/tests/test_hero_level_stats_unit.gd --quit
```

结果：**HERO_LEVEL_STATS_UNIT passed=217 failed=0**（日志：`out/easy_hero_level_stats_unit.log`）

---

## 四、改动文件清单

| 文件 | 分支 | 改动性质 |
|---|---|---|
| `docs/spawn_rework/tests/test_normal_hero_level_stats_unit.gd` | 正常 | 补强 3 段校验（全字段完整性 / 旧存档 schema 与等级谓词 / 面板战力一致性分解） |
| `.godot/`（全局脚本类缓存、导入缓存） | 低难度 | headless 编辑器扫描生成的工程缓存；`diff` 已排除 `.godot`，非源码改动 |
| 低难度其余源码 | 低难度 | **0 改动**；`patch_easy.diff` 为空 |

未修改：规范基线 `work_03_normal`、`work_02_easy`；`equip_docs/`；`tables.bin`；未执行 git commit/push；未启动游戏实机。

---

## 五、移交项 / 环境缺口（未在本领域内修复）

1. **完整存档校验缺场景配置数据**：`SaveValidator.validate` 的场景/位置校验依赖 `assets/compiled/scenes/config.bin` 及各场景 `.bin`，本验收快照未携带；`test_soul_fragment_drop_unit`、`test_level_uncap_unit`、`test_gate_unit` 及低难度 `test_easy_boost_unit` 的部分失败即源于此（`scene_count` Nil / 缺 `scenes/4.bin`）。基线复跑结果一致，属环境/素材打包缺口，移交对应领域在完整素材工程或实机复核。
2. **缺失媒体 preload 编译告警**：字体、图片、音效等 preload 文件未随快照携带，导致部分 presentation 脚本解析告警（与本次升级攻防成长无关）；不影响本领域单测断言。
3. **低难度 `test_easy_boost_unit` 78/10**：失败项为场景配置缺失与 `user://` 存档 IO 环境限制，未在本任务范围内改 boost/存档领域。
4. **实机表现待验证**：正常版升级后面板数值、战斗伤害等实际表现需用户实机启动验证（按既定约束，本环境不启动游戏）。
