extends GutTest

const Fixtures := preload("res://test/fixtures.gd")

## The starters' Potentials, which Outfit aims at by default: Bram a Fighter, Ilse a Mage, Tobin a
## Rogue, Maren a Cleric. In their starter gear each is the class of their Potential.

const EVERYONE: PackedStringArray = ["bram", "ilse", "tobin", "maren"]
const SAVE_PATH: String = "user://test_outfit_save.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


# A guild of all four starters, in their starter gear, at 1_000, with room in the stash.
func _guild() -> Dispatch:
	var dispatch := Dispatch.new(1_000)
	dispatch.adventurers = Adventurers.new(EVERYONE)
	dispatch.adventurers.gear.stash_cap = 100
	return dispatch


# Puts `items` into `dispatch`'s stash, in that order.
func _stash(dispatch: Dispatch, items: Array[String]) -> void:
	for item: String in items:
		assert_true(dispatch.adventurers.gear.stow(item))


# A seed with which a party with `luck` in all back from a quest of `rank` brings no loot.
func _no_loot_seed(rank: String, luck: int) -> int:
	for roll_seed: int in 1_000:
		if Gear.loot(roll_seed, rank, luck).is_empty():
			return roll_seed
	fail_test("no seed found")
	return -1


# `gear` as saved now, a copy that later changes to it leave alone.
func _gear_saved(gear: Gear) -> ConfigFile:
	var file := ConfigFile.new()
	gear.write(file)
	var saved := ConfigFile.new()
	assert_eq(saved.parse(file.encode_to_text()), OK)
	return saved


# Sends `members` of `dispatch` as a party of their own on `quest` at `at`, bringing no loot.
func _send(dispatch: Dispatch, members: PackedStringArray, quest: String, at: int) -> void:
	var party: PackedStringArray = Fixtures.party(dispatch, members)
	var roll_seed := _no_loot_seed(Dispatch.QUESTS[quest]["rank"], dispatch.party_stat(party, "luck"))
	assert_true(dispatch.send(quest, party, roll_seed, at))


func test_choosing_outfit_toward_is_the_potential_by_default_or_any_class_set() -> void:
	var adventurers := _guild().adventurers
	# Without his buckler Tobin's gear makes him a Ranger; his Potential is Rogue.
	assert_true(adventurers.gear.take_off("tobin", "off_hand"))
	assert_eq(adventurers.title("tobin"), "Ranger")
	assert_eq(Outfit.target_title(adventurers, "tobin"), "Rogue")
	adventurers.gear.toward["tobin"] = "Mage"
	assert_eq(Outfit.target_title(adventurers, "tobin"), "Mage")
	adventurers.gear.toward["tobin"] = "Bard"
	assert_eq(Outfit.target_title(adventurers, "tobin"), "Bard")


func test_choosing_an_items_score_counts_its_bonus_in_the_class_stat_twice_and_its_others_once() -> void:
	# Moonweave robe: Mind +4, Spirit +3. Goblin-slayer blade: Strength +4, Agility +2.
	# A Mage's Mind, a Cleric's Spirit, a Fighter's Strength, a Rogue's Agility, a Bard's Presence.
	assert_eq(Outfit.score("moonweave_robe", "mind"), 11)
	assert_eq(Outfit.score("moonweave_robe", "spirit"), 10)
	assert_eq(Outfit.score("moonweave_robe", "strength"), 7)
	assert_eq(Outfit.score("goblin_slayer_blade", "agility"), 8)
	assert_eq(Outfit.score("goblin_slayer_blade", "strength"), 10)
	assert_eq(Outfit.score("goblin_slayer_blade", "presence"), 6)


func test_choosing_a_rogue_outfitted_toward_mage_takes_the_mind_staff_over_the_higher_total_agility_blade() -> void:
	# The staff adds 3 in all, Mind; the blade 6, Agility among them. Toward Mage both score 6, and
	# the tie goes to the staff, earlier in the stash; toward Rogue, his Potential, the blade scores 8.
	var own := _guild()
	_stash(own, ["moonherb_staff", "goblin_slayer_blade"])
	Outfit.outfit(own.adventurers, ["tobin"])
	assert_eq(own.adventurers.gear.worn["tobin"]["weapon"], "goblin_slayer_blade")
	var mage := _guild()
	_stash(mage, ["moonherb_staff", "goblin_slayer_blade"])
	mage.adventurers.gear.toward["tobin"] = "Mage"
	Outfit.outfit(mage.adventurers, ["tobin"])
	assert_eq(mage.adventurers.gear.worn["tobin"]["weapon"], "moonherb_staff")
	assert_eq(mage.adventurers.gear.stash, PackedStringArray(["hunting_bow", "goblin_slayer_blade"]))


func test_choosing_by_default_aims_at_the_potential_not_the_class_gear_makes() -> void:
	# Tobin is outfitted toward his Potential, Rogue: the forest cloak (Agility
	# +2: 4) beats his quiver (Perception +1: 1). Toward Ranger both would score 2 and he would keep
	# the quiver.
	var dispatch := _guild()
	_stash(dispatch, ["forest_cloak"])
	Outfit.outfit(dispatch.adventurers, ["tobin"])
	assert_eq(dispatch.adventurers.gear.worn["tobin"]["charm"], "forest_cloak")
	var ranger := _guild()
	_stash(ranger, ["forest_cloak"])
	ranger.adventurers.gear.toward["tobin"] = "Ranger"
	Outfit.outfit(ranger.adventurers, ["tobin"])
	assert_eq(ranger.adventurers.gear.worn["tobin"]["charm"], "quiver")


func test_choosing_a_saved_title_that_is_no_class_now_loads_as_the_potential() -> void:
	var old := ConfigFile.new()
	old.set_value("gear", "worn", {"tobin": {"weapon": "hunting_bow"}, "ilse": {"weapon": "oak_staff"}})
	old.set_value("gear", "toward", {"tobin": "Scout", "ilse": "Mage"})
	assert_eq(old.save(SAVE_PATH), OK)
	var loaded := Gear.load_or_start(SAVE_PATH)
	assert_eq(loaded.toward, {"ilse": "Mage"} as Dictionary[String, String])


func test_choosing_outfit_toward_and_pins_are_saved_and_an_old_save_has_own_titles_and_no_pins() -> void:
	var gear := _guild().adventurers.gear
	gear.toward["tobin"] = "Mage"
	gear.pin("tobin", "weapon", true)
	gear.pin("bram", "charm", true)
	gear.outfit_on_return = true
	var file := ConfigFile.new()
	gear.write(file)
	assert_eq(file.save(SAVE_PATH), OK)
	var loaded := Gear.load_or_start(SAVE_PATH)
	assert_eq(loaded.toward, {"tobin": "Mage"} as Dictionary[String, String])
	assert_true(loaded.pinned("tobin", "weapon"))
	assert_true(loaded.pinned("bram", "charm"))
	assert_false(loaded.pinned("tobin", "armour"))
	assert_true(loaded.outfit_on_return)
	# A save from before Outfit: gear worn and a stash, nothing else.
	var old := ConfigFile.new()
	old.set_value("gear", "worn", {"tobin": {"weapon": "hunting_bow"}})
	old.set_value("gear", "stash", PackedStringArray(["sash"]))
	assert_eq(old.save(SAVE_PATH), OK)
	var from_old := Gear.load_or_start(SAVE_PATH)
	assert_eq(from_old.worn["tobin"]["weapon"], "hunting_bow")
	assert_true(from_old.toward.is_empty())
	assert_true(from_old.pins.is_empty())
	assert_false(from_old.outfit_on_return)


func test_choosing_someone_who_leaves_the_guild_takes_their_outfit_toward_and_pins_with_them() -> void:
	var dispatch := _guild()
	var gear := dispatch.adventurers.gear
	gear.toward["tobin"] = "Mage"
	gear.pin("tobin", "weapon", true)
	gear.toward["bram"] = "Rogue"
	assert_true(dispatch.dismiss("tobin"))
	assert_false(gear.toward.has("tobin"))
	assert_false(gear.pinned("tobin", "weapon"))
	assert_eq(gear.toward["bram"], "Rogue")


func test_choosing_a_pinned_slot_keeps_its_item_through_an_outfit_and_unpinned_it_takes_the_best() -> void:
	var dispatch := _guild()
	var gear := dispatch.adventurers.gear
	_stash(dispatch, ["moonherb_staff", "apprentice_robe"])
	gear.toward["tobin"] = "Mage"
	gear.pin("tobin", "weapon", true)
	Outfit.outfit(dispatch.adventurers, ["tobin"])
	# The pinned bow stays; his hood (Perception +1: 1) still gives way to the robe (Mind +1: 2).
	assert_eq(gear.worn["tobin"]["weapon"], "hunting_bow")
	assert_eq(gear.worn["tobin"]["armour"], "apprentice_robe")
	assert_eq(gear.stash, PackedStringArray(["moonherb_staff", "scouts_hood"]))
	gear.pin("tobin", "weapon", false)
	assert_false(gear.pinned("tobin", "weapon"))
	Outfit.outfit(dispatch.adventurers, ["tobin"])
	assert_eq(gear.worn["tobin"]["weapon"], "moonherb_staff")


# Bram, toward Paladin, in the chapel shield (Paladin 5); Tobin, toward Cleric, in the goblin shield
# (Paladin 6, Cleric 3); a second chapel shield in the stash (Paladin 5, Cleric 4).
func _shields() -> Dispatch:
	var dispatch := _guild()
	var gear := dispatch.adventurers.gear
	gear.worn["bram"]["off_hand"] = "chapel_shield"
	gear.worn["tobin"]["off_hand"] = "goblin_shield"
	gear.toward["bram"] = "Paladin"
	gear.toward["tobin"] = "Cleric"
	_stash(dispatch, ["chapel_shield"])
	return dispatch


func test_outfit_puts_what_a_swap_replaces_back_in_the_stash_where_someone_before_in_roster_order_takes_it() -> void:
	# Bram first: the chapel shield scores no more than his own. Tobin takes it; his goblin shield goes
	# to the stash, and on the next round Bram takes that.
	var dispatch := _shields()
	Outfit.outfit(dispatch.adventurers, ["bram", "tobin"])
	var gear := dispatch.adventurers.gear
	assert_eq(gear.worn["bram"]["off_hand"], "goblin_shield")
	assert_eq(gear.worn["tobin"]["off_hand"], "chapel_shield")
	assert_eq(gear.stash, PackedStringArray(["chapel_shield"]))


func test_outfit_gives_the_same_result_every_time_for_the_same_state_and_its_plan_says_exactly_that() -> void:
	var results: Array = []
	for each: int in 2:
		var dispatch := _shields()
		_stash(dispatch, ["moonherb_staff", "goblin_slayer_blade", "pilgrim_cloak", "chain_shirt", "night_cloak", "moonweave_robe"])
		var plan := Outfit.plan(dispatch.adventurers, EVERYONE)
		# Working out the plan changes nothing.
		assert_eq(Outfit.plan(dispatch.adventurers, EVERYONE), plan)
		var before := dispatch.adventurers.gear.worn.duplicate(true)
		Outfit.outfit(dispatch.adventurers, EVERYONE)
		var gear := dispatch.adventurers.gear
		# The plan names each slot that changed, as it was and as it is.
		var changed := 0
		for change: Dictionary in plan:
			var adventurer: String = change["adventurer"]
			for slot: String in change["slots"]:
				assert_eq(change["slots"][slot], [before[adventurer].get(slot, ""), gear.worn[adventurer].get(slot, "")])
				changed += 1
		var differing := 0
		for adventurer: String in EVERYONE:
			for slot: String in Gear.SLOTS:
				if before[adventurer].get(slot, "") != gear.worn[adventurer].get(slot, ""):
					differing += 1
		assert_eq(changed, differing)
		assert_gt(changed, 3)
		results.append([gear.worn, gear.stash])
	assert_eq(results[0], results[1])


func test_outfit_plan_lists_who_would_change_with_their_target_each_slots_old_and_new_and_the_stat_gains() -> void:
	var dispatch := _guild()
	_stash(dispatch, ["moonherb_staff", "apprentice_robe"])
	dispatch.adventurers.gear.toward["tobin"] = "Mage"
	dispatch.adventurers.gear.pin("bram", "weapon", true)
	# Ilse, a Mage, takes the staff (6 against her oak staff's 2); Tobin, toward Mage, the robe (2
	# against his hood's 1). Bram, pinned, and Maren take nothing.
	assert_eq(Outfit.plan(dispatch.adventurers, EVERYONE), [
		{"adventurer": "ilse", "toward": "Mage", "slots": {"weapon": ["oak_staff", "moonherb_staff"]}, "gains": {"mind": 2}},
		{"adventurer": "tobin", "toward": "Mage", "slots": {"armour": ["scouts_hood", "apprentice_robe"]}, "gains": {"perception": -1, "mind": 1}},
	] as Array[Dictionary])
	# Nothing to change once done.
	Outfit.outfit(dispatch.adventurers, EVERYONE)
	assert_eq(Outfit.plan(dispatch.adventurers, EVERYONE), [] as Array[Dictionary])


func test_outfit_leaves_no_slot_with_a_lower_score_than_before() -> void:
	var dispatch := _shields()
	var gear := dispatch.adventurers.gear
	gear.toward["ilse"] = "Fighter"
	gear.toward["maren"] = "Ranger"
	gear.pin("bram", "weapon", true)
	_stash(dispatch, ["goblin_slayer_blade", "hunting_bow", "moss_hood", "chain_shirt", "moonweave_robe", "night_cloak", "belt", "pilgrim_cloak", "round_shield", "oak_staff", "chapel_plate", "rangers_vest"])
	var titles := {}
	var before := {}
	var items := gear.stash.size()
	for adventurer: String in EVERYONE:
		items += gear.worn[adventurer].size()
		titles[adventurer] = Outfit.target_title(dispatch.adventurers, adventurer)
		before[adventurer] = gear.worn[adventurer].duplicate()
	Outfit.outfit(dispatch.adventurers, EVERYONE)
	var better := 0
	for adventurer: String in EVERYONE:
		var stat: String = Adventurers.CLASSES.find_key(titles[adventurer])
		for slot: String in Gear.SLOTS:
			var was: String = before[adventurer].get(slot, "")
			var now: String = gear.worn[adventurer].get(slot, "")
			var was_score := 0 if was.is_empty() else Outfit.score(was, stat)
			var now_score := 0 if now.is_empty() else Outfit.score(now, stat)
			assert_gte(now_score, was_score, "%s %s" % [adventurer, slot])
			if now_score > was_score:
				better += 1
			# Nothing left in the stash scores more than what they wear, but in a pinned slot.
			if not gear.pinned(adventurer, slot):
				for index: int in gear.fitting(slot):
					assert_lte(Outfit.score(gear.stash[index], stat), now_score, "%s %s" % [adventurer, slot])
	assert_gt(better, 5)
	# Every item is still somewhere.
	var count := gear.stash.size()
	for adventurer: String in EVERYONE:
		count += gear.worn[adventurer].size()
	assert_eq(count, items)


func test_outfit_takes_in_everyone_who_can_change_gear_now() -> void:
	var dispatch := _guild()
	_send(dispatch, ["bram", "tobin"], "rats", 1_000)
	_stash(dispatch, ["goblin_slayer_blade"])
	assert_eq(Outfit.everyone_home(dispatch), PackedStringArray(["ilse", "maren"]))
	Outfit.by_hand(dispatch)
	var gear := dispatch.adventurers.gear
	# Bram, out, never takes the blade (Fighter 10 against his sword's 2), though first in the roster;
	# Ilse takes it (Mage 6 against her staff's 2).
	assert_eq(gear.worn["bram"]["weapon"], "short_sword")
	assert_eq(gear.worn["ilse"]["weapon"], "goblin_slayer_blade")


func test_outfitting_by_hand_changes_nothing_in_the_save_beyond_what_is_worn_and_stashed() -> void:
	var dispatch := _guild()
	_stash(dispatch, ["goblin_slayer_blade"])
	var gear := dispatch.adventurers.gear
	gear.toward["tobin"] = "Mage"
	gear.pin("bram", "charm", true)
	var before := _gear_saved(gear)
	Outfit.by_hand(dispatch)
	var after := _gear_saved(gear)
	assert_eq(after.get_section_keys("gear"), before.get_section_keys("gear"))
	for key: String in before.get_section_keys("gear"):
		if key in ["worn", "stash"]:
			assert_ne(after.get_value("gear", key), before.get_value("gear", key), key)
		else:
			assert_eq(after.get_value("gear", key), before.get_value("gear", key), key)
	assert_does_not_have(after.get_section_keys("gear"), "outfits_by_hand")


func test_the_outfit_on_return_switch_shows_once_a_storeroom_has_finished_its_second_tier_or_while_it_is_on() -> void:
	var gear := Gear.new()
	# No Storeroom; a tier-1 one from 1_000; its tier 2 due at 1_004.
	assert_false(Outfit.on_return_shown(gear, PackedInt64Array(), 1_010))
	assert_false(Outfit.on_return_shown(gear, PackedInt64Array([1_000]), 1_010))
	assert_false(Outfit.on_return_shown(gear, PackedInt64Array([1_000, 1_004]), 1_003))
	assert_true(Outfit.on_return_shown(gear, PackedInt64Array([1_000, 1_004]), 1_004))
	assert_true(Outfit.on_return_shown(gear, PackedInt64Array([1_000, 1_004, 1_014]), 1_020))
	# A save from when outfits by hand earned the switch: on, it stays shown with no Storeroom; off,
	# its count earns nothing.
	for on: bool in [true, false]:
		var old := ConfigFile.new()
		old.set_value("gear", "worn", {"tobin": {"weapon": "hunting_bow"}})
		old.set_value("gear", "outfits_by_hand", 10)
		old.set_value("gear", "outfit_on_return", on)
		assert_eq(old.save(SAVE_PATH), OK)
		var loaded := Gear.load_or_start(SAVE_PATH)
		assert_eq(loaded.outfit_on_return, on)
		assert_eq(Outfit.on_return_shown(loaded, PackedInt64Array(), 1_010), on)


func test_outfit_on_return_outfits_each_party_coming_home_from_the_stash_and_nobody_else() -> void:
	for on: bool in [false, true]:
		var dispatch := _guild()
		var gear := dispatch.adventurers.gear
		gear.outfit_on_return = on
		_send(dispatch, ["bram", "tobin"], "rats", 1_000)
		_send(dispatch, ["ilse", "maren"], "moonherbs", 1_000)
		_stash(dispatch, ["goblin_slayer_blade", "moonherb_staff"])
		dispatch.checkpoint(1_002)
		# Bram and Tobin are back; Ilse and Maren still out.
		assert_eq(gear.worn["bram"]["weapon"], "goblin_slayer_blade" if on else "short_sword")
		assert_eq(gear.worn["ilse"]["weapon"], "oak_staff")
		dispatch.checkpoint(1_006)
		assert_eq(gear.worn["ilse"]["weapon"], "moonherb_staff" if on else "oak_staff")


func test_outfit_on_return_goes_in_the_order_parties_come_home_whatever_their_party_order() -> void:
	# Ilse and Maren, after Bram and Tobin in party order, are home first and Ilse takes the one staff;
	# Bram and Tobin then find only her oak staff, no better than what they wear.
	var dispatch := _guild()
	var gear := dispatch.adventurers.gear
	gear.outfit_on_return = true
	gear.toward["tobin"] = "Mage"
	gear.toward["ilse"] = "Mage"
	_send(dispatch, ["ilse", "maren"], "rats", 1_000)
	_send(dispatch, ["bram", "tobin"], "well", 1_000)
	assert_eq(dispatch.adventurers.parties.parties[0]["members"], PackedStringArray(["bram", "tobin"]))
	_stash(dispatch, ["moonherb_staff"])
	dispatch.checkpoint(1_010)
	assert_eq(gear.worn["ilse"]["weapon"], "moonherb_staff")
	assert_eq(gear.worn["tobin"]["weapon"], "hunting_bow")


# Everything the guild and board save, as text.
func _saved(dispatch: Dispatch, board: Board) -> String:
	var file := ConfigFile.new()
	dispatch.gold.write(file)
	dispatch.write(file)
	board.write(file)
	return file.encode_to_text()


# Bram and Tobin on Safe and Ilse and Maren on Bold from 1_000, with Outfit on return on, Tobin
# toward Mage and Maren toward Rogue, room for 40 more items and a fresh board of three slots.
func _outfitting_auto_parties() -> Array:
	# The same party names each time.
	seed(7)
	var dispatch := _guild()
	var parties := dispatch.adventurers.parties
	assert_true(parties.move("ilse", Parties.NEW_PARTY, dispatch))
	assert_true(parties.move("maren", parties.party_of("ilse"), dispatch))
	for party: Dictionary in parties.parties:
		parties.set_order(party["id"], Parties.QUESTS)
	parties.set_mode(parties.party_of("ilse"), Parties.BOLD)
	var gear := dispatch.adventurers.gear
	gear.stash_cap = 40
	gear.outfit_on_return = true
	gear.toward["tobin"] = "Mage"
	gear.toward["maren"] = "Rogue"
	var board := Board.new()
	board.reception_slots = 3
	board.refill(dispatch, 1_000, PackedInt64Array())
	return [dispatch, board]


func test_outfit_on_return_after_an_hour_away_gives_exactly_what_checkpointing_every_second_gives() -> void:
	var end := 1_000 + 3_600
	var away: Array = _outfitting_auto_parties()
	var starting_gear: Dictionary = (away[0] as Dispatch).adventurers.gear.worn.duplicate(true)
	Auto.checkpoint(away[0], away[1], end, PackedInt64Array())
	var once := _saved(away[0], away[1])
	var watched: Array = _outfitting_auto_parties()
	for second: int in range(1_000, end + 1):
		Auto.checkpoint(watched[0], watched[1], second, PackedInt64Array())
	assert_eq(_saved(watched[0], watched[1]), once)
	# Returns outfitted them: nothing else changes what they wear.
	var gear := (watched[0] as Dispatch).adventurers.gear
	assert_ne(gear.worn, starting_gear)


func test_outfit_on_return_outfits_each_auto_party_at_the_end_of_the_averaged_part_of_a_long_absence() -> void:
	# Bram and Tobin on Bold through a day's averaged part; Ilse and Maren, Auto off, stay home.
	for on: bool in [false, true]:
		var dispatch := _guild()
		var gear := dispatch.adventurers.gear
		gear.outfit_on_return = on
		gear.toward["tobin"] = "Mage"
		# So Bram, before Tobin in the roster, leaves the staff to him.
		gear.pin("bram", "weapon", true)
		var parties := dispatch.adventurers.parties
		assert_true(parties.move("ilse", Parties.NEW_PARTY, dispatch))
		assert_true(parties.move("maren", parties.party_of("ilse"), dispatch))
		parties.set_order(parties.party_of("bram"), Parties.QUESTS)
		parties.set_mode(parties.party_of("bram"), Parties.BOLD)
		# A staff Tobin wants (Mage 6 against his bow's 2) and a circlet Ilse would (Mage 4 against her
		# hat's 2).
		_stash(dispatch, ["moonherb_staff", "silver_circlet"])
		var board := Board.new()
		board.reception_slots = 3
		board.refill(dispatch, 1_000, PackedInt64Array())
		Auto._settle(dispatch, board, 1_000 + 86_400 - Auto.REPLAY_SECONDS, PackedInt64Array(), PackedInt64Array(), PackedInt64Array(), PackedInt64Array(), "F", true)
		assert_gt(dispatch.tries.size(), 0)
		assert_eq(gear.worn["ilse"]["armour"], "pointed_hat")
		if not on:
			assert_eq(gear.worn["tobin"]["weapon"], "hunting_bow")
			continue
		# A Mage's Mind.
		var weapon_score := Outfit.score(gear.worn["tobin"]["weapon"], "mind")
		assert_gte(weapon_score, Outfit.score("moonherb_staff", "mind"))
		for index: int in gear.fitting("weapon"):
			assert_lte(Outfit.score(gear.stash[index], "mind"), weapon_score)

