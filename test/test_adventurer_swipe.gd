extends GutTest

const EVERYONE: PackedStringArray = ["bram", "ilse", "tobin", "maren"]

var _screen: Adventurer
var _dispatch: Dispatch
var _shown: String = "bram"
var _backs: int = 0


## A guild of all four starters, as one saved before guild ranks has, at `at`.
func _guild(at: int) -> Dispatch:
	var dispatch := Dispatch.new(at)
	dispatch.adventurers = Adventurers.new(EVERYONE)
	return dispatch


func before_each() -> void:
	_dispatch = _guild(1_000)
	_shown = "bram"
	_backs = 0
	_screen = (load("res://screens/adventurer.tscn") as PackedScene).instantiate()
	# On a layer above GUT's own output window, which would otherwise take some of the presses.
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child_autofree(layer)
	# As in main.tscn, which keeps a press that turns into a drag from firing a button.
	layer.add_child(Touch.new())
	layer.add_child(_screen)
	_screen.show_adventurer(_shown, _dispatch, 0, 1_000)
	# The same as main.gd does with the signals.
	_screen.swiped.connect(func(step: int) -> void:
		_shown = Roster.adventurer_after(_shown, step, _dispatch.adventurers.roster)
		_screen.show_adventurer(_shown, _dispatch, 0, 1_000))
	_screen.back_pressed.connect(func() -> void: _backs += 1)
	# Containers lay out their children on the next frame.
	await wait_process_frames(1)


func _shown_name() -> String:
	return (_screen.get_node("Box/Scroll/Content/Card/Header/Row/Words/NameLine/Name") as Label).text


# The open tray's title, or "" while none is open.
func _open_tray() -> String:
	var title := _screen.find_child("Tray", true, false).get_node("Rows/Line/Title") as Label
	return title.text if title.is_visible_in_tree() else ""


# Through Input, as the platform sends it, so touch is also emulated as mouse events. The platform
# sends window pixels, so the viewport positions are turned into those first.
func _send(event: InputEvent) -> void:
	Input.parse_input_event(event.xformed_by(get_viewport().get_final_transform()))
	Input.flush_buffered_events()


func _mouse_drag(from: Vector2, to: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	press.position = from
	press.global_position = from
	_send(press)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = to
	motion.global_position = to
	motion.relative = to - from
	_send(motion)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = to
	release.global_position = to
	_send(release)


func _touch_drag(from: Vector2, to: Vector2, canceled: bool = false) -> void:
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = from
	_send(press)
	var drag := InputEventScreenDrag.new()
	drag.position = to
	drag.relative = to - from
	_send(drag)
	var release := InputEventScreenTouch.new()
	release.position = to
	release.canceled = canceled
	_send(release)


func _middle() -> Vector2:
	return _screen.get_global_rect().get_center()


func _back_middle() -> Vector2:
	return (_screen.get_node("Box/Back") as Button).get_global_rect().get_center()


func test_the_roster_order_steps_forward_and_back_and_wraps_at_both_ends() -> void:
	var roster := _dispatch.adventurers.roster
	assert_eq(Roster.adventurer_after("bram", 1, roster), "ilse")
	assert_eq(Roster.adventurer_after("tobin", 1, roster), "maren")
	assert_eq(Roster.adventurer_after("maren", 1, roster), "bram")
	assert_eq(Roster.adventurer_after("ilse", -1, roster), "bram")
	assert_eq(Roster.adventurer_after("bram", -1, roster), "maren")


func test_a_mouse_drag_left_shows_the_next_adventurer_and_right_the_previous() -> void:
	assert_eq(_shown_name(), "Bram")
	_mouse_drag(_middle(), _middle() + Vector2(-200, 30))
	assert_eq(_shown_name(), "Ilse")
	_mouse_drag(_middle(), _middle() + Vector2(200, -30))
	assert_eq(_shown_name(), "Bram")
	_mouse_drag(_middle(), _middle() + Vector2(200, 0))
	assert_eq(_shown_name(), "Maren")


func test_a_touch_drag_pages_once_though_touch_also_arrives_as_mouse_events() -> void:
	_touch_drag(_middle(), _middle() + Vector2(-200, 0))
	assert_eq(_shown_name(), "Ilse")
	_touch_drag(_middle(), _middle() + Vector2(200, 0))
	assert_eq(_shown_name(), "Bram")


func test_a_vertical_or_short_drag_is_not_a_swipe() -> void:
	_mouse_drag(_middle(), _middle() + Vector2(0, -200))
	_touch_drag(_middle(), _middle() + Vector2(0, 200))
	_mouse_drag(_middle(), _middle() + Vector2(150, -200))
	_mouse_drag(_middle(), _middle() + Vector2(-60, 0))
	assert_eq(_shown_name(), "Bram")
	_mouse_drag(_middle(), _middle() + Vector2(-200, 0))
	assert_eq(_shown_name(), "Ilse")


func test_a_tap_on_back_goes_back_and_does_not_page() -> void:
	_mouse_drag(_back_middle(), _back_middle())
	_touch_drag(_back_middle(), _back_middle())
	assert_eq(_backs, 2)
	assert_eq(_shown_name(), "Bram")


func test_a_sideways_drag_that_starts_and_ends_on_back_pages_and_does_not_press_back() -> void:
	_mouse_drag(_back_middle(), _back_middle() + Vector2(-200, 0))
	assert_eq(_shown_name(), "Ilse")
	_touch_drag(_back_middle(), _back_middle() + Vector2(-200, 0))
	assert_eq(_shown_name(), "Tobin")
	assert_eq(_backs, 0)


func test_a_swipe_from_the_content_that_ends_on_back_pages_and_does_not_press_back() -> void:
	_mouse_drag(_back_middle() + Vector2(300, -150), _back_middle())
	assert_eq(_shown_name(), "Ilse")
	_touch_drag(_back_middle() + Vector2(300, -150), _back_middle())
	assert_eq(_shown_name(), "Tobin")
	assert_eq(_backs, 0)


func test_a_drag_that_starts_on_back_and_ends_off_it_pages_and_does_not_press_back() -> void:
	_mouse_drag(_back_middle(), _back_middle() + Vector2(-300, -150))
	assert_eq(_shown_name(), "Ilse")
	_touch_drag(_back_middle(), _back_middle() + Vector2(-300, -150))
	assert_eq(_shown_name(), "Tobin")
	assert_eq(_backs, 0)


func test_a_swipe_that_ends_on_a_gear_slot_pages_in_landscape_and_does_not_open_it() -> void:
	_screen.set_landscape(true)
	await wait_process_frames(1)
	var slots := _screen.get_node("Box/Scroll/Content/GearColumn/Gear").find_children("*", "Button", true, false)
	assert_eq(slots.size(), 4)
	# The second slot is Armour.
	var on_slot := (slots[1] as Button).get_global_rect().get_center()
	# A tap on a slot opens its tray, so the swipe below lands on a live button.
	_mouse_drag(on_slot, on_slot)
	assert_eq(_open_tray(), "ARMOUR · BRAM")
	await wait_process_frames(1)
	# Paging closes the tray; the slot's button firing would open Maren's.
	_mouse_drag(on_slot + Vector2(-300, 0), on_slot)
	assert_eq(_shown_name(), "Maren")
	assert_eq(_open_tray(), "")


func test_the_adventurer_screen_shows_four_slots_weapon_armour_off_hand_and_charm_with_what_is_worn() -> void:
	_dispatch.adventurers.gear.worn["bram"].erase("charm")
	_screen.show_adventurer("bram", _dispatch, 0, 1_000)
	for landscape: bool in [false, true]:
		_screen.set_landscape(landscape)
		await wait_process_frames(1)
		var gear := _screen.get_node("Box/Scroll/Content/GearColumn/Gear") as GridContainer
		var names: Array[String] = []
		var filled: Array[bool] = []
		for stack: Node in gear.get_children():
			var cell := stack.get_child(0)
			names.append((cell.get_child(1) as Label).text)
			filled.append(cell.get_child(0).get_child_count() > 0)
		assert_eq(names, ["WEAPON", "ARMOUR", "OFF-HAND", "CHARM"] as Array[String])
		# Bram wears a sword, a vest and a shield, his cloak taken off; all four slots sit in one row.
		assert_eq(filled, [true, true, true, false] as Array[bool])
		assert_eq(gear.columns, 4)


func test_a_tap_on_a_gear_slots_box_or_its_name_under_it_opens_that_slots_tray_or_closes_it() -> void:
	# In landscape the gear is one row, in view in this tall viewport without scrolling.
	_screen.set_landscape(true)
	await wait_process_frames(1)
	# The second slot is Armour: its box, then its slot name under it.
	var cell := _screen.get_node("Box/Scroll/Content/GearColumn/Gear").get_child(1).get_child(0)
	var slot_name := cell.get_child(1) as Label
	assert_eq(slot_name.text, "ARMOUR")
	# The gear is built again on each tap, in the same places.
	var on_box := (cell.get_child(0) as Control).get_global_rect().get_center()
	var on_name := slot_name.get_global_rect().get_center()
	_mouse_drag(on_box, on_box)
	assert_eq(_open_tray(), "ARMOUR · BRAM")
	await wait_process_frames(1)
	_mouse_drag(on_name, on_name)
	assert_eq(_open_tray(), "")
	await wait_process_frames(1)
	_mouse_drag(on_name, on_name)
	assert_eq(_open_tray(), "ARMOUR · BRAM")


func test_beside_the_roster_a_swipe_on_the_adventurer_pages_and_one_on_the_roster_column_does_not() -> void:
	_screen.set_landscape(true, true)
	await wait_process_frames(1)
	var adventurer_side := (_screen.get_node("Box") as Control).get_global_rect()
	var on_roster := Vector2(adventurer_side.position.x - 100, adventurer_side.get_center().y)
	_mouse_drag(on_roster, on_roster + Vector2(-200, 0))
	_touch_drag(on_roster, on_roster + Vector2(-200, 0))
	assert_eq(_shown_name(), "Bram")
	_mouse_drag(adventurer_side.get_center(), adventurer_side.get_center() + Vector2(-200, 0))
	assert_eq(_shown_name(), "Ilse")


func test_a_cancelled_touch_is_not_a_swipe() -> void:
	_touch_drag(_middle(), _middle() + Vector2(-200, 0), true)
	assert_eq(_shown_name(), "Bram")
	_touch_drag(_middle(), _middle() + Vector2(-200, 0))
	assert_eq(_shown_name(), "Ilse")


func test_a_drag_that_starts_outside_the_screen_does_not_page() -> void:
	# As the top bar or the landscape rail would be: left of the screen.
	_screen.offset_left = 400
	_mouse_drag(Vector2(300, 600), Vector2(700, 600))
	_touch_drag(Vector2(300, 600), Vector2(700, 600))
	assert_eq(_shown_name(), "Bram")
	_mouse_drag(Vector2(500, 600), Vector2(900, 600))
	assert_eq(_shown_name(), "Maren")


func test_a_hidden_screen_ignores_swipes() -> void:
	_screen.hide()
	_mouse_drag(_middle(), _middle() + Vector2(-200, 0))
	_screen.show()
	assert_eq(_shown_name(), "Bram")
	_mouse_drag(_middle(), _middle() + Vector2(-200, 0))
	assert_eq(_shown_name(), "Ilse")


func test_a_swipe_on_a_candidates_sheet_pages_nowhere_and_a_tap_on_their_gear_opens_no_tray() -> void:
	var joss := Recruits.candidate_for(0, 1_000_000, PackedStringArray())
	_screen.show_visitor(joss, false, "", true)
	_screen.swiped.connect(func(_step: int) -> void: _shown = "")
	await wait_process_frames(1)
	assert_eq(_shown_name(), "Joss")
	_mouse_drag(_middle(), _middle() + Vector2(-200, 0))
	_touch_drag(_middle(), _middle() + Vector2(200, 0))
	assert_eq(_shown_name(), "Joss")
	assert_eq(_shown, "bram")
	# Their weapon, the first slot, shows; a tap on it opens nothing.
	var weapon := _screen.get_node("Box/Scroll/Content/GearColumn/Gear").get_child(0) as Control
	# Shown again, as each tick does, with nothing changed: the gear is not built again.
	_screen.show_visitor(joss, false, "", true)
	assert_false(weapon.is_queued_for_deletion())
	_mouse_drag(_middle_of(weapon), _middle_of(weapon))
	assert_eq(_open_tray(), "")
	# Bram's sheet pages, and his slots open their trays, again.
	_screen.show_adventurer("bram", _dispatch, 0, 1_000)
	await wait_process_frames(1)
	weapon = _screen.get_node("Box/Scroll/Content/GearColumn/Gear").get_child(0) as Control
	_mouse_drag(_middle_of(weapon), _middle_of(weapon))
	assert_string_starts_with(_open_tray(), "WEAPON")
	_mouse_drag(_middle(), _middle() + Vector2(-200, 0))
	assert_eq(_shown_name(), "Ilse")


func _middle_of(control: Control) -> Vector2:
	return control.get_global_rect().get_center()
