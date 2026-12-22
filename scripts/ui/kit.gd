class_name UiKit
## Colours, type and buttons shared by every screen.

const CREAM := Color("#F6E7CB")
const RED := Color("#D8344A")
const GOLD := Color("#EBBE55")
const DARK := Color("#170D16")
const DIM := Color("#B9A58E")

static var _serif: SystemFont
static var _italic: SystemFont


static func serif(italic := false) -> SystemFont:
	if _serif == null:
		for i in 2:
			var f := SystemFont.new()
			f.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Palatino", "DejaVu Serif", "Times New Roman", "serif"])
			f.font_italic = i == 1
			f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			if i == 0:
				_serif = f
			else:
				_italic = f
	return _italic if italic else _serif


static func forget() -> void:
	_serif = null
	_italic = null


static func label(text: String, size: int, colour := CREAM, italic := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", serif(italic))
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", colour)
	l.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override(&"shadow_offset_y", 2)
	l.add_theme_constant_override(&"shadow_outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(340, 58)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override(&"font", serif())
	b.add_theme_font_size_override(&"font_size", 26)
	for pair: Array in [[&"font_color", CREAM], [&"font_hover_color", Color.WHITE], [&"font_pressed_color", GOLD], [&"font_focus_color", Color.WHITE]]:
		b.add_theme_color_override(pair[0], pair[1])
	for s: Array in [[&"normal", Color("#3A1B2C"), false], [&"hover", Color("#5B2238"), true], [&"pressed", Color("#2A1220"), true], [&"focus", Color("#5B2238"), true]]:
		b.add_theme_stylebox_override(s[0], Felt.new(s[1], s[2]))
	b.pressed.connect(func() -> void: Sfx.ui(&"stitch", -4.0))
	b.pressed.connect(on_press)
	b.mouse_entered.connect(func() -> void: Sfx.ui(&"pat", -16.0, 1.5))
	return b


## A patch of felt with a running stitch round its edge.
class Felt:
	extends StyleBox
	var fill: Color
	var bright: bool

	func _init(c: Color, b := false) -> void:
		fill = c
		bright = b
		set_content_margin_all(14)

	func _draw(ci: RID, rect: Rect2) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.set_corner_radius_all(14)
		box.shadow_color = Color(0, 0, 0, 0.45)
		box.shadow_size = 8
		box.shadow_offset = Vector2(0, 4)
		box.draw(ci, rect)
		UiKit.dashes(ci, rect.grow(-7), GOLD if bright else Color("#C9964A"), 2.6)


## A line of stitches to slide a button along.
class Slide:
	extends HSlider

	func _init() -> void:
		custom_minimum_size = Vector2(340, 40)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		max_value = 1.0
		step = 0.05
		for s: StringName in [&"slider", &"grabber_area", &"grabber_area_highlight"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		var none := ImageTexture.create_from_image(Image.create_empty(34, 34, false, Image.FORMAT_RGBA8))
		for i: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
			add_theme_icon_override(i, none)
		value_changed.connect(func(_v: float) -> void: queue_redraw())

	func _draw() -> void:
		var y := size.y / 2.0
		var at := Vector2(17.0 + (size.x - 34.0) * ratio, y)
		for i in 26:
			var a := Vector2(size.x * (i + 0.18) / 26.0, y)
			var b := Vector2(size.x * (i + 0.80) / 26.0, y)
			draw_line(a + Vector2(0, 2), b + Vector2(0, 2), Color(0, 0, 0, 0.5), 4.0, true)
			draw_line(a, b, GOLD if b.x < at.x else Color(0.45, 0.35, 0.37), 3.4, true)
		draw_circle(at + Vector2(0, 4), 16.0, Color(0, 0, 0, 0.5), true, -1.0, true)
		draw_circle(at, 16.0, Color("#A92740"), true, -1.0, true)
		draw_circle(at, 11.5, RED, true, -1.0, true)
		draw_arc(at, 13.6, 3.3, 5.3, 12, Color("#FF9AA6"), 2.0, true)
		for d: Vector2 in [Vector2(-3.6, -3.6), Vector2(3.6, -3.6), Vector2(-3.6, 3.6), Vector2(3.6, 3.6)]:
			draw_circle(at + d, 2.0, Color("#4A0F1C"), true, -1.0, true)
		draw_line(at + Vector2(-3.6, -3.6), at + Vector2(3.6, 3.6), CREAM, 1.8, true)
		draw_line(at + Vector2(3.6, -3.6), at + Vector2(-3.6, 3.6), CREAM, 1.8, true)


static func dashes(ci: RID, r: Rect2, c: Color, w: float) -> void:
	var per := 13.0
	for side: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var n := maxi(1, int(a.distance_to(b) / per))
		for i in n:
			RenderingServer.canvas_item_add_line(ci, a.lerp(b, (i + 0.2) / n), a.lerp(b, (i + 0.8) / n), c, w, true)


## A felt key cap, or a mouse with the right button lit. wait is how much of its cooldown is left.
static func key(on: CanvasItem, at: Vector2, what: String, bright := 1.0, wait := 0.0, grow := 1.0) -> void:
	var a := bright
	var face := Color("#F2DFBE", a).darkened(0.45 * wait)
	var ink := Color("#3A1B2C", a)
	if what in ["LMB", "RMB"]:
		var w := 17.0 * grow
		var h := 23.0 * grow
		_blob(on, at + Vector2(0, 4), w + 3, h + 3, Color(0, 0, 0, 0.45 * a))
		_blob(on, at, w + 2.5, h + 2.5, ink)
		_blob(on, at, w, h, face)
		var s := -1.0 if what == "LMB" else 1.0
		var lit := PackedVector2Array([at + Vector2(1.5 * s, -2)])
		for i in 9:
			var t := PI / 2.0 * i / 8.0
			lit.append(at + Vector2(s * (1.5 + (w - 1.5) * sin(t)), -h * cos(t) * 0.98 + (-2.0) * (1.0 - cos(t))))
		on.draw_colored_polygon(lit, Color("#D8344A", a).darkened(0.5 * wait))
		on.draw_line(at + Vector2(-w, -2), at + Vector2(w, -2), ink, 2.0)
		on.draw_line(at + Vector2(0, -h), at + Vector2(0, -2), ink, 2.0)
	else:
		var size := (Vector2(44, 40) if what.length() == 1 else Vector2(92, 34)) * grow
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(9)
		box.bg_color = Color(0, 0, 0, 0.45 * a)
		box.draw(on.get_canvas_item(), Rect2(at - size / 2 + Vector2(0, 5), size))
		box.bg_color = face
		box.border_color = ink
		box.set_border_width_all(2)
		box.draw(on.get_canvas_item(), Rect2(at - size / 2, size))
		dashes(on.get_canvas_item(), Rect2(at - size / 2, size).grow(-5), Color("#B4793C", a * 0.9), 1.6)
		var f := serif()
		var px := int((25 if what.length() == 1 else 17) * grow)
		var tw := f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		on.draw_string(f, at + Vector2(-tw / 2.0, px * 0.36), what, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


static func _blob(on: CanvasItem, at: Vector2, w: float, h: float, c: Color) -> void:
	var p := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		p.append(at + Vector2(cos(t) * w, sin(t) * h))
	on.draw_colored_polygon(p, c)
