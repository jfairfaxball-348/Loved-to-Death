extends Node3D
## Lines characters and parts up in front of the real game camera and saves pictures for the art review.
##   godot --path . res://tests/art.tscn -- --set=bodies|close|parts|mixes|far --out=folder [--jpg]

var args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	RenderingServer.global_shader_parameter_set("cut_focus", Vector4.ZERO)
	_stage()
	await call(args.get("set", "bodies"))
	get_tree().quit()


func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.02, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.38, 0.55)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.66, 0.76, 1.0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-52, -20, 0)
	add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 5.0
	lamp.omni_range = 14.0
	lamp.position = Vector3(4, 4, 5)
	add_child(lamp)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.085, 0.055, 0.085)
	floor_.material_override = fm
	add_child(floor_)


func camera(target: Vector3, dist: float, yaw := 45.0, pitch := 50.0, fov := 30.0) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	add_child(c)
	var dir := Vector3(sin(deg_to_rad(yaw)) * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch)), cos(deg_to_rad(yaw)) * cos(deg_to_rad(pitch)))
	c.look_at_from_position(target + dir * dist, target)
	c.make_current()
	return c


func save(file: String, frames := 4) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var out: String = args.get("out", "res://shots")
	var img := get_viewport().get_texture().get_image()
	if args.has("jpg"):
		img.save_jpg("%s/%s.jpg" % [out, file], 0.9)
	else:
		img.save_png("%s/%s.png" % [out, file])
	print("SHOT ", file, " ", img.get_size())


func spot(i: int, n: int, gap: float) -> Vector3:
	# Along the screen's horizontal, which is +X-Z from this camera.
	return Vector3(1, 0, -1).normalized() * (i - (n - 1) / 2.0) * gap


func bodies() -> void:
	var list: Array = [[&"scrap", 1.0], [&"rabbit", 0.78], [&"bear", 1.45], [&"elephant", 1.2], [&"fox", 2.0]]
	var x := -8.2
	var gaps := [1.5, 1.2, 1.7, 1.6, 2.4]
	var rigs: Array[PlushRig] = []
	for i in list.size():
		var r := PlushRig.make(list[i][0], {arm_l = &"scrap_stump"} if i == 0 else {})
		r.scale = Vector3.ONE * float(list[i][1])
		x += gaps[i]
		r.position = Vector3(1, 0, -1).normalized() * x
		x += gaps[i]
		r.rotation_degrees.y = 45.0
		add_child(r)
		rigs.append(r)
	var c := camera(Vector3(0, 0.9, 0), 19.0)
	await save("bodies_front", 8)
	for r in rigs:
		r.rotation_degrees.y = 45.0 + 180.0
	await save("bodies_back")
	for r in rigs:
		r.rotation_degrees.y = 45.0 + 60.0
	c.queue_free()
	camera(Vector3(0, 0.9, 0), 17.0, 45.0, 18.0)
	await save("bodies_side")


func close() -> void:
	for id: StringName in [&"scrap", &"rabbit", &"bear", &"elephant", &"fox"]:
		var r := PlushRig.make(id, {arm_l = &"scrap_stump"} if id == &"scrap" else {})
		r.rotation_degrees.y = 45.0
		add_child(r)
		var c := camera(Vector3(0, 0.75, 0), 5.6, 45.0, 50.0)
		await save("close_%s" % id, 6)
		c.queue_free()
		r.queue_free()
		await get_tree().process_frame


## Every part by itself, a row for each slot, from the game's camera angle.
func parts() -> void:
	var rows := [["scrap_head", "rabbit_head", "bear_head", "elephant_head", "fox_head"], ["scrap_arm", "scrap_stump", "rabbit_arm", "bear_arm", "elephant_arm", "fox_arm"], ["scrap_legs", "rabbit_legs", "bear_legs", "elephant_legs", "fox_legs"]]
	for i in rows.size():
		var held: Array[Node3D] = []
		for j in rows[i].size():
			var m := Mats.model(StringName(rows[i][j]))
			for x in Mats.meshes_in(m):
				x.material_override = Mats.plush
			m.position = spot(j, rows[i].size(), [1.5, 0.98, 1.2][i]) + Vector3(0, [0.45, 0.75, 0.65][i], 0)
			m.rotation_degrees.y = 45.0
			add_child(m)
			held.append(m)
		var c := camera(Vector3(0, 0.6, 0), [8.6, 6.2, 6.4][i])
		await save("parts_%s" % ["heads", "arms", "legs"][i], 6)
		c.queue_free()
		for m in held:
			m.queue_free()
		await get_tree().process_frame


## Anything fits anywhere: Scrap in other toys' parts.
func mixes() -> void:
	var looks := [
		{&"head": &"rabbit_head", &"arm_l": &"bear_arm", &"arm_r": &"elephant_arm", &"legs": &"bear_legs"},
		{&"head": &"bear_head", &"arm_l": &"rabbit_arm", &"arm_r": &"rabbit_arm", &"legs": &"elephant_legs"},
		{&"head": &"elephant_head", &"arm_l": &"elephant_arm", &"arm_r": &"fox_arm", &"legs": &"rabbit_legs"},
		{&"arm_l": &"scrap_stump", &"arm_r": &"bear_arm"},
	]
	for i in looks.size():
		var r := PlushRig.make(&"scrap", looks[i])
		r.position = spot(i, looks.size(), 1.9)
		r.rotation_degrees.y = 45.0
		add_child(r)
	camera(Vector3(0, 0.75, 0), 9.0)
	await save("mixes", 8)


## The size they really are on screen: can you tell them apart?
func far() -> void:
	var list: Array = [[&"scrap", 1.0], [&"rabbit", 0.78], [&"bear", 1.42], [&"elephant", 1.18], [&"fox", 2.0]]
	for i in list.size():
		var r := PlushRig.make(list[i][0], {arm_l = &"scrap_stump"} if i == 0 else {})
		r.scale = Vector3.ONE * float(list[i][1])
		r.position = spot(i, list.size(), 3.0)
		r.rotation_degrees.y = 45.0 + [20.0, -30.0, 40.0, -20.0, 10.0][i]
		add_child(r)
	camera(Vector3(0, 0.6, 0), 18.5)
	await save("far", 8)
