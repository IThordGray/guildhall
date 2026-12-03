class_name Snapshot
extends RefCounted

## The guild as the player last saw it on the Desk: taken when they leave the Desk or the app, so
## the Desk's "Since you last looked" can say what changed since.

## When it was taken, in game seconds.
var at: int = 0
## Gold held.
var gold: int = 0
## Parties home from quests and expeditions, all counted: the sum of Dispatch.tries.
var home: int = 0
## How much of each labyrinth floor was explored, in percent, by its id in Labyrinth.FLOORS.
var explored: Dictionary[String, int] = {}
## Dispatch.sold_items and Dispatch.sold_gold.
var sold_items: int = 0
var sold_gold: int = 0
## Each adventurer's level, by id.
var levels: Dictionary[String, int] = {}


## The guild of `gold` and `dispatch` as it is at `now`.
static func of(gold: Gold, dispatch: Dispatch, now: int) -> Snapshot:
	var snapshot := Snapshot.new()
	snapshot.at = now
	snapshot.gold = gold.amount
	snapshot.home = _home(dispatch)
	for floor_id: String in Labyrinth.FLOORS:
		snapshot.explored[floor_id] = dispatch.labyrinth.explored_percent(floor_id)
	snapshot.sold_items = dispatch.sold_items
	snapshot.sold_gold = dispatch.sold_gold
	snapshot.levels = dispatch.adventurers.levels.duplicate()
	return snapshot


## What changed between this and the guild of `gold` and `dispatch` now, a line each, in this order:
## gold held, quests and expeditions home, each floor explored further, items sold on arrival, and
## each adventurer still in the guild who levelled up. Empty when nothing did.
func lines(gold_now: Gold, dispatch: Dispatch) -> PackedStringArray:
	var shown := PackedStringArray()
	var gained := gold_now.amount - gold
	if gained != 0:
		shown.append(("+%dg" if gained > 0 else "−%dg") % absi(gained))
	var returned := _home(dispatch) - home
	if returned > 0:
		shown.append("%d %s home" % [returned, "quest or expedition" if returned == 1 else "quests and expeditions"])
	for floor_id: String in Labyrinth.FLOORS:
		var before: int = explored.get(floor_id, 0)
		var after := dispatch.labyrinth.explored_percent(floor_id)
		if after > before:
			shown.append("%s %d%% → %d%%" % [Dispatch.QUESTS[floor_id]["name"], before, after])
	var sold := dispatch.sold_items - sold_items
	if sold > 0:
		shown.append("Sold %d %s · %dg" % [sold, "item" if sold == 1 else "items", dispatch.sold_gold - sold_gold])
	var adventurers := dispatch.adventurers
	for adventurer: String in adventurers.roster:
		if levels.has(adventurer) and adventurers.levels[adventurer] > levels[adventurer]:
			shown.append("%s reached level %d" % [adventurers.roster[adventurer]["name"], adventurers.levels[adventurer]])
	return shown


## Puts the snapshot into `file`, which other state shares, so one save holds the whole game.
func write(file: ConfigFile) -> void:
	file.set_value("snapshot", "at", at)
	file.set_value("snapshot", "gold", gold)
	file.set_value("snapshot", "home", home)
	file.set_value("snapshot", "explored", explored)
	file.set_value("snapshot", "sold_items", sold_items)
	file.set_value("snapshot", "sold_gold", sold_gold)
	file.set_value("snapshot", "levels", levels)


## The snapshot saved at `path`, or, for a new game or a save from before snapshots, one of the guild
## of `gold` and `dispatch` as loaded at `now`, so nothing shows until something changes.
static func load_or_take(path: String, gold: Gold, dispatch: Dispatch, now: int) -> Snapshot:
	var file := ConfigFile.new()
	if file.load(path) != OK or not file.has_section("snapshot"):
		return of(gold, dispatch, now)
	var snapshot := Snapshot.new()
	snapshot.at = int(file.get_value("snapshot", "at", now))
	snapshot.gold = int(file.get_value("snapshot", "gold", gold.amount))
	snapshot.home = int(file.get_value("snapshot", "home", 0))
	snapshot.explored.assign(file.get_value("snapshot", "explored", {}))
	snapshot.sold_items = int(file.get_value("snapshot", "sold_items", 0))
	snapshot.sold_gold = int(file.get_value("snapshot", "sold_gold", 0))
	snapshot.levels.assign(file.get_value("snapshot", "levels", {}))
	return snapshot


static func _home(dispatch: Dispatch) -> int:
	var total := 0
	for count: int in dispatch.tries.values():
		total += count
	return total
