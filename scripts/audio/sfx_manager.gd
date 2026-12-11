extends Node
## Central, pause-independent SFX player.
## Gameplay scripts only call play_sfx() and never need to know about
## AudioStreamPlayers or which WAV file belongs to which event.
## BGM lives in level_bgm_player.gd so it works from any launched scene.

const STREAMS := {
	"jump": preload("res://assets/audio/sfx/sfx_jump.wav"),
	"dimension_shift": preload("res://assets/audio/sfx/sfx_dimension_shift.wav"),
	"checkpoint": preload("res://assets/audio/sfx/sfx_checkpoint.wav"),
	"finish": preload("res://assets/audio/sfx/sfx_finish.wav"),
	"death": preload("res://assets/audio/sfx/sfx_death.wav"),
}

@export var volume_db := -5.0

var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	# Finish/death SFX must still play after the goal pauses the gameplay tree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A small pool allows quick overlapping jumps without cutting the last one.
	for _i in 4:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		player.volume_db = volume_db
		add_child(player)
		_players.append(player)


func play_sfx(sfx_name: String) -> void:
	## Play one of the named sounds. Unknown names are ignored.
	var stream: AudioStream = STREAMS.get(sfx_name)
	if stream == null or _players.is_empty():
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.play()
