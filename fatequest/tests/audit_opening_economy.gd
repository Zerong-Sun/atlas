extends "res://tests/audit_voyage_economy.gd"

## Same four policies and all journeys, now with each dealt history applied.
func _init() -> void:
	run_scenarios(CharacterGenerator.OPENING_PASTS)
