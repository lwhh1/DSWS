# A 路签署意见 · 共识草案第 2 轮（只读，未改源码）

> 对照：`consensus_draft.md`、本路 `A_data_audit.md`、`discussion_A.md`、`scene_rows.json`、`master_table.csv`。

## Q1 是否同意根因与 V1 修复

**同意。** 根因（Round10 owner gate 默认开启整组压制非 owner CF；Round12 owner-blocked 排除出清房/首领/出口派生导致提前过关）与 A 路静态数据一致：903 只被挡（主线 536 + 塔 367），非 owner 组自带框/子怪/出口槽，属后续波次；排除索引错位/串表、塔专用生成器缺失、mode1/2/3/5 本体的判断 A 路复核无误（type27 集合与 runtime 0 差异，130 个 type31 附属体已正确排除）。

**两点备注（不影响通过，建议落文档时对齐口径）**：
1. 草案 §口径 5 把"前两章挑战"记为 0；A 路数据中 s20（龙宫前殿3）CF8/CF22 组 14 只被挡（含首领 a3、a18）。草案 518 桶已含这 14 只（18 + 518 + 367 = 903），仅标签归属问题，建议在共识中写明 s20 计入前两章挑战还是后段桶，避免复查时误判为漏算。
2. 门控怪总数草案 2281、A 路 2290，差 9 只属口径（是否含 type31 附属体/特殊模式），建议统一一个口径；阻塞总数 903 四路闭合。
3. 风险保留：归属门忠实原版（H1）未闭环，raw19 编辑器字段语义未证实。V1 以开关回退 + 显式 gate=true 对照用例兜底是对的；定稿前需实机双轨对照后段多 CF 房与塔层，确认非 owner 组参战无误判。

## Q2 是否同意保留 switch/谓词默认 false + hidden override 排除

**同意。**
- `CF_HERO_OWNER_GATE_DEFAULT` 回退 false，保留 `set_cf_hero_owner_gate` 开关与谓词供显式对照测试；
- 清房/首领登记/出口派生只保留 hidden override（hidden_orphan / dead_hidden / dual 原语义），owner-blocked 不再排除；
- R10 mode2 一次性闩、rec15=1 相机世界矩形、R11 entry grace 96、snapshot v5 与旧版迁移、round/结算/存档 schema 保留，与 A 路意见一致。

## Q3 倒计时 special 三模式本轮是否改动

**本轮不改。** 原因（数据/代码证据）：
1. money（s287–291）、god_fight（22 场）、boss_rush（s239）在 `SpawnGate.applies()` 被 `SPECIAL_KINDS` 排除，不建归属门；R10 owner gate、R12 owner-blocked 谓词对其不生效，本次回退不改变其行为。
2. 探针未复现三模式漏刷；场上 CF 与子怪挂接（v16）属 legacy 数据保留，实际走直出 / `_money_wave` 补发 / 倒计时结算 / boss_rush 回合注入。
3. 三模式与主线出怪是两套生成/结算路径，混改会掩盖各自问题。

**后续验证项（单列专项，不并入主线修复）**：
- 补跑 `logic/scripts.json` / scripts.bin 全量 opcode 扫描，确认主线/挑战房与特殊模式内无遗漏的定时命令（A 路脚本探针此前挂起，未取到直方图）；
- 在真实 entry_plan 状态下复现 money 补波节奏、god_fight 超时判定、boss_rush 回合注入（当前探针缺真实 rush route 状态，s239 两 BOSS 未注册，需二次核实）；
- 实机观察三模式倒计时结束/清房/出口行为，由用户启动验证。

## 结论

Q1 **同意**（附 2 项口径备注 + H1 风险保留）；Q2 **同意**；Q3 **不改，列为后续专项验证**。
