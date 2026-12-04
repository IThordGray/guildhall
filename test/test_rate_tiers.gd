extends GutTest

const EVERYONE: PackedStringArray = ["bram", "ilse", "tobin", "maren"]


## A new game's hall at 1_000, ranked D, with its side room a finished `type` from 1_005 and its
## backroom restored and empty, the builder free, paid from `gold`.
func _hall_with_room(type: String, gold: Gold) -> Hall:
	var hall := Hall.new(1_000)
	hall.rank = "D"
	assert_true(hall.restore("side_left", gold, 1_000))
	hall.checkpoint(1_001)
	assert_true(hall.restore("back_left", gold, 1_001))
	hall.checkpoint(1_003)
	assert_true(hall.convert_room("side_left", type, gold, 1_003), type)
	hall.checkpoint(1_005)
	return hall


## A guild of the four starters at `at`, nobody out or training.
func _guild(at: int) -> Dispatch:
	var dispatch := Dispatch.new(at)
	dispatch.adventurers = Adventurers.new(EVERYONE)
	return dispatch


# --- Tavern ---


func test_a_taverns_pay_grows_to_30_then_75_an_hour_each_tier_counting_from_when_it_was_reached() -> void:
	var gold := Gold.new(10_000)
	var hall := _hall_with_room("tavern", gold)
	# Finished at 1_005: an hour at 10.
	assert_eq(hall.pay_taverns(gold, 4_605), 10)
	# Tier 2 from 4_609: 3_604 s at 10 an hour, then an hour at 30, 40.01 in all.
	assert_true(hall.upgrade("side_left", gold, 4_605))
	var before := gold.amount
	assert_eq(hall.pay_taverns(gold, 8_209), 30)
	assert_eq(gold.amount, before + 30)
	# Tier 3 from 8_219: then 3_610 s at 30 and an hour at 75, 115.09 in all.
	hall.checkpoint(8_209)
	assert_true(hall.upgrade("side_left", gold, 8_209))
	before = gold.amount
	assert_eq(hall.pay_taverns(gold, 11_819), 75)
	assert_eq(gold.amount, before + 75)
	# No cap: a day later, a day at 75.
	assert_eq(hall.pay_taverns(gold, 11_819 + 86_400), 1_800)


func test_one_checkpoint_after_10_hours_spanning_a_tavern_upgrade_pays_what_checkpointing_every_second_does() -> void:
	var away_gold := Gold.new(10_000)
	var away := _hall_with_room("tavern", away_gold)
	var watched_gold := Gold.new(10_000)
	var watched := _hall_with_room("tavern", watched_gold)
	assert_true(away.upgrade("side_left", away_gold, 1_005))
	assert_true(watched.upgrade("side_left", watched_gold, 1_005))
	var before := watched_gold.amount
	for now: int in range(1_005, 1_005 + 36_000 + 1):
		watched.checkpoint(now)
		watched.pay_taverns(watched_gold, now)
	# 4 s at 10 an hour, then 35_996 s at 30 from tier 2 at 1_009: 299.98.
	assert_eq(watched_gold.amount, before + 299)
	away.checkpoint(1_005 + 36_000)
	assert_eq(away.pay_taverns(away_gold, 1_005 + 36_000), 299)
	assert_eq(away_gold.amount, watched_gold.amount)


# --- Training room ---


func test_a_stint_gives_up_to_20_xp_at_tier_1_and_40_at_tiers_2_and_3_still_1_xp_per_6_seconds() -> void:
	var gold := Gold.new(10_000)
	var hall := _hall_with_room("training_room", gold)
	var dispatch := _guild(1_005)
	# Level 10, whose next level needs 450 XP, so all the XP stays banked.
	dispatch.adventurers.levels["bram"] = 10
	assert_true(dispatch.train("bram", hall.training_places(1_005), 1_005))
	assert_eq(dispatch.training_xp("bram", 1_245, hall.stint_xp(1_245)), 20)
	assert_eq(dispatch.training_seconds_left("bram", 1_005, hall.stint_xp(1_005)), 120)
	# The cap is the tier's when read: tier 2 from 1_249 lifts the running stint to 40.
	hall.checkpoint(1_245)
	assert_true(hall.upgrade("side_left", gold, 1_245))
	assert_eq(dispatch.training_xp("bram", 1_248, hall.stint_xp(1_248)), 20)
	assert_eq(dispatch.training_xp("bram", 1_249, hall.stint_xp(1_249)), 40)
	assert_eq(dispatch.stop_training("bram", 1_249, hall.stint_xp(1_249)), 40)
	assert_eq(dispatch.adventurers.xp["bram"], 40)
	# A stint at tier 2.
	assert_true(dispatch.train("bram", hall.training_places(1_249), 1_249))
	assert_eq(dispatch.training_seconds_left("bram", 1_249, hall.stint_xp(1_249)), 240)
	for at: Array in [[1_249 + 120, 20], [1_249 + 239, 39], [1_249 + 240, 40], [1_249 + 86_400, 40]]:
		assert_eq(dispatch.training_xp("bram", at[0], hall.stint_xp(at[0])), at[1], str(at[0]))
	var stopped := 1_249 + 86_400
	assert_eq(dispatch.stop_training("bram", stopped, hall.stint_xp(stopped)), 40)
	# A stint at tier 3.
	hall.checkpoint(stopped)
	assert_true(hall.upgrade("side_left", gold, stopped))
	var tier_3 := stopped + 10
	assert_eq(hall.tier("side_left", tier_3), 3)
	assert_true(dispatch.train("bram", hall.training_places(tier_3), tier_3))
	assert_eq(dispatch.training_xp("bram", tier_3 + 86_400, hall.stint_xp(tier_3 + 86_400)), 40)
	assert_eq(dispatch.stop_training("bram", tier_3 + 86_400, hall.stint_xp(tier_3 + 86_400)), 40)
	assert_eq(dispatch.adventurers.xp["bram"], 120)


func test_a_tier_3_training_room_takes_two_trainees_at_once_and_a_third_is_refused() -> void:
	var gold := Gold.new(10_000)
	var hall := _hall_with_room("training_room", gold)
	var dispatch := _guild(1_005)
	assert_true(dispatch.train("bram", hall.training_places(1_005), 1_005))
	assert_eq(dispatch.training_refusal("ilse", hall.training_places(1_005), 1_005), Dispatch.NO_TRAINING_PLACE)
	# Tier 2, from 1_009, still has one place.
	assert_true(hall.upgrade("side_left", gold, 1_005))
	hall.checkpoint(1_009)
	assert_false(dispatch.train("ilse", hall.training_places(1_009), 1_009))
	# Tier 3, from 1_019, has two.
	assert_true(hall.upgrade("side_left", gold, 1_009))
	assert_false(dispatch.train("ilse", hall.training_places(1_018), 1_018))
	assert_true(dispatch.train("ilse", hall.training_places(1_019), 1_019))
	assert_eq(dispatch.training_refusal("tobin", hall.training_places(1_019), 1_019), Dispatch.NO_TRAINING_PLACE)
	assert_false(dispatch.train("tobin", hall.training_places(1_019), 1_019))
	assert_eq(dispatch.training.keys(), ["bram", "ilse"])
	# A stop frees a place for the third.
	dispatch.stop_training("bram", 1_030, hall.stint_xp(1_030))
	assert_true(dispatch.train("tobin", hall.training_places(1_030), 1_030))
	assert_eq(dispatch.training.keys(), ["ilse", "tobin"])


# --- Upgrade cards ---


func test_the_upgrade_cards_for_a_tavern_and_a_training_room_say_what_the_next_tier_adds() -> void:
	var adds: Dictionary[String, Array] = {
		"tavern": ["30 g an hour", "75 g an hour"],
		"training_room": ["40 XP a stint", "A second trainee"],
	}
	for type: String in adds:
		var gold := Gold.new(10_000)
		var hall := _hall_with_room(type, gold)
		assert_eq(hall.next_upgrade("side_left", 1_005).get("blurb", ""), adds[type][0], type)
		assert_true(hall.upgrade("side_left", gold, 1_005), type)
		hall.checkpoint(1_009)
		assert_eq(hall.next_upgrade("side_left", 1_009).get("blurb", ""), adds[type][1], type)
		assert_true(hall.upgrade("side_left", gold, 1_009), type)
		assert_eq(hall.next_upgrade("side_left", 1_019), {}, type)
