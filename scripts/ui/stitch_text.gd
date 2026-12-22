class_name StitchText
extends Control
## Titles embroidered by hand: each letter is a few strokes, sewn in running stitch.

const GLYPHS := {
	"A": "0,6 2,0 4,6|.75,4 3.25,4", "B": "0,0 0,6|0,0 2.4,0 3.3,.6 3.3,2.2 2.4,2.9 0,2.9|2.4,2.9 3.6,3.6 3.6,5.3 2.6,6 0,6",
	"C": "3.8,1 3,.2 2,0 .9,.4 .2,1.6 0,3 .2,4.4 .9,5.6 2,6 3,5.8 3.8,5", "D": "0,0 0,6 1.8,6 3.2,5.2 3.8,3 3.2,.8 1.8,0 0,0",
	"E": "3.4,0 0,0 0,6 3.5,6|0,2.9 2.7,2.9", "F": "3.4,0 0,0 0,6|0,2.9 2.6,2.9", "G": "3.8,1 3,.2 2,0 .9,.4 .2,1.6 0,3 .2,4.4 .9,5.6 2,6 3.2,5.7 3.9,4.8 3.9,3.2 2.4,3.2",
	"H": "0,0 0,6|3.8,0 3.8,6|0,2.9 3.8,2.9", "I": "0,0 0,6", "J": "2.6,0 2.6,4.8 1.9,5.8 .9,6 0,5.2", "K": "0,0 0,6|3.6,0 0,3.4|1.2,2.5 3.8,6", "L": "0,0 0,6 3.2,6",
	"M": "0,6 0,0 2.2,3.6 4.4,0 4.4,6", "N": "0,6 0,0 3.8,6 3.8,0", "O": "2,0 .9,.4 .2,1.6 0,3 .2,4.4 .9,5.6 2,6 3.1,5.6 3.8,4.4 4,3 3.8,1.6 3.1,.4 2,0",
	"P": "0,6 0,0 2.5,0 3.5,.7 3.5,2.4 2.5,3.2 0,3.2", "Q": "2,0 .9,.4 .2,1.6 0,3 .2,4.4 .9,5.6 2,6 3.1,5.6 3.8,4.4 4,3 3.8,1.6 3.1,.4 2,0|2.6,4.4 4.1,6.4",
	"R": "0,6 0,0 2.5,0 3.5,.7 3.5,2.3 2.5,3.1 0,3.1|1.9,3.1 3.8,6", "S": "3.5,.9 2.7,.1 1.6,0 .5,.4 .2,1.4 .7,2.5 1.9,3 3.2,3.5 3.7,4.6 3.3,5.6 2.1,6 .9,5.9 0,5",
	"T": "0,0 4,0|2,0 2,6", "U": "0,0 0,4.2 .5,5.5 1.9,6 3.3,5.5 3.8,4.2 3.8,0", "V": "0,0 2,6 4,0", "W": "0,0 1.3,6 2.7,1.6 4.1,6 5.4,0", "X": "0,0 3.8,6|3.8,0 0,6",
	"Y": "0,0 2,2.9 4,0|2,2.9 2,6", "Z": "0,0 3.8,0 0,6 3.8,6", ".": "0,5.8 0,6", ",": "0,5.6 -.3,6.8", "'": "0,0 -.1,1.3", "-": "0,3.2 1.8,3.2",
}

var text := "":
	set(v):
		text = v
		_lay()
		queue_redraw()
var letter := 10.0
var gap := 1.6
var weight := 0.42
var colour := Color("#D8344A")
## How much of it has been sewn so far, for titles that stitch themselves in.
var sewn := 1.0:
	set(v):
		sewn = v
		(material as ShaderMaterial).set_shader_parameter(&"sewn", v)

var _stitches: Array[PackedVector2Array] = []
var _wide := 0.0
var _mesh: ArrayMesh


func _init() -> void:
	material = Mats.shader("stitches")
	mouse_filter = MOUSE_FILTER_IGNORE


func write(t: String, size_: float, c: Color) -> StitchText:
	letter = size_
	colour = c
	text = t
	return self


func _lay() -> void:
	_stitches.clear()
	var x := 0.0
	for ch in text.to_upper():
		if not GLYPHS.has(ch):
			x += 2.6 * letter
			continue
		var wide := 0.0
		for stroke: String in GLYPHS[ch].split("|"):
			var pts: Array[Vector2] = []
			for p in stroke.split(" "):
				var c := p.split(",")
				pts.append(Vector2(float(c[0]), float(c[1])))
				wide = maxf(wide, float(c[0]))
			_sew(pts, x)
		x += (wide + gap) * letter
	_wide = maxf(0.0, x - gap * letter)
	custom_minimum_size = Vector2(_wide, 7.0 * letter)
	_weave()


func _sew(pts: Array[Vector2], x: float) -> void:
	var dash := 0.92 * letter
	var space := 0.30 * letter
	var run := 0.0
	for i in pts.size() - 1:
		run += pts[i].distance_to(pts[i + 1]) * letter
	var n := maxi(1, int(round((run + space) / (dash + space))))
	var unit := (run + space) / n
	for k in n:
		var a := _along(pts, k * unit / letter)
		var b := _along(pts, minf(run, k * unit + unit - space) / letter)
		_stitches.append(PackedVector2Array([Vector2(x, 0) + a * letter, Vector2(x, 0) + b * letter]))


func _along(pts: Array[Vector2], d: float) -> Vector2:
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		if d <= l or i == pts.size() - 2:
			return pts[i].lerp(pts[i + 1], clampf(d / maxf(0.001, l), 0.0, 1.0))
		d -= l
	return pts[-1]


## Two quads a stitch: every shadow first, then the thread lying over them.
func _weave() -> void:
	var w := letter * weight
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for layer in 2:
		for i in _stitches.size():
			var a := _stitches[i][0]
			var b := _stitches[i][1]
			var half := a.distance_to(b) / 2.0
			var along := (b - a).normalized() if half > 0.01 else Vector2.RIGHT
			var across := along.orthogonal()
			var mid := (a + b) / 2.0 + (Vector2(w * 0.22, w * 0.42) if layer == 0 else Vector2.ZERO)
			var x := half + w
			for q: Vector2 in [Vector2(-x, -w), Vector2(x, -w), Vector2(x, w), Vector2(-x, w)]:
				v.append(mid + along * q.x + across * q.y)
				uv.append(q)
				c.append(Color((i + 0.5) / _stitches.size(), 0.0 if layer == 0 else (1.0 if i % 2 else 0.6), clampf(half / 32.0, 0.0, 1.0)))
			var n := v.size()
			ix.append_array([n - 4, n - 3, n - 2, n - 4, n - 2, n - 1])
	_mesh = ArrayMesh.new()
	if v.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = ix
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := material as ShaderMaterial
	m.set_shader_parameter(&"thread", colour)
	m.set_shader_parameter(&"thick", w)


func _draw() -> void:
	if _mesh and _mesh.get_surface_count() > 0:
		draw_mesh(_mesh, null, Transform2D(0.0, Vector2((size.x - _wide) / 2.0, 0)))
