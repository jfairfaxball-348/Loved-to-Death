"""Blender helpers that every model in the game is built from.

A `Shape` is a bag of triangles plus what the game's fabric shader reads:
  colour (per face, sRGB)     -> COLOR_0.rgb
  gloss  (per face, 1 = matt) -> COLOR_0.a
  fabric (per face, index)    -> UV.x
  occlusion (per vertex)      -> UV.y
  seam distance (per vertex)  -> UV2.x
  give (per vertex, how much it sags as stuffing leaks) -> UV2.y
One shape becomes one surface, so one body part costs one draw call.

Axes: models face -Y with +Z up, which Godot reads as facing +Z.
"""
import math

import bpy  # must come first: bmesh and mathutils only exist once it is loaded
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

FABRICS = ['felt', 'fleece', 'corduroy', 'velvet', 'cardboard', 'weave', 'smooth', 'stuffing']
FAB = {n: i for i, n in enumerate(FABRICS)}
STUFFING = '#FFF8EA'


def rgb(code):
    code = code.lstrip('#')
    return tuple(int(code[i:i + 2], 16) / 255 for i in (0, 2, 4))


def shade(code, k):
    """Lighten (k > 1) or darken (k < 1) a hex colour."""
    return '#' + ''.join(f'{int(max(0, min(1, c * k)) * 255):02X}' for c in rgb(code))


class Shape:
    def __init__(self, v, f, colour, fabric='felt', gloss=1.0, seam=None, give=1.0):
        self.v = np.asarray(v, dtype=np.float64).reshape(-1, 3)
        self.f = np.asarray(f, dtype=np.int64).reshape(-1, 3)
        n, m = len(self.v), len(self.f)
        self.col = np.tile(np.array(rgb(colour)), (m, 1)) if isinstance(colour, str) else np.asarray(colour)
        self.fab = np.full(m, FAB[fabric]) if isinstance(fabric, str) else np.asarray(fabric)
        self.gloss = np.full(m, gloss, dtype=float) if np.isscalar(gloss) else np.asarray(gloss)
        self.seam = np.full(n, 1.0) if seam is None else np.asarray(seam)
        self.give = np.full(n, give, dtype=float) if np.isscalar(give) else np.asarray(give)
        self._bvh = None

    @property
    def tris(self):
        return len(self.f)

    def bvh(self):
        if self._bvh is None:
            self._bvh = BVHTree.FromPolygons([tuple(p) for p in self.v], [tuple(int(i) for i in t) for t in self.f])
        return self._bvh

    def moved(self, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
        if np.isscalar(scale):
            scale = (scale,) * 3
        r = np.array(Matrix.Rotation(rot[2], 3, 'Z') @ Matrix.Rotation(rot[1], 3, 'Y') @ Matrix.Rotation(rot[0], 3, 'X'))
        s = Shape(self.v * np.array(scale) @ r.T + np.array(loc), self.f, self.col, self.fab, self.gloss, self.seam, self.give)
        if scale[0] * scale[1] * scale[2] < 0:
            s.f = s.f[:, ::-1]
        return s

    def flat(self):
        """Unshare vertices so faces keep hard edges."""
        idx = self.f.reshape(-1)
        return Shape(self.v[idx], np.arange(len(idx)).reshape(-1, 3), self.col, self.fab, self.gloss, self.seam[idx], self.give[idx])


def outward(shape):
    """Make a closed shape's faces point out, whichever way it was built."""
    t = shape.v[shape.f] - shape.v.mean(axis=0)
    if np.einsum('ij,ij->i', t[:, 0], np.cross(t[:, 1], t[:, 2])).sum() < 0:
        shape.f = shape.f[:, ::-1]
    return shape


def combine(shapes):
    shapes = [s for s in shapes if s is not None and len(s.f)]
    base, f = 0, []
    for s in shapes:
        f.append(s.f + base)
        base += len(s.v)
    return Shape(np.concatenate([s.v for s in shapes]), np.concatenate(f), np.concatenate([s.col for s in shapes]),
                 np.concatenate([s.fab for s in shapes]), np.concatenate([s.gloss for s in shapes]),
                 np.concatenate([s.seam for s in shapes]), np.concatenate([s.give for s in shapes]))


# --------------------------------------------------------------------- stuffed shapes

def ell(loc, scale, rot=(0, 0, 0)):
    return (Vector(loc), Vector(scale) if hasattr(scale, '__len__') else Vector((scale,) * 3), rot)


def spline(points, per=12):
    """Catmull-Rom through the points. Returns (n, 3) samples."""
    p = [Vector(q) for q in points]
    if len(p) == 1:
        return [p[0]]
    out = []
    for i in range(len(p) - 1):
        a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
        for k in range(per):
            t = k / per
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-1])
    return out


def limb(points, radii, flat=(1, 1, 1)):
    """Overlapping spheres along a curve, close enough to read as one stuffed tube."""
    per = 8
    pts = spline(points, per)
    out = []
    for i, q in enumerate(pts):
        t = i / per
        k = min(int(t), len(radii) - 2) if len(radii) > 1 else 0
        r = radii[0] if len(radii) == 1 else radii[k] + (radii[k + 1] - radii[k]) * _smooth(t - k)
        out.append((q, Vector((r * flat[0], r * flat[1], r * flat[2])), (0, 0, 0)))
    return out


def _smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def _evaluate(mesh, mods):
    ob = bpy.data.objects.new('tmp', mesh)
    bpy.context.scene.collection.objects.link(ob)
    for kind, props in mods:
        m = ob.modifiers.new(kind, kind)
        for k, val in props.items():
            setattr(m, k, val)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    out = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(mesh)
    return out


def _arrays(mesh):
    mesh.calc_loop_triangles()
    v = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get('co', v)
    n = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get('normal', n)
    f = np.empty(len(mesh.loop_triangles) * 3, dtype=np.int32)
    mesh.loop_triangles.foreach_get('vertices', f)
    return v.reshape(-1, 3), n.reshape(-1, 3), f.reshape(-1, 3)


def _lumps(v, freq, seed):
    """Cheap smooth noise: enough to stop a stuffed shape looking machined."""
    rng = np.random.default_rng(seed)
    out = np.zeros(len(v))
    for _ in range(7):
        d = rng.normal(size=3)
        d *= freq * rng.uniform(0.6, 1.5) / np.linalg.norm(d)
        out += np.sin(v @ d + rng.uniform(0, 6.28))
    return out / 7


def blob(prims, colour, fabric='felt', tris=1500, voxel=0.018, smooth=9, seams=(), pinch=0.022, width=0.035,
         lumps=0.012, seed=1, cuts=(), paint=None, floor=None, give=1.0):
    """Merge overlapping spheres into one stuffed shape.

    seams: planes [(point, normal)] pinched into a groove.
    cuts + paint: slice along planes, then paint(centre) -> (colour, fabric) per face.
    floor: flatten everything below this height, for feet that sit on the ground.
    """
    bm = bmesh.new()
    for loc, scale, rot in prims:
        m = Matrix.Translation(loc) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') \
            @ Matrix.Rotation(rot[0], 4, 'X') @ Matrix.Diagonal((*scale, 1))
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1.0, matrix=m)
    me = bpy.data.meshes.new('blob')
    bm.to_mesh(me)
    bm.free()
    me = _evaluate(me, [('REMESH', dict(mode='VOXEL', voxel_size=voxel)), ('SMOOTH', dict(factor=0.6, iterations=smooth))])
    v, n, _ = _arrays(me)
    if lumps:
        v = v + n * (_lumps(v, 9.0, seed) * lumps)[:, None]
    for p, axis in seams:
        axis = np.array(Vector(axis).normalized())
        d = (v - np.array(p)) @ axis
        v = v - n * (pinch * np.exp(-(d / width) ** 2))[:, None]
    if floor is not None:
        low = v[:, 2] < floor
        v[low, 2] = floor + (v[low, 2] - floor) * 0.12
    me.vertices.foreach_set('co', v.ravel())
    me.update()
    me.calc_loop_triangles()
    me = _evaluate(me, [('DECIMATE', dict(ratio=min(1.0, tris / max(1, len(me.loop_triangles)))))])
    if cuts:
        bm = bmesh.new()
        bm.from_mesh(me)
        for p, axis in cuts:
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4,
                                   plane_co=Vector(p), plane_no=Vector(axis).normalized())
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.to_mesh(me)
        bm.free()
    v, n, f = _arrays(me)
    bpy.data.meshes.remove(me)
    s = Shape(v, f, colour, fabric, give=give)
    if paint:
        c = v[f].mean(axis=1)
        for i in range(len(f)):
            got = paint(c[i])
            if got:
                s.col[i] = rgb(got[0])
                s.fab[i] = FAB[got[1]]
    if seams:
        d = np.full(len(v), 1.0)
        for p, axis in seams:
            axis = np.array(Vector(axis).normalized())
            d = np.minimum(d, np.abs((v - np.array(p)) @ axis))
        s.seam = d
    return s


def ball(loc, scale, colour, fabric='felt', rot=(0, 0, 0), gloss=1.0, segs=12, rings=7, give=1.0):
    """A plain ellipsoid, for noses, muzzles and pads."""
    if np.isscalar(scale):
        scale = (scale,) * 3
    v, f = [(0, 0, 1)], []
    for i in range(1, rings):
        a = math.pi * i / rings
        for j in range(segs):
            b = 2 * math.pi * j / segs
            v.append((math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a)))
    v.append((0, 0, -1))
    for j in range(segs):
        k = (j + 1) % segs
        f.append((0, 1 + j, 1 + k))
        for i in range(rings - 2):
            a, b = 1 + i * segs, 1 + (i + 1) * segs
            f += [(a + j, b + j, b + k), (a + j, b + k, a + k)]
        a = 1 + (rings - 2) * segs
        f.append((a + j, len(v) - 1, a + k))
    return Shape(v, f, colour, fabric, gloss, give=give).moved(loc, rot, scale)


def tube(points, radius, colour, fabric='weave', sides=6, gloss=1.0, caps=True, give=1.0, closed=False):
    """A thread, ribbon edge or pipe through the points. radius may be a list."""
    p = [Vector(q) for q in points]
    n = len(p)
    rad = [radius] * n if np.isscalar(radius) else list(radius)
    tang = []
    for i in range(n):
        if closed:
            t = p[(i + 1) % n] - p[i - 1]
        else:
            t = p[min(i + 1, n - 1)] - p[max(i - 1, 0)]
        tang.append(t.normalized() if t.length > 1e-9 else Vector((0, 0, 1)))
    up = Vector((0, 0, 1)) if abs(tang[0].z) < 0.9 else Vector((1, 0, 0))
    u = (up - tang[0] * up.dot(tang[0])).normalized()
    v, f = [], []
    for i in range(n):
        u = (u - tang[i] * u.dot(tang[i]))
        u = u.normalized() if u.length > 1e-6 else tang[i].orthogonal().normalized()
        w = tang[i].cross(u)
        for j in range(sides):
            a = 2 * math.pi * j / sides
            v.append(tuple(p[i] + (u * math.cos(a) + w * math.sin(a)) * rad[i]))
    for i in range(n if closed else n - 1):
        a, b = i * sides, ((i + 1) % n) * sides
        for j in range(sides):
            k = (j + 1) % sides
            f += [(a + j, a + k, b + k), (a + j, b + k, b + j)]
    if caps and not closed:
        v += [tuple(p[0]), tuple(p[-1])]
        for j in range(sides):
            k = (j + 1) % sides
            f += [(n * sides, k, j), (n * sides + 1, (n - 1) * sides + j, (n - 1) * sides + k)]
    return outward(Shape(v, f, colour, fabric, gloss, give=give))


def lathe(profile, colour, fabric='smooth', segs=18, gloss=1.0, loc=(0, 0, 0), normal=(0, 0, 1), paint=None, give=0.0):
    """Spin [(radius, height), ...] round an axis: buttons, spools, candles, pillars."""
    q = Vector((0, 0, 1)).rotation_difference(Vector(normal).normalized()).to_matrix()
    v, f, rows = [], [], []
    for r, z in profile:
        if r < 1e-6:
            rows.append([len(v)])
            v.append((0, 0, z))
        else:
            rows.append(list(range(len(v), len(v) + segs)))
            v += [(r * math.cos(2 * math.pi * j / segs), r * math.sin(2 * math.pi * j / segs), z) for j in range(segs)]
    band = []
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        for j in range(segs):
            k = (j + 1) % segs
            if len(a) > 1 and len(b) > 1:
                f += [(a[j], a[k], b[k]), (a[j], b[k], b[j])]
                band += [i, i]
            elif len(a) > 1:
                f.append((a[j], a[k], b[0]))
                band.append(i)
            elif len(b) > 1:
                f.append((a[0], b[k], b[j]))
                band.append(i)
    s = Shape([tuple(q @ Vector(p) + Vector(loc)) for p in v], f, colour, fabric, gloss, give=give)
    if paint:
        for i, bnd in enumerate(band):
            got = paint(bnd)
            if got:
                s.col[i] = rgb(got[0])
                s.fab[i] = FAB[got[1]]
                if len(got) > 2:
                    s.gloss[i] = got[2]
    return outward(s)


def cushion(size, loc=(0, 0, 0), rot=(0, 0, 0), puff=0.06, div=5, colour='#888888', fabric='felt', round_=0.35, give=0.0):
    """A padded block: a box whose faces swell and whose edges are rounded."""
    sx, sy, sz = (s / 2 for s in size)
    v, f, index = [], [], {}

    def add(p):
        key = tuple(round(c, 5) for c in p)
        if key not in index:
            index[key] = len(v)
            v.append(p)
        return index[key]
    for axis in range(3):
        for sign in (-1, 1):
            a, b = (axis + 1) % 3, (axis + 2) % 3
            grid = []
            for i in range(div + 1):
                row = []
                for j in range(div + 1):
                    p = [0, 0, 0]
                    p[axis], p[a], p[b] = sign, 2 * i / div - 1, 2 * j / div - 1
                    row.append(add(tuple(p)))
                grid.append(row)
            for i in range(div):
                for j in range(div):
                    q = (grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1])
                    f += [(q[0], q[1], q[2]), (q[0], q[2], q[3])] if sign > 0 else [(q[0], q[2], q[1]), (q[0], q[3], q[2])]
    c = np.array(v, dtype=float)
    edge = min(sx, sy, sz) * round_
    half = np.array([sx, sy, sz])
    core = np.clip(c * half, -(half - edge), half - edge)
    d = c * half - core
    ln = np.linalg.norm(d, axis=1, keepdims=True)
    p = core + np.where(ln > 1e-9, d / np.maximum(ln, 1e-9) * edge, 0)
    swell = np.ones(len(c))
    for k in range(3):
        swell *= np.where(np.abs(c[:, k]) > 0.999, 1.0, 1 - np.abs(c[:, k]) ** 3)
    face_n = np.where(np.abs(c) > 0.999, np.sign(c), 0)
    p += face_n * (puff * swell)[:, None]
    return outward(Shape(p, f, colour, fabric, give=give)).moved(loc, rot)


# --------------------------------------------------------------------- things sewn on

def hit(hosts, origin, direction):
    """Nearest surface point and normal along a ray, or None."""
    if isinstance(hosts, Shape):
        hosts = [hosts]
    best = None
    o, d = Vector(origin), Vector(direction).normalized()
    for h in hosts:
        p, n, _, dist = h.bvh().ray_cast(o, d)
        if p is not None and (best is None or dist < best[2]):
            best = (p, n if n.dot(d) < 0 else -n, dist)
    return (best[0], best[1]) if best else None


def stitch(p, n, across, length=0.085, r=0.0105, lift=0.012, colour='#C8323C'):
    """One raised stitch: dives into the cloth at both ends."""
    n = Vector(n).normalized()
    a = Vector(across)
    a = (a - n * a.dot(n)).normalized() * (length / 2)
    p = Vector(p)
    return tube([p - a - n * 0.012, p - a * 0.55 + n * lift, p + a * 0.55 + n * lift, p + a - n * 0.012], r * 1.22, colour, 'weave', sides=3, caps=False)


def seam_arc(host, centre, a0, a1, count, colour, axis='x', length=0.085, tilt=0.3, r=0.0105):
    """Stitches over a seam in the plane through `centre`.
    Angles in degrees: 0 is the front, 90 the top, 180 the back."""
    out = []
    c = Vector(centre)
    for i in range(count):
        a = math.radians(a0 + (a1 - a0) * i / max(1, count - 1))
        d = Vector((0, -math.cos(a), math.sin(a))) if axis == 'x' else Vector((-math.cos(a), 0, math.sin(a)))
        got = hit(host, c + d * 2, -d)
        if got:
            side = Vector((1, 0, 0)) if axis == 'x' else Vector((0, 1, 0))
            along = d.cross(side)
            out.append(stitch(got[0], got[1], side + along * tilt * (-1) ** i, length, r, colour=colour))
    return out


def seam_line(host, points, outward, count, colour, length=0.075, tilt=0.3, r=0.0105, t0=0.0, t1=1.0):
    """Stitches along a limb. `outward` points from the limb's core to the seam."""
    pts = spline(points, 10)
    o = Vector(outward).normalized()
    out = []
    for i in range(count):
        t = (t0 + (t1 - t0) * (i + 0.5) / count) * (len(pts) - 1)
        k = min(int(t), len(pts) - 2)
        q = pts[k].lerp(pts[k + 1], t - k)
        along = (pts[k + 1] - pts[k]).normalized()
        got = hit(host, q + o * 1.2, -o)
        if got:
            out.append(stitch(got[0], got[1], along.cross(got[1]) + along * tilt * (-1) ** i, length, r, colour=colour))
    return out


def outline(kind, a):
    """Edge of a patch, as radius by angle."""
    c, s = math.cos(a), math.sin(a)
    if kind == 'square':
        return (abs(c) ** 5 + abs(s) ** 5) ** (-1 / 5)
    if kind == 'heart':
        x = abs(c)
        return (0.62 + 0.55 * x ** 1.2 * max(0.0, s + 0.35) + 0.42 * max(0.0, -s) ** 3) * (1.0 - 0.34 * max(0.0, s) ** 7)
    return 1.0


def patch(hosts, origin, direction, size, colour, fabric='felt', kind='square', rot=0.0, thread='#C8323C', every=0.075,
          segs=24, rings=3, lift=0.009, stretch=(1, 1), length=0.06):
    """A piece of cloth laid on a surface and sewn round its edge."""
    d = Vector(direction).normalized()
    up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((0, 1, 0))
    u = d.cross(up).normalized()
    w = u.cross(d).normalized()
    u, w = u * math.cos(rot) + w * math.sin(rot), w * math.cos(rot) - u * math.sin(rot)
    o = Vector(origin)

    def at(a, k):
        e = outline(kind, a) * size * k
        return hit(hosts, o + u * (math.cos(a) * e * stretch[0]) + w * (math.sin(a) * e * stretch[1]), d)
    mid = hit(hosts, o, d)
    if not mid:
        return []
    v, f = [tuple(mid[0] + mid[1] * lift)], []
    last = mid
    for i in range(1, rings + 1):
        for j in range(segs):
            got = at(2 * math.pi * j / segs, i / rings) or last
            last = got
            v.append(tuple(got[0] + got[1] * (lift if i < rings else -0.006)))
    # A nearly full-size ring keeps the cloth proud of the surface right to its edge.
    for j in range(segs):
        got = at(2 * math.pi * j / segs, 0.95) or last
        v[1 + (rings - 2) * segs + j] = tuple(got[0] + got[1] * lift)
    for j in range(segs):
        k = (j + 1) % segs
        f.append((0, 1 + j, 1 + k))
        for i in range(rings - 1):
            a, b = 1 + i * segs, 1 + (i + 1) * segs
            f += [(a + j, b + j, b + k), (a + j, b + k, a + k)]
    s = Shape(v, f, colour, fabric)
    # Face the cloth outwards whichever way the frame came out.
    t = s.v[s.f[0]]
    if np.dot(np.cross(t[1] - t[0], t[2] - t[0]), np.array(d)) > 0:
        s.f = s.f[:, ::-1]
    out = [s]
    if thread:
        count = max(6, int(2 * math.pi * size * 1.1 / every))
        for i in range(count):
            a = 2 * math.pi * (i + 0.5) / count
            got = at(a, 0.97)
            if got:
                radial = u * math.cos(a) * stretch[0] + w * math.sin(a) * stretch[1]
                out.append(stitch(got[0] + got[1] * 0.004, got[1], radial, length, 0.009, colour=thread))
    return out


def button(loc, normal, r, colour, thread='#C8323C', holes=4, gloss=0.35, segs=13):
    """A sewn-on button: raised rim, holes, crossed thread."""
    n = Vector(normal).normalized()
    p = Vector(loc)
    rim = [(0, 0.20), (0.52, 0.20), (0.66, 0.36), (0.84, 0.40), (0.98, 0.26), (1, 0.02), (0.9, -0.3)]
    if segs > 20:
        rim = [(0, 0.20), (0.50, 0.20), (0.57, 0.23), (0.64, 0.33), (0.72, 0.39), (0.80, 0.405), (0.88, 0.385), (0.95, 0.32), (0.99, 0.20), (1, 0.04), (0.97, -0.16), (0.9, -0.3)]
    out = [lathe([(a * r, b * r) for a, b in rim], colour, 'smooth', segs, gloss, p, n)]
    u = n.orthogonal().normalized()
    if abs(n.z) < 0.95:
        u = Vector((0, 0, 1)).cross(n).normalized()
    w = n.cross(u)
    spots = [(-1, -1), (1, -1), (1, 1), (-1, 1)] if holes == 4 else [(-1, 0), (1, 0)]
    k = 0.22 * r if holes == 4 else 0.27 * r
    top = p + n * 0.205 * r
    for a, b in spots:
        out.append(lathe([(0, 0), (0.13 * r, -0.01 * r)], '#0B080C', 'smooth', 6 if segs < 20 else 16, 1.0, top + (u * a + w * b) * k + n * 0.012 * r, n))
    pairs = [(0, 2), (1, 3)] if holes == 4 else [(0, 1)]
    for a, b in pairs:
        s, e = (top + (u * spots[i][0] + w * spots[i][1]) * k for i in (a, b))
        out.append(tube([s - n * 0.02 * r, s.lerp(e, 0.3) + n * 0.09 * r, s.lerp(e, 0.7) + n * 0.09 * r, e - n * 0.02 * r], 0.075 * r, thread, 'weave', sides=4 if segs < 20 else 8, caps=False))
    return out


def eye(host, x, z, r, colour, thread='#C8323C', holes=4, gloss=0.3, glint=True):
    """A button eye, proud of the cloth and tipped up towards the camera, with a catchlight."""
    p, n = hit(host, (x, -2, z), (0, 1, 0))
    n = (n + Vector((0, -0.35, 0.22))).normalized()
    p = p + n * r * 0.30
    out = button(p, n, r, colour, thread, holes, gloss)
    if glint:
        u = Vector((0, 0, 1)).cross(n).normalized()
        out.append(ball(p + n * r * 0.40 + (u * 0.40 + n.cross(u) * 0.46) * r, r * 0.17, '#FFFFFF', 'smooth', gloss=0.1, segs=6, rings=4))
    return out


def draw(hosts, xz, r, colour, lift=0.004, front=True, sides=4):
    """Embroider a line on the front (or back) of something."""
    pts = []
    y = -2 if front else 2
    for x, z in xz:
        got = hit(hosts, (x, y, z), (0, 1 if front else -1, 0))
        if got:
            pts.append(got[0] + got[1] * lift)
    return [tube(spline(pts, 3), r, colour, 'weave', sides=sides)] if len(pts) > 1 else []


def tuft(loc, r, seed=0, n=7, spread=0.6, tris=260):
    """Stuffing pushing out of a hole."""
    rng = np.random.default_rng(seed)
    prims = [ell(loc, r * 0.75)]
    for _ in range(n):
        d = rng.normal(size=3)
        d /= np.linalg.norm(d)
        prims.append(ell(np.array(loc) + d * r * spread, r * rng.uniform(0.35, 0.6)))
    s = blob(prims, STUFFING, 'stuffing', tris, voxel=max(0.012, r * 0.14), smooth=3, lumps=0.0)
    return s


# --------------------------------------------------------------------- bake and export

def occlusion(shape, reach=0.45, rays=22, strength=0.85, floor=False):
    """How open each vertex is to the sky around it."""
    v, f = shape.v, shape.f
    tri = v[f]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    vn = np.zeros_like(v)
    for k in range(3):
        np.add.at(vn, f[:, k], fn)
    vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-12)
    g = (1 + 5 ** 0.5) / 2
    dirs = []
    for i in range(rays * 2):
        z = 1 - (2 * i + 1) / (rays * 2)
        a = 2 * math.pi * i / g
        dirs.append((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z))
    dirs = np.array(dirs)
    tree = shape.bvh()
    ao = np.ones(len(v))
    vecs = [Vector(d) for d in dirs]
    for i in range(len(v)):
        dots = dirs @ vn[i]
        o = Vector(v[i] + vn[i] * 0.012)
        total = occ = 0.0
        for j in np.nonzero(dots > 0.12)[0]:
            w = dots[j]
            total += w
            p, _, _, dist = tree.ray_cast(o, vecs[j], reach)
            if p is not None:
                occ += w * (1 - dist / reach) ** 0.7
            elif floor and vecs[j].z < 0 and o.z / -vecs[j].z < reach:
                occ += w * 0.6
        if total:
            ao[i] = 1 - strength * min(1.0, occ / total)
    return ao


def add_object(name, shape, loc=(0, 0, 0), parent=None, ao=None, reach=0.45):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in shape.v], [], [tuple(int(i) for i in t) for t in shape.f])
    me.shade_smooth()
    corner = shape.f.reshape(-1)
    if ao is None:
        ao = occlusion(shape, reach)
    col = np.repeat(np.column_stack([shape.col, shape.gloss]), 3, axis=0)
    ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    ca.data.foreach_set('color', col.ravel())
    me.color_attributes.active_color = ca
    # The glTF exporter writes v as 1 - v, so flip here and Godot reads the plain value.
    uv = me.uv_layers.new(name='UVMap')
    uv.data.foreach_set('uv', np.column_stack([np.repeat(shape.fab.astype(float), 3), 1 - ao[corner]]).ravel())
    uv2 = me.uv_layers.new(name='UV2')
    uv2.data.foreach_set('uv', np.column_stack([np.minimum(shape.seam[corner], 1.0), 1 - shape.give[corner]]).ravel())
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    ob.parent = parent
    bpy.context.scene.collection.objects.link(ob)
    return ob


def add_empty(name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    e.parent = parent
    bpy.context.scene.collection.objects.link(e)
    return e


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(name, folder, nodes, sockets=(), reach=0.45):
    """nodes: [(node name, Shape or [Shape], location)]. Writes folder/name.glb."""
    reset()
    total = 0
    for node, shape, loc in nodes:
        if not isinstance(shape, Shape):
            shape = combine(shape)
        total += shape.tris
        add_object(node, shape, loc, reach=reach)
    for node, loc in sockets:
        add_empty(node, loc)
    for o in bpy.context.scene.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f'{folder}/{name}.glb', export_format='GLB', use_selection=True, export_apply=True,
                              export_materials='NONE', export_vertex_color='ACTIVE', export_all_vertex_colors=False,
                              export_active_vertex_color_when_no_material=True, export_texcoords=True, export_normals=True,
                              export_animations=False, export_yup=True)
    print(f'MODEL {name} {total} tris', flush=True)
    return total
