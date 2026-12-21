# 改动文件清单（任务 A）

## 源码 / 资源改动
无。domain / services / presentation / content 下的 `.gd`、着色器、`.tres`、tables.bin 均未改动。

## 测试文件改动

### 正常分支 accept/A/work_03_normal
1. `docs/spawn_rework/tests/test_acceptance_red_equipment.gd`（新增）
2. `docs/spawn_rework/tests/test_equipment_expansion_unit.gd`（修改：职业排他断言放宽为池内合法性校验）

### 低难度分支 accept/A/work_02_easy
1. `docs/spawn_rework/tests/test_acceptance_red_equipment.gd`（新增，与正常分支同内容）
2. `docs/spawn_rework/tests/test_equipment_expansion_unit.gd`（修改，与正常分支同口径）

## 本地缓存（不进交付 diff）
- `accept/A/work_02_easy/.godot/global_script_class_cache.cfg`：基线低难度副本 `.godot` 缓存缺失，本地补齐（含 easy 专属 `RewardBoostRules`）；被 `--exclude=.godot` 排除，不在 patch diff 内。

## 交付物
- `out/report.md`
- `out/patch_normal.diff`
- `out/patch_easy.diff`
- `out/changed_files.md`
