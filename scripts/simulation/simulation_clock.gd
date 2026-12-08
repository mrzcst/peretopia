class_name SimulationClock
extends Node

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
