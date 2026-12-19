# C 线程签署意见 · 讨论第 2 轮（consensus_draft.md）

- 审阅对象：`/home/user/XYDS_work/audit_20261220/consensus_draft.md`
- 依据：`discussion_C.md`、`discussion_C.json`、`off_gate_audit.json`、`special_arena_probe.json`（226 场双轨反事实 + 特殊场次真实 entry_plan 读回）
- 红线：本轮未改源码、未 commit/push、未启动图形游戏、未触发构建。

## Q1 根因与 V1 修复 —— 同意（附保留项）

- **同意主因判定**：R10 owner gate 默认开启，把多 CF 房内未命中 hero raw19 的 CF 整组永久压制；这些组本是后续波次。**同意放大/掩盖判定**：R12 把 owner-blocked 子怪排除出 remaining、首领登记与出口派生，owner 组清完即 `remaining=0` 提前 cleared。
- **反事实支撑**：gate=false 双轨复算 226 场/2281 怪，ON 可达 1286、OFF 可达 2188，恢复 902 只；**off-lost=0**，前两章普通房无新增漏刷/额外提前 cleared；437 个 CF 几何框 0 空框/退化框。归属门锁 903（N 18 / E 0 / L 518 / T 367）与文档基线一致。
- **同意 V1 修复方向**：默认 false、撤销 owner-based 清房/首领/出口排除、可出场怪全部计入 remaining、未清完不得 cleared。
- **保留项（不阻塞签署，但须随修复落地验证）**：
  1. owner 门是否忠实原版 .so 语义仍未闭环（H1/H5），V1 以 r8-1 旁路口径为基线；
  2. 75 只 mode3 连锁 + 部分 mode2 走位框是静态扫掠待证项，需实机按真实击杀顺序/走位确认可达；
  3. 共享出口 s75/a14 仍应由可触发 owner CF 关门释放，不应被派生放行。

## Q2 开关默认 false + 保留 hidden override 排除 —— 同意

- **同意**：保留 `set_cf_hero_owner_gate` 开关与谓词供显式对照测试，默认值 false；`is_clear_excluded` 只保留 `is_default_hidden`（hidden_orphan/dead_hidden/dual 原语义），owner-blocked 不再排除。
- 数据核对：库内默认隐藏 override 共 **18 只**（N 2 / L 15 / T 1），关门后仍按设计隐藏；除这 18 只外不应再有任何怪被排除出清房/首领计数。
- **一处数据更正**：草案 §15 写「另 1 只默认隐藏 orphan」与全库口径不符，应为 **18 只默认隐藏**（塔 1 只是其中之一），建议共识表按 18 修正。

## Q3 倒计时 special 三模式（money / god_fight / boss_rush）—— 本轮不改，单列后续验证

- **本轮不纳入改动**。可证伪证据：`SpawnGate.applies()`（`spawn_gate.gd:97-100`）按 SPECIAL_KINDS 排除并再判 `BossRushRules.active`；真实 entry_plan 重建状态加载 Arena，money 289、god 227/233、rush 239 的 `gate_present` 均为 false，门控/R12 对其不生效。它们的出怪/结算由计时归零（money/god m1）、击杀清房（god m0）、回合首领注入与 rush_exit 推进（boss_rush）驱动，与主线 owner gate 是两条路径。
- **探针现状**：headless 静态 tick 不触发击杀/补波/回合推进，本轮未在 special 复现「后续怪不刷/提前过关」；这是探针局限，不能反证真机无此问题。
- **后续验证项（与主线 V1 分开，不阻塞主线合入）**：
  1. money 287–291：击杀后 `_respawn_money_wave()` 补波次数与快照覆盖、计时归零结算是否正确；
  2. god_fight：m0 224/227/230/274/280/320 击杀清房、m1 233–238/277–279/323–324 生存超时结算与出口；
  3. boss_rush 239：当前回合首领注入、rush_exit 后 `round+1` 重载、末回合回城；
  4. 若实机在 special 复现漏刷/提前过关，再按计时/回合/注入路径另立专项，不与主线 owner gate 修复混修。

## 签署结论

C 线程：**同意 Q1 根因与 V1 方向、同意 Q2 口径、同意 Q3 本轮不改 special 并列后续验证**；待办数据更正（隐藏 1 只 → 18 只）与 §Q1 三项实机保留项请在终版共识中注明。
