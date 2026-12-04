extends GutTest

## The Armory as main.tscn runs it: opened from the Hall, Sell all, and the Storeroom's rules on it.

const MainScript: GDScript = preload("res://main.gd")
const SAVE_PATH: String = "user://test_armory_screen_save.cfg"
## Where the tests build the Storeroom.
const SLOT: String = "side_left"

## The screens are put on a layer above GUT's own output window.
var _layer: CanvasLayer
## The game, while a test runs it.
var _main: Control = null


func before_each() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 128
	add_child_autofree(_layer)


func after_each() -> void:
	# Gone before the save path is the player's again, so no tick of it can save there.
	if _main != null:
		_main.free()
		_main = null
	MainScript.set("save_path", "user://save.cfg")
	DirAccess.remove_absolute(SAVE_PATH)


# The game as main.tscn runs it, on a new game saved at SAVE_PATH, on the Hall tab.
func _new_game() -> Control:
	MainScript.set("save_path", SAVE_PATH)
	DirAccess.remove_absolute(SAVE_PATH)
	_main = (load("res://main.tscn") as PackedScene).instantiate() as Control
	_layer.add_child(_main)
	(_main.get_node("Start/Menu/Choices/NewGame") as Button).pressed.emit()
	var hall_tab := _main.get_node("TabBar/Tabs/Hall") as Button
	hall_tab.button_pressed = true
	hall_tab.button_group.pressed.emit(hall_tab)
	_tick()
	await wait_process_frames(2)
	return _main


# A new game whose hall has a finished Storeroom in SLOT, on the Hall tab.
func _with_storeroom() -> Control:
	var main: Control = await _new_game()
	var hall := main.get("_hall") as Hall
	hall.restored.append(SLOT)
	hall.converted[SLOT] = {"type": "storeroom", "done_at": (main.call("_now") as int) - 5}
	_tick()
	await wait_process_frames(2)
	return main


func _tick() -> void:
	(_main.get_node("Tick") as Timer).timeout.emit()


func _tap_on(control: Control) -> void:
	await _tap_at(control.get_global_rect().get_center())


func _tap_at(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.pressed = pressed
		click.position = at
		click.global_position = at
		Input.parse_input_event(click.xformed_by(get_viewport().get_final_transform()))
		Input.flush_buffered_events()
	await wait_process_frames(2)


func _armory() -> Armory:
	return _main.get_node("Body/Armory") as Armory


func _hall_view() -> HallView:
	return _main.get_node("Body/HallView") as HallView


func _header_button() -> Button:
	return _hall_view().get_node("Scroll/Box/Top/Header/Armory") as Button


func _sheet() -> Control:
	return _main.get_node("ConfirmSheet") as Control


func _gear() -> Gear:
	return (_main.get("_dispatch") as Dispatch).adventurers.gear


func _storeroom_section() -> Control:
	return _armory().get_node("Box/Scroll/Lists/Storeroom") as Control


func test_the_halls_armory_button_shows_from_a_new_game_opens_the_armory_and_back_returns_to_the_hall() -> void:
	await _new_game()
	assert_true(_header_button().is_visible_in_tree())
	await _tap_on(_header_button())
	assert_true(_armory().visible)
	assert_false(_hall_view().visible)
	await _tap_on(_armory().get_node("Box/Buttons/Back") as Control)
	assert_false(_armory().visible)
	assert_true(_hall_view().visible)


func test_tapping_a_finished_storeroom_opens_the_armory_with_its_storeroom_section_and_back_returns_to_the_hall() -> void:
	await _with_storeroom()
	await _tap_at(_hall_view().room_center(SLOT))
	assert_true(_armory().visible)
	assert_true(_storeroom_section().is_visible_in_tree())
	await _tap_on(_armory().get_node("Box/Buttons/Back") as Control)
	assert_true(_hall_view().visible)


func test_without_a_finished_storeroom_the_armory_has_no_storeroom_section_and_once_one_is_finished_it_does() -> void:
	var main: Control = await _new_game()
	await _tap_on(_header_button())
	# The stash and Outfit on return are there.
	assert_true((_armory().get_node("Box/Scroll/Lists/Stash") as Control).is_visible_in_tree())
	assert_true((_armory().get_node("Box/Scroll/Lists/OnReturn") as Control).is_visible_in_tree())
	assert_false(_storeroom_section().is_visible_in_tree())
	var hall := main.get("_hall") as Hall
	hall.restored.append(SLOT)
	hall.converted[SLOT] = {"type": "storeroom", "done_at": main.call("_now") as int}
	_tick()
	assert_true(_storeroom_section().is_visible_in_tree())
	assert_eq((_storeroom_section().get_node("Room/Row/Line/Words/Tier") as Label).text, "Tier 1")


func test_sell_all_shows_only_with_an_item_in_the_stash_and_confirms_the_count_and_gold_before_selling_it_all() -> void:
	var main: Control = await _new_game()
	var dispatch := main.get("_dispatch") as Dispatch
	var gold := main.get("_gold") as Gold
	var sell_all := _armory().get_node("Box/Header/SellAll") as Button
	_gear().stash = PackedStringArray()
	await _tap_on(_header_button())
	assert_true((_armory().get_node("Box/Header/Stash") as Control).is_visible_in_tree())
	assert_false(sell_all.is_visible_in_tree())
	# Standard 3 + 3, Fine 15, Legendary 60.
	_gear().stash = PackedStringArray(["iron_cap", "sash", "goblin_shield", "chapel_plate"])
	_tick()
	assert_true(sell_all.is_visible_in_tree())
	assert_eq((_armory().get_node("Box/Header/Stash") as Label).text, "4 / 6")
	var worn := _gear().worn.duplicate(true)
	var held := gold.amount
	await _tap_on(sell_all)
	assert_true(_sheet().visible)
	assert_eq((_sheet().get_node("Sheet/Box/Title") as Label).text, "Sell 4 items · 81g")
	# Cancel sells nothing.
	await _tap_on(_sheet().get_node("Sheet/Box/Buttons/Cancel") as Control)
	assert_false(_sheet().visible)
	assert_eq(_gear().stash.size(), 4)
	await _tap_on(sell_all)
	await _tap_on(_sheet().get_node("Sheet/Box/Buttons/Action") as Control)
	assert_false(_sheet().visible)
	assert_eq(_gear().stash, PackedStringArray())
	assert_eq(gold.amount, held + 81)
	# The player's own sale, not news: what the rules sold is unchanged.
	assert_eq([dispatch.sold_items, dispatch.sold_gold], [0, 0])
	assert_eq(_gear().worn, worn)
	assert_false(sell_all.is_visible_in_tree())


# The segment of `rule`'s, a quality or "upgrades", at `index`: 0 Keep or Off, 1 Sell or On.
func _segment(rule: String, index: int) -> Button:
	return _armory()._segments[rule][index] as Button


func _caption(rule: String) -> String:
	return _armory()._captions[rule].text


func test_the_rules_say_in_plain_words_what_they_do_and_copies_steps_from_1_to_9_saved_with_no_confirm_card() -> void:
	var main: Control = await _with_storeroom()
	var storeroom := main.get("_storeroom") as Storeroom
	await _tap_on(_header_button())
	assert_eq((_storeroom_section().get_node("RulesSection") as Label).text, "WHEN LOOT COMES HOME")
	for quality: String in ["Standard", "Fine", "Legendary"]:
		assert_true(_segment(quality, 0).button_pressed, quality)
		assert_eq(_caption(quality), "Kept as it arrives", quality)
	# Pressed rather than tapped: the rules may lie below the fold.
	_segment("Legendary", 1).button_pressed = true
	await wait_process_frames(1)
	assert_eq(storeroom.selling, PackedStringArray(["Legendary"]))
	assert_eq(_caption("Legendary"), "Sold as it arrives")
	assert_eq(_caption("Fine"), "Kept as it arrives")
	assert_eq(_caption("upgrades"), "An item better than what someone wears is kept, whatever its quality")
	var fewer := _armory()._fewer
	var more := _armory()._more
	assert_eq(_armory()._copies.text, "2")
	assert_eq(_caption("copies"), "A third copy of the same item sells")
	fewer.pressed.emit()
	assert_eq(storeroom.copies, 1)
	assert_eq(_caption("copies"), "A second copy of the same item sells")
	assert_true(fewer.disabled)
	fewer.pressed.emit()
	assert_eq(storeroom.copies, 1)
	for i: int in 9:
		more.pressed.emit()
	assert_eq(storeroom.copies, 9)
	assert_eq(_armory()._copies.text, "9")
	assert_eq(_caption("copies"), "A tenth copy of the same item sells")
	assert_true(more.disabled)
	assert_false(fewer.disabled)
	assert_false(_sheet().visible)
	var saved := Storeroom.load_or_start(SAVE_PATH)
	assert_eq(saved.copies, 9)
	assert_eq(saved.selling, PackedStringArray(["Legendary"]))
