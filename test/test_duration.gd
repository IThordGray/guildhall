extends GutTest


func test_durations_show_as_minutes_and_two_digit_seconds() -> void:
	assert_eq(Duration.label(60), "1:00")
	assert_eq(Duration.label(600), "10:00")
	assert_eq(Duration.label(59), "0:59")
	assert_eq(Duration.label(125), "2:05")


func test_long_spans_show_as_minutes_under_an_hour_then_hours_and_minutes_then_days_and_hours() -> void:
	assert_eq(Duration.long_label(59 * 60 + 59), "59:59")
	assert_eq(Duration.long_label(3_600), "1h")
	assert_eq(Duration.long_label(8 * 3_600 + 12 * 60 + 59), "8h 12m")
	assert_eq(Duration.long_label(24 * 3_600 - 1), "23h 59m")
	assert_eq(Duration.long_label(24 * 3_600), "1d")
	assert_eq(Duration.long_label(3 * 86_400 + 4 * 3_600 + 59 * 60), "3d 4h")
	assert_eq(Duration.long_label(3 * 86_400 + 59 * 60), "3d")
