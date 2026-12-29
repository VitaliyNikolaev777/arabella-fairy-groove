@tool
extends Sprite2D
## The picture of the place under an edit scene: a guide for putting events in the right spot. The game itself never shows it.
func _ready() -> void:
	if Engine.is_editor_hint():
		set_meta("_edit_lock_", true)
	else:
		queue_free()
