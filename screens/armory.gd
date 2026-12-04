class_name Armory
extends Control

## The guild's gear: the stash with Sell and Sell all, Outfit, and once a Storeroom is finished, the
## Storeroom: its tier, Upgrade while the Hall would offer it, what was sold since the player last
## looked, and the rules for loot coming home.

## The player is done looking at the guild's gear.
signal back_pressed
## The player chose to sell `item`, an item id in the stash.
signal sell_pressed(item: String)
## The player chose to sell everything in the stash.
signal sell_all_pressed
## The player asked to see what outfitting everyone home would change.
signal outfit_pressed
## The player turned Outfit on return on or off.
signal on_return_toggled(on: bool)
## The player asked to upgrade the Storeroom.
signal upgrade_pressed
## The player set `quality`, one of Storeroom.RULED, to be sold on arrival when `sell`, else kept.
signal selling_set(quality: String, sell: bool)
## The player turned Keep upgrades on or off.
signal keep_upgrades_set(on: bool)
## The player set how many copies of one item the stash keeps.
signal copies_set(copies: int)

## The ordinal of the copy that sells, by Storeroom.copies kept before it, from Storeroom.COPIES_MIN.
const SOLD_COPY: PackedStringArray = ["second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]

## The stash, as shown, so the list is rebuilt only when it changes.
var _shown: Array = []
## Dispatch.sold_items and Dispatch.sold_gold as the player had seen them when the screen opened.
var _seen := Vector2i.ZERO
## Each rule's two segments, [keep or off, sell or on], by quality, and "upgrades" for Keep upgrades.
var _segments: Dictionary[String, Array] = {}
## Each rule's caption, by quality, and "copies" for Copies to keep.
var _captions: Dictionary[String, Label] = {}
var _copies: Label
var _fewer: Button
var _more: Button
## Storeroom.copies as shown, which [-] and [+] step from.
var _copies_shown: int = Storeroom.COPIES_DEFAULT

@onready var _parties: Control = $Box/Header/Parties
@onready var _parties_count: Label = $Box/Header/Parties/Count
@onready var _fill: Label = $Box/Header/Stash
@onready var _sell_all: Button = $Box/Header/SellAll
@onready var _stash: VBoxContainer = $Box/Scroll/Lists/Stash/Items
@onready var _on_return_text: Label = $Box/Scroll/Lists/OnReturn/Row/Line/Text
@onready var _on_return: Button = $Box/Scroll/Lists/OnReturn/Row/Line/Switch
@onready var _outfit: Button = $Box/Buttons/Outfit
@onready var _storeroom: Control = $Box/Scroll/Lists/Storeroom
@onready var _tier: Label = $Box/Scroll/Lists/Storeroom/Room/Row/Line/Words/Tier
@onready var _sold: Label = $Box/Scroll/Lists/Storeroom/Room/Row/Line/Words/Sold
@onready var _upgrade: Button = $Box/Scroll/Lists/Storeroom/Room/Row/Line/Upgrade
@onready var _rules: VBoxContainer = $Box/Scroll/Lists/Storeroom/Rules/Items


func _ready() -> void:
	($Box/Buttons/Back as Button).pressed.connect(back_pressed.emit)
	_sell_all.pressed.connect(sell_all_pressed.emit)
	_outfit.pressed.connect(outfit_pressed.emit)
	_on_return.draw.connect(QuestBoard._draw_knob.bind(_on_return))
	_on_return.toggled.connect(on_return_toggled.emit)
	_upgrade.pressed.connect(upgrade_pressed.emit)
	for quality: String in Storeroom.RULED:
		_rules.add_child(_rule_row(quality, quality, ["Keep", "Sell"], func(sell: bool) -> void: selling_set.emit(quality, sell)))
	_rules.add_child(_rule_row("Keep upgrades", "upgrades", ["Off", "On"], keep_upgrades_set.emit))
	_captions["upgrades"].text = "An item better than what someone wears is kept, whatever its quality"
	_rules.add_child(_copies_row())


## Landscape shows how many parties are out beside the title.
func set_landscape(landscape: bool) -> void:
	_parties.visible = landscape


## Opened anew with `seen` the items and gold sold as the player had seen them before, so the
## Storeroom counts what was sold since.
func open(seen: Vector2i) -> void:
	_seen = seen


## Shows every item in `adventurers`' stash, each with Sell at its price, the stash's fill and Sell
## all while it holds an item: the Armory is storage only, not who wears what. "Outfit everyone
## home" shows only while `can_outfit`, outfitting would change something. The Outfit on return
## switch shows as Outfit.on_return_shown has it at `now`, from the Storeroom's `storeroom_tiers`
## (Hall.tier_times); until then, a line says what brings it. `parties_out` parties are out.
func show_gear(adventurers: Adventurers, can_outfit: bool = false, storeroom_tiers: PackedInt64Array = PackedInt64Array(), now: int = 0, parties_out: int = 0) -> void:
	var gear := adventurers.gear
	_parties_count.text = str(parties_out)
	_fill.text = "%d / %d" % [gear.stash.size(), gear.stash_cap]
	_sell_all.visible = not gear.stash.is_empty()
	_outfit.visible = can_outfit
	var shown_switch := Outfit.on_return_shown(gear, storeroom_tiers, now)
	_on_return.visible = shown_switch
	_on_return.set_pressed_no_signal(gear.outfit_on_return)
	_on_return.queue_redraw()
	_on_return_text.text = "Outfit on return" if shown_switch else "Outfit on return comes with the Storeroom's second tier"
	_on_return_text.theme_type_variation = &"RowTitle" if shown_switch else &"Caption"
	var shown := [gear.stash.duplicate()]
	if shown == _shown:
		return
	_shown = shown
	for row: Node in _stash.get_children():
		_stash.remove_child(row)
		row.queue_free()
	if gear.stash.is_empty():
		var empty := Label.new()
		empty.text = "Empty"
		empty.theme_type_variation = &"Caption"
		var row := PanelContainer.new()
		row.theme_type_variation = &"ProgressRow"
		row.add_child(empty)
		_stash.add_child(row)
	for item: String in gear.stash:
		var sell := Button.new()
		sell.text = "Sell %dg" % Gear.price(item)
		sell.custom_minimum_size = Vector2(260, 120)
		sell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sell.pressed.connect(sell_pressed.emit.bind(item))
		var line := _item_line(item)
		line.add_child(sell)
		var row := PanelContainer.new()
		row.theme_type_variation = &"ProgressRow"
		row.add_child(line)
		_stash.add_child(Touch.whole_card(row, sell))


## Shows the Storeroom `slot` of `hall` at `now`: its tier, Upgrade while the Hall would offer it,
## what `dispatch` sold since the screen was opened and `storeroom`'s rules; with `slot` "", no
## Storeroom is finished, and the section is left out.
func show_storeroom(storeroom: Storeroom, hall: Hall, slot: String, dispatch: Dispatch, now: int) -> void:
	_storeroom.visible = not slot.is_empty()
	if slot.is_empty():
		return
	_tier.text = "Tier %d" % hall.tier(slot, now)
	var items := dispatch.sold_items - _seen.x
	_sold.text = "Sold since you last looked: %d %s · %d gold" % [items, "item" if items == 1 else "items", dispatch.sold_gold - _seen.y]
	_sold.visible = items > 0
	_upgrade.visible = HallView.offers_upgrade(hall, slot, now)
	for quality: String in Storeroom.RULED:
		var sells := quality in storeroom.selling
		_show_segments(quality, sells)
		_captions[quality].text = "Sold as it arrives" if sells else "Kept as it arrives"
	_show_segments("upgrades", storeroom.keep_upgrades)
	_copies_shown = storeroom.copies
	_copies.text = str(storeroom.copies)
	_captions["copies"].text = "A %s copy of the same item sells" % SOLD_COPY[storeroom.copies - Storeroom.COPIES_MIN]
	_fewer.disabled = storeroom.copies <= Storeroom.COPIES_MIN
	_more.disabled = storeroom.copies >= Storeroom.COPIES_MAX


# Marks the second of `key`'s segments when `second`, else the first, without signalling.
func _show_segments(key: String, second: bool) -> void:
	(_segments[key][0] as Button).set_pressed_no_signal(not second)
	(_segments[key][1] as Button).set_pressed_no_signal(second)


# A rule's row: its `title` over a caption, both kept under `key`, and two segments in a bar like the
# Board | Labyrinth switch, kept under `key`. Choosing the second calls `chosen` with true, the first
# with false.
func _rule_row(title: String, key: String, choices: Array, chosen: Callable) -> Control:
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
	return _row(title, key, bar)


# Copies to keep: its caption, and [-] N [+], each step one copy within Storeroom's bounds.
func _copies_row() -> Control:
	_fewer = _step_button("-", -1)
	_more = _step_button("+", 1)
	_copies = _label("", &"Numbers")
	_copies.custom_minimum_size = Vector2(72, 0)
	_copies.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 12)
	steps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	steps.alignment = BoxContainer.ALIGNMENT_CENTER
	for part: Control in [_fewer, _copies, _more]:
		steps.add_child(part)
	return _row("Copies to keep", "copies", steps)


func _step_button(text: String, step: int) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"OutlineButton"
	button.custom_minimum_size = Vector2(92, 92)
	button.pressed.connect(func() -> void: copies_set.emit(clampi(_copies_shown + step, Storeroom.COPIES_MIN, Storeroom.COPIES_MAX)))
	return button


# A row: `title` over a caption kept under `key`, with `control` beside them.
func _row(title: String, key: String, control: Control) -> Control:
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(_label(title, &"RowTitle"))
	var caption := _label("", &"Caption")
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(caption)
	_captions[key] = caption
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 32)
	line.add_child(words)
	line.add_child(control)
	var row := PanelContainer.new()
	row.theme_type_variation = &"ProgressRow"
	row.add_child(line)
	return row


static func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label


# `item`'s icon, its name and its bonus.
static func _item_line(item: String) -> HBoxContainer:
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(Adventurer.item_name(item))
	words.add_child(Adventurer.bonus_label(item))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 32)
	line.add_child(Adventurer.item_icon(item, 3))
	line.add_child(words)
	return line
