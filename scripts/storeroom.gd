class_name Storeroom
extends RefCounted

## The rules a finished Storeroom keeps for loot coming home: which qualities the guild sells the
## moment they arrive, whether an upgrade is kept anyway, and how many copies of one item the stash
## keeps. The defaults keep every quality and upgrades, and at most COPIES_DEFAULT copies.

## The qualities a rule can sell, in Gear.QUALITY_PERCENT order.
const RULED: Array[String] = ["Standard", "Fine", "Legendary"]
## The fewest and most copies of one item the player can choose to keep, and the default.
const COPIES_MIN: int = 1
const COPIES_MAX: int = 9
const COPIES_DEFAULT: int = 2

## The qualities sold on arrival, of RULED.
var selling: PackedStringArray = PackedStringArray()
## Whether an item that is an upgrade (`is_upgrade`) is kept even when its quality is sold.
var keep_upgrades: bool = true
## How many copies of one item the stash keeps: one more arriving is sold, an upgrade too.
var copies: int = COPIES_DEFAULT
## Dispatch.sold_items and Dispatch.sold_gold when the player last opened the Armory: what was
## sold since is what they have not seen.
var seen_items: int = 0
var seen_gold: int = 0


## Sets whether `quality`, one of RULED, is sold on arrival.
func set_selling(quality: String, sell: bool) -> void:
	if sell and quality not in selling:
		selling.append(quality)
	elif not sell and quality in selling:
		selling.remove_at(selling.find(quality))


## Whether `item`, loot arriving, is sold at once rather than kept, with `gear` worn and stashed as
## it is: when the stash already holds `copies` of it, or its quality sells and Keep upgrades does
## not keep it.
func sells(item: String, gear: Gear) -> bool:
	if gear.stash.count(item) >= copies:
		return true
	return Gear.ITEMS[item]["quality"] in selling and not (keep_upgrades and is_upgrade(item, gear))


## Whether `item` adds more in all than what at least one adventurer wears in its slot, an empty
## slot counting as 0.
static func is_upgrade(item: String, gear: Gear) -> bool:
	var slot: String = Gear.ITEMS[item]["slot"]
	var total := bonus_total(item)
	for worn: Dictionary in gear.worn.values():
		var wearing: String = worn.get(slot, "")
		if total > (0 if wearing.is_empty() else bonus_total(wearing)):
			return true
	return false


## The points `item` adds over all stats.
static func bonus_total(item: String) -> int:
	var total := 0
	for points: int in Gear.ITEMS[item]["bonus"].values():
		total += points
	return total


## Records `sold_items` and `sold_gold` as seen: the player has opened the Armory.
func see(sold_items: int, sold_gold: int) -> void:
	seen_items = sold_items
	seen_gold = sold_gold


## Puts the rules into `file`, which other state shares, so one save holds the whole game.
func write(file: ConfigFile) -> void:
	file.set_value("storeroom", "selling", selling)
	file.set_value("storeroom", "keep_upgrades", keep_upgrades)
	file.set_value("storeroom", "copies", copies)
	file.set_value("storeroom", "seen_items", seen_items)
	file.set_value("storeroom", "seen_gold", seen_gold)


## The rules saved at `path`, or the defaults when the save has none.
static func load_or_start(path: String) -> Storeroom:
	var storeroom := Storeroom.new()
	var file := ConfigFile.new()
	if file.load(path) != OK or not file.has_section("storeroom"):
		return storeroom
	storeroom.selling = file.get_value("storeroom", "selling", PackedStringArray())
	storeroom.keep_upgrades = file.get_value("storeroom", "keep_upgrades", true)
	storeroom.copies = int(file.get_value("storeroom", "copies", COPIES_DEFAULT))
	storeroom.seen_items = int(file.get_value("storeroom", "seen_items", 0))
	storeroom.seen_gold = int(file.get_value("storeroom", "seen_gold", 0))
	return storeroom
