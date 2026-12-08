class_name TransferManager
extends Node2D


class TransferLink extends RefCounted:
	var source: Building
	var destination: Building
	var rate_per_step: int = 5          # max items moved per second across this link

	func _init(p_source: Building, p_destination: Building) -> void:
		source = p_source
		destination = p_destination


var links: Array[TransferLink] = []


func add_link(source: Building, destination: Building) -> bool:
	if source == null or destination == null or source == destination:
		return false
	for link in links:
		if link.source == source and link.destination == destination:
			return false
	links.append(TransferLink.new(source, destination))
	queue_redraw()
	return true


func clear() -> void:
	links.clear()
	queue_redraw()


# Each link moves what the source has in its OUTPUT and the destination ACCEPTS.
func simulation_step(_delta: float) -> void:
	for link in links:
		var budget := link.rate_per_step
		for item_id in link.source.output_inventory.quantities.keys():
			if budget <= 0:
				break
			if not link.destination.accepts(item_id):
				continue
			budget -= transfer_item(link.source.output_inventory,
					link.destination.input_inventory, item_id, budget)


# Moves up to `requested` items. Returns how many actually moved (possibly 0).
static func transfer_item(source: Inventory, destination: Inventory,
		item_id: StringName, requested: int) -> int:
	if requested <= 0:
		return 0
	var accepted := mini(requested, source.get_quantity(item_id))
	accepted = mini(accepted, destination.get_free_space())
	if accepted <= 0:
		return 0
	if not source.remove(item_id, accepted):
		return 0
	if not destination.add(item_id, accepted):
		source.add(item_id, accepted)
		return 0
	return accepted


func _draw() -> void:
	for link in links:
		var from_pos := link.source.get_center()
		var to_pos := link.destination.get_center()
		draw_line(from_pos, to_pos, Color(1, 1, 1, 0.85), 3.0)
		draw_circle(to_pos, 6.0, Color(1.0, 0.6, 0.1))
