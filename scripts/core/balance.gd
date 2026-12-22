extends Node
## Every gameplay number, read from data/balance.json so it can be tuned without touching code.

var data := {}


func _enter_tree() -> void:
	data = read("res://data/balance.json")


func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


## A random value from a [low, high] pair.
func pick(pair: Array) -> float:
	return Game.rng.randf_range(pair[0], pair[1])
