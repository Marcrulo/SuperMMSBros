extends GutTest
## The trained CPU as a controller (docs/specs/trained-cpu.md#policy, #levels-and-models).

const MATCH_SCENE := preload("res://match/match.tscn")
const TMP_DIR := "user://test_models/"


## A full-size policy with random weights from `seed`.
static func random_policy(seed: int) -> AgentPolicy:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var sizes := [AgentObservation.SIZE, 128, 128, AgentGamepad.ACTIONS]
	var layers := []
	for i in 3:
		var w := []
		for j in sizes[i] * sizes[i + 1]:
			w.append(r.randf_range(-0.3, 0.3))
		var b := []
		for j in sizes[i + 1]:
			b.append(r.randf_range(-0.5, 0.5))
		layers.append({"w": w, "b": b})
	return AgentPolicy.from_dict({"obs_size": sizes[0], "actions": sizes[3], "hidden": [128, 128],
			"layers": layers}, AgentObservation.SIZE)


func _play(seed: int, ticks: int, difficulty: CpuDifficulty = null) -> Array[String]:
	var m: Match = MATCH_SCENE.instantiate()
	m.auto_step = false
	m.countdown_ticks = 0
	add_child_autofree(m)
	await wait_physics_frames(1)
	var policy := random_policy(7)
	m.reset(seed)
	m.set_controller(0, AgentController.new(0, policy, m.rng, difficulty))
	m.set_controller(1, AgentController.new(1, policy, m.rng, difficulty))
	var trace: Array[String] = []
	for i in ticks:
		m.step()
		var f0 := m.get_fighter(0)
		var f1 := m.get_fighter(1)
		trace.append("%s %s %d %d %.2f %.2f" % [f0.global_position, f1.global_position, f0.state,
				f1.state, f0.percent, f1.percent])
	m.queue_free()
	return trace


func test_same_seed_same_match() -> void:
	var a := await _play(123, 600)
	var b := await _play(123, 600)
	assert_eq(a, b)
	assert_ne(a[0], a[599], "the agents moved")


func test_picks_a_new_action_only_every_four_ticks() -> void:
	var m: Match = MATCH_SCENE.instantiate()
	m.auto_step = false
	m.countdown_ticks = 0
	add_child_autofree(m)
	await wait_physics_frames(1)
	var agent := AgentController.new(1, random_policy(3), m.rng)
	m.set_controller(1, agent)
	var actions: Array[int] = []
	for i in 40:
		m.step()
		actions.append(agent.action)
	for i in 40:
		if i % 4 != 0:
			assert_eq(actions[i], actions[i - 1], "tick %d" % i)


func test_remote_agent_plays_the_action_it_is_given() -> void:
	var agent := AgentController.remote(0)
	assert_true(agent.is_remote())
	agent.set_action(AgentGamepad.action_of(2, AgentGamepad.PadButton.NONE))
	var input := agent.get_input(null)
	assert_eq(input.move_x, 1.0)


func test_model_path_falls_back_to_highest_level() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	for f in DirAccess.get_files_at(TMP_DIR):
		DirAccess.remove_absolute(TMP_DIR + f)
	assert_eq(AgentController.model_path(5, TMP_DIR), "")
	FileAccess.open(TMP_DIR + "level_2.json", FileAccess.WRITE).store_string("{}")
	FileAccess.open(TMP_DIR + "level_3.json", FileAccess.WRITE).store_string("{}")
	assert_eq(AgentController.model_path(5, TMP_DIR), TMP_DIR + "level_3.json")
	assert_eq(AgentController.model_path(2, TMP_DIR), TMP_DIR + "level_2.json")


func test_cpu_without_model_is_the_dummy() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	for f in DirAccess.get_files_at(TMP_DIR):
		DirAccess.remove_absolute(TMP_DIR + f)
	var c := AgentController.for_option("cpu", 1, 5, RandomNumberGenerator.new(), TMP_DIR)
	assert_true(c is ScriptedController)
	assert_true(AgentController.for_option("human", 0, 5, null) is KeyboardController)
	assert_true(AgentController.for_option("dummy", 1, 5, null) is ScriptedController)


func test_test_matches_keep_the_dummy() -> void:
	var m: Match = MATCH_SCENE.instantiate()
	add_child_autofree(m)
	assert_false(Game.options_match)
	assert_true(m.get_controller(1) is ScriptedController)


func test_p2char_option_sets_p2() -> void:
	var before := Game.p2_character_id
	Game.apply_character_option(PackedStringArray(["--p2char=casper"]))
	assert_eq(Game.p2_character_id, "slot_08")
	Game.p2_character_id = before


# --- Difficulty (docs/specs/trained-cpu.md#difficulty) ---------------------------------------------


func test_three_difficulties_easiest_first() -> void:
	var names: Array[String] = []
	for level in CpuDifficulty.COUNT:
		names.append(CpuDifficulty.of(level).display_name)
	assert_eq(names, ["Easy", "Medium", "Hard"] as Array[String])
	var hard := CpuDifficulty.of(CpuDifficulty.HARD)
	assert_eq(hard.reaction_ticks, 0, "Hard is the model as it is")
	assert_eq(hard.hesitate_chance, 0.0)
	assert_eq(hard.temperature, 1.0)
	for level in [CpuDifficulty.EASY, CpuDifficulty.MEDIUM]:
		var easier := CpuDifficulty.of(level)
		var next := CpuDifficulty.of(level + 1)
		assert_gt(easier.reaction_ticks, next.reaction_ticks, easier.display_name)
		assert_gt(easier.hesitate_chance, next.hesitate_chance, easier.display_name)
		assert_gt(easier.temperature, next.temperature, easier.display_name)
		assert_lt(easier.hesitate_chance, 0.5, "it still mostly decides")


func test_difficulty_by_name() -> void:
	assert_eq(CpuDifficulty.level_named("easy"), CpuDifficulty.EASY)
	assert_eq(CpuDifficulty.level_named("Medium"), CpuDifficulty.MEDIUM)
	assert_eq(CpuDifficulty.level_named("HARD"), CpuDifficulty.HARD)
	assert_eq(CpuDifficulty.level_named("brutal"), -1)


func test_hard_plays_exactly_like_no_handicap() -> void:
	var plain := await _play(55, 300)
	var hard := await _play(55, 300, CpuDifficulty.of(CpuDifficulty.HARD))
	assert_eq(hard, plain)


func test_same_seed_same_match_on_easy() -> void:
	var easy := CpuDifficulty.of(CpuDifficulty.EASY)
	var a := await _play(321, 400, easy)
	var b := await _play(321, 400, easy)
	assert_eq(a, b)
	assert_ne(a, await _play(321, 400), "the handicaps change how it plays")


## A match where P1 and P2 do nothing, so the test can feed its snapshots to an agent by hand.
func _quiet_match() -> Match:
	var m: Match = MATCH_SCENE.instantiate()
	m.auto_step = false
	m.countdown_ticks = 0
	add_child_autofree(m)
	return m


func test_it_decides_from_what_it_saw_reaction_ticks_ago() -> void:
	var m := _quiet_match()
	await wait_physics_frames(1)
	m.set_controller(0, AgentController.new(0, random_policy(5), m.rng))
	var late := CpuDifficulty.new()
	late.reaction_ticks = 10
	var agent := AgentController.new(1, random_policy(3), m.rng, late)
	var seen: Array[PackedFloat32Array] = []
	for t in 60:
		var state := m.get_state()
		seen.append(AgentObservation.build(state, 1))
		agent.get_input(state)
		if t % AgentGamepad.TICKS_PER_ACTION == 0:
			assert_eq(agent.decided_from, seen[maxi(t - 10, 0)], "tick %d" % t)
		m.step()
	assert_ne(seen[0], seen[59], "the match moved")


func test_hesitating_keeps_holding_the_last_action() -> void:
	var m := _quiet_match()
	await wait_physics_frames(1)
	var always := CpuDifficulty.new()
	always.hesitate_chance = 1.0
	var agent := AgentController.new(1, random_policy(3), m.rng, always)
	m.set_controller(1, agent)
	m.step()
	var first := agent.action
	for i in 80:
		m.step()
		assert_eq(agent.action, first, "it never decides again")


func test_temperature_flattens_the_choice() -> void:
	var scores := PackedFloat32Array([2.0, 0.0, -1.0])
	var sure := AgentController.weights(scores, 1.0)
	var unsure := AgentController.weights(scores, 2.0)
	assert_almost_eq(sure[0] / sure[1], exp(2.0), 0.001)
	assert_almost_eq(unsure[0] / unsure[1], exp(1.0), 0.001)


func test_for_option_gives_the_cpu_its_difficulty() -> void:
	var easy := CpuDifficulty.of(CpuDifficulty.EASY)
	var c := AgentController.for_option("cpu", 1, 5, RandomNumberGenerator.new(),
			AgentController.MODELS_DIR, easy)
	assert_true(c is AgentController)
	assert_eq((c as AgentController).difficulty, easy)


func test_a_menu_match_plays_the_menus_choices() -> void:
	var kinds := Game.player_kinds.duplicate()
	var levels := Game.cpu_difficulties.duplicate()
	Game.player_kinds = ["cpu", "cpu"] as Array[String]
	Game.cpu_difficulties = [CpuDifficulty.EASY, CpuDifficulty.HARD] as Array[int]
	Game.options_match = true
	var m: Match = MATCH_SCENE.instantiate()
	add_child_autofree(m)
	Game.options_match = false
	Game.player_kinds = kinds
	Game.cpu_difficulties = levels
	for i in 2:
		assert_true(m.get_controller(i) is AgentController, "P%d is a CPU" % (i + 1))
	assert_eq((m.get_controller(0) as AgentController).difficulty.display_name, "Easy")
	assert_eq((m.get_controller(1) as AgentController).difficulty.display_name, "Hard")


func test_difficulty_option_sets_both_cpus() -> void:
	var levels := Game.cpu_difficulties.duplicate()
	Game.apply_cpu_options(PackedStringArray(["--difficulty=easy"]))
	assert_eq(Game.cpu_difficulties, [CpuDifficulty.EASY, CpuDifficulty.EASY] as Array[int])
	Game.apply_cpu_options(PackedStringArray(["--stage=fc"]))
	assert_eq(Game.cpu_difficulties, [CpuDifficulty.HARD, CpuDifficulty.HARD] as Array[int],
			"skipping the menus plays Hard, as before")
	Game.apply_cpu_options(PackedStringArray(["--stage=fc", "--difficulty=medium"]))
	assert_eq(Game.cpu_difficulties, [CpuDifficulty.MEDIUM, CpuDifficulty.MEDIUM] as Array[int])
	Game.cpu_difficulties = levels


## The controllers a menu match gets for `kinds`.
func _menu_match_controllers(kinds: Array[String]) -> Array[Controller]:
	var before := Game.player_kinds.duplicate()
	Game.player_kinds = kinds
	Game.options_match = true
	var m: Match = MATCH_SCENE.instantiate()
	add_child_autofree(m)
	Game.options_match = false
	Game.player_kinds = before
	return [m.get_controller(0), m.get_controller(1)] as Array[Controller]


func test_two_humans_play_keyboard_vs_gamepad() -> void:
	var c := _menu_match_controllers(["human", "human"] as Array[String])
	assert_true(c[0] is KeyboardController and c[1] is KeyboardController)
	assert_eq((c[0] as KeyboardController).prefix, "p1_", "P1 on the keyboard")
	assert_eq((c[1] as KeyboardController).prefix, "p2_", "P2 on the gamepad")


func test_a_lone_human_p1_is_on_the_keyboard_only() -> void:
	var c := _menu_match_controllers(["human", "cpu"] as Array[String])
	assert_eq((c[0] as KeyboardController).prefix, "p1_", "the gamepad is only ever P2's")


func test_a_human_p2_against_a_cpu_p1_is_on_the_gamepad() -> void:
	var c := _menu_match_controllers(["cpu", "human"] as Array[String])
	assert_true(c[0] is AgentController)
	assert_eq((c[1] as KeyboardController).prefix, "p2_")
