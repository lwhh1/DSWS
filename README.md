# DSWS — 斗神西游之日月同辉（iOS 移植）

把一份 Android 版 Godot 4.7.2 游戏（`com.drh.dsxy.offline` v0.13）移植到 iOS 的工程仓库。
游戏脚本由 APK 内编译后的 `.gdc` 反编译为 `.gd`，资源（纹理/字体/音频/数据表）仍取自原始 APK。

- 引擎：Godot **4.7.2**（GDScript，`gl_compatibility`，横屏 1280×720）
- 构建：GitHub Actions `macos` runner → 无签名 `.ipa`，作为 Release 资产发布
- 目标设备：iPhone 12 Pro（iPhone13,3），iOS 18.2.1

## 仓库里有什么 / 没有什么

| 内容 | 位置 |
|---|---|
| 工程设置、场景、141 个 `.gd` 脚本 | 仓库根目录 |
| `export_presets.cfg`（iOS + Android 预设） | 根目录 |
| CI 工作流与脚本 | `.github/workflows/ios.yml`, `ci/` |
| **游戏资源（约 578 MB）** | 不在 git 里；在 Release `assets-v0.13` 的 `apk-part-00..11` 分片 |

CI 会把 APK 分片拼回原始 APK、解包、用 `ci/materialize.gd` 把 `*.ctex/*.fontdata/*.mp3str`
还原成 PNG/TTF/MP3 源文件，重新导入后导出 iOS。

## 怎么构建

1. Actions → **Build iOS IPA** → Run workflow（或 push 到 `main` 自动触发）
2. 构建完成后，Release `ios-build` 里会有 `DSWS-unsigned.ipa`
3. 下载地址：`https://github.com/lwhh1/DSWS/releases/download/ios-build/DSWS-unsigned.ipa`

## 安装到 iPhone（重要）

IPA **未签名**，iOS 18.2.1 不能直接安装。任选一种方式用你自己的 Apple ID 重签：

- **Sideloadly**（Windows/macOS + iTunes 驱动）→ 拖入 ipa → 输入 Apple ID → 安装
- **AltStore / SideStore**（需要一台常开的电脑或服务器）
- **ESign / Feather**（手机端签名工具，需自备证书）

免费开发者账号签名有效期 7 天，到期需重签；付费开发者账号 1 年。

## 启动诊断日志

iOS 版会在首次启动时创建 `xyds/startup.log`，记录引擎错误、缺失资源路径和启动/加载进度；每次启动会覆盖为本次日志。可在「文件」→「浏览」→「我的 iPhone」→「DSWS」→「xyds」查看。此文件夹仅存放诊断日志，游戏资源仍打包在应用内。若没有 `xyds` 文件夹，说明应用可能在 Godot 脚本启动前就已卡住；此时需要从「设置」→「隐私与安全性」→「分析与改进」→「分析数据」查找以 `DSWS` 或 `com.lwhh1.dsws` 开头的崩溃报告，并发送完整内容。

## 已做的移植改动

- `content/legacy_library.gd`：各平台读取 `assets/compiled/*.bin` 数据表；iOS 导出显式包含这些动态读取的二进制文件
- 授权门槛解除（原版只放行主线前 5 关）：`GameLicense.is_active/stage_is_protected/requires_activation_for_stage/needs_upgrade` 与 `main._god_fight_requires_license` 全部放行，详见 `docs/unlock.md`
- 安全区：`presentation/game_display.gd`、`presentation/startup/startup_loading.gd` 在 iOS 上也应用 `get_display_safe_area()`（刘海屏）
- iOS 默认使用反向横屏，让游戏底边朝向音量键一侧
- iOS 音频会话设为 `Playback`（`audio/general/ios/session_category=3`）：Godot 默认是 `Ambient`，会被 iPhone 的静音拨片静音，设为 Playback 后静音开关不再影响游戏音效；`audio/general/ios/mix_with_others=true` 让游戏音与后台音乐混音，进入游戏不会打断其它 App 的音频

## 说明

本项目仅用于个人学习/移植研究。游戏美术、数值与 IP 版权归原作者所有，请勿用于商业分发。