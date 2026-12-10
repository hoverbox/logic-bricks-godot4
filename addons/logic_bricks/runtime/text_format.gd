extends RefCounted

## Text action > Format: how a number is shown.
##
##     const LBFormat = preload("res://addons/logic_bricks/runtime/text_format.gd")
##     label.text = LBFormat.time(83.456)    # "01:23.456"

const LBRank = preload("res://addons/logic_bricks/runtime/rank.gd")


## Seconds as minutes:seconds.milliseconds: 83.456 -> "01:23.456".
## Negative (no time yet) -> "--:--.---".
static func time(seconds) -> String:
	var value := float(seconds)
	if value < 0.0:
		return "--:--.---"
	var total_ms := int(round(value * 1000.0))
	@warning_ignore("integer_division")
	var minutes := total_ms / 60000
	@warning_ignore("integer_division")
	var secs := (total_ms / 1000) % 60
	var ms := total_ms % 1000
	return "%02d:%02d.%03d" % [minutes, secs, ms]


## 1 -> "1st", 2 -> "2nd", 11 -> "11th".
static func ordinal(number) -> String:
	return LBRank.ordinal(number)
