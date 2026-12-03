extends GutTest

## The Desk's "Since you last looked" as main.tscn runs it: what it shows, when the player is taken to
## have looked, and the snapshot kept in the save.

const MainScript: GDScript = preload("res://main.gd")
const SAVE_PATH: String = "user://test_snapshot_screen_save.cfg"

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


func _row(index: int) -> Control:
	return _desk().get_node("Scroll/Box/NeedsYou").get_child(index) as Control


func _dispatch() -> Dispatch:
	return _main.get("_dispatch") as Dispatch


# Bram and Tobin, a new game's pair, each at level 3 with 5 rank-E successes: both can be promoted.
func _promotable() -> void:
	var adventurers := _dispatch().adventurers
	for adventurer: String in ["bram", "tobin"]:
		adventurers.levels[adventurer] = 3
		adventurers.successes[adventurer] = {"E": 5}


func _since() -> Control:
	return _desk().get_node("Scroll/Box/Since") as Control


# The lines "Since you last looked" shows, or none while it is hidden.
func _since_lines() -> Array[String]:
	return _shown_texts(_since().get_node("Box/Lines"))


func test_since_you_last_looked_sits_above_needs_you_titled_with_the_time_since_and_shows_only_what_changed() -> void:
	await _start()
	_tick()
	assert_true(_desk().is_visible_in_tree())
	assert_false(_since().visible)
	assert_eq(_since_lines(), [] as Array[String])
	# 75 seconds ago, with 270 gold more since and a death to decide on.
	(_main.get("_snapshot") as Snapshot).at -= 75
	(_main.get("_gold") as Gold).earn(270)
	_dispatch().fallen.append({"name": "Maren", "quest": "elite_1", "at": 0})
	_tick()
	await wait_process_frames(2)
	assert_true(_since().is_visible_in_tree())
	assert_string_starts_with((_since().get_node("Box/Title") as Label).text, "Since you last looked · 1:1")
	assert_eq(_since_lines(), ["+270g"] as Array[String])
	var needs_you := _desk().get_node("Scroll/Box/NeedsYouHeader") as Control
	assert_true(needs_you.is_visible_in_tree())
	assert_lt(_since().get_global_rect().end.y, needs_you.get_global_rect().position.y)


func test_after_hours_or_days_away_the_title_reads_hours_and_minutes_or_days_and_hours() -> void:
	await _start()
	var snapshot := _main.get("_snapshot") as Snapshot
	(_main.get("_gold") as Gold).earn(10)
	var title := _since().get_node("Box/Title") as Label
	# Half a minute past each, so the second or two the test takes changes nothing shown.
	snapshot.at -= 8 * 3_600 + 12 * 60 + 30
	_tick()
	assert_true(_since().is_visible_in_tree())
	assert_eq(title.text, "Since you last looked · 8h 12m")
	snapshot.at -= 3 * 86_400 - 8 * 3_600 - 12 * 60 + 4 * 3_600
	_tick()
	assert_eq(title.text, "Since you last looked · 3d 4h")


func test_leaving_the_desk_by_a_tab_or_by_what_a_needs_you_row_opens_is_looking_so_coming_back_shows_nothing_until_more_changes() -> void:
	await _start()
	(_main.get("_gold") as Gold).earn(50)
	_tick()
	assert_eq(_since_lines(), ["+50g"] as Array[String])
	await _tab("Hall")
	await _tab("Desk")
	assert_false(_since().visible)
	_tick()
	assert_false(_since().visible)
	assert_true(_desk().is_visible_in_tree())
	# Bram and Tobin reach level 3, and the promotion row opens Bram.
	_promotable()
	_tick()
	await wait_process_frames(2)
	assert_eq(_since_lines(), ["Bram reached level 3", "Tobin reached level 3"] as Array[String])
	var row := _row(0).get_global_rect()
	_tap(Vector2(row.position.x + row.size.x * 0.3, row.get_center().y))
	await wait_process_frames(2)
	var adventurer := _node("Body/Adventurer")
	assert_true(adventurer.visible)
	await _tap_on(adventurer.get_node("Box/Back") as Control)
	assert_true(_desk().visible)
	_tick()
	assert_false(_since().visible)
	# What changes after shows again.
	(_main.get("_gold") as Gold).earn(5)
	_tick()
	assert_eq(_since_lines(), ["+5g"] as Array[String])


func test_a_claim_or_promote_all_on_the_desk_is_looking_so_the_claims_gold_and_what_came_before_never_show() -> void:
	await _start()
	var gold := _main.get("_gold") as Gold
	gold.earn(50)
	_dispatch().tries["rats"] = 1
	_tick()
	await wait_process_frames(2)
	assert_eq(_since_lines(), ["+50g", "1 quest or expedition home"] as Array[String])
	# Claim on the Desk's one row.
	await _tap_on(_row(0))
	assert_eq(gold.amount, 160)
	assert_true(_desk().visible)
	assert_false(_since().visible)
	_tick()
	assert_false(_since().visible)
	# Bram and Tobin reach level 3, then Promote all.
	_promotable()
	_tick()
	await wait_process_frames(2)
	assert_eq(_since_lines(), ["Bram reached level 3", "Tobin reached level 3"] as Array[String])
	await _tap_on(_row(0).find_children("*", "Button", true, false).filter(func(button: Node) -> bool: return (button as Button).text == "Promote all")[0] as Control)
	assert_eq(_dispatch().adventurers.roster["bram"]["rank"], "E")
	assert_true(_desk().visible)
	_tick()
	assert_false(_since().visible)
	# What changes after still shows.
	gold.earn(5)
	_tick()
	assert_eq(_since_lines(), ["+5g"] as Array[String])


func test_leaving_the_app_is_looking_too() -> void:
	await _start()
	(_main.get("_gold") as Gold).earn(50)
	_tick()
	assert_eq(_since_lines(), ["+50g"] as Array[String])
	_main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_main.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_true(_desk().is_visible_in_tree())
	assert_false(_since().visible)


func test_the_snapshot_is_saved_so_what_changed_before_the_game_was_closed_still_shows_when_it_continues() -> void:
	await _start()
	(_main.get("_gold") as Gold).earn(50)
	_tick()
	_main.free()
	_main = null
	await _start("Continue")
	assert_true(_since().is_visible_in_tree())
	assert_eq(_since_lines(), ["+50g"] as Array[String])


func test_a_save_without_a_snapshot_shows_nothing_since_on_continue() -> void:
	await _start()
	(_main.get("_gold") as Gold).earn(50)
	_tick()
	_main.free()
	_main = null
	var file := ConfigFile.new()
	assert_eq(file.load(SAVE_PATH), OK)
	assert_true(file.has_section("snapshot"))
	file.erase_section("snapshot")
	assert_eq(file.save(SAVE_PATH), OK)
	await _start("Continue")
	assert_true(_desk().is_visible_in_tree())
	assert_eq((_main.get("_gold") as Gold).amount, 150)
	assert_false(_since().visible)
