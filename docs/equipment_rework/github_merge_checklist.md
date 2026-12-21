# GitHub 合并与推送检查清单（轮3，草稿）

> 用途：汇总助手合并生产改动、双分支提交与 push 前逐项核对。本清单不执行提交/推送动作；命令为建议步骤，最终由汇总线程在对应仓库副本执行。
> 仓库：https://github.com/lwhh1/DSWS
> 分支：正常 `feature/original-spawn-system`；低难度 `feature/easy-yuanbao-exp20`
> 上一轮基线：正常 `adfff94d48d70f260946b6e1bb3e23cefa949df5`、低难度 `c927d402f6a092e2c345fc641d2771520ec9dfcd`。

---

## 0. 提交前基线核对

- [ ] `git fetch origin` 后核对远端两分支 tip，确认以远端最新为基（未强推、未改写历史）。
- [ ] 正常副本基线 = `adfff94d…`；低难度副本基线 = `c927d402…`；不一致先对齐再改。
- [ ] 本轮未改动 `tables.bin`（`assets/compiled/tables.bin` 不纳入提交，见 §1.2）。
- [ ] 未启动游戏实机；所有结论来自 headless 规则/单测/表数据复核。

## 1. 提交范围检查

### 1.1 允许纳入（白名单）

- [ ] 本轮实际改动的生产脚本（`domain/`、`content/`、`presentation/`、`services/` 下 `.gd` / `.gdshader` / `.tres` 等）。
- [ ] **新增生产脚本/着色器对应的 `.uid` 侧车**：现有仓库已跟踪生产 `.gd.uid`、`.gdshader.uid` 等（正常分支已跟踪 153 个 `.uid`）；新增生产文件必须补齐同名 `.uid`。
- [ ] 本轮新增/修改的测试脚本（`docs/spawn_rework/tests/test_*.gd`）；**测试脚本的 `.gd.uid` 侧车现有仓库未跟踪，不要提交**（核对：现有测试目录跟踪 `.uid` 数 = 0）。
- [ ] 文档：`docs/equipment_rework/` 下本轮新增/更新的 `.md`、验收证据脚本与日志（与上一轮目录惯例一致）。
- [ ] 本轮文档草稿合并后目标路径：
  - `docs/equipment_rework/完成汇报与问题处理总纲_20261221.md`（更新稿）
  - `docs/equipment_rework/装备系统改造说明_红装_掉落_套装_20261221.md`（追加第 11 节）
  - `docs/equipment_rework/00_共识汇总_装备系统复核_20261221.md`（追加验收后说明）
  - `docs/equipment_rework/轮3_高等级掉落等级_套装循环_数值延续_与_升级回血_说明.md`（新增）
  - 验收证据目录：`docs/equipment_rework/final_verification/` 与/或 `acceptance_20261221/` 下本轮新日志。
  - 追加项文档：`docs/equipment_rework/轮3_追加项_非套防具补套与武器特效实战生效_说明.md`（新增，含对照表模板）。
  - 追加项2 文档：`docs/equipment_rework/轮3_追加项2_套装完整性矩阵_周期掉落规则_武器绑定验收.md`（新增，含完整性矩阵/边界表/绑定模板）。
  - 追加项3 文档：`docs/equipment_rework/轮3_追加项3_斗神连战移除橙装与概率重分配.md`（新增，含旧新概率对照/验收项）。

### 1.2 禁止带入（黑名单，核对未被 `git add`）

- [ ] `.godot/` 目录（全局类缓存/编辑器缓存，`.gitignore` 已排除）。
- [ ] `*.translation`（翻译导出产物，`.gitignore` 已排除）。
- [ ] `*.import`（资源导入侧车，现有仓库未跟踪；不要新增跟踪）。
- [ ] `assets/compiled/tables.bin`（**不可改、不可提交**；现有仓库未跟踪）。
- [ ] `*.log`、临时输出 `*.txt` / `*.out`（除测试目录既有基线输出文件外，新增临时日志不入库）。
- [ ] `build/`、`*.ipa`、`*.apk`、`*.pck`、`*.zip` 构建产物。
- [ ] `run.bat`、`tool_*.gd`、`verify_unlock.gd`、`_sanity*`（`.gitignore` 排除项）。
- [ ] 本地编辑器/系统临时文件（`.DS_Store` 等）。
- [ ] 测试/探针脚本之外的临时调试脚本、临时场景文件。

### 1.3 范围自检命令（在各自副本执行，人工核对输出）

```bash
# 查看本轮待提交文件清单（暂存后）
git status --short
git diff --cached --name-only

# 黑名单兜底扫描：下列命令应无输出
git diff --cached --name-only | grep -E '\.godot/|\.translation$|\.import$|tables\.bin$|\.log$|\.ipa$|\.apk$|\.pck$|\.zip$'
git diff --cached --name-only | grep -E 'docs/spawn_rework/tests/.*\.uid$'   # 应为空（测试 .uid 不入库）
```

## 2. 双分支同步核对

### 2.1 共享改动必须双分支一致

- [ ] 装备/掉落/套装/红装/升级规则中本轮共享改动，两分支文件内容一致（提交后可比对哈希）。
- [ ] 文档三份主稿 + 轮3 技术说明在两分支 `docs/equipment_rework/` 下内容一致。
- [ ] 新增生产 `.uid` 侧车两分支同名同内容。

### 2.2 分支专属差异必须保留（不得被覆盖）

- [ ] 碎片倍率：低难度 5 / 正常 2（核对既有测试断言 `test_soul_fragment_drop_unit.gd`）。
- [ ] 英雄成长：正常 +10 攻/+5 防；低难度 +20 攻/+5 防。
- [ ] HP：正常线性；低难度 HP÷50。
- [ ] 斗魂：正常 50ms；低难度 10ms。
- [ ] 经验：正常 5×怪物等级；低难度外层 ×20。
- [ ] 元宝福利、`domain/reward_boost_rules.gd` 等低难度专属文件保留。
- [ ] 低难度专属测试保留：`test_easy_boost_unit.gd`、`test_easy_boost_integration.gd`、`test_hero_level_stats_unit.gd` / `test_hero_level_stats_integration.gd`；正常专属：`test_normal_hero_level_stats_unit.gd`。
- [ ] 上一轮记录的 12 个跨分支差异文件（combat_rules、ground_loot_rules、combat_arena、combat_soul、legacy_confirmation、legacy_hero_power、legacy_hud、legacy_souls、legacy_store、main、purchase_service、save_validator）不被本轮顺手改齐。

### 2.3 同步自检

```bash
# 两副本分别查看本轮改动文件清单
git diff --name-only <基线哈希>..HEAD

# 共享文件双分支哈希比对（示例，替换路径）
sha256sum domain/boss_rush_rules.gd   # 两分支共享文件应一致
```

### 2.4 追加项专项核对（补套 / 武器特效）

- [ ] 武器保持无套装链接（`values[30]` 非 `[13,set_id]`），不计入防具套数。
- [ ] 非套防具补套仅挂防具；套装 ID 复用既有或新分配，不重排既有静态行。
- [ ] 武器特效按物品 ID 确定性分配；重复加载/存档往返后效果 ID 一致。
- [ ] 面板分支：武器详情不显示防具套装；防具面板不串武器特效。
- [ ] 每条新增效果在对照表留「战斗实现位置 + 自动化测试证据」，无假文案。
- [ ] 已核实无粉色武器（静态 q6 武器 0；运行时粉装不复制武器）。

### 2.5 完整性与周期专项核对

- [ ] 每套四部位（胸/肩/腰/靴）齐全；旧 set 20/21/32/43 两组共 8 行额外旧成员存在且可获取（非触发必需）；新增套不单件成套。
- [ ] 套装 2/3/4 件三档累加：2 件仅 2 档、3 件 2+3、4 件 2+3+4；同 set_id 才计数；混穿不同套无效；不足 2 件无效；重复件/武器不计入防具件数。
- [ ] 每套 2/3/4 档效果非空、互不相同、真实结算；面板按已穿件数高亮（4 件时三档均高亮）。
- [ ] 每职业每 10 级档套装数 ≤4（静态峰值 3、运行时档6=4）；超档/缺档已列证据。
- [ ] 套装档位+60 周期过滤在地面/连战/抽卡/结算各路径一致；档外零掉落；跨周期同档可掉。
- [ ] 武器/非套防具走怪物等级匹配，不混入套装档位循环。
- [ ] 新增套装/特效命名为西游斗神风格，未沿用蜘蛛侠等旧外来命名（旧数据旧名旧 ID 保留）。

### 2.6 连战移除橙装专项核对

- [ ] 连战 `loot_pool` 白名单与类别数组不含 q3；`category()` 兜底不再返回橙。
- [ ] 两套常量：多人 20/15/35/20/0/10；单人 20.25/13.25/36/20.25/0/10.25；合计 100%，碎片不变。
- [ ] `legacy_god_fight.gd` 两行文案无橙装、与常量逐项一致。
- [ ] 仅连战范围；地面池/抽卡 q3 链接未被误改；职业条件概率与总掉率不回归。

## 3. 全量测试记录清单

> 测试环境：Godot 4.7.2 headless；不启动实机。结果登记到 `docs/equipment_rework/final_verification/test_summary.tsv`（列：script / branch / exit / passed / failed / elapsed_s / status / note）。

### 3.1 本轮回归（占位，执行后回填）

| 脚本 | 分支 | 通过 | 失败 | 超时 | 状态 | 备注 |
|---|---|---|---|---|---|---|
| 【待填：高等级掉落等级匹配定向测试】 | 正常/低难度 | 【待填】 | 0 | 0 | 【待填】 | 场景 B1-B4 |
| 【待填：套装循环档位定向测试】 | 正常/低难度 | 【待填】 | 0 | 0 | 【待填】 | 档位映射 |
| 【待填：升级回满血定向测试】 | 正常/低难度 | 【待填】 | 0 | 0 | 【待填】 | 含连续升级/高等级 |
| 全量回归（正常） | 正常 | 【待填】 | 0 | 0 | 【待填】 | 脚本数 【待填】 |
| 全量回归（低难度） | 低难度 | 【待填】 | 0 | 0 | 【待填】 | 脚本数 【待填】 |
| 存档往返 | 两分支 | 【待填】 | 0 | 0 | 【待填】 | 合成旧档往返 |

### 3.2 既有测试基线（上一轮结果，回归不得退化）

- 正常：17 脚本，1262 通过 / 0 失败 / 0 超时；低难度：20 脚本，1397 通过 / 0 失败 / 0 超时。
- 跳过脚本：`compile_spawn_runtime.gd`、`probe_keyboard.gd`（非断言编译/键盘探针）；`probe_b_audit.gd` 为审计探针（非 `test_` 前缀）。
- 单测命令模板：

```bash
timeout 180 /home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64 \
  --headless --path <项目根> -s res://docs/spawn_rework/tests/<脚本>.gd --quit
```

### 3.3 测试记录归档

- [ ] 全量 stdout/stderr 与 import 日志归入 `docs/equipment_rework/final_verification/`（与上一轮惯例一致）。
- [ ] `test_summary.tsv` 本轮各行状态 = PASS / SKIP；失败/超时需在 note 说明归因。

### 3.4 实战生效对照表验收（最高优先级）

- [ ] 对照表逐条覆盖：效果清单 / 文案 / 触发条件 / 数值 / 战斗实现位置（文件:函数）/ 自动化测试证据。
- [ ] 每条特效在模拟战斗中真实结算（属性增量/伤害概率/控制命中），断言非空。
- [ ] 确定性分配一致性、面板不串显、套装件数不含武器，均有对应用例。
- [ ] 对照表文档路径：`【待填：docs/equipment_rework/...】`；缺实现位置或测试证据的条目标记未验收。

### 3.5 完整性与周期验收矩阵

- [ ] 四部位齐全 / 三档累加生效（2/3/4 件）/ 档外零掉落 / 跨周期同档可掉 / 同档四套全件覆盖 / 战斗真实触发，逐项有对应用例与通过数。
- [ ] 武器特效绑定表每条含可掉武器 ID+名称、机制 type/数值、实现位置、测试证据。
- [ ] 验收矩阵文档路径：`【待填】`；未决项 C1-C6 口径已回填。

### 3.6 连战移除橙装验收

- [ ] 多种子模拟：q3 掉落 = 0；保留品质频率符合 §3 新表；两套常量合计 100%。
- [ ] 单人/多人分别生效；UI 文案对账；职业概率与总掉率不回归；双分支一致。
- [ ] 验收文档路径：`【待填】`；未决项 Q1-Q3 口径已回填。

## 4. 提交与推送步骤（建议）

### 4.1 正常分支副本

```bash
git fetch origin
git checkout feature/original-spawn-system
git pull --ff-only origin feature/original-spawn-system
# 确认本轮改动已就位后：
git add <白名单文件/目录>
git status --short                 # 按 §1.3 自检
git commit -m "feat(equipment): 高等级掉落等级匹配/套装档位循环/数值延续外推/升级回满血（含报告）"
git push origin feature/original-spawn-system
```

### 4.2 低难度分支副本

```bash
git fetch origin
git checkout feature/easy-yuanbao-exp20
git pull --ff-only origin feature/easy-yuanbao-exp20
git add <白名单文件/目录>
git status --short
git commit -m "feat(equipment): 高等级掉落等级匹配/套装档位循环/数值延续外推/升级回满血（含报告）"
git push origin feature/easy-yuanbao-exp20
```

### 4.3 推送后验证

- [ ] `git log --oneline -3` 记录两分支本轮提交哈希（回填总纲/说明占位符）。
- [ ] 远端核对：两分支 tip 与本地一致；未出现新的黑名单文件被跟踪。
- [ ] 文档占位符回填：正常/低难度提交哈希、测试脚本数与通过数、证据日志路径。
- [ ] 总纲第七节、改造说明第 11 节、共识汇总补充、轮3 技术说明 §7.1 中所有 `【待填】` 替换完毕。
- [ ] 待确认问题 Q1-Q7 已有用户/汇总口径；未决项保留在总纲剩余风险章节，不带入已验收结论。

## 5. 占位符回填清单（汇总助手最终替换）

- [ ] 正常分支本轮提交哈希
- [ ] 低难度分支本轮提交哈希
- [ ] 正常/低难度测试脚本数、通过、失败、超时
- [ ] 新增/补强测试脚本名与各自通过数
- [ ] 验收证据日志路径
- [ ] 本轮实际改动文件清单（双分支同步 / 分支各自）
- [ ] 待确认 Q1-Q7 口径结论
- [ ] 需求 A 补套清单（套装/件 ID、中文名、套装 ID 来源、效果类型/数值/实现位置/测试证据）
- [ ] 需求 B 武器特效映射表（30~60 条：武器 ID ↔ 特效名/描述/类型/数值/触发条件/确定性规则/实现位置/面板位置/测试证据）
- [ ] 实战生效对照表文档路径与逐条验收结论
- [ ] 新增套装完整性矩阵（四部位成员 ID/品质/等级/档位/可掉落路径 + 2/3/4 档效果来源/实现位置/测试证据）
- [ ] 各掉落路径档位+周期过滤落地位置与用例
- [ ] 武器特效绑定表 30~60 条（武器 ID ↔ 特效/type/数值/路径/实现/证据）
- [ ] 完整性与周期验收矩阵结果（四部位/三档累加/档外零掉落/跨周期/四套共存/真实触发）
- [ ] 连战移除橙装：两套常量新值、白名单/兜底/文案落地确认，橙=0 与频率上升用例证据
- [ ] 单人小数取整口径、兜底返回、类别数组结构（Q1-Q3）结论
