# 战力变化飘字 + 音效 落地报告（thread_b / normal + easy）

## 一、口径与范围
- 隔离副本：`thread_b/normal`、`thread_b/easy`；未改动 `final_git` 及其他线程目录。
- 需求：战力变化时独立飘字节点（涨黄 / 跌红）+ 复用既有反馈音；尊重 `settings.sound`；Δ=0 不飘字不发声；headless / 缺字体 / 缺锚点安全降级。
- 未启动实机游戏；验证全部为 headless 脚本测试。

## 二、改动文件（双分支同构）

### 1. 新增 `presentation/legacy_fight_change_number.gd`
- `class_name LegacyFightChangeNumber extends Control`。
- 工厂 `static func spawn(parent, anchor_global, delta)`：`delta==0` 或 `parent==null` 返回 null；节点位置按父级 `get_global_transform_with_canvas().affine_inverse() * anchor_global` 换算。
- 文本：`+%d`（涨）/ `-%d`（跌）；颜色：涨 `Color8(252,255,0)`，跌 `Color8(255,0,0)`。
- 时间轴常量（反汇编立即数）：
  - `INITIAL_SCALE=0.8`；`POP_SECONDS=0.1` → `POP_SCALE=1.2`；`HOLD_SECONDS=0.5`；`SETTLE_SECONDS=0.05` → `SETTLE_SCALE=1.0`；退出 `EXIT_SECONDS=1.0` 并行：淡出 + `EXIT_SCALE=0.01` + `EXIT_MOVE=Vector2(0,-20)`；结束 `queue_free` 自清理；`_exit_tree()` 杀有效 Tween；每次变化独立节点，互不 kill。
- 字体 `FONT_PATH=res://assets/legacy/fonts/NumDamage.fnt`：`load` 返回 null 时不覆盖主题字体，走默认字体且不报错。

### 2. `presentation/legacy_hud.gd`（normal 行号；easy 行号见下）
- 新增信号 `signal power_changed(delta:int, anchor:Control)`（normal:10 / easy:10）。
- 新增缓存 `var _last_power:int=-1`（normal:27 / easy:27）。
- `rebuild()` 重置段 `_last_power=-1`（normal:177 / easy:177），随后城镇 / 战斗构建重新初始化。
- 城镇 `bitmap_label(63)`（normal:233-234 / easy:233-234）、战斗 `bitmap_label(43)`（normal:319-320 / easy:320-321）：先 `_last_power=HeroPowerDisplay.value(content,profile)` 再填 label。
- refresh 分支（normal:468-475 / easy:468-476）：算 `new_power` → 刷文本 → 更新 `_power_profile`；`if _last_power>=0` 算 delta，`delta!=0` 才 `power_changed.emit(delta, power_label)`；最后 `_last_power=new_power`。delta=0 绝不 emit。

### 3. `presentation/main.gd`（normal 行号；easy 行号见下）
- 字段 `var _fight_fx_root:Control`（normal:97 / easy:97）。
- `_build_hud()`：`ui_root.add_child(legacy_hud)` 后创建 1280×720、`mouse_filter=IGNORE`、`z_index=200` 的 `_fight_fx_root` 挂 `ui_root`，并 `legacy_hud.power_changed.connect(_on_power_changed)`（normal:295-300 / easy:295-300）。该容器独立于 HUD 子树，HUD rebuild 不清除它。
- 回调 `_on_power_changed(delta, anchor)`（normal:526-535 / easy:527-535）：锚点 / root 无效直接 return；`anchor_global = anchor.get_global_transform_with_canvas() * (anchor.size*0.5)`；调 `LegacyFightChangeNumber.spawn(...)`。
- 音效：Δ>0 播 `LegacyFeedback.LEVEL_UP`（jinglian.mp3）；Δ<0 播 `LegacyFeedback.IMPACT`（za.mp3）。两者都走既有 `_play_combat_sound`，其开头即判 `settings.sound`，关闭直接 return；播放器 `max_polyphony=4`，连续复音不卡声；Δ=0 不发声。不新增音频文件、不硬编码无资源路径；流缺失时 `_prepare_combat_sound` 返回 null，`_play_combat_sound` 安全跳过。

### 4. 新增测试 `docs/spawn_rework/tests/test_power_change_fx_unit.gd`（双分支，含 `.uid`）
覆盖：
- 正/负文本与颜色；全部时间轴常量、初始缩放、退出缩放/位移；delta=0 与 null parent 返回 null。
- 快速连续 spawn 4 节点互不干扰、各自挂 root；锚点逆变换坐标；字体可加载且降级路径有守卫。
- HUD：`_last_power` 构建初始化、rebuild 抹掉旧基线后重新初始化、refresh 上升 / 下降 emit、同 profile 与零差值不 emit。
- main：`_fight_fx_root` 存在、挂 `ui_root`、z_index=200、mouse_filter ignore、信号已连接；回调生成飘字；音效默认开 → LEVEL_UP / IMPACT 播放器建立；开关关 → 不新增播放器；开关恢复 → 播放器路径恢复；null 锚点安全返回。

## 三、测试结果

### normal
- `test_power_change_fx_unit.gd`：**passed=47 failed=0**。
- 既有回归（headless，日志 `out/power_fx/normal_regression.txt`）：

| 测试 | 结果 |
|---|---|
| test_non_set_suit_rules_unit | 1876 / 0 |
| test_equipment_expansion_unit | 75 / 0 |
| test_acceptance_red_equipment | 44 / 0 |
| test_equipment_level_progression_unit | 40 / 0 |
| test_boss_rush_drop_acceptance | 43 / 0 |
| test_equipment_drop_level_acceptance | 122 / 0 |
| test_suit_tier_dynamic_acceptance | 22 / 0 |
| test_arena_integration | 123 / 0 |
| test_level_uncap_integration | 25 / 0 |

### easy
- `test_power_change_fx_unit.gd`：**passed=47 failed=0**。
- 既有回归：本轮预算内未执行（待收尾批量回归）。easy 分支既有差异保持不动：`ground_loot_rules.gd` 碎片倍率 5、`settlement_rules.gd` 经验路径、`legacy_hud.gd` 含 `50` 位图项与 `ingots_gift` 按钮、`main.gd` 铜钱礼包链路与 soul 时间轴 clamp。

## 四、既有基线噪音（非本次改动引入）
- `--import` 时 `presentation/startup/startup_celestial.gd` / `startup_intro.gd` 报 preload 缺失（SunMoonTitle 系列 shader、fluid_wisps/sun/moon 等 png、startup_theme.ogg），属既有启动资产缺件，与 FX 脚本无关；三个改动脚本 `--check-only --script` 均无 Parse Error。
- arena 集成测试 headless 下出现 `rp_texture null` / `out of bounds` 等既有渲染告警，测试断言全部 0 失败。

## 五、风险与待办
1. 下降音效选用既有 `IMPACT`（za.mp3）复用；若复核要求换其他既有句柄，仅改 `main.gd` `_on_power_changed` 内一行。
2. BMFont 绑定为候选 `NumDamage.fnt`；原版字号 / 方框尺寸为设计值（32 / 160×48），可调。
3. 选关页 / 结算升级 / 领奖 / 购买链路的刷新时序为观察项，需实机观察飘字时机。
4. easy 既有回归待批量复跑；`is_same` 对 Dictionary 为既有行为，未改动。
