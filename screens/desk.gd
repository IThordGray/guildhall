class_name Desk
extends Control

## Where the game opens: what changed since the player last looked, then what waits on a decision
## from them, in Needs you. Done goals to claim, who can be promoted, a rank-up the guild is ready
## for, and deaths not yet seen; each row makes its decision or opens where it is made. With nothing
## to decide, one line says so.

## The player asked to claim the done goal `goal`, from its row's Claim centred at `from` on screen.
signal claim_pressed(goal: String, from: Vector2)
## The player asked to promote everyone in `adventurers`, the row's, as Promote on each would.
signal promote_all_pressed(adventurers: PackedStringArray)
## The player tapped the promotion row, to see `adventurer`, the first who can be promoted.
signal adventurer_pressed(adventurer: String)
## The player tapped the rank-up row, to rank up at the Reception.
signal reception_pressed
## The player saw the death at `index` in Dispatch.fallen.
signal fallen_seen(index: int)

## What the rows were built from: the goals to claim, who can be promoted, whether the guild can rank
## up, and the deaths not yet seen; so the rows are rebuilt only when one of them changes.
var _shown: Array = []
## The lines "Since you last looked" shows, so they are rebuilt only when they change.
var _since_shown: PackedStringArray = PackedStringArray()

@onready var _parties: Control = $Scroll/Box/Header/Parties
@onready var _parties_count: Label = $Scroll/Box/Header/Parties/Count
@onready var _since: Control = $Scroll/Box/Since
@onready var _since_title: Label = $Scroll/Box/Since/Box/Title
@onready var _since_lines: VBoxContainer = $Scroll/Box/Since/Box/Lines
@onready var _needs_you_header: Control = $Scroll/Box/NeedsYouHeader
@onready var _needs_you_count: Label = $Scroll/Box/NeedsYouHeader/Count
@onready var _needs_you: VBoxContainer = $Scroll/Box/NeedsYou
@onready var _nothing: Label = $Scroll/Box/Nothing


func _ready() -> void:
	_needs_you.draw.connect(QuestBoard.draw_card.bind(_needs_you))
	_needs_you.sort_children.connect(_needs_you.queue_redraw)


## Landscape shows how many parties are out beside the title.
func set_landscape(landscape: bool) -> void:
	_parties.visible = landscape


## Shows "Since you last looked", `seconds` after the snapshot it compares with: `lines`, what changed
## since (Snapshot.lines), a line each; hidden when nothing did.
func show_since(lines: PackedStringArray, seconds: int) -> void:
	_since_title.text = "Since you last looked · " + Duration.long_label(seconds)
	if lines == _since_shown:
		return
	_since_shown = lines
	_since.visible = not lines.is_empty()
	for line: Node in _since_lines.get_children():
		_since_lines.remove_child(line)
		line.queue_free()
	for line: String in lines:
		_since_lines.add_child(QuestBoard.one_line(line, &"Secondary"))


## Shows what needs a decision at `now` from the guild of `goals`, `dispatch` and `hall`: a row per
## done goal, one for everyone who can be promoted, one while the guild can rank up, and one per death
## not yet seen. Returns how many rows it shows, which the Desk tab's badge counts.
func show_desk(goals: Goals, dispatch: Dispatch, hall: Hall, now: int) -> int:
	_parties_count.text = str(dispatch.outings.size())
	var claims := PackedStringArray()
	for goal: String in goals.shown(dispatch, hall, dispatch.story_done, now):
		if goals.state(goal, dispatch, hall, dispatch.story_done, now) == Goals.State.DONE:
			claims.append(goal)
	var adventurers := dispatch.adventurers
	var promotable := PackedStringArray()
	for adventurer: String in adventurers.roster:
		if adventurers.can_promote(adventurer, not dispatch.quest_of(adventurer).is_empty()):
			promotable.append(adventurer)
	var rank_up := hall.rank_up_refusal(dispatch, now).is_empty()
	var shown := [claims, promotable, rank_up, dispatch.unseen_fallen()]
	if shown != _shown:
		_shown = shown
		for row: Node in _needs_you.get_children():
			_needs_you.remove_child(row)
			row.queue_free()
		for goal: String in claims:
			_needs_you.add_child(_claim_row(goal))
		if not promotable.is_empty():
			_needs_you.add_child(_promote_row(promotable, adventurers.roster))
		if rank_up:
			_needs_you.add_child(_rank_up_row(hall.rank))
		for index: int in dispatch.unseen_fallen():
			_needs_you.add_child(_fallen_row(index, dispatch.fallen[index]))
		var count := _needs_you.get_child_count()
		_needs_you_count.text = str(count)
		_needs_you_header.visible = count > 0
		_needs_you.visible = count > 0
		_nothing.visible = count == 0
	return _needs_you.get_child_count()


# The row of the done goal `goal`, its reward and what it unlocks, with Claim, which claims it.
func _claim_row(goal: String) -> Control:
	var info: Dictionary = Goals.GOALS[goal]
	var reward := GoalsCard.reward(goal)
	var unlocks := PackedStringArray()
	for unlock: String in info["unlocks"]:
		unlocks.append(GoalsCard.UNLOCK_NAMES[unlock])
	if not unlocks.is_empty():
		reward += " · Unlocks " + ", ".join(unlocks)
	var claim := _action("Claim")
	claim.pressed.connect(func() -> void: claim_pressed.emit(goal, claim.get_global_rect().get_center()))
	return Touch.whole_card(_row(null, "Claim: " + info["name"], &"RowTitle", reward, claim), claim)


# The row of everyone in `promotable` who can be promoted, the first's face first, with Promote all;
# a tap anywhere else on it opens the first.
func _promote_row(promotable: PackedStringArray, roster: Dictionary) -> Control:
	var names := PackedStringArray()
	for adventurer: String in promotable:
		names.append(roster[adventurer]["name"])
	var promote := _action("Promote all")
	promote.pressed.connect(promote_all_pressed.emit.bind(promotable))
	var card := _row(QuestBoard.token(promotable[0], roster), "%d can be promoted" % promotable.size(), &"RowTitle", ", ".join(names), promote)
	var row := QuestBoard.tap_row(card, adventurer_pressed.emit.bind(promotable[0]))
	# Promote all keeps its own press; the rest of the row opens the first.
	promote.mouse_filter = Control.MOUSE_FILTER_STOP
	return row


# The row saying the guild of rank `rank` can rank up, which opens the Reception.
func _rank_up_row(rank: String) -> Control:
	var open := _action("Reception ›")
	open.pressed.connect(reception_pressed.emit)
	var rank_up: Dictionary = Hall.RANK_UPS[rank]
	return Touch.whole_card(_row(null, "Rank up ready", &"RowTitle", "To rank %s · %dg" % [rank_up["to"], rank_up["gold"]], open), open)


# The row saying who died in `death`, the death at `index` in Dispatch.fallen, and on which elite,
# with OK, which marks it seen.
func _fallen_row(index: int, death: Dictionary) -> Control:
	var ok := _action("OK")
	ok.pressed.connect(fallen_seen.emit.bind(index))
	var who: String = death["name"]
	return Touch.whole_card(_row(QuestBoard.token(who.left(1), {}), who + " fell", &"AlertTitle", Dispatch.QUESTS[death["quest"]]["name"], ok), ok)


static func _action(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"GoldLink"
	return button


# A Needs you row: `picture`, if any, then `title` in `look` over `sub` on one line, then `action`.
static func _row(picture: Control, title: String, look: StringName, sub: String, action: Button) -> PanelContainer:
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(QuestBoard.one_line(title, look))
	words.add_child(QuestBoard.one_line(sub, &"Caption"))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", QuestBoard.ROW_GAP_PX)
	if picture != null:
		line.add_child(picture)
	line.add_child(words)
	line.add_child(action)
	var row := PanelContainer.new()
	row.theme_type_variation = &"CardRow"
	row.add_child(line)
	return row
