# RESULT.md — XYDS / DSWS 出怪机制还原 + 全输入框 Done 键改造

完成日期：2026-12-16　执行环境：云主机 `env_id=vm`（Linux，`/home/user/XYDS_work`）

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
- iOS Swift 补丁无法在 Linux 编译验证，需明天 GitHub Actions macOS 构建确认；如 xcodebuild 报错可先去掉 workflow 的 “Patch iOS keyboard Done key” 步骤回退到 GDScript 层（仍能收起键盘，只是回车键可能显示换行）。
- `changes.patch` 的基线是依据改造点反向还原的「改造前源码」生成（原改造前副本未随迁云主机），已通过 `git apply --check`；如与上游 main 有微小上下文差异，以 `final/DSWS_01_源代码/` 完整源码为准。

## 3. 最终产物（`/home/user/XYDS_work/final/`）

- `DSWS_01_源代码/`：完整源码 + git 仓库（分支 `feature/original-spawn-system`，remote `origin = https://github.com/lwhh1/DSWS.git`，含 `docs/spawn_rework/` 全部分析/方案/测试/报告与 `assets/compiled/spawn_runtime.bin`）
- `changes.patch`：unified diff（含二进制）13 个代码文件 + docs
- `spawn_runtime.bin`：编译后的运行时表（同时已放入 `DSWS/03_游戏资源/assets/assets/compiled/`）
- `00_统一改造方案与讨论纪要.md`、`01_改动说明.md`、`02_测试报告.md`
- `push_and_build_ios.sh`：明天推送并触发 iOS 构建的脚本
- `RESULT.md`：本文件
- 交付 zip：`/home/user/XYDS_work/final/XYDS_final_delivery_20261216.zip`（上传后的云端链接见给用户的回复/上传结果）

## 4. Git / GitHub Actions 状态（今天未推送）

今天用户决定不提供 GitHub token，因此**没有执行 `git push`，也没有触发 GitHub Actions**。
云主机检查结果（2026-12-16）：`GITHUB_TOKEN` 环境变量为空，`gh auth status` 显示未登录；无法访问私有仓库 `https://github.com/lwhh1/DSWS.git` 进行拉取/推送。

已在云主机本地完成的 Git 信息：
- 仓库目录：`/home/user/XYDS_work/final/DSWS_01_源代码`（即 `DSWS/01_源代码` 的拷贝，含 `.git`）
- 分支：`feature/original-spawn-system`（未动 main；上游 main 需用户推送时才会被合并）
- remote：`origin` → `https://github.com/lwhh1/DSWS.git`
- 提交：`392823f`（实现：SpawnGate + 键盘 + 文档，344 files）；随后追加 `docs: add RESULT.md` 收尾提交（最终 HEAD 以 `git log -1` 为准）
- 工作区：clean（`git status --short` 为空）

### 明天拿到 token 后的操作（二选一）

方式 A（脚本）：
```bash
export GITHUB_TOKEN=ghp_xxx   # 需 repo + workflow 权限
bash /home/user/XYDS_work/final/push_and_build_ios.sh /home/user/XYDS_work/final/DSWS_01_源代码
```
方式 B（手动）：
```bash
cd /home/user/XYDS_work/final/DSWS_01_源代码
git push -u origin feature/original-spawn-system
# 触发 iOS 构建（workflow_dispatch，指定该分支；assets_tag 默认 assets-v0.13，需对应 Release 存在 apk-part-00..11）
gh workflow run "Build iOS IPA" --repo lwhh1/DSWS --ref feature/original-spawn-system -f assets_tag=assets-v0.13
gh run list --repo lwhh1/DSWS --workflow "Build iOS IPA" --branch feature/original-spawn-system --limit 3
gh run watch <RUN_ID> --repo lwhh1/DSWS
```
- 或网页：GitHub → Actions → “Build iOS IPA” → Run workflow → Branch 选 `feature/original-spawn-system` → Run。
- 构建成功后工作流自动创建/更新 Release，tag 形如 `ios-<RUN_NUMBER>-<SHORT_SHA>`，资产名 `DSWS-<SHORT_SHA>-r<RUN_NUMBER>.ipa`，下载链接形如：
  `https://github.com/lwhh1/DSWS/releases/download/ios-<RUN_NUMBER>-<SHORT_SHA>/DSWS-<SHORT_SHA>-r<RUN_NUMBER>.ipa`
  完成后把实际 run 链接 / IPA 下载链接填入本节即可。
- 注意：`ios.yml` 的 “Assemble project” 会 `rsync "$GITHUB_WORKSPACE/" "$GAME/"`，仓库内已放置 `assets/compiled/spawn_runtime.bin`，会覆盖 APK 资源中的旧 compiled 目录，确保 iOS 包读取到新出怪表。

## 5. 关键改动文件

新增：`domain/spawn_gate.gd`、`domain/spawn_gate.gd.uid`、`assets/compiled/spawn_runtime.bin`、`ci/ios_done_key_patch.py`、`docs/spawn_rework/**`
修改：`presentation/combat_arena.gd`、`presentation/main.gd`、`services/save_validator.gd`、`presentation/legacy_confirmation.gd`、`presentation/legacy_hero_select.gd`、`presentation/profile_rename_dialog.gd`、`presentation/game_activation_page.gd`、`presentation/legacy_save_page.gd`、`.github/workflows/ios.yml`

详细原理、行为与键盘说明见 `01_改动说明.md`、`00_统一改造方案与讨论纪要.md`、`02_测试报告.md`（也已提交到仓库 `docs/spawn_rework/`）。
