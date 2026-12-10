@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

const SoundBusHelper = preload("res://addons/logic_bricks/core/sound_bus_helper.gd")


## Audio 2D Actuator - Play 2D/UI audio with file selection, volume, pitch, and play modes
## Creates and manages its own AudioStreamPlayer or AudioStreamPlayer2D at runtime
## Loop behavior is implemented by replaying on `finished`, which matches logic-brick
## expectations better than mutating WAV loop points at runtime.


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "2D Audio"


func get_brick_info() -> Dictionary:
	return {
		"class": "Audio2DActuator",
		"name": "2D Audio",
		"type": "actuator",
		"category": "Audio",
		"description": "Play 2D or UI audio from a file.",
		"menu_order": 20,
		"aliases": ["Audio2dActuator"]
	}


func _initialize_properties() -> void:
	properties = {
		"sound_file":    "",
		"player_type":   "stream_player",   # stream_player, stream_player_2d
		"mode":          "play",            # play, stop, pause, fade_in, fade_out
		"volume":        0.0,
		"pitch":         1.0,
		"pitch_random":  0.0,
		"loop":          false,
		"play_mode":     "restart",         # restart, overlap, ignore_if_playing
		"audio_bus":     "",
		"sound_name":    "",
		"fade_duration": 1.0,
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Play,Stop,Pause,Fade In,Fade Out",
			"default": "play"
		},
		{
			"name": "sound_file", "required": true, "required_label": "a sound file", "required_if": {"mode": ["play", "fade_in"]},
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_FILE,
			"hint_string": "*.wav,*.ogg,*.mp3",
			"default": ""
		},
		{
			"name": "player_type",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "AudioStreamPlayer,AudioStreamPlayer2D",
			"default": "stream_player"
		},
		{
			"name": "play_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Restart,Overlap,Ignore If Playing",
			"default": "restart"
		},
		{
			"name": "volume",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "-80,24,0.1",
			"default": 0.0
		},
		{
			"name": "pitch",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.01,4.0,0.01",
			"default": 1.0
		},
		{
			"name": "pitch_random",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,1.0,0.01",
			"default": 0.0
		},
		{
			"name": "loop",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "audio_bus",
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "sound_name",
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "fade_duration",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.1,10.0,0.1",
			"default": 1.0
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Play 2D/UI audio from a file.\nCreates its own AudioStreamPlayer at runtime — no @export needed.",
		"mode":         "Play, Stop, Pause, Fade In, or Fade Out.",
		"sound_file":   "Audio file to play. Supports .wav, .ogg, .mp3.",
		"player_type":  "AudioStreamPlayer: non-positional (music, UI sounds).\nAudioStreamPlayer2D: positional in 2D space.",
		"play_mode":    "Restart: stop and restart if already playing.\nOverlap: spawn a new player each time.\nIgnore: do nothing if already playing.",
		"volume":       "Volume in dB. 0 = mixer-neutral, lower values reduce volume, -80 = silent.",
		"pitch":        "Pitch multiplier. 1.0 = normal.",
		"pitch_random": "Random pitch variation ± this amount each play.",
		"loop":         "Replay the sound again when it finishes.",
		"audio_bus":    "Audio bus name. Leave empty for Master.",
		"sound_name":   "Give this sound a name (for example Footsteps). Stop, Pause and Fade Out bricks with the same name control it, and an Audio FX brick can add effects to it.\nLeave empty: Stop/Pause/Fade Out then control every sound this node's audio bricks started.",
		"fade_duration":"Duration of fade in/out in seconds.",
	}


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var mode = properties.get("mode", "play")
	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower().replace(" ", "_")
	var is_play     = (mode == "play")
	var is_fade     = (mode in ["fade_in", "fade_out"])
	var needs_file  = (mode in ["play", "fade_in"])
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"sound_file":
					shown[child] = needs_file
				"player_type", "play_mode", "pitch_random":
					shown[child] = is_play
				"loop", "audio_bus":
					shown[child] = needs_file
				"fade_duration":
					shown[child] = is_fade
				"volume", "pitch":
					shown[child] = (mode != "stop")
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var mode          = str(properties.get("mode", "play"))
	var sound_file    = str(properties.get("sound_file", ""))
	var player_type   = str(properties.get("player_type", "stream_player"))
	# Number fields as generated code (a number, or a variable/math).
	var volume        := _num("volume", 0.0, 2)
	var pitch         := _num("pitch", 1.0, 2)
	var pitch_random  := _num("pitch_random", 0.0, 2)
	var loop          = bool(properties.get("loop", false))
	var play_mode     = str(properties.get("play_mode", "restart"))
	var audio_bus     = str(properties.get("audio_bus", ""))
	var fade_duration := _num("fade_duration", 1.0, 2)
	# Random pitch is added unless the field is a plain number <= 0.
	var pitch_random_literal = _literal_number("pitch_random", 0.0)
	var use_pitch_random: bool = pitch_random_literal == null or float(pitch_random_literal) > 0.0

	mode = mode.to_lower().replace(" ", "_")
	play_mode = play_mode.to_lower().replace(" ", "_")
	player_type = player_type.to_lower().replace(" ", "_")
	audio_bus = audio_bus.strip_edges()
	var sound_name := str(properties.get("sound_name", "")).strip_edges()
	var bus_value := SoundBusHelper.bus_code(sound_name, audio_bus)

	if player_type in ["audiostreamplayer2d", "audio_stream_player2d", "stream_player_2d", "player_2d", "2d"]:
		player_type = "stream_player_2d"
	else:
		player_type = "stream_player"

	var player_class = "AudioStreamPlayer2D" if player_type == "stream_player_2d" else "AudioStreamPlayer"
	var player_var = "_audio2d_player_%s" % chain_name
	var fade_var = "_audio2d_fading_%s" % chain_name
	# Players are tagged with a channel (Sound Name, else the sound file) and
	# found again by it, so Stop/Pause/Fade Out bricks control the sound a
	# separate Play brick started. With no Sound Name, Stop/Pause/Fade Out
	# control every sound this node's audio bricks started.
	var channel := SoundBusHelper.channel_code(sound_name, sound_file)
	var control_channel := SoundBusHelper.channel_code(sound_name)

	var member_vars: Array[String] = []
	var code_lines: Array[String] = []

	member_vars.append("var %s: %s = null" % [player_var, player_class])

	var effective_play_mode = play_mode
	if loop and effective_play_mode in ["restart", "overlap"]:
		effective_play_mode = "ignore_if_playing"

	var stream_setup_lines := func(target_var: String, indent: String = "") -> Array[String]:
		var lines: Array[String] = []
		lines.append("%svar _audio_stream = load(\"%s\")" % [indent, _gd_string(str(sound_file))])
		lines.append("%sif _audio_stream:" % indent)
		lines.append("%s\t_audio_stream = _audio_stream.duplicate(true)" % indent)
		lines.append("%s\t%s.stream = _audio_stream" % [indent, target_var])
		lines.append("%selse:" % indent)
		lines.append("%s\tpush_warning(\"Audio 2D: Failed to load sound file: %s\")" % [indent, _gd_string(str(sound_file))])
		return lines

	# Find (or create) this channel's player. The member variable is only a cache.
	var acquire_lines := func() -> Array[String]:
		var lines: Array[String] = []
		lines.append("if not is_instance_valid(%s):" % player_var)
		lines.append("\t%s = _lb_audio_channel_player(%s) as %s" % [player_var, channel, player_class])
		lines.append("if %s == null:" % player_var)
		lines.append("\t%s = _lb_audio_new_player(\"%s\", %s) as %s" % [player_var, player_class, channel, player_class])
		lines.append_array(stream_setup_lines.call(player_var, "\t"))
		if not bus_value.is_empty():
			lines.append("\t%s.bus = %s" % [player_var, bus_value])
		lines.append("%s.set_meta(\"_lb_audio_loop\", %s)" % [player_var, "true" if loop else "false"])
		return lines

	match mode:
		"play":
			if sound_file.is_empty():
				code_lines.append("push_warning(\"Audio 2D: No sound file selected — open the brick and pick a file\")")
			else:
				code_lines.append("# Audio 2D Actuator - Play")
				code_lines.append_array(acquire_lines.call())
				code_lines.append("%s.volume_db = %s" % [player_var, volume])
				if use_pitch_random:
					code_lines.append("%s.pitch_scale = %s + randf_range(-%s, %s)" % [player_var, pitch, pitch_random, pitch_random])
				else:
					code_lines.append("%s.pitch_scale = %s" % [player_var, pitch])

				match effective_play_mode:
					"restart":
						code_lines.append("%s.stop()" % player_var)
						code_lines.append("%s.play()" % player_var)

					"overlap":
						code_lines.append("var _ov2d = _lb_audio_new_player(\"%s\", %s, true)" % [player_class, channel])
						code_lines.append("_ov2d.stream = %s.stream" % player_var)
						code_lines.append("_ov2d.volume_db = %s.volume_db" % player_var)
						code_lines.append("_ov2d.pitch_scale = %s.pitch_scale" % player_var)
						code_lines.append("_ov2d.bus = %s.bus" % player_var)
						code_lines.append("_ov2d.play()")

					_:
						code_lines.append("if not %s.playing:" % player_var)
						code_lines.append("\t%s.play()" % player_var)

		"stop":
			code_lines.append("# Audio 2D Actuator - Stop")
			code_lines.append("_lb_audio_stop_channel(%s)" % control_channel)

		"pause":
			code_lines.append("# Audio 2D Actuator - Pause/Unpause")
			code_lines.append("_lb_audio_pause_channel(%s)" % control_channel)

		"fade_in":
			member_vars.append("var %s: bool = false" % fade_var)

			if sound_file.is_empty():
				code_lines.append("push_warning(\"Audio 2D: No sound file selected — open the brick and pick a file\")")
			else:
				code_lines.append("# Audio 2D Actuator - Fade In")
				code_lines.append_array(acquire_lines.call())

				if use_pitch_random:
					code_lines.append("%s.pitch_scale = %s + randf_range(-%s, %s)" % [player_var, pitch, pitch_random, pitch_random])
				else:
					code_lines.append("%s.pitch_scale = %s" % [player_var, pitch])

				code_lines.append("if not %s.playing:" % player_var)
				code_lines.append("\t%s.volume_db = -80.0" % player_var)
				code_lines.append("\t%s.play()" % player_var)

				code_lines.append("if not %s:" % fade_var)
				code_lines.append("\t%s = true" % fade_var)
				code_lines.append("\tvar _tween = create_tween()")
				code_lines.append("\t_tween.tween_property(%s, \"volume_db\", %s, %s)" % [player_var, volume, fade_duration])
				code_lines.append("\t_tween.finished.connect(func(): %s = false)" % fade_var)

		"fade_out":
			code_lines.append("# Audio 2D Actuator - Fade Out")
			code_lines.append("_lb_audio_fade_out_channel(%s, %s)" % [control_channel, fade_duration])

	var result := {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars
	}
	var methods: Array[String] = [SoundBusHelper.channel_helper_method()]
	if not sound_name.is_empty():
		methods.append(SoundBusHelper.helper_method())
	result["methods"] = methods
	return result
