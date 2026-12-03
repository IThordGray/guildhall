class_name Ledger
extends Control

## Every goal Odile has open or done, in the goals card, each done one with Claim. The Hall's goal
## strip opens it.

## The player is done in the Ledger.
signal back_pressed

## The goals, whose claim_pressed asks to claim one.
@onready var goals_card: GoalsCard = $Box/Scroll/Goals
@onready var _parties: Control = $Box/Header/Parties
@onready var _parties_count: Label = $Box/Header/Parties/Count


func _ready() -> void:
	($Box/Back as Button).pressed.connect(back_pressed.emit)


## Landscape shows how many parties are out beside the title.
func set_landscape(landscape: bool) -> void:
	_parties.visible = landscape


## Shows the goals `goals` has open or done at `now` for the guild of `dispatch` and `hall`, and how
## many of its parties are out.
func show_ledger(goals: Goals, dispatch: Dispatch, hall: Hall, now: int) -> void:
	_parties_count.text = str(dispatch.outings.size())
	goals_card.show_goals(goals, dispatch, hall, dispatch.story_done, now)
