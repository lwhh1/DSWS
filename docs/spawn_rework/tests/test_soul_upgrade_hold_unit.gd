extends SceneTree

var failed := 0
var passed := 0

func check(name: String, ok: bool, extra: String = "") -> void:
	if ok:
		passed += 1
		print("PASS ", name, " ", extra)
	else:
		failed += 1
		print("FAIL ", name, " ", extra)

func _init() -> void:
	print("== soul upgrade hold cadence constants ==")
	check("hold interval is 50ms (0.05s)", is_equal_approx(LegacySouls.UPGRADE_HOLD_INTERVAL_SECONDS, 0.05) and LegacySouls.UPGRADE_HOLD_INTERVAL_MS == 50)
	check("hold cadence is 20 levels per second", LegacySouls.UPGRADE_HOLD_LEVELS_PER_SECOND == 20)
	check("max catch-up per frame is bounded to 40 ticks", LegacySouls.UPGRADE_HOLD_MAX_CATCHUP_TICKS == 40)

	print("== due tick calculation at 50ms boundaries ==")
	check("elapsed 0 -> 0 due ticks", LegacySouls.upgrade_hold_due_ticks(0.0, 0) == 0)
	check("elapsed -0.1 -> no negative ticks", LegacySouls.upgrade_hold_due_ticks(-0.1, 0) == 0)
	check("elapsed 0.001 -> still 0 ticks", LegacySouls.upgrade_hold_due_ticks(0.001, 0) == 0)
	check("just under threshold 0.049 -> 0 ticks", LegacySouls.upgrade_hold_due_ticks(0.049, 0) == 0)
	check("threshold 0.050 -> 1 tick", LegacySouls.upgrade_hold_due_ticks(0.05, 0) == 1)
	check("0.099 -> 1 tick", LegacySouls.upgrade_hold_due_ticks(0.099, 0) == 1)
	check("0.10 -> 2 ticks", LegacySouls.upgrade_hold_due_ticks(0.10, 0) == 2)
	check("0.50 -> 10 ticks", LegacySouls.upgrade_hold_due_ticks(0.50, 0) == 10)
	check("1.00 -> 20 ticks (=20 levels/s)", LegacySouls.upgrade_hold_due_ticks(1.0, 0) == 20)
	check("1.025 -> 20 ticks", LegacySouls.upgrade_hold_due_ticks(1.025, 0) == 20)
	check("1.05 -> 21 ticks", LegacySouls.upgrade_hold_due_ticks(1.05, 0) == 21)
	check("2.00 -> 40 ticks", LegacySouls.upgrade_hold_due_ticks(2.0, 0) == 40)
	check("completed ticks never decrease", LegacySouls.upgrade_hold_due_ticks(0.05, 3) == 3 and LegacySouls.upgrade_hold_due_ticks(0.10, 3) == 3 and LegacySouls.upgrade_hold_due_ticks(0.20, 3) == 4)
	check("non-finite elapsed keeps completed ticks", LegacySouls.upgrade_hold_due_ticks(INF, 7) == 7 and LegacySouls.upgrade_hold_due_ticks(NAN, 7) == 7)
	check("floating frame jitter 20x0.05 hits 20 ticks", LegacySouls.upgrade_hold_due_ticks(20.0 * 0.05, 0) == 20)

	print("SOUL_UPGRADE_HOLD_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)