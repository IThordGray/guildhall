class_name OutfitScreen
extends Control

## What outfitting everyone home would change (Outfit.plan), opened from the Armory: each adventurer
## who would change, the title they are outfitted toward, each slot's item now and after, and the
## stats it moves. Outfit applies it with no confirm card: this screen is the confirmation.

## The player went back to the Armory without outfitting anyone.
signal back_pressed
## The player chose to outfit everyone home as shown.
signal outfit_pressed

## How large an item's icon shows, a whole scale of its 28 × 28 pixels.
const ICON_SCALE: int = 2
## How wide the slot's name before its items is, so the items line up from row to row.
const SLOT_NAME_PX: float = 220.0

## The plan as shown, so the rows are rebuilt only when it changes.
var _shown: Array[Dictionary] = []

@onready var _rows: VBoxContainer = $Box/Scroll/Lists/Rows/Items


func _ready() -> void:
	($Box/Buttons/Cancel as Button).pressed.connect(back_pressed.emit)
	($Box/Buttons/Outfit as Button).pressed.connect(outfit_pressed.emit)


## Shows `plan` (Outfit.plan) for `adventurers`: a row for each adventurer it changes.
func show_plan(plan: Array[Dictionary], adventurers: Adventurers) -> void:
	if plan == _shown:
		return
	_shown = plan.duplicate(true)
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	for change: Dictionary in plan:
		_rows.add_child(_row(change, adventurers))


# The row of one adventurer's `change` (as Outfit.plan has it): their face, name and the title they
# are outfitted toward, then a line per slot, "old → new", then what it moves in their stats.
static func _row(change: Dictionary, adventurers: Adventurers) -> PanelContainer:
	var adventurer: String = change["adventurer"]
	var who: Dictionary = adventurers.roster[adventurer]
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Roster.ROW_GAP_PX)
	head.add_child(QuestBoard.face_token(Faces.seed_of(adventurer, who), adventurers.gear.worn[adventurer]))
	var name_label := QuestBoard.one_line(who["name"], &"RowTitle")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	head.add_child(QuestBoard.one_line("toward " + change["toward"], &"Caption"))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 12)
	lines.add_child(head)
	var slots: Dictionary = change["slots"]
	for slot: String in slots:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 16)
		var slot_name := QuestBoard.one_line(Gear.SLOTS[slot].to_upper(), &"Caption")
		slot_name.custom_minimum_size.x = SLOT_NAME_PX
		line.add_child(slot_name)
		_add_item(line, slots[slot][0])
		line.add_child(QuestBoard.one_line("→", &"Caption"))
		_add_item(line, slots[slot][1])
		lines.add_child(line)
	var gains := HFlowContainer.new()
	gains.add_theme_constant_override("h_separation", 16)
	var points: Dictionary = change["gains"]
	for stat: String in points:
		var part := QuestBoard.one_line("%s %s%d" % [Adventurers.STATS[stat], "+" if points[stat] > 0 else "−", absi(points[stat])], &"Gain" if points[stat] > 0 else &"Loss")
		gains.add_child(part)
	lines.add_child(gains)
	var row := PanelContainer.new()
	row.theme_type_variation = &"ProgressRow"
	row.add_child(lines)
	return row


# `item`'s icon and name onto `line`; "Empty" for none.
static func _add_item(line: HBoxContainer, item: String) -> void:
	if item.is_empty():
		line.add_child(QuestBoard.one_line("Empty", &"Caption"))
		return
	line.add_child(Adventurer.item_icon(item, ICON_SCALE))
	var name_label := Adventurer.item_name(item)
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_child(name_label)
