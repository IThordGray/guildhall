extends GutTest

const MainScript: GDScript = preload("res://main.gd")
const SAVE_PATH: String = "user://test_storeroom_screen_save.cfg"
## Where the tests build the Storeroom.
const SLOT: String = "side_left"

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


# The game as main.tscn runs it, on a new game saved at SAVE_PATH, its clock 10 seconds ahead, on
# the Hall tab.
func _new_game() -> Control:
	MainScript.set("save_path", SAVE_PATH)
	DirAccess.remove_absolute(SAVE_PATH)
	_main = (load("res://main.tscn") as PackedScene).instantiate() as Control
	_layer.add_child(_main)
	(_main.get_node("Start/Menu/Choices/NewGame") as Button).pressed.emit()
	# The game opens on the Desk: the Hall tab, as a tap on it presses it.
	var hall_tab := _main.get_node("TabBar/Tabs/Hall") as Button
	hall_tab.button_pressed = true
	hall_tab.button_group.pressed.emit(hall_tab)
	_at(_now() + 10)
	return _main


# A new game whose hall has a finished Storeroom in SLOT, on the Hall tab.
func _with_storeroom() -> Control:
	var main := _new_game()
	var hall := main.get("_hall") as Hall
	hall.restored.append(SLOT)
	hall.converted[SLOT] = {"type": "storeroom", "done_at": _now() - 5}
	_tick()
	await wait_process_frames(2)
	return main


func _tick() -> void:
	(_main.get_node("Tick") as Timer).timeout.emit()


# Sets the game's clock to `at` and ticks.
func _at(at: int) -> void:
	_main.set("_clock", GameClock.new(at - Time.get_unix_time_from_system()))
	_tick()


func _now() -> int:
	return _main.call("_now")


func _tap(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.pressed = pressed
		click.position = at
		click.global_position = at
		Input.parse_input_event(click.xformed_by(get_viewport().get_final_transform()))
		Input.flush_buffered_events()


func _tap_on(control: Control) -> void:
	_tap(control.get_global_rect().get_center())
	await wait_process_frames(2)


func _tap_room() -> void:
	_tap((_main.get_node("Body/HallView") as HallView).room_center(SLOT))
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


# The Armory, whose Storeroom section these tests cover.
func _screen() -> Armory:
	return _main.get_node("Body/Armory") as Armory


func _sheet() -> Control:
	return _main.get_node("ConfirmSheet") as Control


# The segment of `rule`'s, a quality or "upgrades", at `index`: 0 Keep or Off, 1 Sell or On.
func _segment(rule: String, index: int) -> Button:
	return _screen()._segments[rule][index] as Button


func test_tapping_a_finished_storeroom_opens_its_screen_full_screen_and_back_returns_to_the_hall() -> void:
	var main := await _with_storeroom()
	var hall_view := main.get_node("Body/HallView") as HallView
	await _tap_room()
	assert_true(_screen().visible)
	assert_false(hall_view.visible)
	assert_false(_sheet().visible)
	await _tap_on(_screen().get_node("Box/Buttons/Back") as Control)
	assert_false(_screen().visible)
	assert_true(hall_view.visible)


func test_the_storeroom_shows_its_upgrade_icon_exactly_when_its_rank_allows_the_next_tier_and_a_tap_still_opens_its_screen() -> void:
	var main := await _with_storeroom()
	var hall := main.get("_hall") as Hall
	var room: Control = (main.get_node("Body/HallView") as HallView)._rooms[SLOT]
	assert_eq(room.title.text, "Storeroom")
	assert_false(room.icon.visible)
	hall.rank = "E"
	_tick()
	assert_true(room.icon.visible)
	await _tap_room()
	assert_true(_screen().visible)
	assert_false(_sheet().visible)


func test_the_screen_shows_the_stash_count_and_the_tier() -> void:
	var main := await _with_storeroom()
	var gear := (main.get("_dispatch") as Dispatch).adventurers.gear
	gear.stash = PackedStringArray(["iron_cap", "sash", "belt"])
	await _tap_room()
	var shown := _shown_texts(_screen())
	# The Reception's 6 and the Storeroom's 6 at tier 1.
	assert_has(shown, "3 / 12")
	assert_has(shown, "Tier 1")


func test_the_screen_offers_upgrade_only_when_the_room_can_be_upgraded_through_the_halls_confirm_card() -> void:
	var main := await _with_storeroom()
	var hall := main.get("_hall") as Hall
	(main.get("_gold") as Gold).amount = 500
	await _tap_room()
	var upgrade := _screen().get_node("Box/Scroll/Lists/Storeroom/Room/Row/Line/Upgrade") as Button
	assert_true((_screen().get_node("Box/Buttons/Back") as Control).is_visible_in_tree())
	# Rank F allows no tier 2.
	assert_false(upgrade.is_visible_in_tree())
	hall.rank = "E"
	_tick()
	assert_true(upgrade.is_visible_in_tree())
	await _tap_on(upgrade)
	assert_true(_sheet().visible)
	assert_eq((_sheet().get_node("Sheet/Box/Title") as Label).text, "Upgrade Storeroom")
	assert_eq((_sheet().get_node("Sheet/Box/Price/Cost") as Label).text, "90g")
	await _tap_on(_sheet().get_node("Sheet/Box/Buttons/Action") as Control)
	assert_false(_sheet().visible)
	assert_eq(hall.building, SLOT)
	# Being upgraded, then at tier 2, which rank E allows no further.
	assert_false(upgrade.is_visible_in_tree())
	_at(_now() + 5)
	assert_has(_shown_texts(_screen()), "Tier 2")
	assert_has(_shown_texts(_screen()), "0 / 18")
	assert_false(upgrade.is_visible_in_tree())
	hall.rank = "D"
	_tick()
	assert_true(upgrade.is_visible_in_tree())


func test_rule_changes_on_the_screen_apply_at_once_with_no_confirm_card_and_are_saved() -> void:
	var main := await _with_storeroom()
	var storeroom := main.get("_storeroom") as Storeroom
	await _tap_room()
	# As the defaults have them.
	for quality: String in Storeroom.RULED:
		assert_true(_segment(quality, 0).button_pressed, quality)
		assert_false(_segment(quality, 1).button_pressed, quality)
	assert_true(_segment("upgrades", 1).button_pressed)
	await _tap_on(_segment("Fine", 1))
	await _tap_on(_segment("upgrades", 0))
	assert_false(_sheet().visible)
	assert_eq(storeroom.selling, PackedStringArray(["Fine"]))
	assert_false(storeroom.keep_upgrades)
	assert_true(_segment("Fine", 1).button_pressed)
	assert_false(_segment("Fine", 0).button_pressed)
	var saved := Storeroom.load_or_start(SAVE_PATH)
	assert_eq(saved.selling, PackedStringArray(["Fine"]))
	assert_false(saved.keep_upgrades)
	# And back.
	await _tap_on(_segment("Fine", 0))
	await _tap_on(_segment("upgrades", 1))
	assert_eq(Storeroom.load_or_start(SAVE_PATH).selling, PackedStringArray())
	assert_true(Storeroom.load_or_start(SAVE_PATH).keep_upgrades)


# A seed with which `party` of `dispatch` on Rats in the cellar brings a Standard item.
func _standard_seed(dispatch: Dispatch, party: PackedStringArray) -> int:
	var luck := dispatch.party_stat(party, "luck")
	for roll_seed: int in 100_000:
		var item := Gear.loot(roll_seed, "F", luck)
		if not item.is_empty() and Gear.ITEMS[item]["quality"] == "Standard":
			return roll_seed
	fail_test("no seed found")
	return -1


func test_with_no_finished_storeroom_the_rules_do_not_apply_and_once_one_is_finished_they_do() -> void:
	var main := _new_game()
	var dispatch := main.get("_dispatch") as Dispatch
	var hall := main.get("_hall") as Hall
	var storeroom := main.get("_storeroom") as Storeroom
	storeroom.set_selling("Standard", true)
	storeroom.keep_upgrades = false
	var party: PackedStringArray = dispatch.adventurers.parties.parties[0]["members"]
	var roll_seed := _standard_seed(dispatch, party)
	var stash := dispatch.adventurers.gear.stash.duplicate()
	assert_true(dispatch.send("rats", party, roll_seed, _now()))
	_at(_now() + 5)
	assert_eq(dispatch.adventurers.gear.stash.size(), stash.size() + 1)
	assert_eq(dispatch.sold_items, 0)
	# A Storeroom finished, the same loot again is sold.
	hall.restored.append(SLOT)
	hall.converted[SLOT] = {"type": "storeroom", "done_at": _now()}
	_at(_now() + 1_000)
	assert_true(dispatch.send("rats", party, roll_seed, _now()))
	_at(_now() + 5)
	assert_eq(dispatch.adventurers.gear.stash.size(), stash.size() + 1)
	assert_eq([dispatch.sold_items, dispatch.sold_gold], [1, 3])


func test_the_sold_line_counts_what_was_sold_since_the_screen_was_last_opened_is_saved_and_hidden_at_0() -> void:
	var main := await _with_storeroom()
	var dispatch := main.get("_dispatch") as Dispatch
	var storeroom := main.get("_storeroom") as Storeroom
	var sold := _screen().get_node("Box/Scroll/Lists/Storeroom/Room/Row/Line/Words/Sold") as Label
	var back := _screen().get_node("Box/Buttons/Back") as Control
	await _tap_room()
	assert_true(_screen().visible)
	assert_false(sold.is_visible_in_tree())
	await _tap_on(back)
	# A Standard pointed hat and a Fine night cloak sold by the rules while away from the screen.
	storeroom.set_selling("Standard", true)
	storeroom.set_selling("Fine", true)
	storeroom.keep_upgrades = false
	dispatch.stow_loot("pointed_hat")
	dispatch.stow_loot("night_cloak")
	_tick()
	await _tap_room()
	assert_true(sold.is_visible_in_tree())
	assert_eq(sold.text, "Sold since you last looked: 2 items · 18 gold")
	# Opening it saw them, and that is saved.
	var saved := Storeroom.load_or_start(SAVE_PATH)
	assert_eq([saved.seen_items, saved.seen_gold], [2, 18])
	await _tap_on(back)
	await _tap_room()
	assert_true(_screen().visible)
	assert_false(sold.is_visible_in_tree())


func test_in_landscape_the_storeroom_is_a_centred_column_with_the_parties_out_beside_its_title() -> void:
	var main := await _with_storeroom()
	await _tap_room()
	get_window().size = Vector2i(1920, 1080)
	await wait_process_frames(2)
	assert_true(main.get("_landscape"))
	var body := (main.get_node("Body") as Control).get_global_rect()
	var column := _screen().get_global_rect()
	assert_true(_screen().visible)
	assert_almost_eq(column.size.x, MainScript.get_script_constant_map()["COLUMN_WIDTH_PX"] as float, 1.0)
	assert_almost_eq(column.get_center().x, body.get_center().x, 1.0)
	assert_true((_screen().get_node("Box/Header/Parties") as Control).is_visible_in_tree())
