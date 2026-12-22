"""Every character part. Each is modelled with its joint at the origin, facing -Y, +Z up.

Arms are modelled for the toy's own left side (+X) and mirrored in the game, so any arm fits either
shoulder. Every pair of legs reaches the ground 0.40 below its joint, so any legs fit any body.
"""
import math

import numpy as np
import bpy  # noqa: F401  (mathutils only exists once bpy is loaded)
from mathutils import Matrix, Vector

from kit import (STUFFING, Shape, ball, blob, button, combine, draw, ell, export, eye, hit, lathe, limb, patch,
                 seam_arc, seam_line, shade, spline, stitch, tube, tuft)

X = ((0, 0, 0), (1, 0, 0))   # the centre seam every toy has

# Scrap: leftovers
OCHRE, TEAL, ROSE, CREAM = '#E2A458', '#79B0AA', '#DE7B80', '#F6E7CB'
MUSTARD, DENIM, RED, INK = '#EDBE4A', '#7892C4', '#CF2F3C', '#1A1520'
# The Litter
LILAC, PINK, MILK, WINE = '#DCC0D6', '#EE8FA4', '#F6E6EC', '#8A3558'
# Hugger
RUST, HONEY, UMBER, FLAX = '#C46E33', '#F0C78C', '#8A4526', '#F4DFAE'
# Weeper
SKY, SHELL, NAVY, TEAR = '#8DB3E2', '#E6BAD2', '#38558C', '#BDEBFF'
# The Favourite
VELVET, SNOW, APRICOT, SATIN, GOLD = '#F6E3BE', '#FFFDF6', '#E2A66A', '#2A5BC4', '#F2BE3C'


def ear_inner(loc, scale, colour, rot=(0, 0, 0), fabric='felt'):
    return ball(loc, scale, colour, fabric, rot, segs=12, rings=7)


# --------------------------------------------------------------------- heads

def scrap_head():
    def paint(c):
        if (c[0] - 0.30) * 0.6 + (c[2] - 0.60) * 0.8 > 0:
            return ROSE, 'corduroy'
        if (-c[0] - 0.29) * 0.6 + (c[2] - 0.58) * 0.8 > 0:
            return MUSTARD, 'felt'
        return (OCHRE, 'fleece') if c[0] > 0 else (TEAL, 'felt')
    h = blob([ell((0, -.02, .37), (.46, .41, .37)), ell((.2, -.14, .27), (.22, .21, .18)), ell((-.2, -.14, .27), (.22, .21, .18)),
              ell((.34, .03, .71), (.165, .09, .165), (0, .25, 0)), ell((-.35, .03, .67), (.135, .08, .13), (0, -.35, 0)),
              ell((0, 0, .06), (.18, .17, .10))],
             OCHRE, 'fleece', 1200, seams=[X], cuts=[X, ((.30, 0, .60), (.6, 0, .8)), ((-.29, 0, .58), (-.6, 0, .8))], paint=paint, seed=3)
    muzzle = ball((0, -.385, .255), (.2, .15, .15), CREAM, 'felt', segs=15, rings=8)
    face = [h, muzzle]
    out = face + [ear_inner((.345, -.045, .715), (.10, .035, .10), CREAM, (0, .25, 0)),
                  ear_inner((-.355, -.035, .67), (.078, .03, .075), ROSE, (0, -.35, 0)),
                  ball((0, -.525, .315), (.075, .045, .052), '#3A1F33', 'velvet', gloss=.6, segs=10, rings=6)]
    out += eye(h, .205, .43, .112, INK, RED, 4) + eye(h, -.205, .42, .090, '#E8F1FA', '#3E5A86', 2, glint=False)
    out += draw(muzzle, [(0, .275), (0, .205)], .008, INK) + draw(muzzle, [(-.075, .165), (-.035, .188), (0, .203), (.035, .188), (.075, .165)], .008, INK)
    out += seam_arc(h, (0, 0, .36), 34, 205, 15, RED)
    out += patch(h, (-.20, -1.5, 1.62), (0, 1, -.72), .095, ROSE, 'felt', 'square', .3, RED, .07)
    out += patch(h, (.17, 2, .42), (0, -1, 0), .15, DENIM, 'corduroy', 'square', -.2, RED)
    out.append(tuft((-.27, .0, .60), .05, 4, 5, tris=120))
    return [('mesh', out, (0, 0, 0))], []


def rabbit_head():
    ear_up = [(.13, .02, .50), (.17, .03, .78), (.24, .06, 1.10), (.27, .05, 1.26)]
    ear_flop = [(-.13, .02, .50), (-.19, .03, .78), (-.33, .02, .95), (-.50, -.02, .88), (-.57, -.04, .68)]
    h = blob([ell((0, -.02, .33), (.37, .35, .32)), ell((.16, -.13, .24), (.19, .18, .15)), ell((-.16, -.13, .24), (.19, .18, .15)),
              ell((0, 0, .06), (.17, .16, .10))]
             + limb(ear_up, [.085, .105, .115, .05], (1, .62, 1)) + limb(ear_flop, [.085, .10, .11, .115, .075], (1, .62, 1)),
             LILAC, 'fleece', 1250, seams=[((0, 0, 0), (1, 0, 0))], seed=5)
    muzzle = blob([ell((.075, -.345, .225), (.105, .095, .085)), ell((-.075, -.345, .225), (.105, .095, .085))], MILK, 'felt', 260, lumps=0, smooth=4)
    out = [h, muzzle, ball((0, -.435, .275), (.05, .03, .036), PINK, 'velvet', gloss=.6, segs=10, rings=6)]
    # Inner ears follow the ear curves.
    for path, w, off in ((ear_up[1:], .062, (-.005, -.070, -.02)), (ear_flop[2:], .06, (.0, -.062, .0))):
        pts = spline(path, 12)
        out.append(blob([ell(Vector(p) + Vector(off), (w, .03, w)) for p in pts], PINK, 'felt', 190, lumps=0, smooth=4, voxel=.016))
    # Two felt teeth: the only thing about them that says run.
    for s in (-1, 1):
        out.append(ball((s * .030, -.415, .135), (.030, .016, .052), '#FFFBEF', 'felt', segs=8, rings=6))
    out += eye(h, .178, .365, .098, INK, '#F6E6EC', 4) + eye(h, -.178, .36, .086, '#D8314C', INK, 2)
    out += draw([muzzle, h], [(0, .25), (0, .195)], .007, WINE)
    out += seam_arc(h, (0, 0, .30), 36, 195, 12, WINE, length=.075)
    out += patch(h, (.14, 2, .34), (0, -1, 0), .11, MILK, 'felt', 'circle', 0, WINE, .07)
    return [('mesh', out, (0, 0, 0))], []


def bear_head():
    def paint(c):
        return None
    h = blob([ell((0, -.01, .38), (.53, .43, .39)), ell((.26, -.12, .26), (.26, .24, .20)), ell((-.26, -.12, .26), (.26, .24, .20)),
              ell((.43, .04, .68), (.17, .10, .17), (0, .4, 0)), ell((-.43, .04, .68), (.17, .10, .17), (0, -.4, 0)),
              ell((0, 0, .06), (.2, .18, .10))],
             RUST, 'fleece', 1200, seams=[X], seed=7, lumps=.016)
    muzzle = blob([ell((0, -.40, .25), (.25, .17, .165)), ell((.10, -.44, .20), (.13, .12, .10)), ell((-.10, -.44, .20), (.13, .12, .10))],
                  HONEY, 'felt', 300, lumps=0, smooth=5, seams=[X], pinch=.012)
    out = [h, muzzle, ear_inner((.435, -.045, .685), (.105, .04, .105), HONEY, (0, .4, 0)), ear_inner((-.435, -.045, .685), (.105, .04, .105), HONEY, (0, -.4, 0)),
           ball((0, -.575, .335), (.105, .055, .068), '#2A1712', 'velvet', gloss=.6, segs=11, rings=7)]
    out += eye(h, .20, .475, .088, INK, FLAX, 4) + eye(h, -.20, .47, .080, '#3B241C', FLAX, 2)
    out += draw(muzzle, [(0, .28), (0, .20)], .010, '#2A1712') + draw(muzzle, [(-.13, .20), (-.07, .165), (0, .195), (.07, .165), (.13, .20)], .010, '#2A1712')
    # Worried eyebrows, embroidered.
    out += draw(h, [(.10, .635), (.19, .635), (.30, .585)], .017, UMBER) + draw(h, [(-.10, .635), (-.19, .635), (-.30, .585)], .017, UMBER)
    out += seam_arc(h, (0, 0, .36), 44, 200, 13, FLAX, length=.1, r=.012)
    out += patch(h, (-.2, 2, .45), (0, -1, 0), .15, UMBER, 'corduroy', 'square', .25, FLAX)
    return [('mesh', out, (0, 0, 0))], []


def elephant_head():
    trunk = [(0, -.30, .30), (0, -.46, .20), (.03, -.56, .03), (.10, -.64, -.10), (.22, -.74, -.11), (.31, -.80, .0)]
    h = blob([ell((0, -.01, .37), (.40, .38, .37)), ell((.15, -.14, .30), (.2, .2, .18)), ell((-.15, -.14, .30), (.2, .2, .18)),
              ell((0, -.06, .62), (.22, .2, .15)), ell((0, 0, .06), (.18, .17, .10)),
              ell((.60, .06, .40), (.33, .055, .36), (0, .12, .25)), ell((-.60, .06, .40), (.33, .055, .36), (0, -.12, -.25)),
              ell((.40, .03, .42), (.16, .07, .22)), ell((-.40, .03, .42), (.16, .07, .22))]
             + limb(trunk, [.150, .130, .108, .096, .088, .100]),
             SKY, 'corduroy', 1500, seams=[X], pinch=.014, seed=9)
    out = [h, ear_inner((.625, -.01, .39), (.235, .03, .265), SHELL, (0, .12, .25)), ear_inner((-.625, -.01, .39), (.235, .03, .265), SHELL, (0, -.12, -.25)),
           ball((.346, -.824, .044), (.058, .058, .058), SHELL, 'felt', segs=11, rings=7)]
    for s in (-1, 1):
        r = .108 if s > 0 else .098
        out += eye(h, s * .205, .45, r, '#1C2A48', '#DCEBFF', 4, .2)
        p, n = hit(h, (s * .205, -2, .45), (0, 1, 0))
        # Heavy lids that slope down at the outside, then the tears.
        out.append(ball(p + n * .030 + Vector((s * .012, .004, .072)), (r * 1.16, .066, r * .56), shade(SKY, .90), 'corduroy', (0, s * .50, 0), segs=10, rings=6))
        for i, (dx, z, k) in enumerate(((.035, .305, 1.15), (.075, .20, .85))):
            got = hit(h, (s * (.205 + dx), -2, z), (0, 1, 0))
            if got:
                out.append(ball(got[0], (.032 * k, .018, .05 * k), TEAR, 'smooth', gloss=.2, segs=8, rings=5))
    # Rings of stitching round the trunk.
    for t, r in ((.30, .118), (.48, .10), (.66, .094)):
        pts = spline(trunk, 10)
        i = int(t * (len(pts) - 1))
        c, along = pts[i], (pts[i + 1] - pts[i]).normalized()
        u = along.orthogonal().normalized()
        w = along.cross(u)
        ring = []
        for k in range(10):
            a = 2 * math.pi * k / 10
            d = u * math.cos(a) + w * math.sin(a)
            got = hit(h, c + d * .3, -d)
            ring.append((got[0] + got[1] * .003) if got else c + d * r)
        out.append(tube(ring, .008, NAVY, 'weave', sides=4, closed=True))
    out += seam_arc(h, (0, 0, .36), 60, 200, 11, NAVY, length=.08)
    return [('mesh', out, (0, 0, 0))], []


def fox_head():
    prims = [ell((0, -.02, .35), (.41, .37, .33)), ell((0, 0, .06), (.18, .17, .10))]
    prims += limb([(0, -.22, .27), (0, -.40, .215), (0, -.56, .195)], [.215, .150, .080], (1, 1, .90))
    for s in (-1, 1):
        prims += limb([(s * .22, .02, .54), (s * .30, .035, .78), (s * .355, .04, 1.00)], [.185, .130, .030], (1, .55, 1))
        prims += limb([(s * .22, -.10, .25), (s * .37, -.05, .15), (s * .47, -.01, .06)], [.18, .115, .03], (1, .85, 1))

    def paint(c):
        if c[2] > .90 and abs(c[0]) > .2:
            return APRICOT, 'velvet'
        lower = c[2] < .235 + .10 * max(0, -c[1] - .3) and c[1] < .05
        return (SNOW, 'velvet') if lower else None
    h = blob(prims, VELVET, 'velvet', 1350, lumps=0, seams=[X], pinch=.010, width=.022, smooth=10, cuts=[((0, 0, .90), (0, 0, 1)), ((0, -.3, .235), (0, .1, 1))], paint=paint)
    out = [h, ball((0, -.640, .230), (.060, .044, .046), '#17121A', 'smooth', gloss=.25, segs=12, rings=7)]
    for s in (-1, 1):
        out += patch(h, (s * .292, -2, .775), (0, 1, 0), .20, '#F3B7A6', 'velvet', 'circle', s * -.28, None, segs=14, stretch=(.44, 1.0), lift=.012)
        # Glass eyes. Perfect, and matching.
        p, n = hit(h, (s * .205, -2, .405), (0, 1, 0))
        n = (n + Vector((0, -.55, .22))).normalized()
        out.append(ball(p + n * .006, (.096, .056, .108), '#F0A22E', 'smooth', gloss=.14, segs=14, rings=8))
        out.append(ball(p + n * .056 + Vector((-s * .004, 0, .002)), (.062, .016, .080), '#120B10', 'smooth', gloss=.12, segs=12, rings=8))
        out.append(ball(p + n * .068 + Vector((.024, 0, .034)), (.019, .010, .019), '#FFFFFF', 'smooth', gloss=.1, segs=6, rings=4))
        # Lashes lowered, like something being adored.
        lash = [(s * .095, .452), (s * .150, .522), (s * .235, .530), (s * .315, .470), (s * .350, .440)]
        out += draw(h, lash, .012, '#3A1F1A', lift=.030, sides=4)
    out += draw(h, [(0, .20), (0, .155)], .008, '#5A2B22') + draw(h, [(-.085, .175), (-.045, .145), (0, .155), (.045, .145), (.085, .175)], .008, '#5A2B22')
    out += seam_arc(h, (0, 0, .35), 62, 190, 16, GOLD, length=.05, tilt=0, r=.007)
    # The shop tag is still in its ear: a clipped card on a string.
    c = Vector((.50, -.05, .74))
    card = np.array([(-.075, 0, -.11), (.075, 0, -.11), (.075, 0, .07), (.04, 0, .11), (-.04, 0, .11), (-.075, 0, .07)])
    v = np.concatenate([card + [0, -.006, 0], card + [0, .006, 0]])
    f = [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 5), (6, 8, 7), (6, 9, 8), (6, 10, 9), (6, 11, 10)]
    for i in range(6):
        j = (i + 1) % 6
        f += [(i, i + 6, j + 6), (i, j + 6, j)]
    out.append(Shape(v, f, '#FFF6DC', 'cardboard').flat().moved(c, (.25, .35, -.25)))
    for k, w in ((.02, .045), (-.02, .05), (-.06, .035)):
        out.append(tube([c + Vector((-w, -.022 - .25 * k * .0, k)), c + Vector((w, -.022, k - .02))], .0065, SATIN, 'weave', sides=4))
    out.append(tube(spline([c + Vector((.02, 0, .09)), c + Vector((-.03, -.03, .16)), (.335, -.03, .86)], 6), .006, SATIN, 'weave', sides=5))
    return [('mesh', out, (0, 0, 0))], []


# --------------------------------------------------------------------- arms (left side)

ARM = [(0, 0, 0), (.10, -.01, -.15), (.17, -.04, -.36)]


def scrap_arm():
    def paint(c):
        return (ROSE, 'corduroy') if c[2] < -.235 else (OCHRE, 'fleece')
    a = blob(limb([(-.02, 0, .01), (.10, -.01, -.15), (.18, -.04, -.38)], [.115, .115, .14]), OCHRE, 'fleece', 1200, seams=[((.08, 0, 0), (.2, 1, 0))],
             cuts=[((0, 0, -.235), (0, 0, 1))], paint=paint, seed=11)
    out = [a, ball((.18, -.155, -.40), (.075, .03, .075), CREAM, 'felt', segs=12, rings=8)]
    out += seam_line(a, ARM, (1, 0, .3), 6, RED)
    for i in range(9):
        t = 2 * math.pi * i / 9
        d = Vector((math.cos(t), math.sin(t), 0))
        got = hit(a, Vector((.135, -.03, -.235)) + d * .5, -d)
        if got:
            out.append(stitch(got[0], got[1], (0, 0, 1), .06, colour=RED))
    return [('mesh', out, (0, 0, 0))], []


def scrap_stump():
    a = blob([ell((-.02, 0, .01), .115), ell((.045, 0, -.045), (.10, .105, .09))], OCHRE, 'fleece', 700, seed=12)
    out = [a, tuft((.105, 0, -.095), .085, 3, 9, tris=600)]
    # Torn threads still hanging from the shoulder.
    for i in range(6):
        t = 2 * math.pi * i / 6 + .3
        s = Vector((.085, 0, -.07)) + Vector((.05 * math.cos(t), .085 * math.sin(t), .045 * math.cos(t)))
        e = s + Vector((.05, .02 * math.sin(3 * t), -.10 - .035 * (i % 3)))
        out.append(tube(spline([s, s.lerp(e, .5) + Vector((.02, .012 * (-1) ** i, .012)), e], 4), .0075, RED, 'weave', sides=5))
    return [('mesh', out, (0, 0, 0))], []


def rabbit_arm():
    a = blob(limb([(-.02, 0, .01), (.11, -.02, -.17), (.19, -.07, -.42)], [.095, .082, .105]), LILAC, 'fleece', 1100, seams=[((.08, 0, 0), (.2, 1, 0))], seed=13)
    out = [a, ball((.195, -.165, -.44), (.045, .022, .045), PINK, 'felt', segs=10, rings=6)]
    for k in (-1, 0, 1):
        out.append(ball((.195 + k * .048, -.155, -.375 - abs(k) * .012), (.022, .018, .024), PINK, 'felt', segs=8, rings=6))
        out.append(ball((.195 + k * .052, -.155, -.505 + abs(k) * .02), (.016, .03, .022), '#FFFBEF', 'felt', (.6, 0, 0), segs=8, rings=5))
    out += seam_line(a, [(0, 0, 0), (.11, -.02, -.17), (.19, -.07, -.42)], (1, 0, .3), 7, WINE, .06)
    return [('mesh', out, (0, 0, 0))], []


def bear_arm():
    path = [(-.02, 0, .02), (.15, -.02, -.18), (.25, -.08, -.46)]
    a = blob(limb(path, [.15, .16, .215]), RUST, 'fleece', 1300, seams=[((.1, 0, 0), (.2, 1, 0))], seed=15, lumps=.016)
    out = [a, ball((.255, -.27, -.49), (.115, .04, .105), HONEY, 'felt', segs=14, rings=8)]
    for k in (-1, 0, 1):
        out.append(ball((.255 + k * .085, -.265, -.355 - abs(k) * .02), (.038, .025, .038), HONEY, 'felt', segs=8, rings=6))
        out.append(ball((.255 + k * .10, -.21, -.655 + abs(k) * .03), (.032, .05, .06), '#FFF6DC', 'felt', (.5, 0, 0), segs=8, rings=6))
    out += seam_line(a, path, (1, 0, .3), 7, FLAX, .1, r=.0125)
    out += patch([a], (2, .05, -.22), (-1, 0, 0), .085, UMBER, 'corduroy', 'square', .4, FLAX, .06)
    return [('mesh', out, (0, 0, 0))], []


def elephant_foot(at, size, tilt=0.):
    """Wide and flat under a narrow column, so that the outline is nobody else's. Returns the pad and three toenails."""
    lean = Matrix.Rotation(tilt, 3, 'Y')
    nails = []
    for k in (-1, 0, 1):
        turn = lean @ Matrix.Rotation(k * .70, 3, 'Z')
        nails.append(ball(Vector(at) + turn @ Vector((0, -size[1] * .97, -size[2] * .1)), (.056, .032, .052), CREAM, 'felt', turn.to_euler(), segs=10, rings=6))
    return ell(at, size, (0, tilt, 0)), nails


def elephant_arm():
    path = [(-.02, 0, .02), (.12, -.02, -.16), (.195, -.045, -.36), (.225, -.055, -.46)]
    at = Vector((.235, -.06, -.505))
    pad, nails = elephant_foot(at, (.235, .225, .105), -.32)
    a = blob(limb(path, [.14, .135, .15, .195]) + [pad], SKY, 'corduroy', 1300, seams=[((.1, 0, 0), (.2, 1, 0))], pinch=.014, seed=17)
    out = [a, ball(at + Vector((.031, 0, -.092)), (.165, .155, .022), SHELL, 'felt', (0, -.32, 0), segs=14, rings=6)] + nails
    out += seam_line(a, path, (1, 0, .3), 7, NAVY, .08)
    return [('mesh', out, (0, 0, 0))], []


def fox_arm():
    path = [(-.02, 0, .01), (.12, -.02, -.20), (.21, -.09, -.50)]

    def paint(c):
        return (APRICOT, 'velvet') if c[2] < -.31 - .25 * (c[0] - .15) else None
    a = blob(limb(path, [.115, .10, .135]), VELVET, 'velvet', 900, lumps=0, pinch=.010, width=.022, seams=[((.08, 0, 0), (.2, 1, 0))],
             cuts=[((.15, 0, -.31), (.25, 0, 1))], paint=paint)
    out = [a, ball((.215, -.215, -.52), (.058, .025, .052), '#F3B7A6', 'velvet', segs=12, rings=7)]
    for k in (-1, 0, 1):
        out.append(ball((.215 + k * .055, -.21, -.445 - abs(k) * .012), (.024, .018, .026), '#F3B7A6', 'velvet', segs=8, rings=6))
    out += seam_line(a, path, (1, 0, .3), 12, GOLD, .055, 0, .009)
    # A cuff of golden thread: this is the part that never wears out.
    for z, x, y in ((-.285, .160, -.045), (-.315, .166, -.052)):
        ring = []
        for i in range(14):
            t = 2 * math.pi * i / 14
            d = Vector((math.cos(t), math.sin(t), -.25 * math.cos(t)))
            got = hit(a, Vector((x, y, z)) + d * .4, -d)
            if got:
                ring.append(got[0] + got[1] * .004)
        out.append(tube(ring, .011, GOLD, 'weave', sides=5, closed=True, gloss=.45))
    return [('mesh', out, (0, 0, 0))], []


# --------------------------------------------------------------------- legs (a pair, hung from one joint)

def legs(prims, colour, fabric, tris, extras, floor=-.395, hip=.145, **kw):
    """Left and right are separate meshes so they can swing."""
    nodes = []
    for side, sign in (('L', 1), ('R', -1)):
        shape = blob(prims(sign), colour, fabric, tris, floor=floor, **{**kw, 'seed': kw.get('seed', 1) + sign})
        out = [shape] + extras(shape, sign)
        nodes.append((side, combine(out).moved((-sign * hip, 0, 0)), (sign * hip, 0, 0)))
    return nodes, []


def scrap_legs():
    def prims(s):
        # One fat, one thin: they came off two different bears.
        if s < 0:
            return limb([(s * .135, .01, .04), (s * .145, 0, -.15), (s * .15, -.01, -.29)], [.125, .098, .085]) + [ell((s * .155, -.10, -.33), (.105, .185, .08))]
        return limb([(s * .135, .01, .04), (s * .16, 0, -.15), (s * .17, -.02, -.27)], [.135, .155, .165]) + [ell((s * .175, -.09, -.30), (.175, .205, .12))]

    def extras(h, s):
        if s > 0:
            return [ball((.175, -.284, -.275), (.10, .03, .082), CREAM, 'felt', (.35, 0, 0), segs=12, rings=8)] \
                + seam_line(h, [(.14, 0, 0), (.16, 0, -.15), (.17, -.02, -.27)], (1, -.25, 0), 4, RED)
        return [ball((-.155, -.278, -.32), (.066, .024, .050), ROSE, 'felt', (.25, 0, 0), segs=12, rings=8)] \
            + seam_line(h, [(-.14, 0, 0), (-.145, 0, -.15), (-.15, -.01, -.27)], (-1, -.25, 0), 4, RED) \
            + patch([h], (-.147, -2, -.13), (0, 1, 0), .062, MUSTARD, 'felt', 'square', .3, RED, .05)

    def paint(c):
        return (DENIM, 'corduroy') if c[0] < 0 else (OCHRE, 'fleece')
    return legs(prims, OCHRE, 'fleece', 850, extras, paint=paint, seed=21)


def rabbit_legs():
    def prims(s):
        return limb([(s * .13, .02, .04), (s * .16, .03, -.12), (s * .15, .06, -.28)], [.125, .14, .09]) + limb([(s * .15, .08, -.325), (s * .16, -.14, -.33), (s * .17, -.33, -.325)], [.085, .095, .105], (1.05, 1, .72))

    def extras(h, s):
        out = [ball((s * .17, -.435, -.315), (.062, .02, .042), PINK, 'felt', segs=10, rings=6)]
        out += seam_line(h, [(s * .13, .02, 0), (s * .16, .03, -.14)], (s, -.2, 0), 3, WINE, .06)
        return out
    return legs(prims, LILAC, 'fleece', 800, extras, seed=23)


def bear_legs():
    def prims(s):
        return limb([(s * .15, .01, .05), (s * .18, 0, -.13), (s * .19, -.02, -.26)], [.165, .175, .175]) + [ell((s * .195, -.11, -.29), (.185, .235, .13))]

    def extras(h, s):
        out = [ball((s * .195, -.325, -.265), (.115, .035, .088), HONEY, 'felt', (.35, 0, 0), segs=12, rings=8)]
        out += seam_line(h, [(s * .15, 0, 0), (s * .18, 0, -.13), (s * .19, -.02, -.26)], (s, -.25, 0), 4, FLAX, .1, r=.0125)
        return out
    return legs(prims, RUST, 'fleece', 850, extras, hip=.165, seed=25, lumps=.016)


def elephant_legs():
    size = (.215, .225, .075)

    def foot(s):
        return s * .222, -.02, -.33

    def prims(s):
        return limb([(s * .145, .01, .05), (s * .185, 0, -.13), (s * .21, -.01, -.27)], [.155, .14, .16]) + [elephant_foot(foot(s), size)[0]]

    def extras(h, s):
        out = elephant_foot(foot(s), size)[1]
        out += seam_line(h, [(s * .145, 0, 0), (s * .175, 0, -.14), (s * .185, -.01, -.27)], (s, -.25, 0), 4, NAVY, .08)
        return out
    return legs(prims, SKY, 'corduroy', 850, extras, hip=.16, seed=27, pinch=.014)


def fox_legs():
    def prims(s):
        return limb([(s * .125, .01, .04), (s * .145, .015, -.15), (s * .145, 0, -.30)], [.125, .115, .095]) + [ell((s * .15, -.085, -.33), (.105, .17, .075))]

    def extras(h, s):
        out = [ball((s * .15 + k * .045, -.245 + abs(k) * .012, -.335), (.024, .02, .024), SNOW, 'velvet', segs=8, rings=6) for k in (-1, 0, 1)]
        out += seam_line(h, [(s * .125, 0, 0), (s * .145, .015, -.15), (s * .145, 0, -.30)], (s, -.25, 0), 7, GOLD, .05, 0, .008)
        return out

    def paint(c):
        return (APRICOT, 'velvet') if c[2] < -.17 else None
    return legs(prims, VELVET, 'velvet', 720, extras, lumps=0, cuts=[((0, 0, -.17), (0, 0, 1))], paint=paint)


# --------------------------------------------------------------------- bodies (origin at the hips)

def scrap_torso():
    def paint(c):
        if c[0] > 0:
            return (TEAL, 'felt') if c[2] > .27 else (MUSTARD, 'felt')
        return (OCHRE, 'fleece') if c[2] > .20 else (ROSE, 'corduroy')
    t = blob([ell((0, 0, .17), (.325, .285, .24)), ell((0, -.03, .16), (.27, .29, .20)), ell((0, 0, .40), (.25, .215, .20))], OCHRE, 'fleece', 1200,
             seams=[X], cuts=[X, ((0, 0, .27), (0, 0, 1)), ((0, 0, .20), (0, 0, 1))], paint=paint, seed=31)
    out = [t]
    out += patch(t, (-.02, -2, .20), (0, 1, 0), .155, CREAM, 'felt', 'circle', 0, RED, stretch=(1.05, 1.1))
    out += patch(t, (.14, 2, .24), (0, -1, 0), .13, DENIM, 'corduroy', 'square', .2, RED)
    out += seam_arc(t, (0, 0, .26), 48, 78, 3, RED) + seam_arc(t, (0, 0, .26), 100, 215, 9, RED)
    for z, a, b in ((.27, -1.35, 1.35), (.20, 1.8, 4.5)):
        for i in range(7):
            q = a + (b - a) * i / 6
            d = Vector((math.cos(q), math.sin(q), 0))
            got = hit(t, Vector((0, 0, z)) + d * 2, -d)
            if got:
                out.append(stitch(got[0], got[1], (0, 0, 1), .07, colour=RED))
    # The seam that will not stay shut, below the missing arm.
    out.append(tuft((.27, -.085, .30), .075, 8, 7, tris=300))
    return [('mesh', out, (0, 0, 0))], [('head', (0, -.01, .53)), ('arm_l', (.255, 0, .43)), ('arm_r', (-.255, 0, .43)), ('legs', (0, 0, .03))]


def rabbit_torso():
    t = blob([ell((0, .01, .16), (.285, .265, .22)), ell((0, 0, .38), (.215, .19, .18))], LILAC, 'fleece', 1200, seams=[X], seed=33)
    out = [t, ball((0, -.175, .20), (.165, .11, .17), MILK, 'felt', segs=16, rings=10), tuft((0, .30, .13), .11, 5, 8, tris=300)]
    out += seam_arc(t, (0, 0, .25), 60, 80, 2, WINE, length=.07) + seam_arc(t, (0, 0, .25), 100, 165, 5, WINE, length=.07)
    out += patch(t, (-2, 0, .24), (1, 0, 0), .10, PINK, 'corduroy', 'square', .3, WINE, .065)
    return [('mesh', out, (0, 0, 0))], [('head', (0, -.01, .48)), ('arm_l', (.215, 0, .39)), ('arm_r', (-.215, 0, .39)), ('legs', (0, 0, .03))]


def bear_torso():
    t = blob([ell((0, 0, .21), (.43, .37, .29)), ell((0, -.05, .19), (.36, .37, .24)), ell((0, 0, .47), (.36, .28, .23))], RUST, 'fleece', 1300, seams=[X], seed=35, lumps=.016)
    belly = ball((0, -.23, .22), (.27, .20, .22), HONEY, 'felt', segs=16, rings=10)
    out = [t, belly]
    # Opened once, and closed badly.
    out += draw([t, belly], [(.10, .36), (.12, .26), (.10, .15), (.12, .06)], .009, UMBER)
    for i in range(5):
        got = hit([belly, t], (.11, -2, .33 - i * .062), (0, 1, 0))
        out.append(stitch(got[0], got[1], (1, 0, .35 * (-1) ** i), .10, .012, colour=UMBER))
    out += patch([t, belly], (-.23, -2, .33), (0, 1, 0), .085, UMBER, 'corduroy', 'square', .25, FLAX, .065)
    out += seam_arc(t, (0, 0, .3), 100, 200, 8, FLAX, length=.1, r=.0125)
    out += patch(t, (-.17, 2, .28), (0, -1, 0), .14, UMBER, 'corduroy', 'square', -.2, FLAX)
    out.append(ball((0, .37, .13), .09, RUST, 'fleece', segs=12, rings=8))
    return [('mesh', out, (0, 0, 0))], [('head', (0, -.02, .61)), ('arm_l', (.355, 0, .50)), ('arm_r', (-.355, 0, .50)), ('legs', (0, 0, .03))]


def elephant_torso():
    t = blob([ell((0, 0, .19), (.36, .33, .26)), ell((0, -.04, .17), (.30, .33, .21)), ell((0, 0, .42), (.28, .24, .21))], SKY, 'corduroy', 1500, seams=[X], pinch=.014, seed=37)
    out = [t]
    out.append(ball((0, -.215, .17), (.235, .15, .185), SHELL, 'felt', segs=16, rings=10))
    out += patch(t, (-2, -.06, .30), (1, 0, 0), .10, ROSE, 'felt', 'square', .3, CREAM, .065)
    out += seam_arc(t, (0, 0, .28), 100, 195, 8, NAVY, length=.085)
    out += patch(t, (.13, 2, .22), (0, -1, 0), .12, SHELL, 'felt', 'square', .3, NAVY)
    tail = spline([(0, .29, .20), (0, .40, .12), (.03, .44, .0)], 5)
    out += [tube(tail, .02, SKY, 'corduroy', sides=6), ball((.03, .44, -.02), (.035, .035, .05), NAVY, 'weave', segs=8, rings=6)]
    return [('mesh', out, (0, 0, 0))], [('head', (0, -.02, .55)), ('arm_l', (.285, 0, .45)), ('arm_r', (-.285, 0, .45)), ('legs', (0, 0, .03))]


def bow(side):
    """One plump loop of satin and its hanging tail."""
    loop = blob(limb([(side * .02, 0, 0), (side * .17, -.02, .085), (side * .32, -.01, .075)], [.045, .110, .095], (1, .55, 1)), SATIN, 'weave', 260, lumps=.01, smooth=5, voxel=.016)
    tail_ = blob(limb([(side * .02, .0, -.02), (side * .10, -.04, -.17), (side * .15, -.05, -.31)], [.035, .055, .080], (1, .30, 1)), SATIN, 'weave', 160, lumps=0, smooth=3, voxel=.014)
    out = []
    for s in (loop, tail_):
        s.gloss[:] = .35
        out.append(s)
    return out


def fox_torso():
    def paint(c):
        front = c[1] < -.10 and abs(c[0]) < .17 + .10 * (c[2] - .1)
        return (SNOW, 'velvet') if front else None
    t = blob([ell((0, .01, .16), (.295, .275, .23)), ell((0, -.01, .36), (.245, .225, .22)), ell((0, -.10, .42), (.18, .16, .13))], VELVET, 'velvet', 1150, lumps=0,
             pinch=.010, width=.022, seams=[X], cuts=[((0, -.10, 0), (0, 1, 0)), ((.17, 0, .1), (1, 0, -.10)), ((-.17, 0, .1), (-1, 0, -.10))], paint=paint)
    out = [t]
    out += seam_arc(t, (0, 0, .26), 5, 60, 9, GOLD, length=.045, tilt=0, r=.007) + seam_arc(t, (0, 0, .26), 100, 200, 14, GOLD, length=.045, tilt=0, r=.007)
    # Satin ribbon at the neck, still tied the way the shop tied it.
    ring = []
    for i in range(16):
        a = 2 * math.pi * i / 16
        d = Vector((math.cos(a), math.sin(a), 0))
        got = hit(t, Vector((0, -.02, .505)) + d, -d)
        ring.append(got[0] + got[1] * .012 if got else Vector((0, -.02, .505)) + d * .2)
    out.append(tube(ring, .034, SATIN, 'weave', sides=6, closed=True, gloss=.35))
    p, n = hit(t, (0, -2, .49), (0, 1, 0))
    for s in (-1, 1):
        out += [b.moved(p + n * .055) for b in bow(s)]
    out.append(ball(p + n * .06, (.058, .045, .052), SATIN, 'weave', gloss=.35, segs=12, rings=8))
    return [('mesh', out, (0, 0, 0))], [('head', (0, -.02, .545)), ('arm_l', (.245, 0, .44)), ('arm_r', (-.245, 0, .44)), ('legs', (0, 0, .03)), ('tail', (0, .24, .12))]


def fox_tail():
    path = [(0, 0, 0), (.02, .22, .06), (.06, .46, .26), (.08, .60, .56), (.04, .60, .88)]

    def paint(c):
        return (SNOW, 'velvet') if c[2] > .60 else None
    t = blob(limb(path, [.075, .15, .215, .20, .04]), VELVET, 'velvet', 1050, lumps=0, smooth=11, cuts=[((0, 0, .60), (0, 0, 1))], paint=paint,
             seams=[((.04, 0, 0), (1, 0, 0))], pinch=.010, width=.022)
    out = [t] + seam_line(t, path, (0, 1, .4), 12, GOLD, .05, 0, .008, .12, .8)
    return [('mesh', out, (0, 0, 0))], []


# --------------------------------------------------------------------- loose pieces

def heart():
    """The Favourite's squeaker."""
    h = blob([ell((.10, 0, .07), (.13, .085, .13), (0, .5, 0)), ell((-.10, 0, .07), (.13, .085, .13), (0, -.5, 0)), ell((0, 0, -.03), (.12, .08, .12)), ell((0, 0, -.12), (.06, .06, .08))],
             '#E02440', 'velvet', 900, voxel=.012, lumps=0, smooth=6, seams=[((0, 0, 0), (0, 1, 0))], pinch=.012, width=.018)
    out = [h, lathe([(0, .012), (.028, .012), (.034, .004), (.034, -.02)], '#E9D9A8', 'smooth', 12, .12, (0, -.095, .03), (0, -1, 0))]
    out += [lathe([(0, 0), (.012, 0), (.013, -.006)], '#241015', 'smooth', 8, 1, (0, -.108, .03), (0, -1, 0))]
    for i in range(16):
        a = 2 * math.pi * i / 16
        d = Vector((math.cos(a), 0, math.sin(a)))
        got = hit(h, Vector((0, 0, .0)) + d, -d)
        if got:
            out.append(stitch(got[0], got[1], (0, 1, 0), .04, .006, .007, GOLD))
    return [('mesh', out, (0, 0, 0))], []


def puff():
    rng = np.random.default_rng(21)
    prims = [ell((0, 0, 0), .125)]
    for _ in range(9):
        d = rng.normal(size=3)
        prims.append(ell(d / np.linalg.norm(d) * rng.uniform(.07, .115), rng.uniform(.070, .105)))
    return [('mesh', [blob(prims, STUFFING, 'stuffing', 260, voxel=.013, smooth=7, lumps=.012, seed=4)], (0, 0, 0))], []


def joint_tuft():
    """Stuffing that shows in a gaping seam."""
    return [('mesh', [tuft((0, 0, 0), .135, 5, 11, .75, 420)], (0, 0, 0))], []


def loose_button():
    return [('mesh', button((0, 0, 0), (0, 0, 1), .06, '#E8F1FA', RED, 4), (0, 0, 0))], []


def loose_thread():
    pts = spline([(-.16, 0, 0), (-.06, .035, .05), (.04, -.03, .0), (.16, .02, .045)], 4)
    return [('mesh', [tube(pts, .009, RED, 'weave', sides=5)], (0, 0, 0))], []


def needle():
    out = [lathe([(0, .62), (.006, .5), (.014, .1), (.016, -.05), (.012, -.1), (0, -.115)], '#DDE3EA', 'smooth', 8, .1),
           tube(spline([(0, 0, -.08), (.05, .02, -.16), (-.02, .05, -.30), (.05, 0, -.46)], 5), .008, RED, 'weave', sides=5)]
    return [('mesh', out, (0, 0, 0))], []


PARTS = {f.__name__: f for f in (
    scrap_torso, scrap_head, scrap_arm, scrap_stump, scrap_legs,
    rabbit_torso, rabbit_head, rabbit_arm, rabbit_legs,
    bear_torso, bear_head, bear_arm, bear_legs,
    elephant_torso, elephant_head, elephant_arm, elephant_legs,
    fox_torso, fox_head, fox_arm, fox_legs, fox_tail,
    heart, puff, joint_tuft, loose_button, loose_thread, needle)}


def build(folder, names):
    for name in names:
        nodes, sockets = PARTS[name]()
        export(name, folder, nodes, sockets, reach=.3)
