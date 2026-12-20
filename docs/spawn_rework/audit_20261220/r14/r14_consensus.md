# Round 14 六路共识（2026-12-20）：CF 接力武装链修复（V14）

## 1. 六路签署结论
A/B/C/D/E/F 六路均“有条件同意 V14”，无反对票；条件全部纳入本共识与实施验收：
- A（数据）：115 多 CF 房链头 = hero.raw19 115/115；224/224 尾 CF 持出口；raw23 214→真 CF、1→门(s302)、224→-1。
- B（代码）：Round10 P2“0 条 CF→CF”仅统计 slots18-22 ok 槽，与 attr23/+0x3c0 接力通道混淆；实现带显式开关与链数据缺失 fail-open。
- C（模拟）：链语义 96px 可见 L 347→123、T 300→65；300px 满显场 L 46→1、T 20→0；终态可达 N254/E108/L1406/T495 不变；无链死锁。
- D（塔/计时）：塔 27 层链方向、s148 8→7→6→4、s157 7→6→5→1、s158 4→3→2→3 环；s302→-1；挑战带链房纳入测试；跨 CF mode3 10 例不得被阻塞。
- E（原版语义）：复核反汇编 +0x3a4 武装锁 / +0x3a5 几何触发锁、checkFieldClosed 尾写 [+0x3c0].+0x3a4=1；显式开关、诊断与回退。
- F（行为反例）：32 个近入口多 CF 同帧全显反例被后继不武装覆盖；清房/出口/R13 规则保留；s75 跨组双主门须回归验证；mode2 闩与 grace96 标注。

## 2. 根因（用户反馈“走两步所有怪一起出来”）
1. 原版 CF 有“武装锁 +0x3a4”与“几何触发锁 +0x3a5”：初始仅 owner CF 武装（数据上 owner CF 恒为 raw23 链头 115/115）；CF 触发后等名下子怪全清关闭，checkFieldClosed 末尾通过 +0x3c0 回指把后继 CF 的 +0x3a4 置 1；后继仍须在下一 tick 起按自身 rec15（英雄点入框 / 相机相交）命中才置 +0x3a5 并显示其子怪。
2. SpawnGate 未消费 CF raw[23]（attr23/+0x3c0 接力），无 armed 状态；Round13 gate=false 后所有 CF 从进房起即可按几何独立触发。第 3 章后 / 镇妖塔 / 部分计时挑战房为多 CF 且框近全房重叠、子怪又以 mode1（父 CF 触发即整组显示）为主，走出 96px 后多个 CF 同帧/相邻 tick 触发，所有后续怪一起显形。
3. 前两章普通章节多为单 CF + mode2 自身小框 / mode3 目标血量死亡链，所以即使无 CF 接力也保持分批隐藏与触发。
4. 原版属性条件语义：①位置/范围条件按 tick 检查直到首次满足后锁存（CF rec15 触发锁 +0x3a5；mode2 自有框 +0x2a0 命中后显形锁存）；②绑定怪血量/死亡条件（mode3）满足一次本层永久锁存；单个怪需同时满足父 CF 武装/触发、自身 mode 条件。Round13 清房/出口/保留规则不变。

## 3. V14 实施规格
1. 数据：`spawn_runtime.json` 每个 CF 增 `next_cf`（raw[23] 若为同房真 CF 则取其 actor id，否则 -1；s302→-1）；重编译 `assets/compiled/spawn_runtime.bin`；同步 schema 说明。
2. `SpawnGate`：
   - 新增 `CF_RELAY_CHAIN_DEFAULT := true` 与 `cf_relay_chain`；`set_cf_relay_chain(enabled)` 诊断开关；若 runtime 场景无任何 CF 含 `next_cf`（旧合成数据/缺字段）自动回退全 CF 直接可触发（fail-open）。
   - 解析 `_next_cf`；链头 = 不被任何合法 next_cf 指向的 CF（无头则全武装 fail-open）；`_armed` 锁存集合初始为链头；`is_armed(cf_id)` 诊断。
   - evaluate A：仅 `_armed` 或已 triggered 的 CF 才检查 rec15 几何；未武装永不被几何触发（即使框重叠）。
   - evaluate C：关闭 CF 时释放 ok 槽 + 幂等地武装 `next_cf`（若该 CF 存在且未 closed；closed 环回 no-op，不复活、不放门）；后继在下一 tick 的 A 阶段才可触发，不自动触发。
   - 保留 mode1/2/3/5 语义、mode2 +0x2a0 闩（及 rehide 诊断）、mode3 目标 HP/死亡闩、hidden override、Round13 清房/出口规则、entry grace 96、cf_hero_owner_gate 默认 false、fail-open。
   - 快照保持 version 5 不增持久化字段；restore 后由 closed 集合+链头重算 `_armed`（旧 v1–v5 兼容）。
3. 异常处理无场景特判：s158 环 4→3→2→3 已 closed 再武装 no-op；s302 next=-1；s75 共享出口保持“任一 owner 关闭释放门槽但 exits_available 仍要求 cleared+remaining==0”。
4. 测试：更新 Round13 全 CF 同触发断言；新增/改造 s111/s20/s148/s157/s158/s302 链式波次、跨 CF mode3、未杀完不 cleared、出口、快照中途存读档、所有场景终态非 hidden 可达、前两章普通回归；两分支全量回归。
5. 监控/未闭环（如实记录，不猜）：raw23↔attr23 下标与 +0x3c0 写点靠反汇编+数据+115/115 链头闭合为高置信推断，真机 hook 0xab2950/0xab31a6/0xab3420 未跑；mode2 闩 vs 逐帧重隐、entry grace 96 为 R11 可玩项非原版值；特殊三模式 money/god_fight/boss_rush 不走 SpawnGate 本轮不改，另列专项与实机；未启动游戏、未触发构建。
