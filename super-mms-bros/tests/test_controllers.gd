extends GutTest
## FighterInput and controllers (docs/specs/fighter.md#input, docs/specs/controls-and-display.md).


func after_each() -> void:
	for action: String in ["move_left", "move_right", "up", "jump", "down", "attack", "special", "shield"]:
		for prefix in ["", "p1_", "p2_"]:
			Input.action_release(prefix + action)


func test_fighter_input_starts_empty() -> void:
	var input := FighterInput.new()
	assert_eq(input.move_x, 0.0)
	assert_false(input.jump_pressed)
	assert_false(input.jump_held)
	assert_false(input.down_pressed)
	assert_false(input.down_held)
	assert_false(input.attack_pressed)
	assert_false(input.up_held)
	assert_false(input.special_pressed)
	assert_false(input.special_held)
	assert_false(input.shield_held)
	assert_false(input.shield_pressed)
	assert_false(input.up_pressed)
	assert_eq(input.side_pressed, 0)


func test_base_controller_returns_empty_input() -> void:
	var input := Controller.new().get_input(null)
	assert_not_null(input)
	assert_eq(input.move_x, 0.0)
	assert_false(input.jump_pressed)


func test_scripted_controller_plays_inputs_in_order_then_nothing() -> void:
	var right := FighterInput.new()
	right.move_x = 1.0
	var jump := FighterInput.new()
	jump.jump_pressed = true
	var controller := ScriptedController.new([right, jump])
	assert_eq(controller.get_input(null).move_x, 1.0)
	assert_true(controller.get_input(null).jump_pressed)
	var after_end := controller.get_input(null)
	assert_eq(after_end.move_x, 0.0)
	assert_false(after_end.jump_pressed)


func test_scripted_controller_reset_starts_over() -> void:
	var right := FighterInput.new()
	right.move_x = 1.0
	var controller := ScriptedController.new([right])
	controller.get_input(null)
	controller.reset()
	assert_eq(controller.get_input(null).move_x, 1.0)


func test_scripted_controller_without_inputs_is_a_dummy() -> void:
	var controller := ScriptedController.new()
	for i in 3:
		var input := controller.get_input(null)
		assert_eq(input.move_x, 0.0)
		assert_false(input.jump_pressed)


func test_keyboard_controller_reads_move_and_held_buttons() -> void:
	Input.action_press("move_left")
	Input.action_press("jump")
	Input.action_press("down")
	Input.action_press("up")
	Input.action_press("special")
	Input.action_press("shield")
	var input := KeyboardController.new().get_input(null)
	assert_eq(input.move_x, -1.0)
	assert_true(input.jump_held)
	assert_true(input.down_held)
	assert_true(input.up_held)
	assert_true(input.special_held)
	assert_true(input.shield_held)


func test_keyboard_controller_pressed_is_true_for_one_tick_only() -> void:
	var controller := KeyboardController.new()
	# A simulated press counts as "just pressed" during the next physics frame. Awaiting the tree's
	# physics_frame signal resumes the test inside exactly that frame (GUT's wait_physics_frames(1)
	# waits one frame longer and would miss it).
	await get_tree().physics_frame
	Input.action_press("jump")
	Input.action_press("down")
	Input.action_press("attack")
	Input.action_press("special")
	await get_tree().physics_frame
	var first := controller.get_input(null)
	await get_tree().physics_frame
	var second := controller.get_input(null)
	assert_true(first.jump_pressed, "jump pressed on the first tick")
	assert_true(first.down_pressed, "down pressed on the first tick")
	assert_true(first.attack_pressed, "attack pressed on the first tick")
	assert_true(first.special_pressed, "special pressed on the first tick")
	assert_false(second.special_pressed, "holding special doesn't press it again")
	assert_true(second.special_held, "special is still held")
	assert_false(second.jump_pressed, "holding jump doesn't press it again")
	assert_false(second.down_pressed, "holding down doesn't press it again")
	assert_false(second.attack_pressed, "holding attack doesn't press it again")
	assert_true(second.jump_held, "jump is still held")
	assert_true(second.down_held, "down is still held")


func test_keyboard_controller_reads_shield_up_and_side_presses() -> void:
	var controller := KeyboardController.new()
	await get_tree().physics_frame
	Input.action_press("shield")
	Input.action_press("up")
	Input.action_press("move_left")
	await get_tree().physics_frame
	var first := controller.get_input(null)
	await get_tree().physics_frame
	var second := controller.get_input(null)
	assert_true(first.shield_pressed)
	assert_true(first.up_pressed)
	assert_eq(first.side_pressed, -1)
	assert_false(second.shield_pressed, "holding shield doesn't press it again")
	assert_false(second.up_pressed)
	assert_eq(second.side_pressed, 0)
	Input.action_release("move_left")
	Input.action_press("move_right")
	await get_tree().physics_frame
	assert_eq(controller.get_input(null).side_pressed, 1)


func test_keyboard_both_sides_held_the_last_pressed_wins() -> void:
	var controller := KeyboardController.new()
	await get_tree().physics_frame
	Input.action_press("move_right")
	await get_tree().physics_frame
	assert_eq(controller.get_input(null).move_x, 1.0)
	Input.action_press("move_left")  # Still holding right.
	await get_tree().physics_frame
	assert_eq(controller.get_input(null).move_x, -1.0, "left pressed last wins")
	await get_tree().physics_frame
	assert_eq(controller.get_input(null).move_x, -1.0, "and keeps winning while both are held")
	Input.action_release("move_left")
	await get_tree().physics_frame
	assert_eq(controller.get_input(null).move_x, 1.0, "back to right once left is let go")


# --- Two players (docs/specs/controls-and-display.md#two-players) ---------------------------------


func test_each_player_gets_its_own_copy_of_the_actions() -> void:
	for action: String in Game.PLAYER_ACTIONS:
		var p1 := InputMap.action_get_events("p1_" + action)
		var p2 := InputMap.action_get_events("p2_" + action)
		assert_false(p1.is_empty(), "p1_" + action)
		assert_false(p2.is_empty(), "p2_" + action)
		for event in p1:
			assert_true(event is InputEventKey, "P1 is the keyboard: " + action)
		for event in p2:
			assert_true(event is InputEventJoypadButton or event is InputEventJoypadMotion,
					"P2 is the gamepad: " + action)
		assert_eq(InputMap.action_get_deadzone("p2_" + action), InputMap.action_get_deadzone(action))
		assert_eq(p1.size() + p2.size(), InputMap.action_get_events(action).size(),
				"every key and button is someone's")


func test_a_prefixed_controller_reads_only_its_players_actions() -> void:
	var p1 := KeyboardController.new("p1_")
	var p2 := KeyboardController.new("p2_")
	Input.action_press("p2_move_left")
	Input.action_press("p2_shield")
	assert_eq(p2.get_input(null).move_x, -1.0)
	assert_true(p2.get_input(null).shield_held)
	assert_eq(p1.get_input(null).move_x, 0.0, "P2's pad doesn't move P1")
	assert_false(p1.get_input(null).shield_held)
	Input.action_press("p1_move_right")
	assert_eq(p1.get_input(null).move_x, 1.0)
