class_name SimulationClock
extends Node

@export var day_length_seconds: float = 1440.0   
@export var day_start_hour: int = 8

signal tick(step_seconds: float)

const STEP_SECONDS: float = 1.0
const MAX_STEPS_PER_FRAME: int = 5

var speed: float = 1.0
var paused: bool = false
var simulation_time: float = 0.0

var _accumulator: float = 0.0


func _process(delta: float) -> void:
	if paused:
		return
	_accumulator += delta * speed
	var steps := 0
	while _accumulator >= STEP_SECONDS and steps < MAX_STEPS_PER_FRAME:
		_accumulator -= STEP_SECONDS
		_do_step()
		steps += 1
	if _accumulator >= STEP_SECONDS:
		_accumulator = 0.0      # we fell behind: drop the backlog instead of freezing


func step_once() -> void:       # debug helper: advance exactly one step
	_do_step()


func _do_step() -> void:
	simulation_time += STEP_SECONDS
	tick.emit(STEP_SECONDS)
	

# Display only. No crop, machine or research code may depend on days or hours.
@warning_ignore("integer_division")
func get_clock_text() -> String:
	var game_minutes := floori(simulation_time * 1440.0 / day_length_seconds + 0.0001)
	game_minutes += day_start_hour * 60
	var day := int(game_minutes / 1440.0) + 1
	var minute_of_day := game_minutes % 1440
	return "Day %d  %02d:%02d" % [day, int(minute_of_day / 60.0), minute_of_day % 60]
