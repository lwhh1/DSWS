# B 线程签署意见（第 2 轮共识草案）

- 审阅对象：`/home/user/XYDS_work/audit_20261220/consensus_draft.md`
- 约束：未改源码、未 commit/push、未启动游戏、未触发构建。

## Q1：是否同意根因与 V1 修复？

**有条件同意。**

- 同意主因判定：R10 owner gate 默认 ON，把多 CF 房内未命中 hero raw19 的 CF 整组永久压制；R12 owner-blocked 排除出清房/首领/出口派生，掩盖为"提前过关"。代码证据与本线程 `B_runtime_code_audit.md` §4、§7 一致；903 只锁定量与 A/C/D 对账闭合。
- 同意 V1 方向：默认关回旁路（与 r8-1 数据契约 `cf_hero_owner_gate=false` 一致），撤销 R12 owner-blocked 排除。
- 保留意见（不阻塞签署，需在修复后复测）：
  1. owner gate 原版忠实性尚未闭环（H5/raw19 语义/写者缺失）；V1 是与数据契约一致的保守修复，若后续原版对照证明归属门忠实，需凭开关切回并重新评估 R12 排除。
  2. 条件门可达性未实测：mode2 进框、mode3 血量阈值、dual 父死、entry grace 96px、相机矩形，撤门后需按几何探针复核，避免从"提前过关"转为"卡住不过关"。
  3. 草案 §4.2 措辞"hidden_orphan/dead_hidden/**dual** 原语义"需修正：代码中 dual 子怪**不属于** hidden override（`spawn_gate.gd:321-325` 仅认 hidden_orphan/dead_hidden；L351-352 注释明确不含 dual_gated children）。dual 保持原语义——父怪死亡触发、计入清房，不得纳入排除。
  4. 名字前缀 `e` 漏计清房（`combat_arena.gd:555`、`stage_rules.gd:119-120`）是独立于 owner gate 的嫌疑项，V1 不改动它；另立探针统计非 boss、非 e 前缀怪占比。
- 数据口径小差异（不影响结论）：各线程对"第 3 章后"分组的怪数/排除数略有出入（如 457 vs 518），实施前以 `master_table.csv` 全量对账一次。

## Q2：是否同意保留 switch/谓词默认 false + hidden override 排除？

**同意。**

- `CF_HERO_OWNER_GATE_DEFAULT=false`，保留 `set_cf_hero_owner_gate()` 开关与 `is_cf_owner_blocked/is_owner_blocked_enemy` 谓词，供显式 gate=true 对照测试。
- `is_clear_excluded` 仅保留 `is_default_hidden`（hidden_orphan/dead_hidden）；owner-blocked 与 dual 均不进排除。
- 保留项确认：R10 mode2 一次性闩、rec15=1 相机世界矩形；R11 entry grace 96、snapshot v5 与 v1–v4 迁移；round/结算/存档 schema 不变。
- 旧快照兼容：v5 格式不动，无需迁移；gate=true 期间落盘的 triggered/closed/released 陈旧状态需在恢复路径复测。

## Q3：倒计时 special 三模式本轮是否改动？

**本轮不改，代码冻结；列为后续专项验证项，不并入 V1。**

- 依据：money/god_fight/boss_rush 在 `SpawnGate.applies()` 即被排除（`spawn_gate.gd:97-100`），门控与 R12 排除对其不生效；现有 headless 探针未复现其漏刷，候选问题均未运行证实。
- 本轮不修改 `money_stage_rules.gd`、`god_fight_rules.gd`、`boss_rush_rules.gd` 及 arena 计时/回合路径。
- 后续验证项（V1 合入后单独开探针，真实 entry_plan 状态）：
  - P-S1 money（s287-291）：初始 `remaining`/`_money_wave` 清单与机器名前缀；击杀第一波后补发账是否闭合；超时结算。
  - P-S2 god_fight（表 33/34）：`map_row`/`entry_scene`/`return_scene` 完整性；ticks 初值与递减；mode0 三房间连锁转移；帧数 0 无计时分支。
  - P-S3 boss_rush（s239）：真实 `rounds/round/attributes` 下注入 Boss 数 = `group_size(mode)`、首领登记、`rush_exit` 回合推进、终回合回城。
  - P-S4 表 34 缺失行（scene=-1）核对。
- 若专项探针定位到独立缺陷，再按单模式提交修复；实机观感由用户启动游戏验证，本线程不代启。

## 签署结论

Q1：**有条件同意**（附 §Q1 保留意见与 dual 措辞修正）；Q2：**同意**；Q3：**本轮不改，冻结代码，走后续专项探针**。
