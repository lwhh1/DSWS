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

## 6. 2026-12-17 二次修复（实机反馈：mode1 整批出）

- 现象定位：同一父 CF 下的 mode1 怪共用 `parent_cf.triggered`，CF 一触发即同帧整批显示（如 s61 的 8 只 mode1）。
- 修复：`SpawnGate` mode1 改为每只怪各自的锚点触发区（96×96，夹回父 CF 框内），父 CF 仍为前置门；刷出后锁存不再因离开范围消失；快照 version 2 增加 `spawned` 并兼容 version 1。详见 `04_按怪独立判定修复_20261217.md`。
- 测试：unit 41/41、integration 43/43、bulk 21/21。

