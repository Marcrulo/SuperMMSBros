class_name FartCloud
extends MatchEntity
## Magnus's fart cloud (docs/specs/characters/magnus.md#up-special--fart-burst-air): hangs where
## he launched from for a while, swelling and rising a little as it fades. Only a look: it hits
## nobody. Added by FartAbility, aged by the Match one tick at a time; drawing only reads.

const GAS := Color(0.66, 0.72, 0.3)
const GAS_LIGHT := Color(0.8, 0.84, 0.45)
const GAS_EDGE := Color(0.36, 0.38, 0.12)
## The puffs: [offset from the middle, radius], at the start (px).
const PUFFS: Array[Array] = [[Vector2(0, 0), 5.0], [Vector2(-5, 1), 4.0], [Vector2(5, 1), 4.0],
		[Vector2(-2, -4), 3.5], [Vector2(3, -3), 3.5]]

## Ticks since it appeared.
var age: int = 0
var _ticks: int = 45
var _scale: float = 1.0


func setup(owner: int, at: Vector2, ticks: int, size: float) -> void:
	owner_index = owner
	global_position = at
	_ticks = maxi(ticks, 1)
	_scale = size


func behind_fighters() -> bool:
	return true


func advance(_match: Match) -> void:
	age += 1
	queue_redraw()


func is_finished(_match: Match) -> bool:
	return age >= _ticks


## Five overlapping puffs (edge, body, a light top) swelling to about twice the size and rising a
## few px as they fade, and three small stink lines curling up above.
func _draw() -> void:
	var t := age / float(_ticks)
	var grow := (1.0 + 1.0 * sqrt(t)) * _scale
	var lift := Vector2(0, -6.0 * t * _scale)
	var fade := 1.0 - t * t
	for layer in 3:
		for puff: Array in PUFFS:
			var at: Vector2 = puff[0] * grow + lift
			var radius: float = puff[1] * grow
			match layer:
				0:
					draw_circle(at, radius + 1.0, _faded(GAS_EDGE, fade))
				1:
					draw_circle(at, radius, _faded(GAS, fade))
				2:
					draw_circle(at + Vector2(-0.3, -0.35) * radius, radius * 0.4,
						_faded(GAS_LIGHT, fade))
	for i in 3:
		var x := (i - 1) * 5.0 * grow
		var top := lift + Vector2(x, -7.0 * grow)
		var wiggle := sin(age * 0.3 + i * 2.0) * 1.5
		draw_polyline(PackedVector2Array([top, top + Vector2(wiggle, -3), top + Vector2(0, -6)]),
			_faded(GAS_EDGE, fade * 0.8), 1.0)


func _faded(color: Color, fade: float) -> Color:
	var c := color
	c.a *= fade
	return c
