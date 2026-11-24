extends GutTest
## Each character's signature move on the character select (docs/specs/menus.md#signature-moves).


func _pose(character_id: String) -> SelectPose:
	return SelectPose.of(Game.roster().find(character_id))


func _sequence(animation: String, drawings: Array, ticks: Array, repeat := 1, hold := 0) -> SelectPose:
	var pose := SelectPose.new()
	pose.animation = animation
	pose.drawings = PackedInt32Array(drawings)
	pose.ticks = PackedInt32Array(ticks)
	pose.repeat = repeat
	pose.hold = hold
	return pose


# --- SelectPose ---------------------------------------------------------------------------------

func test_a_pose_without_drawings_or_ticks_plays_the_whole_match_animation() -> void:
	var pose := _sequence("down_special", [], [])
	assert_eq(pose.steps(), [0, 1, 2, 3, 4])
	assert_eq(pose.durations(), FighterVisuals.ANIMATIONS["down_special"]["ticks"])
	assert_eq(pose.drawing_count(), 5)


func test_a_pose_plays_its_drawings_in_order_with_their_ticks_repeated_then_held() -> void:
	var pose := _sequence("run", [2, 0], [3, 4], 2, 10)
	assert_eq(pose.steps(), [2, 0, 2, 0])
	assert_eq(pose.durations(), [3, 4, 3, 14])
	assert_eq(pose.total_ticks(), 24)


func test_a_single_tick_value_applies_to_every_drawing() -> void:
	assert_eq(_sequence("run", [0, 1, 2], [5]).durations(), [5, 5, 5])


func test_an_own_strip_says_how_many_drawings_it_has() -> void:
	var pose := _sequence("puff", [], [6])
	pose.strip_drawings = 3
	assert_eq(pose.drawing_count(), 3)
	assert_eq(pose.steps(), [0, 1, 2])


func test_a_character_without_a_select_pose_does_the_default() -> void:
	for id in ["slot_02", "slot_08"]:  # Gitte, Casper: they stay as they were
		assert_null(Game.roster().find(id).select_pose, id)
		assert_eq(_pose(id).animation, "neutral_special", id)
		assert_eq(_pose(id).durations(), SelectPose.default_pose().durations(), id)


# --- Every character's signature move -------------------------------------------------------------

func test_each_signature_move_uses_the_asked_for_strip() -> void:
	var expected := {
		"slot_01": "puff",            # Pia puffs up like a balloon
		"slot_03": "down_special",    # Trine: a short iPad break
		"slot_04": "down_special",    # Nina: her lullaby
		"slot_05": "camera_flash",    # Michael Bech: his down special, the camera flash
		"slot_06": "down_special",    # Henrik, without the speakers
		"slot_07": "pray",            # Stig prays
		"slot_09": "side_special",    # Kim: the torch
		"slot_10": "neutral_special", # Mette: the flask smash
		"slot_11": "down_special",    # Mads
		"slot_12": "idle",            # Sjippepigen skips as her ropes appear
		"slot_13": "eat",             # Fidusen eats a banana
		"slot_14": "run",             # Magnus runs in place
	}
	for id: String in expected:
		assert_eq(_pose(id).animation, expected[id], id)


func test_every_signature_move_can_be_drawn() -> void:
	for character in Game.roster().characters:
		if not character.playable:
			continue
		var pose := SelectPose.of(character)
		var textures := FighterVisuals.textures_for(character.id)
		var strip: Texture2D = textures.get(pose.animation)
		assert_not_null(strip, "%s has a %s strip" % [character.id, pose.animation])
		if strip == null:
			continue
		var count := pose.drawing_count()
		assert_eq(strip.get_width() % count, 0, "%s: %d drawings fit its strip" % [character.id, count])
		for drawing in pose.steps():
			assert_between(drawing, 0, count - 1, character.id)
		assert_eq(pose.durations().size(), pose.steps().size(), character.id)


func test_every_signature_move_lasts_about_a_second() -> void:
	for character in Game.roster().characters:
		if character.playable and character.select_pose != null:
			assert_between(SelectPose.of(character).total_ticks(), 45, 100, character.id)


func test_trines_ipad_break_is_short_sits_watches_sips_and_gets_up() -> void:
	var steps := _pose("slot_03").steps()
	assert_eq(steps[0], 0, "bends down")
	assert_has(steps, 3, "a sip")
	assert_eq(steps[-1], 4, "gets up")


func test_magnus_runs_in_place_a_few_strides() -> void:
	var pose := _pose("slot_14")
	assert_gt(pose.repeat, 1)
	assert_eq(pose.drawing_count(), 6)


func test_pia_puffs_up_and_lets_the_air_out() -> void:
	var steps := _pose("slot_01").steps()
	assert_eq(steps[0], 0)
	assert_has(steps, 1, "fully round")
	assert_eq(steps[-1], 2, "deflating")


func test_stigs_praying_and_fidusens_banana_are_new_strips() -> void:
	assert_eq(_pose("slot_07").drawing_count(), 3)
	assert_eq(_pose("slot_13").drawing_count(), 4)


func test_ropes_torch_flask_notes_flash_and_halo_are_drawn_around_the_fighter() -> void:
	var with_extra := {}
	for character in Game.roster().characters:
		if character.playable and character.select_pose != null and character.select_pose.extra != null:
			with_extra[character.id] = character.select_pose.extra.get_script().get_global_name()
	assert_eq(with_extra, {"slot_04": &"NotesSelectExtra", "slot_05": &"FlashSelectExtra",
		"slot_07": &"HaloSelectExtra", "slot_09": &"TorchSelectExtra",
		"slot_10": &"FlaskSelectExtra", "slot_12": &"RopeSelectExtra"})


# --- The extras -----------------------------------------------------------------------------------

func test_sjippepigens_ropes_appear_when_she_locks_in_then_stay() -> void:
	var ropes := _pose("slot_12").extra as RopeSelectExtra
	assert_eq(ropes.grown(0), 0.0, "no ropes before the move")
	assert_almost_eq(ropes.grown(1), 1.0 / ropes.grow_ticks, 0.001)
	assert_eq(ropes.grown(ropes.grow_ticks), 1.0)
	assert_eq(ropes.grown(1000), 1.0, "still spinning long after")


func test_sjippepigens_ropes_spin_at_the_short_ropes_speed() -> void:
	var ropes := _pose("slot_12").extra as RopeSelectExtra
	assert_almost_eq(ropes.turns(ropes.ropes.short_period + 1), 1.0, 0.001)


func test_kims_torch_shows_for_the_move_and_flames_for_its_active_frames() -> void:
	var torch := _pose("slot_09").extra as TorchSelectExtra
	var pose := _pose("slot_09")
	assert_false(torch.torch_out(0), "no torch while idling")
	assert_true(torch.torch_out(1))
	assert_true(torch.torch_out(pose.total_ticks()))
	assert_false(torch.torch_out(pose.total_ticks() + 1), "put away after the move")
	assert_false(torch.flame_out(torch.move.startup))
	assert_true(torch.flame_out(torch.move.startup + 1))
	assert_true(torch.flame_out(torch.move.startup + torch.move.active))
	assert_false(torch.flame_out(torch.move.startup + torch.move.active + 1))


func test_kims_flame_lasts_while_his_strike_drawing_shows() -> void:
	var torch := _pose("slot_09").extra as TorchSelectExtra
	var pose := _pose("slot_09")
	var steps := pose.steps()
	var durations := pose.durations()
	var t := 0
	for i in steps.size():
		for k in durations[i]:
			t += 1
			if torch.flame_out(t):
				assert_eq(steps[i], 2, "the strike drawing at tick %d" % t)


func test_mettes_flask_is_held_until_the_smash_then_bursts() -> void:
	var flask := _pose("slot_10").extra as FlaskSelectExtra
	var smash := flask.move.startup
	assert_true(flask.holds_flask(0), "held while idling")
	assert_true(flask.holds_flask(smash))
	assert_false(flask.holds_flask(smash + 1), "smashed")
	assert_true(flask.holds_flask(_pose("slot_10").total_ticks() + 1), "a new one after the move")
	assert_eq(flask.burst_tick(smash), 0)
	assert_eq(flask.burst_tick(smash + 1), 1)
	assert_eq(flask.burst_tick(smash + PotionAbility.BURST_TICKS + 1), 0)


func test_mettes_smash_drawing_comes_right_after_the_startup() -> void:
	var pose := _pose("slot_10")
	var flask := pose.extra as FlaskSelectExtra
	assert_eq(pose.steps()[0], 0)
	assert_eq(pose.durations()[0], flask.move.startup, "the wind-up lasts the startup")
	assert_eq(pose.steps()[1], 1, "then the smash")


# --- On the panel ---------------------------------------------------------------------------------

func test_the_preview_shows_the_poses_drawings_in_order() -> void:
	var preview := FighterPreview.new()
	add_child_autofree(preview)
	preview.character_id = "slot_14"
	var pose := _sequence("run", [3, 1], [2, 2])
	preview.play_pose(pose)
	assert_eq(preview.drawing(), 3)
	preview.tick()
	assert_eq(preview.drawing(), 3)
	preview.tick()
	assert_eq(preview.drawing(), 1)


func test_the_preview_counts_ticks_since_the_move_started_until_another_character_shows() -> void:
	var panel := PlayerPanel.new()
	add_child_autofree(panel)
	panel.setup("P1", Color.RED, 1)
	var sjippe := Game.roster().find("slot_12")
	panel.show_character(sjippe)
	assert_eq(panel.get_preview().pose_tick(), 0)
	panel.lock_in(sjippe)
	assert_eq(panel.get_preview().pose_tick(), 1)
	for i in 200:
		panel.tick()
	assert_eq(panel.get_preview().animation, "idle", "the move is over")
	assert_eq(panel.get_preview().pose_tick(), 201, "the ropes keep spinning")
	panel.show_character(sjippe)
	assert_eq(panel.get_preview().pose_tick(), 0)


func test_the_preview_draws_a_characters_extra_but_not_on_a_silhouette() -> void:
	var preview := FighterPreview.new()
	add_child_autofree(preview)
	var mette := Game.roster().find("slot_10")
	preview.set_character(mette)
	assert_eq(preview.extra, mette.select_pose.extra)
	assert_true(preview.draws_extra())
	preview.silhouette = true
	assert_false(preview.draws_extra())


func test_kim_steps_back_so_his_flame_fits_on_the_panel() -> void:
	var pose := _pose("slot_09")
	assert_lt(pose.shift_x, 0.0, "back, away from the way he faces")
	var preview := FighterPreview.new()
	add_child_autofree(preview)
	preview.set_character(Game.roster().find("slot_09"))
	preview.play_pose(pose)
	assert_almost_eq(preview.feet_offset().x, pose.shift_x / SelectPose.SHIFT_TICKS, 0.001,
		"easing back")
	for i in pose.total_ticks() / 2:
		preview.tick()
	assert_eq(preview.feet_offset().x, pose.shift_x, "stepped back")
	preview.facing = -1
	assert_eq(preview.feet_offset().x, -pose.shift_x, "mirrored facing left")
	for i in pose.total_ticks():
		preview.tick()
	assert_eq(preview.feet_offset(), Vector2.ZERO, "back in the middle after the move")


func test_most_characters_stay_in_the_middle() -> void:
	for character in Game.roster().characters:
		if character.playable and character.id != "slot_09":
			assert_eq(SelectPose.of(character).shift_x, 0.0, character.id)


func test_ninas_notes_float_out_while_she_sings() -> void:
	var notes := _pose("slot_04").extra as NotesSelectExtra
	var pose := _pose("slot_04")
	var steps := pose.steps()
	var durations := pose.durations()
	assert_eq(notes.sing_from, durations[0] + 1, "the first note right after the breath in")
	assert_eq(notes.notes_out(notes.sing_from - 1), 0, "none during the breath")
	assert_eq(notes.notes_out(notes.sing_from), 1)
	assert_gt(notes.notes_out(notes.sing_from + 20), 3, "a new one every few ticks")
	assert_eq(notes.notes_out(1000), 0, "all gone long after")
	var singing := 0
	for i in range(1, steps.size() - 1):
		singing += durations[i]
	assert_eq(notes.sing_ticks, singing, "notes while the singing drawings show")
	assert_true(notes.reach > 0.0 and notes.reach <= 30.0, "they stay on the panel")


func test_michaels_flash_goes_off_on_the_flash_drawing() -> void:
	var flash := _pose("slot_05").extra as FlashSelectExtra
	var pose := _pose("slot_05")
	var t := 0
	for i in pose.steps().size():
		for k in pose.durations()[i]:
			t += 1
			if flash.flash_tick(t) == 1:
				assert_eq(pose.steps()[i], 2, "the flash drawing")
	assert_eq(flash.flash_tick(flash.move.startup), 0)
	assert_eq(flash.flash_tick(flash.move.startup + 1), 1)
	assert_eq(flash.flash_tick(flash.move.startup + FlashAbility.FLASH_TICKS + 1), 0, "gone")


func test_stigs_halo_glows_behind_his_head_while_he_prays() -> void:
	var halo := _pose("slot_07").extra as HaloSelectExtra
	var pose := _pose("slot_07")
	assert_eq(halo.glow(0), 0.0, "none while idling")
	assert_eq(halo.glow(1), 0.0, "not while bringing his hands together")
	var first := pose.durations()[0]
	assert_gt(halo.glow(first + 20), 0.5, "glowing while he prays")
	assert_eq(halo.glow(pose.total_ticks() + 1), 0.0, "gone after")


func test_an_extra_can_draw_behind_the_fighter() -> void:
	var preview := FighterPreview.new()
	add_child_autofree(preview)
	assert_true(preview.get_behind_canvas().show_behind_parent)
	assert_false(preview.get_front_canvas().show_behind_parent)
