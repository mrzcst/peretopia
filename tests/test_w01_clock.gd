extends Node

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	_check(_count_ticks(1.0, 90, 1.0, false) == 90, "1x: 90 real seconds give 90 ticks")
	_check(_count_ticks(2.0, 45, 1.0, false) == 90, "2x: 45 real seconds give 90 ticks")
	_check(_count_ticks(4.0, 45, 0.5, false) == 90, "4x: 22.5 real seconds give 90 ticks")
	_check(_count_ticks(1.0, 100, 1.0, true) == 0, "pause: no ticks at all")
	_test_calendar()
	print("Tests finished: %d checks, %d failures." % [_checks, _failures])
	get_tree().quit()


func _count_ticks(speed: float, frames: int, delta: float, paused: bool) -> int:
	var clock := SimulationClock.new()
	clock.speed = speed
	clock.paused = paused
	var counter := {"n": 0}
	clock.tick.connect(func(_step: float) -> void: counter["n"] += 1)
	for i in range(frames):
		clock._process(delta)
	clock.free()
	return counter["n"]


# Needs the calendar patch (patches/P01). Remove this call if you skip the calendar.
func _test_calendar() -> void:
	var clock := SimulationClock.new()
	_check(clock.get_clock_text() == "Day 1  08:00", "calendar starts at Day 1 08:00")
	clock.simulation_time = 60.0
	_check(clock.get_clock_text() == "Day 1  09:00", "60 simulation seconds = one hour (24-minute days)")
	clock.simulation_time = 1440.0 * 1.5
	_check(clock.get_clock_text() == "Day 2  20:00", "day rolls over after 24 hours")
	clock.free()


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  ", label)
	else:
		_failures += 1
		push_error("FAIL: " + label)
