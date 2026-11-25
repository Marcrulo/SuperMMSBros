class_name KoBlast
extends Node2D
## The smash-style explosion where a KO'd fighter left the screen
## (docs/specs/match-and-stage.md#ko-blast): spiky rays, fireballs that cool into smoke,
## shockwaves, debris and a white flash, bursting back toward the stage. Presentation only:
## KoEffects creates it and ages it one frame per Match tick.

## How long it lasts, in ticks.
const FRAMES := 50
## How far inside the visible view it starts (px).
const EDGE_INSET := 4.0
const HOT := Color("#ffcd75")
const SMOKE := Color("#333c57")

## Rays: thin spikes fanned round the direction.
const RAYS := 16
const RAY_SPREAD_DEG := 75.0
const RAY_BASE := 26.0
const RAY_MIN := 110.0
const RAY_MAX := 340.0
const RAY_GROW_FRAMES := 4
const RAY_FRAMES := 30
const RAY_FLICKER := 0.15
const RAY_FLICKER_EVERY := 2
const RAY_CORE_WIDTH := 0.45
const RAY_CORE_LENGTH := 0.7

## Fireballs: puffs that grow, drift outward and cool from white to smoke.
const PUFFS := 14
const PUFF_SPREAD_DEG := 65.0
const PUFF_MAX_DISTANCE := 70.0
const PUFF_MAX_DELAY := 6
const PUFF_MIN_RADIUS := 22.0
const PUFF_MAX_RADIUS := 44.0
const PUFF_GROW_FRAMES := 5
const PUFF_DRIFT := 1.2
const PUFF_FRAMES := 40
## A puff's age at which it stops being white, yellow, light player color, player color (then smoke).
const PUFF_WHITE_UNTIL := 3
const PUFF_HOT_UNTIL := 7
const PUFF_LIGHT_UNTIL := 13
const PUFF_COLOR_UNTIL := 19

## Shockwaves: two rings, white then lightened player color.
const RING_FRAMES := 20
const RING_DELAY := 3
const RING_FROM := 10.0
const RING_TO := 150.0
const RING_WIDTH := 7.0

## Debris: sparks flying out and slowing down.
const SPARKS := 24
const SPARK_SPREAD_DEG := 70.0
const SPARK_MIN_SPEED := 4.0
const SPARK_MAX_SPEED := 10.0
const SPARK_DRAG := 0.9
const SPARK_FRAMES := 32
const SPARK_WIDTH := 4.0

## The flash: a white star round a white disc.
const FLASH_FRAMES := 5
const FLASH_POINTS := 14
const FLASH_FROM := 70.0
const FLASH_TO := 100.0
const FLASH_PEAK := 2

## The white-hot core at the origin, under the flash: radius, and how long it lasts.
const CORE_RADIUS := 40.0
const CORE_FRAMES := 12

var player_index := 0
var color := Color.WHITE
## Which way it bursts (unit vector).
var direction := Vector2.UP
## Ticks since the KO (0 on the KO tick).
var age := 0

var _generator := RandomNumberGenerator.new()
## Per ray: Vector2(angle in radians from the direction, full length).
var _rays: Array[Vector2] = []
## Per ray: this flicker's length factor.
var _flicker: Array[float] = []
## Per puff: [offset direction (Vector2), distance, radius, delay].
var _puffs: Array[Array] = []
var _sparks: Array[Vector2] = []
var _flash_turn := 0.0


## Where the blast starts: the fighter's center pulled EDGE_INSET inside the visible `view`.
static func origin_for(center: Vector2, view: Rect2) -> Vector2:
	var inner := view.grow(-EDGE_INSET)
	return center.clamp(inner.position, inner.end)


## Which way it bursts from `origin`: toward the stage focus (up if it's right on it).
static func direction_for(origin: Vector2) -> Vector2:
	var toward := MatchCamera.STAGE_FOCUS - origin
	return toward.normalized() if toward.length() > 0.001 else Vector2.UP


## The debris' starting velocities (px per tick), fanned round `around`, from its own generator
## (never the Match's RNG).
static func spark_velocities(seed_value: int, around: Vector2) -> Array[Vector2]:
	var generator := RandomNumberGenerator.new()
	generator.seed = seed_value
	var velocities: Array[Vector2] = []
	for i in SPARKS:
		var angle := deg_to_rad(generator.randf_range(-SPARK_SPREAD_DEG, SPARK_SPREAD_DEG))
		var speed := generator.randf_range(SPARK_MIN_SPEED, SPARK_MAX_SPEED)
		velocities.append(around.rotated(angle) * speed)
	return velocities


func setup(index: int, player_color: Color, origin: Vector2, seed_value: int) -> void:
	player_index = index
	color = player_color
	position = origin
	direction = direction_for(origin)
	_sparks = spark_velocities(seed_value, direction)
	_generator.seed = seed_value + 1
	_rays.clear()
	for i in RAYS:
		var share := (i + 0.5) / RAYS * 2.0 - 1.0
		var angle := deg_to_rad(share * RAY_SPREAD_DEG + _generator.randf_range(-3.0, 3.0))
		# The long ones near the middle, shorter toward the sides.
		var reach := lerpf(RAY_MIN, RAY_MAX, cos(share * PI / 2.0) * _generator.randf_range(0.55, 1.0))
		_rays.append(Vector2(angle, reach))
	_puffs.clear()
	for i in PUFFS:
		var angle := deg_to_rad(_generator.randf_range(-PUFF_SPREAD_DEG, PUFF_SPREAD_DEG))
		_puffs.append([direction.rotated(angle), _generator.randf_range(0.0, PUFF_MAX_DISTANCE),
				_generator.randf_range(PUFF_MIN_RADIUS, PUFF_MAX_RADIUS),
				_generator.randi_range(0, PUFF_MAX_DELAY)])
	_flash_turn = _generator.randf() * TAU
	_roll_flicker()
	queue_redraw()


## One tick older.
func advance() -> void:
	age += 1
	if age % RAY_FLICKER_EVERY == 0:
		_roll_flicker()
	queue_redraw()


func is_finished() -> bool:
	return age >= FRAMES


func _roll_flicker() -> void:
	_flicker.clear()
	for i in RAYS:
		_flicker.append(_generator.randf_range(1.0 - RAY_FLICKER, 1.0 + RAY_FLICKER))


func _draw() -> void:
	_draw_rays()
	_draw_rings()
	_draw_puffs()
	_draw_core()
	_draw_sparks()
	_draw_flash()


func _draw_rays() -> void:
	if age >= RAY_FRAMES:
		return
	var grow := minf(1.0, float(age + 1) / RAY_GROW_FRAMES)
	var fade := clampf(float(age - RAY_GROW_FRAMES) / (RAY_FRAMES - RAY_GROW_FRAMES), 0.0, 1.0)
	var length_scale := grow * (1.0 - fade * fade)
	var width_scale := 1.0 - fade
	for i in _rays.size():
		var along := direction.rotated(_rays[i].x)
		var length := _rays[i].y * _flicker[i] * length_scale
		var half := RAY_BASE * width_scale / 2.0
		_draw_spike(along, length, half, color)
		_draw_spike(along, length * RAY_CORE_LENGTH, half * RAY_CORE_WIDTH, Color.WHITE)


func _draw_spike(along: Vector2, length: float, half_width: float, spike_color: Color) -> void:
	if length <= 0.5 or half_width <= 0.1:
		return
	var across := along.orthogonal() * half_width
	draw_colored_polygon(PackedVector2Array([across, along * length, -across]), spike_color)


func _draw_rings() -> void:
	for ring in 2:
		var ring_age := age - ring * RING_DELAY
		if ring_age < 0 or ring_age >= RING_FRAMES:
			continue
		var t := float(ring_age) / RING_FRAMES
		var ring_color := Color.WHITE if ring == 0 else color.lightened(0.5)
		ring_color.a = 1.0 - t
		draw_arc(Vector2.ZERO, lerpf(RING_FROM, RING_TO, sqrt(t)), 0.0, TAU, 48, ring_color,
				RING_WIDTH * (1.0 - t * 0.5), false)


## Smoke first, the hot ones on top.
func _draw_puffs() -> void:
	for smoke_pass in [true, false]:
		for puff in _puffs:
			var puff_age: int = age - int(puff[3])
			if puff_age < 0 or puff_age >= PUFF_FRAMES:
				continue
			if (puff_age >= PUFF_COLOR_UNTIL) != smoke_pass:
				continue
			var full_radius: float = puff[2]
			var radius := full_radius * minf(1.0, float(puff_age + 1) / PUFF_GROW_FRAMES)
			var puff_color := _puff_color(puff_age)
			if smoke_pass:
				var cooled := float(puff_age - PUFF_COLOR_UNTIL) / (PUFF_FRAMES - PUFF_COLOR_UNTIL)
				radius *= 1.0 - cooled * 0.5
				puff_color.a = 1.0 - cooled
			var at: Vector2 = puff[0] * (float(puff[1]) + puff_age * PUFF_DRIFT)
			draw_circle(at, radius, puff_color, true, -1.0, false)


func _puff_color(puff_age: int) -> Color:
	if puff_age < PUFF_WHITE_UNTIL:
		return Color.WHITE
	if puff_age < PUFF_HOT_UNTIL:
		return HOT
	if puff_age < PUFF_LIGHT_UNTIL:
		return color.lightened(0.3)
	if puff_age < PUFF_COLOR_UNTIL:
		return color
	return SMOKE


func _draw_sparks() -> void:
	if age >= SPARK_FRAMES:
		return
	# Distance after n ticks of slowing down: v · (1 − dragⁿ) / (1 − drag).
	var travelled := (1.0 - pow(SPARK_DRAG, age + 1)) / (1.0 - SPARK_DRAG)
	var before := (1.0 - pow(SPARK_DRAG, maxi(age - 1, 0))) / (1.0 - SPARK_DRAG)
	for i in _sparks.size():
		var spark_color := Color.WHITE if i % 2 == 0 else color.lightened(0.6)
		draw_line(_sparks[i] * before, _sparks[i] * travelled, spark_color, SPARK_WIDTH, false)


func _draw_flash() -> void:
	if age >= FLASH_FRAMES:
		return
	var outer: float
	if age <= FLASH_PEAK:
		outer = lerpf(FLASH_FROM, FLASH_TO, float(age) / FLASH_PEAK)
	else:
		outer = FLASH_TO * (1.0 - float(age - FLASH_PEAK) / (FLASH_FRAMES - FLASH_PEAK))
	var star := PackedVector2Array()
	for i in FLASH_POINTS * 2:
		var radius := outer if i % 2 == 0 else outer * 0.5
		star.append(Vector2.from_angle(_flash_turn + i * PI / FLASH_POINTS) * radius)
	draw_colored_polygon(star, Color.WHITE)
	draw_circle(Vector2.ZERO, outer * 0.55, Color.WHITE, true, -1.0, false)


## A white blob over the fireballs' middle, then hot yellow, shrinking away.
func _draw_core() -> void:
	if age >= CORE_FRAMES:
		return
	var t := float(age) / CORE_FRAMES
	var core_color := Color.WHITE if t < 0.5 else HOT
	draw_circle(direction * CORE_RADIUS * 0.4, CORE_RADIUS * (1.0 - t * t), core_color, true, -1.0,
			false)
