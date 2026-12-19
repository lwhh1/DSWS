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
	check("hold interval is 10ms (0.01s)", is_equal_approx(LegacySouls.UPGRADE_HOLD_INTERVAL_SECONDS, 0.01) and LegacySouls.UPGRADE_HOLD_INTERVAL_MS == 10)
	check("hold cadence is 100 levels per second", LegacySouls.UPGRADE_HOLD_LEVELS_PER_SECOND == 100)
	check("max catch-up per frame is bounded to 200 ticks", LegacySouls.UPGRADE_HOLD_MAX_CATCHUP_TICKS == 200)

	print("== due tick calculation at 10ms boundaries ==")
	check("elapsed 0 -> 0 due ticks", LegacySouls.upgrade_hold_due_ticks(0.0, 0) == 0)
	check("elapsed -0.1 -> no negative ticks", LegacySouls.upgrade_hold_due_ticks(-0.1, 0) == 0)
	check("elapsed 0.001 -> still 0 ticks", LegacySouls.upgrade_hold_due_ticks(0.001, 0) == 0)
	check("just under threshold 0.009 -> 0 ticks", LegacySouls.upgrade_hold_due_ticks(0.009, 0) == 0)
	check("threshold 0.010 -> 1 tick", LegacySouls.upgrade_hold_due_ticks(0.01, 0) == 1)
	check("0.019 -> 1 tick", LegacySouls.upgrade_hold_due_ticks(0.019, 0) == 1)
	check("0.02 -> 2 ticks", LegacySouls.upgrade_hold_due_ticks(0.02, 0) == 2)
	check("0.10 -> 10 ticks", LegacySouls.upgrade_hold_due_ticks(0.10, 0) == 10)
	check("1.00 -> 100 ticks (=100 levels/s)", LegacySouls.upgrade_hold_due_ticks(1.0, 0) == 100)
	check("1.005 -> 100 ticks", LegacySouls.upgrade_hold_due_ticks(1.005, 0) == 100)
	check("1.01 -> 101 ticks", LegacySouls.upgrade_hold_due_ticks(1.01, 0) == 101)
	check("2.00 -> 200 ticks", LegacySouls.upgrade_hold_due_ticks(2.0, 0) == 200)
	check("completed ticks never decrease", LegacySouls.upgrade_hold_due_ticks(0.01, 3) == 3 and LegacySouls.upgrade_hold_due_ticks(0.02, 3) == 3 and LegacySouls.upgrade_hold_due_ticks(0.04, 3) == 4)
	check("non-finite elapsed keeps completed ticks", LegacySouls.upgrade_hold_due_ticks(INF, 7) == 7 and LegacySouls.upgrade_hold_due_ticks(NAN, 7) == 7)
	check("floating frame jitter 100x0.01 hits 100 ticks", LegacySouls.upgrade_hold_due_ticks(100.0 * 0.01, 0) == 100)

	print("SOUL_UPGRADE_HOLD_UNIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)