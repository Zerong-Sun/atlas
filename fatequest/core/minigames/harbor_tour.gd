extends RefCounted

## A self-contained three-match run. Only completed tables can bank points.
const Games = preload("res://core/minigames/city_games.gd")
const PORTS := ["venice","zayton","ormus"]
const TARGET := 4
var seed: String
var results: Array[int] = []
var spent := false
var points := 0

func _init(key: String) -> void:
	seed = key

func bank(match_game: Games) -> bool:
	if results.size() >= PORTS.size() or match_game.city != PORTS[results.size()]: return false
	if not match_game.settled or match_game.stake != "practice" or match_game.dice.turn != Games.Dice.ROUNDS:
		return false
	results.append(match_game.result)
	spent = spent or match_game.dice.flipped
	points += 1 + match_game.result
	return true
