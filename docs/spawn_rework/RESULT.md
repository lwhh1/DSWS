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

## 11. 2026-12-18 第 13 轮 福利/低难度分支（元宝获得入口 + 击杀敌怪经验×20 + 斗魂变身时长×10 + iOS 低难度共存包）

> 注：元宝入口交互已由 §12（2026-12-19）替代——原商城“领取元宝 +100”按钮已移除，改为城镇 HUD 元宝框右侧“+”弹出数量输入框直接 `+N`；其余斗魂×10、击杀经验×20、iOS 共存包等仍有效。本节保留原记录。

用户最终明确：本分支包含元宝获得入口、击败敌怪经验×20、斗魂变身时长×10，并调整同一 iOS build 流程产物标识与正常版共存；不改怪物 HP/攻击/防御/速度/AI/掉落/数量/出怪逻辑，不改通用伤害倍率、斗魂技能冷却/充能/回血等。2026-12-18 并行 5 路只读子线程（元宝经济、击杀经验、iOS 构建/共存、测试/分支回归、09 文档结构）核对；2026-12-19 追加 2 路只读核对（斗魂计时链路、斗魂 UI/状态/存档/测试）后落地：

- **分支**：从 `feature/original-spawn-system` HEAD `36db3d3418c5a2e330e9422af5602ecebd782565` 新建独立分支 `feature/easy-yuanbao-exp20`（远端无同名）；`feature/original-spawn-system` / `main` 未改；未触发 GitHub Actions/iOS 构建。
- **集中配置**：新增 `domain/reward_boost_rules.gd`（`RewardBoostRules`）——`KILL_EXP_MULTIPLIER=20`（改 1 恢复原版）、`WELFARE_YUANBAO_AMOUNT=100`、`WELFARE_YUANBAO_DAILY_LIMIT=0`（**0=不限次数**）、`KILL_EXP_SAFE_CAP=1000000000`、`WELFARE_YUANBAO_SAFE_CAP=9007199254740990`；旧 `WELFARE_DAY_KEY`/`WELFARE_USED_KEY` 常量已删除，新档不写旧字段；提供 `scale_kill_experience`（非正倍率按 1、防溢出）、`welfare_yuanbao_status(state)`、`claim_welfare_yuanbao(next)`（无日期/次数拦截，只校验负余额/入口关闭/余额上限，成功才改状态）；斗魂新增 `DOUHUN_DURATION_MULTIPLIER=10.0`（改 `1.0` 恢复原版）、`DOUHUN_DURATION_SAFE_CAP=1000000000`、`scale_soul_duration`、`rescale_soul_remaining`。
- **斗魂变身时长×10（2026-12-19 追加）**：时间单位为 arena tick（`CombatArena.TICK_RATE=40`，1 tick=0.025s）；`SoulService.linked_row` 表 11 全部 11 个斗魂基础 `row[5]=1400` tick=35.0s，3 星以上追加 `row[26]` 为 1200/1800/3000 tick，原版总时长 1400/2600/3200/4400 tick（35/65/80/110s）；×10 后基础 **14000 tick=350.0s**，含追加为 **26000/32000/44000 tick（650/800/1100s）**。`presentation/combat_soul.gd:36` 改为 `RewardBoostRules.scale_soul_duration(int(row[5])+int(effects.duration))`，`remaining=duration` 的 ENTERING→ACTIVE 两处自动跟随，ACTIVE 仍每 tick `remaining-=1`；`start_transform` 仍要求 `phase==READY`（变身中再次触发拒绝），结束后 RETURNING→CHARGING 需重新蓄满 `charge` 才能再次变身。`presentation/legacy_hud.gd:626` 进度条分母加 `maxf(1.0,duration)` 并 `clampf(0,100)`，无倒计时文本/固定秒数。存档 `checkpoint()` 新增可选 `duration_multiplier=10.0`，`restore_checkpoint()` 对旧档无标记按 1.0 将 `remaining` ×10（自带标记的新档保持原值，改回 1.0 时自动 ÷10）；`SaveValidator._combat_soul` 的 `remaining` 上界同步改为 `scale_soul_duration(base, max(saved,current))` 并兼容可选标记。不改技能冷却/充能/伤害/回血/经验/元宝/怪物。
- **元宝入口（无限+无锁连点）**：`presentation/legacy_store.gd` 商城页左上（`Rect2(184,62,220,44)`，`StoreClaimYuanbao`）按钮始终显示“领取元宝 +100”且可点（仅 `AMOUNT<=0` 时禁用关闭），不再出现“今日已领取”；`refresh_profile` 同步钱包与按钮。`presentation/main.gd` `_show_shop` 连接 `_claim_welfare_yuanbao`：**无 busy 锁/无冷却/无等待**，每次点击同步入账并立即 `saves.commit`、刷新 `world.profile`/`_update_balance`/商城/提示/音效，连续快速点击每次 +100 不吞点击；保留试玩跳过、页面守卫、`_position_checkpoint`、日志 `DSXY_WELFARE_YUANBAO_CLAIM`（amount/balance/unlimited/revision）；不写 `receipts`、不伪造充值。`services/save_validator.gd` 已移除旧 `welfare_yuanbao_day`/`welfare_yuanbao_used` 校验，旧档带旧字段仍兼容且不拦截，schema=1 不变。
- **击杀经验×20**：`domain/ground_loot_rules.gd` 新增 `kill_experience()` 包 `RewardBoostRules.scale_kill_experience(experience(...))`，原 `experience()` 公式未改；`presentation/combat_arena.gd` 仅 `fighter_died` 的 `attacker.hero_controlled` 击杀经验信号改调用 `kill_experience`。任务/签到/成就/结算/礼包/道具等经验路径未动；升级由既有 `Progression.settle` 自然加快；BossRush/招财等共用同一击杀信号也会放大，属统一“击杀敌怪经验”规则。
- **iOS 同一 workflow/产物标识**：`.github/workflows/ios.yml` 保持唯一工作流与原有导出/Xcode/无签名/打包步骤；env `RELEASE_TAG_PREFIX=ios-easy`、`BUILD_LABEL=低难度版本（元宝入口+经验20倍）`、`ASSET_PREFIX=DSWS-easy`、`IPA_NAME=DSWS-easy-unsigned.ipa`；发布 tag `ios-easy-<run>-<shortSHA>`、资产 `DSWS-easy-<shortSHA>-r<run>.ipa`、标题 `低难度版本（元宝入口+经验20倍） · iOS build #<run> (<shortSHA>)`、正文含功能（元宝不限次数免费领取、每次+100 + 击杀经验×20）/Bundle ID/显示名 `DSWS-Easy`/共存说明、失败日志 artifact `ios-easy-logs-<run_id>`；tag 与正常版 `ios-...` 命名空间隔离不覆盖正常 Release。`workflow_dispatch` 可手动选分支，`push` 仍仅 `main`（push 本分支不会自动触发 Actions）；用户自行 Actions → Build iOS IPA → Run workflow → `feature/easy-yuanbao-exp20` 构建。
- **iOS 共存身份**：`export_presets.cfg` iOS preset：`application/bundle_identifier="com.lwhh1.dsws.easy"`（正常版 `com.lwhh1.dsws`）、`short_version="0.13"`、`version="143"`（正常版 142）、`CFBundleName`/`CFBundleDisplayName`=`DSWS-Easy`（纯 ASCII，兼容 SideStore `appIdName`；原中文显示名导致实机安装报 `appIdName` 非法）；`project.godot` `custom_user_dir_name="DSXYOfflineEasy"`（正常版 `DSXYOffline`），`config/name="DSWS"` 保持以沿用 Xcode scheme `DSWS`；Android preset 未改；靠不同 bundle id 独立沙盒容器实现 iPhone 与正常版共存/独立存档。
- **测试（Godot 4.7.2 headless + 静态 Python，`build/dsxy`）**：
  - 既有回归：`test_gate_unit.gd` **188/0**、`test_arena_integration.gd` **116/0**、`test_bulk_scenes.gd` **21/0**、`test_all_scenes_runtime.gd` **11/11 类 / 0 failed**（226 场景/439 CF/2290 敌；`OWNER_EXCLUSIONS rooms=113 enemies=903 auto_exits=114 shared_exits=1 bad=0`；`ENTRY_FIRST_FRAME rooms=32 bad=0 grace_bad=0`；failures 全 0）。
  - 扩展 `test_easy_boost_unit.gd` **59/0**（默认常量（DAILY_LIMIT=0 无限、斗魂10.0）、x20/x1、0/负数/非正倍率/上限/溢出、原 experience 各等级差逐档不变、升级对比、元宝连续 5 次/20 次每次 +100、不写旧字段、旧档带旧 day/used 任意值仍合法且可连续领取、负余额/上限/JSON+SaveValidator/SaveStore 落盘重开；斗魂：11 行基础 1400 tick、×10 为 14000/26000/32000/44000、倍率 1.0 恢复原版、非正/INF 兜底、安全上限、星级 0/3 追加、remaining 旧档×10/新档保持/回退÷10、SaveValidator 接受 14000 与旧档 1400、拒绝 14001/非法倍率/非 ACTIVE 非零 remaining）。
  - 扩展 `test_easy_boost_integration.gd` **31/0**（真实 Arena 击杀 a4：base=680→earned=[13600]，非英雄击杀不发经验；真实 scene 15 斗魂：基础 1400 tick/35s、duration=14000 tick/350s、真实 tick 进入 ACTIVE 且 remaining=14000、变身中 start_transform 被拒、连续 1401 tick 后仍 ACTIVE（remaining=12599）、不改充能容量/金币/元宝/经验/等级/冷却、快照保存 duration_multiplier=10 与 scaled remaining 且通过 SaveValidator、真实 restore() 恢复一致、旧档 remaining=700 无标记 restore 后变 7000、清零后正常 RETURNING→CHARGING 并清空 health/active_skill/cooldowns、随后可再次蓄满变身并恢复 14000 时长；真实 LegacyStore 按钮连续 5 次点击至 500/第 6 次至 600、不写旧字段、无重叠）。
  - 新增 `check_easy_ios_config.py` **24/0**（export_presets/project.godot 解析、bundle id/显示名/版本差异、`CFBundleName`/`CFBundleDisplayName` 为 ASCII `DSWS-Easy` 且满足 `appIdName` 合法标识符、additional_plist_content 无非 ASCII、project config/name 与 iOS preset 名 ASCII、Android 未动、YAML 语法、单 workflow、workflow_dispatch、push 仅 main、easy tag/asset/IPA/标题/正文/失败日志、notes 共存身份/ASCII 显示名与“不限次数免费领取，每次+100”文案、scheme DSWS）。
  - 日志：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,easy_unit_out,easy_int_out,easy_ios_config_out}.txt`。
- **文档**：新增 `09_低难度分支说明_20261218.md`（5 路审计、改动文件/行号、集中常量与关闭方法、入口操作、同一 workflow 触发与 IPA 识别、共存安装说明、测试结果、验收与风险）。
- **风险/限制**：未启动游戏界面、未实际触发 iOS Actions 构建；界面布局与真机共存需用户实机验证；低难度 IPA 仍无签名需自行重签；显示名固定为 ASCII `DSWS-Easy`（规避 SideStore `appIdName` 拒绝中文，勿改回中文）；元宝不限次数、无 busy 锁/无冷却/无每日限制（本地单机爽玩福利，不联网/不涉及充值；快速连点逐次同步落盘递增 revision）；斗魂变身时长×10 只拉长 ACTIVE 窗口（基础 35s→350s，满星最高 110s→1100s），旧档无标记按 1.0 restore 时 ×10，便于后续再调倍率；未启动游戏，实际观感需用户实机验证；r8-1 数据/bin 与 v5 快照 schema 未改，原出怪逻辑无回归。


## 12. 2026-12-19 第 14 轮 铜钱礼包“+”两段式数量购买 + 元宝“+”直接输入 N 入账（补充 §11，不回退既有福利/斗魂/出怪逻辑）

用户追加两项“爽玩”交互：① 铜钱显示框右侧“+”→小窗“购买”→数量输入小窗，输入 `100` 即买 100 个铜钱礼包（元宝×N 扣费、礼包内容×N 入账）；② 元宝显示框右侧“+”→直接弹输入框，填 N 得 N 元宝，不限次数/无冷却/无 busy 锁，原“领取元宝 +100”按钮可移除或改为此入口。基线为 `feature/easy-yuanbao-exp20` 上一提交 `f96a920b4c2af73a03c21ac8e6d3d0a4c9e5afac`；本轮继续并行 2 路只读审计（铜钱/元宝 HUD 与输入弹窗、礼包/购买/存档链路）后落地，未启动游戏、未触发 GitHub Actions/iOS 构建。

- **入口 UI 路径**：
  - 城镇 HUD 铜钱数字框（widget 56）右侧现有加号按钮 **widget 48**（`coins_gift`）：点击 → `CoinGiftEntryPrompt` 小窗（标题“铜钱礼包”，显示“售价 210 元宝 / 个 + 铜钱 +180000 经验 +34000”，按钮“购买/取消”）→ 点“购买” → `CoinGiftQuantityPrompt`（输入框 `PurchaseQuantity`，默认 1，1～9999，数字键盘/iOS Done，显示“共 N 个礼包 合计 210×N 元宝”与每份内容，余额不足/非法输入时提示并禁用“购买”）→ 输入 `100` 确认 → 扣 21000 元宝，+18,000,000 铜钱，+3,400,000 经验；取消/关闭不变化。
  - 城镇 HUD 元宝数字框（widget 55）右侧加号按钮 **widget 50**（新增绑定 `ingots_gift`，并加入 `collect_opening_art` 31 组预加载）：点击直接 → `YuanbaoGrantPrompt`（输入框 `GrantQuantity`，默认 100，1～1,000,000,000，数字键盘/iOS Done，预览“将获得 N 元宝”，按钮“领取/取消”）→ 确认/Done 后 `+N` 元宝；非法/0/负数/超上限/超安全余额禁用并提示，取消不变更。原商城左上“领取元宝 +100”按钮（`StoreClaimYuanbao`）及 `claim_yuanbao_requested` / `_claim_welfare_yuanbao` 已移除，避免重复入口。
- **礼包配置（沿用现有商城，不另造数值）**：`PurchaseService.COIN_GIFT = "54:0"`，单价 **210 元宝/份**；每份内容 **180000 铜钱 + 34000 经验**（`rewards_for` 实测：两条 coins 150000+30000，两条 xp 24000+10000；其中“经验丹”道具 kind 为 `xp`）。`rewards_for(offer_id, hero, seed, quantity)` 对非商城礼包（`offer_table != 25`）按 quantity ×N（带上限保护）；`buy()` 将 `COIN_GIFT` 纳入批量白名单（1～9999），扣 `单价×N`、发奖 ×N、`receipts` 记 `quantity=N`；非商城其它礼包仍强制 1 份。`grant_welfare_yuanbao(next, amount)` 直接 `next.ingots += amount`，输入多少得多少，无次数/日期/冷却/旧字段限制；超过单次上限 10 亿或余额安全上限 `9007199254740990` 拒绝且不静默少给。无购买冷却锁（`PurchaseService._busy` 仅单次同步提交内防重入）；防单价×数量溢出、负余额拒绝、货币入账安全上限封顶；schema=1 与旧档兼容。
- **代码文件**：
  - `domain/reward_boost_rules.gd`：新增 `WELFARE_YUANBAO_MAX_GRANT=1000000000`、`WELFARE_YUANBAO_GRANT_ENABLED=true`、`parse_welfare_yuanbao_grant(text)`、`grant_welfare_yuanbao(next, amount)`；保留旧 `claim_welfare_yuanbao` 供兼容回归（新 UI 不再调用）。
  - `services/purchase_service.gd`：`SAFE_CURRENCY_CAP`；`rewards_for` 非商城礼包 ×quantity；`buy` 允许 `COIN_GIFT` 批量 1～9999、单价×数量溢出/负余额安全校验；`grant` 货币/经验入账安全封顶。
  - `presentation/legacy_confirmation.gd`：`open_shop_quantity` 扩展 `unit_name/detail/available` 与余额不足提示；新增 `open_coin_gift_intro`（首窗“购买/取消”）、`open_yuanbao_grant`（元宝输入框/预览/“领取/取消”）；`_build` 的 `k.png` 空纹理保护使 headless 可测。
  - `presentation/legacy_hud.gd`：31 组预加载补 widget 50；城镇 HUD 新增 `_action(50, "ingots_gift")`。
  - `presentation/legacy_store.gd`：移除 `claim_yuanbao_requested` 信号、`StoreClaimYuanbao` 按钮与刷新函数；保留钱包刷新与正常商城/购买逻辑。
  - `presentation/main.gd`：路由 `ingots_gift`；`_show_coins_gift()` 无 `return_action` 时走两段式铜钱礼包入口（旧 `return_action` 兜底页保留）；新增 `_coin_gift_summary`、`_show_coin_gift_entry`、`_show_coin_gift_quantity_prompt`、`_show_ingots_gift`、`_grant_welfare_yuanbao_amount`；`_buy(id, quantity=1)` 支持批量；`_show_shop` 移除旧领取连接；提交成功后刷新 `world.profile`/HUD/存档并弹提示、打日志 `DSXY_WELFARE_YUANBAO_GRANT`。
  - 测试/文档：`docs/spawn_rework/tests/test_easy_boost_unit.gd`、`test_easy_boost_integration.gd`、`docs/spawn_rework/09_低难度分支说明_20261218.md`、`docs/spawn_rework/RESULT.md`、`docs/spawn_rework/tests/*_out.txt`。
- **测试结果（Godot 4.7.2 headless + 静态 Python，`/home/user/XYDS_work/build/dsxy`）**：
  - 既有全量回归：`test_gate_unit.gd` **188/0**、`test_arena_integration.gd` **116/0**、`test_bulk_scenes.gd` **21/0**、`test_all_scenes_runtime.gd` **11/11 类 / 0 failed**（226 场景/439 CF/2290 敌，failures 全 0；`OWNER_EXCLUSIONS rooms=113 enemies=903 auto_exits=114 shared_exits=1 bad=0`；`ENTRY_FIRST_FRAME rooms=32 bad=0 grace_bad=0`）。
  - `test_easy_boost_unit.gd`：**91 passed / 0 failed**（在原有 59 基础上新增元宝“+”解析/入账 32 项：入口默认开启、1/100/99999、空/非数字/0/负数/小数/超单次上限、顺序 100100、30 次 +100 无锁、旧字段不写/旧档兼容、负余额、近安全上限拒绝/恰好补满/满额拒绝、validator 与存档往返）。
  - `test_easy_boost_integration.gd`：**83 passed / 0 failed**（在原有 31 基础上新增 52 项：HUD widget 48/50 存在/紧贴数字框/信号动作；铜钱两段式首窗文案与购买/取消、数量窗键盘属性、非法输入、输入 100 显示 21000 元宝、确认后扣费/入账/回执/存档/HUD/钱包刷新、旧商城按钮移除且正常商城仍 2 tabs/18 商品、连续两次购买无冷却、余额不足拦截与拒绝、取消；元宝弹窗默认/非法/超上限/近上限/负余额、取消、1/100/99999（99999 用 Done 提交）累计 100100、旧字段不写、HUD/钱包刷新、存档往返、连续 5 次 +100 无锁/冷却、旧档带 day/used 兼容）。
  - `check_easy_ios_config.py`：**24 passed / 0 failed**。
  - 日志已刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,easy_unit_out,easy_int_out,easy_ios_config_out}.txt`；`easy_int_out.txt` 因 headless 测试工程缺美术资源仍有占位资源缺失/绘制噪声，但无本轮新增逻辑报错、测试 PASS 且退出码 0。
- **风险/限制**：未启动游戏实机，两段小窗在真机上的键盘遮挡、排版与点击手感需用户验证；铜钱礼包沿用 `54:0`（含 34000 经验/份，批量购买同时 ×N 放大经验），未改礼包内容/单价，如需只加铜钱应改 `purchase_service.gd` 的 `COIN_GIFT` 配置/表 54；元宝输入单次上限 10 亿、余额安全上限约 9e15，超过拒绝；无 busy 锁/无冷却/无次数上限为本分支明确“爽玩”要求；未触发 GitHub Actions/iOS 构建，原出怪/存档 schema 未改。


## 13. 2026-12-19 第 15 轮 取消角色 88 级等级上限（89+ 每级固定沿用 87→88 经验，补充 §12，不回退既有福利/斗魂/出怪逻辑）

用户追加需求：角色当前 88 级上限，改为无上限；88 级以后每一级升级所需经验固定采用原“87 升 88”的经验值。基线为 `feature/easy-yuanbao-exp20` 上一提交 `2d7d5c777ec7e8ffa86632363fece91e7418c542`（`2d7d5c7`）；本轮并行 2 路只读审计（等级上限 UI/成长/结算链路、存档/校验/数据边界）后落地，未启动游戏、未触发 GitHub Actions/iOS 构建。

- **核心实现（`domain/progression.gd`）**：
  - 常量：`ORIGINAL_MAX_LEVEL = 88`（保留原曲线边界）、`FLAT_STEP_SOURCE_LEVEL = 87`、`MAX_LEVEL = 1000000`（安全大上限，不是 88 截断；防整数/存档溢出）、`SAFE_XP_CAP = 9007199254740990`（对齐 `SaveValidator`）。
  - 经验阈值：原 87→88 单级经验 `flat_step = threshold(87)-threshold(86) = 30,540,945 - 29,510,070 = 1,030,875`；`threshold(level)` 对 `<88` 保持原多项式（1~87 级升级目标含 87→88 逐级逐英雄不变），对 `>=88` 返回 `threshold(87) + flat_step * (clamp(level,88,MAX_LEVEL)-87)`（`threshold(88)=31,571,820`，不再使用原多项式 `31,595,550`；89→90 及后续每级增量恒为 1,030,875）。
  - 升级循环：`settle()` 1~87 级仍按原曲线逐级判定，87→88 边界不变；进入 87 后在满足 `threshold(87)` 时用 `(xp - threshold(87))/flat_step + 1` 一次计算可升到等级并夹 `MAX_LEVEL`，避免超大经验逐级循环卡顿/溢出；每升 1 级仍 +1 技能点；`xp` 全程保留不清零；旧 88 级档带累计经验可在后续结算继续升级。
  - 经验条：`bar()` 移除满级强制满格；88、89… 级容量恒为 1,030,875，真实进度按 `xp - previous` 夹取；新增 `add_xp(state, amount)` 安全封顶 `SAFE_XP_CAP`（负数忽略），防经验入账溢出。
- **联动改动**：
  - `presentation/legacy_hud.gd`：删除 `level >= MAX_LEVEL` 时的“经验值 已满级”文案，统一显示 `经验值   x/y`，88/89+ 经验条正常刷新。
  - `presentation/main.gd`：清房与离场结算两处 `next.xp += pending_xp` 改用 `Progression.add_xp(next, pending_xp)`；其余 `settle` 入口自动沿用无上限。
  - `services/save_validator.gd`、`domain/boss_rush_rules.gd`、`services/script_service.gd`：均引用 `Progression.MAX_LEVEL`，自动放宽到 1,000,000；旧 88 级档 schema=1 无迁移直接兼容；89+ 存档/斗神战快照/脚本设等级不再被拒或被压回 88。
  - 属性成长 `domain/combat_rules.gd` 与战力 `presentation/legacy_hero_power.gd` 原线性公式天然支持 89+，未改公式；宝石/斗魂/技能/装备强化各自独立等级上限未误改；斗神战/招财/抽奖/神器礼包按等级选档对 89+ 无数组越界。
- **新增测试与全量回归（Godot 4.7.2 headless + Python，`/home/user/XYDS_work/build/dsxy`）**：
  - 新增 `docs/spawn_rework/tests/test_level_uncap_unit.gd`：**53 passed / 0 failed**（原 88 边界/安全上限/step=1,030,875；三英雄 1~87 原曲线逐级不变；88~120 每级增量固定；87→88 差 1 不升/恰达升 88；88→89、89→90 边界；88 连跳 93/95 多级；旧 88 级档 validator/JSON/SaveStore 往返与经验保留；89 级属性线性成长；`SAFE_XP_CAP` 一次结算直达 1,000,000；存档上限拒绝；`threshold` 大值夹紧；`add_xp` 溢出/负数/正常累加）。
  - 新增 `docs/spawn_rework/tests/test_level_uncap_integration.gd`：**25 passed / 0 failed**（HUD 88 级不再“已满级”、0/1030875 与部分进度/经验条、89 级 0/1030875 与无满级文案、89 级属性/战力成长、旧 88 档购买铜钱礼包 +34000 经验升 89 且技能点/累计经验/validator/HUD 刷新正确、89 级存档落盘重开、旧 88 存档带经验重开与 HUD 显示）。
  - 既有全量回归保持：`test_gate_unit.gd` **188/0**、`test_arena_integration.gd` **116/0**、`test_bulk_scenes.gd` **21/0**、`test_all_scenes_runtime.gd` **11/11 类 / 0 failed**（226 场景/439 CF/2290 敌，failures 全 0）、`test_easy_boost_unit.gd` **91/0**、`test_easy_boost_integration.gd` **83/0**、`check_easy_ios_config.py` **24/0**（上一轮低难度测试全部保留通过）。
  - 日志刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,easy_unit_out,easy_int_out,easy_ios_config_out,level_unit_out,level_int_out}.txt`。
- **文档**：`docs/spawn_rework/09_低难度分支说明_20261218.md` 增加 1.8 等级上限依赖审计、2.8 取消 88 级上限实现、测试表 53/0 与 25/0、调整项与验收/风险说明；`RESULT.md` 追加本节 §13。
- **风险/限制**：角色 `MAX_LEVEL=1,000,000` 为防溢出安全上限（正常游玩不可达）；89+ 每级固定 1,030,875 经验、每级 +1 技能点、属性继续按原线性公式增长，高等级数值会很大但 `threshold(MAX_LEVEL)=1,030,815,854,820` 与 `xp<=9,007,199,254,740,990` 均在安全范围内；若 89+ 存档回退到未解上限的旧版本会被旧校验器拒绝；未启动游戏界面，HUD 显示与实机升级体验需用户实机验证；未触发 GitHub Actions/iOS 构建。


## 14. 2026-12-19 第 16 轮 斗魂碎片（表 14）掉落数量 ×5（补充 §13，不回退既有等级上限/福利/出怪逻辑）

用户追加需求：Boss 击杀掉落的斗魂碎片当前每片 1 或 2 片，低难度分支 `feature/easy-yuanbao-exp20` 数量 ×5（1→5、2→10），正常分支 `feature/original-spawn-system` ×2（1→2、2→4）；只放大斗魂碎片数量，不改掉率/其他道具/Boss 其它数值。基线为 `feature/easy-yuanbao-exp20` 上一提交 `d87d758`；本轮先并行只读审计全部碎片入账链路（普通 Boss 地面掉落、BossRush 地面/结算宝箱、首杀/任务、脚本、签到、礼包/抽奖）后落地，未启动游戏、未触发 GitHub Actions/iOS 构建。

- **集中配置与唯一乘算点**：
  - `domain/ground_loot_rules.gd`：新增 `SOUL_FRAGMENT_TABLE = 14`、`SOUL_FRAGMENT_DROP_MULTIPLIER = 5`（低难度）/ `2`（正常分支独立配置）、`SOUL_FRAGMENT_SAFE_CAP = 9007199254740990`；新增 `is_soul_fragment_table(table)`、`scale_soul_fragment_quantity(base_quantity, multiplier=SOUL_FRAGMENT_DROP_MULTIPLIER)`（<=0→0、基数夹安全上限、倍率至少 1、防溢出）、`scale_soul_fragment_drop(table, base_quantity, multiplier=...)`（仅表 14 放大，非表 14 原样）。
  - `domain/quest_rules.gd`：`reward()` 统一对 `table==14` 调用 `GroundLootRules.scale_soul_fragment_drop(table, maxi(1, quantity))`；不新建 class_name、不改选池/概率/件数；`PurchaseService.grant` 不重复乘。
  - `domain/signin_rules.gd`：仅当 `table != 14` 才用行配置覆盖 `reward.quantity`，使签到碎片预览=入账=倍率后数值。
- **覆盖路径核查**：普通 Boss 地面击杀（`combat_arena.gd fighter_died → _drop_goods` → `main.gd _claim_ground_drops` → `QuestRules.reward` 默认 1 片）；BossRush 地面池（`boss_rush_rules.FRAGMENTS`）与结算宝箱（`settlement_rules.plan` → reward→grant）；首杀/挑战任务（quest 98 基础 5、99 基础 2 等，均经 `QuestRules.rewards`）；脚本 opcode39（scene3 script28 block0 基础 10）；签到表 52 行 4（两碎片各基础 5）；`RewardRules` 规则奖励。`try_drop_souls`/`try_drop_blood` 为变身充能魂豆/血瓶，不是碎片，未改；抽奖池仅表 1/2 不出碎片；礼包/商店无 14 链接，未改。
- **数值与非碎片**：低难度 1→5、2→10、3→15、5→25、脚本 10→50、首杀 5→25/2→10、签到每片 5→25；同池装备仍 1 件、铜钱/元宝/经验数量不变，`draw_count`（池 133 为 2~3 件、池 142 为 1~2 件）不变；安全上限内防溢出；`try_drop_souls` 未误改。
- **背包/存档/显示**：现有 `InventoryService.can_pick_up`、堆叠 9999/350 格/暂存 `pouch_inventory` 原样兼容，入账 `inventory["14:id"]` 为放大后数值；`item_entries` 聚合数量为 5/10/15；schema=1 无新字段，`SaveValidator`/JSON/`SaveStore` 提交重开均通过；`QuestRules.reward.quantity` 即为拾取/结算提示与背包显示使用的数量。
- **新增测试（Godot 4.7.2 headless，`/home/user/XYDS_work/build/dsxy`）**：
  - 新增 `test_soul_fragment_drop_unit.gd`：**46 passed / 0 failed**（常量/倍率 5、基数 1/2/3/5→5/10/15/25、0/负数→0、倍率 2/1/非正、溢出封顶、非表 14 原样；`QuestRules.reward` 表 14 默认/1/2/5 与表 1/2 特殊货币装备不变；quest 98/99、签到行 4、RewardRules row7；`draw_count`/`select_good` 不改；入包/聚合/JSON/validator）。
  - 新增 `test_soul_fragment_drop_integration.gd`：**27 passed / 0 failed**（普通 Boss 池 133 拾取 1→5、两次 1+1→10、聚合 10、同池装备 1、货币不变；BossRush 地面池与结算宝箱真实 `SettlementRules.plan` 碎片 1→5、装备 1；脚本 scene3 script28 基础 10→50 入包；首杀支线 98 领取 25+25；签到行 4 领取 25/25 铜钱 8000；`SaveStore` 提交重开保持 10 且 validator 通过）。
  - 全量回归保持：`test_gate_unit.gd` **188/0**、`test_arena_integration.gd` **116/0**、`test_bulk_scenes.gd` **21/0**、`test_all_scenes_runtime.gd` **11/11 类 / 0 failed**、`test_easy_boost_unit.gd` **91/0**、`test_easy_boost_integration.gd` **83/0**、`test_level_uncap_unit.gd` **53/0**、`test_level_uncap_integration.gd` **25/0**、`check_easy_ios_config.py` **24/0**。
  - 日志刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,easy_unit_out,easy_int_out,easy_ios_config_out,level_unit_out,level_int_out,soul_unit_out,soul_int_out}.txt`。
- **文档**：`09_低难度分支说明_20261218.md` 增加 §2.9 碎片 ×5 实现/自动调整项/测试表/验收/风险；本文件追加 §14。
- **风险/限制**：只放大碎片数量，不改掉率、掉落件数、提示合并策略与其他道具/Boss 数值；低难度 ×5 与正常分支 ×2 分别由各自 `domain/ground_loot_rules.gd` 常量配置，合并分支时仅需注意该常量差异；未启动游戏，实机拾取提示/背包显示需用户验证；未触发 GitHub Actions/iOS 构建。


## 15. 2026-12-19 第 17 轮 低难度分支：斗魂升级按钮长按连续升级（50ms/级，20 级/秒，补充 §14）

用户追加：斗魂升级按钮兼容长按，以 50ms/级（20 级/秒）连续升级，两个分支都加。本轮在低难度分支 `feature/easy-yuanbao-exp20` 落地，未启动游戏、未触发 GitHub Actions/iOS 构建；`main` 未动，既有等级无上限/碎片×5/福利/斗魂×10/出怪修复不回退。

- **实现点（`presentation/legacy_souls.gd`，与正常分支同实现）**：
  - 常量 `UPGRADE_HOLD_INTERVAL_SECONDS=0.05`、`UPGRADE_HOLD_INTERVAL_MS=50`、`UPGRADE_HOLD_LEVELS_PER_SECOND=20`、`UPGRADE_HOLD_EPSILON=0.000001`、`UPGRADE_HOLD_MAX_CATCHUP_TICKS=40`；静态 `upgrade_hold_due_ticks(elapsed, completed)` 处理 50ms tick/浮点抖动/非有限值/已完成次数不回退。
  - 升级按钮 `cultivation.button(14, _on_upgrade_click)` 连接 `button_down → _begin_upgrade_hold`、`button_up → _end_upgrade_hold`，保留短按 `pressed` 升 1 级；长按结束消费一次释放 `pressed` 不额外升级。
  - `_process(delta)` 累计按住时长，50ms 首次升级、之后每 50ms 一次（1s=20 级、2s=40 级、单帧最多补 40 tick）；每 tick 重新 `SoulService.quote("upgrade")` + `apply`，校验 revision/铜钱/最大等级；铜钱不足/满级自动停止，首个 tick 不足只提示 1 次，不扣负/不超上限/不刷屏。
  - 停止条件：松开（button_up/`_input` 触摸或鼠标抬起）、移出按钮矩形（ScreenDrag/MouseMotion）、触摸取消、确认弹窗/进化/技能 wiki 出现、`close_cultivation`/`open_evolution`/`_exit_tree`/应用失焦/暂停/面板隐藏；重复按下不叠状态机；停止后不补升。
  - 阈值说明：<50ms 松开走原单击升 1 级；50~99ms 首 tick 升 1 级且释放点击被抑制，总结果仍 1 级；≥100ms 连续多级；1.0s=20 级。
  - 性能/UI/音效：长按期间 `_refresh_cultivation_live()` 只更新等级/`SoulStat0..8`/消耗铜钱文本与颜色，不每 50ms `_fill_cultivation()` 全量重建；每级 `SoulService.apply` 正常落盘并 `profile_changed.emit()`；停止时一次完整刷新 + 一次 `_play_upgrade_effect`（先清旧粒子/增益节点）+ 一次 `LEVEL_UP` 音效；长按期间无逐 tick 动画/音效。
- **新增测试（Godot 4.7.2 headless，`/home/user/XYDS_work/build/dsxy`）**：
  - `test_soul_upgrade_hold_unit.gd`：**18 passed / 0 failed**（50ms/20 级/秒常量、最大补帧 40、0/负/0.049→0、0.05→1、0.099→1、0.10→2、0.50→10、1.0→20、1.05→21、2.0→40、已完成次数不回退、INF/NAN、20×0.05 浮点）。
  - `test_soul_upgrade_hold_integration.gd`：**70 passed / 0 failed**（短按升 1 级；50ms×20 tick→20 级、无逐 tick 音效/动画、节点不重建、profile 变化 20 次、松开 `pressed` 不额外升级、存档重开等级/铜钱一致/validator；单帧 2s→40 级；49/50ms 边界；重复按下 0.5s→10 级；松开/移出/触摸取消/弹窗/关闭停止；铜钱仅够 3 级自动停余 100、不足首 tick 只提示 1 次、无负余额；满级前 2 级停满级、起始满级只提示 1 次且状态/铜钱不变）。
  - 全量回归保持：`test_gate_unit.gd` **188/0**、`test_arena_integration.gd` **116/0**、`test_bulk_scenes.gd` **21/0**、`test_all_scenes_runtime.gd` **11/11 类 / 0 failed**、`test_easy_boost_unit.gd` **91/0**、`test_easy_boost_integration.gd` **83/0**、`test_level_uncap_unit.gd` **53/0**、`test_level_uncap_integration.gd` **25/0**、`test_soul_fragment_drop_unit.gd` **46/0**、`test_soul_fragment_drop_integration.gd` **27/0**、`check_easy_ios_config.py` **24/0**。
  - 日志刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,easy_unit_out,easy_int_out,easy_ios_config_out,level_unit_out,level_int_out,soul_unit_out,soul_int_out,soul_hold_unit_out,soul_hold_int_out}.txt`。
- **文档**：`09_低难度分支说明_20261218.md` 增加 §2.10 实现/阈值/调整项/测试表/验收/风险；本文件追加 §15。
- **风险/限制**：未启动实机，按钮长按手感、释放音效叠加观感、布局需用户实机验证；长按期间每级仍写一次存档（未批量合并写盘）；长按结束只播放一次升级特效/音效（非逐级动画）；本次只改斗魂升级按钮，不改 `SoulService.apply` 数值/费用/最大等级，不改既有福利/斗魂持续时间/碎片/等级曲线逻辑。


## 16. 2026-12-19 第 18 轮 仅低难度分支：斗魂长按提速至 10ms/级（100 级/秒）+ 人物升级每级 +10 攻/+5 防、每级 HP 成长 ÷10（补充 §15）

用户先要求两分支同时加长按提速和人物属性改动，随后明确更正“本次调整只改简单版”。本轮**只修改 `feature/easy-yuanbao-exp20`**，`feature/original-spawn-system` 完全未改动/未提交/未推送（其斗魂长按保持 50ms/级、人物成长保持原公式），`main` 未动，未启动游戏、未触发 GitHub Actions/iOS 构建。

- **① 低难度斗魂长按 10ms/级 = 100 级/秒（`presentation/legacy_souls.gd`）**：
  - 常量由 0.05/50/20 改为 `UPGRADE_HOLD_INTERVAL_SECONDS=0.01`、`UPGRADE_HOLD_INTERVAL_MS=10`、`UPGRADE_HOLD_LEVELS_PER_SECOND=100`；`UPGRADE_HOLD_EPSILON=0.0000001`；`UPGRADE_HOLD_MAX_CATCHUP_TICKS=200`（单帧最多补 2 秒/200 tick）。静态 `upgrade_hold_due_ticks()` 继续防重复/防回退/非有限值安全。
  - 短按仍走原 `pressed` 升 1 级；<10ms 松开升 1 级，10~19ms 首 tick 升 1 级并消费释放点击，≥20ms 连续多级；按住 1 秒 100 级、2 秒 200 级；松开/移出/触摸取消/确认弹窗/关闭/失焦/暂停立即停止，重复按下不叠状态机，不补升、不额外点击升级；铜钱不足/满级自动停止，首个 tick 不足只提示 1 次，不扣负/不超上限；长按期间轻量 `_refresh_cultivation_live()` 不每 10ms 全量重建，无逐 tick 音效/粒子，停止一次完整刷新/一次音效/一次特效（先清旧粒子）。
- **② 人物升级属性（`domain/combat_rules.gd` + `presentation/legacy_hero_power.gd`）**：
  - 原表核查：4 个英雄（table 3 行 0..3）基础 HP 400/350/300/320、HP 成长 350/300/270/290，攻击基础/成长 `v[29]/v[30]` 与防御基础/成长 `v[31]/v[32]` 全部为 0（旧公式升级确实不加攻击/防御）。
  - 新增 `HERO_LEVEL_ATTACK_GAIN=10`、`HERO_LEVEL_DEFENSE_GAIN=5`、`HERO_LEVEL_HP_GROWTH_DIVISOR=10` 及 helper `hero_base_attack`、`hero_base_defense`、`hero_level_hp_growth`、`hero_base_max_hp`；`hero_stats()` 人物基础攻击=`int(v[29])+10*level`、防御=`int(v[31])+5*level`，HP=`int(v[2])+floor(int(v[3])*level/10)`（先乘等级后整除向下取整；4 行整除，每级 HP 增量变为 35/30/27/29）。攻击/防御以固定常量**替换**原成长列（原值为 0，不重复叠加；未来表成长列非 0 仍按用户口径固定 10/5）；基础 HP、装备/宝石/套装/斗魂附加属性、`defense_percent` 与 `health_limit()` 流程、敌人 `enemy_stats()` 均未改；装备/斗魂只在基础值上叠加一次，升级 10→11 仍准确 +10/+5。
  - `LegacyHeroPower.base_value()` 的攻击/防御/HP 改用同一 helper，与新 `hero_stats()` 一致；背包属性面板、HUD/主角色刷新、战斗加载、BossRush 均走 `hero_stats()`；战斗快照只存 hp/resource，恢复按新 max 钳制；存档 schema=1 只存等级/经验，不缓存属性，旧 88 档/带部分经验旧档重开按当前等级自动重算，无需迁移；`MAX_LEVEL=1,000,000` 与 89+ 固定经验 1,030,875 不变。
- **测试（Godot 4.7.2 headless，`/home/user/XYDS_work/build/dsxy`）**：
  - 更新 `test_soul_upgrade_hold_unit.gd` **18/0**（10ms/100 常量与补帧 200、0/0.009→0、0.01→1、0.019→1、0.02→2、0.10→10、1.0→100、1.005→100、1.01→101、2.0→200、浮点 100×0.01、INF/NAN）。
  - 更新 `test_soul_upgrade_hold_integration.gd` **150/0**（短按升 1；100×10ms→100 级/等级101/铜钱620000/profile 100 次/节点复用/无逐 tick 音效粒子/松开无额外点击/存档重开 validator；单帧 2s→200 级/等级201/铜钱240000；9/10ms 边界；重复按下 0.5s→50 级；松开/移出/取消/弹窗/关闭停止；铜钱仅够 3 级余 100；首 tick 不足只提示 1 次；满级前 2 级/起始满级安全停止）。
  - 新增 `test_hero_level_stats_unit.gd` **211/0**（4 英雄表值/成长列 0；等级 0/1/2/88/89/100/1,000,000 与连续 1..50 级 +10/+5；替换不叠加；HP 基础不变、每级 35/30/27/29、1..100 级及 88/89/100 万边界、355 非整除取整；`hero_stats` 含 `health_limit`/`defense_percent`/`max_resource`；`LegacyHeroPower.base_value/value` 一致；装备+斗魂各叠加一次且不重复计基础；`enemy_stats` 独立）。
  - 新增 `test_hero_level_stats_integration.gd` **26/0**（HUD level2/战力标签；真实 `LegacyInventory` 属性面板 level2 攻击20/防御10/HP362 与装备+斗魂一致；真实 `CombatArena.load_room` level3 攻击30/防御15/HP394、快照恢复保持并钳制超限 hp/resource；旧 88 档/带 50 万经验 banked 旧档 validator+SaveStore 往返、攻击880/防御440/原始HP2676/`max_hp=5501`/`defense_percent=2640`、面板重开一致；89 级 890/445/5589；1,000,000 级线性；战力 89>88；存档无缓存属性）。
  - 更新 `test_level_uncap_unit.gd` **53/0**、`test_level_uncap_integration.gd` **25/0**（89 级 HP 期望改为新 ÷10 成长公式，其余等级上限/经验断言不变）。
  - 全量回归：`test_gate_unit.gd` **188/0**、`test_arena_integration.gd` **116/0**、`test_bulk_scenes.gd` **21/0**、`test_all_scenes_runtime.gd` **11/11 类 / 0 failed**、`test_easy_boost_unit.gd` **91/0**、`test_easy_boost_integration.gd` **83/0**、`test_soul_fragment_drop_unit.gd` **46/0**、`test_soul_fragment_drop_integration.gd` **27/0**、`check_easy_ios_config.py` **24/0**。
  - 日志刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,easy_unit_out,easy_int_out,easy_ios_config_out,level_unit_out,level_int_out,soul_unit_out,soul_int_out,soul_hold_unit_out,soul_hold_int_out,hero_stats_unit_out,hero_stats_int_out}.txt`。
- **文档**：`09_低难度分支说明_20261218.md` 更新 §2.10 为 10ms/100 级/秒，新增 §2.11 人物升级属性公式（含原值→新值、替换原因、HP 取整规则、消费点/旧档兼容）、测试表、调参项、验收/风险；本文件追加 §16。
- **风险/限制**：未启动实机；100 级/秒时每级仍落盘（约 100 次/秒 commit），真机触摸手感/存储性能/观感需用户验证；长按结束仅一次音效/特效；HP 成长按累计整除，非整除表值有明确取整规则；`defense_percent` 骨防仍放大总 HP；正常分支未改，低难度专属改动不进入正常分支。


## 17. 2026-12-19 第 19 轮 仅低难度分支：人物每级攻击提高至 +20、每级 HP 成长再减少 5 倍（总 ÷50）（补充/覆盖 §16 的人物属性数值）

用户继续调整：“攻击力还是加少了，变成20，血量在减少5倍”。仍**只改 `feature/easy-yuanbao-exp20`**；`feature/original-spawn-system` 未改动/未提交/未推送，`main` 未动，未启动游戏、未触发 GitHub Actions/iOS 构建。§16 的斗魂 10ms/级（100 级/秒）保持不变；§16 中人物攻击 +10、HP ÷10 的数值由本节覆盖。

- **最终公式（`domain/combat_rules.gd`）**：
  - `HERO_LEVEL_ATTACK_GAIN=20`（由 10 改为 20）、`HERO_LEVEL_DEFENSE_GAIN=5`（不变）、`HERO_LEVEL_HP_GROWTH_DIVISOR=50`（由 10 改为 50，在已 ÷10 基础上再减少 5 倍）。
  - 攻击：`attack = int(v[29]) + 20 * level`（4 英雄 `v[29]` 基础为 0，每级 +20）；防御：`defense = int(v[31]) + 5 * level`（原成长列 `v[30]/v[32]` 均为 0，固定常量替换成长列，不叠加；装备/宝石/套装/斗魂附加攻击防御只在基础值上各叠加一次；`enemy_stats()` 未改）。
  - HP：`hero_base_max_hp = int(v[2]) + floor(int(v[3]) * level / 50)`（先乘等级再整数除 50 向下取整；基础 HP 不变；装备/斗魂 HP 与 `defense_percent`/`health_limit()` 其他血量来源不变）。
  - 4 英雄最终每级 HP 数值（1 级增量 = `floor(growth/50)`）：基础 HP 400/350/300/320、原成长 350/300/270/290 → **1 级增量 7/6/5/5**；因 270、290 非整除，累计按 `floor(growth*level/50)`：270 前几级累计 5/10/16/21/27（边际 5/5/6/5/6…），290 前几级累计 5/11/17/23/29（边际 5/6/6/6/6…）；350、300 每级固定 7、6。
  - 取整边界：成长 355 → 1级7、2级14、10级71；除数边界 49→0、50→1、51→1；负成长/负等级保护为 0。
  - `presentation/legacy_hero_power.gd::base_value()` 继续复用同一组 `CombatRules.hero_base_attack/hero_base_defense/hero_base_max_hp` helper，战力随新公式同步；HUD、真实背包属性面板、战斗加载/快照恢复、旧 88 档重算均由 `hero_stats()` 一致取值，存档 schema=1 无缓存属性、无需迁移；`MAX_LEVEL=1,000,000` 与 89+ 固定经验不变。
- **测试（Godot 4.7.2 headless，`/home/user/XYDS_work/build/dsxy`）**：
  - 更新 `test_hero_level_stats_unit.gd` **217/0**：+20/+5/÷50 常量；4 英雄表核对与 1 级 HP 增量 7/6/5/5；等级 0/1/2/88/89/100/1,000,000 与连续 1..50 级 +20/+5；替换成长列不叠加；HP 1..100 级累计 `floor(growth*level/50)`、355（7/14/71）、49/50/51（0/1/1）、270（5/10/16）边界；`hero_stats` 全属性一致、`LegacyHeroPower` 一致、装备+斗魂不重复且 10→11 仍 +20/+5、`enemy_stats` 独立。
  - 更新 `test_hero_level_stats_integration.gd` **26/0**：真实 HUD level2/战力标签；真实 `LegacyInventory` level2 攻击40/防御10/HP317（原始 HP 310 经 `health_limit`），装备+斗魂一致；真实 `CombatArena.load_room` level3 攻击60/防御15，快照恢复保持新公式并钳制超限 hp/resource；旧 88 档/带 50 万经验旧档 validator+SaveStore 往返，攻击1760/防御440、原始 HP775→`health_limit` 1593、`defense_percent` 仍 2640，面板重开一致；89 级攻击1780/防御445、原始 HP780→`health_limit` 1613；1,000,000 级攻击20,000,000/防御5,000,000 仍线性；战力 89>88；存档只存 level/xp。
  - 更新 `test_level_uncap_unit.gd` **53/0**、`test_level_uncap_integration.gd` **25/0**（89 级 HP 期望改用新 ÷50 成长 helper，其余等级上限/经验断言不变）。
  - 全量回归：`test_gate_unit.gd` **188/0**、`test_arena_integration.gd` **116/0**、`test_bulk_scenes.gd` **21/0**、`test_all_scenes_runtime.gd` **11/11 类 / 0 failed**、`test_easy_boost_unit.gd` **91/0**、`test_easy_boost_integration.gd` **83/0**、`test_soul_fragment_drop_unit.gd` **46/0**、`test_soul_fragment_drop_integration.gd` **27/0**、`test_soul_upgrade_hold_unit.gd` **18/0**、`test_soul_upgrade_hold_integration.gd` **150/0**、`check_easy_ios_config.py` **24/0**。
  - 日志刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,easy_unit_out,easy_int_out,easy_ios_config_out,level_unit_out,level_int_out,soul_unit_out,soul_int_out,soul_hold_unit_out,soul_hold_int_out,hero_stats_unit_out,hero_stats_int_out}.txt`。
- **文档**：`09_低难度分支说明_20261218.md` 顶部追加说明、§2.11 更新为 +20/+5、÷50（含 4 英雄 7/6/5/5、累计取整说明与边界）、测试表、调参项、验收与风险；本文件追加 §17。
- **风险/限制**：270/290 成长不能被 50 整除，按用户要求保持“先乘等级再整数除 50 向下取整”，因此逐级增量会 5/6 交替（1 级仍为 5）；未启动实机，属性面板/战斗显示/Buff 与战力观感需用户实机验证；100 级/秒斗魂长按与每级落盘风险同 §16；正常分支未改。


## 18. 2026-12-20 第 13 轮（Round 13）出怪漏刷根因修复：撤回 Round 10 默认 owner gate 与 Round 12 owner-blocked 清房/出口派生排除（补充 §10，保留 §11–§17 低难度专属功能）

用户反馈第 3 章以后普通/计时章节、前两章计时章节、倒计时章节及镇妖塔“后续怪不刷但提前过关/下一层”。本轮按“先 4 路并行审计 → 交叉质证 → 签署共识 → 再改代码”流程完成，未启动游戏、未触发 GitHub Actions/iOS 构建，`main` 未动；低难度分支专属功能（经验 ×20、元宝/铜钱入口、碎片 ×5、斗魂长按 10ms/级、人物成长 +20 攻/+5 防/HP÷50、iOS 低难度共存配置）全部保留。

- **审计与共识（证据目录 `docs/spawn_rework/audit_20261220/`）**：A 数据审计（226 场/439 CF/2290 怪；前两章普通 30 场/256 怪）、B 门控代码审计（Round 10 gate 默认 ON 与 Round 12 排除链路）、C headless 双轨反事实（ON 可达 1286 → OFF 可达 2188，恢复 902，off-lost=0；437 CF 0 空框）、D 镇妖塔专项（27 层全多 CF、86 CF、496 怪、owner 门锁 367 只、27 出口均在非 owner CF 槽、无专用波次生成器）；四路 discussion + signoff + `consensus.md` 一致通过 V1。
- **根因**：Round 10 `CF_HERO_OWNER_GATE_DEFAULT=true` 使多 CF 房中未命中 `hero.raw[19]` 的 CF 在 `spawn_gate.gd:413-414` 永久早退，其第 2/3/4 波（mode2/mode3 链）永不显示；Round 12 又把这些 owner-blocked 子怪排除出 `remaining`/首领/出口派生释放，owner 组清完即 `remaining=0` 提前 `cleared`。前两章普通单 CF 房唯一 CF 必命中 raw19，故正常。
- **代码（`domain/spawn_gate.gd`）**：`CF_HERO_OWNER_GATE_DEFAULT := false`，保留 `set_cf_hero_owner_gate()` 与 `is_cf_owner_blocked/is_owner_blocked_enemy` 供显式 ON 对照；`is_clear_excluded(actor_index)` 只返回 `is_default_hidden(actor_index)`（仅 hidden override；dual 不属 hidden override）；`is_exit_released(exit_actor)` 删除“全部 owning CF 被挡则派生放行”，仅无 CF 槽或 `_released` 为 true；保留 mode2 一次性闩、相机世界矩形、entry grace 96、snapshot v5 与 v1–v4 迁移、fail-open。`combat_arena.gd`/`save_validator.gd` 复用 `is_clear_excluded` 自动生效，本轮无 diff。塔 s150 a7（bHeiwuchang）、s219 a22（bLongwangHard）按既有规则不计数，不属恢复项；s164 a11 orphan 保持恒隐。
- **倒计时/特殊模式**：`money`(s287–291)、`god_fight`(22 场)、`boss_rush`(s239) 被 `SpawnGate.applies()` 的 `SPECIAL_KINDS` 排除、不建门控，R10/R12 对其不生效；四路一致本轮不改、代码冻结，列入后续专项 P-S1~P-S4 与实机验证，不宣称已修。
- **测试（Godot 4.7.2 headless，`/home/user/XYDS_work/build/dsxy`）**：
  - `test_gate_unit.gd` **192/0**；`test_arena_integration.gd` **119/0**；`test_bulk_scenes.gd` **21/0**；`test_all_scenes_runtime.gd` **11/0**（`R13_EXCLUSIONS hidden_rooms=16 hidden_enemies=18 single_owner_exits=224 shared_exits=2 bad=0`）。
  - 新增 `test_spawn_wave_chain_integration.gd` **25/0**：s111 后段多 CF 第 1→2/3 波链、先关单 CF 不 cleared、全杀 8 只才 cleared；s148 塔 4 CF/22 怪全触发、部分 CF 清完不 cleared、全杀才 cleared；s157 塔 mode1→杀 a4→a3→杀 a3→a28–a31 三/四波链、先关 CF1 remaining=15 不 cleared、全杀 25 只才 cleared；s150 a7 保持既有不计数。
  - 既有全量回归保持：`test_easy_boost_unit.gd` **91/0**、`test_easy_boost_integration.gd` **83/0**、`test_level_uncap_unit.gd` **53/0**、`test_level_uncap_integration.gd` **25/0**、`test_soul_fragment_drop_unit.gd` **46/0**、`test_soul_fragment_drop_integration.gd` **27/0**、`test_soul_upgrade_hold_unit.gd` **18/0**、`test_soul_upgrade_hold_integration.gd` **150/0**、`test_hero_level_stats_unit.gd` **217/0**、`test_hero_level_stats_integration.gd` **26/0**、`check_easy_ios_config.py` **24/0**。
  - 日志刷新：`docs/spawn_rework/tests/{unit_out,int_out,bulk_out,all_scenes_out,easy_unit_out,easy_int_out,easy_ios_config_out,level_unit_out,level_int_out,soul_unit_out,soul_int_out,soul_hold_unit_out,soul_hold_int_out,hero_stats_unit_out,hero_stats_int_out,spawn_wave_chain_out}.txt`。
- **文档**：新增 `docs/spawn_rework/10_第13轮出怪漏刷根因审计与修复_20261220.md` 与 `docs/spawn_rework/audit_20261220/`；更新本文件、`09_低难度分支说明_20261218.md`、`01_改动说明.md`、`02_测试报告.md`。
- **风险/限制**：未启动游戏，实机由用户验证；H1（owner gate 是否忠实原版）未闭环，默认 false 基于 r8-1 数据契约与反事实可达证据；75 只 mode3/部分 mode2/宽屏相机/塔多层接力/旧快照恢复待实机；倒计时三模式未改、未复现漏刷，仍需专项与实机，不应当作已修复。未触发 GitHub Actions / iOS 构建。


## 19. 2026-12-20 Round 14 全怪同时出场根因修复：原版 CF `raw[23]` 后继链式武装（补充 §18，保留全部低难度分支专属功能）

用户 Round 13 后反馈“怪物数量正常了，但走两步所有怪一股脑全出来；前两章普通每怪有各自隐藏/分批条件，后几章普通/镇妖塔/计时关不应同时出现”，并要求至少两路独立子线程复核、交叉质证一致后才改代码。本轮按六路并行只读审计（A 数据、B 代码、C 运行时模拟、D 塔/计时专项、E 独立原版字段语义复核、F 独立行为反例复核）→ 互相审阅 → 六路均“有条件同意 V14”无反对票 → 实施；未启动游戏、未触发 GitHub Actions/iOS 构建，`main` 未动。

- **根因（高置信推断，真机 hook 未跑，措辞保留待证）**：原版 CF 有 `+0x3a4` 武装锁与 `+0x3a5` 几何触发锁；`checkFieldClosed@0xab3130` 末尾 `0xab31a6` 写 `[[CF+0x3c0]+0x3a4]=1` 武装后继，`+0x3c0` 由 `initLinkedObjData@0xab28d8` 按“子.actorId==CF.attr23（0x80000017）”选定；原始 CF `raw[23]` 即 attr23。全库 214 条指向同房真 CF、1 条指门（s302 CF1→2→清洗 −1）、224 条 −1；224/224 尾 CF 持出口门；115 个多 CF 房链头与 `hero.raw19` 115/115 一致；111 个单 CF 房自武装；沿链 0 孤立/不可达 CF。样例：s111 1→8→9、s20 29→22→8、s148 8→7→6→4、s157 7→6→5→1、s158 4→3→2→3 环、s302 raw23=2 指门→−1。Round 10 P2“0 条 CF→CF”只统计五槽 raw18–22，与 attr23/+0x3c0 接力回指是两套通道（B/E/F 判定为通道混淆）。Round 13 后 SpawnGate 无 armed 状态，第 3 章后/塔多 CF 近全房重叠且子怪 mode1 为主，走出 entry grace 96px 后多个 CF 同帧/相邻 tick 几何命中，后续怪一起显形；前两章普通多为单 CF 或 mode2/mode3 自身条件故正常。
- **量化证据**：C 路模拟链语义后 96px 可见量 L 347→123、T 300→65；300px 满显场 L 46→1、T 20→0；N 参考 53→49（96px）/76→66（300px）不回归；终态非 hidden override 可达 N254/E108/L1406/T495 不变、无新死锁；32 个近入口多 CF 同帧全显反例被覆盖。
- **数据**：两分支 `docs/spawn_rework/analysis/spawn_runtime.json` 每个 CF 新增 `next_cf`（来自原始 room `raw[23]`，同房真 CF 或 −1，s302→−1；保持 schema `r8-1`/CRLF）；`assets/compiled/spawn_runtime.bin` 用 `compile_spawn_runtime.gd` 重编译（`COMPILED size=2576440 schema=r8-1 scenes=226`）。
- **代码（`domain/spawn_gate.gd`，两分支逐字节相同）**：新增 `CF_RELAY_CHAIN_DEFAULT:=true`、`cf_relay_chain`、`set_cf_relay_chain()`、`_next_cf/_heads/_armed/_relay_armed`、`_chain_rebuild_armed()`、`is_armed()/chain_head_ids()/next_cf_of()`；setup 解析并清洗 `next_cf`（非整数/self/不存在/指门→−1），计算 in-degree=0 链头；无有效链数据 fail-open 全 CF 武装。evaluate A 仅 `_armed` 且未触发的 CF 按自身 rec15（0=hero 点、1=相机世界矩形）触发；owner gate 显式 ON 时放行 `_relay_armed` 后继，仍默认 OFF。evaluate C CF 子怪全死关门、释放 ok 槽出口并幂等武装 `next_cf`（已 closed 后继 no-op，不复活、不重复放门）；后继仍需后续 tick 自身几何命中才触发。restore 后按 closed+链头重算 armed/relay，快照仍 v5 不加字段，v1–v5 旧档兼容。mode1/mode2（原版 `+0x2a0` 命中后锁存，保留 `mode2_rehide_on_leave` 诊断）/mode3 血量死亡锁存、hidden override 18 只、清房/出口、entry grace 96px、特殊三模式（`money/god_fight/boss_rush` 不走 SpawnGate，本轮未改）全部保留。
- **s75 共享出口**：门14 挂链头 CF1 与尾 CF16；CF1 关后 `is_exit_released(14)` 先为真，但 `CombatArena.exits_available()` 需 `cleared && remaining==0 && 无存活 boss`，门美术仅在 `exits_available()` 时可见；真实 Arena 测试验证 CF1/CF15 关后 remaining 7/4、未 cleared/出口不可用/门不可见，CF16 全杀才过关，不提前过关。
- **测试（Godot 4.7.2 headless）**：低难度分支工程 `build/dsxy` 全量 rc=0/0 failed：`test_gate_unit.gd` **217/0**（含链头/后继、s111/s148/s157/s158 环/s302、s210/s342 链式、诊断开关、legacy fail-open、波次中途 v5 快照恢复、v1–v4 旧档链式恢复、s75 gated）；`test_arena_integration.gd` **123/0**（s20 全链 29→22→8、未杀完不 cleared/出口不释放、全杀 20 才 cleared/出口可见、恢复）；`test_bulk_scenes.gd` **21/0**；`test_all_scenes_runtime.gd` **11/11 类 0 failed**（226 场/439 CF/2290 敌全链可达且全关，entry 32 房 bad=0，`R13_EXCLUSIONS` 16/18/224/2 bad=0）；`test_spawn_wave_chain_integration.gd` **54/0**（s111 1→8→9、s148 8→7→6→4、s157 7→6→5→1+CF1 内 mode 链、s75 共享出口不提前过关、s158 环回 no-op 不复活）；既有回归 `level_uncap` 53/0、25/0；`soul_fragment` 46/0、27/0；`soul_hold` 18/0、150/0。低难度分支既有专属测试亦全过：`test_easy_boost_unit/integration` 91/0、83/0，`test_hero_level_stats_unit/integration` 217/0、26/0，`check_easy_ios_config.py` 24/0；`test_soul_upgrade_hold_integration.gd` 150/0。
- **文档与证据**：新增 `docs/spawn_rework/11_第14轮全怪同时出场_CF链式武装_20261220.md`、`docs/spawn_rework/audit_20261220/r14/`（六路报告/签署/共识/关键 CSV+JSON）、`docs/spawn_rework/tests/*_out.txt`（本轮已刷新）；更新本文件、`01_改动说明.md`、`02_测试报告.md`；测试 `entry_world_first_frame.json` 与四个主测试脚本同步更新。
- **风险/未闭环**：① `raw23↔attr23` 与 `+0x3c0/+0x3a4` 写点未在运行进程 hook 终验（建议验收点 `0xab2950/0xab31a6/0xab3420`），推翻则按 `set_cf_relay_chain(false)` 回退复议；② mode2 原版命中锁存 vs 用户“位置动态”口径分歧已显式记录；③ entry grace96 为 Round 11 可玩项非原版值；④ s158 环/s302 悬空为数据异常，用通用 no-op/清洗兜底，无场景硬编码；⑤ 特殊三模式未改；⑥ 未启动游戏界面/未触发构建，实机观感与真机验证由用户完成。