class_name XpFlowRules
extends RefCounted
## 击杀经验即时入账规则（纯逻辑，可单元测试）。
## 仅负责“经验何时并入角色状态、跨级升级与技能点结算”；经验公式、升级阈值曲线、
## MAX_LEVEL / SAFE_XP_CAP 全部沿用既有 Progression 口径，本文件不改数值。

## 把一次战斗获得的经验立即并入 state。
## 流程：Progression.add_xp 入账 -> Progression.settle 处理跨级/技能点。
## 返回结果字典：
##   levels        本次结算跨级数量（= settle 返回值）
##   gained        实际入账的经验（受 SAFE_XP_CAP 截断）
##   level / xp   结算后的等级 / 累计经验
##   skill_points  结算后技能点
##   previous_level 入账前等级
static func apply_earned(content: LegacyLibrary, state: Dictionary, amount: int) -> Dictionary:
	var previous_level = int(state.get("level", 1))
	var before_xp = int(state.get("xp", 0))
	Progression.add_xp(state, amount)
	var levels = Progression.settle(content, state)
	return {
		"levels": levels,
		"gained": int(state.get("xp", 0)) - before_xp,
		"level": int(state.get("level", 1)),
		"xp": int(state.get("xp", 0)),
		"skill_points": int(state.get("skill_points", 0)),
		"previous_level": previous_level,
	}

## 旧存档遗留 pending_xp 迁移：并入一次后清除该键，保证重复加载/二次调用不重复加经验。
## 迁移同样走 add_xp + settle，以正确处理跨级与技能点。
## 返回：migrated（并入的遗留经验）、levels（迁移触发的跨级数量）。
static func migrate_pending_xp(content: LegacyLibrary, state: Dictionary) -> Dictionary:
	var pending = int(state.get("pending_xp", 0))
	state.erase("pending_xp")
	if pending > 0:
		Progression.add_xp(state, pending)
		var levels = Progression.settle(content, state)
		return { "migrated": pending, "levels": levels }
	return { "migrated": 0, "levels": 0 }
