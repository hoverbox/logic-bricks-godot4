@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

const SoundBusHelper = preload("res://addons/logic_bricks/core/sound_bus_helper.gd")


## Sound Actuator - Play, stop, pause, and fade audio from a file
## Creates and manages its own AudioStreamPlayer / AudioStreamPlayer3D at runtime
## No @export variables needed on the target node


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "3D Audio"


func get_brick_info() -> Dictionary:
	return {
		"class": "SoundActuator",
		"name": "3D Audio",
		"type": "actuator",
		"category": "Audio",
		"description": "Play, stop, pause, and fade 3D or spatial audio from a file.",
		"menu_order": 10,
		"aliases": ["Audio3DActuator", "Audio3dActuator"]
	}


func _initialize_properties() -> void:
	properties = {
		"mode": "play",             # play, stop, pause, fade_in, fade_out
		"sound_file": "",           # File path to the audio stream
		"volume": 0.0,              # dB
		"pitch": 1.0,               # Pitch scale
		"pitch_random": 0.0,        # Random pitch range (+/-)
		"loop": false,              # Loop the sound
		"positional": false,        # Use AudioStreamPlayer3D if true
		"play_mode": "restart",     # restart, overlap, ignore
		"audio_bus": "",            # Audio bus name (empty = Master)
		"sound_name": "",           # Name used by Audio FX to add effects to this sound
		"fade_duration": 1.0,       # Duration for fade_in / fade_out in seconds
		"min_delay": 0.0,           # Minimum delay between plays (seconds)
		"pitch_variable": "",       # Engine sound: pitch follows this variable
		"pitch_at_zero": "0.8",
		"pitch_at_max": "2.0",
		"variable_max": "20.0",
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
			"name": "play_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Restart,Overlap,Ignore If Playing",
			"default": "restart"
		},
		{
			"name": "volume",
			"type": TYPE_FLOAT,
			"default": 0.0,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "-80,24,0.1"
		},
		{
			"name": "pitch",
			"type": TYPE_FLOAT,
			"default": 1.0,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.01,4.0,0.01"
		},
		{
			"name": "pitch_random",
			"type": TYPE_FLOAT,
			"default": 0.0,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,1.0,0.01"
		},
		{
			"name": "loop",
			"type": TYPE_BOOL,
			"default": false
		},
		{
			"name": "positional",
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
			"default": 1.0,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.1,10.0,0.1"
		},
		{
			"name": "min_delay",
			"type": TYPE_FLOAT,
			"default": 0.0,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,5.0,0.05"
		},
		{"name": "pitch_variable_group", "type": TYPE_NIL, "hint": 999, "hint_string": "Pitch From Variable", "collapsed": true},
		{"name": "pitch_variable", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["float", "int"], "placeholder": "optional, e.g. speed"},
		{"name": "pitch_at_zero", "type": TYPE_STRING, "default": "0.8"},
		{"name": "pitch_at_max", "type": TYPE_STRING, "default": "2.0"},
		{"name": "variable_max", "type": TYPE_STRING, "default": "20.0"},
	]


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var mode = properties.get("mode", "play")
	var sound_file = str(properties.get("sound_file", ""))
	# Number fields as generated code (a number, or a variable/math).
	var volume := _num("volume", 0.0, 2)
	var pitch := _num("pitch", 1.0, 2)
	var pitch_variable := str(properties.get("pitch_variable", "")).strip_edges()
	if not pitch_variable.is_empty() and pitch_variable.is_valid_identifier():
		# Engine sound: the pitch slides from Pitch At Zero to Pitch At Max as the variable goes from 0 to Variable Max.
		pitch = "lerpf(%s, %s, clampf(absf(float(%s)) / maxf(0.001, %s), 0.0, 1.0))" % [_num("pitch_at_zero", 0.8), _num("pitch_at_max", 2.0), pitch_variable, _num("variable_max", 20.0)]
	var pitch_random := _num("pitch_random", 0.0, 2)
	# Random pitch is added unless the field is a plain number <= 0.
	var pitch_random_literal = _literal_number("pitch_random", 0.0)
	var use_pitch_random: bool = pitch_random_literal == null or float(pitch_random_literal) > 0.0
	var loop = bool(properties.get("loop", false))
	var positional = bool(properties.get("positional", false))
	var play_mode = str(properties.get("play_mode", "restart"))
	var audio_bus = str(properties.get("audio_bus", ""))
	var fade_duration := _num("fade_duration", 1.0, 2)
	var min_delay := _num("min_delay", 0.0)
	# The delay check is added unless the field is a plain number <= 0.
	# (For a variable/math <= 0 the check simply always passes.)
	var min_delay_literal = _literal_number("min_delay", 0.0)
	var use_min_delay: bool = min_delay_literal == null or float(min_delay_literal) > 0.0

	if typeof(mode) == TYPE_STRING:
		mode = mode.to_lower().replace(" ", "_")
	if typeof(play_mode) == TYPE_STRING:
		play_mode = play_mode.to_lower().replace(" ", "_")
	if typeof(audio_bus) == TYPE_STRING:
		audio_bus = audio_bus.strip_edges()
	var sound_name := str(properties.get("sound_name", "")).strip_edges()
	var bus_value := SoundBusHelper.bus_code(sound_name, audio_bus)

	var code_lines: Array[String] = []
	var member_vars: Array[String] = []

	var player_var = "_audio_player_%s" % chain_name
	var player_type = "AudioStreamPlayer3D" if positional else "AudioStreamPlayer"
	var fade_var = "_audio_fading_%s" % chain_name
	var last_play_time_var = "_audio_last_play_%s" % chain_name
	# Players are tagged with a channel (Sound Name, else the sound file) and
	# found again by it, so Stop/Pause/Fade Out bricks control the sound a
	# separate Play brick started. With no Sound Name, Stop/Pause/Fade Out
	# control every sound this node's audio bricks started.
	var channel := SoundBusHelper.channel_code(sound_name, sound_file)
	var control_channel := SoundBusHelper.channel_code(sound_name)
	# A looping overlap voice would never finish (and never free itself), so
	# Loop + Overlap plays one looping voice instead, like the 2D audio brick.
	if loop and play_mode == "overlap":
		play_mode = "ignore_if_playing"

	var stream_setup_lines := func(target_var: String, indent: String = "") -> Array[String]:
		var lines: Array[String] = []
		lines.append("%svar _audio_stream = load(\"%s\")" % [indent, _gd_string(str(sound_file))])
		lines.append("%sif _audio_stream:" % indent)
		lines.append("%s\t_audio_stream = _audio_stream.duplicate(true)" % indent)
		if loop:
			lines.append("%s\tif _audio_stream is AudioStreamWAV:" % indent)
			lines.append("%s\t\t_audio_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD" % indent)
			# A WAV without loop points has loop_end 0, which stops playback at once.
			lines.append("%s\t\tif _audio_stream.loop_end <= _audio_stream.loop_begin:" % indent)
			lines.append("%s\t\t\t_audio_stream.loop_end = int(_audio_stream.get_length() * _audio_stream.mix_rate)" % indent)
			lines.append("%s\telif _audio_stream is AudioStreamOggVorbis or _audio_stream is AudioStreamMP3:" % indent)
			lines.append("%s\t\t_audio_stream.loop = true" % indent)
		lines.append("%s\t%s.stream = _audio_stream" % [indent, target_var])
		lines.append("%selse:" % indent)
		lines.append("%s\tpush_warning(\"Sound: Failed to load sound file: %s\")" % [indent, _gd_string(str(sound_file))])
		return lines

	# Find (or create) this channel's player. The member variable is only a cache.
	var acquire_lines := func(indent: String) -> Array[String]:
		var lines: Array[String] = []
		lines.append("%sif not is_instance_valid(%s):" % [indent, player_var])
		lines.append("%s\t%s = _lb_audio_channel_player(%s) as %s" % [indent, player_var, channel, player_type])
		lines.append("%sif %s == null:" % [indent, player_var])
		lines.append("%s\t%s = _lb_audio_new_player(\"%s\", %s) as %s" % [indent, player_var, player_type, channel, player_type])
		lines.append_array(stream_setup_lines.call(player_var, "%s\t" % indent))
		if not bus_value.is_empty():
			lines.append("%s\t%s.bus = %s" % [indent, player_var, bus_value])
		return lines

	member_vars.append("var %s: %s = null" % [player_var, player_type])

	if use_min_delay:
		member_vars.append("var %s: float = 0.0" % last_play_time_var)

	match mode:
		"play":
			if sound_file.is_empty():
				code_lines.append("pass  # No sound file set")
			else:
				var indent = ""
				if use_min_delay:
					code_lines.append("# Check minimum delay between plays")
					code_lines.append("var _current_time = Time.get_ticks_msec() / 1000.0")
					code_lines.append("if _current_time - %s >= %s:" % [last_play_time_var, min_delay])
					code_lines.append("\t%s = _current_time" % last_play_time_var)
					indent = "\t"

				code_lines.append("%s# Sound actuator - Play" % indent)
				code_lines.append_array(acquire_lines.call(indent))
				code_lines.append("%s%s.volume_db = %s" % [indent, player_var, volume])

				if use_pitch_random:
					code_lines.append("%s%s.pitch_scale = %s + randf_range(-%s, %s)" % [indent, player_var, pitch, pitch_random, pitch_random])
				else:
					code_lines.append("%s%s.pitch_scale = %s" % [indent, player_var, pitch])

				match play_mode:
					"restart":
						code_lines.append("%s%s.stop()" % [indent, player_var])
						code_lines.append("%s%s.play()" % [indent, player_var])
					"overlap":
						code_lines.append("%svar _overlap = _lb_audio_new_player(\"%s\", %s, true)" % [indent, player_type, channel])
						code_lines.append("%s_overlap.stream = %s.stream" % [indent, player_var])
						code_lines.append("%s_overlap.volume_db = %s.volume_db" % [indent, player_var])
						code_lines.append("%s_overlap.pitch_scale = %s.pitch_scale" % [indent, player_var])
						code_lines.append("%s_overlap.bus = %s.bus" % [indent, player_var])
						code_lines.append("%s_overlap.play()" % indent)
					_:
						code_lines.append("%sif not %s.playing:" % [indent, player_var])
						code_lines.append("%s\t%s.play()" % [indent, player_var])

		"stop":
			code_lines.append("# Sound actuator - Stop")
			code_lines.append("_lb_audio_stop_channel(%s)" % control_channel)

		"pause":
			code_lines.append("# Sound actuator - Pause/Unpause")
			code_lines.append("_lb_audio_pause_channel(%s)" % control_channel)

		"fade_in":
			member_vars.append("var %s: bool = false" % fade_var)

			if sound_file.is_empty():
				code_lines.append("pass  # No sound file set")
			else:
				code_lines.append("# Sound actuator - Fade In")
				code_lines.append_array(acquire_lines.call(""))

				if use_pitch_random:
					code_lines.append("%s.pitch_scale = %s + randf_range(-%s, %s)" % [player_var, pitch, pitch_random, pitch_random])
				else:
					code_lines.append("%s.pitch_scale = %s" % [player_var, pitch])

				code_lines.append("if not %s:" % fade_var)
				code_lines.append("\t%s = true" % fade_var)
				code_lines.append("\t%s.volume_db = -80.0" % player_var)
				code_lines.append("\tif not %s.playing:" % player_var)
				code_lines.append("\t\t%s.play()" % player_var)
				code_lines.append("\tvar _tween = create_tween()")
				code_lines.append("\t_tween.tween_property(%s, \"volume_db\", %s, %s)" % [player_var, volume, fade_duration])
				code_lines.append("\t_tween.finished.connect(func(): %s = false)" % fade_var)

		"fade_out":
			code_lines.append("# Sound actuator - Fade Out")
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

func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Plays audio with advanced options.\nSupports random pitch, audio buses, and multiple play modes.",
		"play_mode": "Restart: always restart. Overlap: play on top. Ignore: skip if already playing.",
		"audio_bus": "Audio bus name (e.g. \'Master\', \'SFX\', \'Music\'). Must exist in the Audio Bus Layout.",
		"pitch_variable": "Engine sound: the pitch follows this number variable (e.g. the speed from Vehicle Physics), every frame the brick runs. Use with Always, Loop on and Play Mode: Ignore If Playing.",
		"pitch_at_zero": "Pitch when the variable is 0 (idling).",
		"pitch_at_max": "Pitch when the variable reaches Variable Max (top speed).",
		"variable_max": "The variable's value that gives Pitch At Max, e.g. the kart's Max Speed.",
		"sound_name": "Give this sound a name (for example Footsteps). Stop, Pause and Fade Out bricks with the same name control it, and an Audio FX brick can add effects to it.\nLeave empty: Stop/Pause/Fade Out then control every sound this node's audio bricks started.",
	}
