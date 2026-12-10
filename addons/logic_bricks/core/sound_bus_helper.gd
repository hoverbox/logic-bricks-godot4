@tool
extends RefCounted

## Sound Name support shared by the 2D Audio, 3D Audio, and Audio FX bricks.
##
## Godot can only put effects on audio buses, not on single sound players.
## So every Sound Name gets its own bus ("Sound: Footsteps") created while the
## game runs. Audio bricks with that Sound Name play through it, and the Audio FX
## brick puts effects on it. The bus sends to the audio brick's Audio Bus
## (or Master), so normal volume/bus setups keep working.

const BUS_PREFIX := "Sound: "


## Generated code that returns the bus a player should use.
## output_bus is the audio brick's Audio Bus field ("" = Master).
## Returns "" when there is nothing to assign (no Sound Name and no Audio Bus).
static func bus_code(sound_name: String, output_bus: String) -> String:
	var sound := sound_name.strip_edges()
	var out := output_bus.strip_edges()
	if sound.is_empty():
		return "" if out.is_empty() else "\"%s\"" % out.c_escape()
	return "_lb_sound_bus(\"%s\", \"%s\")" % [sound.c_escape(), (out if not out.is_empty() else "Master").c_escape()]


## The runtime helper written into the generated script. Identical text in every
## brick, so the manager writes it only once per script.
static func helper_method() -> String:
	return '''
## Sound Name: find or create the bus for a named sound, so Audio FX can change
## just that sound. output_bus is where the sound goes next ("" = leave as is).
func _lb_sound_bus(sound_name: String, output_bus: String = "") -> StringName:
	var bus_label := "%s" + sound_name.strip_edges()
	var bus_index := AudioServer.get_bus_index(bus_label)
	if bus_index == -1:
		AudioServer.add_bus()
		bus_index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_index, bus_label)
		AudioServer.set_bus_send(bus_index, "Master")
	var out := output_bus.strip_edges()
	if not out.is_empty():
		if AudioServer.get_bus_index(out) == -1:
			push_warning("Audio: audio bus \\"%%s\\" was not found, sending \\"%%s\\" to Master instead." %% [out, sound_name])
			out = "Master"
		AudioServer.set_bus_send(bus_index, out)
	return StringName(bus_label)
'''.strip_edges() % BUS_PREFIX


## Generated code for the channel a player belongs to. Players are found by this
## name, so a Stop/Pause/Fade Out brick controls the sound a separate Play brick
## started. Sound Name wins; otherwise Play/Fade In use the sound file, and
## Stop/Pause/Fade Out with no Sound Name control every sound on the node ("").
static func channel_code(sound_name: String, sound_file: String = "") -> String:
	var sound := sound_name.strip_edges()
	if not sound.is_empty():
		return "\"%s\"" % sound.c_escape()
	return "\"%s\"" % sound_file.strip_edges().c_escape()


## Runtime helpers shared by the 2D and 3D audio bricks. Identical text in every
## brick, so the manager writes it only once per script.
static func channel_helper_method() -> String:
	return '''
## Audio channels: every player an audio brick creates is a child of this node
## tagged with its channel, so any audio brick can find it again (also after a
## logic state change resets the brick's own variables).
func _lb_audio_channel_player(channel: String) -> Node:
	for child in get_children():
		if child.has_meta("_lb_audio_channel") and not child.has_meta("_lb_audio_overlap") and str(child.get_meta("_lb_audio_channel")) == channel:
			return child
	return null


## Every player on a channel, overlap voices included. "" = all channels.
func _lb_audio_channel_players(channel: String) -> Array:
	var players: Array = []
	for child in get_children():
		if child.has_meta("_lb_audio_channel") and (channel.is_empty() or str(child.get_meta("_lb_audio_channel")) == channel):
			players.append(child)
	return players


func _lb_audio_new_player(player_class: String, channel: String, overlap: bool = false) -> Node:
	var player = ClassDB.instantiate(player_class)
	player.set_meta("_lb_audio_channel", channel)
	if overlap:
		player.set_meta("_lb_audio_overlap", true)
		player.finished.connect(player.queue_free)
	else:
		player.finished.connect(_lb_audio_on_finished.bind(player))
	add_child(player)
	return player


## Loop for streams that do not loop by themselves (set per player by Play).
func _lb_audio_on_finished(player) -> void:
	if is_instance_valid(player) and bool(player.get_meta("_lb_audio_loop", false)):
		player.play()


func _lb_audio_stop_channel(channel: String) -> void:
	for player in _lb_audio_channel_players(channel):
		player.set_meta("_lb_audio_loop", false)
		player.stop()
		if player.has_meta("_lb_audio_overlap"):
			player.queue_free()


func _lb_audio_pause_channel(channel: String) -> void:
	for player in _lb_audio_channel_players(channel):
		player.stream_paused = not player.stream_paused


func _lb_audio_fade_out_channel(channel: String, duration: float) -> void:
	for player in _lb_audio_channel_players(channel):
		if not player.playing or player.has_meta("_lb_audio_fading_out"):
			continue
		player.set_meta("_lb_audio_loop", false)
		player.set_meta("_lb_audio_fading_out", true)
		var fade := create_tween()
		fade.tween_property(player, "volume_db", -80.0, maxf(duration, 0.0))
		fade.finished.connect(_lb_audio_fade_done.bind(player))


func _lb_audio_fade_done(player) -> void:
	if not is_instance_valid(player):
		return
	player.remove_meta("_lb_audio_fading_out")
	player.stop()
	if player.has_meta("_lb_audio_overlap"):
		player.queue_free()
'''.strip_edges()
