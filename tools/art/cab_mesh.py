import bpy, math, os, sys, bmesh
from mathutils import Vector

home, out = sys.argv[sys.argv.index("--") + 1 :]
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
bpy.context.scene.render.engine = "BLENDER_EEVEE_NEXT"


def bc(p):
    return Vector((p[0], -p[2], p[1]))


def material(name, color, rough=0.8, metal=0.0, tex=None, emission=0.0, unlit=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    p = nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    p.inputs["Emission Color"].default_value = (*color, 1)
    p.inputs["Emission Strength"].default_value = emission
    if tex:
        t = nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(
            os.path.join(home, tex + ".png"), check_existing=True
        )
        m.node_tree.links.new(t.outputs["Color"], p.inputs["Base Color"])
        if emission:
            m.node_tree.links.new(t.outputs["Color"], p.inputs["Emission Color"])
        if unlit:
            shader = nodes.new("ShaderNodeEmission")
            m.node_tree.links.new(t.outputs["Color"], shader.inputs["Color"])
            m.node_tree.links.new(
                shader.outputs[0], nodes.get("Material Output").inputs[0]
            )
    return m


dash = material(
    "Molded dash leather", (0.1, 0.08, 0.06), 0.87, tex="dash", emission=0.16
)
roof = material(
    "Worn cloth liner", (0.1, 0.08, 0.06), 0.99, tex="headliner", emission=0.095
)
vinyl = material("Door vinyl", (0.1, 0.08, 0.06), 0.79, tex="vinyl", emission=0.13)
cloth = material(
    "Oxide seat fabric", (0.1, 0.08, 0.06), 0.96, tex="cloth", emission=0.105
)
rubber = material("Matte rubber", (0.1, 0.08, 0.06), 0.98, tex="rubber", emission=0.17)
paint = material(
    "Factory blue-gray steel",
    (0.1, 0.08, 0.06),
    0.73,
    0.12,
    tex="paint",
    emission=0.095,
)
wood = material("Laminated walnut", (0.1, 0.08, 0.06), 0.67, tex="wood", emission=0.13)
black = material("Coal plastic", (0.018, 0.017, 0.015), 0.81, emission=0.13)
gap = material("Deep instrument recess", (0.005, 0.006, 0.008), 0.97, emission=0.35)
chrome = material("Brushed aged metal", (0.23, 0.20, 0.16), 0.46, 0.40, emission=0.13)
accent = material("Cream sewn stitching", (0.29, 0.17, 0.086), 0.95, emission=0.13)
copper = material("Red oxide hardware", (0.24, 0.037, 0.018), 0.74, emission=0.27)
needle = material("Needle lantern enamel", (0.85, 0.11, 0.032), 0.48, emission=0.5)
lens = material("Dull mirror glass", (0.045, 0.075, 0.10), 0.32, 0.12, emission=0.15)
speed = material(
    "Nighttime speed dial", (0.10, 0.08, 0.04), 0.9, tex="speed", unlit=True
)
rpm = material(
    "Nighttime tachometer dial", (0.10, 0.08, 0.04), 0.9, tex="rpm", unlit=True
)
fuel = material("Nighttime fuel dial", (0.10, 0.08, 0.04), 0.9, tex="fuel", unlit=True)
plate = material(
    "Dashboard switch labels",
    (0.10, 0.08, 0.04),
    0.89,
    tex="switch_panel",
    emission=0.65,
)
badge = material(
    "Fleet badge letterpress", (0.10, 0.08, 0.04), 0.8, tex="badge", emission=0.35
)
paper = material(
    "Embossed road permit", (0.10, 0.08, 0.04), 0.96, tex="permit", emission=0.30
)
red = material("Rear indicator reflectors", (0.24, 0.035, 0.018), 0.72, emission=0.7)
linen = material("Dusty canvas straps", (0.12, 0.095, 0.061), 0.97, emission=0.13)


def active(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def world_uv(o, mul=1.8):
    uv = o.data.uv_layers.new(name="Cab metres")
    for p in o.data.polygons:
        axis = max(range(3), key=lambda a: abs(p.normal[a]))
        sign = -1 if p.normal[axis] < 0 else 1
        for ix in p.loop_indices:
            co = o.data.vertices[o.data.loops[ix].vertex_index].co
            u, v = (
                (co[1] * sign, co[2])
                if axis == 0
                else ((co[0] * sign, co[2]) if axis == 1 else (co[0], co[1] * sign))
            )
            uv.data[ix].uv = (u * mul, v * mul)


def attach(o, parent):
    if parent:
        w = o.matrix_world.copy()
        o.parent = parent
        o.matrix_world = w


def mesh(name, vs, faces, m, bevel=0, parent=None, uv=None, smooth=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata([bc(v) for v in vs], [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    if bevel:
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        me.update()
    o.data.materials.append(m)
    if uv:
        layer = me.uv_layers.new(name="UVMap")
        for p in me.polygons:
            for ix in p.loop_indices:
                layer.data[ix].uv = uv[me.loops[ix].vertex_index]
    else:
        world_uv(o)
    if bevel:
        active(o)
        b = o.modifiers.new("Worn rounded edges", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.affect = "EDGES"
        b.use_clamp_overlap = True
        bpy.ops.object.modifier_apply(modifier=b.name)
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    attach(o, parent)
    return o


def box(name, c, s, m, b=0.012, p=None):
    x, y, z = c
    a, e, f = (q / 2 for q in s)
    vs = [
        (x + i * a, y + j * e, z + k * f)
        for i, j, k in (
            (-1, -1, -1),
            (1, -1, -1),
            (1, 1, -1),
            (-1, 1, -1),
            (-1, -1, 1),
            (1, -1, 1),
            (1, 1, 1),
            (-1, 1, 1),
        )
    ]
    return mesh(
        name,
        vs,
        [
            (0, 1, 2, 3),
            (4, 7, 6, 5),
            (0, 4, 5, 1),
            (1, 5, 6, 2),
            (2, 6, 7, 3),
            (3, 7, 4, 0),
        ],
        m,
        b,
        p,
    )


def loaf(name, x1, x2, profile, m, b=0.02, p=None):
    n = len(profile)
    vs = [(x, y, z) for x in (x1, x2) for y, z in profile]
    faces = [tuple(range(n)), tuple(range(n, 2 * n))]
    for a in range(n):
        c = (a + 1) % n
        faces.append((a, c, n + c, n + a))
    return mesh(name, vs, faces, m, b, p)


def slab(name, x1, x2, y1, y2, z, m, p=None):
    return mesh(
        name,
        [(x1, y1, z), (x2, y1, z), (x2, y2, z), (x1, y2, z)],
        [(0, 1, 2, 3)],
        m,
        0,
        p,
        [(0, 0), (1, 0), (1, 1), (0, 1)],
    )


def segment(name, a, b, around, depth, m, bevel=0.015, p=None):
    # A true rectangular extrusion whose long axis follows the cabin frame.
    a, b = Vector(a), Vector(b)
    by = (b - a).normalized()
    ax = by.cross(Vector((0, 0, 1)))
    if ax.length < 0.01:
        ax = by.cross(Vector((0, 1, 0)))
    ax = ax.normalized() * around * 0.5
    ny = ax.cross(by).normalized() * depth * 0.5
    verts = [
        tuple(q + i * ax + j * ny)
        for q in (a, b)
        for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))
    ]
    return mesh(
        name,
        verts,
        [
            (0, 1, 2, 3),
            (4, 7, 6, 5),
            (0, 4, 5, 1),
            (1, 5, 6, 2),
            (2, 6, 7, 3),
            (3, 7, 4, 0),
        ],
        m,
        bevel,
        p,
    )


def pivot(name, loc):
    o = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(o)
    o.location = bc(loc)
    bpy.context.view_layer.update()
    return o


def pipe(name, path, r, m, p=None, n=10, radii=None):
    verts = []
    faces = []
    for i, point in enumerate(path):
        point = Vector(point)
        e = Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])
        e = e.normalized()
        h = e.cross(Vector((0, 0, 1)))
        if h.length < 0.01:
            h = e.cross(Vector((0, 1, 0)))
        h = h.normalized()
        k = e.cross(h).normalized()
        radius = r * (radii[i] if radii else 1.0)
        for j in range(n):
            theta = 2 * math.pi * j / n
            verts.append(
                tuple(point + radius * (h * math.cos(theta) + k * math.sin(theta)))
            )
    faces.extend(
        (i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j)
        for i in range(len(path) - 1)
        for j in range(n)
    )
    faces.extend(
        [tuple(reversed(range(n))), tuple(range((len(path) - 1) * n, len(path) * n))]
    )
    o = mesh(name, verts, faces, m, 0, p, smooth=True)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    return o


def rim(name, center, r, t, m, p=None, n=60):
    x, y, z = center
    path = [
        (x + r * math.cos(i * math.tau / n), y + r * math.sin(i * math.tau / n), z)
        for i in range(n + 1)
    ]
    return pipe(name, path, t, m, p, n=8)


def circle(name, center, r, m, p=None, n=32):
    x, y, z = center
    vs = [
        (x + r * math.cos(i * math.tau / n), y + r * math.sin(i * math.tau / n), z)
        for i in range(n)
    ]
    uv = [
        (0.5 + 0.5 * math.cos(i * math.tau / n), 0.5 + 0.5 * math.sin(i * math.tau / n))
        for i in range(n)
    ]
    return mesh(name, vs, [tuple(range(n))], m, 0, p, uv)


def cylinder(name, a, b, r, m, p=None, n=10):
    return pipe(name, [a, b], r, m, p, n=n)


# Heavy truck cab proportions, measured in metres in Godot's frame.
box("Stamped interior floor", (0, 0.94, -0.02), (2.40, 0.12, 2.70), rubber, 0.055)
box(
    "Underbody transmission tunnel", (0.25, 1.09, 0.21), (0.49, 0.23, 1.51), vinyl, 0.07
)
box("Firewall", (0, 1.27, -1.50), (2.38, 0.75, 0.18), paint, 0.06)
box("Cab rear wall", (0, 1.78, 1.30), (2.43, 1.70, 0.12), roof, 0.055)
box("Insulated molded roof", (0, 2.715, 0.08), (2.39, 0.125, 2.55), roof, 0.075)
box("Roof exterior seam", (0, 2.79, 0.09), (2.48, 0.070, 2.60), paint, 0.03)
box("Frontal crown steel", (0, 2.662, -1.084), (2.27, 0.145, 0.22), paint, 0.042)
box("Frontal crown inner liner", (0, 2.605, -1.005), (2.12, 0.105, 0.15), roof, 0.039)
box("Defroster bench", (0, 1.680, -1.531), (2.36, 0.105, 0.26), paint, 0.039)
# Crowned long nose, dark in the headlamp spill.
loaf(
    "Nose side sections",
    -0.92,
    0.92,
    [(0.57, -1.6), (0.61, -2.90), (1.12, -2.79), (1.33, -1.72)],
    paint,
    0.052,
)
loaf(
    "Pressed hood center",
    -0.61,
    0.61,
    [(1.13, -2.81), (1.168, -2.75), (1.39, -1.71), (1.31, -1.665)],
    paint,
    0.025,
)
for s in (-1, 1):
    segment(
        "Windshield A pillar outer",
        (1.174 * s, 1.65, -1.52),
        (1.065 * s, 2.655, -1.066),
        0.144,
        0.142,
        paint,
        0.039,
    )
    segment(
        "Windshield A pillar liner",
        (1.133 * s, 1.668, -1.468),
        (1.026 * s, 2.615, -1.014),
        0.095,
        0.073,
        roof,
        0.027,
    )
    segment(
        "Windshield gasket pillar",
        (1.104 * s, 1.69, -1.525),
        (1.003 * s, 2.59, -1.070),
        0.024,
        0.023,
        rubber,
        0.008,
    )
    segment(
        "Door B pillar",
        (1.174 * s, 1.17, 1.22),
        (1.173 * s, 2.672, 1.18),
        0.168,
        0.150,
        paint,
        0.033,
    )
    segment(
        "Sidelight top gasket",
        (1.10 * s, 2.60, -1.059),
        (1.18 * s, 2.60, 1.185),
        0.070,
        0.063,
        rubber,
        0.014,
    )
    segment(
        "Sidelight front trim",
        (1.165 * s, 1.70, -1.52),
        (1.08 * s, 2.64, -1.067),
        0.105,
        0.074,
        black,
        0.016,
    )

# Static dash surfaces are sectioned rather than a painted screen.
loaf(
    "Dashboard upper padded molding",
    -1.155,
    1.155,
    [
        (1.52, -1.58),
        (1.658, -1.60),
        (1.713, -1.43),
        (1.712, -0.972),
        (1.670, -0.833),
        (1.566, -0.795),
    ],
    dash,
    0.039,
)
loaf(
    "Dashboard underlying bulkhead",
    -1.142,
    1.142,
    [
        (1.205, -1.45),
        (1.512, -1.47),
        (1.599, -0.88),
        (1.586, -0.719),
        (1.370, -0.714),
        (1.311, -0.852),
    ],
    paint,
    0.041,
)
loaf(
    "Instrument cluster bump",
    -0.925,
    -0.102,
    [
        (1.531, -1.095),
        (1.721, -1.103),
        (1.758, -0.987),
        (1.749, -0.741),
        (1.698, -0.648),
        (1.450, -0.651),
        (1.401, -0.799),
    ],
    dash,
    0.044,
)
box(
    "Instrument binnacle frame",
    (-0.532, 1.571, -0.647),
    (0.748, 0.27, 0.050),
    black,
    0.035,
)
box(
    "Instrument metal inset",
    (-0.532, 1.571, -0.614),
    (0.714, 0.225, 0.027),
    wood,
    0.015,
)
for x in (-0.871, -0.194):
    for y in (1.478, 1.67):
        cylinder("Cluster rivet", (x, y, -0.60), (x, y, -0.584), 0.007, chrome, n=7)
wheels = []
for name, x, y, r, m in [
    ("Speed", -0.667, 1.572, 0.095, speed),
    ("Rpm", -0.430, 1.572, 0.095, rpm),
    ("Fuel", -0.267, 1.581, 0.056, fuel),
]:
    cylinder(name + " inset", (x, y, -0.611), (x, y, -0.587), r + 0.011, gap, n=28)
    rim(name + " metal bezel", (x, y, -0.589), r + 0.001, 0.0036, chrome, n=36)
    circle(name + " luminescent face", (x, y, -0.582), r, m, n=36)
    pa = (x, y, -0.570)
    q = pivot(name + "Needle", pa)
    v = [
        (x - 0.014, y - 0.002, -0.566),
        (x + 0.042 if name == "Fuel" else x + 0.075, y, -0.566),
        (x - 0.014, y + 0.004, -0.566),
    ]
    mesh(name + " needle enamel", v, [(0, 1, 2)], needle, parent=q)
    cylinder(
        name + " needle cap",
        (x, y, -0.574),
        (x, y, -0.561),
        0.009 if name == "Fuel" else 0.012,
        black,
        n=10,
        p=q,
    )

# Steering bends from the machined column into the physical wheel and spokes.
wheel_loc = (-0.53, 1.585, -0.268)
column_a = (-0.53, 1.478, -0.695)
cylinder("Steering column core", column_a, wheel_loc, 0.057, black, n=12)
cylinder(
    "Column trim boot",
    (-0.53, 1.493, -0.653),
    (-0.53, 1.57, -0.367),
    0.078,
    rubber,
    n=12,
)
cylinder(
    "Signal stalk", (-0.567, 1.565, -0.440), (-0.758, 1.602, -0.357), 0.011, chrome, n=8
)
segment(
    "Signal stalk cap",
    (-0.736, 1.597, -0.369),
    (-0.797, 1.607, -0.348),
    0.028,
    0.024,
    black,
    0.005,
)
cylinder(
    "Column shift stalk",
    (-0.494, 1.555, -0.456),
    (-0.324, 1.597, -0.372),
    0.012,
    chrome,
    n=8,
)
segment(
    "Column shift handle",
    (-0.333, 1.592, -0.378),
    (-0.275, 1.612, -0.356),
    0.033,
    0.028,
    black,
    0.008,
)
q = pivot("WheelPivot", wheel_loc)
x, y, z = wheel_loc
rim("Steering worn outer wrap", wheel_loc, 0.244, 0.026, rubber, q, n=56)
for r0, z0 in [(0.229, z + 0.006), (0.254, z + 0.002)]:
    rim("Sewn leather edge", (x, y, z0), r0, 0.0028, accent, q, n=52)
for angle in map(math.radians, [163, 197, 343, 17, 253, 286]):
    r = 0.244
    x0 = x + r * math.cos(angle)
    y0 = y + r * math.sin(angle)
    pipe(
        "Segment joint",
        [(x0, y0, z + 0.023), (x0, y0, z + 0.028)],
        0.009,
        vinyl,
        q,
        n=8,
    )
for dx, dy in [(-0.222, 0.028), (0.223, 0.028), (0, -0.223)]:
    segment(
        "Forged wheel spoke",
        (x, y, z + 0.003),
        (x + dx, y + dy, z),
        0.061,
        0.036,
        chrome,
        0.008,
        q,
    )
    segment(
        "Spoke insert",
        (x + dx * 0.34, y + dy * 0.34, z + 0.023),
        (x + dx * 0.91, y + dy * 0.91, z + 0.021),
        0.025,
        0.012,
        black,
        0.004,
        q,
    )
box("Fatigue molded horn pad", (x, y, z + 0.027), (0.189, 0.088, 0.047), dash, 0.024, q)
slab(
    "Wheel horn badge", x - 0.060, x + 0.060, y - 0.021, y + 0.026, z + 0.054, badge, q
)

# Glovebox and factory radios, fasteners, passenger paperwork.
box("Console cast frame", (0.365, 1.536, -0.715), (0.762, 0.267, 0.110), dash, 0.028)
box("Console wood finish", (0.367, 1.536, -0.654), (0.704, 0.239, 0.030), wood, 0.013)
box("CB radio unit", (0.373, 1.606, -0.628), (0.625, 0.109, 0.051), black, 0.012)
box("CB display surround", (0.378, 1.614, -0.598), (0.287, 0.058, 0.017), gap, 0.006)
for j in range(12):
    box(
        "Radio speaker slot",
        (0.133 + j * 0.011, 1.604, -0.600),
        (0.004, 0.037, 0.009),
        chrome,
        0.0008,
    )
for x0 in (0.574, 0.625):
    cylinder(
        "Textured radio gain",
        (x0, 1.605, -0.603),
        (x0, 1.605, -0.569),
        0.022,
        rubber,
        n=16,
    )
    cylinder(
        "Radio knob cap", (x0, 1.605, -0.566), (x0, 1.605, -0.562), 0.013, chrome, n=14
    )
for i in range(7):
    box(
        "Channel paddle",
        (0.279 + i * 0.035, 1.561, -0.597),
        (0.025, 0.013, 0.012),
        chrome,
        0.003,
    )
box(
    "Switch mounting steel", (0.315, 1.473, -0.613), (0.641, 0.085, 0.050), black, 0.010
)
slab("Original switch graphics", 0.011, 0.619, 1.426, 1.516, -0.584, plate)
for x0 in (0.101, 0.311, 0.512):
    cylinder(
        "Switch surround", (x0, 1.455, -0.589), (x0, 1.455, -0.571), 0.020, chrome, n=11
    )
    cylinder(
        "Black Bakelite switch",
        (x0, 1.455, -0.571),
        (x0, 1.455, -0.538),
        0.013,
        black,
        n=9,
    )
    box("Switch grippad", (x0, 1.464, -0.538), (0.012, 0.020, 0.011), rubber, 0.004)
cylinder(
    "Ignition key shank",
    (0.101, 1.455, -0.537),
    (0.101, 1.455, -0.488),
    0.006,
    chrome,
    n=7,
)
box("Ignition key tab", (0.101, 1.455, -0.483), (0.039, 0.024, 0.012), black, 0.005)
rim("Ignition key ring", (0.105, 1.443, -0.464), 0.021, 0.0024, chrome, n=16)
box("CB shoulder mic", (0.698, 1.435, -0.470), (0.070, 0.118, 0.051), rubber, 0.011)
for i in range(7):
    box(
        "Mic channel",
        (0.698, 1.416 + i * 0.008, -0.443),
        (0.049, 0.0025, 0.0025),
        chrome,
        0.0005,
    )
pipe(
    "CB coiled cable",
    [
        (
            0.713 + 0.012 * math.sin(t * 0.9),
            1.377 - 0.19 * t / 32,
            -0.470 + 0.018 * math.cos(t * 0.9),
        )
        for t in range(33)
    ],
    0.005,
    rubber,
    n=5,
)
box("Glovebox metal panel", (0.924, 1.521, -0.748), (0.415, 0.19, 0.033), vinyl, 0.022)
box(
    "Glovebox finger latch",
    (0.931, 1.541, -0.729),
    (0.098, 0.033, 0.018),
    chrome,
    0.008,
)
slab("Fleet unit badge", 0.826, 1.014, 1.443, 1.487, -0.726, badge)
box("Center cubby", (0.782, 1.273, -0.662), (0.391, 0.086, 0.068), black, 0.009)
box("Cup holder mount", (0.646, 1.203, -0.417), (0.33, 0.078, 0.34), dash, 0.028)
cylinder(
    "Cup holder inset", (0.650, 1.242, -0.406), (0.650, 1.246, -0.406), 0.069, gap, n=20
)
cylinder(
    "Travel mug", (0.65, 1.245, -0.406), (0.65, 1.408, -0.406), 0.047, copper, n=20
)
cylinder("Mug lid", (0.65, 1.402, -0.406), (0.65, 1.427, -0.406), 0.052, black, n=20)
for c in [(-1.063, 1.602, -0.755), (0.999, 1.632, -0.820)]:
    box("Louvered face plate", c, (0.15, 0.071, 0.025), black, 0.007)
    for i in range(5):
        box(
            "Air vent vane",
            (c[0], c[1] - 0.022 + i * 0.011, c[2] + 0.016),
            (0.111, 0.005, 0.012),
            chrome,
            0.0013,
        )
for i in range(34):
    x0 = -1.08 + i * 0.064
    box("Defroster grille", (x0, 1.719, -1.398), (0.03, 0.008, 0.115), black, 0.002)

# Side doors, window frames, outside mirrors and usable passenger profile.
for s in (-1, 1):
    sx = lambda v: s * v
    loaf(
        "Pressed inner door shell",
        min(sx(1.093), sx(1.237)),
        max(sx(1.093), sx(1.237)),
        [
            (1.03, -1.26),
            (1.650, -1.527),
            (1.765, -1.30),
            (1.769, 1.142),
            (1.61, 1.22),
            (1.125, 1.213),
        ],
        paint,
        0.055,
    )
    loaf(
        "Door quilted vinyl panel",
        min(sx(1.035), sx(1.118)),
        max(sx(1.035), sx(1.118)),
        [
            (1.112, -1.12),
            (1.545, -1.376),
            (1.660, -1.251),
            (1.675, 1.08),
            (1.577, 1.151),
            (1.182, 1.133),
        ],
        vinyl,
        0.044,
    )
    segment(
        "Top door window sweep",
        (sx(1.083), 1.711, -1.418),
        (sx(1.169), 1.736, 1.126),
        0.059,
        0.056,
        black,
        0.012,
    )
    box("Door arm rest", (sx(1.022), 1.468, -0.021), (0.142, 0.091, 0.87), dash, 0.034)
    box(
        "Door latch bracket",
        (sx(1.040), 1.561, -0.418),
        (0.075, 0.094, 0.20),
        black,
        0.022,
    )
    segment(
        "Brushed door latch",
        (sx(0.998), 1.559, -0.485),
        (sx(0.985), 1.585, -0.358),
        0.025,
        0.035,
        chrome,
        0.008,
    )
    pipe(
        "Door pocket woven edge",
        [
            (sx(1.067), 1.143, -0.692),
            (sx(1.033), 1.177, -0.553),
            (sx(1.034), 1.18, 0.48),
            (sx(1.07), 1.119, 0.595),
        ],
        0.026,
        rubber,
        n=7,
    )
    for j in range(7):
        box(
            "Door speaker slit",
            (sx(1.017), 1.257 + j * 0.019, 0.821),
            (0.012, 0.006, 0.232),
            black,
            0.0025,
        )
    pipe(
        "Mirror top brace",
        [
            (sx(1.110), 2.49, -0.992),
            (sx(1.495), 2.42, -1.055),
            (sx(1.614), 2.31, -1.061),
        ],
        0.025,
        chrome,
        n=8,
    )
    pipe(
        "Mirror lower brace",
        [
            (sx(1.203), 1.737, -1.34),
            (sx(1.570), 1.86, -1.18),
            (sx(1.617), 2.005, -1.098),
        ],
        0.023,
        chrome,
        n=8,
    )
    box(
        "External mirror housing",
        (sx(1.62), 2.155, -1.094),
        (0.275, 0.51, 0.103),
        paint,
        0.042,
    )
    box(
        "Mirror recess", (sx(1.62), 2.155, -1.037), (0.246, 0.454, 0.019), rubber, 0.028
    )
    box(
        "Mirror smoked glass",
        (sx(1.62), 2.154, -1.024),
        (0.218, 0.419, 0.016),
        lens,
        0.028,
    )
    segment(
        "Door upright pull grip",
        (sx(1.095), 1.762, 0.641),
        (sx(1.095), 2.363, 0.969),
        0.044,
        0.047,
        rubber,
        0.013,
    )

# Heavy seat shells, belts, fixtures and a loose dispatch card.
for x0 in (-0.552, 0.550):
    box("Cast seat bracket", (x0, 1.098, 0.587), (0.49, 0.213, 0.55), paint, 0.038)
    box("Seat base upholstery", (x0, 1.277, 0.593), (0.574, 0.213, 0.663), cloth, 0.086)
    loaf(
        "Weathered seat back",
        x0 - 0.270,
        x0 + 0.270,
        [
            (1.255, 0.899),
            (1.466, 0.791),
            (1.919, 0.936),
            (2.04, 1.084),
            (1.973, 1.193),
            (1.394, 1.144),
        ],
        cloth,
        0.078,
    )
    box("Head rest pad", (x0, 2.121, 1.054), (0.336, 0.201, 0.184), vinyl, 0.052)
    for stripe in range(-2, 3):
        s0 = x0 + stripe * 0.070
        segment(
            "Seat seam piping",
            (s0, 1.368, 0.390),
            (s0, 1.386, 0.752),
            0.006,
            0.006,
            accent,
            0.0015,
        )
    segment(
        "Seatbelt sling",
        (x0 + 0.21, 1.26, 0.82),
        (x0 - 0.21, 2.004, 0.907),
        0.041,
        0.013,
        linen,
        0.003,
    )
    box(
        "Seatbelt red clasp",
        (x0 + 0.285, 1.345, 0.51),
        (0.038, 0.076, 0.043),
        red,
        0.008,
    )
    box("Seat arm rest", (x0 + 0.284, 1.515, 0.65), (0.075, 0.083, 0.48), rubber, 0.027)
# Clipboard resting on a narrow passenger tray, visible while looking down/right.
box("Passenger tray", (0.971, 1.425, -0.482), (0.361, 0.078, 0.405), dash, 0.027)
# Board surface oriented across cab, along the passenger side.
mesh(
    "Clipboard dispatch paper",
    [
        (0.815, 1.469, -0.275),
        (1.098, 1.469, -0.275),
        (1.098, 1.484, -0.527),
        (0.815, 1.484, -0.527),
    ],
    [(0, 1, 2, 3)],
    paper,
    uv=[(0, 0), (1, 0), (1, 1), (0, 1)],
)
box("Clipboard clip", (0.959, 1.492, -0.523), (0.125, 0.016, 0.040), chrome, 0.005)
box("Driver sun visor", (-0.608, 2.633, -0.875), (0.807, 0.06, 0.273), roof, 0.031)
box("Passenger sun visor", (0.603, 2.636, -0.867), (0.803, 0.065, 0.266), roof, 0.031)
box("Cab dome fitting", (0.004, 2.65, -0.067), (0.374, 0.069, 0.237), dash, 0.028)
box("Amber dome lens", (0.003, 2.606, -0.068), (0.120, 0.019, 0.111), chrome, 0.016)
for s in (-1, 1):
    pipe(
        "Overhead handle",
        [
            (s * 0.819, 2.576, 0.380),
            (s * 0.91, 2.50, 0.410),
            (s * 0.97, 2.49, 0.493),
            (s * 0.97, 2.49, 0.673),
            (s * 0.88, 2.58, 0.720),
        ],
        0.022,
        vinyl,
        n=9,
    )
box("Rear shelving", (0, 2.39, 1.130), (2.194, 0.12, 0.349), vinyl, 0.036)
box("Faded overnight duffel", (0.55, 2.316, 1.013), (0.493, 0.43, 0.298), cloth, 0.066)
for x0 in (0.42, 0.675):
    segment(
        "Duffel web strap",
        (x0, 2.134, 0.856),
        (x0, 2.481, 0.856),
        0.047,
        0.012,
        linen,
        0.006,
    )

# Intermittent windshield wipers are rigged in their glass plane at runtime.
for name, a, length in [
    ("LeftWiper", (-0.15, 1.724, -1.507), 0.791),
    ("RightWiper", (0.902, 1.724, -1.507), 0.782),
]:
    x, y, z = a
    p = pivot(name, a)
    cylinder(
        "Wiper anchor", (x, y, z - 0.015), (x, y, z + 0.012), 0.027, black, p, n=12
    )
    segment(
        "Folded wiper arm",
        (x, y, z - 0.014),
        (x - length * 0.81, y + 0.034, z - 0.015),
        0.014,
        0.016,
        chrome,
        0.004,
        p,
    )
    segment(
        "Secondary wiper arm",
        (x - length * 0.26, y + 0.019, z - 0.016),
        (x - length * 0.78, y + 0.058, z - 0.017),
        0.010,
        0.011,
        black,
        0.002,
        p,
    )
    segment(
        "Wiper rubber blade",
        (x - length, y + 0.069, z - 0.021),
        (x - length * 0.52, y + 0.049, z - 0.021),
        0.026,
        0.015,
        black,
        0.004,
        p,
    )

groups = {}
for o in list(bpy.context.scene.objects):
    if o.type == "MESH":
        groups.setdefault((o.parent, o.data.materials[0]), []).append(o)
for (parent, m), objects in groups.items():
    if len(objects) < 2:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = (parent.name + " / " if parent else "") + m.name
bpy.ops.export_scene.gltf(
    filepath=out,
    export_format="GLB",
    export_yup=True,
    export_cameras=False,
    export_lights=False,
    export_animations=False,
)
print(
    "Night Haul cabin triangle count:",
    sum(
        len(o.data.loop_triangles)
        for o in bpy.context.scene.objects
        if o.type == "MESH"
    ),
)
