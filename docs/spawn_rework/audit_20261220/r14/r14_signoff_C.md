# R14 六路签署 · C 线程（运行时模拟/量化）

- 基线：normal worktree `/home/user/XYDS_work/normal_wt` HEAD `1d9bbb7`；easy HEAD `2b068ad`；测试工程 `build/dsxy_normal`、`build/dsxy`。
- 约束：只读复核，未改源码、未 commit/push、未启动图形游戏、未触发构建。
- 依据产物：`r14_probes/r14_gate_raw.json`、`r14_probes/r14_sim.json`、`r14_probes/r14_chain_sim.json`、`r14_probes/cf_raw.json`；报告 `r14_C_runtime.md` §7A。

## 表态：**有条件同意（Conditional Approve）**

V14 的根因方向与 C 侧链语义模拟一致：当前 SpawnGate 没有武装位，gate=false 后所有 CF 在 grace 解除后直接按重合几何同帧触发；按「head 武装 → 前驱关闭接力武装后继 → 后继仍需自身几何命中」模拟，L/T 涌出量显著下降，抽象全杀模型下终态可达性不变。在下列条件项闭环前，不建议直接合入；条件项均为实现/测试层补充，不需要回退 V14 方向。

## 1. C 侧已复核通过的事实

| V14 主张 | C 侧复核结果 |
|---|---|
| 214 条 CF `raw[23]` 指向同房真 CF | 复核一致：569 CF 中 214 条→同房 CF，224 条 -1，130 条 short-raw（type31 附属体无字段），1 条指向其他（s302→id2，非敌人非 CF，按门处理 next_cf=-1） |
| 115 个多 CF 房，链头 owner == hero.raw19 115/115 | 复核一致：115 房 115 头，头 CF owner_gate 与 hero.raw19 全部相等，0 失配 |
| 单 CF 房自身即头 | 复核一致：111 个单 CF 房初始武装自身即可 |
| s158 环 2↔3 + 4→3，头=CF4（hero.raw19=4） | 复核一致：s158 hero19=4，入边仅 CF4 无头；遍历 4→3→2→3，3 已 closed 再武装 no-op 成立；s158 无 mode3 子怪，环内不存在跨环目标死锁 |
| v5 快照不增字段，restore 按 closed + 链头重算 armed | 可行：v5 已存 triggered/closed/mode3/mode2/entry_armed；armed = 链头 ∪ {closed CF 的后继}，可由 closed 集合重放，无需新快照字段 |
| 终态可达非隐藏怪数不变 | 抽象走位+全杀模型：current/chain 可达数一致 N254 / E108 / L1406 / T495；阻塞仅 18 只 override 恒隐（N2/L15/T1），两变体相同 |
| 链语义后 L/T 两步可见大幅下降、无一步全显 | 静态扫掠对照：L 96px 347→123、300px 788→333；T 96px 300→65、300px 469→117；满显@300 场 L 46→1、T 20→0；N 53→49 / 76→66，不回归 |

代表场景链语义可见数（静态 +x 扫掠，无击杀）：

| 场景 | 组 | 非隐藏 | 现码 96/300 | 链 96/300 | 可达（两变体） |
|---|---|---:|---|---|---|
| s20 | L | 20 | 8 / 8 | 2 / 2 | 20 / 20 |
| s111 | L | 8 | 0 / 6 | 0 / 0 | 8 / 8 |
| s148 | T | 22 | 22 / 22 | 5 / 5 | 22 / 22 |
| s157 | T | 25 | 20 / 20 | 3 / 3 | 25 / 25 |
| s158 | T | 20 | 20 / 20 | 4 / 4 | 20 / 20 |
| s302 | L | 8 | 2 / 2 | 2 / 2（next_cf=-1） | 8 / 8 |

注：s111 链语义 300px=0 是头 CF 的两只 mode2 子怪自身小盒（x762–864）未被静态扫掠走到，不是死锁；抽象模型判定可达。

## 2. 合并前必须闭环的条件项

1. **Tick 边界（arm 与触发不得同 tick 复用）**：后继武装在关闭段（C 段）写入；同一 tick 不得再跑一遍几何触发段（A 段），后继子怪必须到下一 tick 才按自身 rec15/box/camera 命中显示。需加测试：前驱关闭当帧，后继子怪仍隐藏；下一 tick 位置命中后才显形。
2. **mode3 跨 CF 目标核对**：全库 8 条跨 CF 依赖——仅 s299 e10 为链内前驱依赖（链 1→2→3，目标 CF2 先于父 CF3 关闭，可达）；另 7 条（s296 e9/e10、s306 e8/e9、s341 e23/e24/e25）父 CF id 不在真 CF 集，属既有数据边缘（现码即因父 CF 不存在而隐藏）。链改动不得恶化这 7 条；测试中列为已知边缘，不阻塞 V14，但要断言其可见性与现码一致。
3. **s158 环回归测试**：按 4→3→2→3 遍历，closed 再武装 no-op；验证 CF2 的 ok 出口槽仍在 CF2 关闭时正常释放；确认环内无 mode3/dual 跨环目标（已静态核：s158 无 mode3）。
4. **v5/旧快照 restore 重算 armed**：restore 后 armed = 链头 ∪ {closed 集合中各 CF 的后继}；需覆盖：① 已武装未触发的后继（前驱已 closed、后继未 triggered）恢复后仍为 armed；② legacy v1–v4 无 closed 集合时，链头 armed、后继不预先武装；③ 旧快照 restore 路径不引入新的隐藏/显形漂移。
5. **链停顿风险测试**：若某 CF 因子怪无法全杀而不能关闭，后继永不武装——需在集成测试中确认 226 场在抽象全杀下无链停顿；8 条跨 CF 边缘与空 CF（s318 结局 gate=false、s342）单独断言。
6. **数据契约与重编译**：`next_cf` = raw23 指向同房真 CF 时取该 CF actor_index，否则 -1；s302→-1；short-raw type31 附属体按 -1 处理；改完重编译 `spawn_runtime.bin` 并回归快照 v1–v5 兼容。

## 3. 验收指标（建议写入测试断言）

- N 参考房不回归：可见 profile 与现码 N 基线对齐（帧0/60px 仅 mode5；96px 可见占非隐藏 ≤ 约 21%，300px ≤ 约 30%）。
- L/T：grace 解除后同帧触发 CF 数、同帧 mode1 涌出数显著下降；不得出现一步/一步半全显；对照静态量 L 96px ≤ 现码 1/3 量级、T 96px 同量级下降（具体阈值由 E/F 字段闭环后标定）。
- 终态可达：非隐藏怪可达数不变（254/108/1406/495）；18 只 override 恒隐除外。
- 清房语义：前驱未清完不武装后继；位置未到后继仍隐藏；未杀完不 cleared；全杀才 cleared；出口仅在所属 CF 关闭时释放。
- 集成测试必含：s111、s20、s148、s157、s158、s302。

## 4. 确认不改项（与 V14 §7 一致，C 侧无异议）

- 不改 mode1/2/3 基础语义；不给 mode1 无证据加自身盒；不动 entry grace 96；不动特殊三模式（money/god_fight/boss_rush）；不恢复 owner gate 默认 ON；Round13 的 hidden override/清房/出口规则全部保留。

## 5. 仍待 E/F 与实机闭环（不阻塞签署，但合入前需留档）

- raw23 与 attr23(0x80000017)/`+0x3c0` 回指的字段映射最终确认；`+0x3c0` 全部写者复核；R10 P2「0 条 CF→CF」与本轮 214 条的口径差异（ok 槽 raw18–22 vs CF 自身 raw23）需字节/E 路定稿。
- 链序是否完全由 raw23 驱动、成环房原版玩法（循环补怪？）、head 选定是否还有其他判据，需真机 hook `0xab31a6`/`0xab2950` 复核。
- 本轮静态探针无击杀、无 AI 交战；mode3 击杀链顺序、塔层接力、宽屏/zoom 相机命中、special 长时流程需人工真机走查。

## 附：C 侧产物

- 报告：`/home/user/XYDS_work/audit_20261220/r14_C_runtime.md`
- 数据：`r14_probes/r14_chain_sim.json`（逐场 current/chain 扫掠与可达性、N 逐怪状态机、阻塞明细）、`r14_probes/r14_gate_raw.json`、`r14_probes/r14_sim.json`
- 脚本：`r14_probes/r14_chain_sim.py`、`r14_probes/r14_sim.py`
