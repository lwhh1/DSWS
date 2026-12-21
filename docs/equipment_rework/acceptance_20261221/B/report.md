# 任务B 验收报告：绿/粉/红 48×3 套装、8 件套、表5 控制技能

## 一、结论先行

- **B 线程未改动任何原游戏既有逻辑、表数据或原有效果。** 两副本 `domain/equipment_expansion_rules.gd` 已与只读基线逐字节一致（`diff` 复核 IDENTICAL）；未触碰 `pink_equipment_rules.gd`、`red_equipment_rules.gd`、`equipment_rules.gd`、`combat_control_rules.gd`、图鉴/战力展示及其它领域文件。
- **本轮在隔离副本内的唯一改动：新增一份只读审计探针** `docs/spawn_rework/tests/probe_b_audit.gd`（正常/低难度两分支各一份，内容相同），仅用于加载运行时表逐项核对，不修改数据、不替代原逻辑。
- **两分支测试结果（新跑日志为准）**：
  - 正常分支 `work_03_normal`：既有单测 `test_equipment_expansion_unit.gd` **65 通过 / 0 失败**；补强审计 `probe_b_audit.gd` **20 通过 / 0 失败**。
  - 低难度分支 `work_02_easy`：既有单测 **65 通过 / 0 失败**；补强审计 **20 通过 / 0 失败**。
- **1 项待需求方拍板的观察歧义（未改、未宣称修复）**：表5 孤儿控制块内偏移 7=定身39、偏移 8=混乱28，静态排布与规范文档 §4.3 列举顺序相反；在确认前保持基线既有位置索引行为，详见第三节 3.1。
- 未改动规范基线 `work_03_normal/work_02_easy`、`equip_docs`、`tables.bin`；未 git commit/push；未启动游戏实机。移交项见第六节。

## 二、验收环境与命令

- Godot：`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`（headless，不开实机）。
- 测试命令（脚本替换）：

```
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path <副本目录> -s res://docs/spawn_rework/tests/<脚本>.gd --quit
```

- 运行时表规模（两分支一致，探针实测）：表2=2218 件，表13=144 套，表21=432 组，表5=812 行。
- 品质分布（表2 values[2]）：q0=260、q1=280、q2=260、q3=268、q4=263、q5=208、q6=208、q7=471。

## 三、逐项验收结果

### 1. 套装结构 —— 通过

证据：`probe_b_audit.gd` 段落 A/B；实测输出见 `normal_probe_audit.log` / `easy_probe_audit.log`。

- 表13 共 **144 套**：绿(q5) 48、粉(q6) 48、红(q7) 48。
- 每职业绿色套装 **12 套**（role 0/1/2/3 各 12）；原 44 套按职业各 **11 套**保留，新增 4 套分别对应职业 0/1/2/3。
- 新增 4 套 60 级绿套（探针实测首件名称/职业/等级）：
  - 132 太初镇岳肩（role 0，60）
  - 133 混元伏魔肩（role 1，60）
  - 134 九尾焚天肩（role 2，60）
  - 135 白骨罗刹肩（role 3，60）
  - 粉红副本命名带 `粉·` / `红·` 前缀，成员职业、需求等级与绿套一致。
- 成员件数分布：**132 套 × 4 件 + 12 套 × 8 件**；同套成员品质、职业一致，需求等级均为正。
- 原 q3 橙 8 件（1139-1142、1519-1522）：原 ID 保留，已翻转为 q5 绿；粉红副本均补齐，回链正确（绿套 +44 = 粉套，+88 = 红套）。探针段落 G 全部通过。
  - 抽样：650→粉1523→红1707；1133→粉1659→红1843；1513→粉1703→红1887；1139→粉2154→红2155；1519→粉2162→红2163。

### 2. 八件套 —— 通过

证据：探针段落 F；8 件套基准套 20、21、32、43 × 三品质（共 12 套）。

- 每套 **8 个成员**：低阶 4 件 + 高阶 4 件；槽位序列 2,1,3,4 ×2；等级序列 1,1,1,1 / 20,23,24,25。
- 无悬空 ID（成员编号均在表2 范围内）、无重复成员、无错职业、无错品质；每件表2 values[30] 回链套装号与表13 一致。
- 表13/表21 链接完整性：探针段落 K，所有套装档位组链接、组内表5 效果链接均指向存在行（bad_group=0、bad_eff=0）。

### 3. 表5 控制技能 —— 挂载/档位/字段核对通过；1 项顺序歧义待确认

#### 3.1 孤儿行与类型映射（含待确认歧义）

- 复用孤儿行 **332..376**：tier1=332..340（绿 1 级）、tier3=350..358（粉 3 级）、tier5=368..376（红 5 级）。
- 规范类型顺序（文档 §4.3 列举）：毒21、眩晕22、冻结23、灼烧24、虚弱25、胆怯26、减速27、混乱28、定身39。
- 实测静态块每档类型集合齐全（9 类各 1）；概率 values[3]=10（>0），持续 values[6] ≤ `MAX_DURATION`，强度 values[7] ≤ `MAX_STRENGTH`，区间 values[8] 有效。
- **待确认歧义（未改）**：静态孤儿块末两位排布与文档列举顺序相反——偏移 7 = 定身39（行 339/357/375），偏移 8 = 混乱28（行 340/358/376）。基线既有行为按位置偏移取行；该顺序以静态 `tables.bin` 排布为准还是以文档列举为准，属需需求方拍板的点。按最高优先级硬约束（禁止用推测替代原逻辑、未明确点不顺手改），本线程**未改动行映射与既有取行方式**，仅在探针中以观察项打印实际绑定类型，不作为失败断言。

#### 3.2 每套 2 件组控制挂载 —— 通过

证据：探针段落 D/E。

- 每套 2 件组恰好挂载 **1 个**控制效果；无重复效果 ID、无漏挂。
- 档位与品质一致：绿→332..340、粉→350..358、红→368..376。
- 同套三色共用控制类型（绿/粉/红三行类型相同）。
- 控制效果仅挂在 2 件组；3/4 件组未误挂控制（实测 3/4 组内控制行计数 = 0）。

#### 3.3 规则消费链路 —— 通过

证据：探针段落 J；`domain/equipment_rules.gd:147` `suit_effects`、`:154` `active_suit_effects`、`:169` `equipped_effects`；`domain/combat_control_rules.gd:23/:25` `MAX_DURATION/MAX_STRENGTH`、`:32` `configure_stats`、`:51` `control_attacks`。

- 2/3/4 件档按 `range(2, min(4, 件数)+1)` 触发；8 件套第 5-8 件不越界、不误算（`active_suit_effects` 对 8 件全穿返回非空，且不索引表13 越界档位）。
- `equipped_effects` 合并后 `configure_stats` 可组装 `control_attacks`（抽样套装20 对：控制攻击非空）。

#### 3.4 本线程改动范围说明

- 本线程**未修改** `domain/equipment_expansion_rules.gd` 任何取行/映射逻辑；该文件与基线逐字节一致（见第一节、第四节清单）。
- 早期曾在新增模块内尝试“按类型回查定位行”以匹配文档列举顺序；按硬约束复核后判断：静态行排布是既有固定数据，文档列举与静态排布的相反属需求待确认项，不应由本线程单方面选边，该尝试已全部回退，相关临时常量/辅助函数不在最终副本与补丁内。

### 4. 表21/表5 复制扩展、幂等与数值放大 —— 通过

证据：探针段落 H/I；`domain/pink_equipment_rules.gd`、`domain/red_equipment_rules.gd`、`domain/equipment_expansion_rules.gd`。

- 粉红套装的非控制效果均指向复制表5 行（静态 510 行之后）；孤儿控制行 332..376 不在复制区间。
- 数值放大逐件递增：绿→粉 ×1.15（`(v*115+50)/100`），粉→红 ×1.15；抽样 650/1133/1513/1139/1519 各属性列粉/红值与公式一致。
  - 效果行抽样：绿 211（气血+2337）→粉 510（气血+2688）→红 645（气血+3091）；v14 80→92→106。
- 族扩展顺序：绿族 → 粉族 → 红族；重复调用 `extend_tables` 后表2/表13/表21/表5 行数不变（幂等，探针段落 I 通过）。
- 描述数字替换：粉复制件文案数字随放大替换（如 2337→2688），无残留旧数值；未见回归。

### 5. 图鉴 / 战力 / 战斗展示 —— 通过（未改展示格式）

- 图鉴按首成员品质判色：`presentation/legacy_equipment_wiki.gd:143` `_suit_quality` 取 values[4] 首件 values[2]；套色分支覆盖 q5/q6/q7（`:153` 附近）。
- 战力汇总：`presentation/legacy_hero_power.gd:39-41` 按已穿件数汇总套装 2/3/4 件档效果；效果文案取自表5 行 values[1]，类型与挂载一致。
- 控制技能文案抽查：339 定身（持续 5 秒）、340 混乱（持续 5 秒）、332 中毒（每秒 30 伤害）等，类型与描述匹配；未发现错配文案。
- 展示层未做改动（遵循“确认错误才改、未明确不顺手改”）。

### 6. 测试补强 —— 已完成

- 既有单测 `test_equipment_expansion_unit.gd`：65 项断言（表基线、粉红/红源链、8 件套、新 60 套模板、控制档位、宝石/掉落、幂等），两分支 0 失败。
- 新增补强审计 `docs/spawn_rework/tests/probe_b_audit.gd`，覆盖：
  - 三色 48 套逐套矩阵（品质/职业/成员一致性/等级/件数）；
  - 8 件套逐件核对（悬空/重复/错职业/错档/回链）；
  - 控制行字段有效性（概率/持续/强度/区间）与组内去重；
  - 2 件触发 1/3/5 级、同套三色同类型；
  - 表21/表5 复制行区间、粉/红数值放大、重复调用幂等；
  - 套装组/效果链接完整性、规则消费链路。
- 两副本均跑通：既有单测各 **65/0**，探针各 **20/0**，0 失败。

## 四、改动文件清单

### 正常分支 `accept/B/work_03_normal`

| 文件 | 类型 | 说明 |
|---|---|---|
| `docs/spawn_rework/tests/probe_b_audit.gd` | 新增 | B 线程只读补强审计脚本（探针 20 项核对） |

### 低难度分支 `accept/B/work_02_easy`

| 文件 | 类型 | 说明 |
|---|---|---|
| `docs/spawn_rework/tests/probe_b_audit.gd` | 新增 | 与正常分支同一补强审计脚本 |

> 两分支**未改动** `equipment_expansion_rules.gd`、`pink_equipment_rules.gd`、`red_equipment_rules.gd`、`equipment_rules.gd`、`combat_control_rules.gd`、图鉴/战力展示及其它领域文件；补丁内不含任何规则/数据表改动（`patch_normal.diff` / `patch_easy.diff` 复核仅含新增探针文件）。

## 五、分支差异保留核对（未被本次改动破坏）

| 项 | 正常分支 | 低难度分支 | 位置 |
|---|---|---|---|
| 斗魂碎片数量倍率 | 2 | 5 | `domain/ground_loot_rules.gd:10` / `:6` |
| `reward_boost_rules.gd` | 无 | 有 | 低难度 `domain/reward_boost_rules.gd` |
| 英雄成长 / HP 折算 | 常规 | +20/+5、HP÷50 | 低难度 `domain/combat_rules.gd` / 英雄成长相关 |
| soul 节奏 | 常规 | 10ms | 低难度战斗相关文件 |

- 本次仅在隔离副本内新增上述探针文件；上述差异文件保持基线原样。
- 副本内 `.godot` 全局类缓存为运行时再生成分，已排除在 diff 之外（见移交项 4）。

## 六、移交项 / 环境缺口（B 线程未越权处理）

1. **BossRush 职业概率（C 线程范围）**：口径为“装备已抽中后”，当前职业 1/2、其余三职业各 1/6，再职业内未拥有优先；不改品质/类别掉率与总掉率。本线程未改 `BossRushRules.select_good` 及任何掉率常量。既有单测 `test_equipment_expansion_unit.gd:216-220` 仍按“只出本职业”断言，待 C 线程按新口径同步更新。
2. **表5 控制行顺序歧义（待需求方拍板）**：偏移 7/8 静态排布（定身39 / 混乱28）与文档 §4.3 列举顺序相反。确认前保持基线位置索引行为；若需求方要求按文档顺序，需由对应线程评估静态行调整或取行映射改动，本线程不擅自改。
3. **headless 素材缺失（环境/打包缺口）**：快照未含 presentation 脚本 preload 的 `font.ttf`、`NumDamage.fnt`、`miss.png`、`crit.png`、`MaShanZheng-Regular.ttf`、`header-rail.png`、`button.mp3`、`jiefeng.mp3`、`baoxiang.mp3`、`CD1.png`、`bosshp.png` 及 startup 帧/着色器；headless 运行时出现 `SCRIPT ERROR` 重载告警，但不影响规则层与本次两套测试。
4. **`test_all_scenes_runtime.gd` 无法跑通**：缺 `res://assets/compiled/scenes/4.bin`（`legacy_library.gd:296` 读取报错），属内容打包缺口，移交对应线程核实，非装备改动引入。
5. **低难度分支全局类缓存**：基线 `work_02_easy` 未随包提供 `.godot`；本次在隔离副本内用 headless editor 重建缓存以运行测试。若后续以干净目录起测，需先生成全局类缓存（正常分支基线自带）。
6. **范围外既有失败（未改动，移交对应线程）**：
   - 两分支 `test_soul_fragment_drop_unit.gd` 均为 **44 通过 / 2 失败**（失败项：`state with scaled fragment inventory passes SaveValidator 存档场景或位置无效`、`scaled fragment inventory survives JSON roundtrip`），正常分支同样复现，属存档/校验链路既有问题，与装备改动无关。日志：`normal_soul_unit_observational.log`、`easy_soul_unit_observational.log`。
   - 低难度 `test_easy_boost_unit.gd` **78 通过 / 10 失败**（失败项为存档场景校验与 commit/reopen 往返 ingots 一致性），属低难度 boost/存档链路，不在本线程装备/套装/控制范围。日志：`easy_boost_unit_observational.log`。建议归属线程对照基线低难度分支复核。

## 七、产物绝对路径

- 报告：`/home/user/XYDS_work/equip_20261221/accept/B/out/report.md`
- 正常分支补丁：`/home/user/XYDS_work/equip_20261221/accept/B/out/patch_normal.diff`
- 低难度分支补丁：`/home/user/XYDS_work/equip_20261221/accept/B/out/patch_easy.diff`
- 测试日志：
  - `/home/user/XYDS_work/equip_20261221/accept/B/out/normal_unit_test.log`（65/0）
  - `/home/user/XYDS_work/equip_20261221/accept/B/out/normal_probe_audit.log`（20/0）
  - `/home/user/XYDS_work/equip_20261221/accept/B/out/easy_unit_test.log`（65/0）
  - `/home/user/XYDS_work/equip_20261221/accept/B/out/easy_probe_audit.log`（20/0）
  - 范围外观察日志（移交项）：`normal_soul_unit_observational.log`（44/2）、`easy_soul_unit_observational.log`（44/2）、`easy_boost_unit_observational.log`（78/10）

### 补丁生成命令

```
diff -ruN --exclude=.godot --exclude=.git \
  /home/user/XYDS_work/equip_20261221/work_03_normal \
  /home/user/XYDS_work/equip_20261221/accept/B/work_03_normal \
  > /home/user/XYDS_work/equip_20261221/accept/B/out/patch_normal.diff

diff -ruN --exclude=.godot --exclude=.git \
  /home/user/XYDS_work/equip_20261221/work_02_easy \
  /home/user/XYDS_work/equip_20261221/accept/B/work_02_easy \
  > /home/user/XYDS_work/equip_20261221/accept/B/out/patch_easy.diff
```
