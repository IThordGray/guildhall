extends GutTest

## Orders (Parties.order) and Explore (Auto): each party rests, takes board quests or explores the
## labyrinth by itself.

const EVERYONE: PackedStringArray = ["bram", "ilse", "tobin", "maren"]
const UNLOCKED: PackedStringArray = ["auto", "sealed_gate", "labyrinth"]
## A Map room finished before the tests' first second, so Explore is open throughout.
const MAP_ROOM: PackedInt64Array = [500]
const MATERIALS: Array[String] = ["Glowmoss", "Riverglass", "Bone silver"]

var _dispatch: Dispatch
var _parties: Parties
## Bram and Tobin's party, then Ilse and Maren's, in that order.
var _first: String
var _second: String


func before_each() -> void:
	_dispatch = Dispatch.new(1_000)
	_dispatch.adventurers = Adventurers.new(EVERYONE)
	_dispatch.adventurers.gear.stash_cap = 100_000
	_parties = _dispatch.adventurers.parties
	assert_true(_parties.move("ilse", Parties.NEW_PARTY, _dispatch))
	assert_true(_parties.move("maren", _parties.party_of("ilse"), _dispatch))
	_first = _parties.party_of("bram")
	_second = _parties.party_of("ilse")


# Brings the guild up to `at` with a Map room finished at `map_room` and the goals `unlocked`.
func _check(board: Board, at: int, map_room: PackedInt64Array = MAP_ROOM, unlocked: PackedStringArray = UNLOCKED) -> void:
	Auto.checkpoint(_dispatch, board, at, PackedInt64Array(), PackedInt64Array(), map_room, PackedInt64Array(), Hall.STARTING_RANK, true, -1, unlocked)


# A board with no slots, so only floors can be taken.
func _no_board() -> Board:
	var board := Board.new()
	board.reception_slots = 0
	return board


# The quest and the time the party with `id` left on, as [quest, since]; [] while home.
func _out(id: String) -> Array:
	for outing: Dictionary in _dispatch.outings:
		if outing["party_id"] == id:
			return [outing["quest"], outing["since"]]
	return []


func _ranks(rank: String) -> void:
	for adventurer: String in EVERYONE:
		_dispatch.adventurers.roster[adventurer]["rank"] = rank


# Everything the guild, labyrinth and board save, as text.
func _saved(board: Board) -> String:
	var file := ConfigFile.new()
	_dispatch.gold.write(file)
	_dispatch.write(file)
	board.write(file)
	return file.encode_to_text()


func test_orders_every_party_is_on_rest_until_given_another_and_each_order_is_saved() -> void:
	assert_eq(_parties.order(_first), Parties.REST)
	assert_eq(_parties.order(_second), Parties.REST)
	_parties.set_order(_first, Parties.EXPLORE)
	_parties.set_order(_second, Parties.QUESTS)
	var file := ConfigFile.new()
	_parties.write(file)
	var again := ConfigFile.new()
	assert_eq(again.parse(file.encode_to_text()), OK)
	var loaded := Parties.read(again, [])
	assert_eq(loaded.order(_first), Parties.EXPLORE)
	assert_eq(loaded.order(_second), Parties.QUESTS)
	# And back to Rest.
	loaded.set_order(_first, Parties.REST)
	var rested := ConfigFile.new()
	loaded.write(rested)
	assert_eq(Parties.read(rested, []).order(_first), Parties.REST)


func test_orders_an_old_save_maps_auto_on_to_quests_keeping_its_mode_and_elite_and_auto_off_to_rest() -> void:
	var old := ConfigFile.new()
	old.set_value("parties", "parties", [
		{"id": "party_1", "name": "The Iron Wolves", "seed": 1, "members": PackedStringArray(["bram"]), "auto": true, "mode": Parties.BOLD, "elite_auto": true},
		{"id": "party_2", "name": "The Grey Owls", "seed": 2, "members": PackedStringArray(["ilse"]), "auto": false, "mode": Parties.BOLD},
		{"id": "party_3", "name": "The Last Oaths", "seed": 3, "members": PackedStringArray(["tobin"])},
	])
	old.set_value("parties", "next_id", 4)
	var loaded := Parties.read(old, [])
	assert_eq(loaded.order("party_1"), Parties.QUESTS)
	assert_eq(loaded.mode("party_1"), Parties.BOLD)
	assert_true(loaded.elite_auto("party_1"))
	assert_eq(loaded.order("party_2"), Parties.REST)
	assert_eq(loaded.mode("party_2"), Parties.BOLD)
	assert_eq(loaded.order("party_3"), Parties.REST)
	# Saved again, it keeps its order and no Auto.
	var file := ConfigFile.new()
	loaded.write(file)
	var again := Parties.read(file, [])
	assert_eq(again.order("party_1"), Parties.QUESTS)
	assert_false(again.party("party_1").has("auto"))


func test_orders_a_party_on_explore_can_still_be_sent_by_hand() -> void:
	# Ilse and Maren are out on the only open floor, so Bram and Tobin, on Explore, wait at home.
	_parties.set_order(_first, Parties.EXPLORE)
	var board := Board.new()
	board.reception_slots = 1
	board.slots = PackedStringArray(["moonherbs"])
	board.refill_at.resize(1)
	board.filled_at = PackedInt64Array([1_000])
	board.checked_at = 1_000
	assert_true(_dispatch.send("floor_1", PackedStringArray(["ilse", "maren"]), 1, 1_000))
	_check(board, 1_000)
	assert_eq(_out(_first), [])
	assert_true(board.send(_dispatch, "moonherbs", PackedStringArray(["bram", "tobin"]), 7, 1_000, PackedInt64Array()))
	assert_eq(_out(_first), ["moonherbs", 1_000])


func test_explore_a_ready_party_takes_the_deepest_floor_below_100_percent_then_the_deepest_free_one_and_never_a_board_quest() -> void:
	# Everyone rank E, so every floor's rank allows them; every floor open.
	_ranks("E")
	_dispatch.labyrinth.explored.assign({"floor_1": 100, "floor_2": 60, "floor_3": 30})
	assert_eq(Auto.pick_floor(_dispatch, _first, UNLOCKED), "floor_3")
	# Not the deeper floor once it is cleared.
	_dispatch.labyrinth.explored["floor_3"] = 100
	assert_eq(Auto.pick_floor(_dispatch, _first, UNLOCKED), "floor_2")
	# With a party out on floor 2, the deepest free floor, cleared or not.
	assert_true(_dispatch.send("floor_2", PackedStringArray(["ilse", "maren"]), 1, 1_000))
	assert_eq(Auto.pick_floor(_dispatch, _first, UNLOCKED), "floor_3")
	# Every floor cleared, two parties ready together: in party order, the deepest free each.
	_dispatch.outings.clear()
	_dispatch.labyrinth.explored["floor_2"] = 100
	_parties.set_order(_first, Parties.EXPLORE)
	_parties.set_order(_second, Parties.EXPLORE)
	var board := Board.new()
	board.reception_slots = 3
	board.refill(_dispatch, 1_000, PackedInt64Array())
	_check(board, 1_000)
	assert_eq(_out(_first), ["floor_3", 1_000])
	assert_eq(_out(_second), ["floor_2", 1_000])
	assert_eq(board.filled(), 3)


func test_explore_with_no_floor_free_a_party_waits_and_goes_the_moment_one_frees() -> void:
	# Only floor 1 is open, and Ilse and Maren, on Rest, are out on it until 1_060.
	_parties.set_order(_first, Parties.EXPLORE)
	assert_true(_dispatch.send("floor_1", PackedStringArray(["ilse", "maren"]), 1, 1_000))
	_check(_no_board(), 1_059)
	assert_eq(_out(_first), [])
	assert_eq(Auto.pick_floor(_dispatch, _first, UNLOCKED), "")
	_check(_no_board(), 1_100)
	assert_eq(_out(_first), ["floor_1", 1_060])


func test_explore_a_party_takes_no_floor_more_than_one_rank_above_its_own() -> void:
	# Floor 3, rank D, is open and unexplored; Bram and Tobin are rank F.
	_dispatch.labyrinth.explored.assign({"floor_1": 100, "floor_2": 100})
	assert_eq(Auto.pick_floor(_dispatch, _first, UNLOCKED), "floor_2")
	_ranks("E")
	assert_eq(Auto.pick_floor(_dispatch, _first, UNLOCKED), "floor_3")
	# Floor 3 alone left free, at rank F: none.
	_ranks("F")
	assert_true(_dispatch.send("floor_2", PackedStringArray(["ilse", "maren"]), 1, 1_000))
	assert_true(_dispatch.send("floor_1", PackedStringArray(["bram", "tobin"]), 1, 1_000))
	assert_eq(Auto.pick_floor(_dispatch, _first, UNLOCKED), "")


func test_explore_a_party_goes_the_moment_every_member_is_home_at_full_health_not_injured_and_not_training() -> void:
	_parties.set_order(_first, Parties.EXPLORE)
	# Bram is 9 short of full at 1_000, full at 1_006; Tobin is injured until 1_010.
	_dispatch.wounds["bram"] = {"health": _dispatch.adventurers.max_health("bram") - 9, "at": 1_000}
	_dispatch.injured_until["tobin"] = 1_010
	_check(_no_board(), 1_009)
	assert_eq(_out(_first), [])
	_check(_no_board(), 1_012)
	assert_eq(_out(_first), ["floor_1", 1_010])
	# Ilse training keeps her party home until she stops.
	_parties.set_order(_second, Parties.EXPLORE)
	_dispatch.labyrinth.explored["floor_1"] = 50
	_dispatch.training["ilse"] = 1_012
	_check(_no_board(), 1_020)
	assert_eq(_out(_second), [])
	_dispatch.stop_training("ilse", 1_020)
	_check(_no_board(), 1_021)
	assert_eq(_out(_second), ["floor_2", 1_020])


func test_explore_a_send_is_seeded_by_the_party_the_floor_and_the_time_it_leaves() -> void:
	_parties.set_order(_first, Parties.EXPLORE)
	seed(1)
	_check(_no_board(), 1_000)
	assert_eq(_dispatch.outings[0]["seed"], hash([_first, "floor_1", 1_000]))


func test_explore_goes_only_with_the_labyrinth_open_from_the_moment_a_map_room_is_finished() -> void:
	_parties.set_order(_first, Parties.EXPLORE)
	# No Map room, or the labyrinth shut: home.
	_check(_no_board(), 1_000, PackedInt64Array())
	_check(_no_board(), 1_001, PackedInt64Array([1_500]), PackedStringArray(["auto"]))
	assert_eq(_out(_first), [])
	assert_eq(Auto.explore_from(PackedStringArray(["auto"]), PackedInt64Array([1_500])), -1)
	assert_eq(Auto.explore_from(UNLOCKED, PackedInt64Array()), -1)
	# A Map room finishing at 1_500: home until then, then out at that very second.
	_check(_no_board(), 1_499, PackedInt64Array([1_500]))
	assert_eq(_out(_first), [])
	_check(_no_board(), 1_520, PackedInt64Array([1_500]))
	assert_eq(_out(_first), ["floor_1", 1_500])


func test_explore_floors_open_at_half_explored_and_a_floor_cleared_pays_its_bonus_once_as_for_a_send_by_hand() -> void:
	_parties.set_order(_first, Parties.EXPLORE)
	# Floor 1 at 45%: the party's first run there opens floor 2, which it takes next.
	_dispatch.labyrinth.explored["floor_1"] = 45
	var sends: Array = []
	for second: int in range(1_000, 4_000):
		_check(_no_board(), second)
		if not _out(_first).is_empty() and (sends.is_empty() or sends.back() != _out(_first)):
			sends.append(_out(_first))
		if sends.size() == 2:
			break
	assert_eq(sends.size(), 2)
	assert_eq(sends[0][0], "floor_1")
	assert_eq(sends[1][0], "floor_2")
	assert_gt(_dispatch.labyrinth.explored_percent("floor_1"), 49)
	# Floor 1 at 95% and floor 2 cleared: it clears floor 1, paying its bonus with what the run pays.
	before_each()
	_parties.set_order(_first, Parties.EXPLORE)
	_dispatch.labyrinth.explored.assign({"floor_1": 95, "floor_2": 100})
	_check(_no_board(), 1_000)
	assert_eq(_out(_first), ["floor_1", 1_000])
	_check(_no_board(), 1_060)
	assert_eq(_dispatch.labyrinth.explored_percent("floor_1"), 100)
	var success := int(_dispatch.labyrinth.materials["Glowmoss"]) == Labyrinth.SUCCESS_MATERIAL
	assert_eq(_dispatch.gold.amount, 60 + (45 if success else 0))
	# Then the deepest free floor, cleared already: no bonus again.
	var gold := _dispatch.gold.amount
	for second: int in range(1_061, 4_000):
		_check(_no_board(), second)
		if _dispatch.labyrinth.materials.has("Riverglass"):
			break
	success = int(_dispatch.labyrinth.materials["Riverglass"]) == Labyrinth.SUCCESS_MATERIAL
	assert_eq(_dispatch.gold.amount - gold, 60 if success else 0)


# Bram and Tobin on Explore and Ilse and Maren on Quests, Bold, from 1_000, with a fresh board of
# three slots.
func _explore_and_quests() -> Board:
	# The same party names each time.
	seed(7)
	before_each()
	_parties.set_order(_first, Parties.EXPLORE)
	_parties.set_order(_second, Parties.QUESTS)
	_parties.set_mode(_second, Parties.BOLD)
	var board := Board.new()
	board.reception_slots = 3
	board.refill(_dispatch, 1_000, PackedInt64Array())
	return board


func test_time_one_checkpoint_after_hours_away_gives_exactly_what_checkpointing_every_second_gives_with_an_explore_party() -> void:
	# The Map room finishes at 1_600, so Explore opens in the middle.
	var map_room := PackedInt64Array([1_600])
	var end := 1_000 + Auto.REPLAY_SECONDS
	var away := _explore_and_quests()
	_check(away, end, map_room)
	var once := _saved(away)
	var watched := _explore_and_quests()
	var first_floor_send := -1
	for second: int in range(1_000, end + 1):
		_check(watched, second, map_room)
		if first_floor_send == -1 and not _out(_first).is_empty():
			first_floor_send = second
	assert_eq(_saved(watched), once)
	# What it played out: exploring from the Map room on, floor 2 opened and explored, while the
	# other party took board quests.
	assert_eq(first_floor_send, 1_600)
	assert_gt(_dispatch.labyrinth.explored_percent("floor_2"), 0)
	assert_gt(int(_dispatch.labyrinth.materials.get("Riverglass", 0)), 0)
	assert_gt(_dispatch.tries.size(), 2)


func test_time_a_long_absence_averages_an_explore_party_through_floors_opening_and_clearing_and_home_at_full_health() -> void:
	_parties.set_order(_first, Parties.EXPLORE)
	var to := 1_000 + 86_400
	# With the Map room finished only after the averaged part, it explores nothing.
	Auto._settle(_dispatch, _no_board(), to, PackedInt64Array(), PackedInt64Array(), PackedInt64Array([to + 1]), PackedInt64Array(), "F", true, Auto.LEVEL_UP_SECONDS, UNLOCKED)
	assert_true(_dispatch.labyrinth.explored.is_empty())
	assert_eq(_dispatch.gold.amount, 0)
	# With it finished 3_000 seconds before the end, only those seconds count: no more runs than the
	# shortest floor's 60 seconds fit in them, though there are some.
	before_each()
	_parties.set_order(_first, Parties.EXPLORE)
	Auto._settle(_dispatch, _no_board(), to, PackedInt64Array(), PackedInt64Array(), PackedInt64Array([to - 3_000]), PackedInt64Array(), "F", true, Auto.LEVEL_UP_SECONDS, UNLOCKED)
	var runs := 0
	for floor_id: String in ["floor_1", "floor_2", "floor_3"]:
		runs += int(_dispatch.tries.get(floor_id, 0))
	assert_between(runs, 1, 3_000 / 60)
	before_each()
	_parties.set_order(_first, Parties.EXPLORE)
	_dispatch.wounds["bram"] = {"health": 2, "at": 1_000}
	Auto._settle(_dispatch, _no_board(), to, PackedInt64Array(), PackedInt64Array(), MAP_ROOM, PackedInt64Array(), "F", true, Auto.LEVEL_UP_SECONDS, UNLOCKED)
	# Floor 1 cleared, which opened floor 2, cleared too and explored again since; floor 3 is
	# beyond their rank.
	assert_eq(_dispatch.labyrinth.explored_percent("floor_1"), 100)
	assert_eq(_dispatch.labyrinth.explored_percent("floor_2"), 100)
	assert_eq(_dispatch.labyrinth.explored_percent("floor_3"), 0)
	assert_gt(_dispatch.tries["floor_2"], 10 * _dispatch.tries["floor_1"])
	assert_gt(int(_dispatch.labyrinth.materials["Glowmoss"]), 0)
	assert_gt(int(_dispatch.labyrinth.materials["Riverglass"]), 100)
	# Both clear bonuses and the runs' gold.
	assert_gt(_dispatch.gold.amount, 160)
	assert_gt(_dispatch.reputation, 0)
	assert_gt(_dispatch.adventurers.gear.stash.size(), 0)
	assert_true(_dispatch.outings.is_empty())
	for member: String in ["bram", "tobin"]:
		assert_eq(_dispatch.health(member, to), _dispatch.adventurers.max_health(member), member)
		assert_gt(_dispatch.adventurers.levels[member], 3, member)
		assert_false(_dispatch.adventurers.level_up_ready(member), member)
	# Ilse and Maren, on Rest, gained nothing.
	assert_eq(_dispatch.adventurers.xp["ilse"], 0)
	# With no level-up to end a chunk early, the party still moves on the moment floor 1 opens floor 2
	# and again once it is cleared: floor 1 takes about ten runs.
	before_each()
	for adventurer: String in EVERYONE:
		_dispatch.adventurers.levels[adventurer] = 40
	_parties.set_order(_first, Parties.EXPLORE)
	Auto._settle(_dispatch, _no_board(), to, PackedInt64Array(), PackedInt64Array(), MAP_ROOM, PackedInt64Array(), "F", true, Auto.LEVEL_UP_SECONDS, UNLOCKED)
	assert_eq(_dispatch.labyrinth.explored_percent("floor_1"), 100)
	assert_between(_dispatch.tries["floor_1"], 5, 20)


# A fresh guild set up as `scenario` from `start`.
func _scenario(scenario: String, start: int) -> void:
	before_each()
	_dispatch.checked_at = start
	match scenario:
		"one party, rank F":
			_parties.set_order(_first, Parties.EXPLORE)
		"two parties, rank E":
			_ranks("E")
			_parties.set_order(_first, Parties.EXPLORE)
			_parties.set_order(_second, Parties.EXPLORE)


# The guild's gold, floors explored in all, in percent, and materials, as [gold, explored, materials].
func _gold_explored_materials() -> Vector3:
	var explored := 0
	for floor_id: String in _dispatch.labyrinth.explored:
		explored += _dispatch.labyrinth.explored[floor_id]
	var materials := 0
	for material: String in _dispatch.labyrinth.materials:
		materials += _dispatch.labyrinth.materials[material]
	return Vector3(_dispatch.gold.amount, explored, materials)


# What `scenario` brings from `start` in 12 hours, as [played out, averaged], as the Auto tests take
# them: played, checkpointed every three hours, so exactly; averaged, checkpointed once 15 hours on,
# the three hours played out at its end taken off as playing them out brought them.
func _twelve_hours(scenario: String, start: int) -> Array[Vector3]:
	_scenario(scenario, start)
	var map_room := PackedInt64Array([start])
	var played: Array[Vector3] = []
	for hours: int in [3, 6, 9, 12, 15]:
		_check(_no_board(), start + hours * 3_600, map_room)
		played.append(_gold_explored_materials())
	_scenario(scenario, start)
	_check(_no_board(), start + 15 * 3_600, map_room)
	return [played[3], _gold_explored_materials() - (played[4] - played[3])]


func test_time_averaged_gold_explored_and_materials_of_explore_parties_come_within_a_quarter_of_playing_the_same_twelve_hours() -> void:
	for scenario: String in ["one party, rank F", "two parties, rank E"]:
		var played := Vector3()
		var averaged := Vector3()
		for start: int in [1_000, 100_003, 200_017]:
			var both := _twelve_hours(scenario, start)
			played += both[0]
			averaged += both[1]
		var ratio := averaged / played
		gut.p("%s: gold %.2f, explored %.2f, materials %.2f of playing (%s against %s)" % [scenario, ratio.x, ratio.y, ratio.z, averaged, played])
		assert_gt(played.z, 300.0, scenario)
		assert_between(ratio.x, 0.75, 1.25, scenario + ": gold")
		assert_between(ratio.y, 0.75, 1.25, scenario + ": explored")
		assert_between(ratio.z, 0.75, 1.25, scenario + ": materials")


func test_time_averaged_explore_parties_trade_the_floors_they_take_as_playing_does_each_only_on_floors_its_rank_allows() -> void:
	# Every floor cleared, both parties rank E: each spends time on floor 3 (rank D) and on floor 2
	# (rank E), as whichever is ready while floor 3 is free takes it.
	var to := 1_000 + 86_400
	_ranks("E")
	_dispatch.labyrinth.explored.assign({"floor_1": 100, "floor_2": 100, "floor_3": 100})
	_parties.set_order(_first, Parties.EXPLORE)
	_parties.set_order(_second, Parties.EXPLORE)
	Auto._settle(_dispatch, _no_board(), to, PackedInt64Array(), PackedInt64Array(), MAP_ROOM, PackedInt64Array(), "F", true, Auto.LEVEL_UP_SECONDS, UNLOCKED)
	for member: String in EVERYONE:
		assert_gt(int(_dispatch.adventurers.successes[member].get("D", 0)), 0, member + ": floor 3")
		assert_gt(int(_dispatch.adventurers.successes[member].get("E", 0)), 0, member + ": floor 2")
	# Ilse and Maren rank F: floor 3 is beyond them, so Bram and Tobin keep it and never take floor 2.
	before_each()
	_ranks("E")
	for member: String in ["ilse", "maren"]:
		_dispatch.adventurers.roster[member]["rank"] = "F"
	_dispatch.labyrinth.explored.assign({"floor_1": 100, "floor_2": 100, "floor_3": 100})
	_parties.set_order(_first, Parties.EXPLORE)
	_parties.set_order(_second, Parties.EXPLORE)
	Auto._settle(_dispatch, _no_board(), to, PackedInt64Array(), PackedInt64Array(), MAP_ROOM, PackedInt64Array(), "F", true, Auto.LEVEL_UP_SECONDS, UNLOCKED)
	for member: String in ["bram", "tobin"]:
		assert_gt(int(_dispatch.adventurers.successes[member].get("D", 0)), 0, member + ": floor 3")
		assert_eq(int(_dispatch.adventurers.successes[member].get("E", 0)), 0, member + ": floor 2")
	for member: String in ["ilse", "maren"]:
		assert_eq(int(_dispatch.adventurers.successes[member].get("D", 0)), 0, member + ": floor 3")
		assert_gt(int(_dispatch.adventurers.successes[member].get("E", 0)), 0, member + ": floor 2")


# How far `scenario` explores in `seconds` from `start`, from a fresh labyrinth, in percent over
# every floor, as [played out, averaged]: played, checkpointed once at the end, so exactly; averaged,
# that time settled as the averaged part of an absence.
func _explored_in(scenario: String, start: int, seconds: int) -> Vector2:
	var map_room := PackedInt64Array([start])
	_scenario(scenario, start)
	_check(_no_board(), start + seconds, map_room)
	var played := _gold_explored_materials().y
	_scenario(scenario, start)
	Auto._settle(_dispatch, _no_board(), start + seconds, PackedInt64Array(), PackedInt64Array(), map_room, PackedInt64Array(), "F", true, Auto.LEVEL_UP_SECONDS, UNLOCKED)
	return Vector2(played, _gold_explored_materials().y)


func test_time_averaged_exploring_comes_within_a_quarter_of_playing_the_same_twenty_minutes_before_the_floors_fill() -> void:
	# Each scenario's floors its rank allows, filled, in percent over every floor.
	var full := {"one party, rank F": 200.0, "two parties, rank E": 300.0}
	for scenario: String in full:
		var both := Vector2()
		for start: int in [1_000, 100_003, 200_017, 300_007, 400_009, 500_029]:
			var explored := _explored_in(scenario, start, 1_200)
			assert_lt(explored.x, full[scenario], "%s from %d: played" % [scenario, start])
			assert_lt(explored.y, full[scenario], "%s from %d: averaged" % [scenario, start])
			both += explored
		var ratio := both.y / both.x
		gut.p("%s: explored %.2f of playing (%d against %d)" % [scenario, ratio, both.y, both.x])
		assert_between(ratio, 0.75, 1.25, scenario + ": explored")
