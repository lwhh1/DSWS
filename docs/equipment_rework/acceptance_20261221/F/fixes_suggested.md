# 修复建议清单（Task F 只读审计；问题由 Organizer 分派 A–E/C 线程修复，本线程不改源码）

分级：【阻塞】= 阻断合并/实机；【待确认】= 需求未明确，必须先暂停确认口径，不得推测实现；【风险】= 不阻断但需在合并前或近期处理；【建议】= 健壮性/测试补强。

## 1.【阻塞·B1】新测试脚本解析失败，双分支地面/抽卡新逻辑零断言
- 位置：`docs/spawn_rework/tests/test_ground_lottery_drop_unit.gd:125`
  `var pool_count: int = lib.tables[17].rows.size()`
- 现象：Godot 4.7.2 解析报 `Cannot infer the type of "pool_count" variable because the value doesn't have a set type.`，脚本加载失败，双分支均无 passed/failed 汇总（test_summary_C.tsv 状态 NO_SUMMARY/exit 1）。
- 原因：`lib.tables[17].rows.size()` 的 RHS 为 Variant，不能用于显式 `: int` 类型标注推断。
- 建议修复（分派 C，F 不改源码）：
  1. 去掉显式标注改为 `var pool_count = lib.tables[17].rows.size()`，或用 `int(...)` 包裹 RHS；检查同脚本内是否还有同类显式标注。
  2. 修复后双分支复跑该脚本，断言应覆盖：装备/非装备份额相对基线不漂移、条件职业分布 ≈1/2+1/6×3、不抽到该池不存在的职业。
- 关联：B2 未确认前，该脚本的地面/抽卡断言口径需随 B2 结论一并定稿。

## 2.【阻塞·B2·待确认】地面掉落与抽卡路径的职业放开属未明确授权范围
- 范围与证据：
  - 普通地面掉落 `domain/ground_loot_rules.gd:50-108`：基线为单池加权（本职业 ×3、其余 ×1）；C 候选改为非装备/装备分流 + 两阶段职业抽选 3:1:1:1。装备/非装备份额经 `equip_total` 口径保持（非 forced=3×本职业权+跨职业权，forced=本职业权），但选择结构属重写。
  - 抽卡 `domain/lottery_rules.gd:29-78,105-116,141-162`：基线池内仅本职业装备；C 候选放开全职业 + 3:1:1:1，装备预算按本职业计数保持原装备份额；`valid_result` 已与新池口径对齐。
- 为何列为待确认：01 改造说明 §5.2 明确的新职业口径仅针对连战；00 共识 §5-2、R3/R10 把"抽卡是否含红装/跨职业"列为产品待拍板项；C 报告 §6-1/§6-2 也将这两处列为移交/待确认。按最高优先级硬约束，需求未明确的点不得先改原游戏逻辑。
- 建议处置：
  1. 确认前回退这两处到基线实现，或在候选中标注为未生效实验代码；不得随本次合并入库。
  2. 确认保留后：补装备份额不漂移、条件职业分布（本职业 ∈ [0.45,0.55]，其余各 ∈ [0.10,0.23]）、保底计数口径的断言，并在改造说明中记录适用路径。
- 概率口径边界（无论保留或回退都须守住）：(a) 品质/类别概率仍由 `category()` 按 DROP_PERCENTAGES/SINGLE_DROP_PERCENTAGES 抽取，职业抽签不参与类别概率或总掉率；(b) 条件职业分布目标 1/2 + 1/6×3；(c) 职业权重只用于候选票池/职业抽签，不得乘到掉率层。

## 3.【待确认·P1–P5】必须改但应等待口径拍板（F 不代为决策）

| 编号 | 待确认点 | 当前候选状态 | 证据 |
| --- | --- | --- | --- |
| P1 | 普通怪物地面掉落是否按 1/2+1/6×3 放开跨职业 | 已改为放开 | ground_loot_rules.gd:50-108 |
| P2 | 抽卡池是否放开跨职业；10 连保底是否计入红装/跨职业装备 | 已放开跨职业；保底装备按本职业计数 | lottery_rules.gd:29-78,105-116；00 共识 §5-2、R3/R10 |
| P3 | forced 定向保底池（combat_arena.gd:1460 force_id）是否保留本职业保证 | 保留本职业保证 | ground_loot_rules.gd:81 forced 分支 |
| P4 | q3/q4 金橙散件是否纳入职业加权 | 连战 [3,4,5,6,7] 统一参与两阶段抽选 | boss_rush_rules.gd:182；01 说明 §5.1 原口径为金橙散件仅未拥有去重 |
| P5 | 第 4 名英雄是否计入套装归属 | 未决，代码按 4 职业口径 | 00 共识 §5-1 |

## 4.【风险·R1】低难度侧新增/既有脚本缺 .uid 侧车，两分支 tres/tscn 亦缺 .uid
- 证据：out/branches_diff.txt §E；_tools/uid_missing_easy.txt（28 项）、_tools/uid_missing_normal.txt（5 项）。
- 影响：全库无 uid:// 引用，本次 headless 运行不受影响（class_name 经 global_script_class_cache 解析）；但缺 .uid 不利于后续重命名/移动引用稳定，CI/编辑器首次导入会补写。
- 建议修复：两分支分别在工程目录执行 `Godot --headless --path <工程> --import`，生成 .uid 侧车并提交；核对无新增 uid:// 悬空引用。
- 应补检查：导入后全库 grep `uid://` 引用均可解析；新规则 class_name 在两分支 global_script_class_cache 中均存在。

## 5.【风险·R2】红装扩展幂等守卫强耦合静态基线行数
- 位置：`domain/red_equipment_rules.gd:13` `if tables[2].rows.size() != FIRST_ITEM: return`（FIRST_ITEM=1707）。
- 风险：若粉装扩展行数偏离 1707（表13/表2 基线变动、扩展顺序调整），红装静默整段不生成，且无报错/告警。
- 建议修复：守卫改为"已存在红装行即跳过"的幂等判断（检测已有 quality==7 行或 gold_source/pink_source 标记），或不满足基线时 push_error 告警；去除对 1707 精确值的隐式依赖。
- 关联：`red_equipment_rules.gd:15` 硬编码 44 套；`equipment_expansion_rules.gd:172-173` 用 `rows.size()-8/-4` 位置推算新增粉/红套号，位置耦合较强，建议改为按 green_source/pink_source 标记反查。

## 6.【风险·R3】测试自证缺口
- 现状：test_equipment_expansion_unit.gd 覆盖运行时表行数、粉/红副本、属性 ×1.15、套装控制、连战池构成、怪物掉落与幂等；test_boss_rush_drop_acceptance.gd 覆盖分布/去重/等级窗口/owned 边界/结算回写/文案对账；断言均验真行为（非自桩）。
- 未覆盖项：
  1. B1 修复前地面/抽卡新逻辑无断言。
  2. UI 渲染链路：背包/图鉴/镶嵌/精炼/强化/结算弹窗的红粉品质颜色与辉光（headless 缺素材，未实机验证画面）。
  3. 新红/粉装实例的存档写入→重开→校验往返（audit_save_compat.gd 已验证通用往返与行号放行，建议沉淀为正式测试）。
  4. 连战/普通关卡全路径掉落；低难度 ×20/×10 与正常线性成长的跨分支对照。

## 7.【建议·R4】礼包/遗物赠品辉光仅覆盖 q4/q5
- 位置：`presentation/legacy_first_gift.gd:87-88`；`presentation/legacy_relic_gift.gd:77-78`。
- 风险：赠品若出现 q6/q7，帧序列仍按品质渲染但无粉/红专属辉光。当前礼包脚本配置不含红粉装，暂无实机影响。
- 建议：与 P2 口径一并确认赠品品质范围；若允许红粉赠品，补 q6/q7 辉光分支。

## 8.【环境说明·非代码问题】素材裁剪导致的 headless 噪声
- 现象：日志中 `get_size on null`、`Out of bounds get index '1'`、预加载字体/图片缺失导致部分集成脚本 NO_SUMMARY；低难度 `test_hero_level_stats_integration.gd` 5 项失败（21/5）已在基线低难度快照同环境复现，属环境/素材缺口，非本轮代码回归。
- 判定：基线 02_测试报告.md §6.1/§7 已记录同类 headless 缺美术媒体噪声；可运行断言通过、退出码 0。画面/动画/音频仍需完整资源工程或真机回归。
- 建议：实机/完整资源工程复跑竞技场/连战/全场景集成测试，确认无真实空引用。

## 9. 已核对通过、无需修改的项
- 品质颜色/名表：InventoryService.QUALITY_NAMES、LegacySundryWiki.QUALITY_COLORS、EquipmentService.RUNNING_LIGHT_COLORS 均为 8 项（0..7）。
- 连战池构成：BossRushRules.DROP_CATEGORIES=[5,6,14,4,3,7]；owned 扫描 equipment/storage_equipment/pouch_equipment 三容器；C 候选连战已按 3:1:1:1 两阶段抽选 + 职业内未拥有优先，品质/类别概率与总掉率未动。
- 掉落百分比文案：legacy_god_fight.gd:112 与 DROP_PERCENTAGES/SINGLE_DROP_PERCENTAGES 一致（mode0=单人 SINGLE，其余=多首领 DROP）。
- 存档：Schema=1 无迁移；旧档缺新字段/容器由 EquipmentRules.complete_instance 回填；红/粉运行时行号按 rows.size()-1 放行；两分支 headless 往返 16/0 通过。
- 共享装备文件双分支哈希一致（见 branches_diff.txt §A）；C 候选 boss_rush/settlement/lottery 三文件双侧哈希一致，ground_loot 仅倍率/经验包装分叉。
- 未发现非装备既有逻辑（金币/经验/碎片倍率/存档校验/商店）被顺手修改或重构。
