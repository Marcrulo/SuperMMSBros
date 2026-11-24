class_name Spotlight
extends Node2D
## The result screen's spotlight (docs/specs/match-and-stage.md#result-screen): a cone of soft
## light from above the screen onto a lit ellipse on the floor, and confetti falling through it.
## Presentation only.

const POOL_SIZE := Vector2(120, 22)
## The cone's width where it enters the screen.
const TOP_WIDTH := 36.0
const CONE_TOP := Color(1.0, 0.97, 0.88, 0.26)
const CONE_BOTTOM := Color(1.0, 0.97, 0.88, 0.08)
const POOL := Color(1.0, 0.96, 0.85, 0.32)
const POOL_CORE := Color(1.0, 0.98, 0.92, 0.22)
const CONFETTI_PER_TICK := 2
const CONFETTI_FALL := 1.6
const CONFETTI_SIZE := Vector2(2, 3)

## Where the light lands (the middle of the pool), in the parent's coordinates.
var spot: Vector2 = Vector2(180, 214)
var lit: bool = false:
	set(value):
		lit = value
		queue_redraw()
## Confetti falls (in these colors) while this is on.
var confetti_on: bool = false
var confetti_colors: Array[Color] = [Color.WHITE]

## Each piece: position, sideways drift, phase, color.
var _pieces: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 7


## One tick on: confetti falls (and new pieces start at the top of the light).
func tick() -> void:
	if confetti_on:
		for i in CONFETTI_PER_TICK:
			_pieces.append({
				"at": Vector2(spot.x + _rng.randf_range(-TOP_WIDTH, TOP_WIDTH) * 1.6, -4.0),
				"drift": _rng.randf_range(-0.3, 0.3),
				"phase": _rng.randf() * TAU,
				"color": confetti_colors[_rng.randi() % confetti_colors.size()],
			})
	for piece in _pieces:
		piece.phase += 0.15
		piece.at += Vector2(piece.drift + sin(piece.phase) * 0.4, CONFETTI_FALL)
	_pieces = _pieces.filter(func(piece: Dictionary) -> bool: return piece.at.y < spot.y + 8.0)
	queue_redraw()


func confetti_count() -> int:
	return _pieces.size()


func _draw() -> void:
	if lit:
		var half_bottom := POOL_SIZE.x / 2.0
		var cone := PackedVector2Array([
			Vector2(spot.x - TOP_WIDTH / 2.0, -8.0), Vector2(spot.x + TOP_WIDTH / 2.0, -8.0),
			Vector2(spot.x + half_bottom, spot.y), Vector2(spot.x - half_bottom, spot.y)])
		draw_polygon(cone, PackedColorArray([CONE_TOP, CONE_TOP, CONE_BOTTOM, CONE_BOTTOM]))
		draw_colored_polygon(_ellipse(spot, POOL_SIZE / 2.0), POOL)
		draw_colored_polygon(_ellipse(spot, POOL_SIZE / 3.0), POOL_CORE)
	for piece in _pieces:
		var flip := absf(sin(piece.phase as float))
		draw_rect(Rect2(piece.at, Vector2(CONFETTI_SIZE.x, CONFETTI_SIZE.y * flip + 0.5)),
				piece.color)


static func _ellipse(center: Vector2, radius: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 32:
		var angle := TAU * i / 32.0
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points
