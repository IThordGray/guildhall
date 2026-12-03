class_name Duration
extends RefCounted

## Seconds in an hour and in a day.
const HOUR: int = 3600
const DAY: int = 86400

## Seconds as minutes and seconds for the player, such as "1:00" or "10:00".
static func label(seconds: int) -> String:
	return "%d:%02d" % [floori(seconds / 60.0), seconds % 60]


## A long span for the player: under an hour as `label`; from an hour, hours and minutes, such as
## "8h 12m"; from a day, days and hours, such as "3d 4h". A second part of zero is left out: "8h", "3d".
static func long_label(seconds: int) -> String:
	if seconds < HOUR:
		return label(seconds)
	if seconds < DAY:
		return _two_parts(floori(seconds / float(HOUR)), "h", floori((seconds % HOUR) / 60.0), "m")
	return _two_parts(floori(seconds / float(DAY)), "d", floori((seconds % DAY) / float(HOUR)), "h")


static func _two_parts(big: int, big_unit: String, small: int, small_unit: String) -> String:
	return "%d%s" % [big, big_unit] if small == 0 else "%d%s %d%s" % [big, big_unit, small, small_unit]
