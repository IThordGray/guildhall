class_name Gear
extends RefCounted

## What each adventurer wears, and the stash the whole guild shares. An item adds its bonuses to
## the wearer's stats. Anyone can wear any item, and gear never wears out.

## The slots every adventurer has, in the order they are shown, with their names for the player.
const SLOTS: Dictionary[String, String] = {
	"weapon": "Weapon", "armour": "Armour", "off_hand": "Off-hand", "charm": "Charm",
}
## The eight slots saves from before four slots used, in their order. Each is now an item's "layer":
## where on the figure it is drawn (Figures.image), whichever slot it goes in.
const OLD_SLOTS: PackedStringArray = ["head", "clothes", "armour", "belt", "weapon", "off_hand", "back", "neck"]
## How likely a quest's loot is of each quality, in whole percent, from commonest to rarest
## (stand-ins), for a party with no Luck: see `quality_percent`.
const QUALITY_PERCENT: Dictionary[String, int] = {"Standard": 80, "Fine": 18, "Legendary": 2}
## The gold a stash item of each quality sells for (stand-ins).
const SELL_GOLD: Dictionary[String, int] = {"Standard": 3, "Fine": 15, "Legendary": 60}
## The whole-percent chance that a party back from a quest of each rank brings an item (stand-ins).
const LOOT_PERCENT: Dictionary[String, int] = {"F": 25, "E": 50, "D": 75, "C": 90}
## A party's total Luck adds a point to its loot chance per point, at most MOST_LUCK_LOOT_POINTS.
## Each point also moves a point of quality odds from Standard to Fine, and every
## LUCK_PER_LEGENDARY_POINT points one more to Legendary (stand-ins).
const MOST_LUCK_LOOT_POINTS: int = 25
const LUCK_PER_LEGENDARY_POINT: int = 5
## Every item, by the id the save and its icon use, adding stats where its kind leans: a Standard
## item +1–2 in all, a Fine one +2–4, a Legendary one +4–7 (stand-ins). "slot" is the key of SLOTS it
## goes in; "layer", of OLD_SLOTS, where on the figure it is drawn.
const ITEMS: Dictionary[String, Dictionary] = {
	"iron_cap": {"name": "Iron cap", "slot": "armour", "layer": "head", "quality": "Standard", "bonus": {"defence": 1}},
	"goblin_bone_helm": {"name": "Goblin-bone helm", "slot": "armour", "layer": "head", "quality": "Fine", "bonus": {"defence": 2, "strength": 1}},
	"scouts_hood": {"name": "Scout's hood", "slot": "armour", "layer": "head", "quality": "Standard", "bonus": {"perception": 1}},
	"moss_hood": {"name": "Moss hood", "slot": "armour", "layer": "head", "quality": "Standard", "bonus": {"perception": 2}},
	"pointed_hat": {"name": "Pointed hat", "slot": "armour", "layer": "head", "quality": "Standard", "bonus": {"mind": 1}},
	"silver_circlet": {"name": "Silver circlet", "slot": "armour", "layer": "head", "quality": "Fine", "bonus": {"presence": 2, "mind": 1}},
	"falcon_hood": {"name": "Falcon hood", "slot": "armour", "layer": "head", "quality": "Fine", "bonus": {"perception": 2, "agility": 1}},
	"golden_circlet": {"name": "Golden circlet", "slot": "armour", "layer": "head", "quality": "Legendary", "bonus": {"presence": 4, "mind": 2}},
	"red_tunic": {"name": "Red tunic", "slot": "armour", "layer": "clothes", "quality": "Standard", "bonus": {"endurance": 1}},
	"leather_jerkin": {"name": "Leather jerkin", "slot": "armour", "layer": "clothes", "quality": "Standard", "bonus": {"agility": 1}},
	"apprentice_robe": {"name": "Apprentice robe", "slot": "armour", "layer": "clothes", "quality": "Standard", "bonus": {"mind": 1}},
	"moonweave_robe": {"name": "Moonweave robe", "slot": "armour", "layer": "clothes", "quality": "Legendary", "bonus": {"mind": 4, "spirit": 3}},
	"healers_robe": {"name": "Healer's robe", "slot": "armour", "layer": "clothes", "quality": "Standard", "bonus": {"spirit": 1}},
	"sunweave_robe": {"name": "Sunweave robe", "slot": "armour", "layer": "clothes", "quality": "Legendary", "bonus": {"spirit": 4, "mind": 2}},
	"shadow_jerkin": {"name": "Shadow jerkin", "slot": "armour", "layer": "clothes", "quality": "Fine", "bonus": {"agility": 3}},
	"minstrels_doublet": {"name": "Minstrel's doublet", "slot": "armour", "layer": "clothes", "quality": "Standard", "bonus": {"presence": 1}},
	"motley_tunic": {"name": "Motley tunic", "slot": "armour", "layer": "clothes", "quality": "Standard", "bonus": {"luck": 1}},
	"leather_vest": {"name": "Leather vest", "slot": "armour", "layer": "armour", "quality": "Standard", "bonus": {"endurance": 1}},
	"rangers_vest": {"name": "Ranger's vest", "slot": "armour", "layer": "armour", "quality": "Standard", "bonus": {"agility": 1, "endurance": 1}},
	"chain_shirt": {"name": "Chain shirt", "slot": "armour", "layer": "armour", "quality": "Standard", "bonus": {"defence": 2}},
	"chapel_plate": {"name": "Chapel plate", "slot": "armour", "layer": "armour", "quality": "Legendary", "bonus": {"defence": 4, "spirit": 2}},
	"studded_vest": {"name": "Studded vest", "slot": "armour", "layer": "armour", "quality": "Standard", "bonus": {"strength": 1}},
	"bearskin_vest": {"name": "Bearskin vest", "slot": "armour", "layer": "armour", "quality": "Fine", "bonus": {"endurance": 2, "strength": 1}},
	"bronze_cuirass": {"name": "Bronze cuirass", "slot": "armour", "layer": "armour", "quality": "Fine", "bonus": {"strength": 2, "defence": 1}},
	"round_shield": {"name": "Round shield", "slot": "off_hand", "layer": "off_hand", "quality": "Standard", "bonus": {"defence": 1}},
	"goblin_shield": {"name": "Goblin shield", "slot": "off_hand", "layer": "off_hand", "quality": "Fine", "bonus": {"defence": 3}},
	"chapel_shield": {"name": "Chapel shield", "slot": "off_hand", "layer": "off_hand", "quality": "Fine", "bonus": {"defence": 2, "spirit": 1}},
	"spiked_buckler": {"name": "Spiked buckler", "slot": "off_hand", "layer": "off_hand", "quality": "Standard", "bonus": {"strength": 1}},
	"parrying_buckler": {"name": "Parrying buckler", "slot": "off_hand", "layer": "off_hand", "quality": "Standard", "bonus": {"agility": 1}},
	"lookouts_buckler": {"name": "Lookout's buckler", "slot": "off_hand", "layer": "off_hand", "quality": "Standard", "bonus": {"perception": 1}},
	"rune_buckler": {"name": "Rune buckler", "slot": "off_hand", "layer": "off_hand", "quality": "Standard", "bonus": {"mind": 1}},
	"prayer_shield": {"name": "Prayer shield", "slot": "off_hand", "layer": "off_hand", "quality": "Standard", "bonus": {"spirit": 1}},
	"oxhide_shield": {"name": "Oxhide shield", "slot": "off_hand", "layer": "off_hand", "quality": "Standard", "bonus": {"endurance": 1}},
	"banner_shield": {"name": "Banner shield", "slot": "off_hand", "layer": "off_hand", "quality": "Standard", "bonus": {"presence": 1}},
	"horseshoe_buckler": {"name": "Horseshoe buckler", "slot": "off_hand", "layer": "off_hand", "quality": "Standard", "bonus": {"luck": 1}},
	"gilded_buckler": {"name": "Gilded buckler", "slot": "off_hand", "layer": "off_hand", "quality": "Fine", "bonus": {"luck": 2, "presence": 1}},
	"short_sword": {"name": "Short sword", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"strength": 1}},
	"goblin_slayer_blade": {"name": "Goblin-slayer blade", "slot": "weapon", "layer": "weapon", "quality": "Legendary", "bonus": {"strength": 4, "agility": 2}},
	"oak_staff": {"name": "Oak staff", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"mind": 1}},
	"moonherb_staff": {"name": "Moonherb staff", "slot": "weapon", "layer": "weapon", "quality": "Fine", "bonus": {"mind": 3}},
	"hunting_bow": {"name": "Hunting bow", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"perception": 1, "agility": 1}},
	"bell_mace": {"name": "Bell mace", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"spirit": 1}},
	"broadsword": {"name": "Broadsword", "slot": "weapon", "layer": "weapon", "quality": "Fine", "bonus": {"strength": 3}},
	"long_knife": {"name": "Long knife", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"agility": 1}},
	"nightfang": {"name": "Nightfang", "slot": "weapon", "layer": "weapon", "quality": "Legendary", "bonus": {"agility": 4, "perception": 2}},
	"longbow": {"name": "Longbow", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"perception": 2}},
	"hawk_bow": {"name": "Hawk bow", "slot": "weapon", "layer": "weapon", "quality": "Fine", "bonus": {"perception": 3}},
	"starwood_bow": {"name": "Starwood bow", "slot": "weapon", "layer": "weapon", "quality": "Legendary", "bonus": {"perception": 4, "agility": 2}},
	"blessed_mace": {"name": "Blessed mace", "slot": "weapon", "layer": "weapon", "quality": "Fine", "bonus": {"spirit": 3}},
	"wardens_mace": {"name": "Warden's mace", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"defence": 1}},
	"knotted_club": {"name": "Knotted club", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"endurance": 2}},
	"giants_maul": {"name": "Giant's maul", "slot": "weapon", "layer": "weapon", "quality": "Legendary", "bonus": {"endurance": 4, "strength": 2}},
	"rapier": {"name": "Rapier", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"presence": 1}},
	"gilt_dagger": {"name": "Gilt dagger", "slot": "weapon", "layer": "weapon", "quality": "Standard", "bonus": {"luck": 1}},
	"red_cloak": {"name": "Red cloak", "slot": "charm", "layer": "back", "quality": "Standard", "bonus": {"presence": 1}},
	"night_cloak": {"name": "Night cloak", "slot": "charm", "layer": "back", "quality": "Fine", "bonus": {"agility": 3}},
	"forest_cloak": {"name": "Forest cloak", "slot": "charm", "layer": "back", "quality": "Standard", "bonus": {"agility": 2}},
	"pilgrim_cloak": {"name": "Pilgrim cloak", "slot": "charm", "layer": "back", "quality": "Standard", "bonus": {"presence": 2}},
	"quiver": {"name": "Quiver", "slot": "charm", "layer": "back", "quality": "Standard", "bonus": {"perception": 1}},
	"velvet_cloak": {"name": "Velvet cloak", "slot": "charm", "layer": "back", "quality": "Fine", "bonus": {"presence": 3}},
	"fortune_cloak": {"name": "Fortune's cloak", "slot": "charm", "layer": "back", "quality": "Legendary", "bonus": {"luck": 4, "agility": 2}},
	"belt": {"name": "Belt", "slot": "charm", "layer": "belt", "quality": "Standard", "bonus": {"endurance": 2}},
	"sash": {"name": "Sash", "slot": "charm", "layer": "belt", "quality": "Standard", "bonus": {"endurance": 1}},
	"green_sash": {"name": "Green sash", "slot": "charm", "layer": "belt", "quality": "Standard", "bonus": {"endurance": 1}},
	"wrestlers_belt": {"name": "Wrestler's belt", "slot": "charm", "layer": "belt", "quality": "Standard", "bonus": {"strength": 1}},
	"troll_hide_belt": {"name": "Troll-hide belt", "slot": "charm", "layer": "belt", "quality": "Fine", "bonus": {"endurance": 3}},
	"moonstone_amulet": {"name": "Moonstone amulet", "slot": "charm", "layer": "neck", "quality": "Standard", "bonus": {"luck": 2}},
	"owl_pendant": {"name": "Owl pendant", "slot": "charm", "layer": "neck", "quality": "Standard", "bonus": {"mind": 1}},
	"sages_amulet": {"name": "Sage's amulet", "slot": "charm", "layer": "neck", "quality": "Fine", "bonus": {"mind": 3}},
	"prayer_beads": {"name": "Prayer beads", "slot": "charm", "layer": "neck", "quality": "Standard", "bonus": {"spirit": 1}},
	"saints_medallion": {"name": "Saint's medallion", "slot": "charm", "layer": "neck", "quality": "Fine", "bonus": {"spirit": 2, "presence": 1}},
	"iron_torc": {"name": "Iron torc", "slot": "charm", "layer": "neck", "quality": "Standard", "bonus": {"defence": 1}},
	"four_leaf_amulet": {"name": "Four-leaf amulet", "slot": "charm", "layer": "neck", "quality": "Fine", "bonus": {"luck": 3}},
}
## What each starter wears on joining the guild, by slot; a recruit joins wearing what they came
## with (Recruits.hire). It keeps each starter's class their Potential: Bram's Strength above his
## Defence, Tobin's Agility level with his Perception, Agility counting first. Bram's Presence makes
## up in Protect most of the Defence a Paladin's gear would have given him.
const STARTER_GEAR: Dictionary[String, Dictionary] = {
	"bram": {"weapon": "short_sword", "armour": "studded_vest", "off_hand": "banner_shield", "charm": "pilgrim_cloak"},
	"ilse": {"weapon": "oak_staff", "armour": "pointed_hat", "charm": "moonstone_amulet"},
	"tobin": {"weapon": "hunting_bow", "armour": "scouts_hood", "off_hand": "parrying_buckler", "charm": "quiver"},
	"maren": {"weapon": "bell_mace", "armour": "healers_robe", "charm": "green_sash"},
}

## `of_quality` as worked out once for each quality: every loot drawn needs it, and a long absence
## draws thousands.
static var _of_quality: Dictionary[String, PackedStringArray] = {}

## Each adventurer's items, {slot: item id}; a slot missing is empty.
var worn: Dictionary[String, Dictionary] = {}
## Item ids in the shared stash, in the order they came in.
var stash: PackedStringArray = PackedStringArray()
## Items the stash holds at most, as the hall gives it (Hall.stash_cap); loot that finds it full
## sells what is worst (`stow_or_sell`). Not saved: whoever runs the game sets it from the hall.
var stash_cap: int = Hall.LAYOUTS[Hall.NEW_LAYOUT]["stash"]
## What adventurers in a save from before four slots wore that their new slots had no room for
## (`fit_to_slots`), until the first checkpoint takes them (`take_left_over`) to put away: the
## stash's size is only known then. Not saved.
var left_over: PackedStringArray = PackedStringArray()
## The class each adventurer is outfitted toward (Outfit), a value of Adventurers.CLASSES; missing
## for their Potential.
var toward: Dictionary[String, String] = {}
## The slots of each adventurer that Outfit leaves alone, keys of SLOTS; missing for none.
var pins: Dictionary[String, PackedStringArray] = {}
## Whether each party coming home is outfitted from the stash (Outfit.on_return_shown).
var outfit_on_return: bool = false


## The points `adventurer`'s items add to `stat`.
func bonus(adventurer: String, stat: String) -> int:
	var total := 0
	for item: String in worn[adventurer].values():
		total += int(ITEMS[item]["bonus"].get(stat, 0))
	return total


## The item a party with `luck` in all, back from a quest of `rank`, brings, or "" for none. It
## depends only on `roll_seed`, `rank` and `luck`, so the same return always brings the same item.
static func loot(roll_seed: int, rank: String, luck: int = 0) -> String:
	var rng := RandomNumberGenerator.new()
	# Not the outcome's own sequence, so whether loot comes is independent of success.
	rng.seed = hash("loot:%d" % roll_seed)
	if rng.randi_range(1, 100) > loot_percent(rank, luck):
		return ""
	return _draw_item(rng, luck)


## The whole-percent chance that a party with `luck` in all, back from a quest of `rank`, brings an
## item.
static func loot_percent(rank: String, luck: int) -> int:
	return LOOT_PERCENT[rank] + mini(MOST_LUCK_LOOT_POINTS, luck)


## An item a party with `luck` in all brings, as `loot` draws it once there is one, drawn by
## `roll_seed` alone, so the same seed always gives the same item.
static func loot_item(roll_seed: int, luck: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = roll_seed
	return _draw_item(rng, luck)


# An item's quality by `quality_percent` for `luck`, then one of that quality's items, each as
# likely, drawn from `rng`.
static func _draw_item(rng: RandomNumberGenerator, luck: int) -> String:
	var roll := rng.randi_range(1, 100)
	var shares := quality_percent(luck)
	var quality := ""
	for each: String in shares:
		quality = each
		roll -= shares[each]
		if roll <= 0:
			break
	var choices := of_quality(quality)
	return choices[rng.randi_range(0, choices.size() - 1)]


## The items of `quality`, in ITEMS order.
static func of_quality(quality: String) -> PackedStringArray:
	if not _of_quality.has(quality):
		var found := PackedStringArray()
		for item: String in ITEMS:
			if ITEMS[item]["quality"] == quality:
				found.append(item)
		_of_quality[quality] = found
	return _of_quality[quality]


## How likely loot is of each quality for a party with `luck` in all, in whole percent, as
## QUALITY_PERCENT orders them: luck moves odds from Standard to Fine and Legendary, until
## Standard has none left.
static func quality_percent(luck: int) -> Dictionary[String, int]:
	var legendary: int = QUALITY_PERCENT["Legendary"] + floori(luck / float(LUCK_PER_LEGENDARY_POINT))
	var fine: int = mini(QUALITY_PERCENT["Fine"] + luck, 100 - legendary)
	return {"Standard": 100 - fine - legendary, "Fine": fine, "Legendary": legendary}


## Puts `item` in the stash; false, with the item lost, when the stash is full.
func stow(item: String) -> bool:
	if stash.size() >= stash_cap:
		return false
	stash.append(item)
	return true


## Puts `item`, loot coming home, in the stash; when the stash is full, sells whichever of the stash's
## items and `item` is of the lowest quality (QUALITY_PERCENT order) at its `price` into `gold`
## instead, so loot never waits. A tie goes to `item`, then to the oldest in the stash. Returns the
## item sold; "" when `item` found room.
func stow_or_sell(item: String, gold: Gold) -> String:
	if stow(item):
		return ""
	var qualities := QUALITY_PERCENT.keys()
	var worst := item
	for each: String in stash:
		# Nothing is worse than the commonest quality, so a big stash is rarely read through.
		if ITEMS[worst]["quality"] == qualities[0]:
			break
		if qualities.find(ITEMS[each]["quality"]) < qualities.find(ITEMS[worst]["quality"]):
			worst = each
	if worst != item:
		stash.remove_at(stash.find(worst))
		stash.append(item)
	gold.amount += price(worst)
	return worst


## The gold `item` sells for, by its quality.
static func price(item: String) -> int:
	return SELL_GOLD[ITEMS[item]["quality"]]


## The gold selling every stash item would bring.
func stash_gold() -> int:
	var total := 0
	for item: String in stash:
		total += price(item)
	return total


## Sells every stash item for good, `stash_gold` into `gold`: the player's own sale, as `sell` is.
## Worn items are not in the stash, so they never sell.
func sell_all(gold: Gold) -> void:
	gold.amount += stash_gold()
	stash.clear()


## Why `item` can't be sold, in words for the player; "" when it can. Only stash items sell: a worn
## one is taken off first.
func sell_refusal(item: String) -> String:
	return "" if item in stash else "Not in the stash"


## Sells one `item` from the stash for good, its `price` into `gold`; false, with nothing changed,
## when sell_refusal gives a reason.
func sell(item: String, gold: Gold) -> bool:
	if not sell_refusal(item).is_empty():
		return false
	stash.remove_at(stash.find(item))
	gold.amount += price(item)
	return true


## Puts the stash item at `index` on `adventurer`, and whatever they wore in its slot into the
## stash in its place. Whether they may change gear is Dispatch's rule.
func wear(adventurer: String, index: int) -> void:
	var item := stash[index]
	var slot: String = ITEMS[item]["slot"]
	var replaced: String = worn[adventurer].get(slot, "")
	worn[adventurer][slot] = item
	if replaced.is_empty():
		stash.remove_at(index)
	else:
		stash[index] = replaced


## Where in the stash the items that go in `slot` are, in stash order.
func fitting(slot: String) -> PackedInt32Array:
	var found := PackedInt32Array()
	for i: int in stash.size():
		if ITEMS[stash[i]]["slot"] == slot:
			found.append(i)
	return found


## Puts what `adventurer` wears in `slot` into the stash, leaving the slot empty; false, with
## nothing changed, when the stash is full or the slot already empty. Whether they may change gear
## is Dispatch's rule.
func take_off(adventurer: String, slot: String) -> bool:
	var item: String = worn[adventurer].get(slot, "")
	if item.is_empty() or not stow(item):
		return false
	worn[adventurer].erase(slot)
	return true


## Takes everything off `adventurer`, who is leaving the guild, into the stash in SLOTS order, and
## forgets what they wore, what they are outfitted toward and their pins. Returns the items that
## found the stash full: those leave with them.
func strip(adventurer: String) -> PackedStringArray:
	var gone := PackedStringArray()
	for slot: String in SLOTS:
		var item: String = worn[adventurer].get(slot, "")
		if not item.is_empty() and not stow(item):
			gone.append(item)
	worn.erase(adventurer)
	toward.erase(adventurer)
	pins.erase(adventurer)
	return gone


## Whether Outfit leaves `adventurer`'s `slot` alone.
func pinned(adventurer: String, slot: String) -> bool:
	return slot in pins.get(adventurer, PackedStringArray())


## Pins `adventurer`'s `slot` when `on`, so Outfit leaves it alone, else unpins it.
func pin(adventurer: String, slot: String, on: bool) -> void:
	var slots: PackedStringArray = pins.get(adventurer, PackedStringArray())
	if on and slot not in slots:
		slots.append(slot)
	elif not on and slot in slots:
		slots.remove_at(slots.find(slot))
	if slots.is_empty():
		pins.erase(adventurer)
	else:
		pins[adventurer] = slots


## How many of `adventurer`'s items `strip` would find no room for in the stash now.
func leaving_with(adventurer: String) -> int:
	return maxi(0, worn[adventurer].size() - (stash_cap - stash.size()))


## Puts the gear into `file`, which other state shares, so one save holds the whole game.
func write(file: ConfigFile) -> void:
	file.set_value("gear", "worn", worn)
	file.set_value("gear", "stash", stash)
	file.set_value("gear", "toward", toward)
	file.set_value("gear", "pins", pins)
	file.set_value("gear", "outfit_on_return", outfit_on_return)


## `left_over`, emptied: whoever takes them puts them away.
func take_left_over() -> PackedStringArray:
	var taken := left_over
	left_over = PackedStringArray()
	return taken


## `worn`, {slot: item id} saved with the old slots or the new, with each item in its own slot. Where
## items share one, the one adding the most in all (Storeroom.bonus_total) stays, a tie going to the
## one whose old slot, its layer, comes first in OLD_SLOTS. Returns {"worn": what stays, "left": the
## others}.
static func fit_to_slots(worn: Dictionary) -> Dictionary:
	var items: Array = worn.values()
	items.sort_custom(func(a: String, b: String) -> bool: return OLD_SLOTS.find(ITEMS[a]["layer"]) < OLD_SLOTS.find(ITEMS[b]["layer"]))
	var kept := {}
	var left := PackedStringArray()
	for item: String in items:
		var slot: String = ITEMS[item]["slot"]
		if not kept.has(slot):
			kept[slot] = item
		elif Storeroom.bonus_total(item) > Storeroom.bonus_total(kept[slot]):
			left.append(kept[slot])
			kept[slot] = item
		else:
			left.append(item)
	return {"worn": kept, "left": left}


## The gear saved at `path`, or nothing worn and an empty stash when the save has none. A save from
## before Outfit has everyone toward their Potential, no pins and Outfit on return off. What a save from before four slots has worn is fitted to them (`fit_to_slots`); the rest is `left_over`.
static func load_or_start(path: String) -> Gear:
	var gear := Gear.new()
	var file := ConfigFile.new()
	if file.load(path) != OK or not file.has_section("gear"):
		return gear
	gear.worn.assign(file.get_value("gear", "worn"))
	gear.stash = file.get_value("gear", "stash", PackedStringArray())
	gear.toward.assign(file.get_value("gear", "toward", {}))
	# A save from before one class per stat may hold a title that is no class now: Potential instead.
	for adventurer: String in gear.toward.keys():
		if gear.toward[adventurer] not in Adventurers.CLASSES.values():
			gear.toward.erase(adventurer)
	gear.pins.assign(file.get_value("gear", "pins", {}))
	gear.outfit_on_return = bool(file.get_value("gear", "outfit_on_return", false))
	for adventurer: String in gear.worn:
		var fitted := fit_to_slots(gear.worn[adventurer])
		gear.worn[adventurer] = fitted["worn"]
		gear.left_over.append_array(fitted["left"])
	return gear
