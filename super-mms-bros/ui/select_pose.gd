class_name SelectPose
extends Resource
## A character's signature move on the character select (docs/specs/menus.md#signature-moves):
## which of its strips to play, which drawings for how long, and what to draw around it.

## A character without one plays its neutral special, each drawing DEFAULT_SLOWDOWN times as long
## as in the match, the last one held DEFAULT_HOLD ticks more.
const DEFAULT_ANIMATION := "neutral_special"
const DEFAULT_SLOWDOWN := 2
const DEFAULT_HOLD := 30
## Ticks the fighter takes to step to `shift_x` and back.
const SHIFT_TICKS := 6

## The strip to draw: a match animation (FighterVisuals.ANIMATIONS) or one of its own strips.
@export var animation: String = DEFAULT_ANIMATION
## Which drawings to show, in order (empty: all of them, in order).
@export var drawings: PackedInt32Array = PackedInt32Array()
## Ticks each of those is shown (empty: the match animation's timing; one value: for all).
@export var ticks: PackedInt32Array = PackedInt32Array()
## How many times the sequence plays.
@export var repeat: int = 1
## Extra ticks on the very last drawing.
@export var hold: int = 0
## How many drawings the strip has (0: as many as the match animation has).
@export var strip_drawings: int = 0
## Panel px the fighter steps sideways during the move (negative: back, away from the way it
## faces), eased in and out over SHIFT_TICKS: room for a long prop such as a flame.
@export var shift_x: float = 0.0
## Draws what the game draws around the fighter in the match (a prop, ropes, a flame).
@export var extra: SelectPoseExtra

static var _default: SelectPose


## `character`'s signature move (the default one when it has none).
static func of(character: CharacterData) -> SelectPose:
	if character != null and character.select_pose != null:
		return character.select_pose
	return default_pose()


static func default_pose() -> SelectPose:
	if _default == null:
		_default = SelectPose.new()
		for t: int in FighterVisuals.ANIMATIONS[DEFAULT_ANIMATION]["ticks"]:
			_default.ticks.append(t * DEFAULT_SLOWDOWN)
		_default.hold = DEFAULT_HOLD
	return _default


## How many drawings the strip has.
func drawing_count() -> int:
	if strip_drawings > 0:
		return strip_drawings
	return (FighterVisuals.ANIMATIONS[animation]["ticks"] as Array).size()


## The drawing shown at each step, repeats included.
func steps() -> Array[int]:
	var once: Array[int] = []
	if drawings.is_empty():
		once.assign(range(drawing_count()))
	else:
		once.assign(Array(drawings))
	var all: Array[int] = []
	for i in maxi(repeat, 1):
		all.append_array(once)
	return all


## Ticks each step is shown, the hold added to the last.
func durations() -> Array[int]:
	var count := drawings.size() if not drawings.is_empty() else drawing_count()
	var once: Array[int] = []
	for i in count:
		if ticks.is_empty():
			once.append(FighterVisuals.ANIMATIONS[animation]["ticks"][i])
		elif ticks.size() == 1:
			once.append(ticks[0])
		else:
			once.append(ticks[i])
	var all: Array[int] = []
	for i in maxi(repeat, 1):
		all.append_array(once)
	all[-1] += hold
	return all


func total_ticks() -> int:
	var total := 0
	for t in durations():
		total += t
	return total
