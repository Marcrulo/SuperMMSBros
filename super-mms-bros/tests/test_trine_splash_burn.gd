extends GutTest
## Trine's coffee splash (up special) sets whoever it hits burning (docs/specs/characters/trine.md).

const MATCH_SCENE := preload("res://match/match.tscn")


func test_the_splash_sets_the_victim_burning() -> void:
	var before := Game.character_id
	Game.character_id = "slot_03"
	var m: Match = MATCH_SCENE.instantiate()
	m.auto_step = false
	m.countdown_ticks = 0
	add_child_autofree(m)
	Game.character_id = before
	await wait_physics_frames(1)
	var trine := m.get_fighter(0)
	var victim := m.get_fighter(1)
	var up := FighterInput.new()
	up.up_held = true
	up.special_pressed = true
	up.special_held = true
	m.set_controller(0, ScriptedController.new([up] as Array[FighterInput]))
	trine.spawn_at(Vector2(200, 192), 1)
	victim.spawn_at(Vector2(212, 160), -1)
	for i in 20:
		m.step()
		if not m.get_entities(Burn).is_empty():
			break
	assert_gt(victim.percent, 0.0, "the splash hit")
	assert_eq(m.get_entities(Burn).size(), 1, "and set them burning")
	var burn := m.get_entities(Burn)[0] as Burn
	assert_eq(burn.victim_index, 1)
	var hit_percent := victim.percent
	for i in 40:
		m.step()
	assert_gt(victim.percent, hit_percent, "burning hurts over time")
