extends GutTest

## The Armory's Outfit, its preview and the Adventurer screen's Outfit toward and pins, as main.tscn
## runs them. A new game has Bram, Potential Fighter, in a short sword, and Tobin, Potential Rogue, in a
## hunting bow.

const MainScript: GDScript = preload("res://main.gd")
const SAVE_PATH: String = "user://test_outfit_screens_save.cfg"
## Where a test builds a Storeroom.
const STOREROOM_SLOT: String = "side_left"

## The screens are put on a layer above GUT's own output window.
var _layer: CanvasLayer
## The game, while a test runs it.
var _main: Control = null
## The window's size before the test, which a test that turns the window puts back.
var _window_size: Vector2i
var _content_size: Vector2i


func before_each() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 128
	add_child_autofree(_layer)
	_window_size = get_window().size
	_content_size = get_window().content_scale_size


func after_each() -> void:
	# Gone before the save path is the player's again, so no tick of it can save there.
	if _main != null:
		_main.free()
		_main = null
	get_window().size = _window_size
	get_window().content_scale_size = _content_size
	MainScript.set("save_path", "user://save.cfg")
	DirAccess.remove_absolute(SAVE_PATH)


# The game as main.tscn runs it, on a new game saved at SAVE_PATH.
func _new_game() -> Control:
	MainScript.set("save_path", SAVE_PATH)
	DirAccess.remove_absolute(SAVE_PATH)
	_main = (load("res://main.tscn") as PackedScene).instantiate() as Control
	_layer.add_child(_main)
	(_main.get_node("Start/Menu/Choices/NewGame") as Button).pressed.emit()
	return _main


func _tick() -> void:
	(_main.get_node("Tick") as Timer).timeout.emit()


func _now() -> int:
	return _main.call("_now")


# Sets the game's clock to `at` and ticks.
func _at(at: int) -> void:
	_main.set("_clock", GameClock.new(at - Time.get_unix_time_from_system()))
	_tick()


func _gear() -> Gear:
	return (_main.get("_dispatch") as Dispatch).adventurers.gear


func _armory() -> Armory:
	return _main.get_node("Body/Armory") as Armory


func _preview() -> OutfitScreen:
	return _main.get_node("Body/Outfit") as OutfitScreen


func _adventurer() -> Adventurer:
	return _main.get_node("Body/Adventurer") as Adventurer


# Opens the Armory from the Hall header.
func _open_armory() -> void:
	(_main.get_node("Body/HallView/Scroll/Box/Top/Header/Armory") as Button).pressed.emit()
	await wait_process_frames(2)


# Presses `button` and lets the screens settle.
func _press(button: Button) -> void:
	button.pressed.emit()
	await wait_process_frames(2)


# The words of every label and button in `node` shown on screen, in tree order.
func _shown_texts(node: Node) -> Array[String]:
	var texts: Array[String] = []
	for part: Node in node.find_children("*", "", true, false):
		if not (part is Label or part is Button) or not (part as Control).is_visible_in_tree():
			continue
		var text: String = (part as Label).text if part is Label else (part as Button).text
		if not text.is_empty():
			texts.append(text)
	return texts


# The see-through button over the open tray's row titled `title`.
func _tray_row(title: String) -> Button:
	for label: Node in _adventurer().get_node("Box/Scroll/Content/Tray/Rows/List").find_children("*", "Label", true, false):
		if (label as Label).text == title and not label.is_queued_for_deletion():
			var stack := label.get_parent()
			while not stack is MarginContainer:
				stack = stack.get_parent()
			return stack.get_child(1) as Button
	fail_test("no row " + title)
	return null


# The button over the gear slot at `index` in Gear.SLOTS order.
func _slot_button(index: int) -> Button:
	return _adventurer().get_node("Box/Scroll/Content/GearColumn/Gear").get_child(index).get_child(1) as Button


func test_the_armory_shows_outfit_everyone_home_only_when_it_would_change_something_and_it_opens_the_preview() -> void:
	_new_game()
	await _open_armory()
	var outfit := _armory().get_node("Box/Buttons/Outfit") as Button
	assert_true(_armory().visible)
	assert_false(outfit.is_visible_in_tree())
	# The staff scores 3 for Bram (Mind, once), above his sword's 2 (Strength, twice).
	assert_true(_gear().stow("moonherb_staff"))
	_tick()
	assert_true(outfit.is_visible_in_tree())
	assert_eq(outfit.text, "Outfit everyone home")
	await _press(outfit)
	assert_false(_armory().visible)
	assert_true(_preview().visible)
	var texts := _shown_texts(_preview())
	for words: String in ["Bram", "toward Fighter", "WEAPON", "Short sword", "→", "Moonherb staff", "Strength −1", "Mind +3", "Cancel", "Outfit"]:
		assert_has(texts, words)
	# Tobin, whose bow scores 3 for a Rogue, as the staff does, would not change.
	assert_does_not_have(texts, "Tobin")
	# Cancel goes back with nothing changed.
	await _press(_preview().get_node("Box/Buttons/Cancel") as Button)
	assert_false(_preview().visible)
	assert_true(_armory().visible)
	assert_eq(_gear().worn["bram"]["weapon"], "short_sword")


func test_outfit_in_the_preview_applies_exactly_what_it_showed_with_no_confirm_card() -> void:
	_new_game()
	assert_true(_gear().stow("moonherb_staff"))
	# Bram takes the staff; the jerkin's Agility +1 scores 2 for Tobin, a Rogue, over his hood's 1,
	# and only 1 for Bram, a Fighter, as his cap does.
	assert_true(_gear().stow("leather_jerkin"))
	await _open_armory()
	await _press(_armory().get_node("Box/Buttons/Outfit") as Button)
	var shown: Array[Dictionary] = _preview().get("_shown")
	assert_eq(shown.size(), 2)
	await _press(_preview().get_node("Box/Buttons/Outfit") as Button)
	assert_false((_main.get_node("ConfirmSheet") as Control).visible)
	for change: Dictionary in shown:
		for slot: String in change["slots"]:
			assert_eq(_gear().worn[change["adventurer"]].get(slot, ""), change["slots"][slot][1])
	# Back on the Armory, nothing left to change.
	assert_false(_preview().visible)
	assert_true(_armory().visible)
	assert_false((_armory().get_node("Box/Buttons/Outfit") as Control).is_visible_in_tree())


func test_outfit_on_return_shows_a_switch_off_by_default_and_saved_once_the_storerooms_second_tier_is_finished() -> void:
	_new_game()
	await _open_armory()
	var text := _armory().get_node("Box/Scroll/Lists/OnReturn/Row/Line/Text") as Label
	var switch := _armory().get_node("Box/Scroll/Lists/OnReturn/Row/Line/Switch") as Button
	var caption := "Outfit on return comes with the Storeroom's second tier"
	# No Storeroom.
	assert_eq(text.text, caption)
	assert_true(text.is_visible_in_tree())
	assert_false(switch.is_visible_in_tree())
	# A tier-1 Storeroom.
	var hall := _main.get("_hall") as Hall
	var now := _now()
	hall.restored.append(STOREROOM_SLOT)
	hall.converted[STOREROOM_SLOT] = {"type": "storeroom", "done_at": now - 5}
	_tick()
	assert_eq(hall.tier(STOREROOM_SLOT, now), 1)
	assert_eq(text.text, caption)
	assert_false(switch.is_visible_in_tree())
	# Its tier-2 upgrade, 4 s, under way until its last second.
	hall.rank = "E"
	var gold := _main.get("_gold") as Gold
	gold.amount = 1_000
	assert_true(hall.upgrade(STOREROOM_SLOT, gold, now))
	_at(now + 3)
	assert_eq(text.text, caption)
	assert_false(switch.is_visible_in_tree())
	# Finished.
	_at(now + 4)
	assert_eq(hall.tier(STOREROOM_SLOT, now + 4), 2)
	assert_eq(text.text, "Outfit on return")
	assert_true(switch.is_visible_in_tree())
	assert_false(switch.button_pressed)
	switch.button_pressed = true
	await wait_process_frames(1)
	assert_true(_gear().outfit_on_return)
	assert_true(Gear.load_or_start(SAVE_PATH).outfit_on_return)
	switch.button_pressed = false
	await wait_process_frames(1)
	assert_false(_gear().outfit_on_return)
	assert_false(Gear.load_or_start(SAVE_PATH).outfit_on_return)
	assert_true(switch.is_visible_in_tree())


func test_a_save_with_outfit_on_return_on_and_no_storeroom_keeps_the_switch_shown_on_and_working() -> void:
	_new_game()
	_gear().outfit_on_return = true
	await _open_armory()
	var text := _armory().get_node("Box/Scroll/Lists/OnReturn/Row/Line/Text") as Label
	var switch := _armory().get_node("Box/Scroll/Lists/OnReturn/Row/Line/Switch") as Button
	assert_eq((_main.get("_hall") as Hall).tier_times("storeroom"), PackedInt64Array())
	assert_eq(text.text, "Outfit on return")
	assert_true(switch.is_visible_in_tree())
	assert_true(switch.button_pressed)
	switch.button_pressed = false
	await wait_process_frames(1)
	assert_false(_gear().outfit_on_return)
	assert_false(Gear.load_or_start(SAVE_PATH).outfit_on_return)


func test_in_landscape_the_outfit_preview_is_a_centred_column_like_the_armory() -> void:
	var main := _new_game()
	assert_true(_gear().stow("moonherb_staff"))
	await _open_armory()
	await _press(_armory().get_node("Box/Buttons/Outfit") as Button)
	get_window().size = Vector2i(1920, 1080)
	await wait_process_frames(2)
	assert_true(main.get("_landscape"))
	var body := (main.get_node("Body") as Control).get_global_rect()
	var column := _preview().get_global_rect()
	assert_true(_preview().visible)
	assert_almost_eq(column.size.x, MainScript.get_script_constant_map()["COLUMN_WIDTH_PX"] as float, 1.0)
	assert_almost_eq(column.get_center().x, body.get_center().x, 1.0)
	assert_almost_eq(column.size.x, _armory().get_global_rect().size.x, 1.0)


func test_the_adventurer_screen_shows_and_sets_outfit_toward_and_says_now_their_class_when_it_differs() -> void:
	var main := _new_game()
	main.call("_open_adventurer", "tobin", main.get_node("Body/Roster"))
	await wait_process_frames(2)
	var toward := _adventurer().get_node("Box/Scroll/Content/Card/Header/Row/Words/TowardLine/Name") as Label
	assert_true(toward.is_visible_in_tree())
	# Toward his Potential, Rogue, while his gear makes him a Ranger.
	assert_eq(toward.text, "Rogue · now Ranger")
	await _press(_adventurer().get_node("Box/Scroll/Content/Card/Header/Row/Words/TowardLine/Change") as Button)
	var tray := _shown_texts(_adventurer().get_node("Box/Scroll/Content/Tray"))
	assert_has(tray, "OUTFIT TOWARD · TOBIN")
	for words: String in ["Fighter", "Rogue", "Ranger", "Mage", "Cleric", "Paladin", "Barbarian", "Bard", "Gambler", "Agility · Potential", "Mind"]:
		assert_has(tray, words)
	await _press(_tray_row("Mage"))
	assert_eq(_gear().toward["tobin"], "Mage")
	assert_eq(Gear.load_or_start(SAVE_PATH).toward["tobin"], "Mage")
	assert_eq(toward.text, "Mage · now Ranger")
	await _press(_tray_row("Ranger"))
	assert_eq(toward.text, "Ranger")
	# His Potential's row sets him back to it.
	await _press(_tray_row("Rogue"))
	assert_false(_gear().toward.has("tobin"))
	assert_eq(toward.text, "Rogue · now Ranger")



func test_a_slot_is_pinned_from_its_tray_shows_a_pin_mark_and_unpins_the_same_way() -> void:
	var main := _new_game()
	main.call("_open_adventurer", "tobin", main.get_node("Body/Roster"))
	await wait_process_frames(2)
	var pin := _adventurer().get_node("Box/Scroll/Content/Tray/Rows/Line/Pin") as Button
	assert_null(_slot_button(0).get_node_or_null("PinMark"))
	await _press(_slot_button(0))
	assert_true(pin.is_visible_in_tree())
	assert_eq(pin.text, "Pin")
	await _press(pin)
	assert_true(_gear().pinned("tobin", "weapon"))
	assert_true(Gear.load_or_start(SAVE_PATH).pinned("tobin", "weapon"))
	assert_eq(pin.text, "Unpin")
	assert_not_null(_slot_button(0).get_node_or_null("PinMark"))
	assert_null(_slot_button(1).get_node_or_null("PinMark"))
	await _press(pin)
	assert_false(_gear().pinned("tobin", "weapon"))
	assert_eq(pin.text, "Pin")
	assert_null(_slot_button(0).get_node_or_null("PinMark"))
	# The party tray has no Pin.
	await _press(_adventurer().get_node("Box/Scroll/Content/Card/Header/Row/Words/PartyLine/Change") as Button)
	assert_false(pin.is_visible_in_tree())
