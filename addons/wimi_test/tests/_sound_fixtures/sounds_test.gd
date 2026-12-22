extends WimiTestCase
## Leaves sounds playing as the run ends, for runner_test.gd: ten in a node that
## goes with the test, ten in one that stays, as an autoload's voices do.

const SOUNDS := 10


func test_leaves_sounds_playing() -> void:
	var sound := AudioStreamWAV.new()
	var silence := PackedByteArray()
	silence.resize(44100)
	sound.data = silence # sound.data.resize() would size a copy: with no data a sound is over at the audio thread's first step
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = 44100
	var scene := add_node(Node.new()) as Node
	var pool := Node.new()
	tree.root.add_child(pool)
	var players: Array[Node] = []
	for parent: Node in [scene, pool]:
		for i in SOUNDS:
			var kinds: Array[Node] = [AudioStreamPlayer.new(), AudioStreamPlayer2D.new(), AudioStreamPlayer3D.new()]
			for player in kinds:
				player.set(&"stream", sound)
				parent.add_child(player)
				player.call(&"play")
				players.append(player)
	var all_play := func() -> bool:
		return players.all(func(player: Node) -> bool: return player.get(&"playing"))
	check(await wait_until(all_play), "all %d play" % players.size())
	OS.delay_msec(100) # several steps of the audio thread, which none of them may be over by
	await physics_frames(3)
	check(all_play.call(), "and go on playing")
