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

依据 `/home/user/XYDS_work/round10_pkg/extracted/10_出怪系统/`（`第10轮_未定项讨论结果_20261217.md`、`裁决/_总裁定_轮10.md`、`裁决/_勘误补丁_轮10.md`、`裁决/验收清单_轮10.md`、`debate/P1…P6/r3_*.md`），先并行 5 路只读子线程核对 P1/P2、P3/P4、P5、P6、全库与“龙宫前殿3”，确认结论后再统一落地：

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

## 9. 2026-12-18 第 11 轮 进场起步门（当前可玩默认，补充 §8，不回退第 10 轮）

依据 `/home/user/XYDS_work/round11_pkg/extracted/`（`第11轮_进场即刷问题与起步门方案_20261218.md`、`第11轮补测_全量226场景通过_20261218.md`、`裁决/_总裁定_轮11.md`、`裁决/验收清单_轮11.md`、`裁决/_勘误补丁_轮11.md`、`debate/_r11_r3收敛稿.md`、`第11轮补丁/patched/`），先并行 4 路只读子线程（规则验收、补丁对照、存档测试、独立复算）核对后再统一落地：

- **起步门口径**：进房后 CF 触发先挂起，英雄相对本房 entry 锚点移动 `>= entry_grace_distance` 才放行；默认 **96.0 px**，`0.0` 为**原版忠实档**（原版逻辑层仍是进场即触发，起步门是可玩默认而非原版还原）。放行后永久 armed，走回 entry 不重新挂起；B 段 mode5/override 不受起步门影响；第 10 轮 owner gate=true、mode2 latch、camera world rect 保持。
- **规则/数据复算**：独立解析 `entry_world_first_frame.json` 得 **32 房 / 61 mode1 + 3 mode2（s210 a4/a5、s342 a24）/ 16 mode5**；32 房 = 29 点门 + 3 相机门（s20 CF29、s47 CF24、s110 CF2）；s318 属 ENDING（数据级行，运行时 `applies=false` 不建 gate，真机 31 房）。D=0 首帧非 mode5 == 表；D=96 进场首帧非 mode5 == 0；95px 仍挂起；96px armed 后 owner CF mode1 全显且无表外 mode1。全量计数 CF=439（owner 226/nonowner 213）、enemies=2290、mode2=187、mode3=693、baseline=439。
- **代码**：`domain/spawn_gate.gd` 新增 `ENTRY_GRACE_DISTANCE_DEFAULT=96.0`、`entry_grace_distance`、`_entry_anchor/_entry_anchor_bound/_entry_armed` 与 `begin_entry/set_entry_anchor/entry_anchor_reset/is_entry_armed/set_entry_grace_distance`；`evaluate()` 开头按距离放行，A 段整体 `if _entry_armed:`；快照升 **v5**（新增 `entry_armed`），`restore_state` 接受 v1–v5（v5 读 `entry_armed` 缺省 true，v1–v4 一律 armed=true），`validate_snapshot` v4 白名单不含 `entry_armed`、v5 含且存在时必须 bool、未知版本拒（包内实现接受 v5 缺 `entry_armed`，按 restore 缺省 true 自洽）。`presentation/combat_arena.gd`：`load_room` constrain 后 `begin_entry(hero.position)`；`restore` 在 `restore_state` 后 `set_entry_anchor(hero.position)` 再 `_step_spawn_gate`。`services/save_validator.gd` 已委托 `SpawnGate.validate_snapshot`，无需改。
- **数据**：r8-1 `spawn_runtime.json`（SHA256 `cf90a19b…ea58`）与 `spawn_runtime.bin`（SHA256 `6870437a…97b287`）均未改；新增 `docs/spawn_rework/tests/entry_world_first_frame.json`（32 行）。
- **测试（Godot 4.7.2 headless，`build/dsxy`）**：
  - `test_gate_unit.gd`：**180 passed / 0 failed**（第 10 轮回归 + 第 11 轮默认 96/未绑定 armed、begin_entry 挂起、s20 帧0/95/96/走回不收回、D=0 忠实、set_entry_anchor 只重绑、setup 重置、v5 entry_armed 往返/已触发保持/校验各分支、legacy v4 armed=true、gate=false 基线、s14 mode5）。
  - `test_arena_integration.gd`：**101 passed / 0 failed**（第 10 轮回归以 D=0 基线运行 + 新增 s20 真实 entry 帧0/95px/96px、重进房重置、D=0 忠实、s14 mode5、v5 unarmed 存档恢复、v4 旧档恢复、SaveValidator v5/v4/v5 缺 entry_armed 接受/v4 带 entry_armed 拒绝/v6 拒绝）。
  - `test_bulk_scenes.gd`：**21 passed / 0 failed**。
  - `test_all_scenes_runtime.gd`：**10/10 类通过 / 0 failed**；`ENTRY_FIRST_FRAME rooms=32 bad=0 grace_bad=0`；226 场 / 439 CF / 2290 敌；`failures setup=0 initial=0 trigger=0 far=0 mode2=0 mode3=0 snapshot=0 baseline=0 entry=0 grace=0`；8d 覆盖 mode2 96px 框外缺席、进自身框显形（每 mode2 独立 gate，避免 s210 a4/a5 重叠框互提前锁存）。
  - 日志已刷新 `docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out}.txt`。
- **文档**：新增 `07_第11轮进场起步门_20261218.md`（4 路只读子线程纪要、口径、改动、测试、验收、风险）；本节为当前可玩默认口径。
- **风险/限制**：原版逻辑层并无起步门；96px=0.25–0.6s 步速未坐实；`entry_world_first_frame.json` 含 s318 数据行（运行期 31 房）；v5 缺 `entry_armed` 按 restore 缺省 true（待确认是否收紧必带）；静态复算不覆盖真实相机 zoom/黑边、碰撞/走位方向、帧序与 `ui_busy`；未启动游戏界面，真机验收留待用户；未触发 GitHub Actions/iOS 构建。

## 10. 2026-12-18 第 12 轮 非 owner 子怪清房/出口卡死修复（补充 §9，不回退第 10/11 轮）

用户实机反馈 s20 龙宫前殿3“打死一些怪后不刷怪、只能来回游荡”。先并行 4 路只读子线程（场景数据、运行逻辑、原版语义、测试复现扫描）确认根因后最小修复：

- **根因**：owner gate=true 后非 owner CF 永不触发，但其 `real_cf` 子怪仍被 `CombatArena` 计入 `remaining`（s20 CF8 的 3/4/5/6/7/9/18/19 + CF22 的 23/24/25/26/34/35 共 14 只），永不出生/永不死亡导致 `remaining` 停在 14、`cleared` 永不为 true；其中 a3/a18 为首领还被登记为存活首领（`_bosses_registered/_bosses_remaining=2`）；CF8 唯一 ok 槽指向的出口 17 永不释放。全库 113 个 `applies=true` 房间 / 903 只同类非 owner 子怪受影响；113 个 applies 出口仅由 owner-blocked CF 持有（s342 空 children CF26→出口21 含在内），s318 ENDING 另有 1 个数据级出口行；s75 出口14 为 owner CF1+非 owner CF16 共享出口，应继续由 CF1 关门释放。
- **原版语义取舍**：资料包未明文规定原版全局清房是否统计非 owner 子怪或其独占出口是否另有开门路径（证据缺口）；按“不卡死通关 + 最小偏离已证实规则”采用保守方案 C：owner gate 下被压制的非 owner CF 的 real_cf 子怪不计清房/不计首领；仅当出口的**所有** owning CF 都被 owner gate 压制时派生视为已释放；`gate=false` 忠实基线不启用排除。不改第 10/11 轮已证实规则。
- **代码**：`domain/spawn_gate.gd` 新增 `_exit_cfs`（出口→全部 owning CF）与 `is_cf_owner_blocked/is_owner_blocked_enemy/is_clear_excluded`，`is_exit_released` 在所有 owning CF 均 blocked 时派生释放（共享出口仍 gated）；`presentation/combat_arena.gd` `_add_enemy` 新增 `clear_excluded` 尾参，load_room 对 `is_clear_excluded` 子怪设 `counts_for_clear=false` / `spawn_excluded=true` / 不登记首领，`_has_live_boss` 与 restore 的 `_bosses_remaining` 跳过 `spawn_excluded`；`services/save_validator.gd` 创建 gate 并在 `boss_ids`/`protection_boss_ids` 跳过 `is_clear_excluded` actor。快照仍 v5，无字段变更，v1–v5 兼容保持。
- **测试（Godot 4.7.2 headless，`build/dsxy`）**：
  - 修复前：s20 独立探针 **5 FAIL / 9 PASS**（remaining=14、cleared=false、出口17 锁定、bosses_remaining=2）；全库扫描 113 房 / 903 只 owner-blocked 子怪（其中 901 只修复前实际计入 remaining）、114 个 blocked 槽、113 个 applies 派生释放出口。
  - `test_gate_unit.gd`：**188 passed / 0 failed**（新增 s20 blocked CF/14 子怪/出口17 派生释放、s342 空 CF26 出口21、s75 共享出口14 仍 gated、gate=false 基线）。
  - `test_arena_integration.gd`：**116 passed / 0 failed**（s20 真实可达流程：remaining 6→4→2→0、cleared true、出口17 released/visible、14 只保持 waiting/hidden 且 counted_alive=0、bosses_registered/remaining=0、SaveValidator 接受、v5 恢复保持清房/出口）。
  - `test_bulk_scenes.gd`：**21 passed / 0 failed**。
  - `test_all_scenes_runtime.gd`：**11/11 类通过 / 0 failed**；`OWNER_EXCLUSIONS rooms=113 enemies=903 auto_exits=114 shared_exits=1 bad=0`（auto_exits 含 s318 数据行；s75 shared=1 保持 gated）；`ENTRY_FIRST_FRAME rooms=32 bad=0 grace_bad=0`。
  - 日志已刷新 `docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out}.txt`。
- **文档**：新增 `08_第12轮非owner子怪清房出口卡死修复_20261218.md`（4 路只读子线程纪要、根因、原版证据缺口与取舍、改动、修复前后测试、验收覆盖、风险）。
- **风险/限制**：清房排除与独占出口派生释放为防卡死工程取舍（非原版明文）；共享出口 s75 不提前放行；`OWNER_EXCLUSIONS auto_exits=114` 含 s318 数据行（运行期 applies 113 出口）；全量 226 场为 gate 级 sweep，完整 CombatArena 流程以 s20 集成 + s75/s342 unit 为主；未启动游戏界面，真机验收留待用户；未触发 GitHub Actions/iOS 构建。


## 11. 2026-12-19 第 13 轮 正常分支：取消角色 88 级上限（89+ 每级固定 1,030,875 经验）+ Boss 斗魂碎片掉落数量 ×2（基线 `36db3d3`，保留第 12 轮出怪修复）

用户在图低难度分支之后追加：① 将“取消 88 级等级上限”仅移植到正常分支 `feature/original-spawn-system`，不把低难度专属功能（经验×20、元宝/铜钱入口、斗魂×10 等）带入；② 所有 Boss 击杀掉落斗魂碎片（表 14）数量在正常分支放大 ×2（1→2、2→4），只改碎片数量、不改掉率/其他道具/Boss 数值；集中配置倍率。本轮未启动游戏、未触发 GitHub Actions/iOS 构建；`main` 未改；正常分支保留第 12 轮非 owner 子怪清房/出口修复。

- **等级无上限（`domain/progression.gd`，与低难度分支 `d87d758` 同实现整文件移植）**：
  - 常量 `ORIGINAL_MAX_LEVEL=88`、`FLAT_STEP_SOURCE_LEVEL=87`、`MAX_LEVEL=1000000`、`SAFE_XP_CAP=9007199254740990`；`flat_step=1,030,875`（原 87→88 单级经验）。
  - 1~87 原多项式曲线与 87→88 边界不变；88 级起每级固定 +1,030,875；`settle()` 87 后按 `(xp-threshold(87))/flat_step+1` 一次算多级，每级 +1 技能点、累计 xp 不清零；`bar()` 移除满级强制满格；新增 `add_xp(state, amount)` 非负封顶安全上限。
  - `presentation/legacy_hud.gd:468`：删除“经验值 已满级”特判，88/89+ 统一显示 `经验值   x/y`。
  - `presentation/main.gd:1624、1781`：清房与离场结算两处 `next.xp += pending_xp` 改为 `Progression.add_xp(next, pending_xp)`；其余 `Progression.settle` 调用自动沿用。
  - `services/save_validator.gd`/`domain/boss_rush_rules.gd`/`services/script_service.gd` 均引用 `Progression.MAX_LEVEL`，自动放宽到 1,000,000；旧 88 档 schema=1 兼容，89+ 存档/校验/HUD/属性线性成长正常；未改独立等级上限（灵石/魂/技能/装备强化）。
- **斗魂碎片（表 14）掉落 ×2（正常分支独立配置）**：
  - `domain/ground_loot_rules.gd`：新增 `SOUL_FRAGMENT_TABLE=14`、`SOUL_FRAGMENT_DROP_MULTIPLIER=2`、`SOUL_FRAGMENT_SAFE_CAP=9007199254740990` 与 `is_soul_fragment_table()`、`scale_soul_fragment_quantity()`（基数≤0→0、夹安全上限、倍率至少 1、防溢出）、`scale_soul_fragment_drop()`（仅表 14 放大，其他表原样）。
  - `domain/quest_rules.gd`：`reward()` 是唯一乘算入口，对 `table==14` 统一调用 `GroundLootRules.scale_soul_fragment_drop(table, maxi(1, quantity))`；`PurchaseService.grant` 不再乘、选池/概率/件数不改，避免重复放大。
  - `domain/signin_rules.gd`：仅当 `table != 14` 才用行配置覆盖 `reward.quantity`，使签到碎片预览=入账=×2 数值。
  - 覆盖路径：普通 Boss 地面击杀掉落（`combat_arena.gd fighter_died → _drop_goods` → `main.gd _claim_ground_drops`）；BossRush 地面池（`BossRushRules.FRAGMENTS`）与结算宝箱（`SettlementRules.plan`）；首杀/挑战任务（quest 98 基础 5→10、99 基础 2→4）；脚本 scene3 script28 opcode39 基础 10→20；签到行 4 两碎片 5→10；`RewardRules` 规则奖励。`try_drop_souls`/`try_drop_blood` 是变身魂豆/血瓶，非碎片 14，未改；抽奖池/礼包无碎片链接，未改。
  - 非碎片（表 1 特币、表 2 装备、其它表）与 `draw_count`（池 133 为 2~3 件、池 142 为 1~2 件）不变；入包 `inventory["14:id"]`、`InventoryService.item_entries` 聚合数量、`SaveValidator`/JSON/`SaveStore` 往返均验证（schema=1 无新字段）。
- **分支纯净度**：相对 `36db3d3` 仅改 6 个代码文件（`domain/progression.gd`、`presentation/legacy_hud.gd`、`presentation/main.gd`、`domain/ground_loot_rules.gd`、`domain/quest_rules.gd`、`domain/signin_rules.gd`）；未带入 `domain/reward_boost_rules.gd`、经验×20、元宝/铜钱入口、斗魂×10、iOS 低难度配置/工作流或 09 文档；低难度专属 `PurchaseService.COIN_GIFT` 等未出现在正常分支测试/代码；第 12 轮出怪修复文件未回退。
- **测试（Godot 4.7.2 headless，`/home/user/XYDS_work/build/dsxy` 已同步为正常分支源码与 normal 测试）**：
  - 新增 `test_level_uncap_unit.gd`：**53 passed / 0 failed**（原 88 边界/安全上限/step=1,030,875、三英雄 1~87 原曲线不变、88~120 每级增量固定、87→88 差 1 不升/恰达升 88、88→89/89→90/连续多级、旧 88 档 validator/JSON/SaveStore 往返、89 级属性成长、安全上限、`add_xp` 溢出/负数/正常累加）。
  - 新增 `test_level_uncap_integration.gd`：**25 passed / 0 failed**（HUD 88/89 级无“已满级”、88 级 0/1030875 与部分进度/经验条、89 级属性/战力成长、旧 88 档 `Progression.add_xp(34000)+settle` 升 89（等级+1/技能点+1/累计经验保留/validator/提交）、落盘重开保持 89、旧 88 存档带经验重开与 HUD）。
  - 新增 `test_soul_fragment_drop_unit.gd`：**46 passed / 0 failed**（常量 14/倍率 2/安全上限、1/2/3/5→2/4/6/10、0/负→0、显式倍率 2/1/非正、基数 1000→2000、溢出封顶、非表 14 原样；`QuestRules.reward` 表 14 默认/1/2/5 与表 1/特殊货币/表 2 装备不变；quest 98 5→10、99 2→4、签到行 4 5→10、RewardRules row7 20→40；`draw_count` 池 142/133 仍 1~2/2~3、`select_good` 无 quantity；入包 2/追加 4→6、聚合 2、JSON/validator）。
  - 新增 `test_soul_fragment_drop_integration.gd`：**27 passed / 0 failed**（普通 Boss 池 133 拾取 1→2、两次 1+1→4、聚合 4、同池装备仍 1 件、特币不变；BossRush 地面池与结算宝箱真实 `SettlementRules.plan` 碎片 1→2、装备 1；脚本 scene3 script28 基础 10→20、背包 `14:0=20`；首杀支线 98 领取 10+10；签到行 4 领取 10/10 铜钱 8000；`SaveStore` 提交/重开保持 4 且 validator 通过）。
  - 既有全量回归保持：`test_gate_unit.gd` **188/0**、`test_arena_integration.gd` **116/0**、`test_bulk_scenes.gd` **21/0**、`test_all_scenes_runtime.gd` **11/11 类 / 0 failed**（226 场景/439 CF/2290 敌，owner exclusion/entry first frame 全部 0 failed；第 12 轮修复未回退）。
  - 日志刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,level_unit_out,level_int_out,soul_unit_out,soul_int_out}.txt`。
- **文档**：本文件追加 §11；`01_改动说明.md`、`02_测试报告.md` 追加本轮条目；未新增/带入低难度 09 文档。
- **风险/限制**：正常分支角色安全硬上限 1,000,000（非 88 截断）；89+ 存档回退旧版会被旧 validator 拒绝；碎片 ×2 只改数量不改掉率/件数/其他道具/提示合并；两分支仅 `domain/ground_loot_rules.gd` 的 `SOUL_FRAGMENT_DROP_MULTIPLIER` 不同（正常 2 / 低难度 5），合并时注意；未启动游戏实机，HUD/拾取提示/背包显示需用户验证；未触发 GitHub Actions/iOS 构建，`main` 未动。


## 12. 2026-12-19 第 14 轮 斗魂升级按钮长按连续升级（50ms/级，20 级/秒，补充 §11）

用户追加：斗魂升级一次一次点太麻烦，升级按钮兼容长按，以 50ms/级（20 级/秒）的节奏连续升级，两个分支都加。本轮在正常分支 `feature/original-spawn-system` 落地，未启动游戏、未触发 GitHub Actions/iOS 构建；`main` 未动，既有等级上限/碎片×2/第 12 轮出怪修复不回退。

- **实现点（`presentation/legacy_souls.gd`）**：
  - 常量：`UPGRADE_HOLD_INTERVAL_SECONDS=0.05`、`UPGRADE_HOLD_INTERVAL_MS=50`、`UPGRADE_HOLD_LEVELS_PER_SECOND=20`、`UPGRADE_HOLD_EPSILON=0.000001`、`UPGRADE_HOLD_MAX_CATCHUP_TICKS=40`；静态 `upgrade_hold_due_ticks(elapsed, completed)` 按 50ms 取应触发次数（浮点抖动用 1µs 容差、已完成次数不回退、非有限值安全返回）。
  - 升级按钮仍为 `cultivation.button(14, _on_upgrade_click)`；连接 `button_down → _begin_upgrade_hold`、`button_up → _end_upgrade_hold`，保留原 `pressed` 单击路径；`_on_upgrade_click` 在长按结束后消费一次释放信号，不额外升级。
  - 长按状态机：按下只记录起点不立刻扣费；`_process(delta)` 累计按住时长，达到 50ms 触发首次升级，之后每 50ms 一次（按住 1s 稳定 20 级、2s 40 级；单帧最多补 40 tick 防卡死）；`_upgrade_hold_apply_tick` 每次重新 `SoulService.quote("upgrade")` 并 `apply`，校验 revision/铜钱/等级上限，资源不足或满级立即停止；失败只提示一次，不扣错误资源、不出现负余额/超上限。
  - 停止条件：松开（`button_up`/`_input` 触摸或鼠标抬起）、手指/鼠标移出按钮矩形（`InputEventScreenDrag`/`InputEventMouseMotion`）、触摸取消、弹窗（`_confirmation`/`evolution`/技能 wiki）出现、`close_cultivation`/打开进化/`_exit_tree`/应用失焦/暂停/面板隐藏，均清空按住状态并立即停止，后续 delta 不再补升；重复按下/重复 `button_down` 不叠加状态机；每次新按下重置抑制标记，长按释放后的 `pressed` 被消费，不额外触发单击。
  - 短按阈值说明：以首个 50ms tick 为长按起始边界；按下后 <50ms 松开仍走原 `pressed` 升 1 级；按住 50~99ms 首个 tick 升 1 级且释放点击被抑制，总结果仍为 1 级；≥100ms 进入连续多级（50ms/级）；按住 1.0s 触发 20 次升级。
  - 性能/刷新/音效：长按期间走轻量 `_refresh_cultivation_live()`，只更新等级 label、`SoulStat0..8` 属性与升级消耗/持有铜钱颜色，不再每 50ms 调 `_fill_cultivation()` 全量重建卡片/技能/词条；停止时做一次完整 `_fill_cultivation()` + 一次 `_play_upgrade_effect(起始等级)` + 一次 `LEVEL_UP` 音效；`_play_upgrade_effect` 开始前清理旧 `SoulUpgradeParticles*/SoulUpgradeGain*`，避免重复叠加；每级仍通过 `SoulService.apply` 正常落盘并 `profile_changed.emit()` 刷新 HUD 余额/属性。
  - 存档一致性：每级 `SoulService.apply` 提交 SaveStore 并递增 revision；测试核对 SaveStore 重开等级/铜钱与 `SaveValidator` 通过，界面等级/属性/消耗文本与存档同步。
- **新增测试（Godot 4.7.2 headless，`/home/user/XYDS_work/build/dsxy`）**：
  - 新增 `test_soul_upgrade_hold_unit.gd`：**18 passed / 0 failed**（50ms/20 级/秒常量、最大补帧 40；0/负/0.001/0.049→0、0.05→1、0.099→1、0.10→2、0.50→10、1.0→20、1.05→21、2.0→40、已完成次数不回退、INF/NAN 安全、20×0.05 浮点累积命中 20）。
  - 新增 `test_soul_upgrade_hold_integration.gd`：**70 passed / 0 failed**（真实 `LegacySouls` + `SoulService` + `SaveStore`：短按升 1 级/扣 1 次费/1 音效/UI 一致；按 50ms 连续 20 tick 每 tick +1→1s 升 20 级且每 tick 状态、无每 tick 音效/动画、卡片/等级/属性节点保持同一对象防全量重建、profile 变化 20 次、松开释放 `pressed` 不额外升级、最终刷新/音效 1 次/特效 ≤9 个、存档重开等级铜钱一致且 validator 通过；单帧 delta=2s 升 40 级并持久化；49ms 不升/50ms 首次升的阈值边界；重复按下不叠定时器 0.5s 只升 10 级；松开立即停止、移出按钮停止、触摸取消停止、确认弹窗出现停止、`close_cultivation` 停止且不崩溃；铜钱恰好够 3 级时自动停在第 3 级余 100 不扣负、0.05s 首 tick 铜钱不足只提示 1 次并停、后续 delta/click 不刷屏不升级；满级前 2 级长按停在满级且只扣 2 次费、起始满级长按只提示 1 次等级/铜钱不变）。
  - 既有全量回归保持：`test_gate_unit.gd` **188/0**、`test_arena_integration.gd` **116/0**、`test_bulk_scenes.gd` **21/0**、`test_all_scenes_runtime.gd` **11/11 类 / 0 failed**、`test_level_uncap_unit.gd` **53/0**、`test_level_uncap_integration.gd` **25/0**、`test_soul_fragment_drop_unit.gd` **46/0**、`test_soul_fragment_drop_integration.gd` **27/0**。
  - 日志刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,level_unit_out,level_int_out,soul_unit_out,soul_int_out,soul_hold_unit_out,soul_hold_int_out}.txt`。
- **文档**：本文件追加 §12；`01_改动说明.md`、`02_测试报告.md` 追加本轮条目。
- **风险/限制**：沿用现有按钮触摸/鼠标输入；未启动实机，手指触摸手感、长按释放音效叠加观感、布局需用户实机验证；长按期间每级仍写一次存档（保持逐级一致，未做批量合并写盘）；长按结束只播放一次升级特效/音效（非逐级动画）；正常分支仍无低难度专属功能。


## 13. 2026-12-20 第 13 轮（Round 13）出怪漏刷根因修复：撤回 Round 10 默认 owner gate 与 Round 12 owner-blocked 清房/出口派生排除（补充 §8–§10，保留 §11–§12 功能）

用户反馈第 3 章以后普通/计时章节、前两章计时章节、倒计时章节及镇妖塔“后续怪不刷但提前过关/下一层”。本轮按“先 4 路并行审计 → 交叉质证 → 签署共识 → 再改代码”流程完成，未启动游戏、未触发 GitHub Actions/iOS 构建，`main` 未动，正常分支专属功能（等级无上限、碎片 ×2、斗魂长按 50ms/级）全部保留。

- **审计与共识（证据目录 `docs/spawn_rework/audit_20261220/`）**：A 数据审计（226 场/439 CF/2290 怪；前两章普通 30 场/256 怪）、B 门控代码审计（Round 10 gate 默认 ON 与 Round 12 排除链路）、C headless 双轨反事实（ON 可达 1286 → OFF 可达 2188，恢复 902，off-lost=0；437 CF 0 空框）、D 镇妖塔专项（27 层全多 CF、86 CF、496 怪、owner 门锁 367 只、27 出口均在非 owner CF 槽、无专用波次生成器）；四路 discussion + signoff + `consensus.md` 一致通过 V1。
- **根因**：Round 10 `CF_HERO_OWNER_GATE_DEFAULT=true` 使多 CF 房中未命中 `hero.raw[19]` 的 CF 在 `spawn_gate.gd:413-414` 永久早退，其第 2/3/4 波（mode2/mode3 链）永不显示；Round 12 又把这些 owner-blocked 子怪排除出 `remaining`/首领/出口派生释放，owner 组清完即 `remaining=0` 提前 `cleared`。前两章普通单 CF 房唯一 CF 必命中 raw19，故正常。
- **代码（`domain/spawn_gate.gd`）**：`CF_HERO_OWNER_GATE_DEFAULT := false`，保留 `set_cf_hero_owner_gate()` 与 `is_cf_owner_blocked/is_owner_blocked_enemy` 供显式 ON 对照；`is_clear_excluded(actor_index)` 只返回 `is_default_hidden(actor_index)`（仅 hidden override；dual 不属 hidden override）；`is_exit_released(exit_actor)` 删除“全部 owning CF 被挡则派生放行”，仅无 CF 槽或 `_released` 为 true；保留 mode2 一次性闩、相机世界矩形、entry grace 96、snapshot v5 与 v1–v4 迁移、fail-open。`combat_arena.gd`/`save_validator.gd` 复用 `is_clear_excluded` 自动生效，本轮无 diff。塔 s150 a7（bHeiwuchang）、s219 a22（bLongwangHard）按既有“非 boss 且机器名非 e 开头不计数”规则不计数，不属恢复项；s164 a11 orphan 保持恒隐。
- **倒计时/特殊模式**：`money`(s287–291)、`god_fight`(22 场)、`boss_rush`(s239) 被 `SpawnGate.applies()` 的 `SPECIAL_KINDS` 排除、不建门控，R10/R12 对其不生效；四路一致本轮不改、代码冻结，列入后续专项 P-S1~P-S4 与实机验证，不宣称已修。
- **测试（Godot 4.7.2 headless，独立正常分支工程 `/home/user/XYDS_work/build/dsxy_normal`）**：
  - `test_gate_unit.gd` **192/0**；`test_arena_integration.gd` **119/0**；`test_bulk_scenes.gd` **21/0**；`test_all_scenes_runtime.gd` **11/0**（`R13_EXCLUSIONS hidden_rooms=16 hidden_enemies=18 single_owner_exits=224 shared_exits=2 bad=0`）。
  - 新增 `test_spawn_wave_chain_integration.gd` **25/0**：s111 后段多 CF 第 1→2/3 波链、先关单 CF 不 cleared、全杀 8 只才 cleared；s148 塔 4 CF/22 怪全触发、部分 CF 清完不 cleared、全杀才 cleared；s157 塔 mode1→杀 a4→a3→杀 a3→a28–a31 三/四波链、先关 CF1 remaining=15 不 cleared、全杀 25 只才 cleared；s150 a7 保持既有不计数。
  - 既有回归保持：`test_level_uncap_unit.gd` **53/0**、`test_level_uncap_integration.gd` **25/0**、`test_soul_fragment_drop_unit.gd` **46/0**、`test_soul_fragment_drop_integration.gd` **27/0**、`test_soul_upgrade_hold_unit.gd` **18/0**、`test_soul_upgrade_hold_integration.gd` **70/0**。
  - 日志刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,level_unit_out,level_int_out,soul_unit_out,soul_int_out,soul_hold_unit_out,soul_hold_int_out,spawn_wave_chain_out}.txt`。
- **文档**：新增 `docs/spawn_rework/10_第13轮出怪漏刷根因审计与修复_20261220.md` 与 `docs/spawn_rework/audit_20261220/`（A–D 报告、discussion、signoff、consensus、master_table.csv、tower_floor_table.json、discussion_C.json）；更新本文件、`01_改动说明.md`、`02_测试报告.md`。
- **风险/限制**：未启动游戏，实机由用户验证；H1（owner gate 是否忠实原版）未闭环，默认 false 基于 r8-1 数据契约与反事实可达证据；75 只 mode3/部分 mode2/宽屏相机/塔多层接力/旧快照恢复待实机；倒计时三模式未改、未复现漏刷，仍需专项与实机，不应当作已修复。未触发 GitHub Actions / iOS 构建。


## 14. 2026-12-20 Round 14 全怪同时出场根因修复：原版 CF `raw[23]` 后继链式武装（补充 §13，保留全部正常分支专属功能）

用户 Round 13 后反馈“怪物数量正常了，但走两步所有怪一股脑全出来；前两章普通每怪有各自隐藏/分批条件，后几章普通/镇妖塔/计时关不应同时出现”，并要求至少两路独立子线程复核、交叉质证一致后才改代码。本轮按六路并行只读审计（A 数据、B 代码、C 运行时模拟、D 塔/计时专项、E 独立原版字段语义复核、F 独立行为反例复核）→ 互相审阅 → 六路均“有条件同意 V14”无反对票 → 实施；未启动游戏、未触发 GitHub Actions/iOS 构建，`main` 未动。

- **根因（高置信推断，真机 hook 未跑，措辞保留待证）**：原版 CF 有 `+0x3a4` 武装锁与 `+0x3a5` 几何触发锁；`checkFieldClosed@0xab3130` 末尾 `0xab31a6` 写 `[[CF+0x3c0]+0x3a4]=1` 武装后继，`+0x3c0` 由 `initLinkedObjData@0xab28d8` 按“子.actorId==CF.attr23（0x80000017）”选定；原始 CF `raw[23]` 即 attr23。全库 214 条指向同房真 CF、1 条指门（s302 CF1→2→清洗 −1）、224 条 −1；224/224 尾 CF 持出口门；115 个多 CF 房链头与 `hero.raw19` 115/115 一致；111 个单 CF 房自武装；沿链 0 孤立/不可达 CF。样例：s111 1→8→9、s20 29→22→8、s148 8→7→6→4、s157 7→6→5→1、s158 4→3→2→3 环、s302 raw23=2 指门→−1。Round 10 P2“0 条 CF→CF”只统计五槽 raw18–22，与 attr23/+0x3c0 接力回指是两套通道（B/E/F 判定为通道混淆）。Round 13 后 SpawnGate 无 armed 状态，第 3 章后/塔多 CF 近全房重叠且子怪 mode1 为主，走出 entry grace 96px 后多个 CF 同帧/相邻 tick 几何命中，后续怪一起显形；前两章普通多为单 CF 或 mode2/mode3 自身条件故正常。
- **量化证据**：C 路模拟链语义后 96px 可见量 L 347→123、T 300→65；300px 满显场 L 46→1、T 20→0；N 参考 53→49（96px）/76→66（300px）不回归；终态非 hidden override 可达 N254/E108/L1406/T495 不变、无新死锁；32 个近入口多 CF 同帧全显反例被覆盖。
- **数据**：两分支 `docs/spawn_rework/analysis/spawn_runtime.json` 每个 CF 新增 `next_cf`（来自原始 room `raw[23]`，同房真 CF 或 −1，s302→−1；保持 schema `r8-1`/CRLF）；`assets/compiled/spawn_runtime.bin` 用 `compile_spawn_runtime.gd` 重编译（`COMPILED size=2576440 schema=r8-1 scenes=226`）。
- **代码（`domain/spawn_gate.gd`，两分支逐字节相同）**：新增 `CF_RELAY_CHAIN_DEFAULT:=true`、`cf_relay_chain`、`set_cf_relay_chain()`、`_next_cf/_heads/_armed/_relay_armed`、`_chain_rebuild_armed()`、`is_armed()/chain_head_ids()/next_cf_of()`；setup 解析并清洗 `next_cf`（非整数/self/不存在/指门→−1），计算 in-degree=0 链头；无有效链数据 fail-open 全 CF 武装。evaluate A 仅 `_armed` 且未触发的 CF 按自身 rec15（0=hero 点、1=相机世界矩形）触发；owner gate 显式 ON 时放行 `_relay_armed` 后继，仍默认 OFF。evaluate C CF 子怪全死关门、释放 ok 槽出口并幂等武装 `next_cf`（已 closed 后继 no-op，不复活、不重复放门）；后继仍需后续 tick 自身几何命中才触发。restore 后按 closed+链头重算 armed/relay，快照仍 v5 不加字段，v1–v5 旧档兼容。mode1/mode2（原版 `+0x2a0` 命中后锁存，保留 `mode2_rehide_on_leave` 诊断）/mode3 血量死亡锁存、hidden override 18 只、清房/出口、entry grace 96px、特殊三模式（`money/god_fight/boss_rush` 不走 SpawnGate，本轮未改）全部保留。
- **s75 共享出口**：门14 挂链头 CF1 与尾 CF16；CF1 关后 `is_exit_released(14)` 先为真，但 `CombatArena.exits_available()` 需 `cleared && remaining==0 && 无存活 boss`，门美术仅在 `exits_available()` 时可见；真实 Arena 测试验证 CF1/CF15 关后 remaining 7/4、未 cleared/出口不可用/门不可见，CF16 全杀才过关，不提前过关。
- **测试（Godot 4.7.2 headless）**：正常分支工程 `build/dsxy_normal` 全量 rc=0/0 failed：`test_gate_unit.gd` **217/0**（含链头/后继、s111/s148/s157/s158 环/s302、s210/s342 链式、诊断开关、legacy fail-open、波次中途 v5 快照恢复、v1–v4 旧档链式恢复、s75 gated）；`test_arena_integration.gd` **123/0**（s20 全链 29→22→8、未杀完不 cleared/出口不释放、全杀 20 才 cleared/出口可见、恢复）；`test_bulk_scenes.gd` **21/0**；`test_all_scenes_runtime.gd` **11/11 类 0 failed**（226 场/439 CF/2290 敌全链可达且全关，entry 32 房 bad=0，`R13_EXCLUSIONS` 16/18/224/2 bad=0）；`test_spawn_wave_chain_integration.gd` **54/0**（s111 1→8→9、s148 8→7→6→4、s157 7→6→5→1+CF1 内 mode 链、s75 共享出口不提前过关、s158 环回 no-op 不复活）；既有回归 `level_uncap` 53/0、25/0；`soul_fragment` 46/0、27/0；`soul_hold` 18/0、70/0。
- **文档与证据**：新增 `docs/spawn_rework/11_第14轮全怪同时出场_CF链式武装_20261220.md`、`docs/spawn_rework/audit_20261220/r14/`（六路报告/签署/共识/关键 CSV+JSON）、`docs/spawn_rework/tests/*_out.txt`（本轮已刷新）；更新本文件、`01_改动说明.md`、`02_测试报告.md`；测试 `entry_world_first_frame.json` 与四个主测试脚本同步更新。
- **风险/未闭环**：① `raw23↔attr23` 与 `+0x3c0/+0x3a4` 写点未在运行进程 hook 终验（建议验收点 `0xab2950/0xab31a6/0xab3420`），推翻则按 `set_cf_relay_chain(false)` 回退复议；② mode2 原版命中锁存 vs 用户“位置动态”口径分歧已显式记录；③ entry grace96 为 Round 11 可玩项非原版值；④ s158 环/s302 悬空为数据异常，用通用 no-op/清洗兜底，无场景硬编码；⑤ 特殊三模式未改；⑥ 未启动游戏界面/未触发构建，实机观感与真机验证由用户完成。