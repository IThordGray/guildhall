extends GutTest

## The tabs Desk | Hall | Work | People, the game opening on the Desk, and the Desk's Needs you, as
## main.tscn runs them.

const MainScript: GDScript = preload("res://main.gd")
const SAVE_PATH: String = "user://test_desk_screen_save.cfg"
const NOTHING: String = "Nothing needs a decision."

## The screens are put on a layer above GUT's own output window.
var _layer: CanvasLayer
## The game, while a test runs it.
var _main: Control = null
## The window's size and design size before the test, which a test that turns the window puts back.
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


# The game as main.tscn runs it, saved at SAVE_PATH, started from `choice` on the start screen:
# "NewGame" or "Continue".
func _start(choice: String = "NewGame") -> Control:
	MainScript.set("save_path", SAVE_PATH)
	if choice == "NewGame":
		DirAccess.remove_absolute(SAVE_PATH)
	_main = (load("res://main.tscn") as PackedScene).instantiate() as Control
	_layer.add_child(_main)
	(_main.get_node("Start/Menu/Choices/" + choice) as Button).pressed.emit()
	await wait_process_frames(2)
	return _main


func _tick() -> void:
	(_main.get_node("Tick") as Timer).timeout.emit()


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


func _node(path: String) -> Control:
	return _main.get_node(path) as Control


func _tab(tab: String) -> void:
	await _tap_on(_node("TabBar/Tabs/" + tab))


# Turns the window wider than tall when `landscape`, else taller than wide.
func _turn(landscape: bool) -> void:
	get_window().size = Vector2i(1920, 1080) if landscape else Vector2i(1080, 1920)
	await wait_process_frames(2)
	assert_eq(_main.get("_landscape"), landscape)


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


func _desk() -> Control:
	return _node("Body/Desk")


# Each Needs you row on the Desk as the words it shows.
func _rows() -> Array:
	var rows := []
	for row: Node in _desk().get_node("Scroll/Box/NeedsYou").get_children():
		rows.append(_shown_texts(row))
	return rows


func _row(index: int) -> Control:
	return _desk().get_node("Scroll/Box/NeedsYou").get_child(index) as Control


func _badge() -> Label:
	return _node("TabBar/Tabs/Desk/Badge") as Label


func _dispatch() -> Dispatch:
	return _main.get("_dispatch") as Dispatch


# Bram and Tobin, a new game's pair, each at level 3 with 5 rank-E successes: both can be promoted.
func _promotable() -> void:
	var adventurers := _dispatch().adventurers
	for adventurer: String in ["bram", "tobin"]:
		adventurers.levels[adventurer] = 3
		adventurers.successes[adventurer] = {"E": 5}


# A new game's guild with every room in use, two parties, The sealed gate done and 150 gold, so only
# `reputation` stands between it and rank E (15).
func _nearly_rank_e(reputation: int) -> void:
	var hall := _main.get("_hall") as Hall
	var now: int = _main.call("_now")
	var rooms := {"side_left": "bunk_room", "back_left": "common_room"}
	for slot: String in rooms:
		hall.restored.append(slot)
		hall.converted[slot] = {"type": rooms[slot], "done_at": now - 5}
	var dispatch := _dispatch()
	assert_true(dispatch.adventurers.parties.move("tobin", Parties.NEW_PARTY, dispatch))
	dispatch.story_done.append("sealed_gate")
	dispatch.reputation = reputation
	(_main.get("_gold") as Gold).amount = 150
	_tick()


# --- Tabs ---


func test_the_tabs_are_desk_hall_work_and_people_in_that_order_each_with_an_icon_along_the_bottom_bar_in_portrait_and_down_the_rail_in_landscape() -> void:
	await _start()
	for gone: String in ["Quests", "Roster", "Labyrinth"]:
		assert_false(_main.has_node("TabBar/Tabs/" + gone), gone)
	for landscape: bool in [false, true]:
		await _turn(landscape)
		var tabs: Array[Button] = []
		for part: Node in _node("TabBar/Tabs").get_children():
			if part is Button and (part as Button).theme_type_variation == &"Tab" and (part as Button).visible:
				tabs.append(part as Button)
		var names: Array[String] = []
		for tab: Button in tabs:
			names.append(tab.text)
			assert_not_null(tab.icon, tab.text)
		assert_eq(names, ["Desk", "Hall", "Work", "People"] as Array[String], str(landscape))
		# Along the bar left to right in portrait, down the rail in landscape.
		for i: int in range(1, tabs.size()):
			var before := tabs[i - 1].get_global_rect()
			var after := tabs[i].get_global_rect()
			if landscape:
				assert_gt(after.position.y, before.position.y, tabs[i].text)
				assert_almost_eq(after.position.x, before.position.x, 1.0, tabs[i].text)
			else:
				assert_gt(after.position.x, before.position.x, tabs[i].text)
				assert_almost_eq(after.position.y, before.position.y, 1.0, tabs[i].text)


func test_people_is_the_roster_and_work_is_the_board_until_the_labyrinth_opens() -> void:
	await _start()
	await _tab("People")
	assert_true(_node("Body/Roster").visible)
	assert_false(_desk().visible)
	await _tab("Work")
	assert_true(_node("Body/QuestBoard").visible)
	assert_false(_node("Body/Roster").visible)
	assert_false(_node("Body/QuestBoard/Scroll/Box/Switch").is_visible_in_tree())
	assert_false(_node("Body/Labyrinth").visible)


# --- Opening on the Desk ---


func test_the_game_opens_on_the_desk_after_new_game_and_after_continue() -> void:
	for choice: String in ["NewGame", "Continue"]:
		await _start(choice)
		assert_true(_desk().is_visible_in_tree(), choice)
		assert_true((_node("TabBar/Tabs/Desk") as Button).button_pressed, choice)
		for hidden: String in ["HallView", "QuestBoard", "Labyrinth", "Roster", "PartyPicker"]:
			assert_false(_node("Body/" + hidden).visible, choice + " " + hidden)
		# The other tabs still open their screens, and the Desk tab comes back to it.
		await _tab("Hall")
		assert_true(_node("Body/HallView").visible, choice)
		assert_false(_desk().visible, choice)
		await _tab("Desk")
		assert_true(_desk().visible, choice)
		assert_false(_node("Body/HallView").visible, choice)
		_main.free()
		_main = null


# --- Needs you ---


func test_with_nothing_to_decide_the_desk_says_so_in_one_line_and_its_tab_shows_no_badge() -> void:
	await _start()
	assert_eq(_shown_texts(_desk()), ["Desk", NOTHING] as Array[String])
	assert_false(_badge().visible)
	# A decision to make takes the line's place.
	_dispatch().fallen.append({"name": "Maren", "quest": "elite_1", "at": 0})
	_tick()
	assert_does_not_have(_shown_texts(_desk()), NOTHING)
	assert_true(_badge().visible)


func test_the_desk_tab_counts_the_needs_you_rows_of_every_kind_in_its_badge_and_the_work_tab_counts_nothing() -> void:
	await _start()
	assert_null(_main.get_node_or_null("TabBar/Tabs/Work/Badge"))
	var count := _desk().get_node("Scroll/Box/NeedsYouHeader/Count") as Label
	# A goal done, two who can be promoted (one row), and two deaths not yet seen.
	_dispatch().tries["rats"] = 1
	_promotable()
	_dispatch().fallen.append({"name": "Maren", "quest": "elite_1", "at": 0})
	_dispatch().fallen.append({"name": "Ilse", "quest": "elite_2", "at": 0})
	_tick()
	await wait_process_frames(2)
	assert_eq(_rows().size(), 4)
	assert_eq(_rows()[0], ["Claim: Send a party on a quest", "10g", "Claim"])
	assert_eq(_rows()[1], ["2 can be promoted", "Bram, Tobin", "Promote all"])
	assert_eq(_rows()[2], ["M", "Maren fell", "The sealed vault of The Galleries", "OK"])
	assert_eq(_rows()[3], ["I", "Ilse fell", "The flooded crypt of The Drowned Stair", "OK"])
	assert_true(_badge().visible)
	assert_eq(_badge().text, "4")
	assert_eq(count.text, "4")
	# Each decision made takes one off.
	await _tap_on(_row(2))
	assert_eq(_badge().text, "3")
	await _tap_on(_row(0))
	assert_eq(_badge().text, "2")
	assert_eq(count.text, "2")


func test_a_claim_row_claims_its_done_goal_from_the_desk_as_the_ledgers_goals_card_does_which_still_offers_it() -> void:
	await _start()
	var gold := _main.get("_gold") as Gold
	var goals := _main.get("_goals") as Goals
	_dispatch().tries["rats"] = 1
	_tick()
	await wait_process_frames(2)
	assert_eq(_rows(), [["Claim: Send a party on a quest", "10g", "Claim"]])
	# The Ledger's Goals card offers the same claim.
	var card := _node("Body/Ledger").find_child("Goals", true, false)
	await _open_ledger()
	assert_has(_shown_texts(card), "Claim +10g")
	await _tab("Desk")
	var before := gold.amount
	await _tap_on(_row(0))
	assert_eq(gold.amount, before + 10)
	assert_eq(goals.claimed, PackedStringArray(["first_quest"]))
	assert_eq(_rows(), [])
	assert_true(_desk().visible)
	assert_false(_badge().visible)
	await _open_ledger()
	assert_does_not_have(_shown_texts(card), "Claim +10g")


# The Hall tab, then the Ledger from a tap on the Hall's goal strip.
func _open_ledger() -> void:
	await _tab("Hall")
	await _tap_on(_node("Body/HallView/Scroll/Box/Top/GoalStrip"))
	assert_true(_node("Body/Ledger").visible)


func test_the_promotion_row_opens_the_first_who_can_be_promoted_and_back_returns_to_the_desk() -> void:
	await _start()
	_promotable()
	_tick()
	await wait_process_frames(2)
	var adventurer := _node("Body/Adventurer")
	# A tap on the row away from Promote all.
	var row := _row(0).get_global_rect()
	_tap(Vector2(row.position.x + row.size.x * 0.3, row.get_center().y))
	await wait_process_frames(2)
	assert_true(adventurer.visible)
	assert_false(_desk().visible)
	assert_eq((adventurer.get_node("Box/Scroll/Content/Card/Header/Row/Words/NameLine/Name") as Label).text, "Bram")
	# Nobody was promoted by opening them.
	assert_eq(_dispatch().adventurers.roster["bram"]["rank"], "F")
	await _tap_on(adventurer.get_node("Box/Back") as Control)
	assert_false(adventurer.visible)
	assert_true(_desk().visible)
	assert_true((_node("TabBar/Tabs/Desk") as Button).button_pressed)


func test_promote_all_promotes_each_who_can_be_with_the_gains_promote_gives_and_the_row_goes() -> void:
	await _start()
	var adventurers := _dispatch().adventurers
	_promotable()
	_tick()
	await wait_process_frames(2)
	var expected := {}
	for adventurer: String in ["bram", "tobin"]:
		var stats: Dictionary = adventurers.stats[adventurer].duplicate()
		for stat: String in adventurers.promotion_stats(adventurer):
			stats[stat] += 1
		expected[adventurer] = stats
	await _tap_on(_row(0).find_children("*", "Button", true, false).filter(func(button: Node) -> bool: return (button as Button).text == "Promote all")[0] as Control)
	for adventurer: String in ["bram", "tobin"]:
		assert_eq(adventurers.roster[adventurer]["rank"], "E", adventurer)
		assert_eq(adventurers.stats[adventurer], expected[adventurer], adventurer)
		assert_eq(adventurers.history[adventurer].back()["rank"], "E", adventurer)
	assert_eq(_rows(), [])
	assert_true(_desk().visible)
	assert_false(_node("Body/Adventurer").visible)
	# Saved as a promotion by hand is.
	var saved := Dispatch.load_or_start(SAVE_PATH, _main.call("_now"))
	assert_eq(saved.adventurers.roster["bram"]["rank"], "E")
	assert_eq(saved.adventurers.roster["tobin"]["rank"], "E")


func test_the_rank_up_row_shows_only_once_the_guild_can_rank_up_and_opens_the_reception_whose_back_returns_to_the_desk() -> void:
	await _start()
	var reception := _node("Body/Reception")
	_nearly_rank_e(14)
	assert_eq(_rows(), [])
	_dispatch().reputation = 15
	_tick()
	await wait_process_frames(2)
	assert_eq(_rows(), [["Rank up ready", "To rank E · 150g", "Reception ›"]])
	await _tap_on(_row(0))
	assert_true(reception.visible)
	assert_false(_desk().visible)
	# Opening it ranked nothing up.
	assert_eq((_main.get("_hall") as Hall).rank, "F")
	await _tap_on(reception.get_node("Box/Buttons/Back") as Control)
	assert_false(reception.visible)
	assert_true(_desk().visible)
	# From the Hall, the Reception's Back still returns to the Hall.
	await _tab("Hall")
	var hall_view := _node("Body/HallView") as HallView
	_tap(hall_view.room_center("reception"))
	await wait_process_frames(2)
	assert_true(reception.visible)
	await _tap_on(reception.get_node("Box/Buttons/Back") as Control)
	assert_true(hall_view.visible)
	assert_false(_desk().visible)


# --- Every way to a screen ---


func test_from_people_hall_and_work_the_adventurer_the_armory_and_the_picker_still_open_and_back_returns() -> void:
	await _start()
	var roster := _node("Body/Roster")
	var adventurer := _node("Body/Adventurer")
	await _tab("People")
	# The first party's card: its header, then a row per member.
	await _tap_on(roster.get_node("Scroll/Box/Parties").get_child(0).get_child(1) as Control)
	assert_true(adventurer.visible)
	await _tap_on(adventurer.get_node("Box/Back") as Control)
	assert_true(roster.visible)
	assert_false(adventurer.visible)
	await _tab("Hall")
	var hall_view := _node("Body/HallView")
	await _tap_on(hall_view.get_node("Scroll/Box/Top/Header/Armory") as Control)
	var armory := _node("Body/Armory")
	assert_true(armory.visible)
	await _tap_on(armory.get_node("Box/Buttons/Back") as Control)
	assert_true(hall_view.visible)
	await _tab("Work")
	var board := _node("Body/QuestBoard")
	var picker := _node("Body/PartyPicker") as PartyPicker
	var quests := board.get_node("Scroll/Box/List").get_children().filter(func(row: Node) -> bool: return (row as Control).visible)
	assert_gt(quests.size(), 0)
	await _tap_on(quests[0] as Control)
	assert_true(picker.visible)
	assert_false(board.visible)
	await _tap_on(picker.get_node("Root/Buttons/Cancel") as Control)
	assert_false(picker.visible)
	assert_true(board.visible)


func test_in_landscape_the_party_picker_docks_beside_the_board_and_beside_the_labyrinth() -> void:
	await _start()
	(_main.get("_goals") as Goals).unlocked.append(Labyrinth.UNLOCK)
	_tick()
	await _turn(true)
	await _tab("Work")
	var board := _node("Body/QuestBoard")
	var labyrinth := _node("Body/Labyrinth")
	var picker := _node("Body/PartyPicker") as PartyPicker
	var prompt := picker.get_node("Prompt") as Label
	assert_true(board.visible)
	assert_true(picker.visible)
	assert_true(prompt.visible)
	assert_eq(prompt.text, "Pick a quest")
	assert_gt(picker.get_global_rect().position.x, board.get_global_rect().end.x)
	await _tap_on(board.get_node("Scroll/Box/Switch/Row/Labyrinth") as Control)
	assert_true(labyrinth.visible)
	assert_false(board.visible)
	assert_true(picker.visible)
	assert_eq(prompt.text, "Pick a floor")
	assert_gt(picker.get_global_rect().position.x, labyrinth.get_global_rect().end.x)
	# A floor picked shows beside the labyrinth, which stays.
	await _tap_on(labyrinth.get_node("Scroll/Box/Floors").get_child(0) as Control)
	assert_true(picker.has_quest())
	assert_false(prompt.visible)
	assert_true(labyrinth.visible)
	assert_eq(_shown_texts(picker.get_node("Root/Quest"))[0], "The Galleries")
	# Back to the board: the floor is dropped and the picker asks for a quest again.
	await _tap_on(labyrinth.get_node("Scroll/Box/Switch/Row/Board") as Control)
	assert_true(board.visible)
	assert_false(labyrinth.visible)
	assert_false(picker.has_quest())
	assert_eq(prompt.text, "Pick a quest")


func test_the_halls_goal_strip_opens_the_ledger_whose_back_returns_to_the_hall_and_a_tab_hides_it() -> void:
	await _start()
	var hall_view := _node("Body/HallView")
	var ledger := _node("Body/Ledger")
	await _open_ledger()
	assert_false(hall_view.visible)
	await _tap_on(ledger.get_node("Box/Back") as Control)
	assert_false(ledger.visible)
	assert_true(hall_view.visible)
	await _open_ledger()
	await _tab("Work")
	assert_false(ledger.visible)
	assert_true(_node("Body/QuestBoard").visible)
	await _tab("Hall")
	assert_false(ledger.visible)
	assert_true(hall_view.visible)


func test_claiming_in_the_ledger_pays_the_goal_and_its_gold_rises_from_claim_to_the_counter() -> void:
	await _start()
	var gold := _main.get("_gold") as Gold
	_dispatch().tries["rats"] = 1
	_tick()
	await _open_ledger()
	var card := _node("Body/Ledger").find_child("Goals", true, false)
	var claim := card.find_children("*", "Button", true, false).filter(func(button: Node) -> bool: return (button as Button).text == "Claim +10g")[0] as Control
	var before := gold.amount
	await _tap_on(claim)
	assert_eq(gold.amount, before + 10)
	assert_eq((_main.get("_goals") as Goals).claimed, PackedStringArray(["first_quest"]))
	var rising := _main.get_children().filter(func(part: Node) -> bool: return part is Label and (part as Label).text == "+10")
	assert_eq(rising.size(), 1)
	assert_does_not_have(_shown_texts(card), "Claim +10g")
	assert_has(_shown_texts(card), "Restore a room")
