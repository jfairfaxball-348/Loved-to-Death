"""The attic cathedral, as a kit of pieces. Four-metre grid, origin on the floor, fronts face -Y."""
import math

import numpy as np
import bpy  # noqa: F401  (mathutils only exists once bpy is loaded)
from mathutils import Vector

from kit import (FAB, Shape, ball, blob, button, combine, cushion, ell, export, lathe, limb, rgb, shade, spline, stitch, tube, tuft)

PLUM, PLUM2, SOOT, MOSS, MOSS2 = '#4A2C48', '#573353', '#2C2430', '#46523A', '#3C4733'
WINE, DUST, BONE, GOLD, THREAD = '#7A2238', '#6E5A72', '#D8C7A6', '#D9A441', '#B98A4E'
CARD, CARD2, WOOD, WAX, MOON = '#A97C4C', '#8F663C', '#8A5A34', '#F4E3BC', '#A9C4FF'
STONE, STONE2 = '#5C5F74', '#4C4F63'


def sheet(w, h, nx, nz, height, colour, fabric='felt', plane='wall', origin=(0, 0, 0), seam=None):
    """A grid pushed out by height(u, v). plane 'wall' faces -Y, 'floor' faces +Z. colour may be a function of (u, v)."""
    us, vs = np.linspace(-w / 2, w / 2, nx + 1), np.linspace(0, h, nz + 1)
    v, sd = [], []
    for b in vs:
        for a in us:
            d = height(a, b)
            v.append((a, -d, b) if plane == 'wall' else (a, b - h / 2, d))
            sd.append(seam(a, b) if seam else 1.0)
    f, col, fab = [], [], []
    for j in range(nz):
        for i in range(nx):
            q = j * (nx + 1) + i
            quad = [(q, q + 1, q + nx + 2), (q, q + nx + 2, q + nx + 1)]
            if (i + j) % 2:
                quad = [(q, q + 1, q + nx + 1), (q + 1, q + nx + 2, q + nx + 1)]
            for t in quad:
                f.append(t)
                c = colour((us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2) if callable(colour) else colour
                c, fb = c if isinstance(c, tuple) else (c, fabric)
                col.append(rgb(c))
                fab.append(FAB[fb])
    return Shape(np.array(v) + np.array(origin), f, np.array(col), np.array(fab), 1.0, sd, 0.0)


def diamonds(size_u, size_v, depth):
    """Chesterfield tufting: puffed diamonds with a button at each corner."""
    def puff(a, b):
        p, q = a / size_u + b / size_v, a / size_u - b / size_v
        return depth * (abs(math.sin(math.pi * p)) * abs(math.sin(math.pi * q))) ** 0.42

    def near(a, b):
        p, q = a / size_u + b / size_v, a / size_u - b / size_v
        return min(abs(p - round(p)), abs(q - round(q))) * size_u * 0.6
    return puff, near


def cell(a, b, su, sv):
    return int(math.floor(a / su + b / sv) * 7 + math.floor(a / su - b / sv) * 13)


def quilted(w, z0, z1, colours, su=1.0, sv=1.5, depth=.13, inside=None, step=.2, y=0.0):
    """Tufted wall covering between two heights. inside(x, z) True leaves a hole."""
    puff, near = diamonds(su, sv, depth)
    s = sheet(w, z1 - z0, int(round(w / step)), int(round((z1 - z0) / step)), puff, lambda a, b: colours[cell(a, b, su, sv) % len(colours)], seam=near, origin=(0, y, z0))
    if inside:
        c = s.v[s.f].mean(axis=1)
        keep = np.array([not inside(p[0], p[2]) for p in c])
        s = Shape(s.v, s.f[keep], s.col[keep], s.fab[keep], s.gloss[keep], s.seam, s.give)
    out = [s]
    for i in range(-int(w / su) - 1, int(w / su) + 2):
        for j in range(0, int((z1 - z0) / sv * 2) + 2):
            a, b = i * su / 2, j * sv / 2
            if (i + j) % 2 == 0 and abs(a) < w / 2 - .06 and .12 < b < z1 - z0 - .12 and not (inside and inside(a, b + z0)):
                out.append(lathe([(0, .035), (.045, .03), (.06, .0)], GOLD if (i * 3 + j) % 5 == 0 else shade(colours[0], 1.35), 'smooth', 7, .5, (a, y - .012, b + z0), (0, -1, 0)))
    return out


def roll(a, b, r, colour, fabric='velvet', sides=8, thread=None):
    """A stuffed roll, used for every trim, rib and moulding."""
    a, b = Vector(a), Vector(b)
    out = [tube([a, a.lerp(b, .5), b], r, colour, fabric, sides=sides, give=0)]
    if thread:
        n = max(2, int((b - a).length / .5))
        d = (b - a).normalized()
        for i in range(n):
            p = a.lerp(b, (i + .5) / n)
            out.append(stitch(p + Vector((0, -r, 0)), (0, -1, 0), d.cross(Vector((0, 1, 0))) + d * .5, .16, .018, .012, thread))
    return out


def arch(half, spring, top, n=9):
    """A pointed arch: points from the left foot, over the tip, to the right foot."""
    left = []
    for i in range(n + 1):
        t = i / n
        left.append((-half * math.cos(t * math.pi / 2) ** .80, spring + (top - spring) * math.sin(t * math.pi / 2)))
    pts = [(-half, 0.0)] + left
    return pts + [(-x, z) for x, z in reversed(pts[:-1])]


def in_arch(half, z0, spring, top):
    def test(x, z):
        if z < z0 or abs(x) > half:
            return False
        if z < spring:
            return True
        t = min(1.0, (z - spring) / (top - spring))
        return abs(x) < half * math.cos(math.asin(t)) ** .80
    return test


# --------------------------------------------------------------------- walls and floors

def wall_trim(gap=None):
    out = []
    for z, r, c in ((.16, .16, WINE), (6.1, .17, WINE), (1.32, .085, GOLD)):
        spans = [(-2, 2)] if gap is None or z > gap[1] else [(-2, -gap[0]), (gap[0], 2)]
        for a, b in spans:
            out += roll((a, -.10, z), (b, -.10, z), r, c, 'velvet' if c == WINE else 'weave', thread=BONE if r > .1 else None)
    return out


def kit_wall():
    out = quilted(4, 1.35, 6.0, (PLUM, PLUM2, PLUM, shade(PLUM, .9)))
    out.append(sheet(4, 1.2, 16, 5, lambda a, b: .05, DUST, 'corduroy', origin=(0, 0, .15)))
    out += wall_trim()
    out.append(cushion((4, .5, .16), (0, .22, 6.16), puff=.02, div=3, colour=SOOT))
    return [('mesh', out, (0, 0, 0))], []


def kit_wall_window():
    out = quilted(4, 1.35, 6.0, (PLUM, PLUM2, PLUM, shade(PLUM, .9)), inside=in_arch(.86, 1.85, 4.2, 5.75), step=.16)
    out.append(sheet(4, 1.2, 16, 5, lambda a, b: .05, DUST, 'corduroy', origin=(0, 0, .15)))
    out += wall_trim()
    out.append(cushion((4, .5, .16), (0, .22, 6.16), puff=.02, div=3, colour=SOOT))
    edge = [(-.84, 1.9)] + [(x, z) for x, z in arch(.84, 4.2, 5.72)[1:-1]] + [(.84, 1.9)]
    out.append(tube([Vector((x, -.11, z)) for x, z in edge], .105, BONE, 'felt', sides=8, give=0))
    out += roll((-.92, -.13, 1.86), (.92, -.13, 1.86), .12, BONE, 'felt', thread=WINE)
    for x in (-.27, .27):
        out += roll((x, .02, 1.95), (x, .02, 4.75), .045, SOOT, 'felt', 6)
    for z in (2.75, 3.6, 4.4):
        out += roll((-.78, .02, z), (.78, .02, z), .035, SOOT, 'felt', 6)
    return [('mesh', out, (0, 0, 0))], []


def kit_glass():
    """Stained felt, lit from outside by the moon."""
    hole = in_arch(.80, 1.88, 4.2, 5.68)
    tints = (MOON, '#7FA0F0', '#C9D8FF', '#8C78D8', '#5F86D8')
    s = sheet(1.68, 3.9, 14, 32, lambda a, b: -.10, lambda a, b: tints[(int((a + .84) / .54) * 3 + int(b / .85) * 2) % 5], origin=(0, 0, 1.85))
    c = s.v[s.f].mean(axis=1)
    keep = np.array([hole(p[0], p[2]) for p in c])
    return [('mesh', Shape(s.v, s.f[keep], s.col[keep], s.fab[keep], s.gloss[keep], s.seam, s.give), (0, 0, 0))], []


def kit_wall_arch():
    out = quilted(4, 1.35, 6.0, (PLUM, PLUM2, PLUM, shade(PLUM, .9)), inside=in_arch(1.62, -1, 2.6, 4.45), step=.16)
    out += quilted(4, .15, 1.35, (DUST, shade(DUST, .92)), .8, 1.2, .06, inside=in_arch(1.62, -1, 2.6, 4.45), step=.16)
    out += wall_trim((1.62, 4.4))
    out.append(cushion((4, .5, .16), (0, .22, 6.16), puff=.02, div=3, colour=SOOT))
    for r, c, y, half in ((.15, BONE, -.12, 1.60), (.09, WINE, -.20, 1.78)):
        out.append(tube([Vector((x, y, z)) for x, z in arch(half, 2.6, 4.42 + (half - 1.6))], r, c, 'felt' if c == BONE else 'velvet', sides=8, give=0))
    pts = arch(1.6, 2.6, 4.42)
    for i in range(1, len(pts) - 1):
        a, b = Vector((pts[i][0], -.12, pts[i][1])), Vector((pts[i + 1][0], -.12, pts[i + 1][1])) if i + 1 < len(pts) else None
        out.append(stitch(a + Vector((0, -.15, 0)), (0, -1, 0), (pts[i][0], 0, pts[i][1] - 2.6), .20, .022, .014, WINE))
    return [('mesh', out, (0, 0, 0))], []


def kit_low():
    out = [cushion((4.02, .52, .62), (0, 0, .30), puff=.05, div=8, colour=PLUM2)]
    out += roll((-2, 0, .70), (2, 0, .70), .17, WINE)
    for i in range(8):
        x = -1.75 + i * .5
        out.append(stitch((x, 0, .87), (0, 0, 1), (.25, 1, 0), .24, .022, .014, BONE))
    return [('mesh', out, (0, 0, 0))], []


def kit_post():
    """The post beside a doorway, with eyelets for the thread that sews it shut."""
    out = [cushion((.46, .46, 2.5), (0, 0, 1.25), puff=.05, div=6, colour=WINE, fabric='velvet')]
    out.append(cushion((.62, .62, .24), (0, 0, .12), puff=.02, div=3, colour=SOOT))
    out.append(lathe([(0, .26), (.10, .24), (.19, .12), (.20, 0), (.16, -.06)], GOLD, 'smooth', 12, .3, (0, 0, 2.62)))
    return [('mesh', out, (0, 0, 0))], []


def kit_lace():
    """One metre of thick red thread along +X."""
    pts = [Vector((x, 0, .02 * math.sin(x * 9))) for x in np.linspace(0, 1, 6)]
    a = tube(pts, .055, '#D42A3C', 'weave', sides=7, give=0)
    return [('mesh', a, (0, 0, 0))], []


def floor_tile(colours, fabric, thread, puff=.045):
    def h(a, b):
        u, w = (a + 2) % 2 / 2, b % 2 / 2
        return puff * (abs(math.sin(math.pi * u) * math.sin(math.pi * w)) ** .30) - puff

    def near(a, b):
        return min(abs((a + 2) % 2 - 0), abs((a + 2) % 2 - 2), abs(b % 2), abs(b % 2 - 2))
    out = [sheet(4, 4, 16, 16, h, lambda a, b: colours[(int((a + 2) // 2) + 2 * int(b // 2)) % len(colours)], fabric, 'floor', seam=near)]
    for i in range(8):
        t = -1.75 + i * .5
        for p, across in (((t, 0, 0), (.3, 1, 0)), ((0, t, 0), (1, .3, 0)), ((t, -2, 0), (.3, 1, 0)), ((-2, t, 0), (1, .3, 0))):
            z = -puff + .006
            a = Vector(across).normalized() * .15
            q = Vector(p) + Vector((0, 0, z))
            out.append(tube([q - a, q + Vector((0, 0, .028)), q + a], .020, thread, 'weave', sides=4, caps=False, give=0))
    return [('mesh', out, (0, 0, 0))], []


def kit_floor():
    return floor_tile((('#3B2A3C', 'felt'), ('#443046', 'felt'), ('#332634', 'corduroy'), ('#3F2C3A', 'felt')), 'felt', THREAD)


def kit_floor_moss():
    return floor_tile((('#33402F', 'felt'), ('#2D3A2E', 'corduroy'), ('#3A4634', 'felt'), ('#31392F', 'felt')), 'felt', '#8FA070')


def kit_floor_crypt():
    return floor_tile((('#2C3F3D', 'felt'), ('#253633', 'felt'), ('#30463F', 'corduroy'), ('#293B3A', 'felt')), 'felt', '#8FB0A4')


def kit_floor_warm():
    return floor_tile((('#6B4030', 'corduroy'), ('#7A4B34', 'felt'), ('#7A4B34', 'felt'), ('#5F382C', 'corduroy')), 'felt', '#E9C77E')


def kit_floor_card():
    s = [sheet(4, 4, 8, 8, lambda a, b: .010 * math.sin(math.pi * a / 2) * math.sin(math.pi * b / 2) - .010, CARD, 'cardboard', 'floor')]
    return [('mesh', s, (0, 0, 0))], []


def kit_rug():
    s = sheet(3.0, 4.0, 12, 16, lambda a, b: .035 + .008 * math.sin(b * 3.1 + a), lambda a, b: (GOLD, 'weave') if 1.18 < abs(a) < 1.32 else ((WINE, 'velvet') if abs(a) < 1.2 else (shade(WINE, .7), 'velvet')), 'velvet', 'floor')
    out = [s]
    for x in (-1.5, 1.5):
        out += [tube([(x, -2, .02), (x, 0, .025), (x, 2, .02)], .035, GOLD, 'weave', sides=5, give=0)]
    return [('mesh', out, (0, 0, 0))], []


def kit_pillar():
    """A bundle of stuffed rolls, bound like a column."""
    out = []
    for i in range(8):
        a = math.pi * 2 * i / 8 + math.pi / 8
        c = Vector((math.cos(a) * .34, math.sin(a) * .34, 0))
        pts = [c + Vector((0, 0, z)) for z in np.linspace(.4, 5.7, 7)]
        out.append(tube(pts, [.19, .205, .20, .21, .20, .205, .19], (DUST, shade(DUST, .86))[i % 2], 'felt' if i % 2 else 'corduroy', sides=8, give=0, caps=False))
    for z, r, w, c in ((.20, .66, .20, SOOT), (.46, .57, .10, WINE), (3.1, .56, .10, WINE), (3.3, .555, .05, GOLD), (5.55, .60, .12, WINE), (5.85, .72, .20, BONE)):
        ring = [Vector((math.cos(t) * (r - w * .6), math.sin(t) * (r - w * .6), z)) for t in np.linspace(0, 2 * math.pi, 27)[:-1]]
        out.append(tube(ring, w, c, 'velvet' if c != BONE else 'felt', sides=8, closed=True, give=0))
    # The camera looks down on these, so the top is a plump cushion with a button in it.
    out.append(lathe([(0, 5.98), (.07, 6.00), (.16, 6.10), (.34, 6.17), (.52, 6.12), (.62, 6.0), (.64, 5.86), (.5, 5.8)], DUST, 'velvet', 28, 1))
    for i in range(8):
        a = 2 * math.pi * i / 8
        d = Vector((math.cos(a), math.sin(a), 0))
        out.append(tube([d * .08 + Vector((0, 0, 6.02)), d * .34 + Vector((0, 0, 6.18)), d * .60 + Vector((0, 0, 6.03))], .014, GOLD, 'weave', sides=4, caps=False, give=0))
    out += button((0, 0, 6.02), (0, 0, 1), .11, GOLD, WINE, 4, .4)
    for i in range(10):
        a = 2 * math.pi * i / 10
        n = Vector((math.cos(a), math.sin(a), 0))
        out.append(stitch(n * .605 + Vector((0, 0, 3.1)), n, (n.y * .4, -n.x * .4, 1), .24, .02, .012, BONE))
    return [('mesh', out, (0, 0, 0))], []


def kit_tuffet():
    """A column that was never finished, on the side nearest the camera: only its base, with a cushion on it."""
    out = [lathe([(.40, 1.06), (.52, .98), (.55, .70), (.52, .42), (.40, .34)], DUST, 'corduroy', 24, 1)]
    for z, r, w, c in ((.18, .70, .19, SOOT), (.42, .60, .09, WINE), (.98, .60, .10, WINE)):
        ring = [Vector((math.cos(t) * (r - w * .6), math.sin(t) * (r - w * .6), z)) for t in np.linspace(0, 2 * math.pi, 25)[:-1]]
        out.append(tube(ring, w, c, 'velvet', sides=8, closed=True, give=0))
    out.append(lathe([(0, 1.24), (.07, 1.26), (.16, 1.36), (.36, 1.43), (.54, 1.38), (.66, 1.24), (.67, 1.10), (.52, 1.02)], '#6A4F8C', 'velvet', 28, 1))
    for i in range(8):
        a = 2 * math.pi * i / 8
        d = Vector((math.cos(a), math.sin(a), 0))
        out.append(tube([d * .08 + Vector((0, 0, 1.27)), d * .36 + Vector((0, 0, 1.445)), d * .63 + Vector((0, 0, 1.27))], .014, GOLD, 'weave', sides=4, caps=False, give=0))
        b = a + math.pi / 8
        n = Vector((math.cos(b), math.sin(b), 0))
        out.append(stitch(n * .545 + Vector((0, 0, .70)), n, (n.y * .35, -n.x * .35, 1), .26, .02, .012, BONE))
    out += button((0, 0, 1.28), (0, 0, 1), .10, GOLD, WINE, 4, .4)
    return [('mesh', out, (0, 0, 0))], []


def kit_pew():
    """Corduroy pew, 3 m long, facing -Y."""
    out = [cushion((3.0, .62, .22), (0, 0, .50), puff=.07, div=8, colour=WINE, fabric='corduroy'),
           cushion((3.0, .16, .85), (0, .34, .88), (-.10, 0, 0), puff=.06, div=8, colour=shade(WINE, .85), fabric='corduroy')]
    for x in (-1.5, 1.5):
        out.append(cushion((.20, .86, 1.12), (x, .08, .56), puff=.05, div=4, colour=SOOT, fabric='felt', round_=.5))
        out.append(lathe([(0, .13), (.10, .12), (.14, 0), (.10, -.10)], GOLD, 'smooth', 9, .35, (x, .08, 1.20)))
    for i in range(5):
        out.append(lathe([(0, .03), (.05, .025), (.065, 0)], GOLD, 'smooth', 8, .4, (-1.2 + i * .6, .265, .90), (0, -1, .1)))
    return [('mesh', out, (0, 0, 0))], []


# --------------------------------------------------------------------- candles

def spool(h, r, thread, loc=(0, 0, 0), segs=16):
    """A wooden reel wound with thread."""
    e = h * .13
    prof = [(0, h), (r * .92, h), (r, h - e * .3), (r, h - e), (r * .70, h - e * 1.15)]
    n = 6
    body = []
    for i in range(n + 1):
        z = h - e * 1.2 - (h - e * 2.4) * i / n
        body.append((r * (.74 + .05 * math.sin(math.pi * i / n)), z))
    prof += body + [(r * .70, e * 1.15), (r, e), (r, e * .3), (r * .92, 0), (0, 0)]
    return lathe(prof, WOOD, 'smooth', segs, .75, loc, paint=lambda b: (thread, 'weave') if 4 <= b <= 4 + n else None)


def candle(h, r, loc=(0, 0, 0), seed=0):
    rng = np.random.default_rng(seed)
    out = [lathe([(0, h - .03), (r * .72, h - .02), (r * .98, h + .02), (r, h - .06), (r * .97, h * .5), (r * 1.02, 0)], WAX, 'smooth', 11, .6, loc)]
    for i in range(4):
        a = rng.uniform(0, 6.28)
        l = rng.uniform(.12, .4) * h
        p = Vector(loc) + Vector((math.cos(a) * r, math.sin(a) * r, h))
        out.append(tube([p, p + Vector((0, 0, -l * .6)), p + Vector((0, 0, -l))], [r * .22, r * .24, r * .30], WAX, 'smooth', sides=5, gloss=.6, give=0))
    out.append(tube([Vector(loc) + Vector((0, 0, h - .03)), Vector(loc) + Vector((.01, 0, h + .07))], .012, '#241A1C', 'weave', sides=4, give=0))
    return out


def kit_candle():
    """A candle as tall as Scrap, stuck in a cotton reel. Knock it over at your own risk."""
    out = [spool(.62, .34, '#9C2B44'), lathe([(0, .70), (.20, .69), (.23, .62)], GOLD, 'smooth', 12, .3)] + candle(.95, .135, (0, 0, .68), 1)
    return [('mesh', out, (0, 0, 0))], []


def kit_candles():
    """A drift of low candles against a wall."""
    out = []
    for i, (x, y, h, r) in enumerate(((0, 0, .72, .13), (.30, -.10, .46, .12), (-.32, -.05, .55, .11), (.12, -.34, .26, .13), (-.18, -.32, .34, .10), (.52, .08, .62, .10), (-.58, .10, .30, .12))):
        out += candle(h, r, (x, y, 0), i + 3)
    return [('mesh', out, (0, 0, 0))], []


def kit_flame():
    """Origin at the wick."""
    s = lathe([(0, .34), (.022, .26), (.050, .16), (.066, .08), (.050, .01), (.0, -.03)], '#FFC35A', 'smooth', 9, 1)
    return [('mesh', s, (0, 0, 0))], []


# --------------------------------------------------------------------- the box

def text(body, size, colour, fabric='cardboard'):
    """Letters from Blender's own built-in font, laid flat on the floor."""
    c = bpy.data.curves.new('t', 'FONT')
    c.body, c.size, c.align_x, c.align_y = body, size, 'CENTER', 'CENTER'
    c.extrude = .003
    c.resolution_u = 5
    o = bpy.data.objects.new('t', c)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    me.calc_loop_triangles()
    v = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get('co', v)
    f = np.empty(len(me.loop_triangles) * 3, dtype=np.int32)
    me.loop_triangles.foreach_get('vertices', f)
    bpy.data.objects.remove(o)
    return Shape(v.reshape(-1, 3), f.reshape(-1, 3), colour, fabric, give=0).flat()


def kit_stencil_keys():
    """Shipping marks on the bottom of the box."""
    ink = '#4A2F1C'
    out = []
    for ch, x, y in (('W', 0, .62), ('A', -.62, 0), ('S', 0, 0), ('D', .62, 0)):
        out.append(text(ch, .52, ink).moved((x, y, .006)))
        for a, b in (((-.27, -.27), (.27, -.27)), ((.27, -.27), (.27, .27)), ((.27, .27), (-.27, .27)), ((-.27, .27), (-.27, -.27))):
            out.append(cushion((abs(a[0] - b[0]) + .03, abs(a[1] - b[1]) + .03, .006), (x + (a[0] + b[0]) / 2, y + (a[1] + b[1]) / 2, .004), puff=0, div=1, colour=ink, fabric='cardboard'))
    return [('mesh', out, (0, 0, 0))], []


def kit_stencil_arrow():
    ink = '#4A2F1C'
    out = [text('THIS WAY OUT', .34, ink).moved((0, -.62, .006))]
    v = [(-.14, -.4, .006), (.14, -.4, .006), (.14, .15, .006), (-.14, .15, .006), (-.36, .15, .006), (.36, .15, .006), (0, .62, .006)]
    out.append(Shape(v, [(0, 1, 2), (0, 2, 3), (4, 5, 6)], ink, 'cardboard', give=0))
    return [('mesh', out, (0, 0, 0))], []


def board(w, h, holes=None, step=.25, bend=.05, seed=0, y=0.0, tape=False):
    """A sheet of corrugated card, sagging a little, with its cut edge showing."""
    # Flat along its edges, so neighbouring sheets meet.
    f = lambda a, b: bend * math.sin(math.pi * a / 2 + seed % 2 * math.pi) * math.sin(b * 1.1 + seed * 2) * min(1, b * 2, max(0, (h - b) * 2))
    s = sheet(w, h, int(w / step), int(h / step), f, lambda a, b: CARD if (a * 3 + b) % 7 > .5 else shade(CARD, .94), 'cardboard', origin=(0, y, 0))
    if holes:
        c = s.v[s.f].mean(axis=1)
        keep = np.array([not holes(p[0], p[2]) for p in c])
        s = Shape(s.v, s.f[keep], s.col[keep], s.fab[keep], s.gloss[keep], s.seam, s.give)
    back = Shape(s.v + np.array([0, .07, 0]), s.f[:, ::-1], s.col * .8, s.fab, s.gloss, s.seam, s.give)
    return [s, back]


def kit_box_wall():
    out = board(4, 3.4, seed=1)
    out.append(cushion((4, .12, .07), (0, .035, 3.42), puff=.0, div=4, colour=shade(CARD, 1.25), fabric='corduroy'))
    out.append(cushion((4.0, .012, .34), (0, -.055, 1.55), puff=0, div=2, colour='#C9AE7C', fabric='smooth'))
    return [('mesh', out, (0, 0, 0))], []


def kit_box_torn():
    """The way out: something has chewed through the card."""
    rng = np.random.default_rng(4)
    j = rng.uniform(-.16, .16, 40)

    def hole(x, z):
        k = int((x + 2) * 6) % 40
        return abs(x) < 1.55 + .5 * j[int(z * 5) % 40] and z < 2.75 + j[k] - .28 * x * x
    out = board(4, 3.4, holes=hole, step=.125, seed=2)
    out.append(cushion((4, .12, .07), (0, .035, 3.42), puff=.0, div=4, colour=shade(CARD, 1.25), fabric='corduroy'))
    for i in range(9):
        a = math.pi * i / 8
        p = Vector((-1.62 * math.cos(a), -.08, max(.15, 2.62 * math.sin(a))))
        out.append(cushion((.34, .03, .22), p, (.5 + j[i], j[i + 9] * 4, a), puff=0, div=1, colour=shade(CARD, 1.18), fabric='corduroy'))
    return [('mesh', out, (0, 0, 0))], []


def kit_box_low():
    out = board(4, .85, seed=3, bend=.02)
    out.append(cushion((4, .12, .07), (0, .035, .87), puff=0, div=4, colour=shade(CARD, 1.25), fabric='corduroy'))
    return [('mesh', out, (0, 0, 0))], []


def kit_flap():
    """The lid, folded back. Hinge at the origin, opening away from the box."""
    out = [s.moved((0, 0, 0), (1.05, 0, 0)) for s in board(3.9, 2.0, seed=5, bend=.09)]
    return [('mesh', out, (0, 0, 0))], []


def kit_peanuts():
    """Packing foam, in the shape everyone has fished out of a box."""
    out = []
    rng = np.random.default_rng(12)
    for i, (x, y, z) in enumerate(((0, 0, .13), (.42, .12, .13), (-.30, .34, .13), (.12, .22, .34), (-.36, -.22, .13), (.26, -.34, .13))):
        a = rng.uniform(0, 6.28)
        pts = [(-.21, -.07, 0), (-.10, .06, 0), (.10, -.06, 0), (.21, .07, 0)]
        s = blob(limb(pts, [.105, .098, .098, .105]), ('#B9C7A6', '#CDB4B0', '#C9BE9F')[i % 3], 'smooth', 170, voxel=.026, smooth=3, lumps=.018, seed=i, give=0)
        s.gloss[:] = .9
        out.append(s.moved((x, y, z), (rng.uniform(-.3, .3), rng.uniform(-.3, .3), a)))
    return [('mesh', out, (0, 0, 0))], []


def kit_block():
    out = [cushion((.78, .78, .78), (0, 0, .40), puff=.01, div=3, colour='#B98B52', fabric='smooth', round_=.14)]
    out += [text('L', .56, '#A32B3C', 'smooth').moved((0, 0, .805)), text('O', .56, '#38558C', 'smooth').moved((0, -.41, .40), (math.pi / 2, 0, 0)), text('V', .56, '#5E7B45', 'smooth').moved((.41, 0, .40), (math.pi / 2, 0, math.pi / 2))]
    return [('mesh', out, (0, 0, 0))], []


# --------------------------------------------------------------------- the sewing room

def kit_pincushion():
    """The altar: a great red pincushion, bristling."""
    out = []
    for i in range(8):
        a = 2 * math.pi * i / 8
        out.append(ball((math.cos(a) * .62, math.sin(a) * .62, .74), (.72, .72, .66), '#C4293B', 'velvet', segs=12, rings=9, give=0))
    for i in range(8):
        a = 2 * math.pi * (i + .5) / 8
        pts = [Vector((math.cos(a) * r, math.sin(a) * r, z)) for r, z in ((.05, 1.40), (.5, 1.42), (1.0, 1.18), (1.26, .74), (1.06, .30))]
        out.append(tube(spline(pts, 4), .028, GOLD, 'weave', sides=5, give=0))
    out.append(lathe([(0, 1.52), (.16, 1.50), (.22, 1.42), (.18, 1.36)], '#5E7B45', 'felt', 12, 1))
    for i in range(6):
        a = 2 * math.pi * i / 6
        out.append(ball((math.cos(a) * .24, math.sin(a) * .24, 1.42), (.22, .09, .03), '#5E7B45', 'felt', (0, .2, a), segs=8, rings=5, give=0))
    heads = ('#FFF3D8', '#E9B93C', '#79B0AA', '#EE8FA4', '#FFF3D8')
    rng = np.random.default_rng(6)
    for i in range(15):
        a, k = rng.uniform(0, 6.28), rng.uniform(.25, 1.0)
        d = Vector((math.cos(a) * k, math.sin(a) * k, 1.15 - .45 * k)).normalized()
        base = Vector((math.cos(a) * k * .85, math.sin(a) * k * .85, 1.15 + .12 * (1 - k)))
        tip = base + d * rng.uniform(.55, .85)
        out += [tube([base, tip], .012, '#DDE3EA', 'smooth', sides=5, gloss=.1, give=0), ball(tip, .058, heads[i % 5], 'smooth', gloss=.25, segs=8, rings=6, give=0)]
    out.append(lathe([(1.12, .22), (1.45, .20), (1.52, .10), (1.5, 0), (0, 0)], WOOD, 'smooth', 24, .7))
    return [('mesh', out, (0, 0, 0))], []


def kit_spool():
    return [('mesh', [spool(2.4, .62, '#C98A2E', segs=20)], (0, 0, 0))], []


def kit_spool_blue():
    return [('mesh', [spool(1.5, .55, '#4F74A8', segs=20)], (0, 0, 0))], []


def kit_hook():
    """A darning mushroom with a hook: a part hangs from it at chest height."""
    out = [lathe([(0, .16), (.34, .14), (.42, .05), (.42, 0), (0, 0)], WOOD, 'smooth', 16, .7), tube([(0, 0, .1), (0, 0, 1.2), (0, 0, 2.05)], [.07, .05, .055], WOOD, 'smooth', sides=8, gloss=.7, give=0)]
    out.append(tube(spline([(0, 0, 2.0), (0, -.10, 2.22), (0, -.36, 2.20), (0, -.46, 1.98), (0, -.36, 1.84), (0, -.27, 1.92)], 5), .032, GOLD, 'smooth', sides=6, gloss=.2, give=0))
    return [('mesh', out, (0, 0, 0))], []


def kit_tape():
    """A tailor's tape for a carpet."""
    s = sheet(1.2, 4, 10, 32, lambda a, b: .03 + .012 * math.sin(b * 2.4), lambda a, b: ('#3A2A20', 'weave') if (b * 8) % 2 < 1 and a > .36 else (('#A32B3C', 'weave') if int(b * 8) % 16 == 0 else ('#E8C35A', 'weave')), 'weave', 'floor')
    return [('mesh', s, (0, 0, 0))], []


def kit_needle():
    """A darning needle as tall as a steeple, threaded."""
    out = [lathe([(0, 5.2), (.03, 4.2), (.075, 1.5), (.09, .5), (.07, .1), (0, 0)], '#DDE3EA', 'smooth', 9, .1).moved((0, 0, -.35))]
    out.append(tube(spline([(0, -.05, 4.2), (.5, -.1, 3.4), (.2, -.2, 2.2), (.7, -.15, 1.1), (.5, -.3, .03), (1.2, -.5, .03), (1.6, -.1, .03)], 6), .035, '#D42A3C', 'weave', sides=6, give=0))
    return [('mesh', out, (0, 0, 0))], []


def kit_button():
    return [('mesh', button((0, 0, .02), (0, 0, 1), .8, '#C98A2E', '#7A2238', 4, .4, segs=44), (0, 0, 0))], []


# --------------------------------------------------------------------- the font and the high altar

def kit_basin():
    """A stuffed stone font."""
    out = [lathe([(0, .62), (1.05, .62), (1.12, .72), (1.36, .86), (1.62, .80), (1.72, .62), (1.55, .40), (1.10, .26), (1.0, .10), (1.25, 0), (0, 0)], STONE, 'felt', 28, 1)]
    for i in range(14):
        a = 2 * math.pi * i / 14
        n = Vector((math.cos(a), math.sin(a), 0))
        out.append(stitch(n * 1.40 + Vector((0, 0, .875)), (0, 0, 1), n + Vector((n.y, -n.x, 0)) * .3, .34, .026, .016, BONE))
    out.append(lathe([(0, 1.62), (.10, 1.58), (.16, 1.44), (.11, 1.30), (.12, .9), (.2, .62)], STONE2, 'felt', 14, 1))
    return [('mesh', out, (0, 0, 0))], []


def kit_water():
    """A disc of water, one metre across; scaled in the game."""
    v, f = [(0, 0, 0)], []
    rings, segs = 10, 40
    for i in range(1, rings + 1):
        v += [(math.cos(2 * math.pi * j / segs) * i / rings, math.sin(2 * math.pi * j / segs) * i / rings, 0) for j in range(segs)]
    for j in range(segs):
        k = (j + 1) % segs
        f.append((0, 1 + j, 1 + k))
        for i in range(rings - 1):
            a, b = 1 + i * segs, 1 + (i + 1) * segs
            f += [(a + j, b + j, b + k), (a + j, b + k, a + k)]
    return [('mesh', Shape(v, f, '#4F7FB0', 'smooth', give=0), (0, 0, 0))], []


def kit_kerb():
    """Quarter-turn of padded edging for the pool, radius one."""
    pts = [Vector((math.cos(a), math.sin(a), .010)) for a in np.linspace(0, math.pi / 4, 7)]
    out = [tube(pts, .030, STONE, 'felt', sides=8, give=0, caps=False)]
    for i in range(4):
        a = math.pi / 4 * (i + .5) / 4
        n = Vector((math.cos(a), math.sin(a), 0))
        out.append(stitch(n + Vector((0, 0, .041)), (0, 0, 1), n + Vector((n.y, -n.x, 0)) * .4, .05, .0035, .003, BONE))
    return [('mesh', out, (0, 0, 0))], []


def kit_altar():
    """The high altar: a bed that was made every morning, once."""
    out = [cushion((7.2, 3.2, .42), (0, .2, .21), puff=.03, div=8, colour=SOOT), cushion((6.2, 2.6, .40), (0, .3, .60), puff=.04, div=8, colour=WINE, fabric='velvet')]
    out += [cushion((4.4, 1.9, .62), (0, .5, 1.08), puff=.12, div=10, colour='#F3E6CC', fabric='velvet')]
    for x in (-1.1, 1.1):
        out.append(cushion((1.9, .9, .40), (x, 1.05, 1.52), (.35, 0, 0), puff=.18, div=7, colour='#FFF8EA', fabric='velvet', round_=.8))
    puff, near = diamonds(.8, .8, .10)
    out.append(sheet(5.0, 2.6, 25, 13, puff, lambda a, b: ('#B8203A', 'velvet') if cell(a, b, .8, .8) % 2 else ('#A21C34', 'velvet'), seam=near, origin=(0, 1.35, 1.0)))
    out.append(tube([Vector((x * 2.6, 1.32, 1.0 + z)) for x, z in arch(1, 1.7, 2.9)], .15, GOLD, 'velvet', sides=8, give=0))
    for x in (-3.3, 3.3):
        out.append(spool(1.5, .36, '#D9A441', (x, .3, 0)))
        out += candle(.9, .13, (x, .3, 1.5), 7)
    for i in range(12):
        out.append(stitch((-2.75 + i * .5, -.98, .60), (0, -1, 0), (.3, 0, 1), .24, .02, .014, GOLD))
    return [('mesh', out, (0, 0, 0))], []


def kit_rose():
    """The rose window's frame, 5 m across, centred 4 m up."""
    out = []
    c = Vector((0, -.12, 4.0))
    for r, w, col in ((2.45, .19, BONE), (1.55, .09, SOOT), (.62, .11, BONE)):
        out.append(tube([c + Vector((math.cos(t) * r, 0, math.sin(t) * r)) for t in np.linspace(0, 2 * math.pi, 37)[:-1]], w, col, 'felt', sides=7, closed=True, give=0))
    for i in range(12):
        a = 2 * math.pi * i / 12
        d = Vector((math.cos(a), 0, math.sin(a)))
        out.append(tube([c + d * .62, c + d * 2.4], .06, SOOT, 'felt', sides=6, give=0))
        out.append(stitch(c + d * 2.45 + Vector((0, -.19, 0)), (0, -1, 0), d + Vector((-d.z, 0, d.x)) * .3, .32, .026, .016, WINE))
    return [('mesh', out, (0, 0, 0))], []


def kit_rose_glass():
    v, f, col = [(0, -.05, 4.0)], [], []
    segs, radii = 48, (.62, 1.55, 2.4)
    tints = ('#FFD9A0', '#8FA8FF', '#C04A6A', '#A9C4FF', '#7F6AD0', '#FFE6B8')
    for r in radii:
        v += [(math.cos(2 * math.pi * j / segs) * r, -.05, 4.0 + math.sin(2 * math.pi * j / segs) * r) for j in range(segs)]
    for j in range(segs):
        k = (j + 1) % segs
        s = j // 4
        f.append((0, 1 + k, 1 + j))
        col.append(rgb('#FFE6B8'))
        for i in range(2):
            a, b = 1 + i * segs, 1 + (i + 1) * segs
            f += [(a + j, b + k, b + j), (a + j, a + k, b + k)]
            col += [rgb(tints[(s * (2 if i else 1) + i * 3) % 6])] * 2
    s = Shape(v, f, np.array(col), np.full(len(f), FAB['felt']), 1.0, give=0)
    t = s.v[s.f[5]]
    if np.cross(t[1] - t[0], t[2] - t[0])[1] > 0:
        s.f = s.f[:, ::-1]
    return [('mesh', s, (0, 0, 0))], []


def kit_banner():
    """A hanging of felt, with an empty circle where a face was unpicked."""
    out = [sheet(1.5, 3.6, 8, 18, lambda a, b: .16 + .05 * math.sin(a * 4 + 1), lambda a, b: (GOLD, 'weave') if abs(a) > .62 or b > 3.4 else (WINE, 'velvet'), origin=(0, 0, 2.0))]
    out = [Shape(np.where((s.v[:, 2:3] < 2.35) & (np.abs(s.v[:, 0:1]) < 9), s.v + np.array([0, 0, 1]) * (np.abs(s.v[:, 0:1]) * .55 - .25) * (s.v[:, 2:3] < 2.1), s.v), s.f, s.col, s.fab, s.gloss, s.seam, s.give) for s in out]
    for i in range(14):
        a = 2 * math.pi * i / 14
        d = Vector((math.cos(a), 0, math.sin(a)))
        out.append(stitch(Vector((0, -.225, 4.1)) + d * .42, (0, -1, 0), Vector((-d.z, 0, d.x)), .13, .016, .012, BONE))
    out += roll((-.9, -.16, 5.62), (.9, -.16, 5.62), .06, WOOD, 'smooth', 6)
    return [('mesh', out, (0, 0, 0))], []


def kit_step():
    """A round dais, one metre in radius; scaled in the game."""
    return [('mesh', [lathe([(0, .5), (.93, .5), (.985, .42), (1.0, .2), (.99, 0)], PLUM2, 'velvet', 40, 1)], (0, 0, 0))], []


def kit_lectern():
    out = [cushion((.9, .7, .22), (0, 0, .11), puff=.02, div=3, colour=SOOT), cushion((.42, .36, 1.1), (0, 0, .75), puff=.05, div=4, colour=DUST, fabric='corduroy'),
           cushion((1.1, .75, .14), (0, -.04, 1.38), (-.42, 0, 0), puff=.04, div=5, colour=WINE, fabric='velvet')]
    out += [cushion((.42, .56, .07), (s * .22, -.08, 1.50), (-.42, 0, s * -.05), puff=.04, div=4, colour='#EADBB8', fabric='felt') for s in (-1, 1)]
    return [('mesh', out, (0, 0, 0))], []


PARTS = {f.__name__: f for f in (
    kit_wall, kit_wall_window, kit_glass, kit_wall_arch, kit_low, kit_post, kit_lace,
    kit_floor, kit_floor_moss, kit_floor_crypt, kit_floor_warm, kit_floor_card, kit_rug, kit_pillar, kit_tuffet, kit_pew,
    kit_candle, kit_candles, kit_flame, kit_stencil_keys, kit_stencil_arrow, kit_box_wall, kit_box_torn, kit_box_low, kit_flap, kit_peanuts, kit_block,
    kit_pincushion, kit_spool, kit_spool_blue, kit_hook, kit_tape, kit_needle, kit_button,
    kit_basin, kit_water, kit_kerb, kit_altar, kit_rose, kit_rose_glass, kit_banner, kit_step, kit_lectern)}


def build(folder, names):
    for name in names:
        nodes, sockets = PARTS[name]()
        export(name, folder, nodes, sockets, reach=.8)
