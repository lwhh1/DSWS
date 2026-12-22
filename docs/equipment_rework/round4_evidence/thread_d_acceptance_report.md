# thread_d 验收报告：中毒/灼烧改为目标最大生命 1%/跳

- 快照时间：2026-12-22 08:53–08:54（thread_a 工作树；thread_d 副本按该快照合并态验收）
- 基线：normal `75e4121` / easy `eea0820`
- 角色：独立审查/验收设计。thread_d 未在生产文件上另写一套冲突实现；生产改动来自 thread_a 快照，本报告逐项核对覆盖度并给出独立验收测试结果。

## 1. 结论

| 分支 | 单元 test_poison_burn_percent_hp_unit | 集成 test_poison_burn_percent_hp_integration | 交叉 test_periodic_percent_damage_unit | 合计 | 失败 |
|---|---|---|---|---|---|
| normal | 13 PASS | 21 PASS | 25 PASS | 59 | 0 |
| easy | 13 PASS | 21 PASS | 25 PASS | 59 | 0 |

- 表5 全部 25 个中毒(21)/灼烧(24)行（基底 10 + 敌怪档位 10 + 武器特效 5）字段与文案已统一；旧固定跳伤不再进入任何伤害路径。
- 英雄/敌怪均按各自 `stats.max_hp` 计算；无法整除向下取整、保底 1 点；多跳累计正确；高周期延长时长后每跳仍 1%；其他控制/回复类型未被改写。

## 2. 基线取证（改动前）

### 2.1 结算入口与触发路径（基线代码）
- 脉冲统一结算：`presentation/combat_arena.gd` `apply_control_pulse`（基线 1333–1353）；非回复类走 `target.receive_damage(amount, {}, false, attacker)`（基线 1351）。
- 触发路径 A：装备/套装控制 `_apply_hit_controls`（1322–1331）→ `apply_control`。
- 触发路径 B：帧/弹道状态 `_apply_frame_status`（1044–1048）→ `apply_control`。
- 节拍推进：`presentation/combat_fighter.gd` `_advance_controls`（393–403）→ 398 行 `arena.apply_control_pulse(self, type, control_strength(type), timer.w)`。
- 节拍计时：`combat_arena.gd` 3–4 行 `TICK_RATE = 40`（40 tick = 1 秒）；`combat_fighter.gd` 176 行 `age += 1`。

### 2.2 旧字段/旧值映射（`domain/equipment_rules.gd` `merge_effects` 185–196；`domain/combat_control_rules.gd` `configure_stats` 56–79）
- 表5 列：v3=概率；v5=numbers.y（毒/灼未用）；**v6=持续时间 tick**（中毒 400=10s，灼烧 600=15s）；**v7=旧每跳固定伤害**；v8=间隔 tick（毒 40=1s，灼 120=3s）；v9=叠加方式；v14=战力 share。
- 旧伤害金额：`control_strength(type)`（combat_fighter.gd 332–335）= timer.y − 抗性；timer.y 即 v7。
- 基线 25 行旧固定跳伤（v7）取证见 `out/evidence_baseline_poison_burn.txt`（文件头有列映射更正说明）。摘录：
  - 毒：id22=30、64=72、106=200、148=400、190=500；敌怪档 332=30、341=72、350=200、359=400、368=500；武器 834=500、835=400、861=200。
  - 灼：id25=60、67=288、109=400、151=800、193=1000；敌怪档 335=60、344=288、353=400、362=800、371=1000；武器 840=1000、841=800。
- 取整/折算：`receive_damage`（637–676）直接 `stats.hp = maxi(0, hp - amount)`，DOT 路径无防御/护甲折算；金额本身为整数。
- 最大 HP 获取：目标 `stats.max_hp`（combat_fighter.gd 455 `property_value`；stats 为字典），英雄与敌怪各自独立。

### 2.3 基线其他核对
- 无"流血/出血"等其他持续伤害类型（全仓检索 0 命中）。
- 反伤(14)/额外伤害(10)/吸血(16) 等在 `apply_control_pulse` 内走通用分支，不属于毒/灼，未改。
- 玩家技能效果 `player_skill_effects.gd` EFFECTS 不含 21/24；`skill_rules/god_fight/boss_rush/grand_slam/ground_loot` 检索无控制类型 21/24 注入（命中的 21 均为数组下标或表21组链接）。

## 3. 新公式与来源/路径证据（thread_d 副本 = thread_a 快照）

### 3.1 公式
- `domain/combat_control_rules.gd` 34–36：
  `periodic_damage(type, max_hp) = maxi(1, int(max_hp) * PERIODIC_MAX_HP_PERCENT / 100)`，`PERIODIC_MAX_HP_PERCENT = 1`（31 行）。
  - GDScript 正数整数除法截断 = 向下取整；maxHP=0/负数/小于 100 时保底 1 点。
- `presentation/combat_arena.gd` 1334–1335：脉冲入口对 POISON/BURN 用目标 `target.stats.max_hp` 覆盖传入金额：
  `amount = CombatControlRules.periodic_damage(type, int(target.stats.max_hp))`；随后仍走原通用 `receive_damage`（1351）。
- 毒/灼之外类型 `periodic_damage` 返回 0，不影响其他路径（单元测试断言）。

### 3.2 表5 清洗（覆盖所有来源）
- `combat_control_rules.gd` 39–50 `normalize_periodic_effects(rows)`：
  - v7 旧固定伤害清零；v8 间隔统一 `PERIODIC_INTERVAL = 40`（32 行，1 秒）；
  - 描述正则替换为 `每秒损失1%最大生命值`（33 行文案）；概率 v3、持续 v6、叠加 v9、share v14 不动。
- 调用时机：`content/legacy_library.gd` 331，位于 `WeaponSpecialEffectRules.extend_tables`（330）之后、`EnemyDropRules.extend_tables`（332）之前；武器特效追加行一并被清洗。
- 套装/敌怪档来源：`domain/equipment_expansion_rules.gd` `CONTROL_TIER_BASE`（10）、`_inject_suit_controls`（161–180）；粉/红副本效果行复制（116–125）在清洗前完成，复制行随后被统一清洗。
- 武器特效来源：`domain/weapon_special_effect_rules.gd` spec 42–43（毒）、48–49（灼）、70（毒）；`extend_tables` 控制类型分支 102–108 写 v6/v7/v8；快照中毒/灼 spec 已移除 `str` 字段、`iv=40`、描述百分比。
- 高周期复制：`domain/equipment_level_rules.gd` `DURATION_TYPES`（25）、周期效果复制 420–430；复制的是已清洗基线行，仅延长 v6 持续时间并改写时长文案；v7/v8/百分比描述保留。

### 3.3 文案/显示同步证据
- 合并后双分支 25 行 dump：`out/evidence_merged_poison_burn_normal.txt`、`out/evidence_merged_poison_burn_easy.txt`（两分支描述逐行一致；无"点伤害/每3秒/每秒造成"残留）。
- 图鉴/详情动态读取表5 描述：`presentation/legacy_equipment_wiki.gd` 189 行（套装效果 `values[1]`）、199 行（武器特效 `entry.description`）；代码内无中毒/灼烧硬编码文案（presentation/services/content/docs 全仓检索 0 命中旧表述）。
- 残留扫描：源码 `.gd` 中已无 30/60/72/200/288/400/500/600/800/1000 点等毒/灼旧固定值；命中的 60/360/1200/1800 等均为属性、额外伤害、吸血、经验等无关类型。

## 4. 测试命令与结果

Godot：`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`
执行模板（每个分支、每个脚本）：
```
cd /home/user/XYDS_work/equip_20261222/thread_d/<branch>
XDG_DATA_HOME=$PWD/.xdg timeout 150 <Godot> --headless --path . -s res://docs/spawn_rework/tests/<test>.gd --quit
```
汇总输出：`out/test_results.txt`。

覆盖项（独立验收脚本）：
- 单元：25 行字段/文案；v7=0、v8=40；概率/叠加保留；持续时间保留；取整保底（100000→1000、999→9、100→1、99→1、199→1、1→1、0→1、150→1、19999→199、1234→12）；毒=灼；非毒/灼返回 0；其他类型未污染；武器 spec 无固定 str；校验器接受灼 40 间隔。
- 集成：英雄/敌怪单跳按自身 maxHP；旧固定金额被忽略；不可整除取整保底；毒 400/40 共 10 跳；灼 600/40 共 15 跳；英雄灼 120/40 共 3 跳；毒+灼共存合计 8 跳 ×1000；眩晕(22)仍走原固定值路径；高周期 cycle1/cycle2 毒行描述百分比、v7=0/v8=40、每跳 1%、周期更长跳数更多。

## 5. 未决 / 风险 / 需口径确认

1. **灼烧 tick 间隔由 120 tick（3 秒）改为 40 tick（1 秒）——属触发间隔变更。**
   - 基线证据：`PULSE_INTERVALS` BURN=[120]；表5 灼行 v8=120；描述"每3秒造成…点伤害"。
   - 处理：按汇总方提示优先满足用户"每秒 1%"口径，快照将灼间隔统一为 40（1 秒），描述同步"每秒损失1%最大生命值"；`PULSE_INTERVALS` BURN 保留 [40,120] 兼容旧存档校验。
   - 若汇总决定灼烧保留 3 秒一跳，需回退：v8=120、`PULSE_INTERVALS` 灼仅 120、描述改回"每3秒…"，并同步调整集成测试灼跳数预期。

2. **毒/灼装备抗性（RESISTANCE 29/32）基线会从固定跳伤中扣减；新公式不再减免抗性。** 需求未提及抗性；当前实现直接按 1% maxHP 结算。是否需要保留"抗性减免后再按比例"待口径确认。

3. **清洗正则覆盖句式有限**：`，每[0-9]*秒造成[0-9]+点伤害|,每[0-9]*秒造成[0-9]+点伤害`。当前 25 行全覆盖；后续若新增毒/灼描述换用其他句式（如"每秒毒伤 X 点"），需补正则。

4. **快照依赖**：thread_d 副本生产文件来自 thread_a 08:53–08:54 工作树快照；thread_a 后续若再改，需重新同步。最终以汇总线程合并 thread_a 正式提交为准；本目录未直接提交 GitHub。

5. **高周期联合验收**：cycle1/cycle2 毒跳已在本目录覆盖；更长周期（cycle3+）与实战波次由 thread_c 最终复核。

## 6. 待汇总手工合并的 hunk 清单（与 thread_a 重叠文件）

thread_d 未独立改动下列文件的生产逻辑；下列 hunk 均来自 thread_a 快照，合并时请按文件归属挑选：

| 文件（相对 thread_d） | 毒/灼相关 hunk | 归属说明 |
|---|---|---|
| `domain/combat_control_rules.gd` | 31–36 PERIODIC 常量 + `periodic_damage`；39–50 `normalize_periodic_effects`；29 行 `PULSE_INTERVALS` BURN 增加 40；23–27 MAX_DURATION headroom | 毒/灼口径 + thread_a 高周期时长上界 |
| `presentation/combat_arena.gd` | 1334–1335 `apply_control_pulse` 毒/灼金额按目标 maxHP 覆盖 | 毒/灼结算入口 |
| `domain/weapon_special_effect_rules.gd` | 42–43、48–49、70 毒/灼 spec 文案/iv/去 str | 武器特效来源 |
| `content/legacy_library.gd` | 331 `normalize_periodic_effects` 调用（武器特效追加之后） | 清洗时机 |
| `domain/equipment_level_rules.gd` | 25 DURATION_TYPES；420–430 周期效果复制 | thread_a 高周期职责，thread_d 仅复用只读 API |
| `domain/equipment_rules.gd` | `suit_effects` 增加 cycle 形参与周期解析 | thread_a 高周期职责 |
| `presentation/legacy_equipment_wiki.gd` | `_add_suit` 透传 cycle；套装效果按周期解析 | thread_a 高周期职责 |
| `presentation/legacy_hero_power.gd` | 套装周期统计与透传 | thread_a 高周期职责 |

### thread_d 新增/改动文件清单（绝对路径）

新增测试与探针（双分支）：
- `/home/user/XYDS_work/equip_20261222/thread_d/normal/docs/spawn_rework/tests/test_poison_burn_percent_hp_unit.gd`
- `/home/user/XYDS_work/equip_20261222/thread_d/normal/docs/spawn_rework/tests/test_poison_burn_percent_hp_integration.gd`
- `/home/user/XYDS_work/equip_20261222/thread_d/normal/docs/spawn_rework/tests/probe_poison_burn.gd`
- `/home/user/XYDS_work/equip_20261222/thread_d/easy/docs/spawn_rework/tests/test_poison_burn_percent_hp_unit.gd`
- `/home/user/XYDS_work/equip_20261222/thread_d/easy/docs/spawn_rework/tests/test_poison_burn_percent_hp_integration.gd`
- `/home/user/XYDS_work/equip_20261222/thread_d/easy/docs/spawn_rework/tests/probe_poison_burn.gd`
- 交叉回归（取自 thread_a 快照）：`test_periodic_percent_damage_unit.gd`（双分支同路径）

产物：
- `/home/user/XYDS_work/equip_20261222/thread_d/out/test_results.txt`
- `/home/user/XYDS_work/equip_20261222/thread_d/out/acceptance_report.md`
- `/home/user/XYDS_work/equip_20261222/thread_d/out/evidence_baseline_poison_burn.txt`
- `/home/user/XYDS_work/equip_20261222/thread_d/out/evidence_merged_poison_burn_normal.txt`
- `/home/user/XYDS_work/equip_20261222/thread_d/out/evidence_merged_poison_burn_easy.txt`
- 基线备份：`/home/user/XYDS_work/equip_20261222/thread_d/out/baseline_backup/{normal,easy}/`（8 个被同步文件的基线副本）
