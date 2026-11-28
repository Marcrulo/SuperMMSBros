extends SceneTree
## Real game frames of Kim's tool normals, for the sprite viewer: the hammer (A), the axe (side A,
## on the ground and in the air) and the screwdriver (down A), a crop around Kim every tick. Needs
## a window (not --headless). From the repo root:
##   godot --path super-mms-bros --resolution 1920x1080 -s res://../tools/sprite_viewer/kim_tools_capture.gd -- <out_dir>
## writes <out_dir>/<move>/fNNN.png (tick NNN); then strip them:
##   python3 -I tools/sprite_viewer/kim_tools_strip.py <out_dir> <previews_dir>
## Untyped on purpose: the game's classes need the Game autoload, which exists only at runtime.

const INPUT := "res://controllers/fighter_input.gd"
const SIZE := Vector2(96, 64)
## Move, held direction, ticks, Kim's spawn height.
const MOVES := [["jab", 0, 15, 192.0], ["axe", 1, 31, 192.0], ["axe_air", 1, 31, 60.0],
		["screwdriver", 2, 18, 192.0]]


func _initialize() -> void:
	_run.call_deferred()


func _inputs(direction: int) -> Array:
	var inputs := Array([], TYPE_OBJECT, &"RefCounted", load(INPUT))
	inputs.append(load(INPUT).new())
	var attack = load(INPUT).new()
	attack.attack_pressed = true
	attack.move_x = 1.0 if direction == 1 else 0.0
	attack.down_held = direction == 2
	inputs.append(attack)
	return inputs


func _capture(m, kim, out: String, ticks: int) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	for t in ticks + 2:
		await physics_frame
		m.step()
		if t < 2:
			continue
		await RenderingServer.frame_post_draw
		var img = root.get_texture().get_image()
		# Screen px per game px: the window's stretch times the camera's zoom.
		var px = float(img.get_width()) / 480.0
		var zoom = root.get_canvas_transform().get_scale().x
		var center = (root.get_canvas_transform() * (kim.global_position + Vector2(8, -20))) * px
		var crop_size: Vector2 = SIZE * px * zoom
		var rect := Rect2i(Vector2i(center - crop_size / 2.0), Vector2i(crop_size))
		rect = rect.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop = img.get_region(rect)
		crop.resize(int(SIZE.x), int(SIZE.y), Image.INTERPOLATE_NEAREST)
		crop.save_png(out + "f%03d.png" % (t - 1))


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0].trim_suffix("/") + "/"
	var game = root.get_node("Game")
	game.character_id = "slot_09"
	game.p2_character_id = "slot_08"
	var scripted = load("res://controllers/scripted_controller.gd")
	for spec in MOVES:
		var m = load("res://match/match.tscn").instantiate()
		m.auto_step = false
		m.countdown_ticks = 0
		root.add_child(m)
		await physics_frame
		var kim = m.get_fighter(0)
		kim.spawn_at(Vector2(200, spec[3]), 1)
		m.get_fighter(1).spawn_at(Vector2(380, 192), -1)
		m.set_controller(0, scripted.new(_inputs(spec[1])))
		m.set_controller(1, scripted.new())
		await _capture(m, kim, out + spec[0] + "/", spec[2])
		m.queue_free()
		await process_frame
	quit()
