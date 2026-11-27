extends SceneTree
## Real game frames of Mette's flask jump (her up special) with each potion, for the sprite viewer:
## Casper stands next to her; saves a 112×176 game-px crop around where she took off every 2
## ticks. Needs a window (not --headless). Run from the repo root, once per potion (red, green,
## blue):
##   godot --path super-mms-bros --resolution 1920x1080 -s res://../tools/sprite_viewer/mette_jump_capture.gd -- <out_dir> red
## then strip them: python3 -I tools/sprite_viewer/mette_jump_strip.py <out_dir> <previews_dir> red
## Untyped on purpose: the game's classes need the Game autoload, which exists only at runtime.

const EVERY := 2
const AT := Vector2(116, 192)
const CROP := Vector2(112, 176)
## The crop's center, from where she took off.
const CROP_CENTER := Vector2(8, -62)
const POTIONS := {"red": [0, 76], "blue": [1, 116], "green": [2, 76]}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0].trim_suffix("/") + "/"
	var which: Array = POTIONS[args[1]]
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.character_id = "slot_10"
	game.p2_character_id = "slot_08"
	var input_script = load("res://controllers/fighter_input.gd")
	var scripted = load("res://controllers/scripted_controller.gd")
	var m = load("res://match/match.tscn").instantiate()
	m.auto_step = false
	m.countdown_ticks = 0
	root.add_child(m)
	await physics_frame
	var mette = m.get_fighter(0)
	mette.spawn_at(AT, 1)
	m.get_fighter(1).spawn_at(AT + Vector2(16, 0), -1)
	mette.invulnerable_frames = 0
	m.get_fighter(1).invulnerable_frames = 0
	var controller = scripted.new()
	for i in 6:
		controller._inputs.append(input_script.new())
	var special = input_script.new()
	special.special_pressed = true
	special.special_held = true
	special.up_held = true
	controller._inputs.append(special)
	m.set_controller(0, controller)
	m.set_controller(1, scripted.new())
	await physics_frame
	mette.ability(load("res://characters/mette/potion_ability.gd")).potion = which[0]
	for t in which[1]:
		await physics_frame
		m.step()
		if t % EVERY == 0:
			await RenderingServer.frame_post_draw
			var img = root.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			# Screen px per game px: the window's stretch times the camera's zoom.
			var px = float(img.get_width()) / 480.0
			var zoom = root.get_canvas_transform().get_scale().x
			var center = (mette.get_canvas_transform() * (AT + CROP_CENTER)) * px
			var size = CROP * px * zoom
			var rect = Rect2i(Vector2i(center - size / 2.0), Vector2i(size))
			var crop = Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8)
			crop.fill(Color(0.1, 0.1, 0.14))
			var inside = rect.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			crop.blit_rect(img, inside, inside.position - rect.position)
			crop.resize(int(CROP.x), int(CROP.y), Image.INTERPOLATE_NEAREST)
			crop.save_png(out + "f%03d.png" % t)
	quit()
