class_name MoustacheAbility
extends VineAbility
## Henrik's moustache lasso (docs/specs/characters/henrik.md#henrik--guitar): the vine ability
## (Sjippepigen's lasso: pull, reel, miss) drawn as two hairy strands from his moustache's corners
## that twist round each other out to the vine's end.

## The strands' points are this far apart (px) along them.
const STEP := 2.0


func _look() -> MoustacheData:
	return data as MoustacheData


## Strand `i`'s start (relative to the feet, mirrored to his facing).
func _start(i: int) -> Vector2:
	var start := _look().strand_starts[i]
	return Vector2(start.x * fighter.facing, start.y)


## Where both strands end (relative to the feet): where a vine from his moustache's middle would.
func strand_tip() -> Vector2:
	return rope_end((_start(0) + _start(1)) / 2.0)


## Strand `i`'s point `distance` px along it from `start` toward `tip`: pushed sideways by the
## twist (the two strands in opposite phase), fading to nothing at both ends.
func _point(i: int, start: Vector2, tip: Vector2, distance: float) -> Vector2:
	var look := _look()
	var length := start.distance_to(tip)
	var t := distance / length if length > 0.0 else 1.0
	var across := (tip - start).normalized().orthogonal()
	var push := look.wave_amplitude * sin(TAU * distance / look.wave_length + PI * i) * sin(PI * t)
	return start.lerp(tip, t) + across * push


## The two strands as lines of points (relative to the feet), or none while the vine isn't out.
func strands() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	if not is_out():
		return result
	var tip := strand_tip()
	for i in 2:
		var start := _start(i)
		var length := start.distance_to(tip)
		var count := maxi(1, ceili(length / STEP))
		var points := PackedVector2Array()
		for k in count + 1:
			points.append(_point(i, start, tip, length * k / count))
		result.append(points)
	return result


## The hair tufts as [from, to] pairs (relative to the feet): every `hair_every` px along each
## strand, from its edge out to alternating sides, slanted back toward his face.
func hairs() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	if not is_out():
		return result
	var look := _look()
	var tip := strand_tip()
	for i in 2:
		var start := _start(i)
		var length := start.distance_to(tip)
		if length <= 0.0:
			continue
		var along := (tip - start) / length
		var distance := look.hair_every
		var side := 1.0 if i == 0 else -1.0
		while distance < length - 1.0:
			var out := along.orthogonal() * side
			var root := _point(i, start, tip, distance) + out
			var hair := (out - along * 0.7).normalized() * look.hair_length
			result.append(PackedVector2Array([root, root + hair]))
			distance += look.hair_every
			side = -side
	return result


func draw(visuals: FighterVisuals, _animation: String, _frame: int) -> void:
	var lines := strands()
	if lines.is_empty():
		return
	var look := _look()
	for points in lines:
		visuals.draw_polyline(points, VINE_DARK, look.outline_width)
	for points in lines:
		visuals.draw_polyline(points, look.hair, look.strand_width)
	for tuft in hairs():
		visuals.draw_line(tuft[0], tuft[1], look.hair_light, 1.0)
