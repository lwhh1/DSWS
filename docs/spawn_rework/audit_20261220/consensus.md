# 出怪漏刷四线程审计与讨论共识（2026-12-20）

参与：A 数据审计、B 门控代码审计、C headless 模拟复现、D 镇妖塔专项。四路均提交报告、第1轮交叉质证、第2轮签署（同意 V1；B 为有条件同意并修正 dual 措辞）。

## 1. 范围更正
- 正常参考：仅前两章普通主线房（龙宫 quest1-6、地府 quest7-14，30 场/256 怪，kind=""）。
- 问题范围：前两章计时/挑战房、第3章以后所有普通房、倒计时/特殊模式房、镇妖塔。
- 波次定义：最先刷出=第1波；第1波状态/条件判定触发=第2波；第3/4波链式触发。

## 2. 主对比与量化
- 同一套 SpawnGate 代码，easy 与 normal 分支 0 行差异；无章节 if 分支。
- 门控 226 场/2281 怪（A 路含 type31 附属体口径为 2290，差 9 只为统计口径）。owner 门锁 903 只：前两章普通 18、前两章挑战 0（s20 归入第3章后主线/特殊主线标签）、第3章后 518、塔 367；hidden override 18 只（N2/L15/T1）。
- 前两章普通以单 CF 为主：唯一 CF 自动命中 hero raw19，其 mode1 第一波 + mode2/mode3 后续波次同链刷出，故正常。
- 第3章后/塔多 CF 房：仅 1 个 CF 命中 hero raw19；其余 CF 组在 `spawn_gate.gd:413-414` 永久早退，子怪恒隐，其 mode3 后续波随父 CF 一并不显；Round12 把它们从 remaining/首领登记/出口派生中排除（`combat_arena.gd:398-405, 548-556, 676, 1936-1937`；`save_validator.gd:393, 403-404`），owner 组杀完 remaining=0 即提前 cleared（`:789`）。
- 镇妖塔：无专用波次生成器；27 层全多 CF（22层3CF、5层4CF；86 CF）、mode5=0、15 只 mode2/mode3 全在被锁组；27 出口全在非 owner CF 槽。每层只亮 owner 组（第1波），其余 367 只锁死。
- 反事实 gate=false：226 场 OFF 可达 2188（ON 1286），恢复 902 只，off-lost=0；前两章普通无回归；437 CF 几何框 0 空/退化；剩余 75 只 mode3 静态扫掠待实际击杀链证实。
- 特殊模式 money(287-291)/god_fight(22 场)/boss_rush(239) 被 `SPECIAL_KINDS` 排除、不建 SpawnGate；门控/R12 不生效，现有探针未复现漏刷。本轮不改，列后续专项（money 补波、god 跨房/超时、rush 注入/回合推进、实机对照）。

## 3. 统一根因（已确认用于修复）
主因 = Round10 将 CF_HERO_OWNER_GATE_DEFAULT 设为 true，把多 CF 房内未命中 hero raw19 的 CF 整组永久压制；这些组本应是第2/3/4波。r8-1 数据契约默认 false 且 raw19 语义未闭环，原版忠实性仍待实机对照。
放大/掩盖 = Round12 将 owner-blocked 子怪排除出清房/首领/出口派生，导致提前过关。
非根因：数据索引错位/串表；镇妖塔专用生成器缺失；mode1/2/3/5 规则本身；R10 mode2 闩、相机矩形、R11 grace 96、snapshot v5。

## 4. 通过方案（V1，两分支相同应用，保留各自功能）
1. `spawn_gate.gd`：`CF_HERO_OWNER_GATE_DEFAULT=false`，保留开关与谓词供显式 ON 对照；`is_clear_excluded` 仅 `is_default_hidden`（hidden_orphan/dead_hidden）；`is_exit_released` 删除全槽 owner-blocked 派生放行，出口只由无 CF 槽或实际 CF 关门释放。
2. `combat_arena.gd`/`save_validator.gd`：owner-blocked 不再排除清房计数/首领登记；仅 hidden override 保持排除；dual 仍按其父怪死亡/条件规则，不归 hidden override。既有非 boss 且机器名不以 e 开头的怪（如塔 s150 a7、s219 a22）仍按既有 counts_for_clear 规则不计数，不属于本轮恢复项。
3. 保留：R10 mode2 一次性闩/相机矩形、R11 entry grace 96、snapshot v5 与 v1-v4 迁移、hidden override、存档 schema、各分支低难度/正常版专属改动。
4. 测试：更新 R10/R12 断言；新增/强化多 CF 房第1->2->3波链、塔第1->2->3->4波链、未杀完不 cleared、出口随 CF 关门、hidden override 保持隐藏、旧快照兼容、前两章普通回归；全量回归两分支。
5. 文档：新增审计/共识/修复说明并更新各分支 RESULT.md；分别 commit/push；不启动游戏/不触发构建，实机由用户验证。

## 5. 签署
- A：同意 V1；备注 s20 标签统一、总怪口径统一；风险 H1 待实机。
- B：有条件同意 V1；修正 dual 不属于 hidden override；e 前缀漏计另立探针。
- C：同意 V1；更正默认隐藏 18 只；75 只 mode3/部分 mode2/共享出口待实机。
- D：同意 V1；强调 s150 a7/s219 a22 按既有规则不计数，orphan s164 a11 保持隐藏。
- Q3 四路一致：money/god_fight/boss_rush 本轮不改，单列后续专项验证。
