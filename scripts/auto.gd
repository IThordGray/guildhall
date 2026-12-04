class_name Auto
extends RefCounted

## Parties on an order other than Parties.REST (Parties.order) go out by themselves. Such a party is
## ready the moment every member is home, at full health, not injured and not training. On
## Parties.QUESTS it then takes the board quest
## its rank allows that pays the most gold among those whose shown chance's low end
## (Dispatch.chance_range) is at least LOWEST_LOW_END for its mode, ties going to the higher low end,
## then the earlier slot. With none, it waits and tries again whenever the board changes or it is
## ready again. A party whose Elite is on too (Parties.elite_auto) also weighs, by the same rule, the
## elite expedition open at that moment (Dispatch.open_elites), which can kill; only the first such
## party ready takes it. On Parties.EXPLORE it takes an open floor instead (`pick_floor`), or waits
## and tries again whenever it is ready again or a floor frees or opens. It all happens in
## `checkpoint`, from saved timestamps alone: the last
## REPLAY_SECONDS of an absence give the same as watching, and anything before them is settled by
## averages that track what playing gives, level-ups included, and the board drawn afresh, so a long
## absence stays quick. The averages never take an elite: the windows that open and close before the
## last REPLAY_SECONDS pass unseen.

## The lowest low end of a quest's shown chance, in whole percent, a party on Parties.QUESTS takes, by its
## mode (Parties.mode).
const LOWEST_LOW_END: Dictionary[String, int] = {Parties.SAFE: 70, Parties.BOLD: 40}
## How much of an absence, up to its end, is played out exactly; what comes before is settled by
## averages (`_average`) (stand-in).
const REPLAY_SECONDS: int = 3 * 3_600
## The averages go in chunks, everyone taking the level-ups their XP is enough for after each and
## each party re-planned with its new stats before the next, so a long absence grows parties about as
## playing does. A chunk ends at the first level-up its XP brings, and runs at most LEVEL_UP_SECONDS,
## or 1 / LEVEL_UP_SHARE of the time already averaged once that is longer, so stretches without a
## level-up go in few chunks (stand-ins).
const LEVEL_UP_SECONDS: int = 9_000
const LEVEL_UP_SHARE: int = 4


## Brings `dispatch` and `board` up to `now`. An absence longer than REPLAY_SECONDS is first settled
## up to REPLAY_SECONDS before `now` (`_settle`), with or without Auto parties. The rest is played
## out in time order: each party's
## return (Dispatch.checkpoint), each refill, quest leaving and reveal (Board.refill), and at each of
## those moments, each moment an Auto party becomes ready, Explore opens and each elite window
## opens, the sends of the Auto parties ready then, in party order, a quest or floor taken by one
## gone for the next, an elite among them for a guild that reached rank C at `rank_c_at`
## (Hall.ranked_at; negative for not yet).
## Each Auto send's outcome is fixed by a seed of the party, the quest and the time it leaves, never
## the global generator, so the same save always plays out the same way. Checkpointing once after an absence of up to REPLAY_SECONDS
## gives the same as checkpointing every second through it. Until the guild has unlocked Auto
## (`unlocked` false, see Goals), no party on Parties.QUESTS goes by itself, exactly or averaged; a
## party on Parties.EXPLORE goes from `explore_from` on, the goals unlocked being `goals_unlocked`
## (Goals.unlocked). The other arguments are as for Board.send.
static func checkpoint(dispatch: Dispatch, board: Board, now: int, quest_halls_done: PackedInt64Array, infirmary_tiers: PackedInt64Array = PackedInt64Array(), map_room_tiers: PackedInt64Array = PackedInt64Array(), quest_hall_tiers: PackedInt64Array = PackedInt64Array(), guild_rank: String = Hall.STARTING_RANK, unlocked: bool = true, rank_c_at: int = -1, goals_unlocked: PackedStringArray = PackedStringArray()) -> void:
	var at := maxi(now, dispatch.checked_at)
	if at - REPLAY_SECONDS > dispatch.checked_at:
		_settle(dispatch, board, at - REPLAY_SECONDS, quest_halls_done, infirmary_tiers, map_room_tiers, quest_hall_tiers, guild_rank, unlocked, LEVEL_UP_SECONDS, goals_unlocked)
	var exploring_from := explore_from(goals_unlocked, map_room_tiers)
	var time := dispatch.checked_at
	while true:
		dispatch.checkpoint(time, infirmary_tiers)
		board.refill(dispatch, time, quest_halls_done, map_room_tiers, quest_hall_tiers, guild_rank)
		var parties := dispatch.adventurers.parties
		for party: Dictionary in parties.parties:
			var id: String = party["id"]
			if not _goes(parties.order(id), unlocked, exploring_from, time) or seconds_to_ready(dispatch, id, time) != 0:
				continue
			if parties.order(id) == Parties.EXPLORE:
				var floor_id := pick_floor(dispatch, id, goals_unlocked)
				if not floor_id.is_empty():
					dispatch.send(floor_id, party["members"], hash([id, floor_id, time]), time, infirmary_tiers)
				continue
			var elites: Dictionary[String, int] = {}
			if parties.elite_auto(id):
				elites = dispatch.open_elites(rank_c_at, time)
			var quest := pick(dispatch, board, id, time, elites)
			if quest.is_empty():
				continue
			if Dispatch.is_elite(quest):
				dispatch.send(quest, party["members"], hash([id, quest, time]), time, infirmary_tiers)
			else:
				board.send(dispatch, quest, party["members"], hash([id, quest, time]), time, quest_halls_done, infirmary_tiers, map_room_tiers, quest_hall_tiers, guild_rank)
		if time >= at:
			return
		var next := _next_change(dispatch, board, time, rank_c_at, exploring_from)
		time = at if next == -1 or next > at else next


## The unix seconds from which a party on Parties.EXPLORE goes by itself: once the labyrinth is open
## among `goals_unlocked` (Goals.unlocked, Labyrinth.UNLOCK), the moment the guild's first Map room
## is finished (`map_room_tiers`, Hall.tier_times); -1 for never.
static func explore_from(goals_unlocked: PackedStringArray, map_room_tiers: PackedInt64Array) -> int:
	if Labyrinth.UNLOCK not in goals_unlocked or map_room_tiers.is_empty():
		return -1
	return map_room_tiers[0]


# Whether a party on `order` goes by itself at `at`: on Parties.QUESTS while Auto is `unlocked`; on
# Parties.EXPLORE from `exploring_from` (`explore_from`) on; never on Parties.REST.
static func _goes(order: String, unlocked: bool, exploring_from: int, at: int) -> bool:
	if order == Parties.QUESTS:
		return unlocked
	return order == Parties.EXPLORE and exploring_from >= 0 and exploring_from <= at


## The floor the party with `id`, on Parties.EXPLORE, takes once ready, of the floors open to a guild
## whose goals have unlocked `goals_unlocked` (Dispatch.open_floors), as `_floor_for` picks it with
## the floors parties are out on taken; "" for none.
static func pick_floor(dispatch: Dispatch, id: String, goals_unlocked: PackedStringArray) -> String:
	return _floor_for(dispatch, id, dispatch.open_floors(goals_unlocked), _floors_out(dispatch))


# The floors parties are out on.
static func _floors_out(dispatch: Dispatch) -> PackedStringArray:
	var out := PackedStringArray()
	for outing: Dictionary in dispatch.outings:
		if Dispatch.is_floor(outing["quest"]):
			out.append(outing["quest"])
	return out


# Of the `open` floors, from the top (Dispatch.open_floors), the one the party with `id` explores:
# of those its rank allows (Challenges.can_join) and not `taken`, the deepest below 100% explored,
# else the deepest; "" for none.
static func _floor_for(dispatch: Dispatch, id: String, open: PackedStringArray, taken: PackedStringArray) -> String:
	var party_rank := dispatch.adventurers.parties.rank(id, dispatch.adventurers.roster)
	var deepest_free := ""
	for index: int in range(open.size() - 1, -1, -1):
		var floor_id := open[index]
		if floor_id in taken or not Challenges.can_join(party_rank, Dispatch.QUESTS[floor_id]["rank"]):
			continue
		if dispatch.labyrinth.explored_percent(floor_id) < 100:
			return floor_id
		if deepest_free.is_empty():
			deepest_free = floor_id
	return deepest_free


## Seconds from `now` until the party with `id` is ready, as for an Auto party, whatever its order:
## 0 when ready; the longest of its members' healing and injuries while that is all it waits
## on; -1 while anyone is out or training, which time alone doesn't end.
static func seconds_to_ready(dispatch: Dispatch, id: String, now: int) -> int:
	var left := 0
	for adventurer: String in dispatch.adventurers.parties.party(id)["members"]:
		if not dispatch.quest_of(adventurer).is_empty() or dispatch.training.has(adventurer):
			return -1
		left = maxi(left, maxi(dispatch.seconds_to_full(adventurer, now), dispatch.injury_left(adventurer, now)))
	return left


## The quest on `board`, or of the open `elites` (Dispatch.open_elites), the party with `id` takes at
## `now` with Auto, as its mode has it; "" for none.
static func pick(dispatch: Dispatch, board: Board, id: String, now: int, elites: Dictionary[String, int] = {}) -> String:
	var parties := dispatch.adventurers.parties
	var members: PackedStringArray = parties.party(id)["members"]
	var lowest: int = LOWEST_LOW_END[parties.mode(id)]
	var picked := ""
	var picked_gold := 0
	var picked_low := 0
	# The elites after the slots, so a tie goes to the board.
	for quest: String in Array(board.slots) + elites.keys():
		if quest.is_empty() or not dispatch.party_refusal(quest, members, now).is_empty():
			continue
		var low := dispatch.chance_range(quest, members).x
		var gold: int = Dispatch.QUESTS[quest]["gold"]
		# Strictly better only, so a tie goes to the earlier slot.
		if low >= lowest and (picked.is_empty() or gold > picked_gold or (gold == picked_gold and low > picked_low)):
			picked = quest
			picked_gold = gold
			picked_low = low
	return picked


# The soonest unix seconds after `now` at which anything an Auto party's pick depends on may change by
# time alone: a party's return, the board changing, an Auto party becoming ready, Explore opening at
# `exploring_from` (`explore_from`) while a party is on it, or, while one on Parties.QUESTS has
# Elite on in a guild that reached rank C at `rank_c_at`, an elite window opening. -1 for none.
static func _next_change(dispatch: Dispatch, board: Board, now: int, rank_c_at: int, exploring_from: int) -> int:
	var times: Array[int] = [board.next_change(dispatch, now)]
	for outing: Dictionary in dispatch.outings:
		times.append(dispatch.back_at(outing))
	var parties := dispatch.adventurers.parties
	for party: Dictionary in parties.parties:
		var order := parties.order(party["id"])
		var left := seconds_to_ready(dispatch, party["id"], now)
		if order != Parties.REST and left > 0:
			times.append(now + left)
		if order == Parties.EXPLORE:
			times.append(exploring_from)
		if rank_c_at >= 0 and order == Parties.QUESTS and parties.elite_auto(party["id"]):
			times.append((Labyrinth.elite_period(now) + 1) * Labyrinth.ELITE_EVERY)
	var soonest := -1
	for time: int in times:
		if time > now and (soonest == -1 or time < soonest):
			soonest = time
	return soonest


# Brings `dispatch` and `board` up to `to` with no Auto send, so never an elite, whatever a party's
# Elite (Parties.elite_auto): parties out come home as their quests
# decide, at their own time; each Auto party's questing (`_plans`) or exploring (`_explore_plans`)
# from its first moment ready and going (`_goes`) on is planned and settled (`_average`), in chunks
# of at most `chunk_seconds`
# (LEVEL_UP_SECONDS), each ending at the first level-up its XP brings (`_first_level_up`) or the
# first floor it explores to Labyrinth.NEXT_FLOOR_AT or 100% (`_first_floor_change`), and followed
# by every level-up anyone's XP is enough for (Adventurers.level_up_all), with the slower refill up to
# the moment the Quest hall reaches Board.FAST_REFILL_TIER and the faster from then on; each party so
# settled then comes home at `to`, outfitted as a return is (Dispatch.outfit_home); and the board
# is drawn afresh at `to` (Board.redraw). The other arguments are as for `checkpoint`.
static func _settle(dispatch: Dispatch, board: Board, to: int, quest_halls_done: PackedInt64Array, infirmary_tiers: PackedInt64Array, map_room_tiers: PackedInt64Array, quest_hall_tiers: PackedInt64Array, guild_rank: String, unlocked: bool, chunk_seconds: int = LEVEL_UP_SECONDS, goals_unlocked: PackedStringArray = PackedStringArray()) -> void:
	var parties := dispatch.adventurers.parties
	var exploring_from := explore_from(goals_unlocked, map_room_tiers)
	var ready_at: Dictionary[String, int] = {}
	var time := dispatch.checked_at
	while true:
		dispatch.checkpoint(time, infirmary_tiers)
		for party: Dictionary in parties.parties:
			var id: String = party["id"]
			var order := parties.order(id)
			if ready_at.has(id) or not _goes(order, unlocked, exploring_from, to):
				continue
			var left := seconds_to_ready(dispatch, id, time)
			var ready := time + left
			if order == Parties.EXPLORE:
				ready = maxi(ready, exploring_from)
			if left >= 0 and ready <= to:
				ready_at[id] = ready
		var next := -1
		for outing: Dictionary in dispatch.outings:
			var back := dispatch.back_at(outing)
			if back <= to and (next == -1 or back < next):
				next = back
		if next == -1:
			break
		time = next
	dispatch.checkpoint(to, infirmary_tiers)
	var slots := board.reception_slots + quest_halls_done.size()
	var fast_from := Board.fast_refill_from(quest_hall_tiers)
	# What each chunk's whole numbers leave over, for the next (`_whole`).
	var carry := {}
	var first: int = to if ready_at.is_empty() else ready_at.values().min()
	var since := first
	while since < to:
		var until := mini(to, since + maxi(chunk_seconds, (since - first) / LEVEL_UP_SHARE))
		# A chunk ends where the faster refill starts.
		if fast_from > since and fast_from < until:
			until = fast_from
		var questing: Dictionary[String, int] = {}
		var exploring: Dictionary[String, int] = {}
		for id: String in ready_at:
			if parties.order(id) == Parties.EXPLORE:
				exploring[id] = maxi(ready_at[id], since)
			else:
				questing[id] = maxi(ready_at[id], since)
		var fast := fast_from >= 0 and since >= fast_from
		var plans := _plans(dispatch, slots, questing, until, infirmary_tiers, guild_rank, fast)
		plans.append_array(_explore_plans(dispatch, exploring, until, infirmary_tiers, goals_unlocked))
		# And at the first level-up its XP brings, or the first floor that opens the next or is
		# cleared, so the parties choose again with it.
		var cut := mini(_first_level_up(dispatch, plans, until, carry), _first_floor_change(dispatch, plans, until, carry))
		if cut < until:
			until = cut
			plans = _plans(dispatch, slots, questing, until, infirmary_tiers, guild_rank, fast)
			plans.append_array(_explore_plans(dispatch, exploring, until, infirmary_tiers, goals_unlocked))
		_average(dispatch, plans, until, carry)
		for adventurer: String in dispatch.adventurers.roster:
			dispatch.adventurers.level_up_all(adventurer)
		since = until
	# The averaged parties end it home, in party order.
	for party: Dictionary in parties.parties:
		if ready_at.has(party["id"]) and ready_at[party["id"]] < to:
			dispatch.outfit_home(party["members"])
	board.redraw(dispatch, to, quest_halls_done, map_room_tiers, quest_hall_tiers, guild_rank)


# Plans, by expected values, the questing of each party in `ready_at`, from the unix seconds it is
# first ready there up to `to`, with a board of `slots` slots refilling twice as fast when
# `fast_refill`, in a guild of `guild_rank` whose Infirmary reached its tiers at `infirmary_tiers`
# (Hall.tier_times). In party order, each party takes its part of what the board offers (`_offered`)
# of the quests it would take (`_takes`): a cycle is a quest and the healing after it (faster from
# each Infirmary tier on, Dispatch.INFIRMARY_HEAL_RATES), then a wait for the next such quest to
# come up unless one is waiting on the board. Of a quest a party after it takes too it gets those
# that come up while it is home, and of one no party after it takes, all it keeps up with; what it
# leaves is for the parties after it. Each plan, in party order, as {"id", "start": its first
# ready moment, "members", "luck", "cycles", "share": of the cycles by quest, and per cycle "gold",
# "xp": each member's, as the Kitchen's tier has it over the cycles (Dispatch.kitchen_tiers),
# "drops", "reputation" and "successes" by quest rank}.
static func _plans(dispatch: Dispatch, slots: int, ready_at: Dictionary[String, int], to: int, infirmary_tiers: PackedInt64Array, guild_rank: String, fast_refill: bool) -> Array[Dictionary]:
	var parties := dispatch.adventurers.parties
	# Each quest the board offers the guild, by its Board.draw_chance, worked out once.
	var draws := {}
	for quest: String in Dispatch.QUESTS:
		var chance := Board.draw_chance(quest, dispatch.adventurers, guild_rank)
		if chance > 0.0:
			draws[quest] = chance
	var takes := {}
	var taken := {}
	var seen := {}
	var learned := {}
	# First the quests some party tries on what it is shown, whose challenges its first return makes
	# known to every party; then those some party keeps taking on its known chance at the guild's tries
	# so far, which soon count in full; then what each party takes with those counted.
	for again: int in 3:
		taken = {}
		for id: String in ready_at:
			takes[id] = _takes(dispatch, id, draws, seen, learned)
			taken.merge(takes[id])
		if again == 0:
			seen = taken
		else:
			learned = taken
	var offered := _offered(slots, taken, draws, fast_refill)
	var plans: Array[Dictionary] = []
	# The last party, in party order, that takes each quest.
	var last_taker := {}
	for party: Dictionary in parties.parties:
		if takes.has(party["id"]) and ready_at[party["id"]] < to:
			for quest: String in takes[party["id"]]:
				last_taker[quest] = party["id"]
	for party: Dictionary in parties.parties:
		var id: String = party["id"]
		if not takes.has(id):
			continue
		var take: Dictionary = takes[id]
		var start: int = ready_at[id]
		# How many quests it would take come up a second, and of them, those no party after it takes,
		# which wait on the board for it while it is out.
		var rate := 0.0
		var waiting := 0.0
		for quest: String in take:
			rate += offered.get(quest, 0.0)
			if last_taker.get(quest, "") == id:
				waiting += offered.get(quest, 0.0)
		if rate == 0.0 or start >= to:
			continue
		# A cycle is a try, the healing after it, then a wait for the next quest it would take to come
		# up: over each span between Infirmary and Kitchen tiers, the seconds a try takes on average, as
		# they come up, healing at that span's rate; how many of the cycles fall at each Kitchen tier;
		# and the seconds it is out or healing in all.
		var cycles := 0.0
		var busy_seconds := 0.0
		var kitchen_cycles: Array[float] = []
		kitchen_cycles.resize(Dispatch.KITCHEN_XP_PERCENT.size() + 1)
		kitchen_cycles.fill(0.0)
		var breaks: Array[int] = []
		for time: int in infirmary_tiers + dispatch.kitchen_tiers:
			breaks.append(time)
		breaks.sort()
		breaks.append(to)
		var since := start
		for at: int in breaks:
			var until := clampi(at, since, to)
			var infirmary := Dispatch.tier_at(infirmary_tiers, since)
			var heal_rate: int = 1 if infirmary == 0 else Dispatch.INFIRMARY_HEAL_RATES[infirmary - 1]
			var seconds := 0.0
			var busy_each := 0.0
			for quest: String in take:
				var each: float = offered.get(quest, 0.0)
				var busy: float = take[quest]["seconds"] + take[quest]["heal"] / heal_rate
				# Home again, it waits for the next quest only when none is waiting for it, as a queue
				# has it: 1 less the quests waiting for it that come up while it is away; the quest it
				# was on hardly can, being out.
				var others := waiting - (each if last_taker.get(quest, "") == id else 0.0)
				seconds += each / rate * (busy + maxf(0.0, 1.0 - others * busy) / rate)
				busy_each += each / rate * busy
			var span := (until - since) / seconds
			cycles += span
			busy_seconds += span * busy_each
			kitchen_cycles[Dispatch.tier_at(dispatch.kitchen_tiers, since)] += span
			since = until
		var plan := {"id": id, "start": start, "members": party["members"], "luck": dispatch.party_stat(party["members"], "luck"), "cycles": cycles, "share": {}, "gold": 0.0, "xp": 0.0, "drops": 0.0, "reputation": 0.0, "successes": {}}
		var share: Dictionary = plan["share"]
		# What share of each quest as it comes up it takes, the rest gone to the parties after it: a
		# quest a party after it takes too, only while it is home; one waiting for it, the rest of
		# what it takes, all of it while it keeps up.
		var taken_a_second := cycles / (to - start)
		var shared := rate - waiting
		var shared_part := clampf(1.0 - busy_seconds / (to - start), 0.0, 1.0)
		var waiting_part := 0.0
		if waiting > 0.0:
			waiting_part = clampf((taken_a_second - shared * shared_part) / waiting, 0.0, 1.0)
		if shared > 0.0:
			shared_part = (taken_a_second - waiting * waiting_part) / shared
		# A cycle's XP at each Kitchen tier.
		var xp_by_tier: Array[float] = []
		xp_by_tier.resize(kitchen_cycles.size())
		xp_by_tier.fill(0.0)
		for quest: String in take:
			var each: float = offered.get(quest, 0.0)
			if each == 0.0:
				continue
			var part := waiting_part if last_taker.get(quest, "") == id else shared_part
			offered[quest] = each * (1.0 - part)
			share[quest] = each * part / taken_a_second
			for key: String in ["gold", "drops", "reputation"]:
				plan[key] += share[quest] * take[quest][key]
			for tier: int in xp_by_tier.size():
				xp_by_tier[tier] += share[quest] * take[quest]["xp"][tier]
			var rank: String = Dispatch.QUESTS[quest]["rank"]
			plan["successes"][rank] = plan["successes"].get(rank, 0.0) + share[quest] * take[quest]["chance"]
		# Each cycle's XP is as the Kitchen's tier then has it, averaged over the cycles.
		for tier: int in xp_by_tier.size():
			plan["xp"] += kitchen_cycles[tier] / cycles * xp_by_tier[tier]
		plans.append(plan)
	return plans


# Plans, by expected values, the exploring of each party in `ready_at`, on Parties.EXPLORE, from
# the unix seconds it is first ready there up to `to`, in a guild whose goals have unlocked
# `goals_unlocked` and whose Infirmary reached its tiers at `infirmary_tiers`. In party order, each
# takes the floor `_floor_for` picks, with the floors parties are out on and those taken before it
# gone; the parties then share those floors (`_floor_shares`), each trying each floor it holds for
# its share of the time: a cycle is a try and the healing after it, faster from each Infirmary tier
# on. One plan per party and floor it holds, in party order, as `_plans` gives it, its "share" all
# that floor, with "floor" and, per cycle, "explored" percent and "material".
static func _explore_plans(dispatch: Dispatch, ready_at: Dictionary[String, int], to: int, infirmary_tiers: PackedInt64Array, goals_unlocked: PackedStringArray) -> Array[Dictionary]:
	var open := dispatch.open_floors(goals_unlocked)
	var out := _floors_out(dispatch)
	var taken := PackedStringArray()
	var exploring := PackedStringArray()
	for party: Dictionary in dispatch.adventurers.parties.parties:
		var id: String = party["id"]
		if not ready_at.has(id) or ready_at[id] >= to:
			continue
		exploring.append(id)
		var floor_id := _floor_for(dispatch, id, open, out + taken)
		if not floor_id.is_empty():
			taken.append(floor_id)
	var shares := _floor_shares(dispatch, exploring, taken)
	var breaks: Array[int] = []
	for time: int in infirmary_tiers + dispatch.kitchen_tiers:
		breaks.append(time)
	breaks.sort()
	breaks.append(to)
	var plans: Array[Dictionary] = []
	for id: String in exploring:
		var members: PackedStringArray = dispatch.adventurers.parties.party(id)["members"]
		for floor_id: String in taken:
			var share: float = shares[id][floor_id]
			if share == 0.0:
				continue
			var try := _try(dispatch, floor_id, members, dispatch.challenge_chances(floor_id, members), dispatch.try_points(floor_id))
			# Over each span between Infirmary and Kitchen tiers, as many cycles as fit in its share of
			# the span at that span's healing rate, counted by the Kitchen's tier.
			var start: int = ready_at[id]
			var cycles := 0.0
			var kitchen_cycles: Array[float] = []
			kitchen_cycles.resize(Dispatch.KITCHEN_XP_PERCENT.size() + 1)
			kitchen_cycles.fill(0.0)
			var since := start
			for at: int in breaks:
				var until := clampi(at, since, to)
				var infirmary := Dispatch.tier_at(infirmary_tiers, since)
				var heal_rate: int = 1 if infirmary == 0 else Dispatch.INFIRMARY_HEAL_RATES[infirmary - 1]
				var span: float = share * (until - since) / (try["seconds"] + try["heal"] / heal_rate)
				cycles += span
				kitchen_cycles[Dispatch.tier_at(dispatch.kitchen_tiers, since)] += span
				since = until
			var chance: float = try["chance"]
			var xp := 0.0
			for tier: int in kitchen_cycles.size():
				xp += kitchen_cycles[tier] / cycles * try["xp"][tier]
			plans.append({
				"id": id, "start": start, "members": members, "luck": dispatch.party_stat(members, "luck"),
				"cycles": cycles, "share": {floor_id: 1.0}, "gold": try["gold"], "xp": xp, "drops": try["drops"],
				"reputation": try["reputation"], "successes": {Dispatch.QUESTS[floor_id]["rank"]: chance},
				"floor": floor_id,
				"explored": chance * Labyrinth.SUCCESS_EXPLORED + (1.0 - chance) * Labyrinth.FAILURE_EXPLORED,
				"material": chance * Labyrinth.SUCCESS_MATERIAL + (1.0 - chance) * Labyrinth.FAILURE_MATERIAL,
			})
	return plans


# How much of its time each party of `ids` spends on each of `floors`, 0 to 1, by party id then
# floor. Whichever party is ready while a floor is free takes it, so parties exploring trade floors as
# their returns fall: every way of holding all of `floors` at once, each held by a different party
# its rank allows (Challenges.can_join), comes up as often, and a party with none in a way waits.
static func _floor_shares(dispatch: Dispatch, ids: PackedStringArray, floors: PackedStringArray) -> Dictionary:
	var held := {}
	for id: String in ids:
		held[id] = {}
		for floor_id: String in floors:
			held[id][floor_id] = 0.0
	var ways := _hold(dispatch, ids, floors, PackedStringArray(), held)
	for id: String in ids:
		for floor_id: String in floors:
			held[id][floor_id] /= ways
	return held


# Counts, into `held` by party id then floor, the ways the parties of `ids` not in `holders` can hold
# the rest of `floors`, `holders` holding those before them in order, as `_floor_shares` has them;
# returns how many ways there are.
static func _hold(dispatch: Dispatch, ids: PackedStringArray, floors: PackedStringArray, holders: PackedStringArray, held: Dictionary) -> int:
	if holders.size() == floors.size():
		for index: int in holders.size():
			held[holders[index]][floors[index]] += 1.0
		return 1
	var floor_rank: String = Dispatch.QUESTS[floors[holders.size()]]["rank"]
	var ways := 0
	for id: String in ids:
		if id in holders or not Challenges.can_join(dispatch.adventurers.parties.rank(id, dispatch.adventurers.roster), floor_rank):
			continue
		holders.append(id)
		ways += _hold(dispatch, ids, floors, holders, held)
		holders.remove_at(holders.size() - 1)
	return ways


# The unix seconds, up to `to`, at which the first floor explored in `plans` (`_explore_plans`)
# reaches Labyrinth.NEXT_FLOOR_AT, opening the floor below, or 100%, after which the deepest floor
# not yet cleared is chosen, with what earlier chunks left over in `carry` (`_whole`); `to` when none
# does.
static func _first_floor_change(dispatch: Dispatch, plans: Array[Dictionary], to: int, carry: Dictionary) -> int:
	# Each floor's percent explored a second, by every plan on it, from the earliest start among them.
	var a_second := {}
	var start := {}
	for plan: Dictionary in plans:
		if not plan.has("floor"):
			continue
		var floor_id: String = plan["floor"]
		a_second[floor_id] = a_second.get(floor_id, 0.0) + plan["cycles"] * plan["explored"] / (to - int(plan["start"]))
		start[floor_id] = mini(start.get(floor_id, to), int(plan["start"]))
	var first := to
	for floor_id: String in a_second:
		var explored := dispatch.labyrinth.explored_percent(floor_id)
		if explored >= 100 or a_second[floor_id] <= 0.0:
			continue
		var mark := Labyrinth.NEXT_FLOOR_AT if explored < Labyrinth.NEXT_FLOOR_AT else 100
		var left: float = mark - explored - carry.get(floor_id + ":explored", 0.0)
		first = mini(first, start[floor_id] + maxi(1, ceili(left / a_second[floor_id])))
	return first


# The unix seconds, up to `to`, at which the first member of `plans` (`_plans`) levels up as their
# XP comes in, with what earlier chunks left over in `carry` (`_whole`); `to` when nobody does.
static func _first_level_up(dispatch: Dispatch, plans: Array[Dictionary], to: int, carry: Dictionary) -> int:
	# Each member's XP a second, by every plan of their party, which all start together.
	var a_second := {}
	var start := {}
	for plan: Dictionary in plans:
		for member: String in plan["members"]:
			a_second[member] = a_second.get(member, 0.0) + plan["cycles"] * plan["xp"] / (to - int(plan["start"]))
			start[member] = int(plan["start"])
	var first := to
	for member: String in a_second:
		if a_second[member] <= 0.0:
			continue
		var left: float = dispatch.adventurers.xp_needed(member) - dispatch.adventurers.xp[member] - carry.get(member + ":xp", 0.0)
		first = mini(first, start[member] + maxi(1, ceili(left / a_second[member])))
	return first


# Settles `plans` (`_plans`, `_explore_plans`) up to `to`: each party earns its cycles' gold, the
# guild their expected reputation rounded down (never taking it below 0), and each member their XP
# and their expected successes by quest rank, each rounded down, and adds their tries, revealing the
# quests tried; a floor explored gets its cycles' exploring and material as a return adds them
# (Labyrinth.explore), its clear bonus included; each
# a whole number with what earlier chunks left over in `carry` (`_whole`). Its loot is the expected
# number of items, each drawn by a seed of the party, its floor, its first ready moment and the
# cycle, put into
# the stash in time order across parties as a return puts it (Dispatch.stow_loot), selling what is
# worst once it is full. The averages deal no damage, so its members, ready when they began, end
# home, at full health and uninjured; nobody is injured or dies in them.
static func _average(dispatch: Dispatch, plans: Array[Dictionary], to: int, carry: Dictionary) -> void:
	# Each drop as [unix seconds, index in plans, cycle].
	var drops: Array[Array] = []
	for index: int in plans.size():
		var plan := plans[index]
		var cycles: float = plan["cycles"]
		var per_cycle: float = plan["drops"]
		for drop: int in range(1, _whole(carry, plan["id"] + ":drops", cycles * per_cycle, false) + 1):
			var cycle := mini(ceili(drop / per_cycle), ceili(cycles))
			drops.append([plan["start"] + roundi(cycle * (to - plan["start"]) / cycles), index, cycle])
	drops.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for drop: Array in drops:
		var plan := plans[drop[1]]
		dispatch.stow_loot(Gear.loot_item(hash([plan["id"], plan.get("floor", ""), plan["start"], drop[2]]), plan["luck"]))
	for plan: Dictionary in plans:
		var cycles: float = plan["cycles"]
		var id: String = plan["id"]
		dispatch.gold.earn(_whole(carry, id + ":gold", cycles * plan["gold"], false))
		dispatch.reputation = maxi(0, dispatch.reputation + _whole(carry, id + ":reputation", cycles * plan["reputation"], true))
		for member: String in plan["members"]:
			dispatch.adventurers.gain_xp(member, _whole(carry, member + ":xp", cycles * plan["xp"], false))
			for rank: String in plan["successes"]:
				dispatch.adventurers.add_successes(member, rank, _whole(carry, member + ":" + rank, cycles * plan["successes"][rank], true))
		if plan.has("floor"):
			var floor_id: String = plan["floor"]
			dispatch.labyrinth.explore(floor_id, _whole(carry, floor_id + ":explored", cycles * plan["explored"], false), _whole(carry, floor_id + ":material", cycles * plan["material"], false), dispatch.gold)
		var share: Dictionary = plan["share"]
		for quest: String in share:
			var tried := _whole(carry, quest, cycles * share[quest], false)
			if tried > 0:
				dispatch.tries[quest] = int(dispatch.tries.get(quest, 0)) + tried
				if not dispatch.unknown_challenges(quest).is_empty():
					dispatch.revealed.append(quest)


# `amount` plus what earlier chunks left over under `key` in `carry`, as a whole number: rounded down
# when `down`, else to the nearest, and never below 0 for an `amount` that isn't. What is left over
# stays in `carry` for the next chunk, so chunking never loses or adds a part.
static func _whole(carry: Dictionary, key: String, amount: float, down: bool) -> int:
	var total: float = carry.get(key, 0.0) + amount
	var whole := floori(total) if down else roundi(total)
	if amount >= 0.0:
		whole = maxi(0, whole)
	carry[key] = total - whole
	return whole


# The quests the party with `id` would take with Auto: those of `draws` (the quests the board offers,
# as `_plans` has them) that its rank allows and whose low end its mode takes: the shown one; for a
# quest in `seen`, which some party tries, so its challenges are soon known, the one with every
# challenge known and the guild's tries so far; for a quest in `learned`, which some party keeps
# taking, with the most try points (Dispatch.MOST_TRY_POINTS) too. Its chance counts the lucky
# breaks the party's Luck brings.
# Each with what a try at it can be expected to bring: {"seconds": the quest's, "heal": the healing
# back to full from its expected damage with no Infirmary, in seconds, "gold", "xp": each member's
# by the Kitchen's tier, none first (Dispatch.xp_share), "drops": items, "reputation": the guild's
# (Dispatch.REPUTATION), "chance": of success, 0 to 1}.
static func _takes(dispatch: Dispatch, id: String, draws: Dictionary, seen: Dictionary, learned: Dictionary) -> Dictionary:
	var parties := dispatch.adventurers.parties
	var members: PackedStringArray = parties.party(id)["members"]
	var party_rank := parties.rank(id, dispatch.adventurers.roster)
	var takes := {}
	for quest: String in draws:
		var info: Dictionary = Dispatch.QUESTS[quest]
		if not Challenges.can_join(party_rank, info["rank"]):
			continue
		var low := dispatch.chance_range(quest, members).x
		var points := Dispatch.MOST_TRY_POINTS if learned.has(quest) else dispatch.try_points(quest)
		var challenges := dispatch.challenge_chances(quest, members)
		# Every quest in `learned` is in `seen` too.
		if seen.has(quest):
			low = Outcome.chance_range(challenges, 0, points).x
		if low < LOWEST_LOW_END[parties.mode(id)]:
			continue
		takes[quest] = _try(dispatch, quest, members, challenges, points)
	return takes


# What a try of `members` at `quest`, meeting its challenges at `challenges` (Dispatch.challenge_chances)
# with `points` from tries, can be expected to bring, as `_takes` has it, its chance counting the
# lucky breaks the party's Luck brings.
static func _try(dispatch: Dispatch, quest: String, members: PackedStringArray, challenges: Array[int], points: int) -> Dictionary:
	var info: Dictionary = Dispatch.QUESTS[quest]
	var spirit := dispatch.party_stat(members, "spirit")
	var luck := dispatch.party_stat(members, "luck")
	# How often a send gets a lucky break (Outcome.lucky_break), 0 to 1.
	var lucky := mini(Outcome.MOST_LUCKY_BREAK_PERCENT, Outcome.LUCKY_BREAK_PERCENT_PER_POINT * luck) / 100.0
	var chance := ((1.0 - lucky) * Outcome.chance_percent(challenges, points) + lucky * Outcome.chance_percent(challenges, points, true)) / 100.0
	var heal := _expected_damage(chance, Outcome.MOST_DAMAGE[info["rank"]], spirit, luck) * Dispatch.HEAL_SECONDS / Dispatch.HEAL_POINTS
	var xp: Array[float] = []
	for kitchen: int in Dispatch.KITCHEN_XP_PERCENT.size() + 1:
		xp.append(chance * Dispatch.xp_share(info["xp"], true, members.size(), kitchen) + (1.0 - chance) * Dispatch.xp_share(info["xp"], false, members.size(), kitchen))
	return {
		"seconds": info["seconds"],
		"heal": heal,
		"gold": chance * info["gold"] + (1.0 - chance) * Dispatch.failure_gold(quest),
		"xp": xp,
		"drops": Gear.loot_percent(info["rank"], luck) / 100.0,
		"reputation": chance * Dispatch.REPUTATION[info["rank"]] - (1.0 - chance) * Dispatch.FAILURE_REPUTATION,
		"chance": chance,
	}


# Each quest of `chances`, the quests the board offers by their Board.draw_chance, by how many come
# up a second on a board of `slots` slots refilling twice as fast when `fast_refill`. A slot draws
# each so; one in `taken`, which some party takes, goes at once and its slot refills after
# Board.slot_refill_seconds, while any other sits until it leaves, after EXPIRE_SECONDS, then
# refills. A slot draws only among quests not on the other slots, which mostly
# hold quests nobody takes, sitting there: so within a rank, the quests taken come up more often.
static func _offered(slots: int, taken: Dictionary, chances: Dictionary, fast_refill: bool) -> Dictionary:
	# Each rank's quests offered and, of them, taken.
	var ranks := {}
	for quest: String in chances:
		var rank: String = Dispatch.QUESTS[quest]["rank"]
		ranks[rank] = ranks.get(rank, Vector2i()) + Vector2i(1, 1 if taken.has(quest) else 0)
	# How many of the other slots hold a quest of each rank that nobody takes, on average.
	var sitting := {}
	var slot_seconds := _slot_seconds(chances, taken, fast_refill)
	for quest: String in chances:
		var rank: String = Dispatch.QUESTS[quest]["rank"]
		if not taken.has(quest):
			sitting[rank] = sitting.get(rank, 0.0) + (slots - 1) * chances[quest] * Board.EXPIRE_SECONDS[rank] / slot_seconds
	var offered := {}
	for quest: String in chances:
		var rank: String = Dispatch.QUESTS[quest]["rank"]
		var count: Vector2i = ranks[rank]
		var rank_chance: float = chances[quest] * count.x
		var free := maxf(count.x - sitting.get(rank, 0.0), maxf(count.y, 1.0))
		offered[quest] = rank_chance / free if taken.has(quest) else rank_chance * (1.0 - count.y / free) / (count.x - count.y)
	slot_seconds = _slot_seconds(offered, taken, fast_refill)
	for quest: String in offered:
		offered[quest] *= slots / slot_seconds
	return offered


# The seconds a slot takes on average from one draw to the next, drawing each quest with its
# chance in `chances`, those in `taken` going at once, refilling twice as fast when `fast_refill`.
static func _slot_seconds(chances: Dictionary, taken: Dictionary, fast_refill: bool) -> float:
	var seconds := 0.0
	for quest: String in chances:
		var rank: String = Dispatch.QUESTS[quest]["rank"]
		seconds += chances[quest] * (Board.slot_refill_seconds(rank, fast_refill) + (0 if taken.has(quest) else Board.EXPIRE_SECONDS[rank]))
	return seconds


# The damage each member of a party with `spirit` and `luck` in all can expect from a quest that
# deals at most `most`, succeeding at `chance` (0 to 1), as Outcome.roll deals it.
static func _expected_damage(chance: float, most: int, spirit: int, luck: int) -> float:
	var half := floori(most / 2.0)
	var kept := (100 - mini(Outcome.MOST_SPIRIT_CUT, Outcome.SPIRIT_CUT_PER_POINT * spirit)) / 100.0
	var failure_kept := kept * (100 - mini(Outcome.MOST_LUCK_CUT, Outcome.LUCK_CUT_PER_POINT * luck)) / 100.0
	return chance * half / 2.0 * kept + (1.0 - chance) * (half + most) / 2.0 * failure_kept
