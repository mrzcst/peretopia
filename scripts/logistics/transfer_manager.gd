class_name TransferManager
extends Node2D


# Moves up to `requested` items. Returns how many actually moved (possibly 0).
# Safe order: work out the amount, remove from source, add to destination.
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
		source.add(item_id, accepted)       # roll back so nothing is lost
		return 0
	return accepted
