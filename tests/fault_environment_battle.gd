extends "res://scripts/ui/battle_screen.gd"
@export var reject_initial: bool = false
var reject_late: bool = false
var reject_layout: bool = false

func _ready() -> void:
	if reject_initial:
		var field: Battlefield = $World/WorldViewport/Battlefield
		field.environment._static_caster = null
	super._ready()

func _try_relayout() -> bool:
	var result := super._try_relayout()
	if result and reject_layout:
		reject_layout = false
		return false
	if result and reject_late:
		reject_late = false
		# Invalidate the prepared ticket without changing current visual state.
		_battlefield.environment._generation += 1
	return result
