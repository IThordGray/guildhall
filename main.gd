extends Control

## Where the guild is saved. Tests point it elsewhere, so they never touch the player's save.
static var save_path: String = "user://save.cfg"

## The landscape rail, which holds the gold and the tabs.
const RAIL_WIDTH_PX: float = 200.0
## In landscape, the space between the screens and the rail or the window's sides, and between
## the board and the party picker.
const SIDE_MARGIN_PX: float = 44.0
## In landscape, the space between the screens and the window's top and bottom.
const END_MARGIN_PX: float = 32.0
## In landscape, the Desk, the Armory, the Outfit preview, the swap pick, the Market and the
## Ledger are a centred column at most this wide.
const COLUMN_WIDTH_PX: float = 1100.0
## In landscape, the share of the body's width the quest board or the labyrinth takes; the party
## picker has the rest.
const BOARD_SHARE: float = 0.42
## How long the "+N" from a claimed goal takes to rise to the gold counter and fade.
const COLLECT_SECONDS: float = 0.6
## How much the gold counter grows when a claimed goal's gold reaches it.
const COLLECT_PULSE_SCALE: float = 1.3
## What the confirmation sheet asks about when it confirms sending `_leaving` away: dismissing them,
## or swapping them for the walk-in.
const DISMISS: String = "dismiss"
const SWAP: String = "swap"
## What the confirmation sheet asks about when it confirms selling `_item` from the stash.
const SELL: String = "sell"
## What the confirmation sheet asks about when it confirms selling everything in the stash.
const SELL_ALL: String = "sell_all"
## What the confirmation sheet asks about when it confirms upgrading the room `_upgrading`.
const UPGRADE: String = "upgrade"
## What the confirmation sheet asks about when it confirms ranking the guild up.
const RANK_UP: String = "rank_up"
## What the confirmation sheet asks about when it confirms buying `_buying` at the Market, or
## selling all of `_material` there.
const BUY: String = "buy"
const SELL_MATERIAL: String = "sell_material"
## Play-testing only: the speeds the Test speed control cycles through.
const TEST_SPEEDS: Array[int] = [1, 10, 60]

var _clock: GameClock
var _gold: Gold
var _hall: Hall
var _dispatch: Dispatch
var _quest_board: Board
var _recruits: Recruits
var _walk_ins: WalkIns
var _goals: Goals
var _market: Market
var _storeroom: Storeroom
## The guild as the player last saw it on the Desk, which its "Since you last looked" compares with.
var _snapshot: Snapshot
## The slot the Give it a job screen is open for.
var _chosen_slot: String = ""
## What the confirmation sheet asks about: the damaged slot to restore, Hall.EXTENSION, UPGRADE,
## RANK_UP, DISMISS, SWAP, SELL, SELL_ALL, BUY or SELL_MATERIAL.
var _confirming: String = ""
## The adventurer DISMISS or SWAP sends away.
var _leaving: String = ""
## The stash item SELL sells.
var _item: String = ""
## The room UPGRADE upgrades.
var _upgrading: String = ""
## The slot of the Market's stock BUY buys, and the item it showed when tapped: BUY buys only that.
var _buy_slot: int = -1
var _buying: String = ""
## The labyrinth material SELL_MATERIAL sells all of.
var _material: String = ""
## The adventurer the Adventurer screen shows, or last showed.
var _shown_adventurer: String = ""
## The candidate's slot, or Roster.WALK_IN, the Adventurer screen shows instead; Roster.NO_VISITOR
## while it shows an adventurer. Who they were when opened, so their leaving is seen even when
## someone new takes their place.
var _shown_visitor: int = Roster.NO_VISITOR
var _visitor_who: Dictionary = {}
## The screen the Adventurer screen's Back returns to: the Roster, or the Desk.
var _adventurer_from: Control
## The screen the Reception's Back returns to: the Hall, or the Desk.
var _reception_from: Control
## The screen the party picker sends from and goes back to: the Work tab's board or labyrinth.
var _picker_from: Control
## Whether the window is wider than tall, so the landscape layout shows.
var _landscape: bool = false
## Each part that moves with the orientation: its portrait anchors and offsets as main.tscn has
## them, each a Vector4 of left, top, right, bottom.
var _portrait_places: Dictionary[Control, Array] = {}

@onready var _top_bar: Control = $TopBar
@onready var _build_label: Label = $TopBar/Row/BuildLabel
@onready var _gold_label: Label = $TopBar/Row/GoldLabel
@onready var _parties_label: Label = $TopBar/Row/PartiesLabel
@onready var _body: Control = $Body
@onready var _desk: Desk = $Body/Desk
@onready var _hall_view: HallView = $Body/HallView
@onready var _market_screen: MarketScreen = $Body/Market
@onready var _ledger: Ledger = $Body/Ledger
@onready var _board: QuestBoard = $Body/QuestBoard
@onready var _tab_bar: PanelContainer = $TabBar
@onready var _tabs: BoxContainer = $TabBar/Tabs
@onready var _rail_gold: Control = $TabBar/Tabs/Gold
@onready var _rail_gold_label: Label = $TabBar/Tabs/Gold/Label
@onready var _desk_tab: Button = $TabBar/Tabs/Desk
@onready var _hall_tab: Button = $TabBar/Tabs/Hall
@onready var _work_tab: Button = $TabBar/Tabs/Work
@onready var _people_tab: Button = $TabBar/Tabs/People
@onready var _needs_you_badge: Label = $TabBar/Tabs/Desk/Badge
@onready var _walk_in_badge: Label = $TabBar/Tabs/People/Badge
@onready var _roster: Roster = $Body/Roster
@onready var _adventurer: Adventurer = $Body/Adventurer
@onready var _armory: Armory = $Body/Armory
@onready var _outfit: OutfitScreen = $Body/Outfit
@onready var _reception: Reception = $Body/Reception
@onready var _swap_pick: SwapPick = $Body/SwapPick
@onready var _picker: PartyPicker = $Body/PartyPicker
@onready var _labyrinth: LabyrinthScreen = $Body/Labyrinth
@onready var _convert_panel: ConvertPanel = $Body/ConvertPanel
@onready var _confirm_sheet: ConfirmSheet = $ConfirmSheet
@onready var _tick: Timer = $Tick
@onready var _start: StartScreen = $Start
@onready var _test_speed: Button = $TopBar/Row/TestSpeed


func _ready() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	_build_label.text = BuildInfo.label(version)
	_hall_view.restore_pressed.connect(_confirm)
	_hall_view.job_pressed.connect(_on_job_pressed)
	_hall_view.send_pressed.connect(_on_go_send)
	_hall_view.extend_pressed.connect(_confirm.bind(Hall.EXTENSION))
	_hall_view.upgrade_pressed.connect(func(slot: String) -> void:
		_upgrading = slot
		_confirm(UPGRADE))
	_hall_view.reception_pressed.connect(_open_reception.bind(_hall_view))
	_hall_view.storeroom_pressed.connect(func(_slot: String) -> void: _open_armory())
	_hall_view.armory_pressed.connect(_open_armory)
	_armory.upgrade_pressed.connect(func() -> void:
		_upgrading = _hall.first_room("storeroom")
		_confirm(UPGRADE))
	# The checkpoint before brings loot due by now home under the rules as they were.
	_armory.selling_set.connect(func(quality: String, sell: bool) -> void:
		var now := _now()
		_checkpoint(now)
		_storeroom.set_selling(quality, sell)
		_checkpoint(now))
	_armory.keep_upgrades_set.connect(func(on: bool) -> void:
		var now := _now()
		_checkpoint(now)
		_storeroom.keep_upgrades = on
		_checkpoint(now))
	_armory.copies_set.connect(func(copies: int) -> void:
		var now := _now()
		_checkpoint(now)
		_storeroom.copies = copies
		_checkpoint(now))
	_armory.sell_all_pressed.connect(_confirm.bind(SELL_ALL))
	_hall_view.ledger_pressed.connect(_open_ledger)
	_ledger.back_pressed.connect(_close_ledger)
	_ledger.goals_card.claim_pressed.connect(_on_claim_pressed)
	_hall_view.market_pressed.connect(_open_market)
	_market_screen.back_pressed.connect(_close_market)
	_market_screen.buy_pressed.connect(func(slot: int, item: String) -> void:
		_buy_slot = slot
		_buying = item
		_confirm(BUY))
	_market_screen.sell_pressed.connect(func(material: String) -> void:
		_material = material
		_confirm(SELL_MATERIAL))
	_reception.back_pressed.connect(_close_reception)
	_reception.rank_up_pressed.connect(_confirm.bind(RANK_UP))
	_confirm_sheet.confirmed.connect(_on_confirmed)
	_convert_panel.convert_pressed.connect(_on_convert_pressed)
	_convert_panel.back_pressed.connect(_close_convert)
	_hall_tab.button_group.pressed.connect(_on_tab_pressed)
	# A decision made on the Desk, and leaving it by a tab or by what a Needs you row opens, is
	# looking: from then on it shows only what changes after, so a claim's gold is never news.
	_desk.claim_pressed.connect(func(goal: String, from: Vector2) -> void:
		_on_claim_pressed(goal, from)
		_look())
	_desk.promote_all_pressed.connect(func(adventurers: PackedStringArray) -> void:
		_promote(adventurers)
		_look())
	_desk.adventurer_pressed.connect(_open_adventurer.bind(_desk))
	_desk.reception_pressed.connect(_open_reception.bind(_desk))
	_desk.fallen_seen.connect(func(index: int) -> void:
		_dispatch.see_fallen(index)
		_checkpoint(_now())
		_look())
	_desk.hidden.connect(_look)
	_board.send_pressed.connect(_on_send_pressed)
	_board.labyrinth_pressed.connect(_show_work.bind(true))
	_labyrinth.board_pressed.connect(_show_work.bind(false))
	# The checkpoint before brings the party up to now as it was set; the one after sends it at once
	# when it is ready.
	_board.order_picked.connect(func(party: String, order: String) -> void:
		var now := _now()
		_checkpoint(now)
		_dispatch.adventurers.parties.set_order(party, order)
		_checkpoint(now))
	_board.mode_toggled.connect(func(party: String) -> void:
		var now := _now()
		_checkpoint(now)
		var parties := _dispatch.adventurers.parties
		parties.set_mode(party, Parties.BOLD if parties.mode(party) == Parties.SAFE else Parties.SAFE)
		_checkpoint(now))
	_board.elite_toggled.connect(func(party: String, on: bool) -> void:
		var now := _now()
		_checkpoint(now)
		_dispatch.adventurers.parties.set_elite_auto(party, on)
		_checkpoint(now))
	_picker.send_pressed.connect(_on_party_sent)
	_picker.back_pressed.connect(_close_picker)
	_picker.quest_left.connect(_close_picker)
	_labyrinth.send_pressed.connect(_on_floor_pressed)
	_roster.adventurer_pressed.connect(_open_adventurer.bind(_roster))
	_roster.hire_pressed.connect(_on_hire_pressed)
	_roster.visitor_pressed.connect(_open_visitor)
	_roster.accept_pressed.connect(_on_accept_pressed)
	_roster.turn_away_pressed.connect(_on_turn_away_pressed)
	_roster.swap_pressed.connect(_on_swap_pressed)
	_roster.name_typed.connect(func(party: String, typed: String) -> void:
		_dispatch.adventurers.parties.rename(party, typed)
		_checkpoint(_now()))
	# A move changes the ranks of the parties it touches, so the checkpoint before fills the board's
	# slots due by now with the parties as they were.
	_adventurer.party_pressed.connect(func(adventurer: String, to: String) -> void:
		var now := _now()
		_checkpoint(now)
		_dispatch.adventurers.parties.move(adventurer, to, _dispatch)
		_checkpoint(now))
	_swap_pick.picked.connect(_on_swap_picked)
	_swap_pick.back_pressed.connect(_close_swap_pick)
	_adventurer.dismiss_pressed.connect(_on_dismiss_pressed)
	_armory.back_pressed.connect(_on_armory_back)
	_armory.sell_pressed.connect(_on_sell_pressed)
	_armory.outfit_pressed.connect(_open_outfit)
	# The checkpoint before brings parties due home by now home as it was set.
	_armory.on_return_toggled.connect(func(on: bool) -> void:
		var now := _now()
		_checkpoint(now)
		_dispatch.adventurers.gear.outfit_on_return = on
		_checkpoint(now))
	_outfit.back_pressed.connect(_close_outfit)
	_outfit.outfit_pressed.connect(_on_outfit_pressed)
	_adventurer.back_pressed.connect(_on_adventurer_back)
	_adventurer.promote_pressed.connect(func(adventurer: String) -> void: _promote(PackedStringArray([adventurer])))
	_adventurer.wear_pressed.connect(_on_wear_pressed)
	_adventurer.take_off_pressed.connect(_on_take_off_pressed)
	# The checkpoint before brings parties due home by now home, outfitted as things were set.
	_adventurer.toward_pressed.connect(func(adventurer: String, title: String) -> void:
		var now := _now()
		_checkpoint(now)
		if title.is_empty():
			_dispatch.adventurers.gear.toward.erase(adventurer)
		else:
			_dispatch.adventurers.gear.toward[adventurer] = title
		_checkpoint(now))
	_adventurer.pin_pressed.connect(func(adventurer: String, slot: String, on: bool) -> void:
		var now := _now()
		_checkpoint(now)
		_dispatch.adventurers.gear.pin(adventurer, slot, on)
		_checkpoint(now))
	_adventurer.train_pressed.connect(_on_train_pressed)
	_adventurer.stop_training_pressed.connect(_on_stop_training_pressed)
	_adventurer.swiped.connect(_on_adventurer_swiped)
	_adventurer.tray_toggled.connect(_on_adventurer_tray_toggled)
	_adventurer.hire_pressed.connect(func() -> void: _on_hire_pressed(_shown_visitor))
	_adventurer.accept_pressed.connect(_on_accept_pressed)
	_adventurer.turn_away_pressed.connect(_on_turn_away_pressed)
	_adventurer.swap_pressed.connect(_on_swap_pressed)
	_tick.timeout.connect(_on_tick)
	_test_speed.pressed.connect(_on_test_speed_pressed)
	_start.continue_pressed.connect(_open_game)
	_start.new_game_pressed.connect(_on_new_game)
	for part: Control in [_tab_bar, _body, _desk, _board, _labyrinth, _roster, _adventurer, _armory, _outfit, _reception, _swap_pick, _convert_panel, _picker, _market_screen, _ledger]:
		_portrait_places[part] = [
			Vector4(part.anchor_left, part.anchor_top, part.anchor_right, part.anchor_bottom),
			Vector4(part.offset_left, part.offset_top, part.offset_right, part.offset_bottom),
		]
	_picker_from = _board
	get_window().size_changed.connect(_lay_out)
	_lay_out()
	_start.show_start(FileAccess.file_exists(save_path))


func _on_new_game() -> void:
	DirAccess.remove_absolute(save_path)
	_open_game()


# Loads the saved guild, or starts a fresh one when there is no save, and starts the tick.
func _open_game() -> void:
	_start.queue_free()
	_clock = GameClock.load_or_start(save_path)
	var now := _now()
	_gold = Gold.load_or_start(save_path)
	_hall = Hall.load_or_start(save_path, now)
	_dispatch = Dispatch.load_or_start(save_path, now)
	_dispatch.gold = _gold
	QuestBoard.worn = _dispatch.adventurers.gear.worn
	_quest_board = Board.load_or_start(save_path)
	_recruits = Recruits.load_or_start(save_path)
	_walk_ins = WalkIns.load_or_start(save_path)
	_goals = Goals.load_or_start(save_path)
	_market = Market.load_or_start(save_path)
	_storeroom = Storeroom.load_or_start(save_path)
	_snapshot = Snapshot.load_or_take(save_path, _gold, _dispatch, now)
	# What the Reception gives the guild depends on the hall the save holds; the stash's size
	# follows the hall at each checkpoint.
	_quest_board.reception_slots = _hall.reception("board_slots")
	_recruits.reception_slots = _hall.reception("candidate_slots")
	_arrive()


# Web sends only window focus events; mobile and desktop send the application ones. The tick
# being stopped marks the app as left, so the duplicates each platform sends do nothing.
func _notification(what: int) -> void:
	if _gold == null:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			_leave()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN, \
		NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_arrive()


func _arrive() -> void:
	if not _tick.is_stopped():
		return
	_clock.arrive(Time.get_unix_time_from_system())
	var now := _now()
	# A party back from its quest while the app was away needs nothing here: the checkpoint applies
	# its outcome and pays it. A summary of a room restored or converted while away
	# (Hall.finished_since_checkpoint(now)) goes here, before _checkpoint folds the absence in.
	_checkpoint(now)
	_tick.start()


func _leave() -> void:
	if _tick.is_stopped():
		return
	_look()
	_checkpoint(_now())
	_clock.leave(Time.get_unix_time_from_system())
	_tick.stop()


# Saving every tick keeps the save within a second of the moment the app was left: a web reload
# sends no notification, and a save made while the page unloads may never reach IndexedDB.
func _on_tick() -> void:
	_checkpoint(_now())


func _checkpoint(now: int) -> void:
	_hall.checkpoint(now)
	_hall.pay_taverns(_gold, now)
	_dispatch.adventurers.gear.stash_cap = _hall.stash_cap(now)
	# What an old save's adventurers wore beyond their four slots goes to the stash first, a full one
	# selling the worst as loot does. Only the first checkpoint after loading has any, and the
	# Storeroom's rules are not set until just below, so none of them sells what was worn.
	for item: String in _dispatch.adventurers.gear.take_left_over():
		_dispatch.stow_loot(item)
	_dispatch.kitchen_tiers = _hall.tier_times("kitchen")
	# Without a finished Storeroom its rules don't apply. One can't be taken down, and its rules
	# can't be changed before it is finished, so they apply from then on, away as when watching.
	_dispatch.storeroom = _storeroom if _hall.rooms_done("storeroom", now) > 0 else null
	Auto.checkpoint(_dispatch, _quest_board, now, _hall.added_at("board_slots"), _hall.tier_times("infirmary"), _hall.tier_times("map_room"), _hall.tier_times("quest_hall"), _hall.rank, _goals.is_unlocked(Goals.AUTO), _hall.ranked_at.get("C", -1), _goals.unlocked)
	_goals.count_home(_dispatch)
	_recruits.refill(_dispatch.adventurers, now, _hall.added_at("candidate_slots"), _walk_ins.waiting_name(), _hall.ranked_at.get("E", -1))
	_walk_ins.refill(_dispatch.adventurers, _recruits, now, _hall.ranked_at.get("E", -1))
	var file := ConfigFile.new()
	_clock.write(file, Time.get_unix_time_from_system())
	_gold.write(file)
	_hall.write(file)
	_dispatch.write(file)
	_quest_board.write(file)
	_recruits.write(file)
	_walk_ins.write(file)
	_goals.write(file)
	_market.write(file)
	_storeroom.write(file)
	_snapshot.write(file)
	if file.save(save_path) != OK:
		push_error("Could not save to " + save_path)
	_gold_label.text = str(_gold.amount)
	_rail_gold_label.text = _gold_label.text
	_parties_label.text = str(_dispatch.outings.size())
	_desk.show_since(_snapshot.lines(_gold, _dispatch), now - _snapshot.at)
	var needs_you := _desk.show_desk(_goals, _dispatch, _hall, now)
	_needs_you_badge.text = str(needs_you)
	_needs_you_badge.visible = needs_you > 0
	_walk_in_badge.visible = not _walk_ins.walk_in.is_empty()
	_hall_view.show_state(_hall, _dispatch, _quest_board.filled(), now)
	_hall_view.show_goal_strip(_goals, _dispatch, _hall, now)
	if _ledger.visible:
		_ledger.show_ledger(_goals, _dispatch, _hall, now)
	_hall_view.show_market_button(_goals.is_unlocked(Market.UNLOCK))
	if _market_screen.visible:
		_market_screen.show_market(_market, _dispatch.adventurers.gear, _dispatch.labyrinth, _dispatch.outings.size(), now)
	var story := _dispatch.open_story_quests(_goals.unlocked)
	var exploring_from := Auto.explore_from(_goals.unlocked, _hall.tier_times("map_room"))
	_board.show_board(_quest_board, _dispatch, now, _goals.is_unlocked(Goals.AUTO), story, _hall.ranked_at.has("C"), exploring_from >= 0 and exploring_from <= now)
	_picker.show_board(_quest_board, story, _dispatch.open_floors(_goals.unlocked), _dispatch.open_elites(_hall.ranked_at.get("C", -1), now))
	_board.show_switch(_goals.is_unlocked(Labyrinth.UNLOCK))
	if _labyrinth.visible:
		_labyrinth.show_labyrinth(_dispatch, _goals.unlocked, now, _hall.ranked_at.get("C", -1))
	_roster.show_dispatch(_dispatch, now)
	_roster.show_recruits(_recruits, _dispatch.adventurers, _gold, _hall.beds(now), _hall, now)
	_roster.show_walk_in(_walk_ins.walk_in, _dispatch.adventurers.roster.size() < _hall.beds(now))
	if _adventurer.visible:
		_show_adventurer(now)
	if _armory.visible:
		_show_armory(now)
	if _outfit.visible:
		# Once nothing would change, such as after the party it would change left, there is nothing
		# to preview.
		var plan := _outfit_plan()
		if plan.is_empty():
			_close_outfit()
		else:
			_outfit.show_plan(plan, _dispatch.adventurers)
	if _reception.visible:
		_reception.show_guild(_hall, _dispatch, now)
	if _swap_pick.visible:
		# The walk-in may have left, replaced by the next, whom the pick then names.
		if _walk_ins.walk_in.is_empty():
			_close_swap_pick()
		else:
			_swap_pick.show_dispatch(_walk_ins.waiting_name(), _dispatch, now)
	if _picker.visible and _picker.has_quest():
		_picker.show_dispatch(_dispatch, now)
	if _convert_panel.visible:
		_convert_panel.show_hall(_hall, _chosen_slot, _gold, now, _goals.unlocked)
	if _confirm_sheet.visible:
		_offer(now)


# Asks to confirm `what`, any of `_confirming`'s, before doing it.
func _confirm(what: String) -> void:
	_confirming = what
	_offer(_now())


# What `_confirming` costs and takes, and why it can't be done at `now`.
func _offer(now: int) -> void:
	# The walk-in may have left, or the one to send away died, since the sheet opened.
	if (_confirming == SWAP and _walk_ins.walk_in.is_empty()) or ((_confirming == DISMISS or _confirming == SWAP) and not _dispatch.adventurers.roster.has(_leaving)):
		_confirm_sheet.close()
	elif _confirming == DISMISS or _confirming == SWAP:
		var leaving: String = _dispatch.adventurers.roster[_leaving]["name"]
		var gone := _dispatch.adventurers.gear.leaving_with(_leaving)
		var note := "" if gone == 0 else ("1 item leaves with them" if gone == 1 else "%d items leave with them" % gone)
		if _confirming == DISMISS:
			_confirm_sheet.ask("Dismiss " + leaving, note, "Dismiss", _dispatch.dismiss_refusal(_leaving))
		else:
			_confirm_sheet.ask("Swap %s for %s" % [leaving, _walk_ins.waiting_name()], note, "Swap", _dispatch.dismiss_refusal(_leaving))
	elif _confirming == SELL:
		_confirm_sheet.ask("Sell " + Gear.ITEMS[_item]["name"], "+%d gold" % Gear.price(_item), "Sell", _dispatch.adventurers.gear.sell_refusal(_item))
	elif _confirming == SELL_ALL:
		# Loot arriving while it is open changes what it sells; with nothing left, there is nothing to ask.
		var count := _dispatch.adventurers.gear.stash.size()
		if count == 0:
			_confirm_sheet.close()
		else:
			_confirm_sheet.ask("Sell %d %s · %dg" % [count, "item" if count == 1 else "items", _dispatch.adventurers.gear.stash_gold()], "", "Sell all", "")
	elif _confirming == BUY:
		# A new stock may have taken the item's place since it was tapped: the rows show it instead.
		if _market.stock(now)[_buy_slot] != _buying:
			_confirm_sheet.close()
		else:
			_confirm_sheet.ask("Buy " + Gear.ITEMS[_buying]["name"], "%d gold" % Market.price(_buying), "Buy", _market.buy_refusal(_buy_slot, _gold, _dispatch.adventurers.gear, now))
	elif _confirming == SELL_MATERIAL:
		var count := int(_dispatch.labyrinth.materials.get(_material, 0))
		_confirm_sheet.ask("Sell %d %s" % [count, _material], "+%d gold" % (count * Market.MATERIAL_GOLD[_material]), "Sell", "")
	elif _confirming == Hall.EXTENSION:
		_confirm_sheet.offer("Build the first floor", Hall.EXTEND_GOLD, Hall.EXTEND_SECONDS, "Extend", _hall.extend_refusal(_gold, now))
	elif _confirming == RANK_UP:
		var rank_up: Dictionary = Hall.RANK_UPS[_hall.rank]
		_confirm_sheet.ask("Rank up to " + rank_up["to"], "%d gold" % rank_up["gold"], "Rank up", _hall.rank_up_refusal(_dispatch, now))
	elif _confirming == UPGRADE:
		var next := _hall.next_upgrade(_upgrading, now)
		var info: Dictionary = Hall.ROOM_TYPES[_hall.room_type(_upgrading)]
		_confirm_sheet.offer("Upgrade " + info["name"], next["gold"], next["seconds"], "Upgrade", _hall.upgrade_refusal(_upgrading, _gold, now), next.get("blurb", ""))
	else:
		var next := _hall.next_restore()
		_confirm_sheet.offer("Restore " + HallView.slot_name(_hall, _confirming), next["gold"], next["seconds"], "Restore", _hall.refusal(_confirming, _gold, now))


func _on_confirmed() -> void:
	var now := _now()
	if _confirming == DISMISS or _confirming == SWAP:
		_send_away(now)
		return
	if _confirming == SELL:
		_dispatch.adventurers.gear.sell(_item, _gold)
	elif _confirming == SELL_ALL:
		_dispatch.adventurers.gear.sell_all(_gold)
	elif _confirming == BUY:
		if _market.stock(now)[_buy_slot] == _buying:
			_market.buy(_buy_slot, _gold, _dispatch.adventurers.gear, now)
	elif _confirming == SELL_MATERIAL:
		_market.sell_all(_material, _dispatch.labyrinth, _gold)
	elif _confirming == Hall.EXTENSION:
		_hall.extend(_gold, now)
	elif _confirming == RANK_UP:
		# The checkpoint before brings the board, candidates and walk-ins up to now at the old rank.
		_checkpoint(now)
		_hall.rank_up(_dispatch, now)
	elif _confirming == UPGRADE:
		_hall.upgrade(_upgrading, _gold, now)
	else:
		_hall.restore(_confirming, _gold, now)
	_confirm_sheet.close()
	_checkpoint(now)


# Dismisses `_leaving`, or swaps them for the walk-in, as `_confirming` says. The checkpoint before
# fills the board's slots due by now with the guild as it was, so only refills after it can follow a
# top rank that leaves.
func _send_away(now: int) -> void:
	_checkpoint(now)
	var gone := false
	if _confirming == DISMISS:
		gone = _dispatch.dismiss(_leaving)
	elif not _walk_ins.walk_in.is_empty():
		gone = _walk_ins.swap(_leaving, _dispatch, _hall.beds(now))
	_confirm_sheet.close()
	if gone:
		if _adventurer.visible:
			_on_adventurer_back()
		if _swap_pick.visible:
			_close_swap_pick()
	_checkpoint(now)


# The checkpoint before brings what the goal counts up to now; the one after shows its reward and
# what it unlocked, and the next goals. Its gold rises from its Claim button, at `from`.
func _on_claim_pressed(goal: String, from: Vector2) -> void:
	var now := _now()
	_checkpoint(now)
	var claimed := _goals.claim(goal, _dispatch, _hall, _dispatch.story_done, now)
	_checkpoint(now)
	if claimed:
		_show_collected(Goals.GOALS[goal]["gold"], from)


# Purely a show of gold already added: a "+N" rises from `from` to the gold counter and fades,
# and the counter swells briefly. Each part frees or settles itself when its tween ends.
func _show_collected(amount: int, from: Vector2) -> void:
	var counter := _rail_gold_label if _landscape else _gold_label
	var rise := Label.new()
	rise.text = "+%d" % amount
	rise.theme_type_variation = &"GoldAmount"
	rise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rise)
	var half := rise.get_combined_minimum_size() / 2
	rise.global_position = from - half
	var fly := rise.create_tween().set_parallel()
	fly.tween_property(rise, "global_position", counter.get_global_rect().get_center() - half, COLLECT_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fly.tween_property(rise, "modulate:a", 0.0, COLLECT_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fly.chain().tween_callback(rise.queue_free)
	# The counter swells as the "+N" reaches it.
	counter.pivot_offset = counter.size / 2
	var pulse := counter.create_tween()
	pulse.tween_interval(COLLECT_SECONDS / 2)
	pulse.tween_property(counter, "scale", Vector2.ONE * COLLECT_PULSE_SCALE, COLLECT_SECONDS / 4)
	pulse.tween_property(counter, "scale", Vector2.ONE, COLLECT_SECONDS / 4)


func _on_job_pressed(slot: String) -> void:
	_chosen_slot = slot
	_convert_panel.show_hall(_hall, slot, _gold, _now(), _goals.unlocked)
	_hall_view.hide()
	_convert_panel.show()


func _on_convert_pressed(type: String) -> void:
	var now := _now()
	if _hall.convert_room(_chosen_slot, type, _gold, now, _goals.unlocked):
		_close_convert()
	_checkpoint(now)


func _close_convert() -> void:
	_convert_panel.hide()
	_hall_view.show()


# Opens the Reception from `from`, the Hall or the Desk, which Back returns to.
func _open_reception(from: Control) -> void:
	_reception_from = from
	_reception.show_guild(_hall, _dispatch, _now())
	from.hide()
	_reception.show()


func _close_reception() -> void:
	_reception.hide()
	_reception_from.show()


func _open_market() -> void:
	_market_screen.show_market(_market, _dispatch.adventurers.gear, _dispatch.labyrinth, _dispatch.outings.size(), _now())
	_hall_view.hide()
	_market_screen.show()


func _close_market() -> void:
	_market_screen.hide()
	_hall_view.show()


func _open_ledger() -> void:
	_ledger.show_ledger(_goals, _dispatch, _hall, _now())
	_hall_view.hide()
	_ledger.show()


func _close_ledger() -> void:
	_ledger.hide()
	_hall_view.show()


# Takes the guild as it is now as what the player last saw, so the Desk's "Since you last looked"
# shows only what changes after; the next checkpoint saves it.
func _look() -> void:
	_snapshot = Snapshot.of(_gold, _dispatch, _now())
	_desk.show_since(PackedStringArray(), 0)


func _on_send_pressed(quest: String) -> void:
	var now := _now()
	_picker.open(quest, _dispatch, now)
	_show_with_picker(_board, true)


func _on_floor_pressed(floor_id: String) -> void:
	_picker.open(floor_id, _dispatch, _now())
	_show_with_picker(_labyrinth, true)


# The seed comes from the global generator; the outcome it fixes is rolled from the seed alone. The
# outing, the last to leave, counts towards Goals' hand sends once it is home. A story quest goes
# while it is open, and a floor or an elite while it is open, with no board slot.
func _on_party_sent(quest: String, party: PackedStringArray) -> void:
	var now := _now()
	# Auto sends due by now go first, and a Quest hall finished since the last tick adds its slot.
	_checkpoint(now)
	var sent := false
	if Dispatch.is_story(quest):
		sent = quest in _dispatch.open_story_quests(_goals.unlocked) and _dispatch.send(quest, party, randi(), now, _hall.tier_times("infirmary"))
	elif Dispatch.is_floor(quest):
		sent = quest in _dispatch.open_floors(_goals.unlocked) and _dispatch.send(quest, party, randi(), now, _hall.tier_times("infirmary"))
	elif Dispatch.is_elite(quest):
		sent = quest in _dispatch.open_elites(_hall.ranked_at.get("C", -1), now) and _dispatch.send(quest, party, randi(), now, _hall.tier_times("infirmary"))
	else:
		sent = _quest_board.send(_dispatch, quest, party, randi(), now, _hall.added_at("board_slots"), _hall.tier_times("infirmary"), _hall.tier_times("map_room"), _hall.tier_times("quest_hall"), _hall.rank)
	if sent:
		_goals.sent_by_hand(_dispatch.outings.back())
		_close_picker()
	_checkpoint(now)


# Back to the board or labyrinth it was opened from, or, in landscape, its prompt; when
# another screen shows instead, it stays.
func _close_picker() -> void:
	_picker.close()
	_show_with_picker(_picker_from, _picker_from.visible or _picker.visible)


# Opens `adventurer` from `from`, the Roster or the Desk, which Back returns to. In landscape the
# roster stays beside them, without Back, unless their tray is open. One gone from the guild, such as
# one who died, opens `from` instead.
func _open_adventurer(adventurer: String, from: Control) -> void:
	if not _dispatch.adventurers.roster.has(adventurer):
		_adventurer_from = from
		_on_adventurer_back()
		return
	_shown_visitor = Roster.NO_VISITOR
	_shown_adventurer = adventurer
	_adventurer_from = from
	var beside := _landscape and from == _roster
	_adventurer.set_landscape(_landscape, beside)
	_show_adventurer(_now())
	from.visible = beside and not _adventurer.tray_open()
	_adventurer.show()


# The Roster tab. In landscape, the roster beside the adventurer last shown while they are still in
# the guild, else the first in roster order; in portrait, or with nobody in the guild, the roster
# alone, nobody marked.
func _show_roster() -> void:
	_shown_visitor = Roster.NO_VISITOR
	var roster := _dispatch.adventurers.roster
	if not _landscape or roster.is_empty():
		_roster.mark("")
		_roster.show()
		return
	_open_adventurer(_shown_adventurer if roster.has(_shown_adventurer) else roster.keys()[0], _roster)


# Opens the candidate in slot `visitor`, or the walk-in for Roster.WALK_IN, on the Adventurer
# screen: in landscape beside the roster, in portrait on its own with Back to it.
func _open_visitor(visitor: int) -> void:
	_shown_visitor = visitor
	_visitor_who = _visitor(visitor).get("who", {})
	_adventurer_from = _roster
	_adventurer.set_landscape(_landscape, _landscape)
	_show_adventurer(_now())
	_roster.visible = _landscape
	_adventurer.show()


# The candidate in slot `visitor`, or the walk-in for Roster.WALK_IN, as they are now; {} for nobody.
func _visitor(visitor: int) -> Dictionary:
	return _walk_ins.walk_in if visitor == Roster.WALK_IN else _recruits.candidates[visitor]


# Back to the roster once the candidate or walk-in shown has gone: in landscape beside the first
# adventurer, while there is one.
func _leave_visitor() -> void:
	_shown_visitor = Roster.NO_VISITOR
	if _landscape and not _dispatch.adventurers.roster.is_empty():
		_open_adventurer(_dispatch.adventurers.roster.keys()[0], _roster)
	else:
		_adventurer.hide()
		_show_roster()


# Beside the roster, the open tray takes the roster's column and gives it back when it closes.
func _on_adventurer_tray_toggled(open: bool) -> void:
	if _adventurer.visible and _landscape and _adventurer_from == _roster:
		_roster.visible = not open


func _on_sell_pressed(item: String) -> void:
	_item = item
	_confirm(SELL)


# Opens the Armory from the Hall, which Back returns to, counting what was sold from what the player
# had seen, which is now all of it.
func _open_armory() -> void:
	_armory.open(Vector2i(_storeroom.seen_items, _storeroom.seen_gold))
	_storeroom.see(_dispatch.sold_items, _dispatch.sold_gold)
	_hall_view.hide()
	_armory.show()
	_checkpoint(_now())


func _on_armory_back() -> void:
	_armory.hide()
	_hall_view.show()


# Shows the Armory at `now`, its Storeroom section only once a Storeroom is finished.
func _show_armory(now: int) -> void:
	_armory.show_gear(_dispatch.adventurers, not _outfit_plan().is_empty(), _hall.tier_times("storeroom"), now, _dispatch.outings.size())
	_armory.show_storeroom(_storeroom, _hall, _hall.first_room("storeroom") if _hall.rooms_done("storeroom", now) > 0 else "", _dispatch, now)


# What outfitting everyone home would change now (Outfit.plan).
func _outfit_plan() -> Array[Dictionary]:
	return Outfit.plan(_dispatch.adventurers, Outfit.everyone_home(_dispatch))


func _open_outfit() -> void:
	_outfit.show_plan(_outfit_plan(), _dispatch.adventurers)
	_armory.hide()
	_outfit.show()


func _close_outfit() -> void:
	_outfit.hide()
	_show_armory(_now())
	_armory.show()


# Every checkpoint shows the preview again, so it shows what outfitting now does, which this applies.
func _on_outfit_pressed() -> void:
	Outfit.by_hand(_dispatch)
	_close_outfit()
	_checkpoint(_now())


func _on_hire_pressed(slot: int) -> void:
	var now := _now()
	# A Common room finished since the last tick adds its slot before the hire.
	_hall.checkpoint(now)
	if _recruits.hire(slot, _dispatch.adventurers, _gold, _hall.beds(now), now, _hall.added_at("candidate_slots"), _walk_ins.waiting_name(), _hall.ranked_at.get("E", -1), _hall.tier_times("common_room")):
		_open_newcomer()
	_checkpoint(now)


func _on_accept_pressed() -> void:
	var now := _now()
	if _walk_ins.accept(_dispatch.adventurers, _hall.beds(now)):
		_open_newcomer()
	_checkpoint(now)


# Shows who just joined, last in the roster: in landscape beside it, in portrait with Back to it.
func _open_newcomer() -> void:
	_open_adventurer(_dispatch.adventurers.roster.keys().back(), _roster)


# The checkpoint takes a sheet showing the walk-in back to the roster.
func _on_turn_away_pressed() -> void:
	_walk_ins.turn_away()
	_checkpoint(_now())


func _on_swap_pressed() -> void:
	_swap_pick.show_dispatch(_walk_ins.waiting_name(), _dispatch, _now())
	_roster.hide()
	_adventurer.hide()
	_swap_pick.show()


func _on_swap_picked(adventurer: String) -> void:
	_leaving = adventurer
	_confirm(SWAP)


func _close_swap_pick() -> void:
	_swap_pick.hide()
	_show_roster()


func _on_dismiss_pressed(adventurer: String) -> void:
	_leaving = adventurer
	_confirm(DISMISS)


func _on_adventurer_swiped(step: int) -> void:
	_shown_adventurer = Roster.adventurer_after(_shown_adventurer, step, _dispatch.adventurers.roster)
	_show_adventurer(_now())


# Back to the screen the Adventurer screen was opened from: the Desk, or the Roster tab.
func _on_adventurer_back() -> void:
	_adventurer.hide()
	if _adventurer_from == _desk:
		_desk.show()
	else:
		_show_roster()


# Promotes each of `adventurers` who can be: one from their Promote, all from the Desk's Promote all.
# The checkpoint before fills the board's slots due by now at the ranks before, so only refills after
# it can draw on the new ranks.
func _promote(adventurers: PackedStringArray) -> void:
	var now := _now()
	_checkpoint(now)
	for adventurer: String in adventurers:
		_dispatch.adventurers.promote(adventurer, not _dispatch.quest_of(adventurer).is_empty())
	_checkpoint(now)


# The checkpoint shows the change on the Adventurer screen, which keeps its tray open.
func _on_wear_pressed(adventurer: String, index: int) -> void:
	_dispatch.wear(adventurer, index)
	_checkpoint(_now())


func _on_take_off_pressed(adventurer: String, slot: String) -> void:
	_dispatch.take_off(adventurer, slot)
	_checkpoint(_now())


func _on_train_pressed(adventurer: String) -> void:
	var now := _now()
	_dispatch.train(adventurer, _hall.training_places(now), now)
	_checkpoint(now)


func _on_stop_training_pressed(adventurer: String) -> void:
	var now := _now()
	_dispatch.stop_training(adventurer, now, _hall.stint_xp(now))
	_checkpoint(now)


# Shows the adventurer the Adventurer screen is on, as they are at `now`, their row marked while
# the roster is beside them; once they have gone from the guild, such as by dying, the screen they
# were opened from.
func _show_adventurer(now: int) -> void:
	if _shown_visitor != Roster.NO_VISITOR:
		_show_visitor(now)
		return
	if not _dispatch.adventurers.roster.has(_shown_adventurer):
		_on_adventurer_back()
		return
	_adventurer.show_adventurer(_shown_adventurer, _dispatch, _hall.training_places(now), now, _hall.stint_xp(now))
	_roster.mark(_shown_adventurer if _landscape and _adventurer_from == _roster else "")


# Shows the candidate or walk-in the Adventurer screen is on, as they are at `now`, their card marked
# while the roster is beside them; or, once they have gone, the roster.
func _show_visitor(now: int) -> void:
	var visitor := _visitor(_shown_visitor)
	if visitor.is_empty() or visitor["who"] != _visitor_who:
		_leave_visitor()
		return
	var beds := _hall.beds(now)
	var walk_in := _shown_visitor == Roster.WALK_IN
	var refusal := "" if walk_in else Recruits.refusal(_dispatch.adventurers, _gold, beds, Recruits.hire_gold(visitor), _hall)
	_adventurer.show_visitor(visitor, walk_in, refusal, _dispatch.adventurers.roster.size() < beds)
	_roster.mark("", _shown_visitor if _landscape else Roster.NO_VISITOR)


# A tab pressed in code does not signal its group, so the tab is shown here.
func _on_go_send() -> void:
	_work_tab.button_pressed = true
	_on_tab_pressed(_work_tab)


func _on_tab_pressed(tab: BaseButton) -> void:
	_desk.visible = tab == _desk_tab
	_hall_view.visible = tab == _hall_tab
	_market_screen.hide()
	_ledger.hide()
	_roster.hide()
	_adventurer.hide()
	_armory.hide()
	_outfit.hide()
	_reception.hide()
	_swap_pick.hide()
	_convert_panel.hide()
	_picker.close()
	_show_with_picker(_board, tab == _work_tab)
	if tab == _people_tab:
		_show_roster()


# Shows the Work tab's labyrinth when `labyrinth`, else its board, closing any quest or floor picked.
func _show_work(labyrinth: bool) -> void:
	_picker.close()
	if labyrinth:
		_labyrinth.show_labyrinth(_dispatch, _goals.unlocked, _now(), _hall.ranked_at.get("C", -1))
	_show_with_picker(_labyrinth if labyrinth else _board, true)


# The window's shape picks the layout, wider than tall being landscape: the rail instead of the
# top and bottom bars, and screens side by side. The design size turns with the window, so its
# short side stays the same either way.
func _lay_out() -> void:
	var window := get_window()
	var landscape := window.size.x > window.size.y
	if landscape == _landscape:
		return
	_landscape = landscape
	var roster_tab := _roster.visible or (_adventurer.visible and _adventurer_from == _roster)
	var portrait_size := Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	window.content_scale_size = Vector2i(portrait_size.y, portrait_size.x) if landscape else portrait_size
	_top_bar.visible = not landscape
	_rail_gold.visible = landscape
	_tabs.vertical = landscape
	_tab_bar.theme_type_variation = &"Rail" if landscape else &"BottomBar"
	_test_speed.reparent(_tabs if landscape else $TopBar/Row, false)
	_test_speed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if landscape else TextServer.AUTOWRAP_OFF
	_desk.set_landscape(landscape)
	_hall_view.set_landscape(landscape)
	_board.set_landscape(landscape)
	_adventurer.set_landscape(landscape)
	_picker.set_landscape(landscape)
	_reception.set_landscape(landscape)
	_labyrinth.set_landscape(landscape)
	_market_screen.set_landscape(landscape)
	_armory.set_landscape(landscape)
	_ledger.set_landscape(landscape)
	if not landscape:
		for part: Control in _portrait_places:
			_place(part, _portrait_places[part][0], _portrait_places[part][1])
	else:
		var full := Vector4(0, 0, 1, 1)
		_place(_tab_bar, Vector4(0, 0, 0, 1), Vector4(0, 0, RAIL_WIDTH_PX, 0))
		_place(_body, full, Vector4(RAIL_WIDTH_PX + SIDE_MARGIN_PX, END_MARGIN_PX, -SIDE_MARGIN_PX, -END_MARGIN_PX))
		_place(_board, Vector4(0, 0, BOARD_SHARE, 1), Vector4(0, 0, -SIDE_MARGIN_PX / 2, 0))
		_place(_labyrinth, Vector4(0, 0, BOARD_SHARE, 1), Vector4(0, 0, -SIDE_MARGIN_PX / 2, 0))
		_place(_adventurer, full, Vector4.ZERO)
		_place(_reception, full, Vector4.ZERO)
		# Where the Adventurer screen keeps its left column.
		_place(_roster, Vector4(0, 0, Adventurer.SIDE_SHARE, 1), Vector4(0, 0, -Adventurer.SIDE_GAP_PX / 2, 0))
		for column: Control in [_desk, _armory, _outfit, _swap_pick, _convert_panel, _market_screen, _ledger]:
			_place(column, Vector4(0.5, 0, 0.5, 1), Vector4(-COLUMN_WIDTH_PX / 2, 0, COLUMN_WIDTH_PX / 2, 0))
		_place(_picker, Vector4(BOARD_SHARE, 0, 1, 1), Vector4(SIDE_MARGIN_PX / 2, 0, 0, 0))
	_show_with_picker(_picker_from, _picker_from.visible or _picker.visible)
	# The Roster tab keeps the adventurer, candidate or walk-in it shows: beside the roster in
	# landscape, on their own screen with Back in portrait.
	if roster_tab and _adventurer.visible and _shown_visitor != Roster.NO_VISITOR:
		_open_visitor(_shown_visitor)
	elif roster_tab and landscape:
		_show_roster()
	elif roster_tab and _adventurer.visible:
		_open_adventurer(_shown_adventurer, _roster)


# Sets `control`'s anchors and offsets, each given as left, top, right, bottom. Anchors pushed
# past their opposite on the way are set again after, so the order of sides does not matter.
static func _place(control: Control, anchors: Vector4, offsets: Vector4) -> void:
	control.set_anchor_and_offset(SIDE_LEFT, anchors.x, offsets.x, true)
	control.set_anchor_and_offset(SIDE_TOP, anchors.y, offsets.y, true)
	control.set_anchor_and_offset(SIDE_RIGHT, anchors.z, offsets.z, true)
	control.set_anchor_and_offset(SIDE_BOTTOM, anchors.w, offsets.w, true)


# Shows `screen`, the Work tab's board or labyrinth, with the party picker, hiding the other; or
# hides them all when `shown` is false. In landscape the picker sits beside `screen`, prompting for a
# quest or a floor until one is picked; in portrait it takes `screen`'s place while one is picked.
func _show_with_picker(screen: Control, shown: bool) -> void:
	_picker_from = screen
	_picker.set_prompt("Pick a floor" if screen == _labyrinth else "Pick a quest")
	for each: Control in [_board, _labyrinth]:
		each.visible = shown and each == screen and (_landscape or not _picker.has_quest())
	_picker.visible = shown and (_landscape or _picker.has_quest())


func _now() -> int:
	return _clock.now(Time.get_unix_time_from_system())


# Play-testing only: runs game time faster while the app is open. Removing it means deleting this
# and the TestSpeed control; the clock then stays at ×1.
func _on_test_speed_pressed() -> void:
	var next := TEST_SPEEDS[(TEST_SPEEDS.find(_clock.speed) + 1) % TEST_SPEEDS.size()]
	_clock.set_speed(next, Time.get_unix_time_from_system())
	_test_speed.text = "Test speed ×%d" % next
