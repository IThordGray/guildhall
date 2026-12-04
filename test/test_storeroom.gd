extends GutTest

const Fixtures := preload("res://test/fixtures.gd")
const SAVE_PATH: String = "user://test_storeroom_save.cfg"
const EVERYONE: PackedStringArray = ["bram", "ilse", "tobin", "maren"]

## Loot as it arrives in the tests below: Standard, Fine and Legendary, some of it upgrades for Bram
## alone (moss hood, belt) and some not (pointed hat, red tunic).
const ARRIVING: PackedStringArray = ["pointed_hat", "night_cloak", "moss_hood", "chapel_plate", "red_tunic", "belt", "goblin_shield", "sash"]


func after_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


# A guild of `members`, each in their starter gear, at 1_000.
func _guild(members: PackedStringArray) -> Dispatch:
	var dispatch := Dispatch.new(1_000)
	dispatch.adventurers = Adventurers.new(members)
	return dispatch


# Rules selling `qualities`, with Keep upgrades `keep_upgrades`.
func _rules(qualities: Array[String], keep_upgrades: bool) -> Storeroom:
	var rules := Storeroom.new()
	for quality: String in qualities:
		rules.set_selling(quality, true)
	rules.keep_upgrades = keep_upgrades
	return rules


# A seed with which Bram alone on Rats in the cellar brings an item of `quality`.
func _seed_bringing(dispatch: Dispatch, quality: String) -> int:
	var luck := dispatch.party_stat(["bram"], "luck")
	for roll_seed: int in 100_000:
		var item := Gear.loot(roll_seed, "F", luck)
		if not item.is_empty() and Gear.ITEMS[item]["quality"] == quality:
			return roll_seed
	fail_test("no seed found")
	return -1


# The stash, gold held and what was sold of `dispatch`, once each of `items` has arrived.
func _after_arriving(dispatch: Dispatch, items: PackedStringArray) -> Array:
	for item: String in items:
		dispatch.stow_loot(item)
	return [dispatch.adventurers.gear.stash, dispatch.gold.amount, dispatch.sold_items, dispatch.sold_gold]


func test_the_rules_default_to_keep_standard_keep_fine_and_keep_upgrades_on_so_different_items_arrive_exactly_as_without_a_storeroom() -> void:
	var defaults := Storeroom.new()
	assert_eq(defaults.selling, PackedStringArray())
	assert_true(defaults.keep_upgrades)
	var without := _guild(["bram"])
	without.adventurers.gear.stash_cap = 3
	var with_defaults := _guild(["bram"])
	with_defaults.adventurers.gear.stash_cap = 3
	with_defaults.storeroom = defaults
	var kept := _after_arriving(with_defaults, ARRIVING)
	assert_eq(kept, _after_arriving(without, ARRIVING))
	# The stash filled and the full-stash rule sold the rest.
	assert_eq(kept[0].size(), 3)
	assert_eq(kept[2], ARRIVING.size() - 3)


func test_an_item_is_an_upgrade_when_its_bonus_total_beats_what_at_least_one_adventurer_wears_in_that_slot_an_empty_slot_counting_as_0() -> void:
	# Bram wears a studded vest (+1) and Tobin a scout's hood (+1) as armour; Bram's cloak is off, so
	# he wears no charm; a tunic is armour +1.
	var gear := Adventurers.new(["bram", "tobin"]).gear
	gear.worn["bram"].erase("charm")
	assert_true(Storeroom.is_upgrade("moss_hood", gear))
	assert_false(Storeroom.is_upgrade("pointed_hat", gear))
	assert_true(Storeroom.is_upgrade("sash", gear))
	assert_false(Storeroom.is_upgrade("red_tunic", gear))
	# Better than what one wears is enough, though the other wears better.
	gear.worn["tobin"]["armour"] = "goblin_bone_helm"
	assert_true(Storeroom.is_upgrade("moss_hood", gear))
	gear.worn["bram"]["armour"] = "goblin_bone_helm"
	assert_false(Storeroom.is_upgrade("moss_hood", gear))


func test_loot_a_rule_sells_is_sold_on_return_at_its_armory_price_and_counted_though_the_stash_has_room() -> void:
	var dispatch := _guild(["bram"])
	dispatch.storeroom = _rules(["Standard"], false)
	var stash := dispatch.adventurers.gear.stash.duplicate()
	assert_true(dispatch.send("rats", Fixtures.party(dispatch, ["bram"]), _seed_bringing(dispatch, "Standard"), 1_000))
	dispatch.checkpoint(1_002)
	assert_eq(dispatch.adventurers.gear.stash, stash)
	assert_eq([dispatch.sold_items, dispatch.sold_gold], [1, 3])
	# Its price is gold held, not gold earned.
	assert_eq(dispatch.gold.amount - dispatch.gold.earned, 3)
	# Fine, which the rules keep, goes into the stash.
	var fine_seed := _seed_bringing(dispatch, "Fine")
	assert_true(dispatch.send("rats", Fixtures.party(dispatch, ["bram"]), fine_seed, 2_000))
	dispatch.checkpoint(2_002)
	assert_eq(dispatch.adventurers.gear.stash.size(), stash.size() + 1)
	assert_eq(dispatch.adventurers.gear.stash[-1], Gear.loot(fine_seed, "F", dispatch.party_stat(["bram"], "luck")))
	assert_eq([dispatch.sold_items, dispatch.sold_gold], [1, 3])


func test_with_keep_upgrades_on_an_upgrade_of_a_sold_quality_is_kept_a_non_upgrade_sold_and_legendary_kept_by_its_default_rule() -> void:
	var dispatch := _guild(["bram"])
	dispatch.storeroom = _rules(["Standard", "Fine"], true)
	# His cloak off, Bram wears no charm.
	dispatch.adventurers.gear.worn["bram"].erase("charm")
	var after := _after_arriving(dispatch, ARRIVING)
	# Moss hood (+2 over his vest), belt and sash (nothing worn there), goblin shield (+3 over his
	# banner shield) and night cloak (nothing on his back) are upgrades; the chapel plate is
	# Legendary, which the rules keep by default.
	assert_eq(after[0], PackedStringArray(["night_cloak", "moss_hood", "chapel_plate", "belt", "goblin_shield", "sash"]))
	# The pointed hat and red tunic, no better than his, are sold.
	assert_eq(after.slice(1), [3 + 3, 2, 6])
	# With Keep upgrades off, only the Legendary stays, by its rule.
	var off := _guild(["bram"])
	off.storeroom = _rules(["Standard", "Fine"], false)
	assert_eq(_after_arriving(off, ARRIVING)[0], PackedStringArray(["chapel_plate"]))
	assert_eq(off.sold_items, ARRIVING.size() - 1)


func test_a_kept_item_still_goes_through_the_full_stash_rule() -> void:
	# Standard sells; a Fine item arriving to a stash full of Standard items is kept, and the oldest
	# Standard in the stash is sold to make room, as without a Storeroom.
	var dispatch := _guild(["bram"])
	dispatch.storeroom = _rules(["Standard"], false)
	dispatch.adventurers.gear.stash_cap = 2
	dispatch.adventurers.gear.stash = PackedStringArray(["iron_cap", "sash"])
	dispatch.stow_loot("night_cloak")
	assert_eq(dispatch.adventurers.gear.stash, PackedStringArray(["sash", "night_cloak"]))
	assert_eq([dispatch.sold_items, dispatch.sold_gold], [1, 3])


func test_the_rules_and_what_the_player_has_seen_sold_survive_save_and_load_and_a_save_from_before_gets_the_defaults() -> void:
	var rules := _rules(["Fine"], false)
	rules.see(4, 30)
	var file := ConfigFile.new()
	rules.write(file)
	assert_eq(file.save(SAVE_PATH), OK)
	var loaded := Storeroom.load_or_start(SAVE_PATH)
	assert_eq(loaded.selling, PackedStringArray(["Fine"]))
	assert_false(loaded.keep_upgrades)
	assert_eq([loaded.seen_items, loaded.seen_gold], [4, 30])
	# Back to Keep, saved too.
	loaded.set_selling("Fine", false)
	var again := ConfigFile.new()
	loaded.write(again)
	assert_eq(again.save(SAVE_PATH), OK)
	assert_eq(Storeroom.load_or_start(SAVE_PATH).selling, PackedStringArray())
	# A save from before the Storeroom's rules.
	var old := ConfigFile.new()
	old.set_value("dispatch", "checked_at", 1_000)
	assert_eq(old.save(SAVE_PATH), OK)
	var from_old := Storeroom.load_or_start(SAVE_PATH)
	assert_eq(from_old.selling, PackedStringArray())
	assert_true(from_old.keep_upgrades)
	assert_eq([from_old.seen_items, from_old.seen_gold], [0, 0])


func test_each_quality_set_to_sell_sells_its_arriving_items_and_the_others_are_kept() -> void:
	var arriving := PackedStringArray(["pointed_hat", "silver_circlet", "moonweave_robe"])
	var kept_with: Dictionary[String, PackedStringArray] = {
		"Standard": ["silver_circlet", "moonweave_robe"],
		"Fine": ["pointed_hat", "moonweave_robe"],
		"Legendary": ["pointed_hat", "silver_circlet"],
	}
	var prices: Dictionary[String, int] = {"Standard": 3, "Fine": 15, "Legendary": 60}
	for quality: String in kept_with:
		var dispatch := _guild(["bram"])
		dispatch.storeroom = _rules([quality], false)
		var after := _after_arriving(dispatch, arriving)
		assert_eq(after[0], kept_with[quality], quality)
		assert_eq(after.slice(2), [1, prices[quality]], quality)


func test_keep_upgrades_keeps_an_upgrade_of_a_quality_set_to_sell_and_with_it_off_the_upgrade_sells() -> void:
	# A chapel plate (+6) beats Bram's iron cap (+1).
	var on := _guild(["bram"])
	on.storeroom = _rules(["Legendary"], true)
	assert_eq(_after_arriving(on, ["chapel_plate"]), [PackedStringArray(["chapel_plate"]), 0, 0, 0])
	var off := _guild(["bram"])
	off.storeroom = _rules(["Legendary"], false)
	assert_eq(_after_arriving(off, ["chapel_plate"]), [PackedStringArray(), 60, 1, 60])


func test_an_arriving_item_sells_once_the_stash_holds_copies_of_it_an_upgrade_included_and_other_items_are_kept() -> void:
	assert_eq(Storeroom.new().copies, 2)
	# Twelve moss hoods, each an upgrade over Bram's iron cap, with every quality kept and Keep
	# upgrades on; then a sash, a different item.
	var arriving := PackedStringArray()
	for i: int in 12:
		arriving.append("moss_hood")
	arriving.append("sash")
	for copies: int in [1, 2, 9]:
		var dispatch := _guild(["bram"])
		dispatch.adventurers.gear.stash_cap = 100
		var rules := Storeroom.new()
		rules.copies = copies
		dispatch.storeroom = rules
		var after := _after_arriving(dispatch, arriving)
		var kept := PackedStringArray()
		for i: int in copies:
			kept.append("moss_hood")
		kept.append("sash")
		assert_eq(after[0], kept, str(copies))
		assert_eq(after.slice(2), [12 - copies, 3 * (12 - copies)], str(copies))


func test_the_qualities_and_copies_survive_save_and_load_and_a_save_from_before_gets_2_copies() -> void:
	var rules := _rules(["Standard", "Legendary"], true)
	rules.copies = 7
	var file := ConfigFile.new()
	rules.write(file)
	assert_eq(file.save(SAVE_PATH), OK)
	var loaded := Storeroom.load_or_start(SAVE_PATH)
	assert_eq(loaded.selling, PackedStringArray(["Standard", "Legendary"]))
	assert_eq(loaded.copies, 7)
	# A save from before Copies and the Legendary rule.
	var old := ConfigFile.new()
	old.set_value("storeroom", "selling", PackedStringArray(["Fine"]))
	old.set_value("storeroom", "keep_upgrades", true)
	assert_eq(old.save(SAVE_PATH), OK)
	var from_old := Storeroom.load_or_start(SAVE_PATH)
	assert_eq(from_old.selling, PackedStringArray(["Fine"]))
	assert_eq(from_old.copies, 2)


# --- Away ---


# Bram and Tobin on Safe and Ilse and Maren on Bold from 1_000 with a fresh board of three slots and
# room in the stash for everything, their rules `rules`.
func _two_auto_parties(rules: Storeroom) -> Array:
	# The same party names each time.
	seed(7)
	var dispatch := _guild(EVERYONE)
	var parties := dispatch.adventurers.parties
	assert_true(parties.move("ilse", Parties.NEW_PARTY, dispatch))
	assert_true(parties.move("maren", parties.party_of("ilse"), dispatch))
	parties.set_order(parties.party_of("bram"), Parties.QUESTS)
	parties.set_order(parties.party_of("ilse"), Parties.QUESTS)
	parties.set_mode(parties.party_of("ilse"), Parties.BOLD)
	dispatch.adventurers.gear.stash_cap = 100_000
	dispatch.storeroom = rules
	var board := Board.new()
	board.reception_slots = 3
	board.refill(dispatch, 1_000, PackedInt64Array())
	return [dispatch, board]


func _saved(dispatch: Dispatch, board: Board) -> String:
	var file := ConfigFile.new()
	dispatch.gold.write(file)
	dispatch.write(file)
	board.write(file)
	return file.encode_to_text()


# Whether `stash` holds anything but Legendary items.
func _holds_below_legendary(stash: PackedStringArray) -> bool:
	for item: String in stash:
		if Gear.ITEMS[item]["quality"] != "Legendary":
			return true
	return false


func test_with_rules_set_to_sell_one_checkpoint_after_hours_away_gives_exactly_what_checkpointing_every_second_gives() -> void:
	var end := 1_000 + Auto.REPLAY_SECONDS
	var away: Array = _two_auto_parties(_rules(["Standard", "Fine"], false))
	Auto.checkpoint(away[0], away[1], end, PackedInt64Array())
	var once := _saved(away[0], away[1])
	var watched: Array = _two_auto_parties(_rules(["Standard", "Fine"], false))
	for second: int in range(1_000, end + 1):
		Auto.checkpoint(watched[0], watched[1], second, PackedInt64Array())
	assert_eq(_saved(watched[0], watched[1]), once)
	# What Auto's quests brought, the rules sold as it arrived.
	var dispatch: Dispatch = watched[0]
	assert_gt(dispatch.sold_items, 10)
	assert_false(_holds_below_legendary(dispatch.adventurers.gear.stash))


func test_with_rules_set_to_sell_a_long_absence_sells_the_averaged_loot_and_settles_the_same_whatever_the_global_generator_gives() -> void:
	var end := 1_000 + 7 * 86_400
	var results: Array[String] = []
	var dispatch: Dispatch
	for global_seed: int in [1, 2]:
		var guild: Array = _two_auto_parties(_rules(["Standard", "Fine"], false))
		dispatch = guild[0]
		seed(global_seed)
		Auto.checkpoint(dispatch, guild[1], end, PackedInt64Array())
		results.append(_saved(dispatch, guild[1]))
	assert_eq(results[0], results[1])
	# The same absence with the defaults keeps all it brings but copies past 2: the rules sold, besides
	# those copies, every item kept but the Legendary ones, at their prices.
	var guild: Array = _two_auto_parties(Storeroom.new())
	var kept: Dispatch = guild[0]
	Auto.checkpoint(kept, guild[1], end, PackedInt64Array())
	var legendary := PackedStringArray()
	var gold := 0
	for item: String in kept.adventurers.gear.stash:
		if Gear.ITEMS[item]["quality"] == "Legendary":
			legendary.append(item)
		else:
			gold += Gear.price(item)
	assert_eq(dispatch.adventurers.gear.stash, legendary)
	assert_eq([dispatch.sold_items, dispatch.sold_gold], [kept.sold_items + kept.adventurers.gear.stash.size() - legendary.size(), kept.sold_gold + gold])
	assert_gt(dispatch.sold_items, 100)


func test_a_long_absences_averaged_loot_sells_exactly_as_the_same_items_arriving_one_by_one_copies_included() -> void:
	var end := 1_000 + 7 * 86_400
	# Without rules and with room for all, the stash holds every item the absence brings, in order.
	var all: Array = _two_auto_parties(null)
	var before := (all[0] as Dispatch).adventurers.gear.stash.size()
	Auto.checkpoint(all[0], all[1], end, PackedInt64Array())
	var brought := (all[0] as Dispatch).adventurers.gear.stash.slice(before)
	assert_gt(brought.size(), 100)
	# Standard sells unless it is an upgrade, and one copy of each item is kept.
	var away: Array = _two_auto_parties(_by_copies(1))
	Auto.checkpoint(away[0], away[1], end, PackedInt64Array())
	var averaged: Dispatch = away[0]
	var one_by_one := _guild(EVERYONE)
	one_by_one.adventurers.gear.stash_cap = 100_000
	one_by_one.storeroom = _by_copies(1)
	_after_arriving(one_by_one, brought)
	assert_eq(averaged.adventurers.gear.stash.slice(before), one_by_one.adventurers.gear.stash)
	assert_eq([averaged.sold_items, averaged.sold_gold], [one_by_one.sold_items, one_by_one.sold_gold])
	# Copies kept one of each item.
	var kept := averaged.adventurers.gear.stash.slice(before)
	var items := {}
	for item: String in kept:
		items[item] = true
	assert_gt(kept.size(), 0)
	assert_eq(items.size(), kept.size())


# Rules selling Standard, with Keep upgrades on, keeping `copies` copies of each item.
func _by_copies(copies: int) -> Storeroom:
	var rules := _rules(["Standard"], true)
	rules.copies = copies
	return rules
