class_name Armory
extends Control

## The player is done looking at the guild's gear.
signal back_pressed
## The player chose to sell `item`, an item id in the stash.
signal sell_pressed(item: String)
## The player asked to see what outfitting everyone home would change.
signal outfit_pressed
## The player turned Outfit on return on or off.
signal on_return_toggled(on: bool)

## The stash, as shown, so the list is rebuilt only when it changes.
var _shown: Array = []

@onready var _stash_section: Label = $Box/Scroll/Lists/StashSection
@onready var _stash: VBoxContainer = $Box/Scroll/Lists/Stash/Items
@onready var _on_return_text: Label = $Box/Scroll/Lists/OnReturn/Row/Line/Text
@onready var _on_return: Button = $Box/Scroll/Lists/OnReturn/Row/Line/Switch
@onready var _outfit: Button = $Box/Buttons/Outfit


func _ready() -> void:
	($Box/Buttons/Back as Button).pressed.connect(back_pressed.emit)
	_outfit.pressed.connect(outfit_pressed.emit)
	_on_return.draw.connect(_draw_knob)
	_on_return.toggled.connect(on_return_toggled.emit)


## Shows every item in `adventurers`' stash, each with Sell at its price: the Armory is storage
## only, not who wears what. "Outfit everyone home" shows only while `can_outfit`, outfitting would
## change something. Until Outfit.ON_RETURN_AFTER outfits by hand, a line counts them; from then on,
## the Outfit on return switch.
func show_gear(adventurers: Adventurers, can_outfit: bool = false) -> void:
	var gear := adventurers.gear
	_outfit.visible = can_outfit
	var earned := gear.outfits_by_hand >= Outfit.ON_RETURN_AFTER
	_on_return.visible = earned
	_on_return.set_pressed_no_signal(gear.outfit_on_return)
	_on_return.queue_redraw()
	_on_return_text.text = "Outfit on return" if earned else "Outfit on return: %d / %d by hand" % [gear.outfits_by_hand, Outfit.ON_RETURN_AFTER]
	_on_return_text.theme_type_variation = &"RowTitle" if earned else &"Caption"
	var shown := [gear.stash.duplicate()]
	if shown == _shown:
		return
	_shown = shown
	_stash_section.text = "STASH · %d / %d" % [gear.stash.size(), gear.stash_cap]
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


# The switch's knob, at its right while on, drawn over the track its style draws, as the party rows'
# Auto switch has it.
func _draw_knob() -> void:
	var radius := _on_return.size.y / 2.0 - QuestBoard.KNOB_INSET_PX
	var x := _on_return.size.x - _on_return.size.y / 2.0 if _on_return.button_pressed else _on_return.size.y / 2.0
	_on_return.draw_circle(Vector2(x, _on_return.size.y / 2.0), radius, _on_return.get_theme_color(&"knob_color"))
