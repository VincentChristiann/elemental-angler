"""Builds the four boats in Blender and writes boat_<name>_<direction>.png
(2 frames each; 48x48 up to 80x80). Frame 2 sits one pixel lower, and the
Rowboat also sweeps its oars back, so alternating the frames reads as rowing. Run from the repo root with a Python
that has the `bpy` and `pillow` packages:  python tools/art/boats.py"""
import math
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Vector
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import pixelize  # noqa: E402

# 1 Blender unit = 1 sprite pixel.
SCALE = 8           # supersampling before the majority-colour downsample
ELEVATION = 42.0    # camera angle above the water: the top-down 3/4 tilt
LIGHT = Vector((-0.55, -0.25, 0.80)).normalized()  # soft top-left
OUT = Path(__file__).resolve().parents[2] / "assets" / "art" / "boats"
# Bow direction on screen -> rotation of a model whose bow points to +X.
HEADINGS = {"down": -90, "up": 90, "left": 180, "right": 0}


def linear(h):
    def f(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(f(v / 255) for v in pixelize.rgb(h)) + (1.0,)


def toon(name, shadow, mid, light):
    """Flat 3-shade material: the palette colour depends only on the facing."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.inputs[1].default_value = LIGHT
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    el = ramp.color_ramp.elements
    el[0].position, el[0].color = 0.0, linear(shadow)
    el[1].position, el[1].color = 0.25, linear(mid)
    el.new(0.72).color = linear(light)
    emit = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(geo.outputs["Normal"], dot.inputs[0])
    nt.links.new(dot.outputs["Value"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    return mat


def mesh(name, verts, faces, mat, parent):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.parent = parent
    return ob


def box(name, centre, size, mat, parent):
    cx, cy, cz = centre
    hx, hy, hz = (s / 2 for s in size)
    v = [(cx + x * hx, cy + y * hy, cz + z * hz)
         for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return mesh(name, v, f, mat, parent)


def rowboat(stroke=0.0):
    """Hull lofted from cross-sections, with a floor, rim, benches and oars."""
    root = bpy.data.objects.new("rowboat", None)
    bpy.context.collection.objects.link(root)

    hull = toon("hull", "#3f2a1c", "#6b4423", "#8b5a2b")
    inner = toon("inner", "#3f2a1c", "#6b4423", "#6b4423")
    rim = toon("rim", "#8b5a2b", "#b98a52", "#dcb377")
    seat = toon("seat", "#8b5a2b", "#b98a52", "#dcb377")
    oar = toon("oar", "#8b5a2b", "#dcb377", "#dcb377")
    band = toon("band", "#a8321f", "#e8573a", "#e8573a")

    # (x, half width at the gunwale): flat stern at the left, pointed bow.
    xs = [-11.0, -8.0, -3.0, 3.0, 8.0, 11.0, 13.0]
    ws = [4.6, 6.2, 7.0, 6.8, 5.0, 2.6, 0.3]
    top, keel = 6.0, 0.0

    def ring(x, w, inset, z_top, z_low):
        wi = max(w - inset, 0.1)
        return [(x, -wi, z_top), (x, -wi * 0.72, z_low), (x, wi * 0.72, z_low), (x, wi, z_top)]

    def loft(name, rings, mat, close_stern):
        verts = [v for r in rings for v in r]
        faces = []
        for i in range(len(rings) - 1):
            a, b = i * 4, (i + 1) * 4
            faces += [(a + j, b + j, b + j + 1, a + j + 1) for j in range(3)]
        if close_stern:
            faces.append((0, 1, 2, 3))
        mesh(name, verts, faces, mat, root)

    loft("outer", [ring(x, w, 0.0, top, keel) for x, w in zip(xs, ws)], hull, True)
    ix = [-9.6] + xs[1:-1] + [11.4]
    loft("inner", [ring(x, w, 1.3, top, 2.8) for x, w in zip(ix, ws)], inner, True)

    # gunwale: the flat strip between the outer and inner top edges
    for side in (-1, 1):
        verts = []
        for x, x_in, w in zip(xs, ix, ws):
            verts += [(x, side * w, top), (x_in, side * max(w - 1.3, 0.1), top)]
        faces = [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) if side < 0 else
                 (2 * i + 1, 2 * i + 3, 2 * i + 2, 2 * i) for i in range(len(xs) - 1)]
        mesh("rim", verts, faces, rim, root)
    box("transom", (-10.4, 0, top - 0.2), (1.4, 9.0, 0.6), rim, root)

    for x, half in ((-4.5, 5.6), (4.0, 5.3)):
        box("bench", (x, 0, 4.6), (2.4, half * 2 - 0.6, 1.0), seat, root)

    for side in (-1, 1):  # painted stripe just below the gunwale
        verts = []
        for x, w in zip(xs, ws):
            verts += [(x, side * (w * 0.97 + 0.12), top - 0.9), (x, side * (w * 0.90 + 0.12), top - 2.7)]
        faces = [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(len(xs) - 1)]
        mesh("stripe", verts, faces, band, root)

    for side in (-1, 1):  # oars resting in the oarlocks, blades down in the water
        lock = Vector((0.0, side * 6.9, top + 0.8))
        tip = Vector((-7.5 + stroke, side * 12.0, 1.0))
        grip = lock + (lock - tip) * 0.35
        d = tip - grip
        turn = d.to_track_quat("X", "Z").to_euler()
        shaft = box("oar", (0, 0, 0), (d.length, 1.0, 1.0), oar, root)
        shaft.location = (grip + tip) / 2
        shaft.rotation_euler = turn
        blade = box("blade", (0, 0, 0), (3.6, 2.4, 0.8), oar, root)
        blade.location = tip
        blade.rotation_euler = turn
    return root


def cylinder(name, a, b, radius, mat, parent):
    a, b = Vector(a), Vector(b)
    d = b - a
    ob = box(name, (0, 0, 0), (d.length, radius * 2, radius * 2), mat, parent)
    ob.location = (a + b) / 2
    ob.rotation_euler = d.to_track_quat("X", "Z").to_euler()
    return ob


def hull_shell(root, length, beam, top, stripe_colours):
    """A decked or open hull: flat stern at -X, pointed bow at +X."""
    hull = toon("hull", "#3f2a1c", "#6b4423", "#8b5a2b")
    inner = toon("inner", "#3f2a1c", "#6b4423", "#6b4423")
    rim = toon("rim", "#8b5a2b", "#b98a52", "#dcb377")
    band = toon("band", *stripe_colours)
    xs = [x * length for x in (-0.46, -0.34, -0.12, 0.12, 0.33, 0.45, 0.54)]
    ws = [w * beam for w in (0.66, 0.89, 1.0, 0.97, 0.71, 0.37, 0.05)]

    def ring(x, w, inset, z_low):
        wi = max(w - inset, 0.1)
        return [(x, -wi, top), (x, -wi * 0.72, z_low), (x, wi * 0.72, z_low), (x, wi, top)]

    def loft(name, rings, mat):
        verts = [v for r in rings for v in r]
        faces = [(0, 1, 2, 3)]
        for i in range(len(rings) - 1):
            a, b = i * 4, (i + 1) * 4
            faces += [(a + j, b + j, b + j + 1, a + j + 1) for j in range(3)]
        mesh(name, verts, faces, mat, root)

    ix = [xs[0] + 1.3] + xs[1:-1] + [xs[-1] - 1.6]
    loft("outer", [ring(x, w, 0.0, 0.0) for x, w in zip(xs, ws)], hull)
    loft("inner", [ring(x, w, 1.3, top * 0.47) for x, w in zip(ix, ws)], inner)
    for side in (-1, 1):
        verts, painted = [], []
        for x, x_in, w in zip(xs, ix, ws):
            verts += [(x, side * w, top), (x_in, side * max(w - 1.3, 0.1), top)]
            painted += [(x, side * (w * 0.97 + 0.12), top - 0.9), (x, side * (w * 0.90 + 0.12), top - 2.7)]
        faces = [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(len(xs) - 1)]
        mesh("rim", verts, faces, rim, root)
        mesh("stripe", painted, faces, band, root)
    box("transom", (xs[0] + 0.6, 0, top - 0.2), (1.4, ws[0] * 2 - 0.2, 0.6), rim, root)


def new_root(name):
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    return root


def skiff():
    """Wider open boat with benches, a fish crate and a tiller."""
    root = new_root("skiff")
    hull_shell(root, 25.0, 8.0, 6.5, ("#245c3a", "#3f8f3a", "#7ccb3b"))
    seat = toon("seat", "#8b5a2b", "#b98a52", "#dcb377")
    crate = toon("crate", "#3f8f3a", "#7ccb3b", "#7ccb3b")
    iron = toon("iron", "#2e2a3f", "#4a4458", "#7d7684")
    box("bench", (-6.0, 0, 5.0), (2.6, 13.0, 1.0), seat, root)
    box("bench", (5.0, 0, 5.0), (2.6, 12.0, 1.0), seat, root)
    box("crate", (-0.5, 0, 5.6), (5.0, 5.0, 3.4), crate, root)
    box("lid", (-0.5, 0, 7.4), (3.2, 3.2, 0.6), iron, root)
    cylinder("tiller", (-10.5, 0, 7.6), (-6.0, 2.0, 8.2), 0.6, seat, root)
    box("rudder", (-12.0, 0, 4.0), (1.4, 1.6, 6.0), iron, root)
    return root


def sloop():
    """One mast, a mainsail and a jib, both swung off the centre line."""
    root = new_root("sloop")
    hull_shell(root, 23.0, 6.8, 5.5, ("#a8321f", "#e8573a", "#e8573a"))
    wood = toon("mast", "#3f2a1c", "#6b4423", "#8b5a2b")
    canvas = toon("sail", "#b8b6c2", "#f4f4f8", "#f4f4f8")
    flag = toon("flag", "#a8321f", "#e8573a", "#e8573a")
    mast_top = 25.0
    cylinder("mast", (1.0, 0, 3.0), (1.0, 0, mast_top), 0.7, wood, root)
    cylinder("boom", (1.0, 0, 8.5), (-10.0, -5.0, 8.5), 0.5, wood, root)
    mesh("main", [(0.4, -0.3, mast_top - 1.5), (0.4, -0.3, 9.0), (-10.0, -5.0, 9.0), (-4.5, -4.6, 15.0)],
         [(0, 1, 2, 3)], canvas, root)
    mesh("jib", [(1.8, 0.3, mast_top - 4.0), (11.5, 0.4, 6.5), (3.0, 3.8, 8.0)], [(0, 1, 2)], canvas, root)
    mesh("flag", [(1.0, 0, mast_top + 2.0), (1.0, 0, mast_top - 0.5), (-4.0, -1.5, mast_top + 0.8)],
         [(0, 1, 2)], flag, root)
    return root


def galleon():
    """Long hull with a raised stern castle and two square sails."""
    root = new_root("galleon")
    hull_shell(root, 36.0, 10.0, 9.0, ("#8b6b3e", "#f59a3c", "#f5d93a"))
    wood = toon("mast", "#3f2a1c", "#6b4423", "#8b5a2b")
    deck = toon("deck", "#6b4423", "#8b5a2b", "#b98a52")
    canvas = toon("sail", "#b8b6c2", "#f4f4f8", "#f4f4f8")
    red = toon("red", "#a8321f", "#e8573a", "#e8573a")
    glass = toon("glass", "#f59a3c", "#f5d93a", "#fff2a1")
    box("deck", (0, 0, 7.6), (28.0, 13.0, 0.6), deck, root)
    box("castle", (-12.0, 0, 11.0), (8.0, 14.0, 5.0), wood, root)
    box("castle_top", (-12.0, 0, 13.8), (9.0, 15.0, 0.8), deck, root)
    for y in (-3.5, 3.5):
        box("window", (-16.3, y, 11.0), (0.6, 2.4, 2.0), glass, root)
    cylinder("bowsprit", (17.0, 0, 9.5), (23.0, 0, 13.0), 0.6, wood, root)
    for x, height, half in ((8.0, 31.0, 8.0), (-4.0, 36.0, 9.5)):
        cylinder("mast", (x, 0, 7.0), (x, 0, height), 0.8, wood, root)
        # A bellied square sail, braced round so it shows from the side too.
        swing = math.radians(32)
        ax, ay = math.sin(swing), math.cos(swing)

        def at(across, z, belly):
            return (x + across * ax + belly * ay, across * ay - belly * ax, z)

        low, high = 14.0, height - 4.0
        rows = [(high, half * 0.85, 0.8), ((low + high) / 2, half, 2.8), (low, half * 0.92, 1.2)]
        verts = [at(k * w, z, b if k == 0 else b * 0.35) for z, w, b in rows for k in (-1, 0, 1)]
        for r, mat in ((0, canvas), (1, canvas)):
            i = r * 3
            mesh("sail", verts, [(i, i + 1, i + 4, i + 3), (i + 1, i + 2, i + 5, i + 4)], mat, root)
        cylinder("yard", at(-half, high + 0.5, 0.5), at(half, high + 0.5, 0.5), 0.6, wood, root)
        mesh("flag", [(x, 0, height + 3.0), (x, 0, height + 0.5), (x - 6.0, -2.0, height + 1.6)],
             [(0, 1, 2)], red, root)
    return root


def setup_scene(size, focus):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.cycles.filter_width = 0.01  # hard pixel edges
    scene.cycles.use_denoising = False
    scene.render.resolution_x = scene.render.resolution_y = size * SCALE
    scene.render.film_transparent = True
    scene.render.dither_intensity = 0.0
    scene.view_settings.view_transform = "Standard"  # keep palette colours exact
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"

    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = size
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    e = math.radians(ELEVATION)
    target = Vector((0, 0, focus))
    cam.location = target + Vector((0, -math.cos(e), math.sin(e))) * 100
    cam.rotation_euler = (math.radians(90 - ELEVATION), 0, 0)
    scene.camera = cam


# model, sprite size, model scale, height the camera looks at (tall masts need it higher)
BOATS = {"rowboat": (rowboat, 48, 1.5, 2.5), "skiff": (skiff, 48, 1.5, 3.5),
         "sloop": (sloop, 56, 1.7, 8.0), "galleon": (galleon, 80, 1.65, 13.5)}
STROKE = 9.0  # how far the rowboat's oar tips travel between its two frames


def render(model, size, scale, focus, angle, tmp, **pose):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_scene(size, focus * scale)
    root = model(**pose)
    root.scale = (scale,) * 3
    root.rotation_euler.z = math.radians(angle)
    path = str(Path(tmp) / "frame.png")
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return pixelize.outline(pixelize.downsample(Image.open(path), size))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        for boat, (model, size, scale, focus) in BOATS.items():
            for name, angle in HEADINGS.items():
                base = render(model, size, scale, focus, angle, tmp)
                second = base
                if model is rowboat:
                    second = render(model, size, scale, focus, angle, tmp, stroke=STROKE)
                low = Image.new("RGBA", base.size, (0, 0, 0, 0))
                low.paste(second, (0, 1))  # one pixel lower
                pixelize.strip([base, low]).save(OUT / f"boat_{boat}_{name}.png")
                print(boat, name, base.getbbox(), low.getbbox())

if __name__ == "__main__":
    main()
