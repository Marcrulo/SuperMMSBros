class_name AgentGamepad
extends RefCounted
## Turns the trained CPU's chosen action into a FighterInput every tick, like a gamepad held in
## that position (docs/specs/trained-cpu.md#actions): the direction and button are held, and a
## "pressed" field is true only on the tick it goes down.

const ACTIONS := 45
const TICKS_PER_ACTION := 4
const BUTTONS := 5
## Direction index → (x, y); y: −1 up, 1 down.
const DIRECTIONS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0),
		Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1),
		Vector2i(1, 1)]
enum PadButton { NONE, ATTACK, SPECIAL, JUMP, SHIELD }

var _dir := Vector2i.ZERO
var _button: int = PadButton.NONE
## What was held on the previous tick.
var _held_dir := Vector2i.ZERO
var _held_button: int = PadButton.NONE


static func action_of(direction: int, button: int) -> int:
	return direction * BUTTONS + button


func set_action(action: int) -> void:
	var a := clampi(action, 0, ACTIONS - 1)
	_dir = DIRECTIONS[a / BUTTONS]
	_button = a % BUTTONS


func next_input() -> FighterInput:
	var input := FighterInput.new()
	input.move_x = float(_dir.x)
	if _dir.x != 0 and _dir.x != _held_dir.x:
		input.side_pressed = _dir.x
	input.up_held = _dir.y < 0
	input.up_pressed = _dir.y < 0 and _held_dir.y >= 0
	input.down_held = _dir.y > 0
	input.down_pressed = _dir.y > 0 and _held_dir.y <= 0
	var fresh := _button != _held_button
	match _button:
		PadButton.ATTACK:
			input.attack_pressed = fresh
		PadButton.SPECIAL:
			input.special_held = true
			input.special_pressed = fresh
		PadButton.JUMP:
			input.jump_held = true
			input.jump_pressed = fresh
		PadButton.SHIELD:
			input.shield_held = true
			input.shield_pressed = fresh
	_held_dir = _dir
	_held_button = _button
	return input


func reset() -> void:
	_dir = Vector2i.ZERO
	_button = PadButton.NONE
	_held_dir = Vector2i.ZERO
	_held_button = PadButton.NONE
