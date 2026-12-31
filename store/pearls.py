"""The pictures of the pearl packs for App Store Connect, 1024 x 1024 without words.
python3 store/pearls.py <output folder> [pack]   (pip install bpy)"""
import math, os, random, sys
import bpy
from mathutils import Vector

out, only = os.path.abspath(sys.argv[1]), sys.argv[2:]
os.makedirs(out, exist_ok=True)
R = .27  # of a loose pearl
DRAFT = 'DRAFT' in os.environ


def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x < .04045 else ((x + .055) / 1.055) ** 2.4 for x in c) + (1,)


def mat(col, rough=.4, metal=0, **k):
    m = bpy.data.materials.new('m')
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = lin(col)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    for a, v in k.items():
        b.inputs[a.replace('_', ' ')].default_value = v
    return m


def pearl_mat():
    """Like icons/pearls.svg: white where the light falls, then pink, lilac and blue at the edge."""
    m = mat('FFFFFF', .16, Coat_Weight=1, Coat_Roughness=.04)
    t = m.node_tree
    face, ramp = t.nodes.new('ShaderNodeLayerWeight'), t.nodes.new('ShaderNodeValToRGB')
    face.inputs[0].default_value = .5
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = .08, lin('FFF3FA')
    e[1].position, e[1].color = .85, lin('6FA4EA')
    for at, c in ((.28, 'F9CDEA'), (.55, 'B9A2F0')):
        e.new(at).color = lin(c)
    t.links.new(face.outputs['Facing'], ramp.inputs[0])
    t.links.new(ramp.outputs[0], t.nodes['Principled BSDF'].inputs['Base Color'])
    return m


def ball(at, r, m):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=r, location=at)
    o = bpy.context.object
    o.data.materials.append(m)
    bpy.ops.object.shade_smooth()


def box(size, at, m, turn=(0, 0, 0), bevel=.03):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at, rotation=turn)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False)
    b = o.modifiers.new('b', 'BEVEL')
    b.width, b.segments = bevel, 3
    o.data.materials.append(m)
    return o


def passive(o, shape='MESH'):
    bpy.context.view_layer.objects.active = o
    bpy.ops.rigidbody.object_add(type='PASSIVE')
    o.rigid_body.collision_shape, o.rigid_body.friction = shape, 1
    o.hide_render = True


def pour(n, r, keep, wide, deep, floor, m):
    """Drops n pearls into the passive walls around them and keeps those that stay in: keep(x, y, z)."""
    w = bpy.context.scene.rigidbody_world
    w.substeps_per_frame, w.solver_iterations = 20, 30
    bpy.context.scene.frame_end = w.point_cache.frame_end = 260
    rnd, balls = random.Random(4), []
    per = max(1, round(4 * wide * deep / (2.3 * r) ** 2))
    for i in range(n):
        ball((rnd.uniform(-wide, wide), rnd.uniform(-deep, deep), floor + r + 2.1 * r * (i // per + 1) + rnd.random() * .02), r, m)
        o = bpy.context.object
        bpy.ops.rigidbody.object_add(type='ACTIVE')
        o.rigid_body.collision_shape, o.rigid_body.friction, o.rigid_body.restitution = 'SPHERE', 1, 0
        o.rigid_body.linear_damping, o.rigid_body.angular_damping = .3, .95
        balls.append(o)
    for f in range(1, 261):
        bpy.context.scene.frame_set(f)
    rest = [o.matrix_world.translation.copy() for o in balls]
    bpy.ops.rigidbody.world_remove()
    for o, at in zip(balls, rest):
        o.location = at
        if not keep(*at):
            bpy.data.objects.remove(o)


def nest(radius):
    rnd = random.Random(5)
    straws = [mat(c, .6) for c in ('F2C14E', 'E0A233', 'FFD978', 'C98A2B')]
    for i in range(520):
        a, tilt = rnd.uniform(0, math.tau), rnd.gauss(0, .16)
        ring = rnd.uniform(0, math.tau)
        rr, z = radius + .2 * math.cos(ring), .2 + .2 * math.sin(ring)
        c = bpy.data.curves.new('s', 'CURVE')
        c.dimensions, c.bevel_depth, c.bevel_resolution = '3D', rnd.uniform(.016, .028), 2
        c.use_fill_caps = True
        s = c.splines.new('NURBS')
        s.points.add(4)
        s.use_endpoint_u = True
        for k in range(5):
            t = (k - 2) * .24
            q = rr + abs(t) * rnd.uniform(-.02, .1)
            s.points[k].co = (q * math.cos(a + t), q * math.sin(a + t), max(.03, z + tilt * t * 1.4), 1)
        c.materials.append(rnd.choice(straws))
        bpy.context.collection.objects.link(bpy.data.objects.new('s', c))
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=.1, location=(0, 0, .05), vertices=64)
    bpy.context.object.data.materials.append(straws[1])


def barrel():
    """A wooden tub with two golden hoops."""
    woods = [mat(c, .55) for c in ('A8622E', 'B87038', '9A5526')]
    gold = mat('FFC02E', .22, 1)
    for i in range(18):
        a = math.tau * i / 18
        box((.1, .375, 1.3), (1.12 * math.cos(a), 1.12 * math.sin(a), .65), woods[i % 3], (0, .11, a), .035)
    for z, r in ((.3, 1.135), (1.02, 1.215)):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=.055, major_segments=96, location=(0, 0, z))
        o = bpy.context.object
        o.scale.z = 1.7
        o.data.materials.append(gold)
        bpy.ops.object.shade_smooth()


def chest():
    """An open treasure chest."""
    wood, dark, gold = mat('B0662F', .5), mat('8A4A20', .55), mat('FFC02E', .2, 1)
    w, d, h = 2.9, 1.75, 1.05
    for i in range(3):
        for s in (-1, 1):
            box((w, .12, h / 3 - .015), (0, s * d / 2, h / 6 + i * h / 3), wood if i % 2 else dark)
            box((.12, d, h / 3 - .015), (s * w / 2, 0, h / 6 + i * h / 3), wood if i % 2 else dark)
    box((w, d, .1), (0, 0, .05), dark)
    for x in (-1, 1):
        for y in (-1, 1):
            box((.2, .2, h + .06), (x * w / 2, y * d / 2, h / 2), gold, bevel=.05)
    for y in (-1, 1):
        box((w + .2, .18, .13), (0, y * d / 2, h), gold, bevel=.05)
    for x in (-1, 1):
        box((.18, d + .1, .12), (x * w / 2, 0, h), gold, bevel=.05)
    box((.46, .12, .5), (0, -d / 2 - .09, h - .1), gold, bevel=.07)
    ball((0, -d / 2 - .15, h - .04), .065, dark)
    # The lid is half a barrel, leaning back from its hinge.
    hinge = bpy.data.objects.new('hinge', None)
    bpy.context.collection.objects.link(hinge)
    parts, r = [], d / 2
    for i in range(9):
        a = math.pi * (i + .5) / 9
        at = (0, r - r * math.cos(a), r * .8 * math.sin(a))
        parts.append(box((w, .33, .11), at, wood if i % 2 else dark, (math.pi / 2 - a + math.pi, 0, 0)))
        for x in (-w / 2, 0, w / 2):
            parts.append(box((.2, .36, .16), (x, at[1], at[2]), gold, (math.pi / 2 - a + math.pi, 0, 0), .04))
    for o in parts:
        o.location.y -= d  # the hinge is its back edge
        o.parent = hinge
    hinge.location = (0, d / 2 + .05, h + .08)
    hinge.rotation_euler.x = math.radians(-112)


def scene(paper, look, scale):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.samples, s.cycles.use_denoising = 24 if DRAFT else 48, True
    s.render.resolution_x = s.render.resolution_y = 512 if DRAFT else 1024
    s.view_settings.view_transform = 'Standard'
    s.render.image_settings.file_format, s.render.image_settings.color_mode = 'PNG', 'RGB'
    w = bpy.data.worlds.new('w')
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (.9, .95, 1, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = .45
    bpy.ops.mesh.primitive_plane_add(size=200)
    bpy.context.object.data.materials.append(mat(paper, .9, Specular_IOR_Level=0))
    for at, size, power in (((-4, -5, 7), 3, 330), ((5, -4, 3), 3, 90), ((1, 5, 6), 4, 200)):
        l = bpy.data.lights.new('a', 'AREA')
        l.size, l.energy = size, power
        o = bpy.data.objects.new('a', l)
        o.location, o.rotation_euler = at, (-Vector(at)).to_track_quat('-Z', 'Y').to_euler()
        s.collection.objects.link(o)
    c = bpy.data.cameras.new('c')
    c.type, c.ortho_scale = 'ORTHO', scale
    o = bpy.data.objects.new('c', c)
    o.location = Vector(look) + Vector((0, -9, 6))
    o.rotation_euler = (Vector(look) - o.location).to_track_quat('-Z', 'Y').to_euler()
    s.collection.objects.link(o)
    s.camera = o


def bowl(radius, floor, height):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=.1, location=(0, 0, floor - .05), vertices=48)
    passive(bpy.context.object)
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=height, location=(0, 0, floor + height / 2), vertices=48, end_fill_type='NOTHING')
    passive(bpy.context.object)


def p100():
    nest(.86)
    bowl(.8, .1, .35)
    pour(6, .36, lambda x, y, z: z > .3, .4, .4, .1, pearl_mat())
    scene('1FBFE0', (0, 0, .42), 3.2)


def p250():
    nest(1.15)
    bowl(1.08, .1, .45)
    pour(26, .3, lambda x, y, z: z > .3 and math.hypot(x, y) < 1.2, .4, .4, .1, pearl_mat())
    scene('FF5C93', (0, 0, .45), 3.6)


def p550():
    barrel()
    bowl(1.06, .85, .58)
    pour(80, .27, lambda x, y, z: z > 1 and math.hypot(x, y) < 1.15, .5, .5, .85, pearl_mat())
    for at in ((1.45, -.75, R), (1.0, -1.4, R)):
        ball(at, R, pearl_mat())
    scene('7A4BE0', (.12, 0, .85), 3.9)


def p1200():
    before = set(bpy.data.objects)
    chest()
    for size, at in (((2.9, 1.75, .1), (0, 0, .72)), ((.1, 1.75, 1.2), (-1.42, 0, .6)), ((.1, 1.75, 1.2), (1.42, 0, .6)), ((2.9, .1, 1.2), (0, -.85, .6)), ((2.9, .1, 2.6), (0, .85, 1.3))):
        passive(box(size, at, pearl_mat(), bevel=.001), 'BOX')
    pour(105, .25, lambda x, y, z: z > .7 and abs(x) < 1.4 and abs(y) < .8, .85, .4, .77, pearl_mat())
    # The whole chest turns a little, so that its side shows.
    turn = bpy.data.objects.new('turn', None)
    bpy.context.collection.objects.link(turn)
    for o in set(bpy.data.objects) - before - {turn}:
        if not o.parent:
            o.parent = turn
    turn.rotation_euler.z = math.radians(24)
    for at in ((1.35, -1.35, .25), (1.95, -.75, .25), (.75, -1.75, .25)):
        ball(at, .25, pearl_mat())
    scene('FFC72E', (.0, 0, 1.3), 5.1)


for pack in only or ('100', '250', '550', '1200'):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.rigidbody.world_add()
    globals()['p' + pack]()
    bpy.context.scene.render.filepath = os.path.join(out, f'inci-{pack}.png')
    bpy.ops.render.render(write_still=True)
