class_name StoreroomScreen
extends Control

## A finished Storeroom: its tier, the stash's fill, what its rules sold since the player last
## looked, and the rules for loot arriving: Keep or Sell for each quality a rule can sell, and Keep
## upgrades. Upgrade shows only while the Hall would offer it.

## The player is done in the Storeroom.
signal back_pressed
## The player asked to upgrade the Storeroom.
signal upgrade_pressed
## The player set `quality`, one of Storeroom.RULED, to be sold on arrival when `sell`, else kept.
signal selling_set(quality: String, sell: bool)
## The player turned Keep upgrades on or off.
signal keep_upgrades_set(on: bool)

## Dispatch.sold_items and Dispatch.sold_gold as the player had seen them when the screen opened.
var _seen := Vector2i.ZERO
## Each rule's two segments, [keep or off, sell or on], by quality, and "upgrades" for Keep upgrades.
var _segments: Dictionary[String, Array] = {}

@onready var _parties: Control = $Box/Header/Parties
@onready var _parties_count: Label = $Box/Header/Parties/Count
@onready var _stash: Label = $Box/Header/Stash
@onready var _tier: Label = $Box/Scroll/Lists/Tier
@onready var _sold: Label = $Box/Scroll/Lists/Sold
@onready var _rules: VBoxContainer = $Box/Scroll/Lists/Rules/Items
@onready var _upgrade: Button = $Box/Buttons/Upgrade


func _ready() -> void:
	($Box/Buttons/Back as Button).pressed.connect(back_pressed.emit)
	_upgrade.pressed.connect(upgrade_pressed.emit)
	for quality: String in Storeroom.RULED:
		_rules.add_child(_rule_row(quality, "", quality, ["Keep", "Sell"], func(sell: bool) -> void: selling_set.emit(quality, sell)))
	_rules.add_child(_rule_row("Legendary", "Always kept", "", [], Callable()))
	_rules.add_child(_rule_row("Keep upgrades", "Better than what someone wears", "upgrades", ["Off", "On"], keep_upgrades_set.emit))


## Landscape shows how many parties are out beside the title.
func set_landscape(landscape: bool) -> void:
	_parties.visible = landscape


## Opened anew with `seen` the items and gold sold as the player had seen them before, so the
## screen counts what was sold since.
func open(seen: Vector2i) -> void:
	_seen = seen


## Shows the Storeroom `slot` of `hall` at `now`: its tier, `dispatch`'s stash, what was sold since
## it was opened, `storeroom`'s rules and `parties_out` parties out.
func show_storeroom(storeroom: Storeroom, hall: Hall, slot: String, dispatch: Dispatch, parties_out: int, now: int) -> void:
	var gear := dispatch.adventurers.gear
	_parties_count.text = str(parties_out)
	_stash.text = "%d / %d" % [gear.stash.size(), gear.stash_cap]
	_tier.text = "Tier %d" % hall.tier(slot, now)
	var items := dispatch.sold_items - _seen.x
	_sold.text = "Sold since you last looked: %d %s · %d gold" % [items, "item" if items == 1 else "items", dispatch.sold_gold - _seen.y]
	_sold.visible = items > 0
	for quality: String in Storeroom.RULED:
		_show_segments(quality, quality in storeroom.selling)
	_show_segments("upgrades", storeroom.keep_upgrades)
	_upgrade.visible = HallView.offers_upgrade(hall, slot, now)


# Marks the second of `key`'s segments when `second`, else the first, without signalling.
func _show_segments(key: String, second: bool) -> void:
	(_segments[key][0] as Button).set_pressed_no_signal(not second)
	(_segments[key][1] as Button).set_pressed_no_signal(second)


# A rule's row: its `title` over `caption`, and, unless `choices` is empty, two segments in a bar
# like the Board | Labyrinth switch, kept under `key`. Choosing the second calls `chosen` with true,
# the first with false.
func _rule_row(title: String, caption: String, key: String, choices: Array, chosen: Callable) -> Control:
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(_label(title, &"RowTitle"))
	if not caption.is_empty():
		words.add_child(_label(caption, &"Caption"))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 32)
	line.add_child(words)
	if not choices.is_empty():
		var group := ButtonGroup.new()
		var buttons := HBoxContainer.new()
		buttons.add_theme_constant_override("separation", 0)
		_segments[key] = []
		for index: int in choices.size():
			var segment := Button.new()
			segment.text = choices[index]
			segment.theme_type_variation = &"Floor"
			segment.toggle_mode = true
			segment.button_group = group
			segment.custom_minimum_size = Vector2(170, 92)
			segment.toggled.connect(func(on: bool) -> void:
				if on:
					chosen.call(index == 1))
			buttons.add_child(segment)
			_segments[key].append(segment)
		var bar := PanelContainer.new()
		bar.theme_type_variation = &"FloorBar"
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_child(buttons)
		line.add_child(bar)
	var row := PanelContainer.new()
	row.theme_type_variation = &"ProgressRow"
	row.add_child(line)
	return row


static func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label
