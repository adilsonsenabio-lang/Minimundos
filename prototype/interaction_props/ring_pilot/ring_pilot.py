"""Create the Issue #47 First Life play ring as an editable Blender mesh.

Run with Blender 4.x:
    blender --background --python ring_pilot.py

The script writes ring_pilot.blend and ring_pilot.glb beside this source file.
All dimensions use metres. The sole mesh origin is centered on the ground plane.
"""

import math
from pathlib import Path

import bpy


HERE = Path(__file__).resolve().parent
MAJOR_SEGMENTS = 48
PROFILE_SEGMENTS = 12
MAJOR_RADIUS = 0.300
LOBING = 0.015
TUBE_RADIUS = 0.065
TUBE_HALF_HEIGHT = 0.055
CENTER_Z = TUBE_HALF_HEIGHT


def srgb(hex_color):
    value = hex_color.lstrip("#")
    channels = [int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels)


def make_material(name, color, roughness=0.48):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*srgb(color), 1.0)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*srgb(color), 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.0
    return material


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.materials, bpy.data.collections):
        for block in list(datablocks):
            if block.users == 0 and block.name != "Collection":
                datablocks.remove(block)


def build_ring():
    vertices = []
    faces = []
    face_materials = []

    # Three gentle lobes give the hoop a toy-like silhouette while keeping its
    # through-opening large and its circular path easy to understand.
    for i in range(MAJOR_SEGMENTS):
        theta = math.tau * i / MAJOR_SEGMENTS
        # Put each color arc at the centre of one soft lobe; color seams fall
        # into the shallow valleys instead of bisecting the rounded nodes.
        path_radius = MAJOR_RADIUS + LOBING * math.cos(3.0 * (theta - math.pi / 6.0))
        for j in range(PROFILE_SEGMENTS):
            phi = math.tau * j / PROFILE_SEGMENTS
            radial = path_radius + TUBE_RADIUS * math.cos(phi)
            vertices.append((radial * math.cos(theta),
                             radial * math.sin(theta),
                             CENTER_Z + TUBE_HALF_HEIGHT * math.sin(phi)))

    # Explicit triangles make the stylized planar facets part of the source
    # topology and keep the exported GLB independent of triangulation choices.
    for i in range(MAJOR_SEGMENTS):
        next_i = (i + 1) % MAJOR_SEGMENTS
        arc_material = min(2, (i * 3) // MAJOR_SEGMENTS)
        for j in range(PROFILE_SEGMENTS):
            next_j = (j + 1) % PROFILE_SEGMENTS
            a = i * PROFILE_SEGMENTS + j
            b = next_i * PROFILE_SEGMENTS + j
            c = next_i * PROFILE_SEGMENTS + next_j
            d = i * PROFILE_SEGMENTS + next_j

            # A narrow warm stripe runs along the crown; darker underside
            # facets add volume without adding texture maps or extra objects.
            if j in (2, 3):
                material_index = 3
            elif j in (8, 9):
                material_index = 4 + arc_material
            else:
                material_index = arc_material

            if (i + j) % 2:
                faces.extend(((a, b, d), (b, c, d)))
                face_materials.extend((material_index, material_index))
            else:
                faces.extend(((a, b, c), (a, c, d)))
                face_materials.extend((material_index, material_index))

    mesh = bpy.data.meshes.new("play_ring_faceted_mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.update(calc_edges=True)

    materials = [
        make_material("coral_soft", "#F69358"),
        make_material("lagoon_blue", "#5FCFE0"),
        make_material("lilac_play", "#A88DCC"),
        make_material("warm_cream_crown", "#FFE8BA", 0.42),
        make_material("coral_shadow", "#C66A43"),
        make_material("blue_shadow", "#388CA3"),
        make_material("lilac_shadow", "#78629A"),
    ]
    for material in materials:
        mesh.materials.append(material)
    for polygon, material_index in zip(mesh.polygons, face_materials):
        polygon.material_index = material_index
        polygon.use_smooth = False

    obj = bpy.data.objects.new("play_ring", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["asset_id"] = "first_life.play_ring"
    obj["units"] = "metres"
    obj["outer_diameter_m"] = 2.0 * (MAJOR_RADIUS + LOBING + TUBE_RADIUS)
    obj["inner_diameter_m"] = 2.0 * (MAJOR_RADIUS - LOBING - TUBE_RADIUS)
    obj["height_m"] = 2.0 * TUBE_HALF_HEIGHT
    obj["pivot"] = "opening centre on ground plane"
    obj["collision_proxy"] = "12 convex arc segments; preserve the central opening"

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    return obj


def main():
    clear_scene()
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.engine = "BLENDER_EEVEE_NEXT"

    obj = build_ring()
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / "ring_pilot.blend"), compress=True)
    bpy.ops.export_scene.gltf(
        filepath=str(HERE / "ring_pilot.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_normals=True,
        export_materials="EXPORT",
        export_extras=True,
        export_animations=False,
    )
    print("RING_PILOT", obj.name, "triangles=", len(obj.data.polygons),
          "dimensions=", tuple(round(v, 4) for v in obj.dimensions),
          "materials=", len(obj.data.materials))


if __name__ == "__main__":
    main()
