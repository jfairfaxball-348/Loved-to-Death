class_name PlushRig
extends Node3D
## The jointed body everyone shares: a torso with four sockets, moved entirely in code.
## Sewing a part on is swapping the child of a socket.

const SLOTS: Array[StringName] = [&"head", &"arm_l", &"arm_r", &"legs"]
const HIP := 0.37
const CORES := {&"head": [Vector3(0, 0.30, 0), Vector3(0, 0.42, 0)], &"arm": [Vector3(-0.02, 0, 0), Vector3(0.21, -0.47, 0.06)], &"legs": [Vector3(0, 0.04, 0), Vector3(0, -0.30, 0.05)]}
const LEG := 0.40

## Poses by phase: 0 is rest, 1 the end of the wind-up, 2 the end of the strike, 3 rest again.
## Arms are (forward, inward, sideways) in degrees; "arm" is the arm doing the work.
const CLIPS := {
	&"slap": [[1.0, {arm = Vector3(-55, 0, 40), twist = -28.0, lean = -4.0}], [2.0, {arm = Vector3(95, 35, 10), twist = 34.0, lean = 12.0}]],
	&"jab": [[1.0, {arm = Vector3(-35, 0, 15), twist = -18.0, squash = 0.05}], [2.0, {arm = Vector3(102, 12, 0), twist = 26.0, lean = 12.0, squash = -0.07}]],
	&"slam": [[1.0, {arm = Vector3(188, 0, 8), other = Vector3(40, 0, 25), lean = -20.0, squash = -0.18, head = Vector3(-18, 0, 0), y = 0.05}],
		[2.0, {arm = Vector3(42, 0, 0), other = Vector3(-30, 0, 30), lean = 36.0, squash = 0.24, head = Vector3(16, 0, 0)}], [2.5, {arm = Vector3(36, 0, 0), lean = 26.0, squash = 0.10}]],
	&"sweep": [[1.0, {arm = Vector3(70, -75, 62), twist = -72.0, lean = 4.0, squash = 0.06}], [2.0, {arm = Vector3(85, 40, 60), twist = 95.0, lean = 14.0, squash = -0.05}]],
	&"combo_a": [[1.0, {arm = Vector3(65, -70, 55), twist = -55.0}], [2.0, {arm = Vector3(88, 45, 40), twist = 62.0, lean = 14.0}]],
	&"combo_b": [[1.0, {arm = Vector3(88, 60, 30), twist = 52.0}], [2.0, {arm = Vector3(80, -60, 55), twist = -58.0, lean = 14.0}]],
	&"combo_c": [[1.0, {arm = Vector3(180, 0, 10), lean = -20.0, squash = -0.16, y = 0.12}], [2.0, {arm = Vector3(40, 0, 0), lean = 36.0, squash = 0.22}]],
	&"butt": [[1.0, {lean = -20.0, head = Vector3(-24, 0, 0), arm_l = Vector3(-30, 0, 25), arm_r = Vector3(-30, 0, 25)}], [2.0, {lean = 38.0, head = Vector3(26, 0, 0), squash = -0.08}]],
	&"shriek": [[1.0, {lean = 16.0, head = Vector3(24, 0, 0), squash = 0.20, arm_l = Vector3(20, 0, 10), arm_r = Vector3(20, 0, 10)}],
		[2.0, {lean = -18.0, head = Vector3(-38, 0, 0), squash = -0.22, arm_l = Vector3(-40, 0, 95), arm_r = Vector3(-40, 0, 95)}]],
	&"bite": [[1.0, {lean = -14.0, head = Vector3(-30, 0, 0)}], [1.4, {lean = 34.0, head = Vector3(16, -28, 0)}], [1.6, {lean = 34.0, head = Vector3(16, 28, 0)}],
		[1.8, {lean = 34.0, head = Vector3(16, -28, 0)}], [2.0, {lean = 30.0, head = Vector3(10, 20, 0)}]],
	&"spray": [[1.0, {lean = -16.0, head = Vector3(-34, 0, 0), squash = -0.12}], [1.2, {lean = 12.0, head = Vector3(8, -18, 0), squash = 0.08}], [2.0, {lean = 12.0, head = Vector3(8, 18, 0), squash = 0.02}]],
	&"dodge": [[1.0, {lean = 34.0, squash = 0.10}], [2.0, {lean = 44.0, squash = -0.12, arm_l = Vector3(-70, 0, 30), arm_r = Vector3(-70, 0, 30), head = Vector3(-14, 0, 0)}]],
	&"hop": [[1.0, {squash = 0.26, arm_l = Vector3(-60, 0, 20), arm_r = Vector3(-60, 0, 20)}],
		[1.5, {squash = -0.20, lean = 24.0, arm_l = Vector3(60, 0, 70), arm_r = Vector3(60, 0, 70), legs = -35.0}], [2.0, {squash = 0.24, legs = 10.0}]],
	&"barge": [[1.0, {lean = 8.0, twist = 50.0, squash = 0.12}], [2.0, {lean = 30.0, twist = 60.0, squash = -0.04, arm_l = Vector3(30, 0, 5)}]],
	&"stomp": [[1.0, {squash = -0.20, lean = -8.0, legs = -45.0, y = 0.55, arm_l = Vector3(0, 0, 80), arm_r = Vector3(0, 0, 80)}], [1.6, {squash = 0.34, legs = 0.0, arm_l = Vector3(0, 0, 45), arm_r = Vector3(0, 0, 45)}]],
	&"rip": [[0.8, {arm_l = Vector3(95, 14, 5), arm_r = Vector3(95, 14, 5), lean = 26.0, squash = 0.10}], [1.6, {arm_l = Vector3(88, 10, 5), arm_r = Vector3(88, 10, 5), lean = -26.0, squash = -0.10, head = Vector3(-18, 0, 0)}],
		[2.0, {arm_l = Vector3(165, 0, 30), arm_r = Vector3(165, 0, 30), lean = -34.0, squash = -0.20, head = Vector3(-26, 0, 0), y = 0.15}]],
	&"sew": [[1.0, {arm_r = Vector3(70, 46, 0), arm_l = Vector3(56, 30, 0), head = Vector3(28, 12, 0), lean = 14.0, squash = 0.08}], [2.0, {arm_r = Vector3(104, 20, 30), arm_l = Vector3(56, 30, 0), head = Vector3(26, 16, 0), lean = 14.0, squash = 0.06}]],
	&"open_arms": [[1.0, {arm_l = Vector3(35, -30, 100), arm_r = Vector3(35, -30, 100), lean = -14.0, head = Vector3(-12, 0, 0), squash = -0.10}], [2.0, {arm_l = Vector3(70, -10, 80), arm_r = Vector3(70, -10, 80), lean = 20.0}]],
	&"squeeze": [[1.0, {arm_l = Vector3(82, 52, 10), arm_r = Vector3(82, 52, 10), lean = 6.0, squash = 0.05}], [2.0, {arm_l = Vector3(84, 60, 6), arm_r = Vector3(84, 60, 6), lean = 10.0, squash = 0.16}]],
	&"crouch": [[1.0, {squash = 0.30, lean = 30.0, head = Vector3(-34, 0, 0), arm_l = Vector3(-35, 0, 20), arm_r = Vector3(-35, 0, 20)}], [2.0, {squash = -0.24, lean = 48.0, head = Vector3(-26, 0, 0), arm_l = Vector3(120, 0, 20), arm_r = Vector3(120, 0, 20), legs = 45.0}]],
	&"spin": [[1.0, {twist = -70.0, squash = 0.16, lean = 10.0}], [2.0, {twist = 290.0, squash = -0.06, lean = 10.0, arm_l = Vector3(20, 0, 85), arm_r = Vector3(20, 0, 85)}], [3.0, {twist = 360.0}]],
	&"howl": [[1.0, {lean = 20.0, head = Vector3(26, 0, 0), squash = 0.16}], [2.0, {lean = -18.0, head = Vector3(-46, 0, 0), squash = -0.12, arm_l = Vector3(-20, 0, 50), arm_r = Vector3(-20, 0, 50)}]],
	&"reel": [[1.0, {lean = -30.0, head = Vector3(-26, 0, 14), squash = -0.05, arm_l = Vector3(60, 0, 60), arm_r = Vector3(60, 0, 60)}], [2.0, {lean = 24.0, head = Vector3(30, 0, -10), squash = 0.12}]],
}

var body_id: StringName
var parts := {}
var squasher := Node3D.new()
var upper := Node3D.new()
var sockets := {}
var tufts := {}
var meshes: Array[MeshInstance3D] = []
var leg_l: Node3D
var leg_r: Node3D
var tail: Node3D

## Driven by whoever owns the rig.
var speed := 0.0
var fill := 1.0
var loose := false
var soaked := 0.0
var burning := 0.0
var flash := 0.0
var glow := 0.0
var limp := 0.0
## Slumped on the floor with his legs out, the way he was left.
var sit := 0.0
## Seams standing open without being Loose: The Favourite, once it has been torn.
var gaping := 0.0
var hop := 0.0
var heavy := 1.0
var clip: StringName
var clip_t := 0.0
var clip_side := 1

var _time := randf() * 10.0
var _phase := randf() * TAU
var _pose := {}
var _sq := 0.0
var _sq_v := 0.0
var _bob := Vector2.ZERO
var _bob_v := Vector2.ZERO
var _last_state := Vector4(-1, 0, 0, 0)
var _last_look := Vector4(-1, 0, 0, 0)
var _loose_t := 0.0
var _flat := false
var _home := {}


static func make(body: StringName, wear := {}) -> PlushRig:
	var r := PlushRig.new()
	r.body_id = body
	r._build()
	for s in SLOTS:
		r.set_part(s, wear.get(s, _own_part(body, s)))
	return r


static func _own_part(body: StringName, slot: StringName) -> StringName:
	return StringName("%s_%s" % [body, "arm" if slot in [&"arm_l", &"arm_r"] else String(slot)])


func _build() -> void:
	add_child(squasher)
	squasher.add_child(upper)
	upper.position.y = HIP
	var torso := Mats.model("%s_torso" % body_id)
	upper.add_child(torso)
	_dress(torso, Vector3(0, 0.14, 0), Vector3(0, 0.42, 0))
	for s in SLOTS:
		var at := torso.get_node_or_null(String(s)) as Node3D
		var n := Node3D.new()
		n.name = s
		if s == &"legs":
			squasher.add_child(n)
			n.position = Vector3(0, LEG, 0)
		else:
			upper.add_child(n)
			n.position = at.position
		sockets[s] = n
		_home[s] = n.position
		var t := Mats.model("joint_tuft")
		(squasher if s == &"legs" else upper).add_child(t)
		t.position = n.position
		t.visible = false
		_dress(t)
		tufts[s] = t
	if torso.has_node("tail"):
		tail = Node3D.new()
		upper.add_child(tail)
		tail.position = (torso.get_node("tail") as Node3D).position
		var m := Mats.model("fox_tail")
		tail.add_child(m)
		_dress(m, Vector3(0.01, 0.03, -0.11), Vector3(0.06, 0.65, -0.60))


func _dress(n: Node, a := Vector3.ZERO, b := Vector3(0, 0.001, 0)) -> void:
	for m in Mats.meshes_in(n):
		m.material_override = Mats.plush
		m.set_instance_shader_parameter(&"core_a", a)
		m.set_instance_shader_parameter(&"core_b", b)
		meshes.append(m)
	_last_state.x = -1
	_last_look.x = -1


## Swap what is sewn into a socket. An empty id leaves a hole.
func set_part(slot: StringName, id: StringName) -> void:
	parts[slot] = id
	var s: Node3D = sockets[slot]
	for c in s.get_children():
		for m in Mats.meshes_in(c):
			meshes.erase(m)
		s.remove_child(c)
		c.queue_free()
	if slot == &"legs":
		leg_l = null
		leg_r = null
	if id == &"":
		return
	var n := Mats.model(id)
	if slot == &"arm_r":
		n.scale.x = -1.0
	s.add_child(n)
	var core: Array = CORES[Parts.info(id).slot]
	_dress(n, core[0], core[1])
	if slot == &"legs":
		leg_l = n.get_node("L")
		leg_r = n.get_node("R")


## Where a joint sits when nothing is moving, seen from the ground. Rules use this, never the animated joint:
## the sway is random, and a game that depends on it can't be repeated from its seed.
func joint_at_rest(slot: StringName) -> Vector3:
	return (_home[slot] as Vector3) + (Vector3.ZERO if slot == &"legs" else Vector3(0, HIP, 0))


## The last thing Scrap sews on: a heart, on the outside, where everyone can see it.
func wear_heart() -> void:
	var h := Mats.model("heart")
	upper.add_child(h)
	h.position = Vector3(0.01, 0.30, 0.335)
	h.rotation_degrees = Vector3(-14, 0, -6)
	h.scale = Vector3.ONE * 0.92
	_dress(h)


## Once it is only a skin on the floor there is nothing left to throw a shadow.
func lie_flat() -> void:
	if limp >= 1.0 and not _flat:
		_flat = true
		for m in meshes:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func play(id: StringName, side := 1) -> void:
	clip = id
	clip_t = 0.0
	clip_side = side


## A shove to the springs: landing, being hit, tearing something off.
func jolt(amount: float, sway := Vector2.ZERO) -> void:
	_sq_v += amount
	_bob_v += sway


func _process(dt: float) -> void:
	animate(dt)


func animate(dt: float) -> void:
	_time += dt
	flash = move_toward(flash, 0.0, dt * 6.0)
	var run := clampf(speed / 4.5, 0.0, 1.3)
	_phase += dt * (3.0 + 9.5 * run) * (1.0 if speed > 0.15 else 0.0) / sqrt(heavy)
	if speed <= 0.15:
		_phase = lerp_angle(_phase, 0.0, minf(1.0, dt * 8.0))
	var s := sin(_phase)
	var empty := 1.0 - fill
	var p := {
		y = absf(cos(_phase)) * 0.085 * minf(run, 1.0) * (1.0 - 0.5 * soaked) if speed > 0.15 else 0.0,
		squash = sin(_time * 2.1) * 0.014 + (absf(s) - 0.5) * 0.09 * minf(run, 1.0),
		lean = run * 11.0 + empty * 12.0 + soaked * 6.0,
		roll = s * 8.5 * minf(run, 1.0),
		twist = -s * 9.0 * minf(run, 1.0),
		head = Vector3(-19.0 - run * 4.0 + empty * 34.0 + soaked * 10.0 + sin(_time * 2.1 - 0.7) * 1.6, s * 5.0 * run, -s * 5.0 * run + sin(_time * 0.9) * 2.4 + empty * 9.0),
		arm_l = Vector3(-s * 42.0 * run, 0, 16.0 + 9.0 * run - empty * 14.0 + sin(_time * 2.1) * 2.0),
		arm_r = Vector3(s * 42.0 * run, 0, 16.0 + 9.0 * run - empty * 14.0 + sin(_time * 2.1) * 2.0),
		leg_l = s * 38.0 * run, leg_r = -s * 38.0 * run,
	}
	if clip != &"":
		_apply_clip(p)
	if loose and limp <= 0.0:
		_loose_t = minf(1.0, _loose_t + dt * 5.0)
		p.roll += sin(_time * 13.0) * 9.0
		p.lean += 8.0 + sin(_time * 9.3) * 8.0
		p.head += Vector3(16.0 + sin(_time * 10.1) * 12.0, sin(_time * 7.7) * 16.0, sin(_time * 12.0) * 15.0)
		p.arm_l += Vector3(sin(_time * 11.0) * 16.0, 0, 14.0)
		p.arm_r += Vector3(cos(_time * 10.0) * 16.0, 0, 14.0)
	else:
		_loose_t = maxf(0.0, _loose_t - dt * 5.0)
	# Springs give the stuffing its weight.
	_sq_v += (-_sq * 210.0 - _sq_v * 13.0) * dt
	_sq += _sq_v * dt
	_bob_v += (-_bob * 150.0 - _bob_v * 9.0) * dt
	_bob += _bob_v * dt
	_place(p, empty)
	_shade()


func _apply_clip(p: Dictionary) -> void:
	var keys: Array = CLIPS[clip]
	var a := {}
	var b := {}
	var t0 := 0.0
	var t1 := 3.0
	for k: Array in keys:
		if clip_t >= k[0]:
			t0 = k[0]
			a = k[1]
		else:
			t1 = k[0]
			b = k[1]
			break
	var t := clampf((clip_t - t0) / maxf(0.001, t1 - t0), 0.0, 1.0)
	# Ease into the wind-up, snap through the strike, settle afterwards.
	t = (1.0 - pow(1.0 - t, 2.4)) if t0 < 1.0 or t0 >= 2.0 else (1.0 - pow(1.0 - t, 3.5))
	for f: String in ["y", "squash", "lean", "roll", "twist"]:
		if a.has(f) or b.has(f):
			var rest: float = 0.0 if f != "twist" else p[f]
			p[f] = lerpf(a.get(f, rest), b.get(f, rest if t1 < 3.0 or not keys[-1][0] == 3.0 else rest), t) + (p[f] * 0.3 if f != "twist" else 0.0)
	if a.has("legs") or b.has("legs"):
		var l := lerpf(a.get("legs", 0.0), b.get("legs", 0.0), t)
		p.leg_l = l
		p.leg_r = l
	if a.has("head") or b.has("head"):
		p.head = (a.get("head", p.head) as Vector3).lerp(b.get("head", p.head), t)
	var work := "arm_r" if clip_side > 0 else "arm_l"
	var rest_arm := "arm_l" if clip_side > 0 else "arm_r"
	for pair: Array in [["arm", work], ["other", rest_arm], ["arm_l", "arm_l"], ["arm_r", "arm_r"]]:
		if a.has(pair[0]) or b.has(pair[0]):
			p[pair[1]] = (a.get(pair[0], p[pair[1]]) as Vector3).lerp(b.get(pair[0], p[pair[1]]), t)
	if clip_side < 0 and (a.has("arm") or b.has("arm")):
		p.twist = -p.twist


func _place(p: Dictionary, empty: float) -> void:
	var sq: float = clampf(p.squash + _sq, -0.45, 0.55)
	var tall := (1.0 - sq) * (1.0 - 0.13 * empty)
	var wide := (1.0 + sq * 0.62) * (1.0 - 0.17 * empty)
	if limp > 0.0:
		var k := 1.0 - pow(1.0 - limp, 3.0)
		tall = lerpf(tall, 0.24, k)
		wide = lerpf(wide, 1.18, k)
		p.lean = lerpf(p.lean, 34.0, k)
		p.roll = lerpf(p.roll, 16.0, k)
		p.head = (p.head as Vector3).lerp(Vector3(52, 22, 30), k)
		p.arm_l = (p.arm_l as Vector3).lerp(Vector3(18, 0, 82), k)
		p.arm_r = (p.arm_r as Vector3).lerp(Vector3(30, 0, 74), k)
		p.leg_l = lerpf(p.leg_l, 62.0, k)
		p.leg_r = lerpf(p.leg_r, 48.0, k)
	if sit > 0.0:
		p.lean = lerpf(p.lean, 4.0, sit)
		p.roll = lerpf(p.roll, -7.0, sit)
		p.twist = lerpf(p.twist, 0.0, sit)
		p.head = (p.head as Vector3).lerp(Vector3(3.0 + sin(_time * 1.3) * 1.5, 13, 15), sit)
		p.arm_l = (p.arm_l as Vector3).lerp(Vector3(16, 0, 14), sit)
		p.arm_r = (p.arm_r as Vector3).lerp(Vector3(20, 0, 12), sit)
		p.leg_l = lerpf(p.leg_l, 84.0, sit)
		p.leg_r = lerpf(p.leg_r, 77.0, sit)
	squasher.scale = Vector3(wide, tall, wide)
	squasher.position.y = p.y + hop - 0.25 * sit
	squasher.rotation_degrees.z = p.roll * 0.45
	upper.rotation_degrees = Vector3(p.lean + _bob.y * 40.0, p.twist, p.roll * 0.55 + _bob.x * 40.0)
	var head: Vector3 = p.head
	(sockets[&"head"] as Node3D).rotation_degrees = Vector3(head.x + _bob.y * 60.0, head.y, head.z + _bob.x * 60.0)
	(sockets[&"arm_l"] as Node3D).basis = _arm(p.arm_l, 1.0)
	(sockets[&"arm_r"] as Node3D).basis = _arm(p.arm_r, -1.0)
	if leg_l:
		leg_l.rotation_degrees.x = -p.leg_l
		leg_r.rotation_degrees.x = -p.leg_r
	if tail:
		tail.rotation_degrees = Vector3(-6.0 + sin(_time * 1.7) * 7.0 - p.lean * 0.6, sin(_time * 1.3) * 16.0 - p.twist * 0.35, 0)
	# A loose toy comes apart at the joints and the stuffing shows.
	var gape := (_loose_t * (0.055 + 0.018 * sin(_time * 14.0)) + gaping * 0.030) * (1.0 - limp)
	(sockets[&"head"] as Node3D).position = _home[&"head"] + Vector3(0, gape * 1.35, 0)
	(sockets[&"arm_l"] as Node3D).position = _home[&"arm_l"] + Vector3(gape, 0, 0)
	(sockets[&"arm_r"] as Node3D).position = _home[&"arm_r"] - Vector3(gape, 0, 0)
	for s: StringName in tufts:
		var open: bool = _loose_t > 0.02 or gaping > 0.02 or parts[s] == &""
		var t: Node3D = tufts[s]
		t.visible = open
		if open:
			t.scale = Vector3.ONE * (1.0 if parts[s] == &"" else 0.35 + 0.65 * maxf(_loose_t, gaping * 0.7))


func _arm(a: Vector3, side: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(-a.y * side)) * Basis(Vector3.RIGHT, deg_to_rad(-a.x)) * Basis(Vector3.BACK, deg_to_rad(a.z * side * 0.75))


func _shade() -> void:
	var state := Vector4(snappedf(fill, 0.01), snappedf(soaked, 0.02), snappedf(burning, 0.02), snappedf(flash, 0.02))
	var look := Vector4(snappedf(_loose_t * (0.45 + 0.4 * sin(_time * 8.0)) * (1.0 - limp), 0.02), snappedf(glow, 0.02), 0.0, 0.0)
	if state != _last_state:
		_last_state = state
		for m in meshes:
			m.set_instance_shader_parameter(&"state", state)
	if look != _last_look:
		_last_look = look
		for m in meshes:
			m.set_instance_shader_parameter(&"look", look)
