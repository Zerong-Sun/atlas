extends "res://tests/audit_voyage_economy.gd"

## Same four policies and 24 journeys, now with each dealt history applied.
func _init() -> void:
	run_scenarios(CharacterGenerator.OPENING_PASTS)
