# RESULT.md — XYDS / DSWS 出怪机制还原 + 全输入框 Done 键改造

完成日期：2026-12-16（2026-12-17 补充 IPA 构建结果）　执行环境：云主机 `env_id=vm`（Linux，`/home/user/XYDS_work`）

## 1. 结论摘要

两项需求均已实现并通过云主机 Godot 4.7.2 headless 验证：

1. **原版出怪机制还原（226 场景 spawn_runtime r7-1）**：新增 `domain/spawn_gate.gd`，在 `CombatArena` 中实现进房全量生成但按 CF 触发显示、mode 1/2/3/5 显隐、CF 关场释放 ok 槽 kind44 门、隐藏孤儿不计 remaining 且恒隐、dual_gated 按父+目标死亡显形、快照/恢复/存档校验闭环，并编译 `assets/compiled/spawn_runtime.bin`。
2. **所有可点击输入框 iPhone 键盘右下角「确定/完成」**：工程内全部 6 个可编辑 `LineEdit`（5 个文件：商城购买数量、仓库/背包解锁数量、角色创建名、存档改名、激活密钥、导出存档文件名；工程无 TextEdit）统一配置虚拟键盘并 `keep_editing_on_text_submit=false`，`text_submitted` 回调收键盘并提交；另加 iOS 原生 CI 补丁 `ci/ios_done_key_patch.py` 强制 `UIReturnKeyDone`，由 `.github/workflows/ios.yml` 自动注入。
   - **重要**：Godot 4.7.2 实测**不存在** `LineEdit.KEYBOARD_TYPE_DONE` 枚举（仅 DEFAULT/MULTILINE/NUMBER/NUMBER_DECIMAL/PHONE/EMAIL_ADDRESS/PASSWORD/URL，写该常量会 Parse Error），因此采用「GDScript 统一配置 + `text_submitted` 提交/`release_focus()+DisplayServer.virtual_keyboard_hide()` 收键盘 + iOS 原生 `UIReturnKeyDone` 注入」的等效实现，最终效果满足“不可换行、Done/完成动作键、点击提交并收起键盘”。

## 2. 验证结果

| 验证项 | 结果 | 证据 |
|---|---|---|
| 核心 GDScript 加载（spawn_gate/stage_rules/combat_fighter/combat_arena/save_validator/main） | 6/6 OK，0 Error | `docs/spawn_rework/tests/` + 见测试报告 |
| 键盘相关 5 个 UI 脚本加载 | 5/5 OK | `probe_keyboard.gd` |
| SpawnGate 纯逻辑单测 | **37 passed / 0 failed** | `docs/spawn_rework/tests/unit_out.txt` |
| CombatArena + SaveValidator 集成测试 | **42 passed / 0 failed** | `docs/spawn_rework/tests/int_out.txt` |
| 226 场景静态门控 + 隐藏孤儿批量测试 | **21 passed / 0 failed**（唯一不启用场景为 ENDING 318，符合设计） | `docs/spawn_rework/tests/bulk_out.txt` |
| spawn_runtime.bin 编译/回读 | 2,564,880 B；LegacyLibrary 回读 226 场景一致 | `compile_spawn_runtime.gd` |

未验证/限制：
- 云主机无美术媒体资源，headless 测试工程放置了 1x1 PNG/静音 MP3/系统 TTF 等占位素材仅用于脚本编译和逻辑跑通，**未验证实际画面/动画/音频**；占位素材不在交付源码中。完整资源工程需回归一次画面表现。
- iOS Swift 补丁已通过 GitHub Actions macOS 构建验证（见第 4 节，xcodebuild 编译成功并产出 IPA）；真机上的键盘 UI 与出怪画面仍需用户安装后自测。
- `changes.patch` 的基线是依据改造点反向还原的「改造前源码」生成（原改造前副本未随迁云主机），已通过 `git apply --check`；如与上游 main 有微小上下文差异，以 `final/DSWS_01_源代码/` 完整源码为准。

## 3. 最终产物（`/home/user/XYDS_work/final/`）

- `DSWS_01_源代码/`：完整源码 + git 仓库（分支 `feature/original-spawn-system`，remote `origin = https://github.com/lwhh1/DSWS.git`，含 `docs/spawn_rework/` 全部分析/方案/测试/报告与 `assets/compiled/spawn_runtime.bin`）
- `changes.patch`：unified diff（含二进制）13 个代码文件 + docs
- `spawn_runtime.bin`：编译后的运行时表（同时已放入 `DSWS/03_游戏资源/assets/assets/compiled/`）
- `00_统一改造方案与讨论纪要.md`、`01_改动说明.md`、`02_测试报告.md`
- `push_and_build_ios.sh`：明天推送并触发 iOS 构建的脚本
- `RESULT.md`：本文件
- 交付 zip：`/home/user/XYDS_work/final/XYDS_final_delivery_20261216.zip`（上传后的云端链接见给用户的回复/上传结果）

## 4. Git / GitHub Actions 状态（已完成）

- 仓库：`https://github.com/lwhh1/DSWS.git`
- 分支：`feature/original-spawn-system`（未改动 `main`）
- 已推送提交：
  - `392823f` feat: restore original spawn gating (SpawnGate) and DONE-key input handling
  - `0ebb642` docs: add RESULT.md and final reports to docs/spawn_rework
  - `4a83d62` fix(ios): patch exported dummy.swift/dummy.cpp for DONE keyboard hook
- 说明：Godot 4.7.2 iOS 导出工程没有 `app.swift`（SwiftUI 入口编译在 libgodot 静态库中），导出目录只有 `DSWS/dummy.swift` 与 `DSWS/dummy.cpp`。因此补丁改为：向 `dummy.swift` 追加 UIKit/ObjC Runtime 钩子（swizzle `UITextView becomeFirstResponder`，设置 `returnKeyType = .done`，数字键盘升级为 `numbersAndPunctuation`），向 `dummy.cpp` 追加入口构造函数用 `dispatch_async_f` 在主队列调用 Swift 安装函数。CI 中 “Patch iOS keyboard Done key” 步骤已改为定位 `dummy.swift` 所在导出目录并注入。

### GitHub Actions 构建结果

- 工作流：`Build iOS IPA`（`.github/workflows/ios.yml`）
- 成功运行：https://github.com/lwhh1/DSWS/actions/runs/49814574030
- 运行编号：`#29`　提交：`4a83d622`
- Release：https://github.com/lwhh1/DSWS/releases/tag/ios-29-4a83d622
- **IPA 下载链接**：
  https://github.com/lwhh1/DSWS/releases/download/ios-29-4a83d622/DSWS-4a83d622-r29.ipa
- IPA 大小：469,020,668 B（约 447 MB），未签名；安装前用 Sideloadly / AltStore / ESign 以自己 Apple ID 重签
- IPA sha256：`4fd5d62868aea053c727bbcb08b1c3b4447b5616787d63c5686cff93fb621dcc`
- 备注：首次运行 `49811487588` 失败于补丁步骤找不到 `app.swift`；修复后重跑排队超时被取消两次，`run_attempt=2` 成功完成全部步骤（含 xcodebuild 与 Release 发布）。

## 5. 关键改动文件

新增：`domain/spawn_gate.gd`、`domain/spawn_gate.gd.uid`、`assets/compiled/spawn_runtime.bin`、`ci/ios_done_key_patch.py`、`docs/spawn_rework/**`
修改：`presentation/combat_arena.gd`、`presentation/main.gd`、`services/save_validator.gd`、`presentation/legacy_confirmation.gd`、`presentation/legacy_hero_select.gd`、`presentation/profile_rename_dialog.gd`、`presentation/game_activation_page.gd`、`presentation/legacy_save_page.gd`、`.github/workflows/ios.yml`

详细原理、行为与键盘说明见 `01_改动说明.md`、`00_统一改造方案与讨论纪要.md`、`02_测试报告.md`（也已提交到仓库 `docs/spawn_rework/`）。

## 6. 2026-12-17 二次修复（已被第 8 轮裁决推翻，仅作历史记录）

- ⚠️ 本节记录的 96×96 mode1 锚点触发区与全局 one-shot 锁存为错误实现，**已被第 8 轮结论包（Y1–Y7）推翻并替代**，详见 §7 与 `05_第8轮位置判定与血量阈值修复_20261217.md`。
- 原 74ec350 测试基线：unit 41/41、integration 43/43、bulk 21/21。

## 7. 2026-12-17 第 8 轮修复（最终口径，替代 §6）

依据 `/home/user/XYDS_work/round8_pkg/extracted2/`（`00_先看_第8轮结论说明.md`、`裁决/_总裁定_轮8.md`、`裁决/验收清单_轮8.md`、`裁决/_勘误补丁_轮8.md`、`data/spawn_runtime.json` schema **r8-1**），先开 4 个只读子线程核对规则/数据/代码/存档测试后统一修改：

- **规则**：mode1 原版零几何、纯父 CF 门（父 CF 触发→同父 CF 的 mode1 整组同帧显示，撤销 96×96 锚点方块）；mode2 父 CF + 英雄点∈自身原始 2D 激活框（四边闭区间，每帧重算，离开框隐藏）；mode3 父 CF + 目标当前裸 HP ≤ `threshold`（含等号，0=目标死亡），**显示后逐只锁存不回退**（目标回血不隐藏，对应 +0x2a0）；mode5 未死恒显；不添加 x-only、不做 ±73；CF rec15=0/1 与关场释放 ok 槽（kind44 出口门）不变。
- **代码**：`domain/spawn_gate.gd`：`_enemy_should_show()` mode1 改回 `return true`；`_trigger_box()` 仅 mode2 建框（`if mode != 2: return Rect2()`；`ENEMY_TRIGGER_HALF` 仅作异常 mode2 回退）；删除全局 `_spawned`，改为仅 mode3 的 `_mode3_latched`；`runtime_override` 检查先于 mode5/锁存；快照升 **version 3**（`version/triggered/closed/mode3_latched`），兼容读取 version 1 与先前 version 2（旧 v2 `spawned` 仅迁移 mode3 id；mode1 由 triggered 重建，mode2 按恢复后的位置/自身框重算），校验器接受 v1/v2/v3 并严格校验 v3 锁存项；`services/save_validator.gd` 经委托自动兼容。
- **数据**：仓库 `docs/spawn_rework/analysis/spawn_runtime.json` 升级为 r8-1（2,484,011 B，SHA256 `CF90A19BF84EB59BC42A3931F4C8FB0326E5CA180C2B6632DE3F9AABBA15EA58`）；`assets/compiled/spawn_runtime.bin` 用 `compile_spawn_runtime.gd` 重编（2,565,904 B，SHA256 `6870437a75a5c1ed021797678447a196742ff72b5a5840b1e12500961b97b287`，schema r8-1，226 场景，与源 JSON 回读深比较 0 差异）；编译脚本源路径改为仓库内 JSON 并加入 schema/场景数断言。
- **测试（Godot 4.7.2 headless，`build/dsxy` 真实 compiled 表）**：
  - `test_gate_unit.gd`：**95 passed / 0 failed**（含 s14 CF 同帧 a8/a9/a21、s9 a3 压线/离开隐藏/再入/框重叠 a3+a4、s17 同列同帧、s50 反例扫描、s32 7000/4000、s55 30000/20000/10000、s38 8000/6000/5000、s188 普通怪二级链、mode3 回血锁存、快照 v1/v2/v3 兼容与校验）。
  - `test_arena_integration.gd`：**60 passed / 0 failed**（s4/s9/s14 CombatArena 集成、快照恢复、SaveValidator v1/v2/v3）。
  - `test_bulk_scenes.gd`：**21 passed / 0 failed**。
  - 新增 `test_all_scenes_runtime.gd`：**7/7 类检查通过 / 0 failed**（226 场景、439 CF、2290 敌、187 mode2 框中心/离开、693 非隐藏 mode3 目标死亡解锁、226 场 snapshot v3 roundtrip，setup/initial/trigger/far/mode2/mode3/snapshot 失败计数全 0）。
  - `verify_all_scenes_map.gd`：`checked=226 enemies=2290 mismatches=0`。
- **文档**：`04_按怪独立判定修复_20261217.md` 已标注被第 8 轮推翻；新增 `05_第8轮位置判定与血量阈值修复_20261217.md`（含四路子线程核对纪要、改动、验收覆盖、测试数字与限制）；本节为最终口径。
- 未启动游戏界面；验收清单 #13 的 boss/精英金边肉眼核对留待用户实机确认。

## 8. 2026-12-18 第 10 轮修复（最终口径，替代 §7 中 mode2 每帧重隐与无归属门口径）

依据 `/home/user/XYDS_work/round10_pkg/extracted/10_出怪系统/`（`第10轮_未定项讨论结果_20261217.md`、`裁决/_总裁定_轮10.md`、`裁决/_勘误补丁_轮10.md`、`裁决/验收清单_轮10.md`、`debate/P1…P6/r3_*.md`），先并行只读子线程核对 P1/P2、P3/P4、P5、P6，并由主线程完成全库静态复核与“龙宫前殿3”场景核对，再统一落地：

- **P1/P2 归属门与无接力**：`hero_owner_index = a0.raw[19]`（`SpawnGate.hero_owner_index_from_room` 读 cat3 英雄演员 values[19]）；`cf_hero_owner_gate` 默认 **true**；`evaluate()` 在几何判定前比较 `hero_owner_index == CF.actor_index`，非 owner CF 不触发、不接力，其 mode1/2/3 子怪恒隐。`cf_hero_owner_gate=false` 仅作可玩化/回归基线；数据缺口（owner_index<0）时 `create()` fail-open 到基线，全库 226/226 场均有 a0.raw19。关门只释放自身 ok 槽 kind44 门，不建 CF→CF 边。
- **P3/P4 mode2 一次性闩**：mode2 首次进入自身框显示后写入 `_mode2_latched`，之后离框不重隐；默认 `mode2_rehide_on_leave=false`，置 true 才恢复第 8 轮每帧重判/离框隐藏基线。`hidden_orphan`/`dead_hidden` 先于锁存拦截且永不锁存。P4 死亡→CF 关门现有主链符合原版，无需改逻辑。
- **P5 相机视口**：`CombatArena` 新增 `camera_view_size`/`camera_zoom`、`set_camera_view()`、`camera_world_rect()`：`half=view/(2*zoom)`、`Rect2(camera_center-half, view/zoom)`；`main.gd` 在启动/读档/回滚 `restore` 前及每帧 tick 前同步 `GameDisplay.view_rect(get_viewport()).size` 与 `camera.zoom`；异常回退 1280×720/zoom1。`rec15=0` 仍用 `hero.position`；`_hero_camera_target()` 的 `-200` 未改。
- **P6 存档兼容**：快照升 **v4**（`version/triggered/closed/mode3_latched/mode2_latched`）；`restore_state()` 兼容 v1/v2/v3/v4 与空字典旧档默认；`validate_snapshot()` 按版本严格白名单/类型/id/mode/override 校验；`SaveValidator._combat()` 门控场景缺 `spawn_gate` 改为 `default_snapshot()` 后走完整校验（不跳过校验），非门控场景带 `spawn_gate` 仍拒绝。
- **数据**：第 10 轮包未携带新 `spawn_runtime.json`，r8-1 JSON/SHA256 与 bin/SHA256 均保持不变（临时重编 `cmp` 字节一致）；r8-1 中旧 `defaults.cf_hero_owner_gate=false` 等字段不被 GDScript 消费，代码默认按第 10 轮为 true。
- **测试（Godot 4.7.2 headless，`build/dsxy`）**：
  - `test_gate_unit.gd`：**149 passed / 0 failed**（owner 门 s20/s210/s342、mode2 latch 与 rehide 开关、s90 hidden_orphan、v4 快照/校验/恢复、v1/v2/v3 兼容、空档默认、严格版本/类型）。
  - `test_arena_integration.gd`：**79 passed / 0 failed**（s4/s9/s14/s20/s90/s296、P5 默认/1560×720/1600×720/1280×960 zoom1.176/非法回退与 s20 CF29 宽屏/4:3 边界、SaveValidator 缺 spawn_gate 与 v1–v4 兼容）。
  - `test_bulk_scenes.gd`：**21 passed / 0 failed**。
  - `test_all_scenes_runtime.gd`：**8/8 类通过 / 0 failed**（226 场景、439 CF owner 226/nonowner 213、2290 敌、mode2 187 owner 174/nonowner 13、mode3 693 nonowner 73；同时验证 gate=false + mode2 rehide=true 基线 439 CF；8 类失败计数全 0）。
  - `compile_spawn_runtime.gd` 重编到临时文件与仓库 `spawn_runtime.bin` `cmp` 完全一致（SHA256 `6870437a75a5c1ed021797678447a196742ff72b5a5840b1e12500961b97b287`）；`main.gd`/`game_display.gd` `load()` 解析 2/2 OK。
- **文档**：新增 `06_第10轮归属门_mode2锁存_相机视口_20261218.md`（含 P1/P2、P3/P4、P5、P6 子线程纪要、全库复核、龙宫前殿3=s20 分析、改动/测试/风险）；`05` 顶部加注历史口径说明；本节为当前最终口径。
- 未启动游戏界面；真机画面/build 验收留待用户。

