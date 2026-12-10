class_name Art
extends RefCounted
## Which image and sound each thing uses, from data/art.json.

const PATH := "res://data/art.json"
const ROOT := "res://assets/"

var character: Dictionary
var platform: Dictionary
var towers: Dictionary
var enemies: Dictionary
var fx: Dictionary
var sounds: Dictionary


static func load_file() -> Art:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var art := Art.new()
	art.character = table.character
	art.platform = table.platform
	art.towers = table.towers
	art.enemies = table.enemies
	art.fx = table.fx
	art.sounds = table.sounds
	return art


static func texture(name: String) -> Texture2D:
	return load(ROOT + name)


## Every file the table points to.
func files() -> Array[String]:
	var found: Array[String] = []
	_collect([character, platform, towers, enemies, fx, sounds], found)
	return found


func _collect(value: Variant, found: Array[String]) -> void:
	if value is Dictionary:
		_collect(value.values(), found)
	elif value is Array:
		for item: Variant in value:
			_collect(item, found)
	elif value is String and (value.ends_with(".png") or value.ends_with(".ogg")):
		found.append(ROOT + value)
