class_name KeyboardController
extends Controller
## Plays a fighter from the Input Map actions, so keyboard and gamepad both work
## (docs/specs/controls-and-display.md). The Match calls it inside the physics frame, where
## "just pressed" means "went down since the last tick".

## Put in front of every action name: "" for the plain actions (keyboard and gamepad), "p1_" for
## P1's keyboard-only copies, "p2_" for P2's gamepad-only ones
## (docs/specs/controls-and-display.md#two-players).
var prefix: String = ""
## The side pressed last (−1 left, 1 right): it wins while both are held.
var _last_side: int = 0


func _init(action_prefix: String = "") -> void:
	prefix = action_prefix


func get_input(_state: RefCounted) -> FighterInput:
	var input := FighterInput.new()
	if Input.is_action_just_pressed(prefix + "move_right"):
		_last_side = 1
	elif Input.is_action_just_pressed(prefix + "move_left"):
		_last_side = -1
	if Input.is_action_pressed(prefix + "move_left") and Input.is_action_pressed(prefix + "move_right"):
		input.move_x = float(_last_side)
	else:
		input.move_x = Input.get_axis(prefix + "move_left", prefix + "move_right")
	input.jump_pressed = Input.is_action_just_pressed(prefix + "jump")
	input.jump_held = Input.is_action_pressed(prefix + "jump")
	input.down_pressed = Input.is_action_just_pressed(prefix + "down")
	input.down_held = Input.is_action_pressed(prefix + "down")
	input.attack_pressed = Input.is_action_just_pressed(prefix + "attack")
	input.up_held = Input.is_action_pressed(prefix + "up")
	input.special_pressed = Input.is_action_just_pressed(prefix + "special")
	input.special_held = Input.is_action_pressed(prefix + "special")
	input.shield_held = Input.is_action_pressed(prefix + "shield")
	input.shield_pressed = Input.is_action_just_pressed(prefix + "shield")
	input.up_pressed = Input.is_action_just_pressed(prefix + "up")
	if Input.is_action_just_pressed(prefix + "move_right"):
		input.side_pressed = 1
	elif Input.is_action_just_pressed(prefix + "move_left"):
		input.side_pressed = -1
	return input


func reset() -> void:
	_last_side = 0
