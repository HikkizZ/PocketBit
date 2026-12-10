class_name Sfx
extends Node
## Plays the sounds of data/art.json on a fixed set of voices.

const VOICES := 12

var _sounds: Dictionary  # name -> {stream, db, gap, and its own player if "solo"}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _ready_at: Dictionary = {}  # name -> milliseconds


func _init() -> void:
	var table := Art.load_file().sounds
	for name: String in table:
		_sounds[name] = {"stream": load(Art.ROOT + table[name].file), "db": table[name].db,
				"gap": table[name].gap}
		if table[name].get("solo", false):
			_sounds[name].player = _new_player()
	for i in VOICES:
		_players.append(_new_player())


## The gap stops twenty equal shots in one frame from becoming a roar.
func play(name: String) -> void:
	var now := Time.get_ticks_msec()
	if not is_inside_tree() or now < _ready_at.get(name, 0):
		return
	var sound: Dictionary = _sounds[name]
	_ready_at[name] = now + int(sound.gap * 1000.0)
	var player := voice_for(name)
	player.stream = sound.stream
	player.volume_db = sound.db
	player.play()


## A "solo" sound has its own voice; the rest take turns on the shared ones.
func voice_for(name: String) -> AudioStreamPlayer:
	if _sounds[name].has("player"):
		return _sounds[name].player
	_next = (_next + 1) % VOICES
	return _players[_next]


func _new_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	add_child(player)
	return player
