class_name MatchCamera
extends Camera2D
## A smash-style camera (docs/specs/match-and-stage.md#camera): frames every fighter plus the
## middle of the stage, zooming out when they spread apart and in when they're close, and glides
## there smoothly; it never looks beyond the stage's camera bounds. Presentation only: it reads positions and never changes gameplay.

## The middle of the stage always counts as a point to keep in view.
const STAGE_FOCUS := Vector2(240, 160)
## Empty space kept around the framed points: sideways, and above/below.
const MARGIN := Vector2(120, 80)
## The view's size at zoom 1.
const VIEW := Vector2(480, 270)
const MIN_ZOOM := 0.77
const MAX_ZOOM := 1.4
## How quickly the camera catches up (higher = snappier).
const FOLLOW_SPEED := 4.0
## The countdown's close-ups on P1 ("3") and P2 ("2"), gliding this much faster
## (docs/specs/match-and-stage.md#countdown).
const CLOSE_ZOOM := 2.0
const COUNTDOWN_SPEED_SCALE := 2.0
## The shake on a KO (docs/specs/match-and-stage.md#ko-blast): ticks, and px at the start.
const SHAKE_FRAMES := 24
const SHAKE_STRENGTH := 8.0

## The first frame jumps straight to the framing; after that the camera glides. (In _ready() the
## fighters aren't at their spawn points yet: the Match places them after.)
var _placed := false
## Ticks of shake left (0 = still).
var _shake_left := 0


## Where the camera should look and how far it should zoom to frame `points` (and the stage
## focus), without showing anything outside `bounds` (the stage's camera bounds). A point beyond
## the bounds counts as if on their edge, so it neither drags the view nor zooms it out.
static func target_framing(points: Array[Vector2], bounds: Rect2) -> Dictionary:
	var box := Rect2(STAGE_FOCUS, Vector2.ZERO)
	for point in points:
		box = box.expand(point.clamp(bounds.position, bounds.end))
	box = box.grow_individual(MARGIN.x, MARGIN.y, MARGIN.x, MARGIN.y).intersection(bounds)
	# Never so far out that the view is bigger than the bounds.
	var min_zoom := maxf(MIN_ZOOM, maxf(VIEW.x / bounds.size.x, VIEW.y / bounds.size.y))
	var zoom_level := clampf(minf(VIEW.x / box.size.x, VIEW.y / box.size.y), min_zoom, MAX_ZOOM)
	var half_view := VIEW / zoom_level / 2.0
	var center := box.get_center()
	center.x = clampf(center.x, bounds.position.x + half_view.x, bounds.end.x - half_view.x)
	center.y = clampf(center.y, bounds.position.y + half_view.y, bounds.end.y - half_view.y)
	return {"position": center, "zoom": zoom_level}


## Close on `point` at CLOSE_ZOOM, kept inside `bounds`.
static func close_framing(point: Vector2, bounds: Rect2) -> Dictionary:
	var half_view := VIEW / CLOSE_ZOOM / 2.0
	var center := Vector2(clampf(point.x, bounds.position.x + half_view.x, bounds.end.x - half_view.x),
			clampf(point.y, bounds.position.y + half_view.y, bounds.end.y - half_view.y))
	return {"position": center, "zoom": CLOSE_ZOOM}


## What the camera aims for now: P1 close at "3", P2 close at "2", else the normal framing.
static func target_for(match_node: Match) -> Dictionary:
	var stage := match_node.get_node("Stage") as Stage
	var value := match_node.countdown_value()
	if value >= 2:
		var focus := match_node.get_fighter(0 if value == 3 else 1)
		return close_framing(focus.get_center(), stage.camera_bounds)
	var points: Array[Vector2] = []
	for fighter: Fighter in match_node.get_node("Fighters").get_children():
		if fighter.state != Fighter.State.KO:
			points.append(fighter.get_center())
	return target_framing(points, stage.camera_bounds)


func _process(delta: float) -> void:
	var match_node := get_parent() as Match
	if match_node == null:
		return
	var target := target_for(match_node)
	var speed := FOLLOW_SPEED
	if match_node.phase == Match.Phase.COUNTDOWN:
		speed *= COUNTDOWN_SPEED_SCALE
	var weight := 1.0 - exp(-speed * delta) if _placed else 1.0
	_placed = true
	position = position.lerp(target.position, weight)
	var target_zoom: float = target.zoom
	zoom = zoom.lerp(Vector2(target_zoom, target_zoom), weight)


## What the camera shows right now, in world pixels (without the shake).
func visible_rect() -> Rect2:
	var view_size := VIEW / zoom
	return Rect2(position - view_size / 2.0, view_size)


## Starts shaking (a KO): SHAKE_FRAMES ticks, fading out. Only `offset` moves.
func shake() -> void:
	_shake_left = SHAKE_FRAMES
	_apply_shake()


## One tick of shake used up (called once per Match tick).
func step_shake() -> void:
	if _shake_left > 0:
		_shake_left -= 1
		_apply_shake()


## A fixed jitter (no randomness), weaker as it runs out; zero when done.
func _apply_shake() -> void:
	var strength := SHAKE_STRENGTH * _shake_left / SHAKE_FRAMES
	var x := strength if _shake_left % 2 == 0 else -strength
	var y := strength * 0.6 if (_shake_left / 2) % 2 == 0 else -strength * 0.6
	offset = Vector2(x, y)
