class_name Hud
extends CanvasLayer
## What the player sees over the world: a heart that empties, a paper doll, and very little else.

var heart := HeartGauge.new()
var doll := PaperDoll.new()
var ribbon := BossRibbon.new()
var prompt := KeyPrompt.new()
var card := PartCard.new()
var line := UiKit.label("", 42, UiKit.CREAM, true)
var fray := ColorRect.new()
var threads := LooseThreads.new()
var gone := StitchText.new()

var _lines: Array = []
var _line_left := 0.0
var _line_fade := 0.0
var _hurt := 0.0
var _was := 100.0
var _root := Control.new()
var _shown := 1.0


func _ready() -> void:
	layer = 5
	fray.set_anchors_preset(Control.PRESET_FULL_RECT)
	fray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fray.material = Mats.shader("fray", {"noise_tex": Mats.noise})
	add_child(fray)
	add_child(threads)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	for c: Control in [heart, doll, ribbon, prompt, card]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(c)
	add_child(line)
	add_child(gone)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gone.write("You came apart.", 15.0, UiKit.RED)
	gone.visible = false
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	heart.position = Vector2(46, s.y - 226)
	doll.position = Vector2(s.x - 352, s.y - 390)
	ribbon.position = Vector2(s.x / 2.0, 74)
	line.size = Vector2(1240, 120)
	line.position = Vector2((s.x - 1240) / 2.0, s.y - 250)
	gone.size = Vector2(s.x, 120)
	gone.position = Vector2(0, s.y * 0.20)
	threads.span(s)


func show_all(on: bool, seconds := 0.5) -> void:
	create_tween().tween_property(_root, "modulate:a", 1.0 if on else 0.0, seconds)


## One or more lines of narration, one after another.
func tell(lines: Array) -> void:
	_lines.append_array(lines)


func hush() -> void:
	_lines.clear()
	_line_left = minf(_line_left, 0.4)


func telling() -> bool:
	return _line_left > 0.0 or not _lines.is_empty()


## The line on screen now, if there is one.
func said() -> String:
	return line.text if _line_left > 0.0 else ""


func came_apart(on: bool) -> void:
	gone.visible = on
	if on:
		hush()
		gone.sewn = 1.0
		gone.modulate.a = 0.0
		var t := create_tween()
		t.tween_property(gone, "modulate:a", 1.0, 0.35)
		t.tween_interval(1.0)
		t.tween_property(gone, "sewn", 0.0, 1.1)


func part_lost(slot: StringName, _id: StringName) -> void:
	doll.refresh()
	doll.shout(slot, UiKit.RED)


func part_sewn(slot: StringName, _id: StringName) -> void:
	doll.refresh()
	doll.shout(slot, UiKit.GOLD)


func _process(dt: float) -> void:
	_narrate(dt)
	var p := Game.player
	if p == null or not is_instance_valid(p):
		return
	if p.stuffing < _was - 2.0:
		_hurt = minf(1.0, _hurt + (_was - p.stuffing) * 0.05)
	_was = p.stuffing
	_hurt = move_toward(_hurt, 0.0, dt * 1.8)
	var low := clampf(1.0 - p.stuffing / float(Balance.data.player.low), 0.0, 1.0) if not p.dead else 1.0
	if p.whole:
		low = 0.0
	_shown = lerpf(_shown, low, minf(1.0, dt * 3.0))
	(fray.material as ShaderMaterial).set_shader_parameter(&"k", _shown)
	(fray.material as ShaderMaterial).set_shader_parameter(&"hurt", _hurt)
	threads.k = _shown
	heart.level = p.fraction()
	heart.rush = p.unravel > 0.0 or p.burn > 0.0
	heart.still = p.safe or p.whole or Game.cutscene
	doll.watch(p)
	_prompt_for(p)


func _narrate(dt: float) -> void:
	if _line_left > 0.0:
		_line_left -= dt
	elif not _lines.is_empty() and _line_fade <= 0.01:
		line.text = _lines.pop_front()
		_line_left = 2.1 + line.text.length() * 0.042
	_line_fade = move_toward(_line_fade, 1.0 if _line_left > 0.0 else 0.0, dt * 1.9)
	line.modulate.a = _line_fade


func _prompt_for(p: Player) -> void:
	prompt.visible = false
	card.visible = false
	if p.dead or Game.cutscene or Game.camera == null or p.mode == Player.Mode.RIP:
		return
	var at := Vector3.INF
	if p.mode == Player.Mode.HELD:
		at = p.global_position + Vector3(1.3, 0, 1.3)
		prompt.say("", "Struggle", float(p.mash) / float(Balance.data.player.mash_needed))
	elif p.loose_in_reach():
		var e := p.loose_in_reach()
		at = e.global_position + Vector3(0, 1.65 * e.size + 0.5, 0)
		prompt.say("E", "Rip", -1.0)
	elif p.over:
		at = p.global_position + Vector3(0, 2.25, 0)
		prompt.say("E", "Hold to sew", p.sew_t / float(Balance.data.sew.time) if p.mode == Player.Mode.SEW else -1.0)
		card.visible = p.over.id != &"heart"
		if card.visible:
			card.compare(p)
	if at.is_finite():
		prompt.visible = true
		prompt.position = Game.camera.unproject_position(at)
		var side := prompt.position + Vector2(prompt.wide() + 26, -card.size.y / 2.0)
		if side.x + card.size.x > _root.size.x - 20:
			side.x = prompt.position.x - 56 - card.size.x
		card.position = side.clamp(Vector2(20, 20), _root.size - card.size - Vector2(20, 20))


# =================================================================== the heart

class HeartGauge:
	extends Control
	var level := 1.0
	var rush := false
	var still := false
	var _shown := 1.0
	var _t := 0.0
	var _outer := PackedVector2Array()
	var _inner := PackedVector2Array()
	var _rim: Array[PackedVector2Array] = []

	func _ready() -> void:
		size = Vector2(190, 184)
		pivot_offset = Vector2(95, 96)
		_outer = _heart(5.25, 72)
		_inner = _heart(4.25, 72)
		var mid := _heart(4.78, 30)
		for i in mid.size():
			var a := mid[(i + 1) % mid.size()] - mid[i - 1]
			var n := a.normalized().orthogonal() * 7.5
			var lean := a.normalized() * 3.0
			_rim.append(PackedVector2Array([mid[i] - n - lean, mid[i] + n + lean]))

	func _heart(k: float, n: int) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in n:
			var t := TAU * i / n
			var wob := 1.0 + 0.022 * sin(3.0 * t + 1.0)
			var x := 16.0 * pow(sin(t), 3.0)
			var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
			out.append(Vector2(95, 88) + Vector2(x, y) * k * wob)
		return out

	func _process(dt: float) -> void:
		_t += dt
		_shown = lerpf(_shown, level, minf(1.0, dt * 7.0))
		var beat := pow(maxf(0.0, sin(_t * (3.2 + 5.0 * clampf(1.0 - level * 4.0, 0.0, 1.0)))), 8.0)
		scale = Vector2.ONE * (1.0 + beat * (0.02 + 0.09 * clampf(1.0 - level * 4.0, 0.0, 1.0)))
		queue_redraw()

	func _draw() -> void:
		var drop := PackedVector2Array()
		for p in _outer:
			drop.append(p + Vector2(3, 8))
		draw_colored_polygon(drop, Color(0, 0, 0, 0.45))
		draw_colored_polygon(_outer, Color("#8C2038"))
		draw_colored_polygon(_inner, Color("#230A14"))
		# Stuffing, with a soft lumpy surface.
		var top := lerpf(158.0, 36.0, _shown)
		var sea := PackedVector2Array([Vector2(0, 200)])
		for i in 25:
			var x := 7.9 * i
			sea.append(Vector2(x, top - absf(sin(x * 0.075 + 0.6)) * 9.0 + sin(_t * 1.6 + x * 0.05) * 1.8))
		sea.append(Vector2(190, 200))
		for part in Geometry2D.intersect_polygons(_inner, sea):
			if part.size() >= 3:
				draw_colored_polygon(part, Color("#FFF3DA"))
		for i in 9:
			var c := Vector2(44 + (i * 37) % 104, 58 + (i * 29) % 84)
			if c.y > top + 14.0 and Geometry2D.is_point_in_polygon(c + Vector2(0, 10), _inner) and Geometry2D.is_point_in_polygon(c + Vector2(12, 4), _inner):
				draw_arc(c, 9.0, 0.5, 2.7, 9, Color("#DCC6A2"), 2.6, true)
		draw_polyline(_inner + PackedVector2Array([_inner[0]]), Color("#5B1226"), 3.0, true)
		for i in _rim.size():
			draw_line(_rim[i][0] + Vector2(1, 2), _rim[i][1] + Vector2(1, 2), Color(0, 0, 0, 0.4), 4.0, true)
			draw_line(_rim[i][0], _rim[i][1], UiKit.GOLD if i % 2 else Color("#F3D58E"), 3.6, true)
		# What is leaving.
		if not still:
			for i in (7 if rush else 3):
				var k := fmod(_t * (1.3 if rush else 0.55) + i / (7.0 if rush else 3.0), 1.0)
				draw_circle(Vector2(95 + sin(i * 2.4 + k * 3.0) * 7.0, 172 + k * 34.0), 4.6 * (1.0 - k) + 1.0, Color(1.0, 0.95, 0.85, 1.0 - k))


# =================================================================== the paper doll

class PaperDoll:
	extends Control
	const AT := {&"head": Vector2(46, 104), &"arm_r": Vector2(30, 212), &"arm_l": Vector2(270, 212), &"legs": Vector2(150, 348)}
	var _view := SubViewport.new()
	var _rig: PlushRig
	var _pic := TextureRect.new()
	var _worn := {}
	var _st := {}
	var _cool := {}
	var _shout := {}
	var _dirty := true

	func _ready() -> void:
		size = Vector2(300, 380)
		_view.size = Vector2i(300, 360)
		_view.own_world_3d = true
		_view.transparent_bg = true
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_view)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0, 0, 0, 0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(1.0, 0.93, 0.86)
		env.ambient_light_energy = 0.75
		var cam := Camera3D.new()
		cam.environment = env
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 2.46
		cam.position = Vector3(0, 1.065, 4)
		_view.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-38, 24, 0)
		sun.light_energy = 0.8
		_view.add_child(sun)
		_pic.texture = _view.get_texture()
		_pic.position = Vector2(0, 6)
		_pic.size = Vector2(300, 360)
		_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic.material = Mats.shader("paper")
		_pic.show_behind_parent = true
		add_child(_pic)

	func refresh() -> void:
		_dirty = true

	func shout(slot: StringName, c: Color) -> void:
		_shout[slot] = [1.0, c]

	func watch(p: Player) -> void:
		for s in PlushRig.SLOTS:
			if _worn.get(s, &"-") != p.rig.parts[s]:
				_worn[s] = p.rig.parts[s]
				_dirty = true
			_st[s] = p.stitches[s] / float(Balance.data.stitches.max)
			var d: Dictionary = Balance.data.acts[Parts.info(_worn[s]).act]
			_cool[s] = clampf(p.cool[s] / maxf(0.01, float(d.cooldown)), 0.0, 1.0)
		if _dirty:
			_dirty = false
			_redress()
		queue_redraw()

	func _redress() -> void:
		if _rig:
			_rig.queue_free()
		_rig = PlushRig.make(&"scrap", _worn.duplicate())
		_view.add_child(_rig)
		_rig.set_process(false)
		_rig.animate(0.0)
		(_rig.sockets[&"arm_l"] as Node3D).basis = _rig._arm(Vector3(12, 0, 74), 1.0)
		(_rig.sockets[&"arm_r"] as Node3D).basis = _rig._arm(Vector3(12, 0, 74), -1.0)
		(_rig.sockets[&"head"] as Node3D).rotation_degrees = Vector3(-2, 0, 0)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE

	func _process(dt: float) -> void:
		for s: StringName in _shout.keys():
			_shout[s][0] -= dt * 0.8
			if _shout[s][0] <= 0.0:
				_shout.erase(s)

	func _draw() -> void:
		for s: StringName in AT:
			if not _worn.has(s):
				continue
			var at: Vector2 = AT[s]
			var id: StringName = _worn[s]
			var none: bool = Parts.info(id).act == &"none"
			if _shout.has(s):
				var k: float = _shout[s][0]
				var c: Color = _shout[s][1]
				c.a = k
				draw_arc(at, 30.0 + 44.0 * (1.0 - k), 0, TAU, 40, c, 5.0, true)
			UiKit.key(self, at, {&"head": "Q", &"legs": "SPACE", &"arm_r": "LMB", &"arm_l": "RMB"}[s], 0.40 if none else 1.0, _cool.get(s, 0.0))
			if Parts.is_bare(id):
				continue
			var st: float = _st[s]
			var forever: bool = Parts.info(id).get("eternal", false)
			var tone := UiKit.GOLD if st > 0.35 else UiKit.RED
			for i in 10:
				var a := at + Vector2(-36 + i * 8.0, 33)
				var on := forever or i < int(ceil(st * 10.0))
				draw_line(a + Vector2(0, 1.5), a + Vector2(4.6, -3.5), Color(0, 0, 0, 0.5), 4.4, true)
				draw_line(a, a + Vector2(4.6, -5.0), tone if on else Color(0.35, 0.26, 0.28, 0.8), 3.2, true)


# =================================================================== the ribbon

class BossRibbon:
	extends Control
	const WIDE := 980.0
	var who: Favourite
	var _k := 0.0
	var _t := 0.0
	var _shown := 0.0
	var _name := StitchText.new()
	var _satin := ColorRect.new()

	func _ready() -> void:
		_satin.size = Vector2(WIDE + 100.0, 120)
		_satin.position = Vector2(-WIDE / 2.0, -60)
		_satin.material = Mats.shader("ribbon", {"box": _satin.size, "wide": WIDE})
		_satin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_satin.show_behind_parent = true
		add_child(_satin)
		_name.write("The Favourite", 5.2, UiKit.GOLD)
		_name.size = Vector2(WIDE, 40)
		_name.position = Vector2(-WIDE / 2.0, -58)
		add_child(_name)

	func _process(dt: float) -> void:
		_t += dt
		var there := is_instance_valid(who) and not who.dead
		_shown = move_toward(_shown, 1.0 if there else 0.0, dt * 1.6)
		if there:
			_k = move_toward(_k, who.fraction(), dt * (0.9 if _k < who.fraction() else 0.45))
		visible = _shown > 0.0
		modulate.a = _shown
		if not there and _shown <= 0.0:
			_k = 0.0
		if visible:
			(_satin.material as ShaderMaterial).set_shader_parameter(&"k", _k)

	## The bow, at the end that is still whole.
	func _draw() -> void:
		var o := Vector2(-WIDE / 2.0 - 6, 2)
		for s: float in [-1.0, 1.0]:
			draw_colored_polygon(PackedVector2Array([o + Vector2(3 * s, 6), o + Vector2(34 * s, 46), o + Vector2(18 * s, 50), o + Vector2(-2 * s, 10)]), Color("#1B3A86"))
			var loop := PackedVector2Array()
			for i in 17:
				var a := TAU * i / 16.0
				loop.append(o + Vector2((1.0 - cos(a)) * 27.0 * s, sin(a) * (17.0 + 5.0 * (1.0 - cos(a)))))
			draw_colored_polygon(loop.slice(0, 16), Color("#2A55B4"))
			draw_polyline(loop, Color("#8FB0F2"), 2.0, true)
		draw_circle(o, 11.0, Color("#3F6CD0"))
		draw_arc(o, 8.0, 3.4, 5.4, 9, Color("#D2E0FF"), 2.0, true)


# =================================================================== prompts

class KeyPrompt:
	extends Control
	var _key := "E"
	var _text := ""
	var _k := -1.0
	var _t := 0.0
	var _label := UiKit.label("", 26)

	func _ready() -> void:
		_label.position = Vector2(34, -19)
		add_child(_label)

	func say(key: String, text: String, k: float) -> void:
		_key = key
		_text = text
		_k = k
		_label.text = text
		_label.reset_size()
		_label.position = Vector2(42.0 if key != "" else -_label.size.x / 2.0, -_label.size.y / 2.0)

	func wide() -> float:
		return 42.0 + _label.size.x

	func _process(dt: float) -> void:
		_t += dt
		if visible:
			queue_redraw()

	func _draw() -> void:
		if _key != "":
			UiKit.key(self, Vector2(0, 0), _key, 1.0, 0.0, 1.0 + 0.07 * sin(_t * 8.0))
		if _k >= 0.0:
			var at := Vector2.ZERO if _key != "" else Vector2(0, 34)
			if _key != "":
				var n := 16
				for i in n:
					var a := -PI / 2.0 + TAU * i / n
					var on := float(i) / n < _k
					draw_line(at + Vector2.from_angle(a) * 32.0, at + Vector2.from_angle(a + 0.24) * 32.0, UiKit.GOLD if on else Color(0, 0, 0, 0.5), 5.0, true)
			else:
				for i in 12:
					draw_line(at + Vector2(-70 + i * 12, 0), at + Vector2(-63 + i * 12, -4), UiKit.GOLD if float(i) / 12.0 < _k else Color(0, 0, 0, 0.55), 5.0, true)


# =================================================================== the card

class PartCard:
	extends PanelContainer
	## What this part does, against what is there now.
	var _name := UiKit.label("", 27, UiKit.GOLD)
	var _does := UiKit.label("", 21)
	var _old := UiKit.label("", 20, UiKit.DIM)
	var _old_does := UiKit.label("", 19, UiKit.DIM, true)
	var _key := Pips.new()
	var _new_pips := Pips.new()
	var _old_pips := Pips.new()

	func _ready() -> void:
		var felt := UiKit.Felt.new(Color("#2B1522", 0.95))
		felt.set_content_margin_all(20)
		add_theme_stylebox_override(&"panel", felt)
		var v := VBoxContainer.new()
		v.add_theme_constant_override(&"separation", 4)
		var top := HBoxContainer.new()
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_key.custom_minimum_size = Vector2(56, 44)
		top.add_child(_name)
		top.add_child(_key)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(330, 10)
		_new_pips.custom_minimum_size = Vector2(0, 16)
		_old_pips.custom_minimum_size = Vector2(0, 16)
		for c: Control in [top, _does, _new_pips, gap, _old, _old_does, _old_pips]:
			v.add_child(c)
			if c is Label:
				(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_child(v)

	func compare(p: Player) -> void:
		var slot := p.sew_slot if p.mode == Player.Mode.SEW else p.slot_for(p.over.id)
		var now := Parts.info(p.over.id)
		var was := Parts.info(p.rig.parts[slot])
		_name.text = String(now.name)
		_does.text = String(now.does) + "."
		_old.text = "In place of " + String(was.name).to_lower()
		_old_does.text = String(was.does) + "."
		_key.key = {&"head": "Q", &"legs": "SPACE", &"arm_r": "LMB", &"arm_l": "RMB"}.get(slot, "E")
		_new_pips.show_stitches(p.over.stitches / 100.0, UiKit.GOLD)
		_old_pips.visible = not Parts.is_bare(p.rig.parts[slot])
		_old_pips.show_stitches(p.stitches[slot] / 100.0, UiKit.DIM)
		_key.queue_redraw()
		reset_size()


## A row of remaining stitches, or the button a part would answer to.
class Pips:
	extends Control
	var key := ""
	var _k := 1.0
	var _tone := UiKit.GOLD

	func show_stitches(k: float, tone: Color) -> void:
		_k = k
		_tone = tone
		queue_redraw()

	func _draw() -> void:
		if key != "":
			UiKit.key(self, Vector2(size.x - (46 if key == "SPACE" else 24), 20), key, 1.0, 0.0, 0.92)
			return
		for i in 20:
			draw_line(Vector2(2 + i * 11.0, 12), Vector2(8 + i * 11.0, 5), _tone if i < int(ceil(_k * 20.0)) else Color(0.42, 0.32, 0.34, 0.7), 3.4, true)


# =================================================================== the edges

## Threads hanging in from the edge of the screen as Scrap runs low. One mesh; threads.gdshader moves it.
class LooseThreads:
	extends MeshInstance2D
	const TONES: Array[Color] = [Color("#CDB593"), Color("#A98B6C"), Color("#8E4A4C"), Color("#C9A25A"), Color("#6E5A66")]
	const COUNT := 230
	const STEPS := 9
	var k := 0.0:
		set(v):
			k = v
			visible = v > 0.02
			if visible:
				(material as ShaderMaterial).set_shader_parameter(&"k", v)

	func _init() -> void:
		material = Mats.shader("threads")
		visible = false

	func span(s: Vector2) -> void:
		var v := PackedVector2Array()
		var uv := PackedVector2Array()
		var c := PackedColorArray()
		var ix := PackedInt32Array()
		var around := (s.x + s.y) * 2.0
		for i in COUNT:
			var a := fposmod(i * 0.61803399 + 0.13 * sin(i * 7.7), 1.0) * around
			var at := Vector2(a, 0)
			if a >= s.x * 2.0 + s.y:
				at = Vector2(0, a - s.x * 2.0 - s.y)
			elif a >= s.x + s.y:
				at = Vector2(a - s.x - s.y, s.y)
			elif a >= s.x:
				at = Vector2(s.x, a - s.x)
			for j in STEPS:
				for side: float in [-1.0, 1.0]:
					v.append(at)
					uv.append(Vector2(j / float(STEPS - 1), side))
					c.append(TONES[i % TONES.size()])
				if j > 0:
					var n := v.size()
					ix.append_array([n - 4, n - 3, n - 2, n - 3, n - 1, n - 2])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh = m
		(material as ShaderMaterial).set_shader_parameter(&"screen", s)
