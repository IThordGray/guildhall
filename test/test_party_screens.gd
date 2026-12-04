extends GutTest

const EVERYONE: PackedStringArray = ["bram", "ilse", "tobin", "maren"]

var _dispatch: Dispatch
## The screens are put on a layer above GUT's own output window, with Touch as main.tscn has it.
var _layer: CanvasLayer


func before_each() -> void:
	_dispatch = Dispatch.new(1_000)
	_dispatch.adventurers = Adventurers.new(EVERYONE)
	_layer = CanvasLayer.new()
	_layer.layer = 128
	add_child_autofree(_layer)
	_layer.add_child(Touch.new())


func _screen(path: String) -> Control:
	var screen := (load(path) as PackedScene).instantiate() as Control
	_layer.add_child(screen)
	return screen


# The text of every label and button in `node`, visible or not, in tree order.
func _texts(node: Node) -> Array[String]:
	var texts: Array[String] = []
	for part: Node in node.find_children("*", "", true, false):
		if part is Label:
			texts.append((part as Label).text)
		elif part is Button and not (part as Button).text.is_empty():
			texts.append((part as Button).text)
	return texts


# The names on each card of `roster`: its party's name, then its members', as rows show them.
func _cards(roster: Roster) -> Array:
	var cards := []
	for card: Node in roster.get_node("Scroll/Box/Parties").get_children():
		cards.append(_texts(card).filter(func(text: String) -> bool: return text.begins_with("The ") or text in ["Bram", "Ilse", "Tobin", "Maren"]))
	return cards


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


func _middle_of(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func test_the_roster_shows_a_card_per_party_named_and_ranked_over_its_members_then_the_reserves_shown_only_while_there_are_any() -> void:
	var parties := _dispatch.adventurers.parties
	var roster := _screen("res://screens/roster.tscn") as Roster
	var reserves := roster.get_node("Scroll/Box/Reserves") as Control
	var reserves_label := roster.get_node("Scroll/Box/ReservesHeader") as Control
	roster.show_dispatch(_dispatch, 1_000)
	var first: String = parties.parties[0]["name"]
	assert_eq(_cards(roster), [[first, "Bram", "Ilse", "Tobin", "Maren"]])
	assert_has(_texts(roster.get_node("Scroll/Box/Parties").get_child(0)), "F")
	assert_false(reserves.visible)
	assert_false(reserves_label.visible)
	assert_true(parties.move("ilse", Parties.NEW_PARTY, _dispatch))
	assert_true(parties.move("tobin", Parties.RESERVES, _dispatch))
	_dispatch.adventurers.roster["ilse"]["rank"] = "E"
	roster.show_dispatch(_dispatch, 1_001)
	var second: String = parties.parties[1]["name"]
	assert_eq(_cards(roster), [[first, "Bram", "Maren"], [second, "Ilse"]])
	assert_has(_texts(roster.get_node("Scroll/Box/Parties").get_child(1)), "E")
	assert_true(reserves.visible)
	assert_true(reserves_label.visible)
	assert_eq(reserves.get_child_count(), 1)
	assert_has(_texts(reserves.get_child(0)), "Tobin")
	# Back in a party, the reserves hide again.
	assert_true(parties.move("tobin", parties.party_of("ilse"), _dispatch))
	roster.show_dispatch(_dispatch, 1_002)
	assert_eq(_cards(roster), [[first, "Bram", "Maren"], [second, "Ilse", "Tobin"]])
	assert_false(reserves.visible)
	await wait_process_frames(1)


func test_the_roster_rebuilds_its_cards_only_when_someone_moves_and_shows_a_new_name_or_rank_in_the_same_card() -> void:
	var parties := _dispatch.adventurers.parties
	var roster := _screen("res://screens/roster.tscn") as Roster
	var cards := roster.get_node("Scroll/Box/Parties")
	roster.show_dispatch(_dispatch, 1_000)
	var card := cards.get_child(0)
	roster.show_dispatch(_dispatch, 1_001)
	assert_same(cards.get_child(0), card)
	# A new name and a promotion change the card's words, not the card.
	var id: String = parties.parties[0]["id"]
	parties.rename(id, "Bram's Lot")
	for adventurer: String in EVERYONE:
		_dispatch.adventurers.roster[adventurer]["rank"] = "D"
	roster.show_dispatch(_dispatch, 1_002)
	assert_same(cards.get_child(0), card)
	assert_has(_texts(card), "Bram's Lot")
	assert_has(_texts(card), "D")
	# Someone moving builds the cards again.
	assert_true(parties.move("maren", Parties.RESERVES, _dispatch))
	roster.show_dispatch(_dispatch, 1_003)
	assert_ne(cards.get_child(0), card)
	await wait_process_frames(1)


func test_a_tap_on_a_partys_name_swaps_it_for_a_field_whose_enter_asks_to_keep_what_was_typed() -> void:
	var roster := _screen("res://screens/roster.tscn") as Roster
	roster.show_dispatch(_dispatch, 1_000)
	var typed: Array = []
	roster.name_typed.connect(func(party: String, text: String) -> void: typed.append([party, text]))
	await wait_process_frames(1)
	var header := roster.get_node("Scroll/Box/Parties").get_child(0).get_child(0)
	var name_button := header.find_children("*", "Button", true, false)[0] as Button
	var field := header.find_children("*", "LineEdit", true, false)[0] as LineEdit
	assert_false(field.visible)
	_tap(_middle_of(name_button))
	assert_true(field.visible)
	assert_false(name_button.visible)
	assert_true(field.has_focus())
	assert_eq(field.text, _dispatch.adventurers.parties.parties[0]["name"])
	assert_eq(field.max_length, Parties.NAME_MOST_CHARS)
	field.text = "Bram's Lot"
	field.text_submitted.emit(field.text)
	assert_eq(typed, [[_dispatch.adventurers.parties.parties[0]["id"], "Bram's Lot"]])
	assert_false(field.visible)
	assert_true(name_button.visible)


# The Adventurer screen showing `adventurer`, in landscape when `landscape`, where the tray takes
# the left column at the top, in view.
func _sheet(adventurer: String, landscape: bool = false) -> Adventurer:
	var sheet := _screen("res://screens/adventurer.tscn") as Adventurer
	sheet.set_landscape(landscape)
	sheet.show_adventurer(adventurer, _dispatch, 0, 1_000)
	return sheet


func _change(sheet: Adventurer) -> Button:
	return sheet.get_node("Box/Scroll/Content/Card/Header/Row/Words/PartyLine/Change") as Button


func _tray(sheet: Adventurer) -> Control:
	return sheet.find_child("Tray", true, false) as Control


# The open tray's title, or "" while none is open.
func _tray_title(sheet: Adventurer) -> String:
	return (_tray(sheet).get_node("Rows/Line/Title") as Label).text if _tray(sheet).is_visible_in_tree() else ""


# The tray's rows as shown now, without the refusal over them.
func _tray_rows(sheet: Adventurer) -> Array[Control]:
	var rows: Array[Control] = []
	for row: Node in _tray(sheet).get_node("Rows/List").get_children():
		if not row.is_queued_for_deletion() and not row is Label:
			rows.append(row)
	return rows


# The tray's refusal, or "" while there is none.
func _tray_refusal(sheet: Adventurer) -> String:
	for row: Node in _tray(sheet).get_node("Rows/List").get_children():
		if not row.is_queued_for_deletion() and row is Label:
			return (row as Label).text
	return ""


# The first line of each of the tray's rows, and where the one marked as theirs is.
func _row_titles(sheet: Adventurer) -> Array[String]:
	var titles: Array[String] = []
	for row: Control in _tray_rows(sheet):
		titles.append(_texts(row)[0])
	return titles


func _marked_row(sheet: Adventurer) -> int:
	var rows := _tray_rows(sheet)
	for at: int in rows.size():
		if rows[at] is PanelContainer and (rows[at] as PanelContainer).theme_type_variation == &"TrayRowPicked":
			return at
	return -1


func test_the_sheet_names_their_party_and_change_opens_a_tray_of_every_party_then_reserve_and_new_party_theirs_marked() -> void:
	var parties := _dispatch.adventurers.parties
	assert_true(parties.move("ilse", Parties.NEW_PARTY, _dispatch))
	var sheet := _sheet("ilse")
	var line := sheet.get_node("Box/Scroll/Content/Card/Header/Row/Words/PartyLine") as Control
	await wait_process_frames(1)
	assert_true(line.visible)
	assert_eq((line.get_node("Name") as Label).text, parties.parties[1]["name"])
	assert_eq(_tray_title(sheet), "")
	_tap(_middle_of(_change(sheet)))
	assert_eq(_tray_title(sheet), "PARTY · ILSE")
	assert_eq(_row_titles(sheet), [parties.parties[0]["name"], parties.parties[1]["name"], "Reserve", "+ New party"] as Array[String])
	assert_eq(_marked_row(sheet), 1)
	# Each party's row shows its rank and its members' faces.
	assert_has(_texts(_tray_rows(sheet)[0]), "F")
	assert_eq(_tray_rows(sheet)[0].find_children("*", "TextureRect", true, false).size(), 3)
	# Change again closes it.
	_tap(_middle_of(_change(sheet)))
	assert_eq(_tray_title(sheet), "")
	# In reserve, the line says so and Reserve is marked.
	assert_true(parties.move("ilse", Parties.RESERVES, _dispatch))
	sheet.show_adventurer("ilse", _dispatch, 0, 1_000)
	assert_eq((line.get_node("Name") as Label).text, "Reserve")
	_tap(_middle_of(_change(sheet)))
	assert_eq(_row_titles(sheet), [parties.parties[0]["name"], "Reserve", "+ New party"] as Array[String])
	assert_eq(_marked_row(sheet), 1)
	# A candidate has no party.
	sheet.show_visitor(Recruits.candidate_for(0, 1_000_000, PackedStringArray()), false, "", true)
	assert_false(line.visible)
	assert_eq(_tray_title(sheet), "")
	sheet.show_adventurer("bram", _dispatch, 0, 1_000)
	assert_true(line.visible)
	await wait_process_frames(1)


func test_a_tap_on_a_party_row_asks_to_move_them_there_or_shows_why_not_in_the_tray_which_stays_open() -> void:
	var parties := _dispatch.adventurers.parties
	assert_true(parties.move("ilse", Parties.NEW_PARTY, _dispatch))
	var sheet := _sheet("ilse", true)
	var moves: Array = []
	sheet.party_pressed.connect(func(adventurer: String, to: String) -> void: moves.append([adventurer, to]))
	await wait_process_frames(1)
	_tap(_middle_of(_change(sheet)))
	await wait_process_frames(1)
	# Into Bram's party, everyone home.
	_tap(_middle_of(_tray_rows(sheet)[0]))
	assert_eq(moves, [["ilse", parties.parties[0]["id"]]])
	assert_eq(_tray_refusal(sheet), "")
	# With Bram's party out, the same tap is refused, saying why, and the tray stays open.
	assert_true(_dispatch.send("rats", PackedStringArray(["bram", "tobin", "maren"]), 1, 1_000))
	_tap(_middle_of(_tray_rows(sheet)[0]))
	assert_eq(moves.size(), 1)
	assert_eq(_tray_refusal(sheet), "Bram is out on a quest")
	assert_eq(_tray_title(sheet), "PARTY · ILSE")
	await wait_process_frames(1)
	# Reserve, not touching Bram's party, still asks; the reason goes.
	_tap(_middle_of(_tray_rows(sheet)[2]))
	assert_eq(moves, [["ilse", parties.parties[0]["id"]], ["ilse", Parties.RESERVES]])
	assert_eq(_tray_refusal(sheet), "")
	assert_eq(_tray_title(sheet), "PARTY · ILSE")
	# The row they are in asks nothing.
	await wait_process_frames(1)
	_tap(_middle_of(_tray_rows(sheet)[1]))
	assert_eq(moves.size(), 2)


func test_opening_the_party_tray_closes_a_gear_tray_and_a_gear_slot_closes_the_party_tray() -> void:
	var sheet := _sheet("ilse", true)
	await wait_process_frames(1)
	# The second slot is Armour.
	var armour := sheet.get_node("Box/Scroll/Content/GearColumn/Gear").get_child(1) as Control
	_tap(_middle_of(armour))
	assert_eq(_tray_title(sheet), "ARMOUR · ILSE")
	await wait_process_frames(1)
	_tap(_middle_of(_change(sheet)))
	assert_eq(_tray_title(sheet), "PARTY · ILSE")
	await wait_process_frames(1)
	armour = sheet.get_node("Box/Scroll/Content/GearColumn/Gear").get_child(1) as Control
	_tap(_middle_of(armour))
	assert_eq(_tray_title(sheet), "ARMOUR · ILSE")
	await wait_process_frames(1)
	_tap(_middle_of(_change(sheet)))
	_tap(_middle_of(_tray(sheet).get_node("Rows/Line/Done") as Control))
	assert_eq(_tray_title(sheet), "")


# The segment reading `text` in the order control of party row `row`.
func _segment(row: Node, text: String) -> Button:
	return row.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == text)[0]


func test_a_tap_on_a_segment_of_a_partys_order_control_gives_it_that_order_at_once_and_its_mode_shows_only_on_quests() -> void:
	var parties := _dispatch.adventurers.parties
	assert_true(parties.move("ilse", Parties.NEW_PARTY, _dispatch))
	var second := parties.party_of("ilse")
	var board := _screen("res://screens/quest_board.tscn") as QuestBoard
	board.show_board(Board.new(), _dispatch, 1_000, true, PackedStringArray(), false, true)
	var asked: Array = []
	board.order_picked.connect(func(party: String, order: String) -> void:
		asked.append([party, order])
		parties.set_order(party, order)
		board.show_board(Board.new(), _dispatch, 1_000, true, PackedStringArray(), false, true))
	board.mode_toggled.connect(func(party: String) -> void: asked.append([party]))
	await wait_process_frames(1)
	var row := board.get_node("Scroll/Box/PartyList").get_child(1)
	var rest := _segment(row, "Rest")
	var quests := _segment(row, "Quests")
	var explore := _segment(row, "Explore")
	var mode := _segment(row, "Auto · Safe")
	assert_true(rest.button_pressed)
	assert_false(mode.is_visible_in_tree())
	_tap(_middle_of(quests))
	assert_eq(asked, [[second, Parties.QUESTS]])
	assert_true(quests.button_pressed)
	assert_false(rest.button_pressed)
	assert_true(mode.is_visible_in_tree())
	await wait_process_frames(1)
	_tap(_middle_of(mode))
	assert_eq(asked, [[second, Parties.QUESTS], [second]])
	_tap(_middle_of(explore))
	assert_eq(asked, [[second, Parties.QUESTS], [second], [second, Parties.EXPLORE]])
	assert_true(explore.button_pressed)
	assert_false(quests.button_pressed)
	assert_false(mode.is_visible_in_tree())
	assert_has(_shown_texts(row), "Waiting for a floor")
	await wait_process_frames(1)
	_tap(_middle_of(rest))
	assert_eq(asked, [[second, Parties.QUESTS], [second], [second, Parties.EXPLORE], [second, Parties.REST]])
	assert_true(rest.button_pressed)
	assert_has(_shown_texts(row), "Home")
	# The first party's order was never touched.
	assert_eq(parties.order(parties.party_of("bram")), Parties.REST)
	assert_true(_segment(board.get_node("Scroll/Box/PartyList").get_child(0), "Rest").button_pressed)


func test_the_order_control_offers_only_the_orders_unlocked_hides_with_neither_and_a_party_on_an_order_locked_shows_home() -> void:
	var parties := _dispatch.adventurers.parties
	parties.set_order(parties.party_of("bram"), Parties.QUESTS)
	var board := _screen("res://screens/quest_board.tscn") as QuestBoard
	board.show_board(Board.new(), _dispatch, 1_000, false, PackedStringArray(), false, false)
	var row := board.get_node("Scroll/Box/PartyList").get_child(0) as Control
	var rest := _segment(row, "Rest")
	var quests := _segment(row, "Quests")
	var explore := _segment(row, "Explore")
	var mode := _segment(row, "Auto · Safe")
	# Neither unlocked: no control, and home, even saved on Quests.
	assert_true(row.is_visible_in_tree())
	assert_has(_shown_texts(row), "Home")
	for hidden: Button in [rest, quests, explore, mode]:
		assert_false(hidden.is_visible_in_tree(), hidden.text)
	# Explore alone: Rest and Explore, still home on Quests.
	board.show_board(Board.new(), _dispatch, 1_000, false, PackedStringArray(), false, true)
	assert_true(rest.is_visible_in_tree())
	assert_true(explore.is_visible_in_tree())
	assert_false(quests.is_visible_in_tree())
	assert_false(mode.is_visible_in_tree())
	assert_has(_shown_texts(row), "Home")
	# Quests alone: Rest and Quests, on Quests, with its mode.
	board.show_board(Board.new(), _dispatch, 1_000, true, PackedStringArray(), false, false)
	assert_true(rest.is_visible_in_tree())
	assert_true(quests.is_visible_in_tree())
	assert_false(explore.is_visible_in_tree())
	assert_true(quests.button_pressed)
	assert_true(mode.is_visible_in_tree())
	assert_has(_shown_texts(row), "Waiting for a quest")
	# Both: all three.
	board.show_board(Board.new(), _dispatch, 1_000, true, PackedStringArray(), false, true)
	for shown: Button in [rest, quests, explore]:
		assert_true(shown.is_visible_in_tree(), shown.text)


func test_in_portrait_each_order_segment_is_a_touch_target_tall_in_a_buttons_font_and_together_they_span_the_party_row() -> void:
	var board := _screen("res://screens/quest_board.tscn") as QuestBoard
	# A portrait phone, as main.tscn lays it out.
	board.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	board.size = Vector2(1080, 1920)
	board.show_board(Board.new(), _dispatch, 1_000, true, PackedStringArray(), false, true)
	var plain := Button.new()
	_layer.add_child(plain)
	await wait_process_frames(2)
	var row := board.get_node("Scroll/Box/PartyList").get_child(0) as Control
	var inside := row.get_global_rect().grow_individual(
		-row.get_theme_stylebox(&"panel").get_margin(SIDE_LEFT), 0,
		-row.get_theme_stylebox(&"panel").get_margin(SIDE_RIGHT), 0)
	var spanned := Rect2()
	for text: String in ["Rest", "Quests", "Explore"]:
		var segment := _segment(row, text)
		assert_true(segment.is_visible_in_tree(), text)
		# A touch target's 44 dp, on the design's 390-dp-wide phone at 1080 px.
		assert_gte(segment.get_global_rect().size.y, 44.0 * 1080.0 / 390.0, text)
		assert_eq(segment.get_theme_font_size(&"font_size"), plain.get_theme_font_size(&"font_size"), text)
		spanned = segment.get_global_rect() if spanned.size == Vector2.ZERO else spanned.merge(segment.get_global_rect())
	# The bar's border is all that lies between the segments and the row's insides.
	assert_almost_eq(spanned.position.x, inside.position.x, 8.0)
	assert_almost_eq(spanned.end.x, inside.end.x, 8.0)
	# Landscape keeps them at least as tall as they were, 72 px.
	board.set_landscape(true)
	await wait_process_frames(2)
	for text: String in ["Rest", "Quests", "Explore"]:
		assert_gte(_segment(row, text).get_global_rect().size.y, 72.0, text)


# The text of every label in `node` shown on screen, in tree order.
func _shown_texts(node: Node) -> Array[String]:
	var texts: Array[String] = []
	for label: Node in node.find_children("*", "Label", true, false):
		if (label as Label).is_visible_in_tree():
			texts.append((label as Label).text)
	return texts


func test_the_story_band_shows_an_open_story_quest_above_the_board_with_its_tag_meta_and_known_challenges_and_hides_with_none() -> void:
	var board := _screen("res://screens/quest_board.tscn") as QuestBoard
	var quests := Board.new()
	quests.refill(_dispatch, 1_000, PackedInt64Array())
	board.show_board(quests, _dispatch, 1_000)
	var section := board.get_node("Scroll/Box/StorySection") as Control
	var band := board.get_node("Scroll/Box/StoryList") as Control
	assert_false(section.is_visible_in_tree())
	assert_false(band.is_visible_in_tree())
	assert_true((board.get_node("Scroll/Box/List") as Control).is_visible_in_tree())
	board.show_board(quests, _dispatch, 1_000, true, PackedStringArray(["sealed_gate"]))
	assert_true(section.is_visible_in_tree())
	assert_true(band.is_visible_in_tree())
	assert_lt(band.get_index(), board.get_node("Scroll/Box/BoardHeader").get_index())
	assert_eq(_shown_texts(band), ["The sealed gate", "Story", "F · 0:10 · 30g · stays until done", "Curse", "Traps", "Send ›"] as Array[String])
	assert_does_not_have(_texts(board.get_node("Scroll/Box/List")), "The sealed gate")
	board.show_board(quests, _dispatch, 1_000, true, PackedStringArray())
	assert_false(section.is_visible_in_tree())
	assert_false(band.is_visible_in_tree())


func test_a_tap_on_the_story_row_asks_to_send_a_party_on_it() -> void:
	var board := _screen("res://screens/quest_board.tscn") as QuestBoard
	board.show_board(Board.new(), _dispatch, 1_000, true, PackedStringArray(["sealed_gate"]))
	var asked: Array[String] = []
	board.send_pressed.connect(asked.append)
	await wait_process_frames(1)
	_tap(_middle_of(board.get_node("Scroll/Box/StoryList").get_child(0) as Control))
	assert_eq(asked, ["sealed_gate"] as Array[String])


func test_while_a_party_is_out_on_the_story_quest_its_row_shows_the_party_and_time_left_in_place_of_send_until_it_is_back() -> void:
	var board := _screen("res://screens/quest_board.tscn") as QuestBoard
	var party: Dictionary = _dispatch.adventurers.parties.parties[0]
	assert_true(_dispatch.send("sealed_gate", party["members"], 1, 1_000))
	board.show_board(Board.new(), _dispatch, 1_004, true, PackedStringArray(["sealed_gate"]))
	var band := board.get_node("Scroll/Box/StoryList") as Control
	assert_eq(_shown_texts(band), ["The sealed gate", "Story", party["name"], "0:06"] as Array[String])
	# Back from a failure, it is offered again.
	_dispatch.outings[0]["chance"] = 0
	_dispatch.checkpoint(1_010)
	board.show_board(Board.new(), _dispatch, 1_010, true, PackedStringArray(["sealed_gate"]))
	assert_eq(_shown_texts(band), ["The sealed gate", "Story", "F · 0:10 · 30g · stays until done", "Curse", "Traps", "Send ›"] as Array[String])


func test_the_picker_on_a_story_quest_shows_its_tag_its_stays_until_done_line_and_every_challenge_known_and_on_a_board_quest_neither() -> void:
	var picker := _screen("res://screens/party_picker.tscn") as PartyPicker
	picker.open("sealed_gate", _dispatch, 1_000)
	var card := picker.get_node("Root/Quest")
	assert_eq(_shown_texts(card).slice(0, 6), ["The sealed gate", "Story", "F · 0:10 · 30g · fail 0g", "Story quest · stays until done", "Curse", "Traps"] as Array[String])
	assert_does_not_have(_shown_texts(card), "?")
	picker.open("mouth", _dispatch, 1_000)
	assert_eq(_shown_texts(card).slice(0, 4), ["Chart the labyrinth's mouth", "F · 0:05 · 8g · fail 0g", "Traps", "?"] as Array[String])


func test_the_picker_keeps_a_story_quest_while_it_is_open_and_drops_it_once_it_is_not() -> void:
	var picker := _screen("res://screens/party_picker.tscn") as PartyPicker
	var left: Array[bool] = []
	picker.quest_left.connect(func() -> void: left.append(true))
	picker.open("sealed_gate", _dispatch, 1_000)
	picker.show_board(Board.new(), PackedStringArray(["sealed_gate"]))
	assert_true(picker.has_quest())
	assert_eq(left, [] as Array[bool])
	picker.show_board(Board.new(), PackedStringArray())
	assert_false(picker.has_quest())
	assert_eq(left, [true] as Array[bool])


func test_the_picker_on_a_floor_shows_its_floor_tag_and_what_an_expedition_brings_and_on_a_board_or_story_quest_neither() -> void:
	var picker := _screen("res://screens/party_picker.tscn") as PartyPicker
	picker.open("floor_2", _dispatch, 1_000)
	var card := picker.get_node("Root/Quest")
	assert_eq(_shown_texts(card).slice(0, 4), ["The Drowned Stair", "Floor 2", "E · 1:30 · 60g · fail 0g", "Expedition · success explores +20% and brings 3 Riverglass; failure +5% and 1"] as Array[String])
	assert_does_not_have(_shown_texts(card), "Story")
	picker.open("sealed_gate", _dispatch, 1_000)
	assert_eq(_shown_texts(card).slice(0, 4), ["The sealed gate", "Story", "F · 0:10 · 30g · fail 0g", "Story quest · stays until done"] as Array[String])
	picker.open("mouth", _dispatch, 1_000)
	assert_eq(_shown_texts(card).slice(0, 2), ["Chart the labyrinth's mouth", "F · 0:05 · 8g · fail 0g"] as Array[String])
	for text: String in _shown_texts(card):
		assert_false(text.begins_with("Floor") or text.begins_with("Expedition"), text)


func test_the_picker_keeps_a_floor_while_it_is_open_and_drops_it_once_it_is_not() -> void:
	var picker := _screen("res://screens/party_picker.tscn") as PartyPicker
	var left: Array[bool] = []
	picker.quest_left.connect(func() -> void: left.append(true))
	picker.open("floor_1", _dispatch, 1_000)
	picker.show_board(Board.new(), PackedStringArray(), PackedStringArray(["floor_1"]))
	assert_true(picker.has_quest())
	assert_eq(left, [] as Array[bool])
	picker.show_board(Board.new(), PackedStringArray(), PackedStringArray())
	assert_false(picker.has_quest())
	assert_eq(left, [true] as Array[bool])
