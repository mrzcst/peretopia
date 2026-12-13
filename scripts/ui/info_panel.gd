class_name InfoPanel
extends PanelContainer
## Base for the field and HQ panels. Built entirely in code: no editor setup needed.
## Add this node as a child of the UI CanvasLayer (Main does it in _ready).

var _title: Label
var _body: Label
var _extra: VBoxContainer          # subclasses put their controls here


func _init() -> void:
	custom_minimum_size = Vector2(330, 0)
	var box := VBoxContainer.new()
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close := Button.new()
	close.text = "X"
	close.pressed.connect(hide)
	header.add_child(close)
	_body = Label.new()
	box.add_child(_body)
	_extra = VBoxContainer.new()
	box.add_child(_extra)
	hide()


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -350.0
	offset_right = -10.0
	offset_top = 70.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN


func refresh() -> void:
	pass                            # subclasses override
