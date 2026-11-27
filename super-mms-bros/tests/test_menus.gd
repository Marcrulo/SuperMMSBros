extends GutTest
## Character select, stage select and the Game autoload (docs/specs/menus.md).

const CHARACTER_SELECT := preload("res://ui/character_select.tscn")
const STAGE_SELECT := preload("res://ui/stage_select.tscn")
const MATCH_SCENE := preload("res://match/match.tscn")


func before_each() -> void:
	Game.change_scenes = false
	Game.requested_scene = ""
	Game.character_id = Game.DEFAULT_CHARACTER
	Game.p2_character_id = Game.DEFAULT_P2_CHARACTER
	Game.stage_id = ""


func after_each() -> void:
	Game.change_scenes = true
	Game.stage_id = ""


# --- Data ----------------------------------------------------------------------------------------


const NAMES: Array[String] = ["Pia", "Gitte", "Trine", "Nina", "Michael Bech", "Henrik", "Stig",
		"Casper", "Kim", "Mette", "Mads", "Sjippepigen", "Fidusen",
		"Magnus"]


func test_roster_has_15_slots_14_playable_characters() -> void:
	var roster := Game.roster()
	assert_eq(roster.slots, 15)
	assert_eq(roster.characters.size(), 14)
	for i in range(0, 14):
		var character := roster.character_in_slot(i)
		assert_eq(character.id, "slot_%02d" % (i + 1))
		assert_true(character.playable, character.id)
		assert_eq(character.display_name, NAMES[i])
		assert_eq(character.portrait.resource_path,
				"res://assets/fighters/portraits/slot_%02d.png" % (i + 1))
		assert_true(character.stats is FighterStats, character.id)
		assert_false(roster.is_locked(i))
	for i in [14]:
		assert_null(roster.character_in_slot(i), "slot %d is empty" % (i + 1))
		assert_true(roster.is_locked(i), "past the list")


func test_an_unknown_character_falls_back_to_the_default() -> void:
	Game.character_id = "nobody"
	assert_eq(Game.character().id, "slot_01")
	Game.p2_character_id = "nobody"
	assert_eq(Game.p2_character().id, "slot_01")


func test_the_default_characters_are_pia_and_gitte() -> void:
	assert_eq(Game.DEFAULT_CHARACTER, "slot_01")
	assert_eq(CharacterData.DEFAULT_ID, "slot_01")
	assert_eq(Game.DEFAULT_P2_CHARACTER, "slot_02")
	assert_eq(Game.roster().find("slot_01").display_name, "Pia")


func test_stage_order() -> void:
	assert_eq(StageData.ALL_IDS, ["mms", "fc", "slot_sunset", "cafe_station", "lindevej", "cafe_slotsbio"])


# --- Game autoload ---------------------------------------------------------------------------------


func _key(physical: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	return event


func test_game_keys_work_in_menus() -> void:
	var cases := [[KEY_A, "ui_left"], [KEY_D, "ui_right"], [KEY_W, "ui_up"], [KEY_S, "ui_down"],
			[KEY_J, "ui_accept"], [KEY_SPACE, "ui_accept"], [KEY_L, "ui_cancel"]]
	for case: Array in cases:
		assert_true(InputMap.event_is_action(_key(case[0]), case[1]), "%s → %s" % case)


func test_menus_are_skipped_with_a_stage_option() -> void:
	assert_false(Game.should_skip_menus([]))
	assert_false(Game.should_skip_menus(["--hitboxes"]))
	assert_true(Game.should_skip_menus(["--stage=fc"]))


## Skipping the menus leaves the character select's _ready() early: nothing it would add to the tree
## may exist before then, or it leaks at exit ("ObjectDB instances were leaked").
func test_the_character_select_makes_its_ready_banner_only_when_ready() -> void:
	var screen := CHARACTER_SELECT.instantiate()
	assert_null(screen.get_ready_banner(), "not made before _ready()")
	screen.free()


func test_match_plays_the_chosen_stage() -> void:
	Game.stage_id = "fc"
	var match_node: Match = add_child_autofree(MATCH_SCENE.instantiate())
	var background := match_node.get_node("Stage/BackgroundLayer/Background") as Sprite2D
	assert_eq(background.texture, StageData.load_stage("fc").background)


func test_match_gives_each_player_their_character() -> void:
	Game.character_id = "slot_14"
	Game.p2_character_id = "slot_08"
	var match_node: Match = add_child_autofree(MATCH_SCENE.instantiate())
	assert_eq(match_node.get_fighter(0).character_id, "slot_14")
	assert_eq(match_node.get_fighter(1).character_id, "slot_08")
	# Each plays with its character's own move set (its stats' one when it has none of its own).
	for i in 2:
		var character := Game.roster().find(["slot_14", "slot_08"][i])
		var moves := character.moveset if character.moveset != null else character.stats.moveset
		assert_eq(match_node.get_fighter(i).stats.moveset, moves)


# --- Character select ------------------------------------------------------------------------------


func _character_select() -> CharacterSelect:
	var screen: CharacterSelect = add_child_autofree(CHARACTER_SELECT.instantiate())
	await wait_process_frames(1)
	return screen


func test_fourteen_tiles_unlocked_the_last_random() -> void:
	var screen: CharacterSelect = await _character_select()
	var tiles := screen.get_tiles()
	assert_eq(tiles.size(), 15)
	for i in range(0, 14):
		assert_false(tiles[i].locked, "slot %d unlocked" % (i + 1))
	assert_eq(Game.roster().random_slot(), 14, "slot 15 is Random")
	assert_false(tiles[14].locked, "Random can be chosen")
	assert_null(tiles[14].get_picture(), "no picture: the card draws a ?")
	assert_true((tiles[14] as SlantedTile).random)


func test_cards_are_two_centered_rows_of_8_and_7() -> void:
	var screen: CharacterSelect = await _character_select()
	var tiles := screen.get_tiles()
	assert_eq(tiles[0].get_global_rect(), Rect2(17, 184, 54, 40))
	assert_eq(tiles[7].get_global_rect().position, Vector2(409, 184), "row 1 ends at x 463")
	assert_eq(tiles[8].get_global_rect().position, Vector2(45, 227), "row 2 sits half a card in")
	assert_eq(tiles[14].get_global_rect(), Rect2(381, 227, 54, 40), "the cards end at y 267")


func test_a_player_panel_on_each_side_of_the_grid() -> void:
	var screen: CharacterSelect = await _character_select()
	assert_eq(screen.get_panel(0).get_global_rect(), Rect2(0, 28, 240, 152))
	assert_eq(screen.get_panel(1).get_global_rect(), Rect2(240, 28, 240, 152))
	assert_eq(screen.get_panel(0).get_tag_text(), "P1")
	assert_eq(screen.get_panel(1).get_tag_text(), "CPU")
	assert_eq(screen.get_panel(0).get_preview().facing, 1, "P1 faces the grid (right)")
	assert_eq(screen.get_panel(1).get_preview().facing, -1, "P2 faces the grid (left)")


## The tile the arrows move to from `tile` toward `side`.
func _neighbor(tile: Control, side: Side) -> Control:
	return tile.find_valid_focus_neighbor(side)


func test_left_and_right_wrap_within_each_row() -> void:
	var screen: CharacterSelect = await _character_select()
	var tiles := screen.get_tiles()
	assert_eq(_neighbor(tiles[0], SIDE_LEFT), tiles[7], "row 1: left of the first is the last")
	assert_eq(_neighbor(tiles[7], SIDE_RIGHT), tiles[0], "row 1: right of the last is the first")
	assert_eq(_neighbor(tiles[8], SIDE_LEFT), tiles[14], "row 2 wraps within row 2")
	assert_eq(_neighbor(tiles[14], SIDE_RIGHT), tiles[8])
	assert_eq(_neighbor(tiles[2], SIDE_LEFT), tiles[1], "the middle moves normally")
	assert_eq(_neighbor(tiles[2], SIDE_RIGHT), tiles[3])


func test_up_and_down_go_to_the_other_rows_nearest_card() -> void:
	var screen: CharacterSelect = await _character_select()
	var tiles := screen.get_tiles()
	assert_eq(_neighbor(tiles[0], SIDE_TOP), tiles[8], "up from the top row wraps to the bottom row")
	assert_eq(_neighbor(tiles[0], SIDE_BOTTOM), tiles[8])
	assert_eq(_neighbor(tiles[8], SIDE_TOP), tiles[0], "a tie goes to the left one")
	assert_eq(_neighbor(tiles[8], SIDE_BOTTOM), tiles[0])
	assert_eq(_neighbor(tiles[7], SIDE_BOTTOM), tiles[14], "the last card goes to the last card")
	assert_eq(_neighbor(tiles[14], SIDE_TOP), tiles[6])


func test_hovering_a_tile_highlights_it() -> void:
	var screen: CharacterSelect = await _character_select()
	var tiles := screen.get_tiles()
	tiles[7].mouse_entered.emit()
	assert_true(tiles[7].has_focus())
	assert_true(tiles[7].is_highlighted())


func test_the_mute_choices_dont_apply_on_the_select_screens() -> void:
	Game.music_muted = true
	Game.sfx_muted = true
	var screen: CharacterSelect = await _character_select()
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music plays")
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "sounds play")
	screen.free()
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "back in effect")
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")))
	Game.music_muted = false
	Game.sfx_muted = false


func test_the_stage_select_isnt_muted_either() -> void:
	Game.music_muted = true
	var screen: StageSelect = await _stage_select()
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
	screen.free()
	Game.music_muted = false


func test_p1_panel_shows_the_highlighted_character_idling() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.get_tiles()[7].grab_focus()
	var preview := screen.get_panel(0).get_preview()
	assert_eq(preview.character_id, "slot_08")
	assert_eq(preview.animation, "idle")
	assert_false(preview.silhouette)
	assert_eq(screen.get_panel(0).get_name_text(), "Casper")


func test_a_long_name_shrinks_to_fit_its_panel() -> void:
	var screen: CharacterSelect = await _character_select()
	var panel := screen.get_panel(0)
	var usual := panel.get_name_size()
	screen.get_tiles()[4].grab_focus()
	assert_eq(panel.get_name_text(), "Michael Bech")
	assert_lt(panel.get_name_size(), usual, "a long name gets smaller")
	assert_gte(panel.get_name_size(), PlayerPanel.MIN_NAME_SIZE)
	screen.get_tiles()[0].grab_focus()
	assert_eq(panel.get_name_size(), usual, "a short name keeps the usual size")


func test_every_character_has_a_difficulty_mobility_and_power() -> void:
	var roster := Game.roster()
	for character in roster.characters:
		assert_between(character.difficulty, 1, 3, character.display_name)
		assert_between(character.mobility, 1, 3, character.display_name)
		assert_between(character.power, 1, 3, character.display_name)


func test_panel_shows_the_characters_difficulty_mobility_and_power() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.get_tiles()[7].grab_focus()
	var info := screen.get_panel(0).get_info()
	var casper := Game.roster().character_in_slot(7)
	assert_true(info.visible)
	assert_eq(info.get_difficulty(), casper.difficulty)
	assert_eq(info.get_mobility(), casper.mobility)
	assert_eq(info.get_power(), casper.power)
	screen.get_tiles()[14].grab_focus()
	assert_false(info.visible, "no info for the Random card")
	assert_false(screen.get_panel(1).get_info().visible, "no info for P2's silhouette")


func test_p1_panel_is_a_silhouette_named_random_on_the_random_card() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.get_tiles()[14].grab_focus()
	assert_true(screen.get_panel(0).get_preview().silhouette)
	assert_eq(screen.get_panel(0).get_name_text(), "Random")
	assert_true(InkFont.can_draw(CharacterSelect.RANDOM_NAME))


func test_p2_panel_is_a_silhouette_until_p1_locks_in() -> void:
	var screen: CharacterSelect = await _character_select()
	var preview := screen.get_panel(1).get_preview()
	assert_true(preview.silhouette)
	assert_eq(preview.character_id, CharacterData.DEFAULT_ID)
	assert_eq(screen.get_panel(1).get_name_text(), "")


func test_first_slot_is_highlighted_and_named() -> void:
	var screen: CharacterSelect = await _character_select()
	assert_true(screen.get_tiles()[0].has_focus())
	assert_eq(screen.get_name_text(), "Pia")


func test_highlighting_a_slot_shows_its_name() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.get_tiles()[3].grab_focus()
	assert_eq(screen.get_name_text(), "Nina")
	assert_true(screen.get_tiles()[3].is_highlighted(), "the border moved")
	assert_eq(screen.get_node("Tag").position, screen.tag_position(3), "the P1 badge moved too")
	assert_false(screen.get_tiles()[0].is_highlighted())


func test_an_empty_slot_is_named_in_words_the_brush_font_draws() -> void:
	assert_eq(CharacterSelect.name_for(null), "Coming soon")
	assert_true(InkFont.can_draw(CharacterSelect.name_for(null)))
	assert_eq(CharacterSelect.name_for(Game.roster().character_in_slot(11)), "Sjippepigen")


func test_magnus_is_slot_14() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.get_tiles()[13].grab_focus()
	assert_eq(screen.get_name_text(), "Magnus")
	assert_false(screen.get_tiles()[13].locked)


func test_random_is_only_the_last_slot_while_its_empty() -> void:
	var roster := Roster.new()
	roster.slots = 3
	roster.characters = [Game.roster().characters[0]] as Array[CharacterData]
	assert_eq(roster.random_slot(), 2)
	assert_true(roster.is_locked(1), "other empty slots stay locked")
	roster.characters = Game.roster().characters.slice(0, 3) as Array[CharacterData]
	assert_eq(roster.random_slot(), -1, "a character in the last slot: no Random")


func test_tiles_show_the_portraits_faces() -> void:
	var screen: CharacterSelect = await _character_select()
	for i in range(0, 14):
		var tile := screen.get_tiles()[i]
		var portrait := Game.roster().character_in_slot(i).portrait
		assert_eq(tile.get_picture(), CharacterSelect.portrait_cutout(portrait), "slot %d" % (i + 1))
		assert_eq((tile as SlantedTile).region, Rect2(0, CharacterSelect.CARD_FACE_TOP, 221,
			221.0 * CharacterSelect.TILE.y / CharacterSelect.TILE.x), "slot %d: the face" % (i + 1))
		assert_eq(tile.get_picture_filter(), CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
		assert_eq(tile.get_picture_size(), CharacterSelect.TILE)


## Silhouette portraits are off for now, but every portrait must still make a clean one.
func test_every_portrait_makes_a_clean_silhouette() -> void:
	for i in range(0, 14):
		var portrait := Game.roster().character_in_slot(i).portrait
		var image := CharacterSelect.portrait_silhouette(portrait).get_image()
		assert_eq(image.get_size(), Vector2i(221, 221), "slot %d: the face square" % (i + 1))
		assert_true(image.has_mipmaps(), "slot %d: mipmaps" % (i + 1))
		var counts := _silhouette_counts(image)
		assert_eq(counts.other, 0, "slot %d: only flat color or see-through" % (i + 1))
		# The person covers a real share of the square, the background another (Magnus's close-up
		# face covers about 92%).
		assert_between(counts.flat, 221 * 221 / 4, 221 * 221 * 95 / 100, "slot %d" % (i + 1))
		assert_eq(image.get_pixel(0, 0).a, 0.0, "slot %d: the corner is background" % (i + 1))
		assert_eq(image.get_pixel(110, 200), CharacterSelect.SILHOUETTE,
				"slot %d: the bottom middle is the person" % (i + 1))


func test_a_portrait_silhouette_is_made_once() -> void:
	var pia := load("res://assets/fighters/portraits/slot_01.png") as Texture2D
	assert_same(CharacterSelect.portrait_silhouette(pia),
			CharacterSelect.portrait_silhouette(pia))


func test_portrait_silhouette_keeps_the_person_and_drops_the_background() -> void:
	# A navy square with a lighter "person" blob touching the bottom edge.
	var image := Image.create(30, 38, false, Image.FORMAT_RGB8)
	image.fill(Color8(21, 23, 43))
	image.fill_rect(Rect2i(10, 12, 10, 26), Color8(200, 150, 120))
	image.set_pixel(3, 20, Color8(200, 200, 200))  # a lone speck in the background
	var silhouette := CharacterSelect.portrait_silhouette(ImageTexture.create_from_image(image))
	var result := silhouette.get_image()
	result.clear_mipmaps()
	assert_eq(result.get_size(), Vector2i(30, 30))
	assert_eq(result.get_pixel(15, 20), CharacterSelect.SILHOUETTE, "the person")
	assert_eq(result.get_pixel(2, 2).a, 0.0, "the background")
	assert_eq(result.get_pixel(3, 19).a, 0.0, "the speck is cleaned up")


func _silhouette_counts(image: Image) -> Dictionary:
	var counts := {flat = 0, other = 0}
	var top := image.duplicate() as Image
	top.clear_mipmaps()
	for y in top.get_height():
		for x in top.get_width():
			var color := top.get_pixel(x, y)
			if color == CharacterSelect.SILHOUETTE:
				counts.flat += 1
			elif color.a != 0.0:
				counts.other += 1
	return counts


func test_portrait_square_is_the_top_of_the_picture() -> void:
	var pia := load("res://assets/fighters/portraits/slot_01.png") as Texture2D
	assert_eq(CharacterSelect.portrait_region(pia), Rect2(0, 6, 221, 221))
	var small := Image.create(153, 193, false, Image.FORMAT_RGB8)
	assert_eq(CharacterSelect.portrait_region(ImageTexture.create_from_image(small)),
			Rect2(0, 4, 153, 153), "any size works")


func test_an_unlocked_character_without_a_portrait_shows_the_fighter_head() -> void:
	var character := CharacterData.new()
	character.id = "slot_05"
	character.playable = true
	var tile := CharacterSelect.make_tile(character)
	add_child_autofree(tile)
	assert_eq((tile.get_picture() as AtlasTexture).region, PlayerCard.head_region(64))
	assert_eq((tile.get_picture() as AtlasTexture).atlas, FighterVisuals.textures_for("slot_05")["idle"],
			"its own head")
	assert_eq(tile.get_picture_filter(), CanvasItem.TEXTURE_FILTER_NEAREST)


func test_a_locked_slot_without_a_portrait_is_an_empty_card() -> void:
	var character := CharacterData.new()
	character.id = "mystery"
	var tile := CharacterSelect.make_tile(character)
	add_child_autofree(tile)
	assert_true(tile.locked)
	assert_null(tile.get_picture(), "no picture: the card draws a ?")


func test_choosing_locks_in_without_leaving() -> void:
	var screen: CharacterSelect = await _character_select()
	assert_false(screen.is_locked_in())
	assert_false(screen.get_ready_banner().visible, "no banner before locking in")
	screen.choose(4)
	assert_true(screen.is_locked_in())
	assert_eq(Game.character_id, "slot_05")
	assert_eq(Game.requested_scene, "", "still on the character select")
	assert_true(screen.get_ready_banner().visible)


func test_ready_opens_the_stage_select() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.confirm()
	assert_eq(Game.requested_scene, "", "nothing to confirm before locking in")
	screen.choose(4)
	screen.confirm()
	assert_eq(Game.requested_scene, Game.STAGE_SELECT_PATH)


func test_clicking_the_ready_banner_confirms() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.choose(4)
	screen.get_ready_banner().pressed.emit()
	assert_eq(Game.requested_scene, Game.STAGE_SELECT_PATH)


func test_back_unlocks() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.choose(4)
	screen.advance(400)
	screen.unlock()
	assert_false(screen.is_locked_in())
	assert_false(screen.get_ready_banner().visible)
	assert_true(screen.get_panel(1).get_preview().silhouette, "P2 is hidden again")
	assert_eq(Game.last_sfx, "menu_back")
	screen.confirm()
	assert_eq(Game.requested_scene, "")


func test_locking_in_plays_the_signature_move_then_idles() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.choose(7)
	var pose := SelectPose.of(Game.roster().character_in_slot(7))
	var preview := screen.get_panel(0).get_preview()
	assert_eq(preview.animation, pose.animation)
	assert_true(screen.get_panel(0).is_flashing())
	screen.advance(PlayerPanel.FLASH_TICKS)
	assert_false(screen.get_panel(0).is_flashing())
	screen.advance(pose.total_ticks() - PlayerPanel.FLASH_TICKS - 1)
	assert_eq(preview.animation, pose.animation, "still posing on its last tick")
	screen.advance(1)
	assert_eq(preview.animation, "idle")


func test_the_default_pose_is_the_neutral_special_slowed_down_holding_its_last_drawing() -> void:
	var pose := SelectPose.default_pose()
	assert_eq(pose.animation, "neutral_special")
	var base: Array = FighterVisuals.ANIMATIONS["neutral_special"]["ticks"]
	var ticks := pose.durations()
	assert_eq(ticks.size(), base.size())
	for i in base.size() - 1:
		assert_eq(ticks[i], base[i] * SelectPose.DEFAULT_SLOWDOWN)
	assert_eq(ticks[-1], base[-1] * SelectPose.DEFAULT_SLOWDOWN + SelectPose.DEFAULT_HOLD)


func test_locking_in_announces_p1_then_reveals_p2() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.choose(7)
	assert_eq(Game.last_announcer, "slot_08")
	var p2 := screen.get_panel(1)
	assert_true(p2.get_preview().silhouette, "P2 waits for P1's announcement")
	var wait := CharacterSelect.reveal_delay("slot_08")
	assert_gt(wait, CharacterSelect.REVEAL_GAP, "the announcement's own length counts")
	screen.advance(wait - 1)
	assert_true(p2.get_preview().silhouette)
	screen.advance(1)
	assert_false(p2.get_preview().silhouette)
	assert_eq(p2.get_preview().character_id, Game.p2_character_id)
	assert_eq(p2.get_name_text(), Game.p2_character().display_name)
	assert_eq(p2.get_preview().animation, SelectPose.of(Game.p2_character()).animation)
	assert_eq(Game.last_announcer, Game.p2_character_id)


func test_every_playable_character_has_an_announcement() -> void:
	for character in Game.roster().characters:
		if character.playable:
			assert_true(ResourceLoader.exists(Game.announcer_path(character.id)), character.id)


func test_arrows_do_nothing_while_locked_in() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.choose(7)
	var right := InputEventAction.new()
	right.action = "ui_right"
	right.pressed = true
	Input.parse_input_event(right)
	await wait_process_frames(2)
	assert_true(screen.get_tiles()[7].has_focus(), "the highlight stays on the chosen tile")


func test_choosing_gives_p2_a_different_character() -> void:
	var screen: CharacterSelect = await _character_select()
	var seen := {}
	for i in 60:
		screen.choose(i % 14)
		var p2 := Game.p2_character()
		assert_ne(p2.id, Game.character_id, "P2 never gets P1's character")
		assert_true(p2.playable)
		seen[p2.id] = true
	assert_gt(seen.size(), 5, "P2's pick varies")


func test_choosing_a_locked_slot_does_nothing() -> void:
	var screen: CharacterSelect = await _character_select()
	var character := Game.roster().character_in_slot(3)
	character.playable = false
	screen.choose(3)
	character.playable = true
	assert_false(screen.is_locked_in())
	assert_eq(Game.last_sfx, "menu_locked")
	assert_eq(Game.requested_scene, "")


# --- Random --------------------------------------------------------------------------------------


func test_roll_ticks_add_up_the_waits_and_the_settle() -> void:
	var total := CharacterSelect.ROLL_SETTLE
	for k in CharacterSelect.ROLL_JUMPS:
		total += CharacterSelect.roll_wait(k)
	assert_eq(CharacterSelect.roll_ticks(), total)
	assert_eq(CharacterSelect.roll_wait(0), CharacterSelect.ROLL_FIRST_WAIT)
	assert_eq(CharacterSelect.roll_wait(CharacterSelect.ROLL_JUMPS - 1), CharacterSelect.ROLL_LAST_WAIT)
	for k in range(1, CharacterSelect.ROLL_JUMPS):
		assert_gte(CharacterSelect.roll_wait(k), CharacterSelect.roll_wait(k - 1), "slowing down")


func test_random_bounces_then_locks_in_a_playable_character() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.get_tiles()[14].grab_focus()
	screen.choose(14)
	assert_eq(Game.last_sfx, "menu_confirm")
	assert_true(screen.is_rolling())
	assert_false(screen.is_locked_in(), "not locked in while rolling")
	var visited: Array[int] = []
	var at := 14
	for t in CharacterSelect.roll_ticks() - 1:
		screen.advance(1)
		var now := _focused_slot(screen)
		if now != at:
			assert_false(Game.roster().is_locked(now), "only playable cards")
			assert_ne(now, 14)
			assert_eq(screen.get_node("Tag").position, screen.tag_position(now), "the badge follows")
			assert_eq(screen.get_name_text(), Game.roster().character_in_slot(now).display_name)
			visited.append(now)
			at = now
	assert_eq(visited.size(), CharacterSelect.ROLL_JUMPS, "every jump goes to another card")
	assert_false(screen.is_locked_in(), "resting on the last card")
	screen.advance(1)
	assert_false(screen.is_rolling())
	assert_true(screen.is_locked_in())
	assert_eq(Game.character_id, Game.roster().character_in_slot(at).id, "the last card is the pick")
	assert_true(screen.get_tiles()[at].has_focus())
	assert_true(screen.get_ready_banner().visible)


func test_random_picks_vary() -> void:
	var screen: CharacterSelect = await _character_select()
	var seen := {}
	for i in 12:
		screen.choose(14)
		screen.advance(CharacterSelect.roll_ticks())
		seen[Game.character_id] = true
		screen.unlock()
	assert_gt(seen.size(), 3, "the pick varies")


func test_back_stops_the_roll() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.choose(14)
	screen.advance(20)
	screen.unlock()
	assert_false(screen.is_rolling())
	assert_eq(Game.last_sfx, "menu_back")
	assert_true(screen.get_tiles()[14].has_focus(), "back on the Random card")
	assert_eq(screen.get_name_text(), "Random")
	screen.advance(CharacterSelect.roll_ticks())
	assert_false(screen.is_locked_in(), "the roll doesn't carry on")
	assert_true(screen.get_tiles()[14].has_focus())


func test_choosing_while_rolling_does_nothing() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.choose(14)
	screen.choose(4)
	assert_true(screen.is_rolling())
	assert_false(screen.is_locked_in())


func test_keys_do_nothing_while_rolling() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.set_physics_process(false)  # only the arrow could move the highlight now
	screen.choose(14)
	screen.advance(CharacterSelect.ROLL_FIRST_WAIT)
	var at := _focused_slot(screen)
	for action: StringName in [&"ui_right", &"ui_down", &"ui_accept"]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		Input.parse_input_event(event)
		await wait_process_frames(2)
	assert_eq(_focused_slot(screen), at, "the highlight stays where the roll put it")
	assert_true(screen.is_rolling())
	assert_false(screen.is_locked_in())


func test_back_after_a_random_lock_in_returns_to_the_random_card() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.choose(14)
	screen.advance(CharacterSelect.roll_ticks())
	assert_true(screen.is_locked_in())
	screen.unlock()
	assert_false(screen.is_locked_in())
	assert_true(screen.get_tiles()[14].has_focus())
	assert_eq(screen.get_name_text(), "Random")


func test_choosing_random_while_locked_in_rolls_again() -> void:
	var screen: CharacterSelect = await _character_select()
	screen.choose(4)
	screen.choose(14)
	assert_false(screen.is_locked_in())
	assert_true(screen.is_rolling())
	assert_false(screen.get_ready_banner().visible)
	assert_true(screen.get_panel(1).get_preview().silhouette, "P2 hidden again")
	screen.advance(CharacterSelect.roll_ticks())
	assert_true(screen.is_locked_in())


func _focused_slot(screen: CharacterSelect) -> int:
	var tiles := screen.get_tiles()
	for i in tiles.size():
		if tiles[i].has_focus():
			return i
	return -1


# --- Stage select ----------------------------------------------------------------------------------


func _stage_select() -> StageSelect:
	var screen: StageSelect = add_child_autofree(STAGE_SELECT.instantiate())
	await wait_process_frames(1)
	return screen


func test_a_thumbnail_per_stage_in_order() -> void:
	var screen: StageSelect = await _stage_select()
	var tiles := screen.get_tiles()
	assert_eq(tiles.size(), 6)
	for i in 6:
		assert_eq(tiles[i].stage_id, StageData.ALL_IDS[i])
	assert_eq(tiles[0].get_global_rect(), Rect2(33, 206, 64, 36))
	assert_eq(tiles[5].get_global_rect().position, Vector2(383, 206))
	assert_true(tiles[0].has_focus())


func test_stage_row_wraps_around() -> void:
	var screen: StageSelect = await _stage_select()
	var tiles := screen.get_tiles()
	var last := tiles.size() - 1
	assert_eq(_neighbor(tiles[0], SIDE_LEFT), tiles[last])
	assert_eq(_neighbor(tiles[last], SIDE_RIGHT), tiles[0])
	assert_eq(_neighbor(tiles[1], SIDE_LEFT), tiles[0])


func test_highlighted_stage_shows_in_the_preview() -> void:
	var screen: StageSelect = await _stage_select()
	screen.get_tiles()[1].grab_focus()
	var fc := StageData.load_stage("fc")
	assert_eq(screen.get_preview_texture(), fc.background)
	assert_eq(screen.get_name_text(), fc.display_name)


func test_choosing_a_stage_announces_it_then_starts_the_match() -> void:
	var screen: StageSelect = await _stage_select()
	screen.choose(2)
	assert_eq(Game.stage_id, "slot_sunset")
	assert_eq(Game.last_announcer, "slot_sunset")
	var wait := StageSelect.start_delay("slot_sunset")
	assert_gt(wait, StageSelect.START_GAP, "the announcement's own length counts")
	screen.advance(wait - 1)
	assert_eq(Game.requested_scene, "", "stays until the name has been said")
	screen.advance(1)
	assert_eq(Game.requested_scene, Game.MATCH_PATH)


func test_a_stage_without_a_recording_starts_after_the_gap() -> void:
	assert_eq(StageSelect.start_delay("no_such_stage"), StageSelect.START_GAP)


func test_nothing_else_works_while_the_stage_is_announced() -> void:
	var screen: StageSelect = await _stage_select()
	screen.choose(2)
	screen.choose(4)
	assert_eq(Game.stage_id, "slot_sunset", "choosing again is ignored")
	screen.back()
	assert_eq(Game.requested_scene, "", "Back is ignored")
	var right := InputEventAction.new()
	right.action = "ui_right"
	right.pressed = true
	Input.parse_input_event(right)
	await wait_process_frames(2)
	assert_true(screen.get_tiles()[2].has_focus(), "the highlight stays on the chosen stage")


func test_every_stage_has_an_announcement() -> void:
	for id in StageData.ALL_IDS:
		assert_true(ResourceLoader.exists(Game.stage_announcer_path(id)), id)


func test_back_returns_to_the_character_select() -> void:
	var screen: StageSelect = await _stage_select()
	screen.back()
	assert_eq(Game.requested_scene, Game.CHARACTER_SELECT_PATH)


func test_title_uses_the_brush_font_when_present() -> void:
	var screen: CharacterSelect = await _character_select()
	var title := screen.get_node("Title") as Label
	if not ResourceLoader.exists(InkFont.PATH):
		assert_false(title.has_theme_font_override("font"), "pixel font fallback")
		assert_eq(title.position.y, 14.0)
		return
	var font := title.get_theme_font("font")
	assert_eq(font.resource_path, InkFont.PATH)
	assert_eq(title.get_theme_font_size("font_size"), 24)
	assert_eq(title.position.y, CharacterSelect.TITLE_TOP)
	assert_eq(title.text, "CHOOSE YOUR FIGHTER")


func test_stage_title_uses_the_brush_font_when_present() -> void:
	var screen: StageSelect = await _stage_select()
	var title := screen.get_node("Title") as Label
	assert_eq(title.text, "CHOOSE YOUR STAGE")
	if not ResourceLoader.exists(InkFont.PATH):
		assert_eq(title.position.y, 10.0, "pixel font fallback")
		return
	assert_eq(title.get_theme_font("font").resource_path, InkFont.PATH)
	assert_eq(title.get_theme_font_size("font_size"), 24)
	assert_eq(title.position.y, StageSelect.TITLE_TOP)


func test_every_label_switches_to_the_ink_font_when_present() -> void:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 8)
	label.position = Vector2(0, 100)
	add_child_autofree(label)
	if not ResourceLoader.exists(InkFont.PATH):
		assert_false(label.has_theme_font_override("font"), "pixel font fallback")
		assert_eq(label.position.y, 100.0)
		return
	assert_eq(label.get_theme_font("font").resource_path, InkFont.PATH)
	assert_eq(label.get_theme_font_size("font_size"), 10)
	assert_true(label.uppercase, "capitals only")
	assert_eq(label.position.y, 99.0, "moved up half the extra height")


func test_a_label_with_digits_or_signs_keeps_the_pixel_font() -> void:
	for text in ["P1", "0%", "?", "MOVE: WASD"]:
		var label := Label.new()
		label.text = text
		add_child_autofree(label)
		assert_false(label.has_theme_font_override("font"), text)


func test_the_ink_font_draws_only_letters_and_plain_punctuation() -> void:
	assert_true(InkFont.can_draw("Frederiksborg Castle Sunset"))
	assert_true(InkFont.can_draw("Hi, there."))
	assert_true(InkFont.can_draw(""))
	for text in ["P1", "50%", "???", "J/SPACE", "Café", "Mørk", "FIGHT!"]:
		assert_false(InkFont.can_draw(text), text)


func test_a_vertically_centred_label_keeps_its_place() -> void:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 16)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(0, 100)
	add_child_autofree(label)
	if not ResourceLoader.exists(InkFont.PATH):
		return
	assert_eq(label.get_theme_font_size("font_size"), 20)
	assert_eq(label.position.y, 100.0)


func test_every_portrait_is_221_by_279() -> void:
	for character in Game.roster().characters:
		assert_eq(character.portrait.get_size(), Vector2(221, 279), character.id)


func test_portraits_are_imported_with_mipmaps() -> void:
	for character in Game.roster().characters:
		assert_true(character.portrait.get_image().has_mipmaps(), character.id)


# --- --char=<name> (docs/specs/architecture.md#command-line-options) --------------------------------


func test_char_option_by_first_name() -> void:
	assert_eq(Game.character_from_args(PackedStringArray(["--stage=fc", "--char=casper"])), "slot_08")
	assert_eq(Game.character_from_args(PackedStringArray(["--char=michael"])), "slot_05",
		"first name of Michael Bech")
	assert_eq(Game.character_from_args(PackedStringArray(["--char=Mads"])), "slot_11",
		"case doesn't matter")


func test_char_option_by_id() -> void:
	assert_eq(Game.character_from_args(PackedStringArray(["--char=slot_08"])), "slot_08")


func test_char_option_unknown_or_missing() -> void:
	assert_eq(Game.character_from_args(PackedStringArray(["--char=nobody"])), "")
	assert_eq(Game.character_from_args(PackedStringArray(["--stage=fc"])), "")


func test_char_option_sets_p1() -> void:
	Game.apply_character_option(PackedStringArray(["--char=casper"]))
	assert_eq(Game.character_id, "slot_08")
	assert_eq(Game.character().display_name, "Casper")
	Game.apply_character_option(PackedStringArray(["--char=nobody"]))
	assert_eq(Game.character_id, "slot_08", "an unknown name changes nothing")
