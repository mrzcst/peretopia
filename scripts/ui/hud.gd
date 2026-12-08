class_name Hud
extends Control

signal building_selected(data: BuildingData)
signal speed_requested(speed: float)       # 0.0 means "toggle pause"

@onready var money_label: Label = %MoneyLabel
@onready var time_label: Label = %TimeLabel
@onready var tool_label: Label = %ToolLabel
@onready var message_label: Label = %MessageLabel
@onready var message_timer: Timer = %MessageTimer
@onready var build_buttons: HBoxContainer = %BuildButtons
@onready var pause_button: Button = %PauseButton
@onready var speed1_button: Button = %Speed1Button
@onready var speed2_button: Button = %Speed2Button
@onready var speed4_button: Button = %Speed4Button


func _ready() -> void:
	message_label.hide()
	message_timer.timeout.connect(message_label.hide)
	pause_button.pressed.connect(func(): speed_requested.emit(0.0))
	speed1_button.pressed.connect(func(): speed_requested.emit(1.0))
	speed2_button.pressed.connect(func(): speed_requested.emit(2.0))
	speed4_button.pressed.connect(func(): speed_requested.emit(4.0))


func build_menu(definitions: Array) -> void:
	for child in build_buttons.get_children():
		child.queue_free()
	for entry in definitions:
		var data: BuildingData = entry
		var button := Button.new()
		button.text = "%s ($%d)" % [data.display_name, data.construction_cost]
		button.pressed.connect(func(): building_selected.emit(data))
		build_buttons.add_child(button)


func set_money(amount: int) -> void:
	money_label.text = "Money: %d" % amount


func set_time(seconds: float) -> void:
	time_label.text = "Time: %02d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func set_tool_name(tool_name: String) -> void:
	tool_label.text = "Tool: " + tool_name


func show_message(text: String) -> void:
	message_label.text = text
	message_label.show()
	message_timer.start(3.0)
