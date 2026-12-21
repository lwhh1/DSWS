# 轮2_D 验收报告：怪物掉落覆盖与经验（5×等级 / 低难度×20 / 连战经验）

- 工作根：`/home/user/XYDS_work/equip_20261221`
- 隔离副本（仅在此内改动）：
  - 正常分支 `accept/D/work_03_normal`（基线 `feature/original-spawn-system 37c7e06` + 本轮装备改动）
  - 低难度分支 `accept/D/work_02_easy`（基线 `feature/easy-yuanbao-exp20 eb2a3b3` + 本轮装备改动）
- 规范基线 `work_03_normal` / `work_02_easy`、`equip_docs`、`tables.bin` 均未修改；未执行 git commit/push；未启动游戏实机。
- 测试方式：Godot 4.7.2 headless `-s` 脚本，表数据一律走运行时编译表（`LegacyLibrary.load_tables()`）。

## 一、结论先行

| 项 | 结论 |
|---|---|
| D 域源码缺陷（掉落覆盖 / 经验口径 / 连战经验） | **0 个**。两份副本的掉落补全与经验逻辑在验收时即与需求口径一致，本次未对领域源码做功能性改写 |
| 本次新增/改动的功能性文件 | 仅 1 个测试脚本 `docs/spawn_rework/tests/test_enemy_drop_exp_unit.gd`（两分支同步） |
| 正常分支测试 | 装备扩展单元 65/0；D 域新增单元 **79/0** |
| 低难度分支测试 | 装备扩展单元 65/0；D 域新增单元 **80/0**；低难度福利单元 78 通过 / 10 失败（10 个均为存档往返环境受限，非经验链路，见 §六 移交项） |
| 轮2_B 报告续跑核对 | 静态基线数字 **全部可复现且一致**；发现 1 处报告内部笔误（首领链接 35→实为 31）、3 处遗漏、4 项相对修复后现状已过时/闭环，详见 §五 |
| 移交项 | 装备职业条件概率抽选（C 主导）；存档往返/校验失败（A/E 域，环境受限）；其余非本领域既有测试失败（C/E） |

> 一句话带走：408 怪运行时掉落/金币/池/经验四项全量通过；经验=5×怪物等级、不再按英雄等级折减，低难度击杀经验外层 ×20；连战按玩家等级重写等级与经验；补池只动表 4/17，不碰关卡侧表 19/33/45/46。

## 二、验收逐项核对（附 文件:行号 证据）

### 2.1 408 怪掉落全量不变量 —— 通过

运行时逐怪核对（测试 `test_enemy_drop_exp_unit.gd` 全表遍历）：

- 物品掉率 `values[18] > 0`：**408/408**，无失败。
- 金币概率 `values[20] > 0`、金币基数 `values[21] > 0`：**408/408**。
- 掉落池链接有效：`values[19] == [17, pid]`，池存在、非空，且池内至少 1 条表 1/2/14 正权重可掉物品：**408/408**。
- 经验 `values[22] == 5×max(0, level)`：**408/408**。

证据：`domain/enemy_drop_rules.gd:26-39`（逐怪补全）；测试断言见 `test_enemy_drop_exp_unit.gd` A 段（全表不变量）。

### 2.2 三类修复名单精确覆盖原 46 只无掉落怪 —— 通过

原 46 只无掉落怪（轮2_B 静态基线复算：空池引用 32 + 无链接 14，去重 46）在运行时被以下三类修复精确覆盖，无漏补、无错补、无重复：

| 类别 | 数量 | 敌人 id | 修复后口径 | 证据 |
|---|---|---|---|---|
| 空池引用补池 | 32 | 0,1,215,216,217,218,228,229,230,231,273,274,275,276,277,296,297,298,391,392,393,394,395,396,397,398,399,400,401,402,403,404 | 模板池按等级/参考池复制为有效材料池 | `enemy_drop_rules.gd:9-18,23-25,35-36` |
| 无池特殊怪 | 4 | 173,265,405,406 | 链接改写为池 75 | `enemy_drop_rules.gd:19,34,37-38` |
| 贪财鬼（掉率 0→8%） | 10 | 344,345,346,347,348,349,350,351,352,353 | 物品掉率补为 8%，池按等级映射到有效池 | `enemy_drop_rules.gd:29,34,37-38`；`DEFAULT_ITEM_DROP_CHANCE=8`（:8） |

- 并集 = 46，无重复（测试 B4 段断言并集大小 46、无重复 id）。
- 10 只贪财鬼掉率口径：静态基线中仅这 10 只 `[18]==0`（轮2_B §4.1/§4.2）；代码对 `[18]<=0` 一律补 8%（`enemy_drop_rules.gd:29`），运行时 10 只掉率均为 8%。
- 池内容对应关系：补入的兜底池为表 1 材料池（强化石/幸运符类，无职业装备件），不携带职业限定；职业装备的候选筛选属 C 域掉落选择逻辑（见 §六 移交项）。
- 5 个未被任何敌人/关卡引用的真孤儿空池（187,188,189,190,580）也由模板复制补全（`enemy_drop_rules.gd:17,23-25`），不影响运行时引用。

### 2.3 `domain/enemy_drop_rules.gd` 补池逻辑边界 —— 通过

- **只改表 4 与表 17**：`extend_tables` 仅遍历 `tables[4].rows` 与 `tables[17].rows`（`enemy_drop_rules.gd:20-40`）；不读取/改写表 19/33/45/46。测试 E 段断言补全前后表 19/33/45/46 行数不变。
- **模板复制池含有效行**：`_copy_pool` 在模板为空/越界时直接返回（:56-58），否则深拷贝模板 `links` 与 `values`（:60-61）；运行时被补池均含 ≥1 正权重候选（2.1 断言）。
- **幂等**：`tables[4]["enemy_drop_rule_applied"]` 标记，重复调用直接返回（:21,40）；测试 E 段连续两次调用后行数不变。
- **边界**：无效等级 `maxi(0, level)`（:28,42）；空池模板越界 `pid < 0 or pid >= pools.size()` 守卫（:24,33,35）；引用越界走兜底分支（:37-38）。
- **经验基数公式**：`experience_base(level)=maxi(0,level)×5`（:41-42）；level=0 → 0，负等级 → 0，高等级 60 → 300（测试 C 段边界断言）。

### 2.4 经验链路口径 —— 通过

| 入口 | 正常分支 | 低难度分支 | 证据 |
|---|---|---|---|
| `GroundLootRules.experience(enemy,hero_level,bonus)` | `max(0, experience_base(enemy[2]) + bonus)`，**不按英雄等级差折减**；20 级=100 | 同公式；`kill_experience` 外层再 ×20 | 正常 `ground_loot_rules.gd:26-28`；低难度 `ground_loot_rules.gd:26-31` |
| 击杀信号 `combat_arena` | 发 `GroundLootRules.experience(...)` | 发 `GroundLootRules.kill_experience(...)` | `presentation/combat_arena.gd:1450`（两分支） |
| 低难度倍率 | 无 `kill_experience`、无 `RewardBoostRules` | `RewardBoostRules.scale_kill_experience` 默认 ×20（`KILL_EXP_MULTIPLIER=20`） | `reward_boost_rules.gd:10,26-31`；正常分支该文件不存在 |
| 数值抽查 | 20 级普通怪 = **100** | 20 级普通怪 = **2000**（100×20） | 测试 C 段；低难度福利单元 `test_easy_boost_unit.gd:24,38` |

- **无漏改**：全仓扫描击杀经验授予点，仅 `combat_arena.gd:1450` 一处击杀经验出口；低难度该出口走 `kill_experience`，正常走 `experience`，无第二处直接发经验。
- **无重复 ×20 / 二次折减**：×20 只在 `kill_experience` 一层（`ground_loot_rules.gd:31` → `reward_boost_rules.gd:26-31`）；`experience` 本身不含倍率；未发现按英雄等级差折减的旧逻辑残留。
- **其它经验来源**：任务/副本奖励经验来自任务表固定值（`legacy_quests.gd` reward kind `xp`），与怪物击杀经验无关，未改动；结算（`settlement_rules.gd:111`）只复用好战池/普通池掉落选择，不单独发击杀经验。
- **直接读 `values[22]` 的位置排查**：`stage_rules.gd:118/132/155/156`、`combat_arena.gd:529`、`save_validator.gd:401` 读的是**场景 actor 行**的 `[22]`（首领/loot_type 标记），不是表 4 怪物经验列；`progression.gd:13` 读英雄表 3 的 `[22]`；`main.gd:2369` 的 `tables[22]` 是表索引。均与怪物经验无关，未误改。

### 2.5 斗神连战经验 —— 通过

- `BossRushRules.loot_enemy` 把怪物等级重写为玩家出战等级，并回写经验基数（`boss_rush_rules.gd:191-197`：`result[2]=stage level`，`result[22]=experience_base(level)`）。
- 测试 D 段：stage level 30 → `result[2]=30`、`result[22]=150`（5×30）。
- 连战击杀经验在战斗出口经 `experience`（正常）/ `kill_experience`（低难度 ×20）发放，口径与普通击杀一致；未破坏表 4 静态数据（`loot_enemy` 基于复制结果，不改原行）。

### 2.6 测试补强 —— 已完成

新增 `docs/spawn_rework/tests/test_enemy_drop_exp_unit.gd`（两分支同步），覆盖：

1. 408 怪全量不变量（掉率/金币/池有效/正权重掉落/经验公式）；
2. 三类修复名单精确集合（32 空池 + 4 特殊 + 10 贪财鬼，合计 46、无重复）；
3. 经验公式各分支：正常 5×等级、低难度 5×等级×20；bonus 加算、负 bonus 封顶 0；level 0 / 负等级 / 高等级边界；
4. 连战 `loot_enemy` 等级与经验重写；
5. 重复调用幂等；表 19/33/45/46 行数不被补池逻辑改动。

## 三、分支差异保留核对（约束逐项确认）

| 约束 | 正常 `work_03_normal` | 低难度 `work_02_easy` | 核对结果 |
|---|---|---|---|
| 碎片掉落倍率 | `SOUL_FRAGMENT_DROP_MULTIPLIER=2`（`ground_loot_rules.gd:10`） | `=5`（`ground_loot_rules.gd:6`） | 保留 ✓ |
| `kill_experience` / `RewardBoostRules` | 无 | 有；×20（`ground_loot_rules.gd:30-31`、`reward_boost_rules.gd`） | 保留 ✓ |
| 攻击成长 | `HERO_LEVEL_ATTACK_GAIN=10`，HP 原线性（`combat_rules.gd`） | `=20`，HP ÷50（`combat_rules.gd`） | 保留 ✓ |
| 斗魂长按节奏 | `UPGRADE_HOLD_INTERVAL_SECONDS=0.05` / MS=50（`legacy_souls.gd:13-14`） | `0.01` / MS=10（`legacy_souls.gd:13-14`） | 保留 ✓ |
| 经验公式主体 | 5×等级、无折减 | 同主体，外层 ×20 | 一致 ✓ |

- 两分支 `domain/enemy_drop_rules.gd`、`domain/boss_rush_rules.gd` 内容一致（共享改动已同步）。
- 本次未触碰：`combat_rules` 成长常量、`legacy_souls` 节奏、`save_validator` 时长校验、元宝入口等低难度专属行。

## 四、测试命令与通过数

Godot：`/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64`

```bash
# 正常分支
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/D/work_03_normal -s res://docs/spawn_rework/tests/test_equipment_expansion_unit.gd --quit
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/D/work_03_normal -s res://docs/spawn_rework/tests/test_enemy_drop_exp_unit.gd --quit

# 低难度分支
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/D/work_02_easy -s res://docs/spawn_rework/tests/test_equipment_expansion_unit.gd --quit
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/D/work_02_easy -s res://docs/spawn_rework/tests/test_easy_boost_unit.gd --quit
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path accept/D/work_02_easy -s res://docs/spawn_rework/tests/test_enemy_drop_exp_unit.gd --quit
```

| 分支 | 测试脚本 | 通过 | 失败 | 说明 |
|---|---|---|---|---|
| 正常 | `test_equipment_expansion_unit.gd` | 65 | 0 | 既有 |
| 正常 | `test_enemy_drop_exp_unit.gd`（本次新增） | 79 | 0 | D 域 |
| 低难度 | `test_equipment_expansion_unit.gd` | 65 | 0 | 既有 |
| 低难度 | `test_enemy_drop_exp_unit.gd`（本次新增） | 80 | 0 | D 域（含 ×20 断言，多 1 项） |
| 低难度 | `test_easy_boost_unit.gd` | 78 | 10 | 10 失败均为存档往返/校验环境受限，经验 ×20 断言全部通过（见 §六） |

原始日志：`out/logs/`（`normal_*.log`、`easy_*.log`）。

> 备注：headless 环境缺少部分 `assets/**` 预加载资源，启动时有 `Preload file ... does not exist` 的 SCRIPT ERROR 警告；该现象在基线即存在，不影响规则脚本与测试结果，不属于本次改动引入。

## 五、轮2_B 报告续跑核对结论

续跑脚本与原始输出存放：`out/_rerun_B/`；汇总日志：`out/round2B_rerun.txt`。

### 5.1 可复现且一致（静态基线，修复前）

| 指标 | 报告值 | 续跑值 | 一致 |
|---|---|---|---|
| 表 4 怪物总数 | 408 | 408 | ✓ |
| 经验 ≤0 | 20 | 20（[273-277,344-353,391-395]） | ✓ |
| 经验 ==1（塔怪） | 97（11 boss + 86 普通） | 97（11 + 86） | ✓ |
| 空池引用 / 无链接 | 32 / 14（合计 46） | 32 / 14（合计 46） | ✓ |
| 金币零掉落 | 0 | 0 | ✓ |
| 三重交集（无池 且 经验≤0 且 金币零） | 0 | 0 | ✓ |
| 表 17 池数 | 582 | 582 | ✓ |
| 干净样本拟合 30L+170 | n=278，R²=0.9670 | n=278，R²=0.9670 | ✓ |
| tables.bin sha256 | 05faa640…2636eee | 05faa640…2636eee | ✓ |
| `exp_fit.py` / `extra_stats.py` / `mapping.py` 输出 | 原始 `*_out.txt` | 与原始内容一致（仅行尾 CRLF 差异） | ✓ |

### 5.2 报告内部差异（笔误）

- **[D-B1]** 报告 §1/§4.3 写“35 个首领敌人链接”，`verify_B.py` 复算实际 **31**（差异 −4）；报告 §4.3 表内逐条列出的亦为 31 行，“35”系笔误。建议汇总时改为 31。

### 5.3 报告遗漏（`verify_B` 已算、正文未记录）

- **[D-B2]** 5 个真孤儿空池 187/188/189/190/580：敌人与关卡表均未引用。
- **[D-B3]** 71 个池内存在重复 item 链接（`verify_B` V4 `dup_pools`），报告未提及。
- **[D-B4]** §3.1 列 13 只 L51 异常（62-66,118-121），与 `verify_B` 剔除集一致，无冲突。

### 5.4 相对修复后现状已过时 / 已闭环项（报告分析的是修复前静态基线）

- **[D-B5]** §3.2 的 97 只塔怪 exp=1、§4 的 46 只无掉落名单、§3.1 的 20 只 exp≤0，均为修复前静态基线；本轮运行时已全部改写为 408 怪掉率/金币/池有效、`[22]=5×max(0,level)`。
- **[D-B6]** §6.5 建议的“保留等级差折减”方案已被新需求否决；现行经验不再按英雄等级差折减。
- **[D-B7]** §8.4 开放问题“道具/血球是否给经验”：本轮按口径统一为 5×max(0,level)，该开放项闭环。
- **[D-B8]** §7.2 建议的职业/等级池映射与最终实现有出入：实现以同等级材料池兜底，个别目标池号与建议不同（如 275→5、347/352→50、396-398→67），报告未记录最终实现选择。

> 说明：轮2_B 报告在 `equip_docs` 中只读，本线程未修改；以上差异与遗漏由 Organizer 汇总后统一更新报告。

## 六、移交项（本线程未越权改动）

1. **装备职业条件概率抽选（C 主导）**：现行 `boss_rush_rules.gd:182` 对品质 5/6/7 仍硬过滤 `values[8] != role`（只掉本职业）；`ground_loot_rules.gd:59,61` 为强制本职业过滤 + 本职业权重 ×3。
   - 新口径（已确认澄清）：**在一件装备已按品质/类别抽中之后**，再按条件职业分布抽职业——当前职业 1/2，另外三职业各 1/6；抽中职业后在该职业候选内做“未拥有优先”（该职业有未拥有则只抽未拥有，全拥有才回退随机）。
   - **不得**把职业权重乘到掉率上；品质/类别概率（绿 15%/粉 10%/红 5%/金 15%/橙 20%/碎片等）与装备总掉率保持不变。
   - 需同步排查其它装备掉落路径（`ground_loot_rules.select_good`、`settlement_rules.gd:111` 复用的两条 `select_good`）是否存在只过滤本职业逻辑。
2. **低难度存档往返/校验失败（A/E 域，环境受限）**：`test_easy_boost_unit.gd` 10 个失败均为 `SaveValidator`/`SaveStore` 存档 JSON 往返、`commit/open` 重开、旧档兼容校验，headless 下 `user://` 写受限/场景位置校验落空；经验 ×20 相关断言（同脚本 :19-40）全部通过。需在可写用户目录环境复跑。
3. **其它非本领域既有测试失败（C/E 域）**：正常副本 `test_soul_fragment_drop_unit` 44/2、`test_level_uncap_unit` 47/6、`test_gate_unit` 启动即参数类型错误；本线程未改动这些领域源码（副本与基线 `.gd` 内容无“differ in”差异），交由对应线程复核。

## 七、改动文件清单与交付物

### 7.1 本次功能性改动（隔离副本内）

| 文件 | 分支 | 类型 | 说明 |
|---|---|---|---|
| `docs/spawn_rework/tests/test_enemy_drop_exp_unit.gd` | 正常 / 低难度 | 新增测试 | D 域全量不变量、修复名单、经验公式分支、连战经验、幂等与关卡表不被改动 |

> **源码一致性自审（硬约束核对）**：逐文件 `diff -rq` 规范基线与隔离副本，两分支均**无任何 `.gd` / `.gdshader` 源码内容差异**；相对基线的唯一新增文件即上表测试脚本。
> 本轮未改动任何原游戏既有逻辑、未做顺手修复或重构；经验/掉落口径均为验收基线中已存在的实现，本线程只做独立核对与测试补强。
> 过程中为 headless 解析类名重新生成过低难度副本的 `.godot` 全局类缓存（运行时缓存，已按补丁命令 `--exclude=.godot` 排除）；曾被编辑器扫描顺带生成的 70 个 `.uid` / `.import` / `.translation` 旁车文件已全部移除，补丁内 0 条此类产物。

### 7.2 交付物绝对路径（`out/`）

- 报告：`/home/user/XYDS_work/equip_20261221/accept/D/out/report.md`
- 轮2_B 续跑日志：`/home/user/XYDS_work/equip_20261221/accept/D/out/round2B_rerun.txt`
- 正常分支补丁：`/home/user/XYDS_work/equip_20261221/accept/D/out/patch_normal.diff`
- 低难度分支补丁：`/home/user/XYDS_work/equip_20261221/accept/D/out/patch_easy.diff`
- 续跑脚本与原始输出：`/home/user/XYDS_work/equip_20261221/accept/D/out/_rerun_B/`
- 测试日志：`/home/user/XYDS_work/equip_20261221/accept/D/out/logs/`

补丁生成命令（按约定）：

```bash
diff -ruN --exclude=.godot --exclude=.git /home/user/XYDS_work/equip_20261221/work_03_normal /home/user/XYDS_work/equip_20261221/accept/D/work_03_normal > out/patch_normal.diff
diff -ruN --exclude=.godot --exclude=.git /home/user/XYDS_work/equip_20261221/work_02_easy /home/user/XYDS_work/equip_20261221/accept/D/work_02_easy > out/patch_easy.diff
```
