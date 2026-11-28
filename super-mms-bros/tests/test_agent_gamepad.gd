extends GutTest
## The trained CPU's virtual gamepad (docs/specs/trained-cpu.md#actions).

const B := AgentGamepad.PadButton

var _pad: AgentGamepad


func before_each() -> void:
	_pad = AgentGamepad.new()


func _ticks(action: int, n: int = AgentGamepad.TICKS_PER_ACTION) -> Array[FighterInput]:
	_pad.set_action(action)
	var out: Array[FighterInput] = []
	for i in n:
		out.append(_pad.next_input())
	return out


func test_attack_presses_once() -> void:
	var t := _ticks(AgentGamepad.action_of(0, B.ATTACK))
	assert_true(t[0].attack_pressed)
	for i in range(1, t.size()):
		assert_false(t[i].attack_pressed)


func test_same_action_twice_keeps_holding() -> void:
	_ticks(AgentGamepad.action_of(0, B.JUMP))
	var t := _ticks(AgentGamepad.action_of(0, B.JUMP))
	for input in t:
		assert_false(input.jump_pressed)
		assert_true(input.jump_held)


func test_release_then_press_again() -> void:
	_ticks(AgentGamepad.action_of(0, B.ATTACK))
	_ticks(AgentGamepad.action_of(0, B.NONE))
	var t := _ticks(AgentGamepad.action_of(0, B.ATTACK))
	assert_true(t[0].attack_pressed)


func test_right_moves_and_presses_side_once() -> void:
	var t := _ticks(AgentGamepad.action_of(2, B.NONE))
	assert_eq(t[0].move_x, 1.0)
	assert_eq(t[0].side_pressed, 1)
	assert_eq(t[1].side_pressed, 0)
	assert_eq(t[3].move_x, 1.0)


func test_down_presses_once_and_holds() -> void:
	var t := _ticks(AgentGamepad.action_of(4, B.NONE))
	assert_true(t[0].down_pressed)
	assert_true(t[0].down_held)
	assert_false(t[1].down_pressed)
	assert_true(t[1].down_held)


func test_up_special() -> void:
	var t := _ticks(AgentGamepad.action_of(3, B.SPECIAL))
	assert_true(t[0].up_held and t[0].up_pressed and t[0].special_pressed and t[0].special_held)
	assert_false(t[1].special_pressed)
	assert_true(t[1].special_held)


func test_shield_presses_once() -> void:
	var t := _ticks(AgentGamepad.action_of(0, B.SHIELD))
	assert_true(t[0].shield_pressed and t[0].shield_held)
	assert_false(t[1].shield_pressed)
	assert_true(t[1].shield_held)


func test_action_count() -> void:
	assert_eq(AgentGamepad.DIRECTIONS.size() * AgentGamepad.BUTTONS, AgentGamepad.ACTIONS)
