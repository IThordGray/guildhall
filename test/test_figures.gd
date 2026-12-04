extends GutTest

const BRAM_START: Dictionary = {"weapon": "short_sword", "armour": "iron_cap", "off_hand": "round_shield"}


func test_the_same_seed_and_gear_give_the_same_32_by_44_figure_pixel_for_pixel() -> void:
	for face_seed: int in [0, 1, hash("bram"), 4_294_967_295]:
		var figure := Figures.image(face_seed, BRAM_START)
		assert_eq(figure.get_size(), Vector2i(32, 44))
		assert_eq(figure.get_data(), Figures.image(face_seed, BRAM_START.duplicate()).get_data(), str(face_seed))
	assert_ne(Figures.image(1, BRAM_START).get_data(), Figures.image(2, BRAM_START).get_data())


func test_wearing_a_different_item_in_any_of_the_4_slots_changes_the_figure() -> void:
	for slot: String in Gear.SLOTS:
		# Everything that fits the slot, and the slot left empty, over the rest of Bram's gear.
		var looks := {}
		var choices := [""]
		for item: String in Gear.ITEMS:
			if Gear.ITEMS[item]["slot"] == slot:
				choices.append(item)
		for item: String in choices:
			var worn := BRAM_START.duplicate()
			worn.erase(slot)
			if not item.is_empty():
				worn[slot] = item
			looks[Figures.image(hash("bram"), worn).get_data()] = true
		assert_gte(choices.size(), 2, slot)
		assert_eq(looks.size(), choices.size(), slot)


func test_every_item_draws_and_changes_the_figure_from_its_slot_left_empty() -> void:
	var bare := Figures.image(7, {}).get_data()
	assert_eq(Gear.ITEMS.size(), 73)
	for item: String in Gear.ITEMS:
		var figure := Figures.image(7, {Gear.ITEMS[item]["slot"]: item})
		assert_eq(figure.get_size(), Vector2i(32, 44), item)
		assert_ne(figure.get_data(), bare, item)


func test_every_item_has_a_look_of_a_shape_drawn_for_its_layer_in_known_colours() -> void:
	var shapes := {
		"head": ["iron_helm", "horned_helm", "hood", "wizard_hat", "circlet"],
		"clothes": ["tunic", "robe"],
		"armour": ["vest", "chainmail", "plate"],
		"belt": ["belt", "sash"],
		"weapon": ["short_sword", "long_sword", "staff", "bow", "mace"],
		"off_hand": ["round_shield"],
		"back": ["cloak", "quiver"],
		"neck": ["amulet"],
	}
	var looks := {}
	for item: String in Gear.ITEMS:
		assert_true(Figures.LOOKS.has(item), item)
		var look: Array = Figures.LOOKS.get(item, ["", "", ""])
		assert_has(shapes[Gear.ITEMS[item]["layer"]], look[0], item)
		assert_true(Figures.MATERIALS.has(look[1]) and Figures.MATERIALS.has(look[2]), item)
		looks[str(look)] = true
	# No two items look alike.
	assert_eq(looks.size(), 73)
	assert_eq(Figures.LOOKS.size(), 73)


func test_a_hood_hides_the_hair() -> void:
	var hair_colours := []
	for hair: Array in Figures.HAIRS:
		hair_colours.append_array([hair[0].to_rgba32(), hair[1].to_rgba32()])
	var shown_bare := 0
	for face_seed: int in 20:
		shown_bare += _count_above_brows(Figures.image(face_seed, {}), hair_colours)
		assert_eq(_count_above_brows(Figures.image(face_seed, {"armour": "scouts_hood"}), hair_colours), 0, str(face_seed))
	# Bare-headed, the same people show their hair.
	assert_gt(shown_bare, 100)


func test_an_item_is_drawn_in_its_old_slots_layer_whatever_slot_it_is_worn_in() -> void:
	var red: Array = Figures.MATERIALS["red"]
	var leather: Array = Figures.MATERIALS["leather"]
	# A cloak worn as a charm hangs behind the body, with its collar in front of the shoulders.
	var cloaked := Figures.image(7, {"charm": "red_cloak"})
	assert_eq(cloaked.get_pixelv(Figures.ORIGIN + Vector2i(1, 14)), red[2])
	assert_eq(cloaked.get_pixelv(Figures.ORIGIN + Vector2i(5, 13)), red[1])
	# A belt worn as a charm is drawn over a tunic worn as armour, as a belt over clothes.
	var belted := Figures.image(7, {"armour": "red_tunic", "charm": "belt"})
	assert_eq(belted.get_pixelv(Figures.ORIGIN + Vector2i(7, 20)), leather[0])
	assert_eq(Figures.image(7, {"armour": "red_tunic"}).get_pixelv(Figures.ORIGIN + Vector2i(7, 20)), red[2])


func test_making_a_figure_leaves_the_global_generator_untouched() -> void:
	seed(42)
	Figures.image(7, BRAM_START)
	var after := randi()
	seed(42)
	assert_eq(after, randi())


# How many pixels on the head above the brows are one of `colours` (as RGBA32).
func _count_above_brows(figure: Image, colours: Array) -> int:
	var count := 0
	for y: int in 14:
		for x: int in 32:
			if figure.get_pixel(x, y).to_rgba32() in colours:
				count += 1
	return count
