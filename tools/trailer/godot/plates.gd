extends SceneTree
## Renders every stage, empty, as two 1920x1080 PNGs for the trailer:
##   <id>_back.png  - backdrop + the platforms' back parts (what fighters stand in front of)
##   <id>_front.png - only the main platform's front lip, on transparent (drawn over fighters)
## The game world is 480x270; here it is drawn 4x, so world (x, y) is pixel (4x, 4y).
## Run (needs a window, not --headless):
##   godot --path super-mms-bros -s <abs path>/plates.gd -- --out=<dir>

const SCALE := 4.0
const STAGES := ["mms", "fc", "slot_sunset", "cafe_station", "lindevej", "cafe_slotsbio"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var vp := SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_transform = Transform2D(0.0, Vector2(SCALE, SCALE), 0.0, Vector2.ZERO)
	root.add_child(vp)
	for id: String in STAGES:
		var stage := (load("res://stage/battlefield.tscn") as PackedScene).instantiate() as Stage
		vp.add_child(stage)
		stage.apply(load("res://stage/stages/%s.tres" % id) as StageData)
		(stage.get_node("BackgroundLayer") as CanvasLayer).scale = Vector2(SCALE, SCALE)
		for pass_name: String in ["back", "front"]:
			var front := pass_name == "front"
			(stage.get_node("BackgroundLayer") as CanvasLayer).visible = not front
			(stage.get_node("PlatformLook") as Node2D).visible = not front
			(stage.get_node("PlatformFront") as Node2D).visible = front
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/%s_%s.png" % [out, id, pass_name]
			vp.get_texture().get_image().save_png(path)
			print("wrote ", path)
		stage.queue_free()
		await process_frame
	quit()
