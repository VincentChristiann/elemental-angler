"""Builds the rowboat in Blender and writes boat_rowboat_<direction>.png
(2-frame bob, 32x32 each). Run from the repo root with a Python that has the
`bpy` and `pillow` packages:  python tools/art/rowboat.py"""
import math
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Vector
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import pixelize  # noqa: E402

SIZE = 32           # sprite size in pixels; 1 Blender unit = 1 sprite pixel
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


def build():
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
        tip = Vector((-7.5, side * 12.0, 1.0))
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


def setup_scene():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.cycles.filter_width = 0.01  # hard pixel edges
    scene.cycles.use_denoising = False
    scene.render.resolution_x = scene.render.resolution_y = SIZE * SCALE
    scene.render.film_transparent = True
    scene.render.dither_intensity = 0.0
    scene.view_settings.view_transform = "Standard"  # keep palette colours exact
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"

    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = SIZE
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    e = math.radians(ELEVATION)
    target = Vector((0, 0, 2.5))
    cam.location = target + Vector((0, -math.cos(e), math.sin(e))) * 100
    cam.rotation_euler = (math.radians(90 - ELEVATION), 0, 0)
    scene.camera = cam


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_scene()
    root = build()
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        for name, angle in HEADINGS.items():
            root.rotation_euler.z = math.radians(angle)
            path = str(Path(tmp) / f"{name}.png")
            bpy.context.scene.render.filepath = path
            bpy.ops.render.render(write_still=True)
            base = pixelize.outline(pixelize.downsample(Image.open(path), SIZE))
            low = Image.new("RGBA", base.size, (0, 0, 0, 0))
            low.paste(base, (0, 1))  # bob: one pixel lower
            pixelize.strip([base, low]).save(OUT / f"boat_rowboat_{name}.png")
            print(name, base.getbbox())


if __name__ == "__main__":
    main()
