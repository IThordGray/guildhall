extends GutTest

## The Desk's "Since you last looked": what changed since the snapshot, a line each.

const SAVE_PATH: String = "user://test_snapshot_save.cfg"

var _gold: Gold
var _dispatch: Dispatch


func before_each() -> void:
	# A new game's guild: Bram and Tobin at level 1, 100 gold.
	_gold = Gold.new(100)
	_dispatch = Dispatch.new(1_000)
	_dispatch.gold = _gold


func after_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


func test_gold_held_shows_its_net_change_up_or_down_and_nothing_once_it_is_back() -> void:
	var snapshot := Snapshot.of(_gold, _dispatch, 1_000)
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray())
	_gold.earn(300)
	assert_true(_gold.spend(30))
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray(["+270g"]))
	assert_true(_gold.spend(310))
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray(["−40g"]))
	_gold.earn(40)
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray())


func test_quests_and_expeditions_home_count_every_try_since_whatever_it_was() -> void:
	_dispatch.tries["rats"] = 2
	var snapshot := Snapshot.of(_gold, _dispatch, 1_000)
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray())
	_dispatch.tries["rats"] = 3
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray(["1 quest or expedition home"]))
	_dispatch.tries["rats"] = 10
	_dispatch.tries["floor_1"] = 3
	_dispatch.tries["elite_1"] = 1
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray(["12 quests and expeditions home"]))


func test_each_floor_explored_further_shows_from_and_to_and_a_floor_unchanged_shows_nothing() -> void:
	_dispatch.labyrinth.explored["floor_1"] = 40
	_dispatch.labyrinth.explored["floor_3"] = 10
	var snapshot := Snapshot.of(_gold, _dispatch, 1_000)
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray())
	_dispatch.labyrinth.explored["floor_1"] = 55
	_dispatch.labyrinth.explored["floor_2"] = 20
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray(["The Galleries 40% → 55%", "The Drowned Stair 0% → 20%"]))


func test_items_sold_on_arrival_show_how_many_and_their_gold() -> void:
	_dispatch.sold_items = 3
	_dispatch.sold_gold = 9
	var snapshot := Snapshot.of(_gold, _dispatch, 1_000)
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray())
	_dispatch.sold_items = 11
	_dispatch.sold_gold = 49
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray(["Sold 8 items · 40g"]))


func test_each_adventurer_still_in_the_guild_who_levelled_up_shows_their_new_level_and_nobody_else_does() -> void:
	var adventurers := _dispatch.adventurers
	adventurers.levels["bram"] = 3
	var snapshot := Snapshot.of(_gold, _dispatch, 1_000)
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray())
	adventurers.levels["bram"] = 7
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray(["Bram reached level 7"]))
	# Someone who joined since has no level to compare; Tobin levelled up, then left.
	adventurers.add("ilse", Adventurers.STARTERS["ilse"], Adventurers.STARTING_STATS["ilse"], Adventurers.GROWTH["ilse"], 5)
	adventurers.levels["tobin"] = 4
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray(["Bram reached level 7", "Tobin reached level 4"]))
	adventurers.remove("tobin")
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray(["Bram reached level 7"]))


func test_the_lines_come_gold_then_home_then_floors_then_sold_then_levels() -> void:
	var snapshot := Snapshot.of(_gold, _dispatch, 1_000)
	_dispatch.adventurers.levels["tobin"] = 2
	_dispatch.sold_items = 1
	_dispatch.sold_gold = 3
	_dispatch.labyrinth.explored["floor_1"] = 20
	_dispatch.tries["floor_1"] = 1
	_gold.earn(45)
	assert_eq(snapshot.lines(_gold, _dispatch), PackedStringArray([
		"+45g", "1 quest or expedition home", "The Galleries 0% → 20%", "Sold 1 item · 3g", "Tobin reached level 2",
	]))


func test_a_snapshot_saved_loads_the_same_and_still_shows_what_changed_since_it() -> void:
	_dispatch.tries["rats"] = 2
	_dispatch.labyrinth.explored["floor_1"] = 40
	_dispatch.sold_items = 3
	_dispatch.sold_gold = 9
	var saved := Snapshot.of(_gold, _dispatch, 1_000)
	var file := ConfigFile.new()
	saved.write(file)
	assert_eq(file.save(SAVE_PATH), OK)
	_gold.earn(20)
	_dispatch.tries["rats"] = 4
	_dispatch.labyrinth.explored["floor_1"] = 45
	_dispatch.sold_items = 4
	_dispatch.sold_gold = 12
	_dispatch.adventurers.levels["bram"] = 2
	var loaded := Snapshot.load_or_take(SAVE_PATH, _gold, _dispatch, 5_000)
	assert_eq(loaded.at, 1_000)
	assert_eq(loaded.gold, 100)
	assert_eq(loaded.home, 2)
	assert_eq(loaded.explored, saved.explored)
	assert_eq(loaded.sold_items, 3)
	assert_eq(loaded.sold_gold, 9)
	assert_eq(loaded.levels, saved.levels)
	assert_eq(loaded.lines(_gold, _dispatch), PackedStringArray([
		"+20g", "2 quests and expeditions home", "The Galleries 40% → 45%", "Sold 1 item · 3g", "Bram reached level 2",
	]))


func test_a_new_game_or_a_save_without_a_snapshot_takes_one_at_load_so_nothing_shows() -> void:
	_gold.earn(20)
	_dispatch.tries["rats"] = 4
	_dispatch.adventurers.levels["bram"] = 2
	# No save at all: a new game.
	var fresh := Snapshot.load_or_take(SAVE_PATH, _gold, _dispatch, 5_000)
	assert_eq(fresh.at, 5_000)
	assert_eq(fresh.lines(_gold, _dispatch), PackedStringArray())
	# A save of everything else, from before snapshots.
	var file := ConfigFile.new()
	_gold.write(file)
	_dispatch.write(file)
	assert_eq(file.save(SAVE_PATH), OK)
	var loaded := Snapshot.load_or_take(SAVE_PATH, _gold, _dispatch, 5_000)
	assert_eq(loaded.at, 5_000)
	assert_eq(loaded.lines(_gold, _dispatch), PackedStringArray())
	# What changes after does show.
	_gold.earn(5)
	assert_eq(loaded.lines(_gold, _dispatch), PackedStringArray(["+5g"]))
