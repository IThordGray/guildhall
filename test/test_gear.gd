extends GutTest

const MainScript: GDScript = preload("res://main.gd")
const SAVE_PATH: String = "user://test_gear_save.cfg"
const OLD_SAVE_PATH: String = "user://test_gear_old_save.cfg"
const SLOTS: Array[String] = ["weapon", "armour", "off_hand", "charm"]

## The game, while a test runs it.
var _main: Control = null


func after_each() -> void:
	# Gone before the save path is the player's again, so no tick of it can save there.
	if _main != null:
		_main.free()
		_main = null
	MainScript.set("save_path", "user://save.cfg")
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(OLD_SAVE_PATH)


# The gear of a guild of all four starters, each in their starter gear.
func _starters_gear() -> Gear:
	return Adventurers.new(["bram", "ilse", "tobin", "maren"]).gear


func test_there_are_73_items_each_in_one_of_four_slots_adding_stats_in_its_quality_band_with_an_icon() -> void:
	assert_eq(Gear.ITEMS.size(), 73)
	assert_eq(Gear.SLOTS.keys(), SLOTS)
	var slots_used := {}
	for item: String in Gear.ITEMS:
		var info: Dictionary = Gear.ITEMS[item]
		var bonus: Dictionary = info["bonus"]
		assert_has(SLOTS, info["slot"], item)
		slots_used[info["slot"]] = true
		assert_true(ResourceLoader.exists("res://assets/items/%s.png" % item), item)
		var total := 0
		for stat: String in bonus:
			assert_has(Adventurers.STATS, stat, item)
			assert_gt(int(bonus[stat]), 0, item)
			total += int(bonus[stat])
		# Every item adds something: Standard +1–2 in all, Fine +2–4, Legendary +4–7.
		match info["quality"]:
			"Standard":
				assert_between(total, 1, 2, item)
			"Fine":
				assert_between(total, 2, 4, item)
			"Legendary":
				assert_between(total, 4, 7, item)
			_:
				fail_test("%s has no known quality" % item)
	assert_eq(slots_used.size(), 4)


func test_every_class_has_a_standard_item_in_each_slot_fine_ones_in_two_and_a_legendary_its_stat_their_largest_bonus() -> void:
	for stat: String in Adventurers.CLASSES:
		var found := {"Standard": {}, "Fine": {}, "Legendary": {}}
		for item: String in Gear.ITEMS:
			var bonus: Dictionary = Gear.ITEMS[item]["bonus"]
			var largest := true
			for other: String in bonus:
				if other != stat and int(bonus[other]) >= int(bonus.get(stat, 0)):
					largest = false
			if bonus.has(stat) and largest:
				found[Gear.ITEMS[item]["quality"]][Gear.ITEMS[item]["slot"]] = true
		var class_name_shown: String = Adventurers.CLASSES[stat]
		assert_eq(found["Standard"].size(), 4, class_name_shown)
		assert_gte(found["Fine"].size(), 2, class_name_shown)
		assert_gte(found["Legendary"].size(), 1, class_name_shown)
	# Standard items add 1–2 in all, Fine 3 and Legendary 6–7, in at most 2 stats.
	var totals := {"Standard": [1, 2], "Fine": [3, 3], "Legendary": [6, 7]}
	for item: String in Gear.ITEMS:
		var bonus: Dictionary = Gear.ITEMS[item]["bonus"]
		var total := 0
		for stat: String in bonus:
			total += int(bonus[stat])
		var band: Array = totals[Gear.ITEMS[item]["quality"]]
		assert_between(total, int(band[0]), int(band[1]), item)
		assert_lte(bonus.size(), 2, item)


func test_goblin_chapel_moonweave_and_night_items_are_fine_or_legendary_and_plain_ones_standard() -> void:
	for item: String in ["goblin_bone_helm", "goblin_shield", "goblin_slayer_blade", "chapel_plate", "chapel_shield", "moonweave_robe", "night_cloak"]:
		assert_ne(Gear.ITEMS[item]["quality"], "Standard", item)
	for item: String in ["iron_cap", "red_tunic", "leather_vest", "short_sword", "belt", "sash"]:
		assert_eq(Gear.ITEMS[item]["quality"], "Standard", item)


func test_a_quarter_of_rank_f_returns_and_half_of_rank_e_ones_bring_an_item() -> void:
	var brought := {"F": 0, "E": 0}
	for roll_seed: int in 4_000:
		for rank: String in brought:
			if not Gear.loot(roll_seed, rank).is_empty():
				brought[rank] += 1
	assert_between(brought["F"], 900, 1_100)
	assert_between(brought["E"], 1_900, 2_100)


func test_rank_d_returns_bring_an_item_more_often_than_rank_e_ones_but_not_always() -> void:
	var brought := {"E": 0, "D": 0}
	for roll_seed: int in 4_000:
		for rank: String in brought:
			var item := Gear.loot(roll_seed, rank)
			if not item.is_empty():
				assert_has(Gear.ITEMS, item)
				brought[rank] += 1
	assert_gt(brought["D"], brought["E"])
	assert_lt(brought["D"], 4_000)


func test_loot_is_standard_80_fine_18_and_legendary_2_percent_of_the_time_drawn_from_that_quality() -> void:
	var by_quality := {"Standard": 0, "Fine": 0, "Legendary": 0}
	var items_seen := {}
	for roll_seed: int in 40_000:
		var item := Gear.loot(roll_seed, "E")
		if item.is_empty():
			continue
		by_quality[Gear.ITEMS[item]["quality"]] += 1
		items_seen[item] = true
	var total: int = by_quality["Standard"] + by_quality["Fine"] + by_quality["Legendary"]
	assert_between(by_quality["Standard"] * 100.0 / total, 78.0, 82.0)
	assert_between(by_quality["Fine"] * 100.0 / total, 16.0, 20.0)
	assert_between(by_quality["Legendary"] * 100.0 / total, 1.5, 2.5)
	# Every item can drop, Legendary ones included.
	assert_eq(items_seen.size(), 73)


# `luck`'s quality odds as [Standard, Fine, Legendary], in whole percent.
func _shares(luck: int) -> Array[int]:
	var shares := Gear.quality_percent(luck)
	return [shares["Standard"], shares["Fine"], shares["Legendary"]]


func test_luck_moves_a_point_of_quality_odds_from_standard_to_fine_a_point_and_one_to_legendary_every_5() -> void:
	assert_eq(_shares(0), [80, 18, 2])
	assert_eq(_shares(4), [76, 22, 2])
	assert_eq(_shares(5), [74, 23, 3])
	assert_eq(_shares(10), [68, 28, 4])
	# Until Standard has none left.
	assert_eq(_shares(90), [0, 80, 20])


func test_luck_adds_a_point_of_loot_chance_a_point_up_to_25_and_better_loot() -> void:
	var brought := {0: 0, 10: 0, 25: 0, 60: 0}
	var rarer := {0: 0, 20: 0}
	for roll_seed: int in 4_000:
		for luck: int in brought:
			if not Gear.loot(roll_seed, "F", luck).is_empty():
				brought[luck] += 1
		for luck: int in rarer:
			var item := Gear.loot(roll_seed, "E", luck)
			if not item.is_empty() and Gear.ITEMS[item]["quality"] != "Standard":
				rarer[luck] += 1
		# Luck never loses an item that would have come without it.
		if not Gear.loot(roll_seed, "F").is_empty():
			assert_false(Gear.loot(roll_seed, "F", 10).is_empty())
	# 25%, 35% and 50% of 4,000 within 2.5 points; past 25 Luck, no more.
	assert_between(brought[0], 900, 1_100)
	assert_between(brought[10], 1_300, 1_500)
	assert_between(brought[25], 1_900, 2_100)
	assert_eq(brought[60], brought[25])
	# Fine or Legendary: 20% of the loot without Luck, 44% with 20 (more of it, too).
	assert_gt(rarer[20], rarer[0] * 2)


func test_the_same_seed_always_brings_the_same_loot() -> void:
	var first: Array[String] = []
	var second: Array[String] = []
	for roll_seed: int in 200:
		first.append(Gear.loot(roll_seed, "E"))
		second.append(Gear.loot(roll_seed, "E"))
	assert_eq(first, second)
	assert_has(first, "")
	assert_gt(first.filter(func(item: String) -> bool: return not item.is_empty()).size(), 50)


func test_a_new_games_stash_holds_six_and_an_item_brought_to_a_full_stash_is_lost() -> void:
	var gear := Gear.new()
	for i: int in 5:
		assert_true(gear.stow("belt"))
	assert_true(gear.stow("night_cloak"))
	assert_eq(gear.stash.size(), 6)
	assert_false(gear.stow("chapel_plate"))
	assert_eq(gear.stash.size(), 6)
	assert_does_not_have(gear.stash, "chapel_plate")
	assert_has(gear.stash, "night_cloak")


func test_wearing_a_stash_item_swaps_it_in_and_puts_the_replaced_one_in_the_stash() -> void:
	var gear := _starters_gear()
	gear.stow("goblin_shield")
	gear.stow("goblin_slayer_blade")
	gear.wear("bram", 1)
	assert_eq(gear.worn["bram"]["weapon"], "goblin_slayer_blade")
	assert_eq(gear.stash, PackedStringArray(["goblin_shield", "short_sword"]))
	# The blade's +4 and his vest's +1.
	assert_eq(gear.bonus("bram", "strength"), 5)
	# And back again: the blade returns to the stash.
	gear.wear("bram", 1)
	assert_eq(gear.worn["bram"]["weapon"], "short_sword")
	assert_eq(gear.stash, PackedStringArray(["goblin_shield", "goblin_slayer_blade"]))
	assert_eq(gear.bonus("bram", "strength"), 2)
	# Into an empty slot, nothing comes back. Anyone wears any item.
	assert_false(gear.worn["maren"].has("off_hand"))
	gear.wear("maren", 0)
	assert_eq(gear.worn["maren"]["off_hand"], "goblin_shield")
	assert_eq(gear.stash, PackedStringArray(["goblin_slayer_blade"]))
	assert_eq(gear.worn["ilse"], Gear.STARTER_GEAR["ilse"])


func test_the_items_that_fit_a_slot_are_found_where_they_are_in_the_stash() -> void:
	var gear := _starters_gear()
	for item: String in ["night_cloak", "sash", "goblin_shield", "forest_cloak"]:
		gear.stow(item)
	assert_eq(gear.fitting("charm"), PackedInt32Array([0, 1, 3]))
	assert_eq(gear.fitting("off_hand"), PackedInt32Array([2]))
	# Nothing in the stash is a weapon.
	assert_eq(gear.fitting("weapon"), PackedInt32Array())
	# Maren wore nothing in her off hand, so wearing the shield brings nothing back.
	gear.wear("maren", 2)
	assert_eq(gear.fitting("charm"), PackedInt32Array([0, 1, 2]))
	assert_eq(gear.fitting("off_hand"), PackedInt32Array())


func test_taking_off_puts_the_item_in_the_stash_and_empties_the_slot_and_wearing_it_puts_it_back() -> void:
	var gear := _starters_gear()
	gear.stow("sash")
	assert_true(gear.take_off("bram", "weapon"))
	assert_false(gear.worn["bram"].has("weapon"))
	assert_eq(gear.stash, PackedStringArray(["sash", "short_sword"]))
	assert_eq(gear.worn["bram"]["charm"], "pilgrim_cloak")
	gear.wear("bram", 1)
	assert_eq(gear.worn["bram"]["weapon"], "short_sword")
	assert_eq(gear.stash, PackedStringArray(["sash"]))


func test_taking_off_is_refused_with_nothing_changed_when_the_stash_is_full_or_the_slot_empty() -> void:
	var gear := _starters_gear()
	assert_false(gear.take_off("maren", "off_hand"))
	assert_eq(gear.stash, PackedStringArray())
	for i: int in gear.stash_cap:
		gear.stow("belt")
	assert_false(gear.take_off("bram", "weapon"))
	assert_eq(gear.worn["bram"]["weapon"], "short_sword")
	assert_eq(gear.stash.size(), 6)
	assert_does_not_have(gear.stash, "short_sword")


func test_loot_to_a_full_stash_sells_the_lowest_quality_of_the_stash_and_the_loot_a_tie_selling_the_loot() -> void:
	var gear := Gear.new()
	gear.stash_cap = 3
	var gold := Gold.new(0)
	# Room: stowed, nothing sold.
	for item: String in ["night_cloak", "belt", "sash"]:
		assert_eq(gear.stow_or_sell(item, gold), "")
	assert_eq(gold.amount, 0)
	# Fine loot: the oldest Standard, the belt, is sold for 3 and the loot goes in at the end.
	assert_eq(gear.stow_or_sell("goblin_shield", gold), "belt")
	assert_eq(gear.stash, PackedStringArray(["night_cloak", "sash", "goblin_shield"]))
	assert_eq(gold.amount, 3)
	# Standard loot ties with the sash: the loot is sold, the stash left as it was.
	assert_eq(gear.stow_or_sell("quiver", gold), "quiver")
	assert_eq(gear.stash, PackedStringArray(["night_cloak", "sash", "goblin_shield"]))
	assert_eq(gold.amount, 6)
	# Legendary loot: the sash goes; then Fine for Legendary, the oldest Fine first, for 15.
	assert_eq(gear.stow_or_sell("chapel_plate", gold), "sash")
	assert_eq(gear.stow_or_sell("moonweave_robe", gold), "night_cloak")
	assert_eq(gear.stash, PackedStringArray(["goblin_shield", "chapel_plate", "moonweave_robe"]))
	assert_eq(gold.amount, 6 + 3 + 15)
	# Fine loot to a stash of Fine and better: the loot is the worst.
	assert_eq(gear.stow_or_sell("night_cloak", gold), "night_cloak")
	assert_eq(gold.amount, 24 + 15)
	# Selling is not income.
	assert_eq(gold.earned, 0)


func test_worn_gear_and_the_stash_survive_save_and_load() -> void:
	var gear := _starters_gear()
	gear.stow("chapel_plate")
	gear.stow("sash")
	gear.wear("maren", 0)
	var file := ConfigFile.new()
	gear.write(file)
	assert_eq(file.save(SAVE_PATH), OK)

	var loaded := Gear.load_or_start(SAVE_PATH)
	assert_eq(loaded.worn, gear.worn)
	assert_eq(loaded.worn["maren"]["armour"], "chapel_plate")
	# Maren's robe went in the same slot, so it took the plate's place in the stash.
	assert_eq(loaded.stash, PackedStringArray(["healers_robe", "sash"]))
	assert_eq(loaded.bonus("maren", "defence"), 4)


func test_the_same_seed_and_luck_always_bring_the_same_loot() -> void:
	var differs := false
	for roll_seed: int in 400:
		assert_eq(Gear.loot(roll_seed, "E", 20), Gear.loot(roll_seed, "E", 20))
		differs = differs or Gear.loot(roll_seed, "E", 20) != Gear.loot(roll_seed, "E")
	# Luck does change what comes.
	assert_true(differs)


func test_sell_all_sells_every_stash_item_legendary_included_for_its_price_and_leaves_worn_gear_alone() -> void:
	var gear := _starters_gear()
	var gold := Gold.new(10)
	var worn := gear.worn.duplicate(true)
	# Standard 3 + 3, Fine 15, Legendary 60.
	gear.stash = PackedStringArray(["iron_cap", "sash", "goblin_shield", "chapel_plate"])
	assert_eq(gear.stash_gold(), 81)
	gear.sell_all(gold)
	assert_eq(gear.stash, PackedStringArray())
	assert_eq(gold.amount, 10 + 81)
	# Its gold is gold held, not gold earned.
	assert_eq(gold.earned, 0)
	assert_false(worn.is_empty())
	assert_eq(gear.worn, worn)


func test_a_stash_item_sells_for_3_15_or_60_gold_by_quality_and_leaves_the_stash_for_good() -> void:
	assert_eq(Gear.SELL_GOLD, {"Standard": 3, "Fine": 15, "Legendary": 60})
	var gear := Gear.new()
	for item: String in ["belt", "night_cloak", "moonweave_robe", "belt"]:
		gear.stow(item)
	var gold := Gold.new(10)
	assert_eq(gear.sell_refusal("night_cloak"), "")
	assert_true(gear.sell("night_cloak", gold))
	assert_eq(gold.amount, 25)
	assert_eq(gear.stash, PackedStringArray(["belt", "moonweave_robe", "belt"]))
	assert_true(gear.sell("moonweave_robe", gold))
	assert_eq(gold.amount, 85)
	# One of two the same sells one.
	assert_true(gear.sell("belt", gold))
	assert_eq(gold.amount, 88)
	assert_eq(gear.stash, PackedStringArray(["belt"]))
	assert_true(gear.sell("belt", gold))
	assert_eq(gold.amount, 91)
	assert_eq(gear.stash, PackedStringArray())


func test_a_worn_item_cannot_be_sold_until_taken_off() -> void:
	var gear := _starters_gear()
	var gold := Gold.new(10)
	assert_eq(gear.sell_refusal("short_sword"), "Not in the stash")
	assert_false(gear.sell("short_sword", gold))
	assert_eq(gold.amount, 10)
	assert_eq(gear.worn["bram"]["weapon"], "short_sword")
	assert_true(gear.take_off("bram", "weapon"))
	assert_true(gear.sell("short_sword", gold))
	assert_eq(gold.amount, 13)
	assert_eq(gear.stash, PackedStringArray())


func test_slots_are_weapon_armour_off_hand_and_charm_and_each_item_keeps_its_bonus_and_its_old_slot_as_its_layer() -> void:
	assert_eq(Gear.SLOTS, {"weapon": "Weapon", "armour": "Armour", "off_hand": "Off-hand", "charm": "Charm"})
	# Each old slot: the new slot its items go in, and its items.
	var old_slots := {
		"head": ["armour", ["iron_cap", "goblin_bone_helm", "scouts_hood", "moss_hood", "pointed_hat", "silver_circlet", "falcon_hood", "golden_circlet"]],
		"clothes": ["armour", ["red_tunic", "leather_jerkin", "apprentice_robe", "moonweave_robe", "healers_robe", "sunweave_robe", "shadow_jerkin", "minstrels_doublet", "motley_tunic"]],
		"armour": ["armour", ["leather_vest", "rangers_vest", "chain_shirt", "chapel_plate", "studded_vest", "bearskin_vest", "bronze_cuirass"]],
		"belt": ["charm", ["belt", "sash", "green_sash", "wrestlers_belt", "troll_hide_belt"]],
		"weapon": ["weapon", ["short_sword", "goblin_slayer_blade", "oak_staff", "moonherb_staff", "hunting_bow", "bell_mace", "broadsword", "long_knife", "nightfang", "longbow", "hawk_bow", "starwood_bow", "blessed_mace", "wardens_mace", "knotted_club", "giants_maul", "rapier", "gilt_dagger"]],
		"off_hand": ["off_hand", ["round_shield", "goblin_shield", "chapel_shield", "spiked_buckler", "parrying_buckler", "lookouts_buckler", "rune_buckler", "prayer_shield", "oxhide_shield", "banner_shield", "horseshoe_buckler", "gilded_buckler"]],
		"back": ["charm", ["red_cloak", "night_cloak", "forest_cloak", "pilgrim_cloak", "quiver", "velvet_cloak", "fortune_cloak"]],
		"neck": ["charm", ["moonstone_amulet", "owl_pendant", "sages_amulet", "prayer_beads", "saints_medallion", "iron_torc", "four_leaf_amulet"]],
	}
	var counted := 0
	for layer: String in old_slots:
		for item: String in old_slots[layer][1]:
			assert_eq([Gear.ITEMS[item]["slot"], Gear.ITEMS[item]["layer"]], [old_slots[layer][0], layer], item)
			counted += 1
	assert_eq(counted, Gear.ITEMS.size())
	# Their bonuses are as they were.
	assert_eq(Gear.ITEMS["chapel_plate"]["bonus"], {"defence": 4, "spirit": 2})
	assert_eq(Gear.ITEMS["moonstone_amulet"]["bonus"], {"luck": 2})
	assert_eq(Gear.ITEMS["night_cloak"]["bonus"], {"agility": 3})
	assert_eq(Gear.ITEMS["moonweave_robe"]["bonus"], {"mind": 4, "spirit": 3})


func test_old_slot_gear_keeps_the_highest_bonus_total_in_each_new_slot_a_tie_going_to_the_earlier_old_slot() -> void:
	# The chain shirt's +2 beats the cap's +1, though the head comes first. The belt's +2 ties the
	# amulet's: the belt, the earlier old slot, stays.
	var fitted := Gear.fit_to_slots({"head": "iron_cap", "armour": "chain_shirt", "weapon": "short_sword", "neck": "moonstone_amulet", "belt": "belt"})
	assert_eq(fitted["worn"], {"weapon": "short_sword", "armour": "chain_shirt", "charm": "belt"})
	assert_eq(fitted["left"], PackedStringArray(["iron_cap", "moonstone_amulet"]))
	# A tie of +1s with the back listed before the belt: the belt still stays.
	fitted = Gear.fit_to_slots({"back": "quiver", "belt": "sash"})
	assert_eq(fitted["worn"], {"charm": "sash"})
	assert_eq(fitted["left"], PackedStringArray(["quiver"]))
	# Gear already in the four slots stays as it is, nothing left over.
	fitted = Gear.fit_to_slots(Gear.STARTER_GEAR["tobin"])
	assert_eq(fitted["worn"], Gear.STARTER_GEAR["tobin"])
	assert_eq(fitted["left"], PackedStringArray())


func test_a_new_games_starters_wear_only_their_best_item_for_each_slot_and_the_stash_starts_empty() -> void:
	var adventurers := Adventurers.new()
	assert_eq(adventurers.gear.worn, {
		"bram": {"weapon": "short_sword", "armour": "studded_vest", "off_hand": "banner_shield", "charm": "pilgrim_cloak"},
		"tobin": {"weapon": "hunting_bow", "armour": "scouts_hood", "off_hand": "parrying_buckler", "charm": "quiver"},
	})
	assert_eq(adventurers.gear.stash, PackedStringArray())


func test_an_old_save_keeps_the_best_worn_item_per_slot_stows_the_rest_selling_what_a_full_stash_has_no_room_for_and_loads_the_same_twice() -> void:
	# A new game as main.tscn saves it, then given the old slots' gear: Bram's three +1s tie for
	# armour and the cap, the head's, stays; Tobin's amulet (+2) beats his quiver (+1) for the charm.
	_open("NewGame")
	_close()
	var file := ConfigFile.new()
	assert_eq(file.load(SAVE_PATH), OK)
	file.set_value("gear", "worn", {
		"bram": {"head": "iron_cap", "clothes": "red_tunic", "armour": "leather_vest", "weapon": "short_sword", "off_hand": "round_shield"},
		"tobin": {"back": "quiver", "neck": "moonstone_amulet", "head": "scouts_hood", "clothes": "leather_jerkin", "weapon": "hunting_bow"},
	})
	# Four Fine items in a stash of 6: two of the four Standard ones left over fit, two are sold.
	var fine := PackedStringArray(["night_cloak", "goblin_shield", "chapel_shield", "moonherb_staff"])
	file.set_value("gear", "stash", fine)
	assert_eq(file.save(OLD_SAVE_PATH), OK)
	var saved_gold := Gold.load_or_start(OLD_SAVE_PATH).amount

	var first := _continue_from(OLD_SAVE_PATH)
	assert_eq(first[0], {
		"bram": {"weapon": "short_sword", "armour": "iron_cap", "off_hand": "round_shield"},
		"tobin": {"weapon": "hunting_bow", "armour": "scouts_hood", "charm": "moonstone_amulet"},
	})
	var stash: PackedStringArray = first[1]
	assert_eq(stash.size(), 6)
	assert_eq(stash.slice(0, 4), fine)
	for item: String in stash.slice(4):
		assert_has(["red_tunic", "leather_vest", "leather_jerkin", "quiver"], item)
	assert_ne(stash[4], stash[5])
	# Sold at the Standard price and counted as sold.
	assert_eq([first[2], first[3]], [2, 6])
	assert_eq(first[4], saved_gold + 6)
	# The left-overs are stowed once: a later tick stows and sells nothing more.
	_main.call("_on_tick")
	assert_eq(_snapshot(), first)
	# The same old save again gives the same.
	_close()
	assert_eq(_continue_from(OLD_SAVE_PATH), first)
	# And the save it wrote loads as it was: nothing more stowed or sold.
	_close()
	_open("Continue")
	assert_eq(_snapshot(), first)


# Opens the game as main.tscn runs it from SAVE_PATH, pressing `choice` on its start screen, which
# checkpoints once.
func _open(choice: String) -> void:
	MainScript.set("save_path", SAVE_PATH)
	if choice == "NewGame":
		DirAccess.remove_absolute(SAVE_PATH)
	var layer := CanvasLayer.new()
	add_child_autofree(layer)
	_main = (load("res://main.tscn") as PackedScene).instantiate() as Control
	layer.add_child(_main)
	(_main.get_node("Start/Menu/Choices/" + choice) as Button).pressed.emit()


func _close() -> void:
	_main.free()
	_main = null


# Continues from a copy of the save at `path`, returning `_snapshot`.
func _continue_from(path: String) -> Array:
	assert_eq(DirAccess.copy_absolute(path, SAVE_PATH), OK)
	_open("Continue")
	return _snapshot()


# What the open game wears and stashes, its sold items and gold, and its gold.
func _snapshot() -> Array:
	var dispatch := _main.get("_dispatch") as Dispatch
	var gear := dispatch.adventurers.gear
	return [gear.worn.duplicate(true), gear.stash.duplicate(), dispatch.sold_items, dispatch.sold_gold, (_main.get("_gold") as Gold).amount]
