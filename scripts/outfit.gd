class_name Outfit
extends RefCounted

## Outfitting: those it takes in wear the best of the stash for the title each one is outfitted
## toward (Gear.toward), so swapping gear between many adventurers is one action. There are no
## classes: worn items make their stats grow faster (Adventurers.growth_chance), so outfitting
## someone toward a title slowly turns them into one.

## An item's score for someone counts each point it adds to the stats of the title they are
## outfitted toward this many times, and each other point once.
const TARGET_WEIGHT: int = 2
## The Storeroom tier that brings the Outfit on return switch: the room takes the chore over.
const ON_RETURN_TIER: int = 2


## The title `adventurer` is outfitted toward: as Gear.toward has it, or else their own title now.
static func target_title(adventurers: Adventurers, adventurer: String) -> String:
	return adventurers.gear.toward.get(adventurer, adventurers.title(adventurer))


## The stats behind `title`: both of a pair title's (Adventurers.PAIR_TITLES), or a stat title's one
## (Adventurers.STAT_TITLES).
static func title_stats(title: String) -> PackedStringArray:
	if Adventurers.PAIR_TITLES.has(title):
		return PackedStringArray(Adventurers.PAIR_TITLES[title])
	return PackedStringArray([Adventurers.STAT_TITLES.find_key(title)])


## `item`'s score for someone outfitted toward a title of `stats`: TARGET_WEIGHT times what it adds
## to those, plus what it adds to the others. An empty slot scores 0.
static func score(item: String, stats: PackedStringArray) -> int:
	var bonus: Dictionary = Gear.ITEMS[item]["bonus"]
	var total := 0
	for stat: String in bonus:
		total += int(bonus[stat]) * (TARGET_WEIGHT if stat in stats else 1)
	return total


## Who the Armory's Outfit takes in: everyone who can change gear now (Dispatch.can_change_gear), in
## roster order.
static func everyone_home(dispatch: Dispatch) -> PackedStringArray:
	var home := PackedStringArray()
	for adventurer: String in dispatch.adventurers.roster:
		if dispatch.can_change_gear(adventurer):
			home.append(adventurer)
	return home


## Outfits everyone home (`everyone_home`), as the Armory's Outfit does.
static func by_hand(dispatch: Dispatch) -> void:
	outfit(dispatch.adventurers, everyone_home(dispatch))


## Whether the Armory shows the Outfit on return switch at `now`: once the guild's Storeroom, its
## tiers reached at `storeroom_tiers` (Hall.tier_times), has reached ON_RETURN_TIER by then, or
## while the switch is on, as a save from before the Storeroom brought it may have it.
static func on_return_shown(gear: Gear, storeroom_tiers: PackedInt64Array, now: int) -> bool:
	return gear.outfit_on_return or Dispatch.tier_at(storeroom_tiers, now) >= ON_RETURN_TIER


## Outfits those of `who` in the guild from the stash, in roster order. Each one's title is fixed
## first (`target_title`). Then, until nothing changes, each of them in roster order, slot by slot
## in Gear.SLOTS order but for those pinned (Gear.pinned), wears the stash item for that slot with
## the highest `score`, a tie going to the one earlier in the stash, if it scores more than what
## they wear there; what it replaces goes back into the stash (Gear.wear), where the others can take
## it. Nobody ends with a lower score in any slot, and the same state always gives the same result.
static func outfit(adventurers: Adventurers, who: PackedStringArray) -> void:
	_wear_best(adventurers.gear, _titles(adventurers, who))


## What `outfit` would change for `who`, worked out on a copy, nothing changed: for each of them whose
## gear would change, in roster order, {"adventurer", "toward": the title they are outfitted toward,
## "slots": {slot: [the item worn there now, the item worn after], "" for none} for each slot that
## changes, in Gear.SLOTS order, "gains": {stat: points it rises or falls by} in Adventurers.STATS
## order, only the stats that change}. Empty when nothing would change.
static func plan(adventurers: Adventurers, who: PackedStringArray) -> Array[Dictionary]:
	var gear := adventurers.gear
	var titles := _titles(adventurers, who)
	var after := Gear.new()
	after.worn = gear.worn.duplicate(true)
	after.stash = gear.stash.duplicate()
	after.pins = gear.pins
	_wear_best(after, titles)
	var changes: Array[Dictionary] = []
	for adventurer: String in titles:
		var slots := {}
		var points := {}
		for slot: String in Gear.SLOTS:
			var was: String = gear.worn[adventurer].get(slot, "")
			var will: String = after.worn[adventurer].get(slot, "")
			if was == will:
				continue
			slots[slot] = [was, will]
			for item: String in [was, will]:
				if item.is_empty():
					continue
				var bonus: Dictionary = Gear.ITEMS[item]["bonus"]
				for stat: String in bonus:
					points[stat] = int(points.get(stat, 0)) + (int(bonus[stat]) if item == will else -int(bonus[stat]))
		if slots.is_empty():
			continue
		var gains := {}
		for stat: String in Adventurers.STATS:
			if int(points.get(stat, 0)) != 0:
				gains[stat] = points[stat]
		changes.append({"adventurer": adventurer, "toward": titles[adventurer], "slots": slots, "gains": gains})
	return changes


# Those of `who` in `adventurers`' roster, in roster order, each with the title they are outfitted
# toward now.
static func _titles(adventurers: Adventurers, who: PackedStringArray) -> Dictionary[String, String]:
	var titles: Dictionary[String, String] = {}
	for adventurer: String in adventurers.roster:
		if adventurer in who:
			titles[adventurer] = target_title(adventurers, adventurer)
	return titles


# Outfits each of `titles`, {adventurer: the title they are outfitted toward}, from `gear`'s stash,
# as `outfit` says.
static func _wear_best(gear: Gear, titles: Dictionary[String, String]) -> void:
	var stats := {}
	for adventurer: String in titles:
		stats[adventurer] = title_stats(titles[adventurer])
	# Each wear raises its slot's score for its wearer, and only they change it, so this ends.
	var changed := true
	while changed:
		changed = false
		for adventurer: String in titles:
			for slot: String in Gear.SLOTS:
				if gear.pinned(adventurer, slot):
					continue
				var worn: String = gear.worn[adventurer].get(slot, "")
				var best := -1
				var best_score := 0 if worn.is_empty() else score(worn, stats[adventurer])
				for index: int in gear.fitting(slot):
					var each := score(gear.stash[index], stats[adventurer])
					if each > best_score:
						best = index
						best_score = each
				if best >= 0:
					gear.wear(adventurer, best)
					changed = true
