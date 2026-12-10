@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

const SoundBusHelper = preload("res://addons/logic_bricks/core/sound_bus_helper.gd")


## Music Actuator - Three modes:
## Tracks: Define music files and create persistent AudioStreamPlayers at startup.
## Set:    Set the current track (optionally start playing it).
## Control: Play, stop, pause, resume, or crossfade from current track to another.


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Music"


func _initialize_properties() -> void:
	properties = {
		"music_mode":     "tracks",
		# --- Tracks ---
		"tracks":         [],
		"volume_db":      0.0,
		"loop":           true,
		"audio_bus":      "",
		"sound_name":     "",      # Name used by Audio FX to add effects to the music
		"persist":        false,   # Keep playing across scene changes
		# --- Set ---
		"set_track":      "0",     # Index of track to make current (number or variable name)
		"set_play":       true,    # Also start playing when setting
		# --- Control ---
		"control_action": "play",  # play, stop, pause, resume, crossfade
		"to_track":       "1",     # Target track index for crossfade (number or variable name)
		"crossfade_time": 1.0,
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "music_mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Tracks,Set,Control",
			"default": "tracks"
		},
		# === Tracks ===
		{
			"name": "tracks", "required": true, "required_label": "at least one music track", "required_if": {"music_mode": "tracks"},
			"type": TYPE_ARRAY,
			"default": [],
			"item_hint": PROPERTY_HINT_FILE,
			"item_hint_string": "*.wav,*.ogg,*.mp3",
			"item_label": "Track"
		},
		{
			"name": "volume_db",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "-80,24,0.1",
			"default": 0.0
		},
		{
			"name": "loop",
			"type": TYPE_BOOL,
			"default": true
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
			"name": "persist",
			"type": TYPE_BOOL,
			"default": false
		},
		# === Set ===
		{
			"name": "set_track",
			"type": TYPE_STRING,
			"default": "0"
		},
		{
			"name": "set_play",
			"type": TYPE_BOOL,
			"default": true
		},
		# === Control ===
		{
			"name": "control_action",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Play,Stop,Pause,Resume,Crossfade",
			"default": "play"
		},
		{
			"name": "to_track",
			"type": TYPE_STRING,
			"default": "1"
		},
		{
			"name": "crossfade_time",
			"type": TYPE_FLOAT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.1,10.0,0.1",
			"default": 1.0
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Three modes:\nTracks: define and create music players at startup.\nSet: set which track is current (and optionally play it).\nControl: play, stop, pause, resume, or crossfade from current to another track.",
		"music_mode":     "Tracks: set up your music files.\nSet: choose the active track.\nControl: control playback.",
		"tracks":         "Music files to preload. Track 0 is first, Track 1 second, etc.",
		"volume_db":      "Default volume in dB for all tracks.",
		"loop":           "Loop all tracks.",
		"audio_bus":      "Audio bus for all tracks. Leave empty for Master.",
		"sound_name":     "Give the music a name (for example Music) so an Audio FX brick can add effects to it,\nlike muffling the music in a pause menu. Applies to all tracks. Leave empty for no effects.",
		"persist":        "Keep music playing when the scene restarts or changes.\nPlayers are moved to GlobalVars so they survive scene transitions.",
		"set_track":      "Which track index to make current.\nAccepts a number (0, 1, 2…) or a variable name.\nWith a literal number, fires once and stays. With a variable, switches track whenever the variable changes.",
		"set_play":       "Also start playing the track when setting it as current.",
		"control_action": "Play: start the current track.\nStop: stop the current track.\nPause: freeze the current track.\nResume: continue the current track.\nCrossfade: fade out current track and fade in the target track.",
		"to_track":       "Track index to crossfade into.\nAccepts a number (1, 2…) or a variable name.\nWith a literal number, fades once per trigger. With a variable, a new crossfade starts automatically whenever the variable changes.",
		"crossfade_time": "Crossfade duration in seconds.",
	}


## Convert a value to an integer code expression.
## If it looks like a literal number, returns the int string.
## Otherwise returns the string as-is (a variable name / expression).
func _to_int_expr(val) -> String:
	if typeof(val) == TYPE_INT:
		return str(int(val))
	if typeof(val) == TYPE_FLOAT:
		return str(int(val))
	var s = str(val).strip_edges()
	if s.is_empty():
		return "0"
	if s.is_valid_int():
		return str(int(s))
	if s.is_valid_float():
		return str(int(float(s)))
	# Variable name or expression — emit as-is
	return s


## Returns true if the expression is a plain integer literal (not a variable).
func _is_literal_int(val) -> bool:
	if typeof(val) == TYPE_INT or typeof(val) == TYPE_FLOAT:
		return true
	var s = str(val).strip_edges()
	return s.is_valid_int() or s.is_valid_float()


## Member variables this brick declares that keep their value when the node
## changes state (other state-specific variables are reset on state entry).
## Music players are built once in _ready(); resetting them would silence music
## before a Set brick gets a chance to play anything.
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_music_players*", "_music_current*", "_music_crossfading*", "_music_initialized*"])


## Which of this brick's fields the editor shows for its current settings:
## {property_name: visible}. Fields not listed keep their default (shown).
## context_node is the node the brick is on. "visible_if" in a property
## definition is applied on top (see LogicBrick.get_field_visibility()).
func get_field_visibility_rules(context_node: Node) -> Dictionary:
	var shown := {}
	var music_mode = properties.get("music_mode", "tracks")
	if typeof(music_mode) == TYPE_STRING:
		music_mode = music_mode.to_lower()
	var is_tracks  = (music_mode == "tracks")
	var is_set     = (music_mode == "set")
	var is_control = (music_mode == "control")
	var control_action = properties.get("control_action", "play")
	if typeof(control_action) == TYPE_STRING:
		control_action = control_action.to_lower()
	var is_crossfade = (control_action == "crossfade")
	for child in _get_field_names():
		if true:
			var prop_name = child
			match prop_name:
				"tracks", "volume_db", "loop", "audio_bus", "sound_name", "persist":
					shown[child] = is_tracks
				"set_track", "set_play":
					shown[child] = is_set
				"control_action":
					shown[child] = is_control
				"to_track", "crossfade_time":
					shown[child] = is_control and is_crossfade
	return shown


func generate_code(node: Node, chain_name: String) -> Dictionary:
	var music_mode = properties.get("music_mode", "tracks")
	if typeof(music_mode) == TYPE_STRING:
		music_mode = music_mode.to_lower()

	var member_vars:  Array[String] = []
	var ready_lines:  Array[String] = []
	var code_lines:   Array[String] = []
	var sound_name := ""

	# Shared variable names used across all three modes
	var arr_var      = "_music_players"
	var cur_var      = "_music_current"
	var fading_var   = "_music_crossfading"
	var group_name   = "_logic_bricks_music"
	member_vars.append("var %s: Array[AudioStreamPlayer] = []" % arr_var)
	member_vars.append("var %s: int = 0" % cur_var)
	member_vars.append("var %s: bool = false" % fading_var)
	member_vars.append("var _music_initialized: bool = false")
	var setup_method := ""

	match music_mode:
		"tracks":
			var tracks     = properties.get("tracks", [])
			var volume_db  := _num("volume_db", 0.0, 2)
			var loop       = properties.get("loop", true)
			var audio_bus  = str(properties.get("audio_bus", "")).strip_edges()
			sound_name     = str(properties.get("sound_name", "")).strip_edges()
			var bus_value  := SoundBusHelper.bus_code(sound_name, audio_bus)
			var persist    = properties.get("persist", false)

			if tracks.is_empty():
				return {"actuator_code": "push_warning(\"Music Actuator (Tracks): No tracks added — open the brick and add at least one music file\")"}

			# Shared state (declared identically by Set/Control too; the manager
			# keeps one copy, and get_kept_member_vars() keeps state entry from
			# resetting it).

			ready_lines.append("# Music Actuator: check if players already exist (persist mode)")
			if persist:
				ready_lines.append("var _gv = get_node_or_null(\"/root/GlobalVars\")")
				ready_lines.append("if _gv:")
				ready_lines.append("\tvar _existing: Array[AudioStreamPlayer] = []")
				ready_lines.append("\tfor c in _gv.get_children():")
				ready_lines.append("\t\tif c is AudioStreamPlayer and c.is_in_group(\"%s\"):" % _gd_string(str(group_name)))
				ready_lines.append("\t\t\t_existing.append(c)")
				ready_lines.append("\tif not _existing.is_empty():")
				ready_lines.append("\t\t%s = _existing" % arr_var)
				ready_lines.append("\t\t%s = 0" % cur_var)
				ready_lines.append("\t\tfor _i in %s.size():" % arr_var)
				ready_lines.append("\t\t\tif %s[_i].playing:" % arr_var)
				ready_lines.append("\t\t\t\t%s = _i" % cur_var)
				ready_lines.append("\t\t_music_initialized = true")
				ready_lines.append("\t\treturn  # Reuse existing players (returns from this helper, not _ready)")

			# Create players
			ready_lines.append("# Create music players")
			for i in tracks.size():
				var path = str(tracks[i]).strip_edges()
				if path.is_empty():
					continue
				var pvar = "_mt_%s_%d" % [chain_name, i]
				ready_lines.append("var %s = AudioStreamPlayer.new()" % pvar)
				ready_lines.append("%s.stream = load(\"%s\")" % [pvar, _gd_string(str(path))])
				ready_lines.append("%s.volume_db = %s" % [pvar, volume_db])
				if not bus_value.is_empty():
					ready_lines.append("%s.bus = %s" % [pvar, bus_value])
				if loop:
					# Loop a copy, so other players of the same file are untouched. A WAV
					# needs a loop end: with loop_end 0 the player stops at once (silent).
					ready_lines.append("if %s.stream:" % pvar)
					ready_lines.append("\t%s.stream = %s.stream.duplicate()" % [pvar, pvar])
					ready_lines.append("if %s.stream is AudioStreamWAV:" % pvar)
					ready_lines.append("\t%s.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD" % pvar)
					ready_lines.append("\tif %s.stream.loop_end <= %s.stream.loop_begin:" % [pvar, pvar])
					ready_lines.append("\t\t%s.stream.loop_end = int(%s.stream.get_length() * %s.stream.mix_rate)" % [pvar, pvar, pvar])
					ready_lines.append("elif %s.stream is AudioStreamOggVorbis or %s.stream is AudioStreamMP3:" % [pvar, pvar])
					ready_lines.append("\t%s.stream.loop = true" % pvar)
				ready_lines.append("%s.add_to_group(\"%s\")" % [pvar, _gd_string(str(group_name))])
				if persist:
					ready_lines.append("if _gv: _gv.add_child(%s)" % pvar)
					ready_lines.append("else: add_child(%s)" % pvar)
				else:
					ready_lines.append("add_child(%s)" % pvar)
				ready_lines.append("%s.append(%s)" % [arr_var, pvar])

			ready_lines.append("_music_initialized = true")
			# Setup lives in its own method so the persist "reuse" path can return
			# without skipping the rest of _ready() (other bricks' ready code).
			# (The old reset_code rebuild path was never consumed by the manager;
			# the players are kept across state changes instead.)
			var setup_name := "_lb_music_setup_%s" % chain_name
			var body: Array[String] = ["func %s() -> void:" % setup_name]
			for rl in ready_lines:
				body.append("\t" + rl)
			setup_method = "\n".join(body)
			ready_lines = ["%s()" % setup_name]
			code_lines.append("pass  # Music (Tracks): players created in _ready")

		"set":
			var set_track_raw  = properties.get("set_track", "0")
			var set_play       = properties.get("set_play", true)
			var set_track_expr = _to_int_expr(set_track_raw)
			var is_literal     = _is_literal_int(set_track_raw)

			if is_literal:
				# Static track index — fire once only (original behaviour)
				var set_done_var = "_music_set_done_%s" % chain_name
				member_vars.append("var %s: bool = false" % set_done_var)

				code_lines.append("# Music Actuator (Set): static index — fires once only")
				code_lines.append("if not _music_initialized:")
				code_lines.append("\tpush_warning(\"Music Actuator (Set): no music tracks on this node — add a Music brick in Tracks mode\")")
				code_lines.append("elif %s or %s.is_empty():" % [set_done_var, arr_var])
				code_lines.append("\tpass  # Already set, or no tracks")
				code_lines.append("elif %s < 0 or %s >= %s.size():" % [set_track_expr, set_track_expr, arr_var])
				code_lines.append("\tpush_warning(\"Music Actuator: Track index %s out of range\")" % _gd_string(str(set_track_expr)))
				code_lines.append("else:")
				code_lines.append("\t%s = true" % set_done_var)
				code_lines.append("\tif %s != %s and %s < %s.size():" % [cur_var, set_track_expr, cur_var, arr_var])
				code_lines.append("\t\t%s[%s].stop()  # switching tracks: stop the old one" % [arr_var, cur_var])
				code_lines.append("\t%s = %s" % [cur_var, set_track_expr])
				if set_play:
					code_lines.append("\tif not %s[%s].playing:" % [arr_var, cur_var])
					code_lines.append("\t\t%s[%s].play()" % [arr_var, cur_var])
			else:
				# Variable track index — re-evaluate every time the brick fires,
				# and switch tracks whenever the value changes.
				var prev_var = "_music_set_prev_%s" % chain_name
				member_vars.append("var %s: int = -1" % prev_var)

				code_lines.append("# Music Actuator (Set): variable index — switches track when value changes")
				code_lines.append("if not _music_initialized:")
				code_lines.append("\tpush_warning(\"Music Actuator (Set): no music tracks on this node — add a Music brick in Tracks mode\")")
				code_lines.append("elif %s.is_empty():" % arr_var)
				code_lines.append("\tpass  # No tracks")
				code_lines.append("else:")
				code_lines.append("\tvar _new_track = int(%s)" % set_track_expr)
				code_lines.append("\tif _new_track < 0 or _new_track >= %s.size():" % arr_var)
				code_lines.append("\t\tpush_warning(\"Music Actuator: Track index \" + str(_new_track) + \" out of range\")")
				code_lines.append("\telif _new_track != %s:" % prev_var)
				code_lines.append("\t\t%s = _new_track" % prev_var)
				code_lines.append("\t\tif %s != _new_track and %s < %s.size():" % [cur_var, cur_var, arr_var])
				code_lines.append("\t\t\t%s[%s].stop()  # switching tracks: stop the old one" % [arr_var, cur_var])
				code_lines.append("\t\t%s = _new_track" % cur_var)
				if set_play:
					code_lines.append("\t\tif not %s[%s].playing:" % [arr_var, cur_var])
					code_lines.append("\t\t\t%s[%s].play()" % [arr_var, cur_var])

		"control":
			var control_action = properties.get("control_action", "play")
			var to_track_raw   = properties.get("to_track", "1")
			var crossfade_time := _num("crossfade_time", 1.0, 2)
			var volume_db      := _num("volume_db", 0.0, 2)

			if typeof(control_action) == TYPE_STRING:
				control_action = control_action.to_lower()

			var to_track_expr = _to_int_expr(to_track_raw)
			var is_literal_to = _is_literal_int(to_track_raw)

			code_lines.append("# Music Actuator (Control): %s" % _gd_string(str(control_action)))
			code_lines.append("if %s.is_empty():" % arr_var)
			code_lines.append("\tpush_warning(\"Music Actuator: No tracks loaded — add a Tracks brick first\")")
			code_lines.append("else:")

			match control_action:
				"play":
					code_lines.append("\tif %s < %s.size():" % [cur_var, arr_var])
					code_lines.append("\t\t%s[%s].play()" % [arr_var, cur_var])
				"stop":
					code_lines.append("\tif %s < %s.size():" % [cur_var, arr_var])
					code_lines.append("\t\t%s[%s].stop()" % [arr_var, cur_var])
				"pause":
					code_lines.append("\tif %s < %s.size():" % [cur_var, arr_var])
					code_lines.append("\t\t%s[%s].stream_paused = true" % [arr_var, cur_var])
				"resume":
					code_lines.append("\tif %s < %s.size():" % [cur_var, arr_var])
					code_lines.append("\t\t%s[%s].stream_paused = false" % [arr_var, cur_var])
				"crossfade":
					if is_literal_to:
						# Static target — fade once per trigger (original behaviour)
						code_lines.append("\tif not %s and %s < %s.size() and %s >= 0 and %s < %s.size() and %s != %s:" % [fading_var, cur_var, arr_var, to_track_expr, to_track_expr, arr_var, to_track_expr, cur_var])
						code_lines.append("\t\t%s = true" % fading_var)
						code_lines.append("\t\tvar _from = %s[%s]" % [arr_var, cur_var])
						code_lines.append("\t\tvar _to = %s[%s]" % [arr_var, to_track_expr])
						code_lines.append("\t\t# Start target from beginning, set silent")
						code_lines.append("\t\t_to.volume_db = -80.0")
						code_lines.append("\t\tif not _to.playing: _to.play()")
						code_lines.append("\t\t# Crossfade using parallel tween")
						code_lines.append("\t\tvar _cf = create_tween()")
						code_lines.append("\t\t_cf.set_parallel(true)")
						code_lines.append("\t\t_cf.tween_property(_from, \"volume_db\", -80.0, %s)" % crossfade_time)
						code_lines.append("\t\t_cf.tween_property(_to, \"volume_db\", %s, %s)" % [volume_db, crossfade_time])
						code_lines.append("\t\tawait _cf.finished")
						code_lines.append("\t\t_from.stop()")
						code_lines.append("\t\t_from.volume_db = %s" % volume_db)
						code_lines.append("\t\t%s = %s" % [cur_var, to_track_expr])
						code_lines.append("\t\t%s = false" % fading_var)
					else:
						# Variable target — crossfade whenever the variable value changes,
						# even if a fade is already in progress (queues a follow-up fade).
						var cf_prev_var = "_music_cf_prev_%s" % chain_name
						member_vars.append("var %s: int = -1" % cf_prev_var)

						code_lines.append("\tvar _target_track = int(%s)" % to_track_expr)
						code_lines.append("\tif _target_track < 0 or _target_track >= %s.size():" % arr_var)
						code_lines.append("\t\tpush_warning(\"Music Actuator: Crossfade target \" + str(_target_track) + \" out of range\")")
						code_lines.append("\telif _target_track == %s:" % cur_var)
						code_lines.append("\t\tpass  # Already on this track")
						code_lines.append("\telif _target_track == %s and not %s:" % [cf_prev_var, fading_var])
						code_lines.append("\t\tpass  # No change since last completed crossfade")
						code_lines.append("\telif not %s:" % fading_var)
						code_lines.append("\t\t# New target — begin crossfade")
						code_lines.append("\t\t%s = _target_track" % cf_prev_var)
						code_lines.append("\t\t%s = true" % fading_var)
						code_lines.append("\t\tvar _from = %s[%s]" % [arr_var, cur_var])
						code_lines.append("\t\tvar _to = %s[_target_track]" % arr_var)
						code_lines.append("\t\t_to.volume_db = -80.0")
						code_lines.append("\t\tif not _to.playing: _to.play()")
						code_lines.append("\t\tvar _cf = create_tween()")
						code_lines.append("\t\t_cf.set_parallel(true)")
						code_lines.append("\t\t_cf.tween_property(_from, \"volume_db\", -80.0, %s)" % crossfade_time)
						code_lines.append("\t\t_cf.tween_property(_to, \"volume_db\", %s, %s)" % [volume_db, crossfade_time])
						code_lines.append("\t\tawait _cf.finished")
						code_lines.append("\t\t_from.stop()")
						code_lines.append("\t\t_from.volume_db = %s" % volume_db)
						code_lines.append("\t\t%s = _target_track" % cur_var)
						code_lines.append("\t\t%s = false" % fading_var)
						# If the variable changed again while the fade was running,
						# reset the prev tracker so the next process tick fires a new fade.
						code_lines.append("\t\t# If the variable changed during the fade, allow a follow-up fade")
						code_lines.append("\t\tif int(%s) != %s:" % [to_track_expr, cur_var])
						code_lines.append("\t\t\t%s = -1" % cf_prev_var)

	var result = {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}
	if ready_lines.size() > 0:
		result["ready_code"] = ready_lines
	var methods: Array[String] = []
	if not setup_method.is_empty():
		methods.append(setup_method)
	if not sound_name.is_empty():
		methods.append(SoundBusHelper.helper_method())
	if not methods.is_empty():
		result["methods"] = methods
	return result
