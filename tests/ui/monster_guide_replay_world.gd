extends "res://scripts/world/combat_world.gd"
## The original CombatView receives the same snapshot type in either mode.
var recorded: Dictionary = {}

func snapshot() -> Dictionary:
	return super.snapshot() if recorded.is_empty() else recorded
