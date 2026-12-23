"""Felsgewölbe, Steinbögen, Grubenwände und Geröll der Höhlenfabrik (Blender, ohne Oberfläche).

Aufruf:  blender -b -P tools/blender/cave_factory_shells.py -- <ziel.glb>
   oder: python tools/blender/cave_factory_shells.py -- <ziel.glb>   (mit dem Paket bpy)

Alles ist in Godot-Koordinaten gebaut (x, y hoch, z), die Maße stehen in
scripts/act2/cave_factory.gd. Kollision macht das Level selbst, hier entsteht nur Optik.
Der Namensanfang legt in Godot das Material fest: Rock_ = Fels, Block_ = behauene Steine,
Wall_ = Mauerwerk, Solid_ = Fels (für beide baut Godot auch die Kollision aus dem Netz).

Die Halle ist absichtlich unförmig: BAYS sind Nischen in den Seitenwänden (z-Mitte, Breite,
Tiefe). Dieselbe Tabelle steht in cave_factory.gd (wall_at), beide müssen gleich bleiben.
"""
import math
import random
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector, noise

BIG_X = 48.0
HALL_N, HALL_S = -52.0, -232.0
SPRING = 18.0          # hier endet das Mauerwerk und beginnt das Felsgewölbe
APEX = 46.0
UP = 6.0
PIT_N, PIT_S = -108.0, -160.0
ARCHES = [(-54.0, 0.0), (-81.0, 0.0), (-105.5, 6.0), (-134.0, -13.0), (-162.0, 6.0), (-199.0, 6.0)]
BAYS = {
    -1: [(-67.5, 24, 7.5), (-93.5, 21, 4.0), (-120, 25, 8.5), (-148, 24, 5.0), (-205, 8, 2.5), (-223, 17, 6.5)],
    1: [(-67.5, 24, 4.5), (-93.5, 22, 8.5), (-120, 25, 5.0), (-148, 24, 9.0)],
}
rnd = random.Random(2312)


def bump(t, mid, width, amp):
    k = (t - mid) / width * 2
    return amp * 0.5 * (1 + math.cos(math.pi * k)) if abs(k) < 1 else 0.0


def half_at(side, z):
    """Abstand der Seitenwand (-1 links, 1 rechts) von der Mitte."""
    return BIG_X + sum(bump(z, *b) for b in BAYS[side])


def end_n(x):
    """Nordwand: die Ecken sind rund."""
    return HALL_N - 5.0 * max(0.0, (abs(x) - 30.0) / 18.0) ** 2


def end_s(x):
    """Südwand: links eine runde Ecke, daneben eine Nische; rechts gerade (Sandschleuse)."""
    corner = 7.0 * max(0.0, (-x - 38.0) / 10.0) ** 2
    return HALL_S + min(corner, 14.0) - bump(x, -21.0, 27.0, 5.0)


def apex_at(z):
    return APEX + 3.5 * math.sin(z * 0.055) + 1.8 * math.sin(z * 0.13 + 1.0)


def fbm(p, scale, octaves=4):
    return noise.fractal(Vector(p) * scale, 1.0, 2.1, octaves, noise_basis='PERLIN_ORIGINAL')


def rough(p, amp, scale):
    """Grobe Felsform: breite Beulen, Kanten und waagrechte Schichten."""
    v = fbm(p, scale) * amp
    v += abs(noise.noise(Vector(p) * scale * 2.7)) * amp * 0.55
    layer = math.sin(p[1] * 1.7 + 2.0 * noise.noise(Vector(p) * 0.12))
    return v + 0.12 * amp * (1.0 if layer > 0.35 else 0.0)


def to_blender(p):
    return (p[0], -p[2], p[1])


def add_object(name, verts, faces, decimate=1.0, angle=38.0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([to_blender(v) for v in verts], [], faces)
    mesh.validate()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if decimate < 1.0:
        mod = obj.modifiers.new("Decimate", 'DECIMATE')
        mod.ratio = decimate
        dep = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dep))
        obj.modifiers.clear()
        obj.data = mesh
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(angle))
    return obj


def grid(name, nu, nv, point, keep=None, decimate=0.6, look=None):
    """Netz aus point(u, v). `look`: Punkt oder Funktion, zu der die Flächen zeigen sollen."""
    verts = [point(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
    faces = []
    for j in range(nv):
        for i in range(nu):
            a = j * (nu + 1) + i
            quad = [a, a + 1, a + nu + 2, a + nu + 1]
            mid = [sum(verts[k][c] for k in quad) / 4 for c in range(3)]
            if keep and not keep(mid):
                continue
            faces.append(quad)
    if look:
        q = faces[len(faces) // 2]
        a, b, c = (Vector(verts[k]) for k in q[:3])
        n = (b - a).cross(c - a)
        mid = (a + b + c) / 3
        if n.dot(Vector(look(mid)) - mid) < 0:
            faces = [f[::-1] for f in faces]
    return add_object(name, verts, faces, decimate)


def vault(name, half, spring, apex, z0, z1, amp, scale, step, cx=0.0, axis='z', keep=None, spikes=0):
    """Gewölbe (halbe Ellipse) von z0 bis z1, innen rau. axis 'x': läuft in x-Richtung."""
    rise = apex - spring
    arc = math.pi * math.sqrt((half ** 2 + rise ** 2) / 2)
    nu, nv = max(8, int(arc / step)), max(4, int(abs(z1 - z0) / step))

    def point(u, v):
        a = math.pi * u
        x, y = -half * math.cos(a), spring + rise * math.sin(a)
        z = z0 + (z1 - z0) * v
        nx, ny = math.cos(a) / half, -math.sin(a) / max(rise, .1)
        l = math.hypot(nx, ny)
        p = (cx + x, y, z)
        edge = min(1.0, math.sin(a) * 3.0 + 0.15)
        d = (rough(p, amp, scale) + amp * 0.1) * edge
        p = (cx + x + nx / l * d, y + ny / l * d, z)
        return p if axis == 'z' else (p[2], p[1], p[0])

    def look(m):
        return (cx, spring, m[2]) if axis == 'z' else (m[0], spring, cx)
    return grid(name, nu, nv, point, keep, look=look)


def hall_vault():
    nz, nu = 106, 74

    def point(u, v):
        z = HALL_N + 1 + (HALL_S - 7 - HALL_N - 1) * v
        a = math.pi * u
        half = half_at(-1 if u < 0.5 else 1, z) + 0.25
        rise = apex_at(z) - SPRING
        x, y = -half * math.cos(a), SPRING + rise * math.sin(a)
        nx, ny = math.cos(a) / half, -math.sin(a) / rise
        l = math.hypot(nx, ny)
        d = (rough((x, y, z), 2.8, 0.065) + 0.3) * min(1.0, math.sin(a) * 3.0 + 0.1)
        return (x + nx / l * d, y + ny / l * d, z)
    grid("Rock_HallVault", nu, nz, point, look=lambda m: (0, SPRING, m[2]))


def sheet(name, us, vs, point, keep=None, look=None):
    """Netz mit freien Schnittlinien (us, vs), damit Türen genau ausgespart werden."""
    verts = [point(u, v) for v in vs for u in us]
    faces, n = [], len(us)
    for j in range(len(vs) - 1):
        for i in range(n - 1):
            if keep and not keep((us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2):
                continue
            a = j * n + i
            faces.append([a, a + 1, a + n + 1, a + n])
    q = faces[len(faces) // 2]
    a, b, c = (Vector(verts[k]) for k in q[:3])
    if (b - a).cross(c - a).dot(Vector(look(a)) - a) < 0:
        faces = [f[::-1] for f in faces]
    return add_object(name, verts, faces)


def steps(a, b, step, cuts=()):
    n = max(1, round(abs(b - a) / step))
    vals = [a + (b - a) * i / n for i in range(n + 1)]
    vals = [v for v in vals if all(abs(v - c) > step * 0.3 for c in cuts)] + list(cuts)
    return sorted(set(vals))


def masonry():
    """Mauerwerk der Halle bis zum Gewölbe, leicht bucklig."""
    def wob(p):
        return 0.22 * noise.noise(Vector(p) * 0.23)
    ys = steps(-1, SPRING, 1.6, (6.0, 10.5))
    for sx in (-1, 1):
        def point(z, y, sx=sx):
            x = sx * half_at(sx, z)
            return (x + sx * abs(wob((x, y, z))), y, z)
        door = (lambda z, y: not (-213.5 < z < -210 and 6 < y < 10.5)) if sx < 0 else None
        sheet("Wall_Side%d" % (sx + 1), steps(HALL_S - 0.2, HALL_N, 1.2, (-213.5, -210.0) if sx < 0 else ()), ys, point, door,
              look=lambda m: (0, m[1], m[2]))
        sheet("Wall_EndN%d" % (sx + 1), steps(18.4, 49, 1.5) if sx > 0 else steps(-49, -18.4, 1.5), ys,
              lambda x, y: (x, y, end_n(x) + abs(wob((x, y, 0)))), look=lambda m: (m[0], m[1], -150))
    sheet("Wall_EndS", steps(-49, 48.3, 1.5, (-4.8, 4.8)), ys, lambda x, y: (x, y, end_s(x) - abs(wob((x, y, 9))) * (abs(x) > 6)),
          lambda x, y: abs(x) > 4.8, look=lambda m: (m[0], m[1], -150))


def end_wall(name, base, direction, keep=None, flat=None):
    """Felsige Stirnwand über dem Mauerwerk, im Bogen des Gewölbes."""
    def point(u, v):
        x = -BIG_X + 2 * BIG_X * u
        y = SPRING - 0.6 + (APEX + 5 - SPRING) * v
        z = base(x)
        d = max(0.0, rough((x, y, z), 2.2, 0.09) + 0.9) * min(1.0, v * 6 + 0.15)
        if flat and flat(x, y):
            d = 0.0
        return (x, y, z + direction * d)
    grid(name, 64, 24, point, keep, look=lambda m: (m[0], m[1], -150))


def face(name, z, direction, y0, y1):
    """Grubenwand quer zur Halle; oben schließt sie glatt an die Kante an."""
    x0, x1 = -half_at(-1, z) - 3, half_at(1, z) + 3

    def point(u, v):
        x, y = x0 + (x1 - x0) * u, y0 + (y1 - y0) * v
        d = max(0.0, rough((x, y, z), 1.8, 0.13) + 0.9) * min(1.0, (1 - v) * 5)
        return (x, y, z + direction * (d + 0.02))
    grid(name, 80, 14, point, look=lambda m: (m[0], m[1], z + direction * 50))


def side(name, sx, y0, y1, z0, z1):
    def point(u, v):
        z, y = z0 + (z1 - z0) * u, y0 + (y1 - y0) * v
        x = sx * half_at(sx, z)
        d = max(0.0, rough((x, y, z), 1.8, 0.13) + 0.8) * min(1.0, (1 - v) * 4)
        return (x - sx * (d - 0.3 * v), y, z)
    grid(name, 48, 16, point, look=lambda m: (0, m[1], m[2]))


def spire(name, cx, cz, hx, hz, top, bottom=-14.0, flare=1.5, wild=0.9):
    """Felssäule mit ebener Kante oben (hx, hz halbe Maße), nach unten breiter und rau."""
    nu, nv = 36, 14
    verts = []
    for j in range(nv + 1):
        t = j / nv
        y = top + (bottom - top) * t
        for i in range(nu):
            a = 2 * math.pi * i / nu
            c, s = math.cos(a), math.sin(a)
            # abgerundetes Rechteck
            r = 1.0 / max(abs(c) / hx, abs(s) / hz)
            r = min(r, math.hypot(hx, hz) * 0.93)
            p = (cx + c * r, y, cz + s * r)
            d = (max(-0.1, rough(p, wild, 0.25 / wild)) + flare * t) * min(1.0, t * 6)
            verts.append((p[0] + c * d, y, p[2] + s * d))
    faces = []
    for j in range(nv):
        for i in range(nu):
            a, b = j * nu + i, j * nu + (i + 1) % nu
            faces.append([a, b, b + nu, a + nu])
    verts.append((cx, top, cz))
    faces += [[len(verts) - 1, (i + 1) % nu, i] for i in range(nu)]
    obj = add_object(name, verts, faces, 0.8)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


class Blocks:
    """Sammelt behauene Quader mit gebrochenen Kanten in einem Netz."""

    def __init__(self, name):
        self.name, self.bm = name, bmesh.new()

    def add(self, center, size, basis=None, jitter=0.05):
        s = [max(0.1, v * (1 - rnd.random() * 0.06)) for v in size]
        rot = basis or Matrix.Identity(3)
        wob = Matrix.Rotation(rnd.uniform(-1, 1) * jitter * 0.35, 3, rnd.choice('XYZ'))
        m = (rot @ wob).to_4x4()
        m.translation = Vector(center) + Vector([rnd.uniform(-1, 1) * jitter for _ in range(3)])
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m @ Matrix.Diagonal((*s, 1.0)))
        edges = list({e for v in res['verts'] for e in v.link_edges})
        new = bmesh.ops.bevel(self.bm, geom=edges, offset=min(s) * 0.09, segments=1, affect='EDGES')
        for v in {v for f in new['faces'] for v in f.verts}:
            v.co += Vector([rnd.uniform(-1, 1) * 0.03 for _ in range(3)])

    def done(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
        verts = [tuple(v.co) for v in self.bm.verts]
        self.bm.verts.index_update()
        faces = [[v.index for v in f.verts] for f in self.bm.faces]
        self.bm.free()
        add_object(self.name, verts, faces, angle=25)


def arch(name, half, spring, apex, z, foot, thick, width, pier, count):
    """Pfeiler links und rechts aus Quadern, dazwischen ein Bogen aus Keilsteinen."""
    b = Blocks(name)
    if pier > 0:
        for sx in (-1, 1):
            y, row = foot, 0
            while y < spring - 0.05:
                h = min(rnd.uniform(1.0, 1.35), spring - y)
                grow = 0.45 if row == 0 or y + h > spring - 0.6 else 0.0
                deep = pier + grow
                x = sx * (half + thick / 2 + 0.9 - deep / 2)
                if row % 2:
                    b.add((x, y + h / 2, z), (deep, h, width + grow))
                else:
                    for dz in (-0.25, 0.25):
                        b.add((x, y + h / 2, z + dz * (width + grow)), (deep, h, (width + grow) / 2))
                y += h
                row += 1
    rise = apex - spring
    pts = [(-half * math.cos(math.pi * i / 400), spring + rise * math.sin(math.pi * i / 400)) for i in range(401)]
    length = [0.0]
    for p, q in zip(pts, pts[1:]):
        length.append(length[-1] + math.hypot(q[0] - p[0], q[1] - p[1]))
    seg = length[-1] / count
    for k in range(count):
        s = (k + 0.5) * seg
        i = min(399, next(n for n, v in enumerate(length) if v >= s))
        p, q = pts[max(0, i - 1)], pts[i]
        ang = math.atan2(q[1] - p[1], q[0] - p[0])
        key = 1.25 if k == count // 2 else 1.0
        b.add((p[0], p[1], z), (seg * 1.0, thick * key, width * key * rnd.uniform(0.94, 1.04)),
              Matrix.Rotation(ang, 3, 'Z'), 0.04)
    b.done()


def ledge(name, sx, z0, z1, y, height, depth, skip=()):
    """Gesims oder Sockel aus Quadern, folgt der krummen Seitenwand."""
    b = Blocks(name)
    z = z0
    while z > z1 + 0.6:
        l = min(rnd.uniform(1.8, 3.4), z - z1)
        zc = z - l / 2
        if not any(lo < zc < hi for lo, hi in skip):
            d = depth * rnd.uniform(0.85, 1.15)
            slope = sx * (half_at(sx, zc + 0.5) - half_at(sx, zc - 0.5))
            b.add((sx * (half_at(sx, zc) - d / 2 + 0.05), y + height / 2, zc),
                  (d, height * rnd.uniform(0.92, 1.05), l * math.hypot(1, slope) * 1.02), Matrix.Rotation(math.atan(slope), 3, 'Y'))
        z -= l
    b.done()


def rocks(name, spots):
    """Geröll: verbeulte Kugeln, unten im Boden versenkt."""
    bm = bmesh.new()
    for x, y, z, r in spots:
        res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        off = Vector((rnd.uniform(-50, 50), rnd.uniform(-50, 50), rnd.uniform(-50, 50)))
        sc = Vector((r * rnd.uniform(0.8, 1.3), r * rnd.uniform(0.6, 0.9), r * rnd.uniform(0.8, 1.3)))
        for v in res['verts']:
            k = 1.0 + 0.45 * noise.noise(v.co * 1.3 + off) + 0.15 * noise.noise(v.co * 3.0 + off)
            v.co = Vector((x, y + sc.y * 0.35, z)) + Vector((v.co.x * sc.x, v.co.y * sc.y, v.co.z * sc.z)) * k
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    verts = [tuple(v.co) for v in bm.verts]
    faces = [[v.index for v in f.verts] for f in bm.faces]
    bm.free()
    add_object(name, verts, faces, 0.7, 30)


def stalactites(name, spots):
    verts, faces = [], []
    for x, y, z, r, h in spots:
        base, n, rows = len(verts), 9, 6
        for j in range(rows + 1):
            t = j / rows
            rad = r * (1 - t) ** 1.4 + 0.03
            for i in range(n):
                a = 2 * math.pi * i / n
                k = 1 + 0.35 * noise.noise(Vector((x + math.cos(a), y - t * 5, z + math.sin(a))) * 0.9)
                verts.append((x + math.cos(a) * rad * k + 0.12 * h * t * t * 0.3, y - h * t, z + math.sin(a) * rad * k))
        for j in range(rows):
            for i in range(n):
                a, b = base + j * n + i, base + j * n + (i + 1) % n
                faces.append([a, a + n, b + n, b])
    obj = add_object(name, verts, faces, 1.0, 50)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def build():
    # --- große Halle ---
    hall_vault()
    masonry()
    end_wall("Rock_HallEndN", end_n, -1)
    tower = lambda x, y: abs(x) < 6.5 and y < 28
    end_wall("Rock_HallEndS", end_s, 1, keep=lambda m: not (abs(m[0]) < 4.4 and m[1] < 25.5), flat=tower)
    for i, (z, foot) in enumerate(ARCHES):
        arch("Block_Arch%d" % i, BIG_X - 2.0, SPRING, APEX - 6.0, z, foot, 2.2, 3.0, 3.0, 44)
    skip = [(z - 1.8, z + 1.8) for z, _ in ARCHES]
    for sx in (-1, 1):
        ledge("Block_Ledge%d" % (sx + 1), sx, HALL_N - 4, HALL_S + 5, SPRING - 0.7, 1.2, 1.1, skip)
        base = skip + ([(-214.5, -209.0)] if sx < 0 else [(-240, -201.5)])
        ledge("Block_PlinthHub%d" % (sx + 1), sx, PIT_S, HALL_S + 5, UP, 0.9, 0.5, base)
        ledge("Block_PlinthSand%d" % (sx + 1), sx, HALL_N - 4, -102, 0, 1.1, 0.6, skip)
    spots = []
    for _ in range(60):
        a, z = rnd.uniform(0.35, math.pi - 0.35), rnd.uniform(-58, -226)
        if any(abs(z - az) < 3.0 for az, _f in ARCHES):
            continue
        x, y = -BIG_X * math.cos(a), SPRING + (apex_at(z) - SPRING) * math.sin(a)
        for _k in range(rnd.randint(1, 4)):
            r = rnd.uniform(0.3, 1.1)
            spots.append((x + rnd.uniform(-2.5, 2.5), y + 0.8, z + rnd.uniform(-2, 2), r, r * rnd.uniform(3.5, 6.5) + 1.5))
    stalactites("Rock_Stalactites", spots)
    # --- Glutgrube ---
    face("Rock_PitN", PIT_N, -1, -14, UP - 0.05)
    face("Rock_PitS", PIT_S, 1, -14, UP - 0.05)
    side("Rock_PitW", -1, -14, UP + 3, PIT_N, PIT_S)
    side("Rock_PitE", 1, -14, UP + 3, PIT_N, PIT_S)
    for i, (za, zb) in enumerate([(-116.5, -120.5), (-128.5, -132.5)]):
        spire("Rock_Island%d" % i, 0, (za + zb) / 2, 2.15, 2.15, UP - 0.02)
    spire("Rock_Landing", 0, -142.75, 4.1, 2.35, UP - 0.02)
    for i, (x, z, r, top) in enumerate([(-15, -114, 2.2, -3), (-30, -121, 3.4, 1.5), (-20, -137, 2.4, -4), (-38, -146, 3.0, 0),
                                        (-12, -152, 1.8, -5), (14, -119, 2.0, -4.5), (27, -128, 3.6, 2.5), (18, -145, 2.4, -2),
                                        (38, -115, 2.6, -1), (36, -149, 3.0, 0.5)]):
        spire("Rock_Spire%d" % i, x, z, r, r * rnd.uniform(0.7, 1.2), top, flare=2.2)
    # Felsnasen ragen in die Halle und nehmen ihr die gerade Kante (Godot baut auch die Kollision)
    for i, (x, z, r, foot) in enumerate([(-47, -57, 7.0, -1), (47, -56, 5.0, -1), (-49.5, -104.5, 5.5, 0), (50.5, -80, 5.5, -1),
                                         (49.5, -162.5, 4.8, 5), (-48.5, -199.5, 4.6, 5), (48.8, -200.8, 4.6, 5), (-46, -232, 6.5, 5)]):
        spire("Solid_Outcrop%d" % i, x, z, r * rnd.uniform(0.75, 0.9), r * rnd.uniform(0.75, 0.9), 26, foot, flare=1.2, wild=1.7)
    # --- Eingangshalle, Stollen, Gang zum Pass, Sackgasse, Brunnenraum ---
    vault("Rock_EntryVault", 18.1, 12.0, 19.6, -12, -52, 1.0, 0.13, 1.0)
    for i, z in enumerate((-19.5, -28.4, -39.5)):
        arch("Block_EntryArch%d" % i, 16.4, 12.0, 18.4, z, 0, 1.2, 1.7, 0, 26)
    vault("Rock_StollenVault", 3.05, 3.6, 5.9, 2, -12, 0.35, 0.4, 0.45)
    for i, z in enumerate((-2.5, -8.5)):
        arch("Block_StollenArch%d" % i, 2.75, 3.4, 5.4, z, 0, 0.5, 0.7, 0.45, 11)
    vault("Rock_PassVault", 2.55, 21.0, 23.4, -232.6, -248, 0.35, 0.4, 0.45)
    vault("Rock_DeadEndVault", 1.8, 8.6, 10.4, -67, -49, 0.3, 0.45, 0.4, cx=-211.75, axis='x')
    hole = lambda m: not (-14.4 < m[0] < -10.6 and -30.4 < m[2] < -26.6)
    vault("Rock_WellVault", 8.1, -12.5, -8.05, -19, -35, 0.7, 0.2, 0.7, cx=-13.0, keep=hole)
    # --- Geröll an den Wandfüßen ---
    spots = []
    def pile(x, y, z, n, spread, big):
        for _ in range(n):
            spots.append((x + rnd.uniform(-spread, spread), y, z + rnd.uniform(-spread, spread), rnd.uniform(0.15, 1.0) ** 2 * big + 0.12))
    for x, z in [(-46.5, -166), (-48.5, -205), (-52.5, -221), (-41, -227), (-27, -235), (-14, -234), (46.5, -166), (46.5, -195.5), (-46, -196)]:
        pile(x, UP, z, 11, 1.3, 0.95)
    for x, z in [(-44, -59), (44, -59), (-22, -54), (22, -54), (-53, -68), (50, -70), (-50, -93), (54, -95)]:
        pile(x, 0, z, 10, 1.4, 1.1)
    for x, z in [(-17, -13), (17, -13.2), (17, -51), (-17, -50.8), (17, -36)]:
        pile(x, 0, z, 9, 0.7, 0.6)
    pile(-19.8, -17, -33.8, 8, 0.8, 0.6)
    pile(-6.2, -17, -20.2, 7, 0.7, 0.5)
    for x, z in [(-22, -161.3), (24, -161.3), (-36, -161.2), (12, -161.2)]:
        pile(x, UP, z, 6, 0.7, 0.45)
    rocks("Rock_Rubble", spots)


bpy.ops.wm.read_factory_settings(use_empty=True)
build()
target = sys.argv[sys.argv.index("--") + 1]
tris = sum(len(p.vertices) - 2 for o in bpy.data.objects for p in o.data.polygons)
print("Objekte", len(bpy.data.objects), "Dreiecke", tris)
bpy.ops.export_scene.gltf(filepath=target, export_format='GLB', export_materials='NONE', export_texcoords=False,
                          export_normals=True, export_apply=True)
