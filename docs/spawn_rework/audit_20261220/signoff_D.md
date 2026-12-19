# D 路签署意见（讨论第 2 轮）

> 线程 D（镇妖塔专项）；仓库 `/home/user/XYDS_work/final/DSWS_01_源代码`，HEAD `ceb9e0a2fd0a01af92f62a8f3dacf0a29a28bdcf`；本轮只读，未改源码、未 commit/push、未启动游戏、未触发构建。
> 对照草案：`/home/user/XYDS_work/audit_20261220/consensus_draft.md`。

## Q1 · 根因与 V1 修复：**同意**

- 同意草案统一根因：主因 = Round10 owner gate 默认开启，把多 CF 房内未命中 hero raw19 的 CF 整组永久压制（这些组本是后续波次）；放大/掩盖 = Round12 排除出清房/首领/出口派生，导致提前过关。
- 同意 V1 修复方向：`CF_HERO_OWNER_GATE_DEFAULT` 回退 false；撤销 R12 owner-blocked 排除（清房计数、首领登记、出口派生）；出口仅由无 CF 槽或实际 CF 关门释放。
- 补充一条不影响共识的保留项（事实依据：`d2.json` / `combat_arena.gd:555`）：撤销 R12 排除后，塔内仍有 2 只 b 系重怪（s150 a7 `bHeiwuchang`、s219 a22 `bLongwangHard`）按既有 `counts_for_clear` 规则（boss_actor 或 machine 名 e 前缀）不计入 remaining；这是 machine 名/首领判定规则本身，不是 R12 排除，修复时不要把它们当排除项恢复。orphan s164 a11 为 hidden override 恒隐，同意保留排除。
- 前置风险已在草案 §2 覆盖：回退前/同步落地时需保证可出场怪可触发、可击杀，避免 counting 组堵 remaining 与出口槽的旧 soft-lock 回归。

## Q2 · 开关/谓词默认值与 hidden override：**同意**

- 同意保留 `set_cf_hero_owner_gate` 开关与 owner 判定谓词，默认 false（r8-1 数据契约基线），显式 gate=true 保留作对照测试用例。
- 同意 `is_clear_excluded` 只保留 `is_default_hidden`（hidden_orphan / dead_hidden / dual 原语义）；owner-blocked 不再作为排除谓词。
- 同意出口派生放行规则删除：出口仅由无 CF 槽或持有 CF 实际关门释放；共享出口 s75 a14 任一侧关门即释放的现有代码路径保留。

## Q3 · 倒计时 special 三模式：**本轮不改**

- 理由：money / god_fight / boss_rush 经 `SpawnGate.applies()` 排除，不建门控（`spawn_gate.gd:97-100`）；门控与 R12 排除对其不生效，主线 owner gate 修复不涉及它们。现有探针未复现其漏刷，也无静态证据证明漏排，本轮纳入改动缺乏依据。
- 后续专项验证项（不在本轮实施）：
  1. money（s287–291）：带完整 `active_stage.kind="money"` 状态长时 tick，核对 `_money_wave` 补发波次落地数量与 `remaining/_spawned/_spawn_total`、ticks 归零结算；
  2. god_fight（23 场）：构造含 `map_row` 的完整 stage，走 `has_room` 多房链，核对各房首领生成、`god_fight_ticks` 递减与超时/胜利结算；
  3. boss_rush（s239）：构造含 `rounds/round/attributes` 的完整 state，核对 id 100+ 首领注入数量与顺序、rush_exit 回合推进、final_round 结算；
  4. 以上均需实机/原版录像对照闭环后再决定是否改动。

## 签署结论

- Q1：同意根因与 V1（附 §1 保留项）。
- Q2：同意开关默认 false、谓词保留、hidden override 排除保留。
- Q3：倒计时三模式本轮不修改；原因与后续验证项如上。
