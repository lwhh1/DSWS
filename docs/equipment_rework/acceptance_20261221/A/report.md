# 任务 A 验收报告：红装 / 武器 / 非套装 / 数值 / 展示

## 一、结论（先行）

- **本领域未发现需修复的确认代码缺陷**：红装（q7）计数、×1.15 数值、反查链路、套装家族单调递增、旧行不偏移、幂等、展示常量与掉落池组成，独立复核全部通过；两棵副本（正常 / 低难度）补强测试均跑通。
- **本轮未改动任何领域源码**（domain / services / presentation / content 下的 `.gd` 与资源）；改动仅限测试文件（1 个既有测试断言按新职业口径放宽 + 1 个新增验收测试）。
- **测试结果**：
  - 正常分支 `work_03_normal`：新增验收测试 **42 / 0 通过**；既有 `test_equipment_expansion_unit.gd` **65 / 0 通过**。
  - 低难度分支 `work_02_easy`：新增验收测试 **42 / 0 通过**；既有 `test_equipment_expansion_unit.gd` **65 / 0 通过**。
- **移交项**（非本领域，未越权改动）：
  1. `BossRushRules.select_good` 职业权重（当前职业 1/2、其余三职业各 1/6，职业内未拥有优先）由 C 线程实现；本测试已去除“只出本职业”排他断言。
  2. 灵魂碎片存档校验 2 项失败（soul 域，两分支均复现，属预存在问题），移交对应线程。
- tables.bin 未改动：四副本 md5 均为 `e244f36f6505779f5a0d4247b180bf53`；规范基线、equip_docs、tables.bin 未做任何修改；未执行 git commit/push，未启动游戏实机。

## 二、验收方法

- 命令：`timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path <副本目录> -s res://docs/spawn_rework/tests/<脚本>.gd --quit`
- 数据复核通过运行时加载 `LegacyLibrary` 后逐行扫描表 2 / 表 5 / 表 13，不照抄文档声称；展示常量与各品质分支逐文件全库扫描。
- 代码证据行号基于副本内文件；测试输出见第四节。

## 三、逐项验收结果

### 1. 红装品质 7（金色武器 / 金色非套装防具 → 红装）—— 通过

| 验收点 | 结论 | 证据 |
|---|---|---|
| 55 把金色武器全部生成红武器 | 通过 | 红武器 55 把；金武器 55（验收测试 B 段：`red_weapon==55` / `gold_weapon==55`）。`red_equipment_rules.gd:21-27` 遍历静态 q4 非套装行克隆 |
| 208 件金色非套装防具全部生成红散件 | 通过 | 红非套防具 208；金防具 208（`red_armor==208` / `gold_armor==208`）。槽位分布与金装一致：武器 55、胸甲 52、肩甲 52、腰带 52、鞋子 52 |
| 数值 ×1.15 逐字段（values[12..29]） | 通过 | 正数值 `(v*115+50)/100`（整数向下取整），非正值原样保留；263 件红散件逐字段比对全部一致（`stat_bad` 为空）。公式见 `red_equipment_rules.gd:10-11`、`equipment_expansion_rules.gd:18-19` |
| 负值 / 零值规则 | 通过 | 金装 stat 字段最小值为 0，无负值；`boost(0)=0`，零值不被放大 |
| 红武器 / 散件 values[30]=[-1,-1] | 通过 | 263 件红散件 link 均为 `[-1,-1]`（`link_bad` 为空）；`_clone_item` 显式写入 `-1,-1`（`equipment_expansion_rules.gd:61`） |
| 不进任何套装计数 | 通过 | 红散件不出现在任何表 13 套装成员表（`leaked==0`）；红散件 link 排除 `[13,>=0]`（`red_equipment_rules.gd:25`） |
| 职业 / 等级 / 槽位保留 | 通过 | 职业 `values[8]`、等级 `values[5]`、槽位 `values[11]`、强化孔位配置 `values[34..37]` 逐字段与金源一致（`retain_bad` 为空） |
| 反查 gold_source / red_id_by_gold 无重复缺漏 | 通过 | 263 个 gold_source 唯一且全覆盖；`red_id_by_gold` 对每件金源均解析到对应红件（`reverse_bad` 为空）。`red_equipment_rules.gd:28-31` |
| 命名 | 通过 | 全部以 `红·` 开头，无 `红·红·` / `红·粉·` 双前缀 |

### 2. 红套装件 —— 通过

| 验收点 | 结论 | 证据 |
|---|---|---|
| 基于粉装再 ×1.15 | 通过 | 绿→粉→红两阶段递增；红件每字段 = boost(粉件)，比对 `rv < boost(pv)` 不成立（`mono_bad` 为空） |
| 数值单调 绿 < 粉 < 红 | 通过 | 逐字段 `rv >= pv >= gv`（等号允许取整持平），`mono_bad` 为空 |
| 描述数字不错位替换 | 通过 | 攻击 / 暴击伤害类克隆行：源 73→粉 84→红 97，描述中“73 点”→“84 点”→“97 点”同步替换；`replace_number` 正则 `(?<![0-9])旧值(?![0-9])` 防错位（`equipment_expansion_rules.gd:20-24`、`119-123`） |
| 红套件链接 / 名称 / 职业 | 通过 | 粉套→红套映射：原 44 套 `粉套号+44`（88..131），新增 4 套 `136..139 → 140..143`；208 件红套装成员全部 q7；职业保留（`red_link_bad` / `role_bad` 为空）。`red_equipment_rules.gd:36-42` |
| 红装总数 471 = 208 套件 + 263 非套 | 通过 | 红套件 208、红非套 263，合计 471（验收测试 A / C 段） |
| 套装家族链路反查 | 通过 | `pink_id` / `red_id_by_pink` 对 208 件红套装全部解析成功；`chain_bad` 为空 |

### 3. 旧静态行 / 旧粉装区间 / append-only / 幂等 —— 通过

| 验收点 | 结论 | 证据 |
|---|---|---|
| 旧粉装 ID 区间 1523..1706 不偏移 | 通过 | 1523..1706 全部 q6 且名称以 `粉·` 开头（`old_pink_ok` 为真） |
| 新增行 append-only | 通过 | 表 2 行 ID 唯一；所有新增件追加到表尾（`equipment_expansion_rules.gd:4` 注释及 `_clone_item` 追加逻辑）；静态行 0..1522 品质分布 `{0:260,1:280,2:260,3:268,4:263,5:192}`（8 件高阶件按设计由 q3 升 q5） |
| 幂等重复调用不重复追加 | 通过 | 二次调用 `PinkEquipmentRules / RedEquipmentRules / EquipmentExpansionRules / EnemyDropRules` 后表 2 / 表 13 行数不变（`extensions idempotent` 检查通过）；各入口守卫：`pink` 行数 >1523 跳过、`red` 行数 ≠1707 跳过、`expansion` 表 13 >132 跳过 |
| 表 13 套装规模 | 通过 | 144 套 = 48 绿 + 48 粉 + 48 红 |

### 4. 展示 / UI 全库扫描 —— 通过（含边界判定）

| 检查点 | 结论 | 证据 |
|---|---|---|
| 跑步灯颜色表 `RUNNING_LIGHT_COLORS` | 通过 | 8 项，索引 7 = 红 `ff4848`（`equipment_service.gd:4`；越界守卫 `:22`） |
| 品质名 `QUALITY_NAMES` | 通过 | 8 项，索引 7 = `红色`（`inventory_service.gd:8`）；背包筛选 `range(QUALITY_NAMES.size())` 通用（`inventory_service.gd:381,393`） |
| 品质颜色 `QUALITY_COLORS` | 通过 | 8 项，索引 7 = 红 `ff4848`（`legacy_sundry_wiki.gd:3`）；图鉴 / 详情 / 掉落 / 信息页均 `clampi` 到表长，通用取色（`legacy_equipment_wiki.gd:29-30`、`legacy_ground_drop.gd:75-79`、`legacy_stage_info.gd:118-119`） |
| 背包 / 镶嵌 / 精炼 / 强化 徽章辉光 | 通过 | 四宫格视图品质分支均覆盖 `[4,5,6,7]`；徽章 id 56 在 sequence 6/7 时分别挂粉 / 红辉光材质：`legacy_inventory.gd:230`、`legacy_inlay.gd:304`、`legacy_refine.gd:348`、`legacy_strengthen.gd:292` |
| 结算弹窗 / 角色显示 | 通过 | 结算 `quality>=6` 分支按 7/6 分红 / 粉辉光与字体色（`legacy_settlement.gd:380-382`）；角色头像 `show_sequence(19, sequence)` 按 7/6 挂红 / 粉辉光（`legacy_actor.gd:209-213`） |
| 图鉴 / 跑马灯 / 详情 | 通过 | 图鉴 `show_sequence(19, quality)` 通用帧序（`legacy_equipment_wiki.gd:45`、`legacy_sundry_wiki.gd:40`）；掉落跑马灯按品质取色 + 粒子（`legacy_ground_drop.gd:75-82`） |
| 礼包固定 UI 辉光分支（边界） | 边界保留 | 三处 `quality in [4,5]` 额外辉光仅作用于固定礼包卡片，不影响红装获取与判定：`main.gd:595`、`legacy_first_gift.gd:87`、`legacy_relic_gift.gd:77`。礼包奖励规则按本职业过滤（`reward_rules.gd:28`），静态“本职业”标签描述的是礼包固定奖励，不属 Boss 掉落职业口径，保留不改 |
| 其他卡牌入口 | 通过 | `legacy_store_bundle.gd:68`、`legacy_store.gd:102`、`legacy_signin.gd:68`、`legacy_rewards.gd:91`、`legacy_lottery.gd:85`、`legacy_stage_picker.gd:133`、`legacy_confirmation.gd:201`、`legacy_resolve_result.gd:34` 均以品质作为通用序列 / 取色参数，无遗漏 q7 的硬编码分支 |

### 5. 掉落池组成 —— 通过

- 斗神连战池包含全部 471 件红装（`pool_red==471`）；绿 / 粉套装件 416 件全部入池（`pool_gp_set==416`）。红装与绿 / 粉套装件不按等级窗口裁切，金 / 橙散件仍按原等级窗口（`boss_rush_rules.gd:146-151`）。
- 掉落类别表 `[5,6,14,4,3,7]`，红 7 占 5%；普通 / 单人百分比合计均为 100（既有测试 196-200 行通过）。

### 6. 基线既有数据差异（非本轮引入，记录不改）

- 表 5 源行 290 / 509 等：描述文本为“15%”而 `values[5]=10`（基线即不一致）；克隆行沿用该文本，boost 后 `v5=12 / 14`，描述百分比未随之变化。属基线数据既有差异，本轮未改动；验收测试仅校验克隆行命名前缀与规模（克隆效果 ≥302 行）。

## 四、测试结果（命令与通过数）

工作根：`/home/user/XYDS_work/equip_20261221`

| 分支 | 脚本 | 命令 | 结果 | 日志 |
|---|---|---|---|---|
| 正常 `accept/A/work_03_normal` | `test_acceptance_red_equipment.gd` | `timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://docs/spawn_rework/tests/test_acceptance_red_equipment.gd --quit` | **ACCEPTANCE_RED_EQUIPMENT passed=42 failed=0** | `out/evidence_normal_acceptance.log` |
| 正常 `accept/A/work_03_normal` | `test_equipment_expansion_unit.gd` | `… -s res://docs/spawn_rework/tests/test_equipment_expansion_unit.gd --quit` | **EQUIPMENT_EXPANSION_UNIT passed=65 failed=0** | `out/evidence_normal_unit.log` |
| 低难度 `accept/A/work_02_easy` | `test_acceptance_red_equipment.gd` | 同上，路径换 `work_02_easy` | **ACCEPTANCE_RED_EQUIPMENT passed=42 failed=0** | `out/evidence_easy_acceptance.log` |
| 低难度 `accept/A/work_02_easy` | `test_equipment_expansion_unit.gd` | 同上，路径换 `work_02_easy` | **EQUIPMENT_EXPANSION_UNIT passed=65 failed=0** | `out/evidence_easy_unit.log` |

> 运行环境说明：副本资源图 / 字体在环境中已剥离，日志中出现的 `preload ... does not exist` 为环境既有噪声（基线同样存在），不影响类缓存加载与上述断言结果。低难度副本基线 `.godot` 类缓存缺失，已在本地 `.godot/` 补齐（缓存不进交付 diff，已被 `--exclude=.godot` 排除）。

## 五、改动文件清单

仅测试文件（源码 / 资源零改动）：

| 文件 | 改动 |
|---|---|
| `accept/A/work_03_normal/docs/spawn_rework/tests/test_acceptance_red_equipment.gd` | 新增：红装验收测试（结构计数、红非套反查与数值、红套装链路与单调递增、旧行 / 幂等、展示常量、掉落池、效果命名） |
| `accept/A/work_02_easy/docs/spawn_rework/tests/test_acceptance_red_equipment.gd` | 同上，低难度副本同步 |
| `accept/A/work_03_normal/docs/spawn_rework/tests/test_equipment_expansion_unit.gd` | 放宽职业排他断言：不再要求 q5/q6/q7 “只出本职业”，改为校验返回装备为池内合法成员；集合收集（本职业套装集齐不重复）逻辑保留 |
| `accept/A/work_02_easy/docs/spawn_rework/tests/test_equipment_expansion_unit.gd` | 同上，低难度副本同步 |

diff 产物：
- `out/patch_normal.diff`（基线 `work_03_normal` ↔ 副本 `accept/A/work_03_normal`）
- `out/patch_easy.diff`（基线 `work_02_easy` ↔ 副本 `accept/A/work_02_easy`）

## 六、移交 / 未解决项

1. **【移交 · C 线程】Boss 掉落职业权重**：`boss_rush_rules.gd:181-183` 现为旧逻辑“q5/q6/q7 只掉当前角色职业”。新口径为：装备抽中后按当前职业 1/2、其余三职业各 1/6 条件概率，职业内再按未拥有优先。本验收测试已去掉排他断言，待 C 线程落地后可补分布统计断言。掉落概率 / 类别概率 / 总掉率常量未改。
2. **【移交 · soul 域】灵魂碎片存档校验失败**：`test_soul_fragment_drop_unit.gd` 2 项失败——“state with scaled fragment inventory passes SaveValidator（存档场景或位置无效）”“scaled fragment inventory survives JSON roundtrip”；正常 / 低难度两分支均复现，属预存在问题，未在本领域改动。另 `test_soul_fragment_drop_integration.gd` 在两分支均有 out-of-bounds 崩溃（soul 域），一并移交对应线程。
3. **【环境】低难度副本 `.godot` 类缓存**：基线 `work_02_easy/.godot` 为空，已在本地副本补齐 `global_script_class_cache.cfg`（含 easy 专属 `RewardBoostRules`）；不进入交付 diff。
4. **【边界】礼包静态“本职业”文案**：见三.4 礼包固定 UI 判定；若后续 Boss 掉落职业口径扩展到礼包文案，需另行评估。
