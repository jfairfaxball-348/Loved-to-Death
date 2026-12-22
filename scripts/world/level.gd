class_name Level
extends Node3D
## Builds the cathedral from its kit and keeps track of where Scrap is in it.

const BOX := 0
const SEWING := 3
const POOL_ROOM := 4

var nav := Nav.new()
var trail := FluffTrail.new()
var boss_trail := FluffTrail.new()
var fluff := FluffField.new()
var rooms: Array[Room] = []
var here := -1
var checkpoint := BOX
var env := Environment.new()

var _moon := DirectionalLight3D.new()
var _floors: Array[Rect2] = []
var _circles: Array[Vector3] = []
var _boxes: Array[Rect2] = []
var _batches: Array[Dictionary] = []
var _hooks: Array[Dictionary] = []
var _fires: Array[FirePatch] = []
var _mood: Tween


func _ready() -> void:
	Game.level = self
	_sky()
	for n: Node in [trail, boss_trail, fluff]:
		add_child(n)
	boss_trail.life = 14.0
	for i in LevelData.ROOMS.size():
		_raise(i)
	for i in LevelData.ROOMS.size() - 1:
		_corridor(i)
	_furnish_box()
	_furnish_nave()
	_furnish_chapel()
	_furnish_sewing()
	_furnish_font()
	_furnish_altar()
	_flush()
	nav.carve(Rect2(-68, -104, 82, 112), _floors, _circles, _boxes)
	for r in rooms:
		for b: Array in r.data.get("hooks", []):
			_hooks.append({id = b[0], at = Vector3(b[1], 0, b[2]), part = null, wait = 0.0})
	_show_near(0)


# ------------------------------------------------------------- light and air

func _sky() -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.018, 0.012, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.5
	env.tonemap_exposure = 1.12
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_density = 0.010
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.10
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_moon.light_color = Color(0.60, 0.72, 1.0)
	_moon.shadow_enabled = true
	_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_moon.directional_shadow_max_distance = 44.0
	_moon.shadow_blur = 1.4
	_moon.light_angular_distance = 0.0
	_moon.rotation_degrees = Vector3(-50, -118, 0)
	add_child(_moon)
	var attic := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	attic.mesh = pm
	attic.material_override = Mats.shader("boards", {"noise_tex": Mats.noise})
	attic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attic.position = Vector3(-26, -0.05, -48)
	add_child(attic)


func _set_mood(i: int, seconds: float) -> void:
	var m: Dictionary = LevelData.ROOMS[i].mood
	if _mood:
		_mood.kill()
	_mood = create_tween().set_parallel()
	_mood.tween_property(env, "ambient_light_color", m.ambient, seconds)
	_mood.tween_property(env, "ambient_light_energy", m.level, seconds)
	_mood.tween_property(env, "fog_light_color", m.fog, seconds)
	_mood.tween_property(_moon, "light_energy", m.moon, seconds)


# ------------------------------------------------------------- building

func put(room: int, id: String, at: Vector3, yaw := 0.0, scale_ := Vector3.ONE, cut := false, tint := Color.WHITE) -> void:
	var key := id + ("|cut" if cut else "")
	var b := _batches[room]
	if not b.has(key):
		b[key] = {id = id, cut = cut, xf = [], tint = []}
	b[key].xf.append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled_local(scale_), at))
	b[key].tint.append(tint)


func _flush() -> void:
	for i in rooms.size():
		for key: String in _batches[i]:
			var b: Dictionary = _batches[i][key]
			var n := MultiMeshInstance3D.new()
			n.name = key.replace("|", "_")
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = Mats.mesh(b.id)
			mm.instance_count = b.xf.size()
			for k in b.xf.size():
				mm.set_instance_transform(k, b.xf[k])
				mm.set_instance_color(k, b.tint[k])
			n.multimesh = mm
			var id: String = b.id
			if id.ends_with("glass"):
				n.material_override = _glass()
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				n.material_override = Mats.world_cut if b.cut else Mats.world
			if id.begins_with("kit_floor") or id in ["kit_rug", "kit_tape", "kit_stencil_keys", "kit_stencil_arrow", "kit_button", "kit_low"]:
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rooms[i].add_child(n)


var _glass_mat: ShaderMaterial


func _glass() -> ShaderMaterial:
	if _glass_mat == null:
		_glass_mat = Mats.shader("glass", {"noise_tex": Mats.noise})
	return _glass_mat


## Something solid. Give a radius, or a box size in X and Z.
func solid(at: Vector3, radius: float, box := Vector2.ZERO, tall := 3.0, on_nav := true) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	if box == Vector2.ZERO:
		var c := CylinderShape3D.new()
		c.radius = radius
		c.height = tall
		shape.shape = c
		if on_nav:
			_circles.append(Vector3(at.x, at.z, radius))
	else:
		var b := BoxShape3D.new()
		b.size = Vector3(box.x, tall, box.y)
		shape.shape = b
		if on_nav:
			_boxes.append(Rect2(at.x - box.x / 2, at.z - box.y / 2, box.x, box.y))
	shape.position.y = tall / 2.0
	body.add_child(shape)
	add_child(body)
	body.position = at


func _raise(i: int) -> void:
	var d: Dictionary = LevelData.ROOMS[i]
	var room := Room.new()
	room.name = String(d.id)
	room.index = i
	room.data = d
	room.rect = d.rect
	add_child(room)
	rooms.append(room)
	_batches.append({})
	var r: Rect2 = d.rect
	_floors.append(r.grow(-0.55))
	var card := i == BOX
	for x in int(r.size.x / 4):
		for z in int(r.size.y / 4):
			var shade := 0.90 + 0.16 * fmod(x * 0.618 + z * 0.381, 1.0)
			put(i, d.floor, Vector3(r.position.x + 2 + x * 4, 0, r.position.y + 2 + z * 4), 90.0 * ((x * 3 + z * 5) % 4) if not card else 0.0, Vector3.ONE, false, Color(shade, shade, shade))
	for side: String in ["n", "w", "s", "e"]:
		_wall(i, room, side)
	for l: Array in d.lamps:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		if l[4]:
			room.shadowed.append(o)
		o.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
		o.shadow_blur = 1.6
		o.light_specular = 0.3
		room.add_child(o)
	var k := 0
	for c: Vector2 in d.get("candles", []):
		var candle := Candle.new()
		room.add_child(candle)
		candle.position = Vector3(c.x, 0, c.y)
		candle.setup()
		if k in d.get("shadowed", []):
			room.shadowed.append(candle.lamp)
		room.candles.append(candle)
		_circles.append(Vector3(c.x, c.y, 0.15))
		k += 1


func _wall(i: int, room: Room, side: String) -> void:
	var d: Dictionary = room.data
	var r := room.rect
	var tall := side in ["n", "w"]
	var along_x := side in ["n", "s"]
	var n := int((r.size.x if along_x else r.size.y) / 4)
	var line: float = {"n": r.position.y, "s": r.end.y, "w": r.position.x, "e": r.end.x}[side]
	var gate := INF
	for g: String in ["enter", "exit"]:
		if d.has(g) and d[g].side == side:
			gate = d[g].at
	for k in n:
		var c: float = (r.position.x if along_x else r.position.y) + 2 + k * 4
		var at := Vector3(c, 0, line) if along_x else Vector3(line, 0, c)
		var yaw := 0.0 if along_x else 90.0
		var is_gate := absf(c - gate) < 0.1
		if i == BOX:
			if tall:
				put(i, "kit_box_torn" if is_gate else "kit_box_wall", at, yaw, Vector3.ONE, true)
				if not is_gate:
					put(i, "kit_flap", at + Vector3(0, 3.4, 0), yaw, Vector3.ONE, true)
			else:
				put(i, "kit_box_low", at, yaw + 180.0)
			continue
		if not tall:
			if not is_gate:
				put(i, "kit_low", at, yaw)
			continue
		var tint := Color.WHITE
		var rose: bool = d.has("boss") and side == "n" and absf(c + 48) < 5.0
		if is_gate:
			put(i, "kit_wall_arch", at, yaw, Vector3.ONE, true, tint)
		elif k % 2 == (1 if n % 2 else 0) and i != SEWING and not rose:
			put(i, "kit_wall_window", at, yaw, Vector3.ONE, true, tint)
			put(i, "kit_glass", at, yaw)
			_moonbeam(room, at, yaw)
		else:
			put(i, "kit_wall", at, yaw, Vector3.ONE, true, tint)
	# Solid walls either side of the gate.
	var a: float = (r.position.x if along_x else r.position.y) - 1.0
	var b: float = (r.end.x if along_x else r.end.y) + 1.0
	var spans: Array = [[a, b]] if gate == INF else [[a, gate - 1.62], [gate + 1.62, b]]
	var off := -0.35 if side in ["n", "w"] else 0.35
	for s: Array in spans:
		var mid: float = (s[0] + s[1]) / 2.0
		var length: float = s[1] - s[0]
		if along_x:
			solid(Vector3(mid, 0, line + off), 0, Vector2(length, 1.1), 4.0, false)
		else:
			solid(Vector3(line + off, 0, mid), 0, Vector2(1.1, length), 4.0, false)
	if gate != INF:
		var door := LaceDoor.new()
		room.add_child(door)
		door.position = Vector3(gate, 0, line) if along_x else Vector3(line, 0, gate)
		door.rotation_degrees.y = 0.0 if along_x else 90.0
		door.setup(not tall, Rect2(gate - 1.45, line - 0.5, 2.9, 1.0) if along_x else Rect2(line - 0.5, gate - 1.45, 1.0, 2.9))
		if d.has("exit") and d.exit.side == side:
			room.exit = door
		else:
			room.entry = door


func _corridor(i: int) -> void:
	var a: Dictionary = LevelData.ROOMS[i]
	var b: Dictionary = LevelData.ROOMS[i + 1]
	var along_z: bool = a.exit.side == "n"
	var from: float = a.rect.position.y if along_z else a.rect.position.x
	var to: float = b.rect.end.y if along_z else b.rect.end.x
	var c: float = a.exit.at
	var mid := (from + to) / 2.0
	var at := Vector3(c, 0, mid) if along_z else Vector3(mid, 0, c)
	put(i + 1, "kit_floor" if i > 0 else "kit_floor_card", at)
	if i > 0:
		put(i + 1, "kit_rug", at, 0.0 if along_z else 90.0)
	for s: float in [-2.0, 2.0]:
		put(i + 1, "kit_low", at + (Vector3(s, 0, 0) if along_z else Vector3(0, 0, s)), 90.0 if along_z else 0.0)
		solid(at + (Vector3(s, 0, 0) if along_z else Vector3(0, 0, s)), 0, Vector2(0.7, 4.0) if along_z else Vector2(4.0, 0.7), 3.0, false)
	_floors.append(Rect2(c - 1.45, to - 1.2, 2.9, from - to + 2.4) if along_z else Rect2(to - 1.2, c - 1.45, from - to + 2.4, 2.9))


## Cold light from a high window: a shaft in the air and its shape on the floor.
func _moonbeam(room: Room, at: Vector3, yaw: float) -> void:
	var beam := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := [Vector3(-0.7, 5.2, 0.1), Vector3(0.7, 5.2, 0.1), Vector3(0.0, 5.6, 0.1), Vector3(0.0, 2.2, 0.1)]
	var fall := Vector3(0.9, -5.0, 4.6)
	for pair: Array in [[top[0], top[1]], [top[3], top[2]], [top[0] + Vector3(0, -2.4, 0), top[1] + Vector3(0, -2.4, 0)]]:
		var p: Array[Vector3] = [pair[0], pair[1], pair[1] + fall * (pair[1].y / 5.0), pair[0] + fall * (pair[0].y / 5.0)]
		var uv: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for q: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[q])
			st.add_vertex(p[q])
	beam.mesh = st.commit()
	if _beam_mat == null:
		_beam_mat = Mats.shader("beam", {"noise_tex": Mats.noise})
	beam.material_override = _beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = at
	beam.rotation_degrees.y = yaw
	room.add_child(beam)
	var pool := Decal.new()
	pool.texture_emission = load("res://assets/textures/window_light.png")
	pool.texture_albedo = load("res://assets/textures/window_light.png")
	pool.albedo_mix = 0.0
	pool.emission_energy = 0.42
	pool.size = Vector3(2.3, 3.0, 5.6)
	pool.position = at + Vector3(0.75, 0.4, 3.9).rotated(Vector3.UP, deg_to_rad(yaw))
	pool.rotation_degrees.y = yaw + 11.0
	pool.upper_fade = 0.4
	pool.lower_fade = 0.4
	room.add_child(pool)


var _beam_mat: ShaderMaterial


# ------------------------------------------------------------- the rooms, by hand

func _furnish_box() -> void:
	put(0, "kit_stencil_keys", Vector3(-0.55, 0.012, 4.15), 45)
	put(0, "kit_stencil_arrow", Vector3(0, 0.012, -2.6), 0)
	for p: Array in [[-4.6, 3.9, 0, 1.1], [4.7, 0.8, 70, 0.9], [-4.4, -4.2, 130, 1.3], [-3.7, -3.3, 20, 0.8], [4.6, 4.6, 200, 1.2], [-4.9, 0.3, 90, 0.9]]:
		put(0, "kit_peanuts", Vector3(p[0], 0, p[1]), p[2], Vector3.ONE * float(p[3]))
	put(0, "kit_block", Vector3(3.9, 0, -4.2), 24)
	solid(Vector3(3.9, 0, -4.2), 0.5)
	put(0, "kit_spool_blue", Vector3(-4.6, 0.55, -1.8), 20, Vector3(0.8, 0.8, 0.8))
	solid(Vector3(-4.6, 0, -1.8), 0.6)


func _furnish_nave() -> void:
	for z in range(4):
		put(1, "kit_rug", Vector3(0, 0, -12 - z * 8.0), 0)
		put(1, "kit_rug", Vector3(0, 0, -16 - z * 8.0), 0)
	for x: float in [-6.2, 6.2]:
		for z: float in [-15.6, -22.4, -29.2, -36.0]:
			put(1, "kit_pillar" if x < 0.0 else "kit_tuffet", Vector3(x, 0, z), 0, Vector3.ONE, true)
			solid(Vector3(x, 0, z), 0.72)
	# Pews nearest the door still stand in rows. Further in, something has been moving them.
	for z: float in [-17.4, -20.2]:
		for x: float in [-4.0, 4.0]:
			put(1, "kit_pew", Vector3(x, 0, z), 0)
			solid(Vector3(x, 0, z), 0, Vector2(3.2, 0.9), 1.1)
	put(1, "kit_pew", Vector3(8.3, 0, -26.0), 78)
	solid(Vector3(8.3, 0, -26.0), 0, Vector2(1.3, 3.0), 1.1)
	put(1, "kit_pew", Vector3(-8.2, 0, -32.4), -96)
	solid(Vector3(-8.2, 0, -32.4), 0, Vector2(1.2, 3.2), 1.1)
	for x: float in [-7.6, 7.6]:
		put(1, "kit_candles", Vector3(x, 0, -40.7), 0, Vector3.ONE * 1.25)
		solid(Vector3(x, 0, -40.7), 0.9, Vector2.ZERO, 1.0)
		_flames(1, Vector3(x, 0, -40.7), 1.25)
	put(1, "kit_candles", Vector3(8.6, 0, -12.0), 200, Vector3.ONE * 1.1)
	solid(Vector3(8.6, 0, -12.0), 0.8, Vector2.ZERO, 1.0)
	_flames(1, Vector3(8.6, 0, -12.0), 1.1, 200)
	put(1, "kit_lectern", Vector3(4.2, 0, -39.6), -24, Vector3.ONE * 1.15)
	solid(Vector3(4.2, 0, -39.6), 0.7)
	for x: float in [-4.0, 4.0]:
		put(1, "kit_banner", Vector3(x, 0, -41.75), 0, Vector3.ONE, true)


func _furnish_chapel() -> void:
	for p: Array in [[-12.8, -64.6, 30, 1.5], [-10.8, -65.1, 0, 1.2], [8.8, -64.8, -20, 1.5], [6.6, -65.2, 0, 1.1], [-12.9, -48.0, 90, 1.3], [-12.9, -52.0, 70, 1.1], [8.9, -47.4, 180, 1.2], [0.0, -65.2, 0, 1.3], [-5.0, -65.2, 10, 1.1], [-12.9, -61.0, 90, 1.2]]:
		var at := Vector3(p[0], 0, p[1])
		put(2, "kit_candles", at, p[2], Vector3.ONE * float(p[3]))
		solid(at, 0.65 * float(p[3]), Vector2.ZERO, 1.0)
		_flames(2, at, p[3], p[2])
	for x: float in [-12.0, 8.0]:
		put(2, "kit_banner", Vector3(x, 0, -65.75), 0, Vector3.ONE, true)
	put(2, "kit_banner", Vector3(-13.75, 0, -60), 90, Vector3.ONE, true)
	put(2, "kit_banner", Vector3(-13.75, 0, -52), 90, Vector3.ONE, true)
	put(2, "kit_rug", Vector3(0, 0, -48), 0)
	put(2, "kit_rug", Vector3(-12, 0, -56), 90)
	put(2, "kit_button", Vector3(-2, 0.01, -56.2), 20, Vector3(2.2, 0.35, 2.2))


func _furnish_sewing() -> void:
	put(3, "kit_pincushion", Vector3(-24, 0, -56), 0, Vector3.ONE * 1.05, true)
	solid(Vector3(-24, 0, -56), 1.5, Vector2.ZERO, 1.6)
	for a in 4:
		put(3, "kit_tape", Vector3(-20, 0.0, -56) if a == 0 else (Vector3(-28, 0.0, -56) if a == 1 else (Vector3(-24, 0.0, -52) if a == 2 else Vector3(-24, 0.0, -60))), 90 if a < 2 else 0)
	for h: Array in LevelData.ROOMS[SEWING].hooks:
		put(3, "kit_hook", Vector3(h[1], 0, h[2] - 0.55), 0)
		solid(Vector3(h[1], 0, h[2] - 0.7), 0.3)
	put(3, "kit_spool", Vector3(-28.9, 0, -51.2), 15, Vector3.ONE, true)
	solid(Vector3(-28.9, 0, -51.2), 0.75)
	put(3, "kit_spool_blue", Vector3(-27.4, 0, -50.9), 40)
	solid(Vector3(-27.4, 0, -50.9), 0.6)
	put(3, "kit_spool", Vector3(-19.1, 0, -51.0), 80, Vector3.ONE * 0.9, true, Color(0.95, 0.72, 0.85))
	solid(Vector3(-19.1, 0, -51.0), 0.7)
	put(3, "kit_needle", Vector3(-29.0, 0, -60.8), 30, Vector3.ONE, true)
	put(3, "kit_needle", Vector3(-22.3, 0, -61.2), -60, Vector3.ONE * 0.9, true)
	put(3, "kit_button", Vector3(-21.4, 0.02, -51.6), 30)
	put(3, "kit_button", Vector3(-26.9, 0.02, -53.4), 100, Vector3.ONE * 0.7, false, Color(0.6, 0.9, 1.0))
	put(3, "kit_block", Vector3(-19.0, 0, -58.9), 40)
	solid(Vector3(-19.0, 0, -58.9), 0.5)
	put(3, "kit_candles", Vector3(-29.0, 0, -58.6), 90, Vector3.ONE * 1.1)
	solid(Vector3(-29.0, 0, -58.6), 0.7, Vector2.ZERO, 1.0)
	_flames(3, Vector3(-29.0, 0, -58.6), 1.1, 90)


func _furnish_font() -> void:
	var pool: Vector3 = LevelData.ROOMS[POOL_ROOM].pool
	var at := Vector3(pool.x, 0, pool.y)
	var water := MeshInstance3D.new()
	water.mesh = Mats.mesh("kit_water")
	water.material_override = Mats.shader("water", {"noise_tex": Mats.noise})
	water.scale = Vector3(pool.z, 1, pool.z)
	water.position = at + Vector3(0, 0.13, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rooms[POOL_ROOM].add_child(water)
	for k in 8:
		put(4, "kit_kerb", at, 45.0 * k, Vector3.ONE * (pool.z + 0.05))
	put(4, "kit_basin", at, 0, Vector3.ONE * 1.15)
	solid(at, 1.95, Vector2.ZERO, 1.4)
	var top := MeshInstance3D.new()
	top.mesh = Mats.mesh("kit_water")
	top.material_override = water.material_override
	top.scale = Vector3(1.35, 1, 1.35)
	top.position = at + Vector3(0, 0.86, 0)
	rooms[POOL_ROOM].add_child(top)
	# It has been coming over the side for years.
	var r: Rect2 = LevelData.ROOMS[POOL_ROOM].rect
	var flood := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = r.size - Vector2(0.8, 0.8)
	flood.mesh = sheet
	var spots := PackedVector3Array(LevelData.ROOMS[POOL_ROOM].puddles)
	flood.material_override = Mats.shader("water", {"noise_tex": Mats.noise, "spots": spots, "spot_count": spots.size()})
	flood.position = Vector3(r.get_center().x, 0.03, r.get_center().y)
	flood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rooms[POOL_ROOM].add_child(flood)
	for p: Vector2 in [Vector2(-55.0, -53.6), Vector2(-54.2, -62.6), Vector2(-50.6, -67.6)]:
		put(4, "kit_pillar", Vector3(p.x, 0, p.y), 0, Vector3.ONE, true, Color(0.72, 0.84, 1.12))
		solid(Vector3(p.x, 0, p.y), 0.72)
	for x: float in [-56.0, -40.0]:
		put(4, "kit_banner", Vector3(x, 0, -69.75), 0, Vector3.ONE, true, Color(0.62, 0.78, 1.3))
	put(4, "kit_rug", Vector3(-48, 0, -68), 0, Vector3.ONE, false, Color(0.7, 0.8, 1.2))
	put(4, "kit_rug", Vector3(-36, 0, -56), 90, Vector3.ONE, false, Color(0.7, 0.8, 1.2))


func _furnish_altar() -> void:
	var at := Vector3(-48, 0, -99.0)
	put(5, "kit_altar", at, 0)
	solid(at + Vector3(0, 0, -0.4), 0, Vector2(7.6, 3.4), 2.0)
	put(5, "kit_rose", Vector3(-48, 0.6, -101.8), 0, Vector3.ONE * 1.12, true)
	put(5, "kit_rose_glass", Vector3(-48, 0.6, -101.72), 0, Vector3.ONE * 1.12)
	for x: float in [-3.3, 3.3]:
		var f := Fx.flame()
		f.position = at + Vector3(x, 2.48, -0.3)
		f.scale = Vector3.ONE * 1.5
		rooms[5].add_child(f)
	for z in 5:
		put(5, "kit_rug", Vector3(-48, 0, -76 - z * 4.0), 0)
	for x: float in [-62.4, -33.6]:
		for z: float in [-78.4, -84.6, -91.4, -98.0]:
			put(5, "kit_pillar" if x < -48.0 else "kit_tuffet", Vector3(x, 0, z), 0, Vector3.ONE, true)
			solid(Vector3(x, 0, z), 0.72)
	for x: float in [-54.6, -41.4]:
		put(5, "kit_banner", Vector3(x, 0, -101.75), 0, Vector3.ONE * 1.1, true)
	for p: Array in [[-53.2, -100.6, 0, 1.3], [-42.8, -100.6, 0, 1.3], [-56.6, -100.8, 0, 1.0], [-39.4, -100.8, 0, 1.0]]:
		put(5, "kit_candles", Vector3(p[0], 0, p[1]), p[2], Vector3.ONE * float(p[3]))
		solid(Vector3(p[0], 0, p[1]), 0.8, Vector2.ZERO, 1.0)
		_flames(5, Vector3(p[0], 0, p[1]), p[3])
	put(5, "kit_button", Vector3(-48, 0.045, -88), 15, Vector3(2.8, 0.35, 2.8), false, Color(1.0, 0.92, 0.75))


## Flames for a drift of low candles, matched to the wicks in the model.
func _flames(room: int, at: Vector3, s: float, yaw := 0.0) -> void:
	var o := OmniLight3D.new()
	o.light_color = Color(1.0, 0.60, 0.27)
	o.light_energy = 1.5
	o.omni_range = 5.0
	o.position = at + Vector3(0, 1.5, 0)
	o.light_specular = 0.2
	rooms[room].add_child(o)
	for w: Vector3 in [Vector3(0, 0.79, 0), Vector3(0.30, 0.53, 0.10), Vector3(-0.32, 0.62, 0.05), Vector3(0.12, 0.33, 0.34), Vector3(-0.18, 0.41, 0.32), Vector3(0.52, 0.69, -0.08), Vector3(-0.58, 0.37, -0.10)]:
		put_flame(room, at + (w * s).rotated(Vector3.UP, deg_to_rad(yaw)), s)


func put_flame(room: int, at: Vector3, s: float) -> void:
	var key := "flames"
	if not rooms[room].has_meta(key):
		var n := MultiMeshInstance3D.new()
		n.multimesh = MultiMesh.new()
		n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		n.multimesh.mesh = Mats.mesh("kit_flame")
		n.multimesh.instance_count = 90
		n.multimesh.visible_instance_count = 0
		n.material_override = Fx._flame_mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rooms[room].add_child(n)
		rooms[room].set_meta(key, n)
	var mm: MultiMesh = (rooms[room].get_meta(key) as MultiMeshInstance3D).multimesh
	mm.set_instance_transform(mm.visible_instance_count, Transform3D(Basis().scaled(Vector3.ONE * s), at))
	mm.visible_instance_count += 1


# ------------------------------------------------------------- keeping track

func _show_near(i: int) -> void:
	for r in rooms:
		r.visible = absi(r.index - i) <= 1
		for l in r.shadowed:
			l.shadow_enabled = r.index == i


func room_at(p: Vector3) -> int:
	for r in rooms:
		if r.contains(p):
			return r.index
	return -1


func room_rect_at(p: Vector3) -> Rect2:
	var i := room_at(p)
	return rooms[i if i >= 0 else maxi(here, 0)].rect


func _physics_process(dt: float) -> void:
	var p := Game.player
	if p == null:
		return
	var i := room_at(p.global_position)
	if i >= 0 and i != here:
		enter(i)
	p.safe = i == SEWING
	if p.safe and not p.dead:
		p.gain(float(Balance.data.player.refill_per_second) * dt)
		p.unravel = 0.0
		p.burn = 0.0
	for h in _hooks:
		if not is_instance_valid(h.part) or h.part.is_queued_for_deletion():
			h.wait -= dt
			if h.wait <= 0.0:
				h.wait = Balance.data.sew.hook_refill
				var d := DroppedPart.drop(h.id, 100.0, h.at, Vector3.ZERO)
				d.hang()
				h.part = d
	_fires = _fires.filter(func(f: Variant) -> bool: return is_instance_valid(f))


func enter(i: int) -> void:
	var first := here < 0
	here = i
	_show_near(i)
	_set_mood(i, 0.05 if first else 1.6)
	for k in [i, i + 1]:
		if k < rooms.size():
			rooms[k].populate()
	if i == SEWING:
		if checkpoint != SEWING:
			checkpoint = SEWING
			Sfx.ui(&"sewn", -4.0)
	if Game.main:
		Game.main.entered(rooms[i])


## Forget where Scrap was, so the next step counts as walking in.
func forget() -> void:
	here = -1


func is_wet(p: Vector3) -> bool:
	if here != POOL_ROOM:
		return false
	var pool: Vector3 = LevelData.ROOMS[POOL_ROOM].pool
	if Vector2(p.x - pool.x, p.z - pool.y).length() < pool.z - 0.2:
		return true
	for q: Vector3 in LevelData.ROOMS[POOL_ROOM].puddles:
		if Vector2(p.x - q.x, p.z - q.y).length() < q.z - 0.1:
			return true
	return false


func candles() -> Array[Candle]:
	return rooms[maxi(here, 0)].candles


func knock_candles(at: Vector3, reach: float, dir: Vector3, degrees: float) -> void:
	for c in candles():
		if c.state != Candle.State.LIT:
			continue
		var d := c.global_position - at
		d.y = 0.0
		if d.length() < reach + float(Balance.data.candle.blow_reach) and (degrees >= 360.0 or rad_to_deg(dir.angle_to(d.normalized())) < degrees / 2.0):
			c.topple(d)


## Someone has run, been thrown or leapt into something.
func brush(p: Plush, v: Vector3) -> void:
	for c in candles():
		if c.state == Candle.State.LIT:
			var d := c.global_position - p.global_position
			d.y = 0.0
			if d.length() < p.radius + float(Balance.data.candle.brushed_within):
				c.topple(v)
				p.ignite()


func fire_at(at: Vector3, _dir: Vector3) -> void:
	var f := FirePatch.new()
	add_child(f)
	f.global_position = Vector3(at.x, 0, at.z)
	_fires.append(f)
	if is_wet(f.global_position):
		f.douse()


func fires() -> Array[FirePatch]:
	return _fires


func douse(at: Vector3, dir: Vector3, reach: float, degrees: float) -> void:
	for f in _fires:
		if is_instance_valid(f):
			var d := f.global_position - at
			if d.length() - f.reach < reach and rad_to_deg(dir.angle_to(Vector3(d.x, 0, d.z).normalized())) < degrees / 2.0 + float(Balance.data.candle.douse_edge):
				f.douse()
	for c in candles():
		var d := c.global_position - at
		d.y = 0.0
		if d.length() < reach and rad_to_deg(dir.angle_to(d.normalized())) < degrees / 2.0:
			c.put_out()


## The Favourite howls, and the hungry come.
func call_litter(n: int) -> void:
	var r := rooms[here]
	var c := r.rect.get_center()
	var h: Dictionary = Balance.data.favourite.howl
	for i in n:
		var a := TAU * i / n + Game.rng.randf() * 0.8
		var at := Vector3(c.x + cos(a) * float(h.ring[0]), 0, c.y + sin(a) * float(h.ring[1]))
		var e := r.spawn("litter", at)
		e.fall_in(float(h.fall_after) + float(h.fall_apart) * i)


## Put everything not yet won back as it was, after Scrap comes apart.
func restore() -> void:
	for r in rooms:
		r.reset()
		for c in r.candles:
			if c.state != Candle.State.LIT:
				c._stand()
	for f in _fires:
		if is_instance_valid(f):
			f.queue_free()
	_fires.clear()
	for n in get_tree().get_nodes_in_group(&"dropped"):
		if not (n as DroppedPart).hanging:
			n.remove_from_group(&"dropped")
			n.queue_free()
	trail.wipe()
	boss_trail.wipe()
	fluff.wipe()


func start_of(i: int) -> Vector3:
	return LevelData.ROOMS[i].start
