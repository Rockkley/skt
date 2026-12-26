import bpy
import os
import sys
from pathlib import Path

def args_after_separator():
    argv = sys.argv
    return argv[argv.index("--") + 1:] if "--" in argv else []

def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.materials, bpy.data.curves, bpy.data.cameras, bpy.data.lights):
        for datablock in list(datablocks):
            if datablock.users == 0:
                datablocks.remove(datablock)

def process_asset(source: Path, destination: Path):
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=str(source))
    imported = [obj for obj in bpy.context.scene.objects if obj.type in {"MESH", "EMPTY", "ARMATURE"}]
    meshes = [obj for obj in imported if obj.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"No mesh objects imported from {source}")
    # Preserve source geometry and UVs; normalize transforms and repair normals only.
    bpy.ops.object.select_all(action="DESELECT")
    for obj in imported:
        obj.select_set(True)
        if obj.type == "MESH":
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.mode_set(mode="OBJECT") if obj.mode != "OBJECT" else None
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
            if obj.data:
                for poly in obj.data.polygons:
                    poly.use_smooth = False
                obj.data.update()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in imported:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    destination.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(destination),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
    )
    if not destination.is_file() or destination.stat().st_size < 1024:
        raise RuntimeError(f"Export failed or too small: {destination}")
    print(f"BLENDER_ASSET_OK source={source.name} output={destination.name} meshes={len(meshes)} bytes={destination.stat().st_size}")


def make_material(name, color, roughness, metallic=0.0):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return material

def add_beveled_box(name, location, dimensions, material, bevel=0.025, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        modifier = obj.modifiers.new("Machined edge radii", "BEVEL")
        modifier.width = bevel
        modifier.segments = 3
        modifier.profile = 0.5
        normal = obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        bpy.ops.object.modifier_apply(modifier=normal.name)
    obj.data.materials.append(material)
    return obj

def add_cylinder(name, location, radius, depth, material, vertices=20):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=location)
    obj = bpy.context.object
    obj.name = name
    bevel = obj.modifiers.new("Soft machined rim", "BEVEL")
    bevel.width = min(radius * 0.18, 0.006)
    bevel.segments = 2
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    obj.data.materials.append(material)
    return obj

def export_collection_as_glb(objects, destination):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(
        filepath=str(destination), export_format="GLB", use_selection=True,
        export_apply=True, export_yup=True, export_texcoords=True,
        export_normals=True, export_materials="EXPORT",
        export_cameras=False, export_lights=False
    )
    if not destination.is_file() or destination.stat().st_size < 4096:
        raise RuntimeError(f"Bench model export failed: {destination}")
    print(f"BLENDER_BENCH_OK {destination.name} objects={len(objects)} bytes={destination.stat().st_size}")


def build_ramp_asset(output_root: Path):
    width, length, rise = 2.85, 2.80, 0.64
    hw, hl = width * 0.5, length * 0.5
    # Blender Z is up. Export converts to glTF/Godot Y-up.
    vertices = [
        (-hw, -hl, 0.0), (hw, -hl, 0.0),
        (-hw, hl, rise), (hw, hl, rise)
    ]
    mesh = bpy.data.meshes.new("KickerRideDeckMesh")
    mesh.from_pydata(vertices, [], [(0, 1, 3), (0, 3, 2)])
    mesh.update()
    uv_layer = mesh.uv_layers.new(name="RideDeckUV")
    uv_by_vertex = {0: (0.0, 0.0), 1: (1.0, 0.0), 2: (0.0, 1.0), 3: (1.0, 1.0)}
    for polygon in mesh.polygons:
        for loop_index in polygon.loop_indices:
            vertex_index = mesh.loops[loop_index].vertex_index
            uv_layer.data[loop_index].uv = uv_by_vertex[vertex_index]
    deck = bpy.data.objects.new("RideDeck", mesh)
    bpy.context.collection.objects.link(deck)
    deck.data.materials.append(make_material("Ramp deck neutral", (0.72, 0.72, 0.72), 0.78))

    bottom = -0.12
    body_vertices = vertices + [
        (-hw, -hl, bottom), (hw, -hl, bottom),
        (-hw, hl, bottom), (hw, hl, bottom)
    ]
    body_faces = [
        (0, 2, 3, 1), (0, 4, 6, 2), (1, 3, 7, 5),
        (0, 1, 5, 4), (2, 6, 7, 3), (4, 5, 7, 6)
    ]
    body_mesh = bpy.data.meshes.new("KickerWedgeBodyMesh")
    body_mesh.from_pydata(body_vertices, [], body_faces)
    body_mesh.update()
    body = bpy.data.objects.new("RampWedgeBody", body_mesh)
    bpy.context.collection.objects.link(body)
    body.data.materials.append(make_material("Ramp body neutral", (0.24, 0.25, 0.27), 0.9))
    bpy.ops.object.select_all(action="DESELECT")
    deck.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = deck
    bpy.ops.export_scene.gltf(
        filepath=str(output_root / "ramp-kicker.glb"), export_format="GLB",
        use_selection=True, export_apply=True, export_yup=True,
        export_texcoords=True, export_normals=True, export_materials="EXPORT",
        export_cameras=False, export_lights=False
    )
    destination = output_root / "ramp-kicker.glb"
    if not destination.is_file() or destination.stat().st_size < 2048:
        raise RuntimeError("Blender ramp-kicker export failed")
    print("BLENDER_RAMP_OK", destination, "bytes=", destination.stat().st_size)

def build_bench_models(output_root: Path):
    clear_scene()
    wood = make_material("Weathered warm walnut", (0.24, 0.105, 0.045), 0.76)
    wood_light = make_material("Sun-faded walnut", (0.39, 0.205, 0.095), 0.72)
    frame = make_material("Graphite powder-coated steel", (0.075, 0.09, 0.10), 0.34, 0.72)
    edge = make_material("Brushed stainless steel", (0.48, 0.55, 0.57), 0.27, 0.86)
    bolt = make_material("Zinc plated fasteners", (0.66, 0.70, 0.70), 0.24, 0.9)

    street = bpy.data.objects.new("StreetBench_Assembly", None)
    bpy.context.collection.objects.link(street)
    street_parts = [street]
    # Canonical street bench: 1.48 m wide, seat at 0.50 m, backrest to 0.98 m.
    for index in range(5):
        x = -0.58 + index * 0.29
        material = wood if index % 2 == 0 else wood_light
        part = add_beveled_box(f"SeatSlat_{index+1:02d}", (x, 0.015, 0.505), (0.255, 0.43, 0.065), material, 0.018)
        street_parts.append(part)
    for side in (-1, 1):
        x = side * 0.48
        street_parts.append(add_beveled_box("SideFrame_Leg", (x, 0.015, 0.245), (0.065, 0.075, 0.49), frame, 0.018))
        street_parts.append(add_beveled_box("SideFrame_Foot", (x, 0.015, 0.055), (0.12, 0.54, 0.055), frame, 0.018))
        street_parts.append(add_beveled_box("Backrest_Post", (x, -0.185, 0.725), (0.065, 0.07, 0.91), frame, 0.016, (0.12, 0, 0)))
        for row in range(3):
            street_parts.append(add_cylinder("SeatBolt", (x, -0.12 + row * 0.13, 0.542), 0.012, 0.008, bolt, 12))
    for row in range(3):
        z = -0.245
        y = 0.68 + row * 0.135
        part = add_beveled_box(f"BackrestSlat_{row+1:02d}", (0.0, z, y), (1.30, 0.055, 0.095), wood if row != 1 else wood_light, 0.018)
        street_parts.append(part)
    street_parts.append(add_beveled_box("LowerCrossBrace", (0.0, 0.015, 0.25), (1.02, 0.055, 0.055), frame, 0.014))
    for obj in street_parts[1:]:
        obj.parent = street
    export_collection_as_glb(street_parts, output_root / "street-bench.glb")

    # Long grind bench: seat length runs along local +Z to match runner travel.
    grind = bpy.data.objects.new("GrindBench_Assembly", None)
    bpy.context.collection.objects.link(grind)
    grind_parts = [grind]
    for index in range(7):
        z = -1.47 + index * 0.49
        material = wood if index % 2 == 0 else wood_light
        grind_parts.append(add_beveled_box(f"GrindSeatSlat_{index+1:02d}", (0.0, z, 0.54), (0.70, 0.43, 0.075), material, 0.018))
    for z in (-1.30, 1.30):
        for side in (-1, 1):
            grind_parts.append(add_beveled_box("SteelSupportLeg", (side * 0.24, z, 0.255), (0.075, 0.075, 0.49), frame, 0.018))
        grind_parts.append(add_beveled_box("SteelFootPlate", (0.0, z, 0.055), (0.62, 0.20, 0.075), frame, 0.018))
    # Continuous stainless coping strips are the actual grindable edge.
    for side in (-1, 1):
        grind_parts.append(add_beveled_box("GrindCoping", (side * 0.365, 0.0, 0.585), (0.045, 3.36, 0.035), edge, 0.012))
    for obj in grind_parts[1:]:
        obj.parent = grind
    export_collection_as_glb(grind_parts, output_root / "grind-bench.glb")
    build_ramp_asset(output_root)
    source_path = output_root.parents[2] / "artifacts" / "bench_models.blend"
    source_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(source_path))
    print("BLENDER_BENCH_SOURCE_SAVED", source_path)


def build_road_barrier_asset(output_root: Path):
    orange = make_material("Traffic barrier safety orange", (0.88, 0.16, 0.035), 0.62)
    reflective = make_material("Barrier reflective white", (0.92, 0.94, 0.88), 0.24, 0.12)
    rubber = make_material("Barrier recycled rubber feet", (0.045, 0.055, 0.06), 0.9)
    steel = make_material("Barrier galvanized steel", (0.34, 0.39, 0.42), 0.32, 0.82)
    parts = []
    parts.append(add_beveled_box("Barrier_MainShell", (0.0, 0.0, 0.36), (2.0, 0.48, 0.62), orange, 0.065))
    parts.append(add_beveled_box("Barrier_TopRidge", (0.0, 0.0, 0.685), (1.92, 0.40, 0.055), steel, 0.025))
    for index in range(7):
        x = -0.75 + index * 0.25
        for side in (-1.0, 1.0):
            parts.append(add_beveled_box("ReflectiveStripe", (x, side * 0.247, 0.36), (0.105, 0.025, 0.52), reflective, 0.012, (0.0, 0.20, 0.0)))
    for side in (-1.0, 1.0):
        parts.append(add_beveled_box("BarrierRubberFoot", (side * 0.66, 0.0, 0.055), (0.42, 0.62, 0.11), rubber, 0.035))
        parts.append(add_beveled_box("BarrierSteelBracket", (side * 0.66, 0.0, 0.17), (0.13, 0.13, 0.24), steel, 0.02))
    export_collection_as_glb(parts, output_root / "road-barrier.glb")

def build_traffic_cone_asset(output_root: Path):
    orange = make_material("Cone safety orange", (0.95, 0.19, 0.025), 0.55)
    reflective = make_material("Cone reflective bands", (0.94, 0.95, 0.88), 0.22, 0.08)
    rubber = make_material("Cone weighted rubber base", (0.045, 0.055, 0.06), 0.92)
    parts = []
    parts.append(add_beveled_box("ConeRubberBase", (0.0, 0.0, 0.04), (0.50, 0.50, 0.08), rubber, 0.035))
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=0.22, radius2=0.035, depth=0.58, location=(0.0, 0.0, 0.37))
    cone = bpy.context.object
    cone.name = "ConeTaperedShell"
    cone.data.materials.append(orange)
    bevel = cone.modifiers.new("Soft molded plastic edges", "BEVEL")
    bevel.width = 0.008
    bevel.segments = 2
    bpy.context.view_layer.objects.active = cone
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    parts.append(cone)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.165, minor_radius=0.018, major_segments=32, minor_segments=8, location=(0.0, 0.0, 0.285))
    lower_band = bpy.context.object
    lower_band.name = "ConeReflectiveBand_Lower"
    lower_band.data.materials.append(reflective)
    parts.append(lower_band)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.105, minor_radius=0.016, major_segments=32, minor_segments=8, location=(0.0, 0.0, 0.445))
    upper_band = bpy.context.object
    upper_band.name = "ConeReflectiveBand_Upper"
    upper_band.data.materials.append(reflective)
    parts.append(upper_band)
    parts.append(add_cylinder("ConeTopCap", (0.0, 0.0, 0.665), 0.045, 0.02, orange, 20))
    export_collection_as_glb(parts, output_root / "traffic-cone.glb")


def build_street_lamp_asset(output_root: Path):
    pole = make_material("Street lamp graphite enamel", (0.065, 0.085, 0.105), 0.34, 0.82)
    steel = make_material("Street lamp brushed alloy", (0.34, 0.40, 0.43), 0.28, 0.86)
    lens = make_material("Street lamp warm LED diffuser", (1.0, 0.73, 0.42), 0.24, 0.06)
    shader = lens.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Emission Color"].default_value = (1.0, 0.48, 0.16, 1.0)
    shader.inputs["Emission Strength"].default_value = 1.35
    parts = []
    parts.append(add_cylinder("LampPole_Main", (0.0, 0.0, 1.88), 0.058, 3.72, pole, 24))
    parts.append(add_cylinder("LampBase_Foot", (0.0, 0.0, 0.055), 0.17, 0.11, steel, 24))
    parts.append(add_cylinder("LampBase_Collar", (0.0, 0.0, 0.16), 0.115, 0.12, pole, 24))
    arm = add_cylinder("LampArm_Cantilever", (-0.30, 0.0, 3.53), 0.035, 0.66, pole, 16)
    arm.rotation_euler[1] = 1.57079632679
    parts.append(arm)
    parts.append(add_beveled_box("LampHead_Housing", (-0.62, 0.0, 3.42), (0.43, 0.22, 0.14), steel, 0.045))
    parts.append(add_beveled_box("LampHead_Reflector", (-0.62, 0.0, 3.335), (0.34, 0.18, 0.035), pole, 0.025))
    parts.append(add_beveled_box("LampHead_LEDPanel", (-0.62, 0.0, 3.305), (0.29, 0.14, 0.025), lens, 0.018))
    parts.append(add_beveled_box("LampHead_TopCap", (-0.62, 0.0, 3.505), (0.39, 0.20, 0.035), pole, 0.018))
    for bolt_x in (-0.79, -0.45):
        parts.append(add_cylinder("LampHead_Bolt", (bolt_x, -0.116, 3.42), 0.018, 0.018, steel, 12))
    export_collection_as_glb(parts, output_root / "street-lamp.glb")

def build_street_cabinet_asset(output_root: Path):
    shell = make_material("Street cabinet powder-coated steel", (0.16, 0.20, 0.22), 0.58, 0.72)
    door = make_material("Street cabinet service door", (0.22, 0.29, 0.31), 0.48, 0.68)
    trim = make_material("Street cabinet galvanized trim", (0.42, 0.48, 0.50), 0.30, 0.86)
    warning = make_material("Street cabinet safety label", (0.92, 0.63, 0.12), 0.5, 0.15)
    parts = []
    parts.append(add_beveled_box("Cabinet_MainShell", (0.0, 0.0, 0.36), (0.72, 0.68, 0.58), shell, 0.045))
    parts.append(add_beveled_box("Cabinet_BasePlinth", (0.0, 0.0, 0.065), (0.76, 0.72, 0.13), trim, 0.025))
    parts.append(add_beveled_box("Cabinet_TopCover", (0.0, 0.0, 0.685), (0.78, 0.72, 0.07), trim, 0.025))
    parts.append(add_beveled_box("Cabinet_ServiceDoor", (0.0, -0.349, 0.37), (0.59, 0.025, 0.43), door, 0.018))
    for z in (0.25, 0.31, 0.37, 0.43, 0.49):
        parts.append(add_beveled_box("Cabinet_VentSlat", (0.0, -0.369, z), (0.33, 0.018, 0.018), trim, 0.006))
    for x in (-0.27, 0.27):
        for z in (0.20, 0.55):
            parts.append(add_cylinder("Cabinet_Fastener", (x, -0.372, z), 0.014, 0.012, trim, 12))
    parts.append(add_beveled_box("Cabinet_Handle", (0.225, -0.385, 0.38), (0.035, 0.035, 0.13), trim, 0.012))
    parts.append(add_beveled_box("Cabinet_WarningLabel", (-0.17, -0.37, 0.55), (0.14, 0.012, 0.045), warning, 0.006))
    for x in (-0.31, 0.31):
        parts.append(add_beveled_box("Cabinet_Hinge", (x, -0.372, 0.38), (0.045, 0.025, 0.12), trim, 0.01))
    export_collection_as_glb(parts, output_root / "street-cabinet.glb")


def build_open_trash_bin_asset(output_root: Path):
    import bmesh
    before = set(bpy.context.scene.objects)
    shell_mat = make_material("Galvanized steel barrel", (0.16, 0.22, 0.25), 0.47, 0.74)
    rim_mat = make_material("Worn zinc rolled rim", (0.49, 0.55, 0.57), 0.28, 0.86)
    band_mat = make_material("Barrel reinforcement bands", (0.10, 0.14, 0.16), 0.38, 0.78)
    interior_mat = make_material("Dark barrel interior", (0.018, 0.027, 0.032), 0.96)
    lid_mat = make_material("Loose barrel lid", (0.28, 0.34, 0.36), 0.46, 0.68)
    bottle_mat = make_material("Discarded translucent blue bottle", (0.055, 0.24, 0.31), 0.22, 0.06)
    bottle_cap_mat = make_material("Bottle cap polymer", (0.87, 0.31, 0.075), 0.42)
    can_mat = make_material("Crushed aluminium can", (0.68, 0.72, 0.70), 0.26, 0.82)
    paper_mat = make_material("Crumpled paper", (0.78, 0.73, 0.62), 0.98)
    carton_mat = make_material("Weathered cardboard", (0.49, 0.32, 0.18), 0.94)
    handle_mat = make_material("Lid handle dark steel", (0.09, 0.12, 0.13), 0.34, 0.78)

    root = bpy.data.objects.new("OpenStreetTrashBin", None)
    bpy.context.collection.objects.link(root)

    bpy.ops.mesh.primitive_cylinder_add(
        vertices=32, radius=0.22, depth=0.58,
        location=(0.0, 0.0, 0.24),
        rotation=(1.57079632679, 0.0, 0.0)
    )
    shell = bpy.context.object
    shell.name = "BinShell"
    bm = bmesh.new()
    bm.from_mesh(shell.data)
    open_cap_faces = [face for face in bm.faces if face.normal.z > 0.90]
    if not open_cap_faces:
        bm.free()
        raise RuntimeError("Trash bin shell could not identify its open mouth cap")
    bmesh.ops.delete(bm, geom=open_cap_faces, context="FACES")
    bm.to_mesh(shell.data)
    bm.free()
    shell.data.materials.append(shell_mat)
    shell_bevel = shell.modifiers.new("Rolled steel lip and edge softening", "BEVEL")
    shell_bevel.width = 0.008
    shell_bevel.segments = 2
    bpy.context.view_layer.objects.active = shell
    bpy.ops.object.modifier_apply(modifier=shell_bevel.name)

    bpy.ops.mesh.primitive_cylinder_add(
        vertices=32, radius=0.185, depth=0.012,
        location=(0.0, 0.275, 0.24),
        rotation=(1.57079632679, 0.0, 0.0)
    )
    interior = bpy.context.object
    interior.name = "BinInterior"
    interior.data.materials.append(interior_mat)

    for name, y, major, minor in [
        ("BinOpenRim", -0.285, 0.211, 0.021),
        ("BinReinforcementBand_A", 0.105, 0.215, 0.010),
        ("BinReinforcementBand_B", -0.095, 0.215, 0.010),
    ]:
        bpy.ops.mesh.primitive_torus_add(
            major_radius=major, minor_radius=minor,
            major_segments=32, minor_segments=10,
            location=(0.0, y, 0.24),
            rotation=(1.57079632679, 0.0, 0.0)
        )
        detail = bpy.context.object
        detail.name = name
        detail.data.materials.append(rim_mat if name == "BinOpenRim" else band_mat)

    lid_group = bpy.data.objects.new("BinLid_00", None)
    bpy.context.collection.objects.link(lid_group)
    lid_group.location = (0.34, -0.34, 0.025)
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=32, radius=0.235, depth=0.035,
        location=(0.34, -0.34, 0.025)
    )
    lid_disk = bpy.context.object
    lid_disk.name = "LidDisk"
    lid_disk.data.materials.append(lid_mat)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    lid_disk.parent = lid_group
    lid_disk.location = (0.0, 0.0, 0.0)
    lid_bevel = lid_disk.modifiers.new("Pressed lid rolled edge", "BEVEL")
    lid_bevel.width = 0.009
    lid_bevel.segments = 3
    bpy.context.view_layer.objects.active = lid_disk
    bpy.ops.object.modifier_apply(modifier=lid_bevel.name)

    lid_handle = add_beveled_box(
        "LidHandle", (0.34, -0.34, 0.053),
        (0.095, 0.075, 0.035), handle_mat, 0.012
    )
    lid_handle.parent = lid_group
    lid_handle.location = (0.0, 0.0, 0.028)

    trash_group = bpy.data.objects.new("BinTrash_00", None)
    bpy.context.collection.objects.link(trash_group)
    # Bottle body, shoulder, neck and cap form one recognizable discarded prop.
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=20, radius=0.046, depth=0.145,
        location=(-0.075, -0.145, 0.285),
        rotation=(1.57079632679, 0.0, -0.16)
    )
    bottle_body = bpy.context.object
    bottle_body.name = "DiscardedBottle_Body"
    bottle_body.data.materials.append(bottle_mat)
    bottle_body.parent = trash_group
    bpy.ops.mesh.primitive_cone_add(
        vertices=20, radius1=0.046, radius2=0.022, depth=0.045,
        location=(-0.075, -0.145, 0.382),
        rotation=(1.57079632679, 0.0, -0.16)
    )
    bottle_shoulder = bpy.context.object
    bottle_shoulder.name = "DiscardedBottle_Shoulder"
    bottle_shoulder.data.materials.append(bottle_mat)
    bottle_shoulder.parent = trash_group
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=16, radius=0.019, depth=0.045,
        location=(-0.075, -0.145, 0.418),
        rotation=(1.57079632679, 0.0, -0.16)
    )
    bottle_neck = bpy.context.object
    bottle_neck.name = "DiscardedBottle_Neck"
    bottle_neck.data.materials.append(bottle_mat)
    bottle_neck.parent = trash_group
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=16, radius=0.023, depth=0.018,
        location=(-0.075, -0.145, 0.449),
        rotation=(1.57079632679, 0.0, -0.16)
    )
    bottle_cap = bpy.context.object
    bottle_cap.name = "DiscardedBottle_Cap"
    bottle_cap.data.materials.append(bottle_cap_mat)
    bottle_cap.parent = trash_group

    bpy.ops.mesh.primitive_cylinder_add(
        vertices=24, radius=0.038, depth=0.105,
        location=(0.105, -0.095, 0.19),
        rotation=(1.57079632679, 0.0, 0.22)
    )
    can = bpy.context.object
    can.name = "DiscardedCan"
    can.data.materials.append(can_mat)
    can.parent = trash_group
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.032, minor_radius=0.004,
        major_segments=24, minor_segments=8,
        location=(0.105, -0.095, 0.245),
        rotation=(1.57079632679, 0.0, 0.22)
    )
    can_rim = bpy.context.object
    can_rim.name = "DiscardedCan_Rim"
    can_rim.data.materials.append(rim_mat)
    can_rim.parent = trash_group

    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=2, radius=1.0,
        location=(0.065, -0.18, 0.315)
    )
    paper = bpy.context.object
    paper.name = "CrumpledPaper"
    paper.scale = (0.075, 0.048, 0.036)
    paper.data.materials.append(paper_mat)
    for poly in paper.data.polygons:
        poly.use_smooth = True
    paper.parent = trash_group

    carton = add_beveled_box(
        "FlattenedCarton", (-0.02, -0.12, 0.20),
        (0.12, 0.085, 0.10), carton_mat, 0.009,
        (0.12, 0.30, -0.16)
    )
    carton.parent = trash_group
    carton.location = (-0.02, -0.12, 0.20)

    cup = add_beveled_box(
        "PaperCup", (0.04, -0.10, 0.36),
        (0.082, 0.055, 0.04), paper_mat, 0.008,
        (0.32, -0.24, -0.18)
    )
    cup.parent = trash_group
    cup.location = (0.04, -0.10, 0.36)

    # Parent all loose barrel components under a clean imported scene root.
    parts = list(set(bpy.context.scene.objects) - before)
    for obj in parts:
        if obj not in (root, lid_group, trash_group) and obj.parent is None:
            obj.parent = root
    lid_group.parent = root
    trash_group.parent = root
    export_collection_as_glb(parts, output_root / "street-trash-bin.glb")
    source_dir = output_root.parents[2] / "artifacts"
    source_dir.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(source_dir / "street_trash_bin.blend"))
    print("BLENDER_TRASH_BIN_OK", "parts=", len(parts))

def build_building_shell_asset(output_root: Path):
    masonry = make_material("Urban facade warm mineral render", (0.34, 0.31, 0.27), 0.88, 0.0)
    stone = make_material("Facade cut stone trim", (0.56, 0.51, 0.43), 0.72, 0.0)
    dark = make_material("Facade recessed shadow joints", (0.105, 0.12, 0.13), 0.92, 0.0)
    metal = make_material("Facade balcony and roof metal", (0.12, 0.16, 0.18), 0.42, 0.72)
    parts = []
    # Main building volume: 4.24 m deep, 30 m long, 7.2 m high.
    parts.append(add_beveled_box("BuildingShell_MasonryCore", (0.0, 0.0, 3.60), (4.24, 30.0, 7.20), masonry, 0.035))
    # Deep plinth and four continuous horizontal string courses.
    parts.append(add_beveled_box("BuildingShell_StonePlinth", (2.115, 0.0, 0.34), (0.13, 30.08, 0.42), stone, 0.035))
    for z in (2.42, 4.78, 7.02):
        parts.append(add_beveled_box("BuildingShell_StringCourse", (2.13, 0.0, z), (0.16, 30.10, 0.13), stone, 0.025))
    # Vertical facade piers frame the window bays without covering their openings.
    for y in (-14.5, -11.5, -4.5, 2.5, 9.5, 14.5):
        parts.append(add_beveled_box("BuildingShell_Pilaster", (2.115, y, 3.60), (0.16, 0.18, 7.05), stone, 0.025))
        parts.append(add_beveled_box("BuildingShell_PilasterBase", (2.18, y, 0.48), (0.20, 0.32, 0.30), stone, 0.025))
        parts.append(add_beveled_box("BuildingShell_PilasterCap", (2.18, y, 6.78), (0.20, 0.32, 0.30), stone, 0.025))
    # Recessed dark service bays and metal louvres on the end return.
    for y in (-14.6, 14.6):
        parts.append(add_beveled_box("BuildingShell_EndReturnTrim", (0.0, y, 3.58), (4.28, 0.16, 7.16), stone, 0.025))
    # Eight genuinely modeled street-facing windows: inset glazing, four-sided
    # frames, cross muntins, stone sills and projecting lintels.
    glass = make_material("Urban window smoked blue glass", (0.055, 0.12, 0.15), 0.19, 0.22)
    frame = make_material("Urban window dark anodized frame", (0.10, 0.14, 0.16), 0.38, 0.74)
    for window_y in (13.0, 6.0, -1.0, -8.0):
        for window_z in (1.45, 3.75):
            parts.append(add_beveled_box("BuildingWindow_Glass", (2.165, window_y, window_z), (0.035, 0.72, 0.68), glass, 0.012))
            for offset in (-0.43, 0.43):
                parts.append(add_beveled_box("BuildingWindow_FrameVertical", (2.205, window_y + offset, window_z), (0.12, 0.09, 0.88), frame, 0.018))
            for offset in (-0.395, 0.395):
                parts.append(add_beveled_box("BuildingWindow_FrameHorizontal", (2.205, window_y, window_z + offset), (0.12, 0.92, 0.09), frame, 0.018))
            parts.append(add_beveled_box("BuildingWindow_MuntinVertical", (2.215, window_y, window_z), (0.055, 0.045, 0.66), stone, 0.012))
            parts.append(add_beveled_box("BuildingWindow_MuntinHorizontal", (2.215, window_y, window_z), (0.055, 0.72, 0.045), stone, 0.012))
            parts.append(add_beveled_box("BuildingWindow_StoneSill", (2.205, window_y, window_z - 0.49), (0.19, 1.05, 0.075), stone, 0.018))
            parts.append(add_beveled_box("BuildingWindow_StoneLintel", (2.195, window_y, window_z + 0.49), (0.15, 1.02, 0.075), stone, 0.018))
    # Roof parapet, coping and subtle service-side metal coping.
    parts.append(add_beveled_box("BuildingShell_RoofParapet", (2.12, 0.0, 7.17), (0.20, 30.0, 0.22), masonry, 0.025))
    parts.append(add_beveled_box("BuildingShell_RoofCoping", (2.17, 0.0, 7.30), (0.28, 30.12, 0.08), metal, 0.018))
    export_collection_as_glb(parts, output_root / "building-shell.glb")
    print("BLENDER_BUILDING_SHELL_OK meshes=", len(parts))

def save_blender_source(output_root: Path):
    source_path = output_root.parents[2] / "artifacts" / "bench_models.blend"
    source_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(source_path))
    print("BLENDER_SOURCE_SAVED", source_path)


def render_contact_sheet(output_root: Path):
    from mathutils import Matrix, Vector
    clear_scene()
    asset_paths = sorted(output_root.glob("*.glb"))
    if len(asset_paths) != 23:
        raise RuntimeError(f"Expected 23 processed GLBs, found {len(asset_paths)}")

    scene = bpy.context.scene
    columns = 5
    spacing = 3.8
    center_offset = (columns - 1) * spacing * 0.5
    for index, asset_path in enumerate(asset_paths):
        before = set(scene.objects)
        bpy.ops.import_scene.gltf(filepath=str(asset_path))
        imported = [obj for obj in scene.objects if obj not in before]
        meshes = [obj for obj in imported if obj.type == "MESH"]
        if not meshes:
            raise RuntimeError(f"Contact preview has no mesh objects: {asset_path.name}")

        corners = []
        for obj in meshes:
            corners.extend(obj.matrix_world @ Vector(corner) for corner in obj.bound_box)
        minimum = Vector((
            min(v.x for v in corners),
            min(v.y for v in corners),
            min(v.z for v in corners)
        ))
        maximum = Vector((
            max(v.x for v in corners),
            max(v.y for v in corners),
            max(v.z for v in corners)
        ))
        center = (minimum + maximum) * 0.5
        dimensions = maximum - minimum
        scale = 2.15 / max(dimensions.x, dimensions.y, dimensions.z, 0.001)

        root = bpy.data.objects.new(f"Asset_{asset_path.stem}", None)
        scene.collection.objects.link(root)
        cell_x = (index % columns) * spacing - center_offset
        row = index // columns
        cell_y = (2 - row) * spacing
        root.scale = (scale, scale, scale)
        root.location = (
            cell_x - center.x * scale,
            cell_y - center.y * scale,
            -minimum.z * scale
        )
        for obj in imported:
            original_matrix = obj.matrix_world.copy()
            obj.parent = root
            obj.matrix_parent_inverse = Matrix.Identity(4)
            obj.matrix_basis = original_matrix

        bpy.ops.object.text_add(location=(cell_x, cell_y - 1.35, 0.015))
        label = bpy.context.object
        label.name = f"Label_{asset_path.stem}"
        label.data.body = asset_path.stem.replace("-", " ").upper()
        label.data.size = 0.24
        label.data.align_x = "CENTER"
        label.data.extrude = 0.001

    bpy.ops.mesh.primitive_plane_add(size=24.0, location=(0.0, 0.0, -0.045))
    ground = bpy.context.object
    ground.name = "ContactSheetGround"
    ground_material = bpy.data.materials.new("Neutral contact sheet ground")
    ground_material.diffuse_color = (0.075, 0.095, 0.11, 1.0)
    ground_material.use_nodes = True
    ground_shader = ground_material.node_tree.nodes.get("Principled BSDF")
    ground_shader.inputs["Base Color"].default_value = (0.075, 0.095, 0.11, 1.0)
    ground_shader.inputs["Roughness"].default_value = 0.92
    ground.data.materials.append(ground_material)

    bpy.ops.object.camera_add(location=(0.0, -26.0, 42.0))
    camera = bpy.context.object
    camera.name = "AssetContactSheetCamera"
    target = Vector((0.0, 0.0, 0.3))
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 23.5
    scene.camera = camera

    bpy.ops.object.light_add(type="AREA", location=(0.0, -9.0, 18.0))
    key = bpy.context.object
    key.data.energy = 2600
    key.data.shape = "DISK"
    key.data.size = 13.0
    bpy.ops.object.light_add(type="AREA", location=(11.0, 10.0, 13.0))
    fill = bpy.context.object
    fill.data.energy = 1500
    fill.data.size = 10.0

    # Use CPU Cycles for deterministic headless rendering. EEVEE requires
    # an EGL/OpenGL context, which GitHub-hosted headless runners do not expose.
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1800
    scene.render.resolution_y = 1500
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(output_root.parents[2] / "artifacts" / "asset-contact-sheet.png")
    scene.render.film_transparent = False
    scene.world.color = (0.12, 0.12, 0.12)
    artifact_dir = output_root.parents[2] / "artifacts"
    artifact_dir.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(artifact_dir / "neon_push_art_library.blend"))
    bpy.ops.render.render(write_still=True)
    preview_path = Path(scene.render.filepath)
    if not preview_path.is_file() or preview_path.stat().st_size < 50000:
        raise RuntimeError("Blender art contact sheet was not rendered")
    print("BLENDER_CONTACT_SHEET_OK", preview_path, "bytes=", preview_path.stat().st_size)

def main():
    argv = args_after_separator()
    if len(argv) != 2:
        raise SystemExit("usage: blender --background --python process_skatepark_assets.py -- <source-dir> <output-dir>")
    source_root, output_root = map(Path, argv)
    names = [
        "rail-low", "rail-high", "rail-slope", "rail-curve",
        "steps", "half-pipe", "obstacle-box", "obstacle-end",
        "obstacle-middle", "structure-platform", "structure-wood",
        "bowl-corner-inner", "bowl-corner-outer", "bowl-side",
    ]
    for name in names:
        source = source_root / f"{name}.glb"
        if not source.is_file():
            raise FileNotFoundError(source)
        process_asset(source, output_root / f"{name}.glb")
    build_bench_models(output_root)
    build_road_barrier_asset(output_root)
    build_traffic_cone_asset(output_root)
    build_street_lamp_asset(output_root)
    build_street_cabinet_asset(output_root)
    build_open_trash_bin_asset(output_root)
    build_building_shell_asset(output_root)
    save_blender_source(output_root)
    render_contact_sheet(output_root)
    print(f"BLENDER_BATCH_OK assets={len(names) + 9} version={bpy.app.version_string}")

if __name__ == "__main__":
    main()
