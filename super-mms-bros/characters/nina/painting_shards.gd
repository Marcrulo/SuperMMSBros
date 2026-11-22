class_name PaintingShards
extends MatchEntity
## The bits of Nina's broken painting (docs/specs/characters/nina.md#look): gold frame splinters
## and canvas chips bursting out of the hit point, mostly forward and up, falling and fading. Added
## by PaintingAbility; it changes nothing, drawing only reads.

## Ticks the shards last; they fade over the last FADE.
const LIFE := 36
const FADE := 12
## Gravity on the shards (px per tick²).
const GRAVITY := 0.25
const OUTLINE := Color(0.1, 0.11, 0.17)
const GOLD := Color8(214, 166, 58)
const SKY := Color8(112, 170, 232)
const GREEN := Color8(100, 176, 72)
const CANVAS := Color8(232, 222, 196)
## Each shard: its start speed (px per tick, facing right), its size and color. Fixed, so the
## burst is the same every time (no randomness).
const PIECES: Array = [
	[Vector2(2.2, -3.0), Vector2(3, 1), GOLD],
	[Vector2(1.2, -3.6), Vector2(1, 3), GOLD],
	[Vector2(3.0, -1.6), Vector2(3, 1), GOLD],
	[Vector2(-0.8, -3.2), Vector2(1, 3), GOLD],
	[Vector2(0.4, -4.0), Vector2(3, 1), GOLD],
	[Vector2(1.8, -2.2), Vector2(2, 2), SKY],
	[Vector2(2.6, -2.8), Vector2(2, 2), GREEN],
	[Vector2(-0.4, -2.6), Vector2(2, 2), CANVAS],
	[Vector2(3.4, -0.8), Vector2(2, 2), SKY],
	[Vector2(0.9, -1.8), Vector2(2, 2), GREEN],
]

## Ticks since the burst.
var age := 0
## 1 = flying right (her facing).
var side := 1


func setup(owner: int, at: Vector2, facing: int) -> void:
	owner_index = owner
	global_position = at
	side = facing


func advance(_match: Match) -> void:
	age += 1
	queue_redraw()


func is_finished(_match: Match) -> bool:
	return age >= LIFE


## Where shard `piece` is after `ticks` ticks (relative to the burst).
static func offset(piece: Array, ticks: int, facing: int) -> Vector2:
	var speed: Vector2 = piece[0]
	var at := speed * ticks + Vector2(0, GRAVITY * ticks * ticks / 2.0)
	return Vector2(at.x * facing, at.y)


func _draw() -> void:
	var alpha := 1.0 if age < LIFE - FADE else float(LIFE - age) / FADE
	for piece in PIECES:
		var size: Vector2 = piece[1]
		var at := (offset(piece, age, side) - size / 2.0).round()
		draw_rect(Rect2(at - Vector2.ONE, size + Vector2(2, 2)), Color(OUTLINE, alpha))
		draw_rect(Rect2(at, size), Color(piece[2], alpha))
