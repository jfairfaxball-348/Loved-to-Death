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
		queue_redraw()

var _stitches: Array[PackedVector2Array] = []
var _wide := 0.0


func _ready() -> void:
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


func _draw() -> void:
	var w := letter * weight
	var left := (size.x - _wide) / 2.0
	var shown := int(ceil(_stitches.size() * sewn))
	for i in shown:
		var a := _stitches[i][0] + Vector2(left, 0)
		var b := _stitches[i][1] + Vector2(left, 0)
		var drop := Vector2(w * 0.22, w * 0.42)
		draw_line(a + drop, b + drop, Color(0, 0, 0, 0.55 * colour.a), w * 1.1, true)
		draw_circle(a + drop, w * 0.5, Color(0, 0, 0, 0.55 * colour.a))
	for i in shown:
		var a := _stitches[i][0] + Vector2(left, 0)
		var b := _stitches[i][1] + Vector2(left, 0)
		var c := colour.darkened(0.12 * (i % 2))
		draw_line(a, b, c, w, true)
		draw_circle(a, w * 0.5, c)
		draw_circle(b, w * 0.5, c)
		var up := Vector2(-w * 0.14, -w * 0.16)
		draw_line(a + up, b + up, colour.lightened(0.35), w * 0.26, true)
