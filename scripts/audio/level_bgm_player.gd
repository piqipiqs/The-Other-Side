extends AudioStreamPlayer
## Dedicated looping BGM player for THE OTHER SIDE.
## Placed directly in the level/main scenes so it works even when the game is
## launched from that scene, without depending on autoload registration.
## Only one of these survives when a level is loaded inside Main.

const BGM_PATH := "res://assets/audio/bgm/TOS_Level_1_First_Contact_Medium_High.wav"

@export var music_volume_db := 0.0


func _ready() -> void:
	add_to_group("level_bgm")
	if get_tree().get_nodes_in_group("level_bgm").size() > 1:
		# A level instance running inside Main already has the Main player.
		queue_free()
		return

	# Keep playing through pause and the victory screen.
	process_mode = Node.PROCESS_MODE_ALWAYS
	stream = load(BGM_PATH) as AudioStream
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		# loop_end is a sample index, not a duration. -1 makes this long WAV
		# finish after a few frames instead of looping.
		stream.loop_end = maxi(1, stream.data.size() / 2 - 1)
	volume_db = music_volume_db
	if not playing:
		play()
	_ensure_playing()


func _ensure_playing() -> void:
	# Some scene loads (especially the larger Level 02) need one more frame
	# before the audio server accepts the first play() call.
	for _i in 10:
		await get_tree().process_frame
		if not playing:
			play()
