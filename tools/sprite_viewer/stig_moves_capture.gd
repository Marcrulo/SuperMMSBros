extends SceneTree
## Real game frames of Stig's holy fire (Side+B) and angel form (Up+B), for the sprite viewer:
## one match per move, saving a crop every tick. Needs a window (not --headless). From the repo
## root:
##   godot --path super-mms-bros --resolution 1920x1080 -s res://../tools/sprite_viewer/stig_moves_capture.gd -- <out_dir>
## writes <out_dir>/holy_fire/fNNN.png and <out_dir>/angel/fNNN.png (tick NNN).
## Untyped on purpose: the game's classes need the Game autoload, which exists only at runtime.

const INPUT := "res://controllers/fighter_input.gd"
## Holy fire: a fixed crop in front of him (game px); the angel: a crop following him.
const FIRE_CENTER := Vector2(205, 160)
const FIRE_SIZE := Vector2(192, 96)
const FIRE_TICKS := 72
const ANGEL_SIZE := Vector2(144, 128)
const ANGEL_TICKS := 92


func _initialize() -> void:
	_run.call_deferred()


func _input(x := 0.0, up := false, down := false, held := false, pressed := false):
	var input = load(INPUT).new()
	input.move_x = x
	input.up_held = up
	input.down_held = down
	input.special_held = held
	input.special_pressed = pressed
	return input


## Side+B, K held 34 ticks: straight, then steered up, then let go.
func _fire_inputs() -> Array:
	var inputs := Array([], TYPE_OBJECT, &"RefCounted", load(INPUT))
	inputs.append(_input())
	inputs.append(_input(1.0, false, false, true, true))
	for i in 34:
		inputs.append(_input(0.0, i >= 18, false, true))
	return inputs


## Up+B, then up, right, down-left, and a hover.
func _angel_inputs() -> Array:
	var inputs := Array([], TYPE_OBJECT, &"RefCounted", load(INPUT))
	inputs.append(_input())
	inputs.append(_input(0.0, true, false, true, true))
	for i in 8:
		inputs.append(_input())
	for i in 60:
		if i < 18:
			inputs.append(_input(0.0, true))
		elif i < 34:
			inputs.append(_input(1.0))
		elif i < 48:
			inputs.append(_input(-1.0, false, true))
		else:
			inputs.append(_input())
	return inputs


func _capture(m, out: String, ticks: int, center_of: Callable, size: Vector2) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	for t in ticks + 1:
		await physics_frame
		m.step()
		if t == 0:
			continue
		await RenderingServer.frame_post_draw
		var img = root.get_texture().get_image()
		# Screen px per game px: the window's stretch times the camera's zoom.
		var px = float(img.get_width()) / 480.0
		var zoom = root.get_canvas_transform().get_scale().x
		var center = (root.get_canvas_transform() * center_of.call()) * px
		var crop_size: Vector2 = size * px * zoom
		var rect := Rect2i(Vector2i(center - crop_size / 2.0), Vector2i(crop_size))
		rect = rect.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop = img.get_region(rect)
		crop.resize(int(size.x), int(size.y), Image.INTERPOLATE_NEAREST)
		crop.save_png(out + "f%03d.png" % t)


func _match(game):
	game.character_id = "slot_07"
	game.p2_character_id = "slot_08"
	var m = load("res://match/match.tscn").instantiate()
	m.auto_step = false
	m.countdown_ticks = 0
	root.add_child(m)
	return m


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	var game = root.get_node("Game")
	var scripted = load("res://controllers/scripted_controller.gd")
	var m = _match(game)
	await physics_frame
	var stig = m.get_fighter(0)
	var foe = m.get_fighter(1)
	stig.spawn_at(Vector2(140, 192), 1)
	foe.spawn_at(Vector2(280, 192), -1)
	stig.invulnerable_frames = 0
	foe.invulnerable_frames = 0
	m.set_controller(0, scripted.new(_fire_inputs()))
	m.set_controller(1, scripted.new())
	await _capture(m, out + "holy_fire/", FIRE_TICKS, func(): return FIRE_CENTER, FIRE_SIZE)
	m.queue_free()
	await process_frame
	m = _match(game)
	await physics_frame
	stig = m.get_fighter(0)
	foe = m.get_fighter(1)
	stig.spawn_at(Vector2(200, 192), 1)
	foe.spawn_at(Vector2(360, 192), -1)
	stig.invulnerable_frames = 0
	foe.invulnerable_frames = 0
	m.set_controller(0, scripted.new(_angel_inputs()))
	m.set_controller(1, scripted.new())
	await _capture(m, out + "angel/", ANGEL_TICKS,
			func(): return stig.global_position + Vector2(0, -24), ANGEL_SIZE)
	quit()
