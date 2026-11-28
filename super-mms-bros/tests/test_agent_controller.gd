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


func _play(seed: int, ticks: int) -> Array[String]:
	var m: Match = MATCH_SCENE.instantiate()
	m.auto_step = false
	m.countdown_ticks = 0
	add_child_autofree(m)
	await wait_physics_frames(1)
	var policy := random_policy(7)
	m.reset(seed)
	m.set_controller(0, AgentController.new(0, policy, m.rng))
	m.set_controller(1, AgentController.new(1, policy, m.rng))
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
