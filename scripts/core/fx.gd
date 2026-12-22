extends Node
## Everything that flies, glows or splashes. Emitters are pooled and shared.

const KINDS := {
	&"stuffing": {mesh = "puff", size = [0.22, 0.62], life = 0.85, speed = [1.2, 4.2], gravity = -9.0, spread = 80.0, amount = 24, pool = 14, spin = 260.0},
	# A rip: thrown out hard, then caught by the air, so it hangs there in a cloud.
	&"gush": {mesh = "puff", size = [0.35, 0.95], life = 1.05, speed = [5.0, 15.0], gravity = -6.0, spread = 100.0, amount = 44, pool = 3, spin = 300.0, damp = [17.0, 24.0]},
	&"thread": {mesh = "loose_thread", size = [0.6, 1.25], life = 0.9, speed = [1.5, 4.0], gravity = -8.0, spread = 85.0, amount = 16, pool = 8, spin = 420.0},
	&"button": {mesh = "loose_button", size = [0.9, 1.5], life = 1.1, speed = [2.0, 5.0], gravity = -12.0, spread = 60.0, amount = 8, pool = 4, spin = 700.0},
	&"dust": {glow = Color(0.42, 0.34, 0.44, 0.20), size = [0.5, 1.3], life = 0.9, speed = [0.6, 2.2], gravity = 0.4, spread = 88.0, amount = 16, pool = 8, spin = 0.0},
	&"drip": {glow = Color(0.45, 0.70, 1.0, 0.85), size = [0.06, 0.11], life = 0.5, speed = [0.2, 0.8], gravity = -9.0, spread = 60.0, amount = 4, pool = 14, spin = 0.0},
	&"splash": {glow = Color(0.50, 0.74, 1.0, 0.8), size = [0.08, 0.20], life = 0.6, speed = [1.5, 4.0], gravity = -10.0, spread = 60.0, amount = 20, pool = 6, spin = 0.0},
	&"gold": {glow = Color(1.0, 0.76, 0.28, 1.0), size = [0.08, 0.20], life = 1.3, speed = [1.0, 4.0], gravity = -1.5, spread = 85.0, amount = 24, pool = 5, spin = 0.0},
}

var _pools := {}
var _next := {}
var _fan: ArrayMesh
var _sweep: ShaderMaterial
var _mark: ShaderMaterial
var _contact: ShaderMaterial
var _halo_mat: ShaderMaterial
var _flame_mat: ShaderMaterial
var _fire_mat: ShaderMaterial
var _quad := PlaneMesh.new()
var _glow_mats := {}
## Particle recipes, kept for good. When the last one of a kind is freed the engine throws its shader away,
## and the next one stops the game for half a second while it is compiled again.
var _recipes := {}
var _card := QuadMesh.new()
var _drop := QuadMesh.new()
var _dot := QuadMesh.new()


func _ready() -> void:
	_quad.size = Vector2(2, 2)
	_card.center_offset = Vector3(0, 0.5, 0)
	_drop.size = Vector2(0.42, 1.25)
	_sweep = Mats.shader("sweep")
	_mark = Mats.shader("mark")
	_contact = Mats.shader("contact")
	_halo_mat = Mats.shader("halo")
	_flame_mat = Mats.shader("flame")
	_fire_mat = Mats.shader("fire", {"noise_tex": Mats.noise})
	_make_fan()
	for k: StringName in KINDS:
		_pools[k] = []
		_next[k] = 0
		for i in int(KINDS[k].pool):
			var e := _emitter(KINDS[k])
			add_child(e)
			_pools[k].append(e)


func _make_fan() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for i in n + 1:
		for j in 2:
			st.set_uv(Vector2(float(i) / n, j))
			st.add_vertex(Vector3(i, 0, j))
	for i in n:
		for q: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(i * 2 + q)
	_fan = st.commit()


func glow_mat(c: Color, add := false) -> StandardMaterial3D:
	var key := str(c) + str(add)
	if not _glow_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
		m.albedo_texture = load("res://assets/textures/glow.png")
		m.albedo_color = c
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.disable_receive_shadows = true
		_glow_mats[key] = m
	return _glow_mats[key]


func _emitter(k: Dictionary) -> GPUParticles3D:
	var e := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.18
	pm.direction = Vector3.UP
	pm.spread = k.spread
	pm.initial_velocity_min = k.speed[0]
	pm.initial_velocity_max = k.speed[1]
	pm.gravity = Vector3(0, k.gravity, 0)
	pm.scale_min = k.size[0]
	pm.scale_max = k.size[1]
	var damp: Array = k.get("damp", [0.4, 1.2])
	pm.damping_min = damp[0]
	pm.damping_max = damp[1]
	pm.angular_velocity_min = -float(k.spin)
	pm.angular_velocity_max = k.spin
	pm.angle_max = 360.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(0.12, 1.0))
	c.add_point(Vector2(0.65, 0.9))
	c.add_point(Vector2(1, 0.0))
	var ct := CurveTexture.new()
	ct.curve = c
	pm.scale_curve = ct
	e.process_material = pm
	if k.has("mesh"):
		e.draw_pass_1 = Mats.mesh(k.mesh)
		e.material_override = Mats.plush
	else:
		e.draw_pass_1 = _dot
		e.material_override = glow_mat(k.glow)
	e.amount = k.amount
	e.lifetime = k.life
	e.one_shot = true
	e.explosiveness = 0.96
	e.emitting = false
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visibility_aabb = AABB(Vector3(-5, -3, -5), Vector3(10, 9, 10))
	return e


## A puff of something at a point, thrown roughly along vel.
func burst(kind: StringName, at: Vector3, amount: int, vel := Vector3.UP) -> void:
	var pool: Array = _pools[kind]
	var e: GPUParticles3D = pool[_next[kind]]
	_next[kind] = (_next[kind] + 1) % pool.size()
	var pm: ParticleProcessMaterial = e.process_material
	var k: Dictionary = KINDS[kind]
	var push := vel.length()
	pm.direction = vel.normalized() if push > 0.1 else Vector3.UP
	pm.spread = lerpf(k.spread, float(k.spread) * 0.55, clampf(push / 4.0, 0.0, 1.0))
	pm.initial_velocity_max = float(k.speed[1]) + push * 0.8
	e.amount_ratio = clampf(float(amount) / float(k.amount), 0.02, 1.0)
	e.global_position = at
	e.restart()


func contact_shadow(width: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _quad
	m.material_override = _contact
	m.scale = Vector3(width * 0.5, 1, width * 0.5)
	m.position.y = 0.022
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func halo() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _quad
	m.material_override = _halo_mat
	m.scale = Vector3(0.85, 1, 0.85)
	m.position.y = 0.04
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func flame() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Mats.mesh("kit_flame")
	m.material_override = _flame_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _fire(amount: int, radius: float, height: float, size: float) -> GPUParticles3D:
	var key := "fire %.2f %.2f %.2f" % [radius, height, size]
	if not _recipes.has(key):
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = radius
		pm.emission_ring_inner_radius = 0.0
		pm.emission_ring_height = 0.1
		pm.direction = Vector3.UP
		pm.spread = 12.0
		pm.initial_velocity_min = height * 0.8
		pm.initial_velocity_max = height * 1.7
		pm.gravity = Vector3(0, 1.0, 0)
		pm.scale_min = size * 0.6
		pm.scale_max = size
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1.0, 0.82, 0.36, 0.0), Color(1.0, 0.62, 0.18, 0.9), Color(1.0, 0.22, 0.05, 0.55), Color(0.2, 0.05, 0.04, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.15, 0.6, 1.0])
		var gt := GradientTexture1D.new()
		gt.gradient = g
		pm.color_ramp = gt
		_recipes[key] = pm
	var e := GPUParticles3D.new()
	e.process_material = _recipes[key]
	e.draw_pass_1 = _dot
	e.material_override = glow_mat(Color(1, 1, 1, 1), true)
	e.amount = amount
	e.lifetime = 0.7
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 6, 6))
	return e


## A clump of flames. spots are (x, y, z, size).
func _tongues(spots: Array[Vector4]) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _card
	mm.instance_count = spots.size()
	for i in spots.size():
		var q := spots[i]
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(q.w, q.w * (1.25 + 0.35 * fmod(i * 0.618, 1.0)), q.w)), Vector3(q.x, q.y, q.z)))
	n.multimesh = mm
	n.material_override = _fire_mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-3, -0.5, -3), Vector3(6, 5, 6))
	n.set_instance_shader_parameter(&"heat", 0.0)
	return n


## Fire on a toy, licking up from its shoulders and back.
func body_flames(size: float) -> Node3D:
	var spots: Array[Vector4] = []
	for p: Vector4 in [Vector4(0.0, 0.95, -0.16, 0.95), Vector4(-0.36, 0.52, 0.0, 0.70), Vector4(0.36, 0.52, 0.0, 0.70), Vector4(0.0, 0.42, -0.34, 0.85), Vector4(-0.24, 0.06, 0.26, 0.52), Vector4(0.26, 0.02, 0.24, 0.46)]:
		spots.append(p * size)
	var n := _tongues(spots)
	var e := _fire(12, 0.34 * size, 1.9, 0.10 * size)
	e.position.y = 0.6 * size
	n.add_child(e)
	return n


## Burning felt: a ring of flame round a black hole in the cloth.
func floor_fire(radius: float) -> Node3D:
	var spots: Array[Vector4] = [Vector4(0, 0, 0, 1.25)]
	for i in 11:
		var a := TAU * i / 11.0
		var r := radius * (0.52 + 0.30 * fmod(i * 0.618, 1.0))
		spots.append(Vector4(cos(a) * r, 0.0, sin(a) * r, 0.72 + 0.42 * fmod(i * 0.382, 1.0)))
	# Back to front, as the camera sees them.
	spots.sort_custom(func(p: Vector4, q: Vector4) -> bool: return p.x + p.z < q.x + q.z)
	var n := _tongues(spots)
	var e := _fire(22, radius * 0.9, 1.9, 0.13)
	e.position.y = 0.25
	n.add_child(e)
	return n


func _fan_at(at: Vector3, yaw: float, height: float, shape: Vector4, paint: Color, time: float, grow := 0.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _fan
	m.material_override = _sweep
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-8, -1, -8), Vector3(16, 2, 16))
	add_child(m)
	m.global_position = at + Vector3(0, height, 0)
	m.rotation.y = yaw
	m.set_instance_shader_parameter(&"paint", paint)
	m.set_instance_shader_parameter(&"shape", shape)
	var t := m.create_tween()
	t.tween_method(func(k: float) -> void:
		m.set_instance_shader_parameter(&"progress", k)
		if grow > 0.0:
			var r := grow * (0.25 + 0.80 * (1.0 - pow(1.0 - k, 2.5)))
			m.set_instance_shader_parameter(&"shape", Vector4(r * 0.72, r, shape.z, 0.0))
	, 0.0, 1.0, time)
	t.tween_callback(m.queue_free)


## The arc a limb cuts through the air.
func swipe(who: Plush, reach: float, degrees: float, golden: bool, side: int) -> void:
	var r := reach + who.radius
	var c := Color(1.0, 0.78, 0.34, 0.85) if golden else Color(1.0, 0.95, 0.88, 0.42)
	_fan_at(who.global_position, atan2(who.act_dir.x, who.act_dir.z), 0.62 * who.size, Vector4(r * 0.42, r, deg_to_rad(degrees) / 2.0, float(side)), c, 0.24)


func shockwave(at: Vector3, radius: float) -> void:
	_fan_at(at, 0.0, 0.10, Vector4(0, radius, PI, 0.0), Color(1.0, 0.90, 0.78, 0.62), 0.38, radius * 1.12)
	for i in 3:
		var a := TAU * i / 3.0 + randf()
		burst(&"dust", at + Vector3(cos(a), 0.1, sin(a)) * radius * 0.55, 12, Vector3(cos(a), 0.6, sin(a)) * 2.0)


func ring(at: Vector3, radius: float, c: Color) -> void:
	c.a = 0.55
	_fan_at(at, 0.0, 0.5, Vector4(0, radius, PI, 0.0), c, 0.5, radius)


func fly_fluff(from: Vector3, _to: Plush, n: int) -> void:
	if Game.level:
		Game.level.fluff.fly(from, n)


func _spray(reach: float) -> GPUParticles3D:
	var key := "spray %.2f" % reach
	if not _recipes.has(key):
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 0.10, 1)
		pm.spread = 9.0
		pm.initial_velocity_min = reach / 0.62
		pm.initial_velocity_max = reach / 0.50
		pm.gravity = Vector3(0, -3.6, 0)
		pm.scale_min = 0.22
		pm.scale_max = 0.60
		_recipes[key] = pm
	var e := GPUParticles3D.new()
	e.process_material = _recipes[key]
	e.draw_pass_1 = _drop
	e.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	if not _glow_mats.has("spray"):
		var m: StandardMaterial3D = glow_mat(Color(0.66, 0.86, 1.0, 0.92)).duplicate()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glow_mats["spray"] = m
	e.material_override = _glow_mats["spray"]
	e.amount = 260
	e.lifetime = 0.55
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visibility_aabb = AABB(Vector3(-4, -3, -1), Vector3(8, 6, 11))
	return e


## Water from a trunk, for as long as the spray lasts.
func stream(who: Plush, dir: Vector3, reach: float, seconds: float) -> void:
	var e := _spray(reach)
	who.add_child(e)
	e.position = dir * (who.radius + 0.35) + Vector3(0, 0.78 * who.size, 0)
	e.rotation.y = atan2(dir.x, dir.z)
	var t := e.create_tween()
	t.tween_interval(seconds)
	t.tween_callback(func() -> void: e.emitting = false)
	t.tween_interval(0.7)
	t.tween_callback(e.queue_free)


## Show one of everything under the floorboards while the title is up, so nothing has to be compiled in the middle of a fight.
func warm_up(at: Vector3) -> void:
	var here := Node3D.new()
	add_child(here)
	here.global_position = at
	for k: StringName in KINDS:
		burst(k, at, 2)
	var fire := floor_fire(float(Balance.data.candle.patch_radius))
	var body := body_flames(1.0)
	for n: Node3D in [fire, body]:
		n.set_instance_shader_parameter(&"heat", 1.0)
	for n: Node3D in [fire, body, flame(), halo(), contact_shadow(1.0), _spray(5.0)]:
		here.add_child(n)
	mark(&"circle", at, Vector3.FORWARD, 1.0, 1.0, 0.6)
	ring(at, 1.0, Color.WHITE)
	var trail := ThreadTrail.new()
	here.add_child(trail)
	trail.active = true
	Strands.tie(here, trail, 1.0)
	var t := here.create_tween()
	t.tween_property(here, "position:x", at.x + 2.0, 1.2)
	t.tween_callback(here.queue_free)


## Warn of a blow: "circle", "arc" (degrees wide) or "lane" (metres wide).
func mark(kind: StringName, at: Vector3, dir: Vector3, reach: float, wide: float, seconds: float) -> Node3D:
	var m := MeshInstance3D.new()
	m.mesh = _quad
	m.material_override = _mark
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(Game.level if Game.level else self as Node).add_child(m)
	m.rotation.y = atan2(dir.x, dir.z)
	m.global_position = Vector3(at.x, 0.05, at.z)
	var shape := Vector4(0, reach, 0, 0)
	if kind == &"lane":
		shape = Vector4(2, reach, wide / 2.0, 0)
		m.scale = Vector3(wide / 2.0, 1, reach / 2.0)
		m.global_position += dir.normalized() * reach / 2.0
	else:
		if kind == &"arc":
			shape.x = 1
			shape.z = deg_to_rad(wide) / 2.0
		m.scale = Vector3(reach, 1, reach)
	var t := m.create_tween()
	t.tween_method(func(k: float) -> void:
		shape.w = k
		m.set_instance_shader_parameter(&"shape", shape), 0.0, 1.0, seconds)
	t.tween_callback(m.queue_free)
	return m
