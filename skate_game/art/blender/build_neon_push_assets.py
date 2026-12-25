#!/usr/bin/env python3
"""Build the NEON PUSH Blender source scene and Godot-ready GLB assets.

Run from the repository root:
  blender --background --factory-startup --python skate_game/art/blender/build_neon_push_assets.py -- --output-root skate_game
"""
import argparse
import json
import math
import os
import sys
from mathutils import Vector

import bpy


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--output-root", default="skate_game")
    return parser.parse_args(argv)


ARGS = parse_args()
ROOT = os.path.abspath(ARGS.output_root)
ASSET_DIR = os.path.join(ROOT, "assets")
ART_DIR = os.path.join(ROOT, "art")
ENV_DIR = os.path.join(ASSET_DIR, "environment")
os.makedirs(ASSET_DIR, exist_ok=True)
os.makedirs(ART_DIR, exist_ok=True)
os.makedirs(ENV_DIR, exist_ok=True)


def ensure_object_mode():
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")


def clear_scene():
    ensure_object_mode()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.collections,):
        for block in list(datablocks):
            if block.name != "Collection":
                try:
                    datablocks.remove(block)
                except RuntimeError:
                    pass
    scene = bpy.context.scene


def make_collection(name):
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    return collection


def move_to_collection(obj, collection):
    for old in list(obj.users_collection):
        old.objects.unlink(obj)
    collection.objects.link(obj)
    return obj


def mat(name, color, roughness=0.72, metallic=0.0, transmission=0.0):
    material = bpy.data.materials.get(name)
    if material is None:
        material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if "Transmission" in bsdf.inputs:
            bsdf.inputs["Transmission"].default_value = transmission
    return material


M = {
    "hoodie": mat("FABRIC | burnt coral technical hoodie", (0.34, 0.105, 0.082), 0.91),
    "hoodie_dark": mat("FABRIC | shadow panels", (0.16, 0.055, 0.052), 0.94),
    "pants": mat("FABRIC | graphite cargo twill", (0.075, 0.095, 0.11), 0.93),
    "pants_trim": mat("FABRIC | slate seam", (0.19, 0.23, 0.24), 0.88),
    "skin": mat("SKIN | warm neutral", (0.54, 0.31, 0.22), 0.72),
    "skin_shadow": mat("SKIN | detail", (0.30, 0.13, 0.10), 0.82),
    "hair": mat("HAIR | espresso", (0.045, 0.025, 0.021), 0.9),
    "hair_light": mat("HAIR | warm highlights", (0.13, 0.065, 0.038), 0.88),
    "shoe": mat("SHOE | off-white leather", (0.72, 0.68, 0.58), 0.72),
    "shoe_dark": mat("SHOE | charcoal rubber", (0.035, 0.043, 0.047), 0.96),
    "shoe_accent": mat("SHOE | coral stitching", (0.72, 0.21, 0.15), 0.8),
    "metal": mat("METAL | brushed aluminium", (0.42, 0.48, 0.50), 0.32, 0.78),
    "steel_dark": mat("METAL | dark powder coat", (0.075, 0.095, 0.105), 0.44, 0.66),
    "rubber": mat("RUBBER | charcoal urethane", (0.055, 0.065, 0.068), 0.88),
    "wheel": mat("URETHANE | aged ivory", (0.77, 0.72, 0.62), 0.54),
    "grip": mat("GRIPTAPE | fine black grit", (0.025, 0.031, 0.034), 0.98),
    "maple": mat("WOOD | laminated maple", (0.55, 0.33, 0.18), 0.56),
    "deck_graphic": mat("GRAPHIC | oxblood enamel", (0.40, 0.07, 0.09), 0.42),
    "deck_cream": mat("GRAPHIC | warm cream", (0.91, 0.72, 0.48), 0.5),
    "concrete": mat("CONCRETE | warm skatepark", (0.42, 0.43, 0.41), 0.94),
    "brick": mat("MASONRY | kiln-fired red brick", (0.32, 0.16, 0.12), 0.91),
    "concrete_light": mat("CONCRETE | coping edge", (0.59, 0.59, 0.55), 0.88),
    "asphalt": mat("ASPHALT | dark aggregate", (0.11, 0.13, 0.14), 0.98),
    "wood": mat("WOOD | weathered cedar", (0.31, 0.20, 0.12), 0.88),
    "wood_light": mat("WOOD | sunlit grain", (0.54, 0.36, 0.20), 0.86),
    "glass": mat("GLASS | blue smoked", (0.12, 0.25, 0.29), 0.16, 0.08, 0.28),
    "foliage": mat("FOLIAGE | deep green", (0.075, 0.20, 0.13), 0.92),
    "foliage_light": mat("FOLIAGE | sunlit green", (0.20, 0.34, 0.18), 0.9),
    "paint_yellow": mat("PAINT | safety yellow", (0.91, 0.58, 0.12), 0.68),
    "paint_teal": mat("PAINT | oxidised teal", (0.07, 0.29, 0.28), 0.8),
    "paint_coral": mat("PAINT | faded coral", (0.69, 0.19, 0.16), 0.8),
    "container": mat("STEEL | shipping container blue", (0.075, 0.17, 0.22), 0.82, 0.25),
    "container_rib": mat("STEEL | raised corrugation", (0.12, 0.25, 0.29), 0.7, 0.34),
}


def set_material(obj, material):
    if material:
        obj.data.materials.clear()
        obj.data.materials.append(material)
    return obj


def add_weight(obj, bone_name):
    if bone_name:
        group = obj.vertex_groups.get(bone_name) or obj.vertex_groups.new(name=bone_name)
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    return obj


def finish_primitive(obj, name, material, collection=None, bone=None, bevel=0.0, smooth=False):
    ensure_object_mode()
    obj.name = name
    if material:
        set_material(obj, material)
    if bevel > 0 and obj.type == "MESH":
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        modifier = obj.modifiers.new("Soft manufactured edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 3
        modifier.profile = 0.5
        modifier.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    if obj.type == "MESH":
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if smooth:
            for polygon in obj.data.polygons:
                polygon.use_smooth = True
        add_weight(obj, bone)
    if collection:
        move_to_collection(obj, collection)
    return obj


def sphere(name, center, radii, material, collection=None, bone=None, segments=20, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=center)
    obj = bpy.context.object
    obj.scale = radii
    return finish_primitive(obj, name, material, collection, bone, smooth=True)


def cube(name, center, size, material, collection=None, bone=None, bevel=0.015):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center)
    obj = bpy.context.object
    obj.dimensions = size
    return finish_primitive(obj, name, material, collection, bone, bevel=bevel)


def cylinder(name, center, radius, depth, material, collection=None, bone=None, rotation=None, vertices=24, bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=center)
    obj = bpy.context.object
    if rotation is not None:
        obj.rotation_euler = rotation
    return finish_primitive(obj, name, material, collection, bone, bevel=bevel, smooth=True)


def between(name, start, end, radius, material, collection=None, bone=None, vertices=16):
    a, b = Vector(start), Vector(end)
    direction = b - a
    if direction.length < 0.0001:
        return None
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=direction.length, location=(a + b) * 0.5)
    obj = bpy.context.object
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = direction.to_track_quat("Z", "Y")
    return finish_primitive(obj, name, material, collection, bone, smooth=True)


def parent_preserve_world(obj, parent):
    world = obj.matrix_world.copy()
    obj.parent = parent
    obj.matrix_parent_inverse = parent.matrix_world.inverted()
    obj.matrix_world = world
    return obj


def make_armature(name, collection, bones):
    data = bpy.data.armatures.new(name + "_Skeleton")
    arm = bpy.data.objects.new(name, data)
    collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for existing in list(data.edit_bones):
        data.edit_bones.remove(existing)
    made = {}
    for bone_name, head, tail, parent_name in bones:
        bone = data.edit_bones.new(bone_name)
        bone.head = head
        bone.tail = tail
        bone.use_deform = True
        if parent_name and parent_name in made:
            bone.parent = made[parent_name]
            bone.use_connect = False
        made[bone_name] = bone
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.select_set(False)
    return arm


def add_rig_proxy_mesh(rig, collection, bone_name, object_name):
    # A millimetre-scale skinned proxy makes the source hierarchy a true glTF
    # skin, so Godot imports it as Skeleton3D even though the source is hidden.
    proxy = sphere(object_name, (0.0, 0.0, 0.0), (0.006, 0.006, 0.006),
                   M["hair"], collection, bone_name, segments=8, rings=6)
    proxy.parent = rig
    proxy.parent_type = "OBJECT"
    proxy.matrix_parent_inverse = rig.matrix_world.inverted()
    modifier = proxy.modifiers.new("Source rig skin", "ARMATURE")
    modifier.object = rig
    return proxy


def create_character():
    collection = make_collection("01 | HERO CHARACTER - skinned production mesh")
    bones = [
        ("Hips", (0, 0.88, 0), (0, 1.00, 0), None),
        ("Spine", (0, 1.00, 0), (0, 1.15, 0), "Hips"),
        ("Spine1", (0, 1.15, 0), (0, 1.33, 0), "Spine"),
        ("Spine2", (0, 1.33, 0), (0, 1.46, 0), "Spine1"),
        ("Neck", (0, 1.46, 0), (0, 1.54, 0), "Spine2"),
        ("Head", (0, 1.54, 0), (0, 1.70, 0), "Neck"),
        ("LeftShoulder", (-0.16, 1.40, 0), (-0.28, 1.38, 0), "Spine2"),
        ("LeftArm", (-0.28, 1.38, 0), (-0.41, 1.17, 0), "LeftShoulder"),
        ("LeftForeArm", (-0.41, 1.17, 0), (-0.47, 0.98, 0), "LeftArm"),
        ("LeftHand", (-0.47, 0.98, 0), (-0.49, 0.88, -0.015), "LeftForeArm"),
        ("RightShoulder", (0.16, 1.40, 0), (0.28, 1.38, 0), "Spine2"),
        ("RightArm", (0.28, 1.38, 0), (0.41, 1.17, 0), "RightShoulder"),
        ("RightForeArm", (0.41, 1.17, 0), (0.47, 0.98, 0), "RightArm"),
        ("RightHand", (0.47, 0.98, 0), (0.49, 0.88, -0.015), "RightForeArm"),
        ("LeftUpLeg", (-0.10, 0.90, 0), (-0.12, 0.52, 0), "Hips"),
        ("LeftLeg", (-0.12, 0.52, 0), (-0.14, 0.14, 0), "LeftUpLeg"),
        ("LeftFoot", (-0.14, 0.14, 0), (-0.14, 0.09, -0.18), "LeftLeg"),
        ("LeftToeBase", (-0.14, 0.09, -0.18), (-0.14, 0.09, -0.29), "LeftFoot"),
        ("RightUpLeg", (0.10, 0.90, 0), (0.12, 0.52, 0), "Hips"),
        ("RightLeg", (0.12, 0.52, 0), (0.14, 0.14, 0), "RightUpLeg"),
        ("RightFoot", (0.14, 0.14, 0), (0.14, 0.09, -0.18), "RightLeg"),
        ("RightToeBase", (0.14, 0.09, -0.18), (0.14, 0.09, -0.29), "RightFoot"),
    ]
    rig = make_armature("NEON_PUSH_Skater_Rig", collection, bones)
    parts = []

    def add_s(name, center, radii, material, bone):
        parts.append(sphere(name, center, radii, material, collection, bone))

    def add_c(name, center, size, material, bone, bevel=0.01):
        parts.append(cube(name, center, size, material, collection, bone, bevel))

    def add_seg(name, a, b, radius, material, bone, depth_scale=1.0):
        mid = (Vector(a) + Vector(b)) * 0.5
        length = (Vector(b) - Vector(a)).length
        obj = sphere(name, mid, (radius, length * 0.58 + radius * 0.42, radius * depth_scale), material, collection, bone)
        # Rotate the elongated mesh around its own joint-centred origin so
        # sleeves and trouser segments follow the actual bone direction.
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = (Vector(b) - Vector(a)).to_track_quat("Y", "Z")
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
        return obj

    # Layered hoodie torso, with a forward chest and a dropped hem.
    add_s("Hoodie | hem", (0, 1.015, 0.015), (0.195, 0.145, 0.116), M["hoodie_dark"], "Hips")
    add_s("Hoodie | body", (0, 1.235, 0.0), (0.218, 0.255, 0.128), M["hoodie"], "Spine1")
    add_s("Hoodie | shoulder yoke", (0, 1.405, 0.008), (0.229, 0.12, 0.122), M["hoodie"], "Spine2")
    add_s("Hoodie | hood volume", (0, 1.47, 0.075), (0.155, 0.105, 0.095), M["hoodie_dark"], "Spine2")
    add_s("Hoodie | collar", (0, 1.465, -0.008), (0.105, 0.055, 0.112), M["hoodie_dark"], "Spine2")

    # Sleeves, articulated forearms and hands.
    for side, prefix, shoulder, elbow, wrist, hand in [
        (-1, "L", (-0.20, 1.39, 0), (-0.36, 1.20, -0.005), (-0.46, 0.99, -0.025), (-0.48, 0.91, -0.035)),
        (1, "R", (0.20, 1.39, 0), (0.36, 1.20, -0.005), (0.46, 0.99, -0.025), (0.48, 0.91, -0.035)),
    ]:
        arm_bone = "LeftArm" if side < 0 else "RightArm"
        fore_bone = "LeftForeArm" if side < 0 else "RightForeArm"
        hand_bone = "LeftHand" if side < 0 else "RightHand"
        add_s(prefix + " | shoulder cap", shoulder, (0.105, 0.112, 0.112), M["hoodie"], "Spine2")
        add_seg(prefix + " | hoodie sleeve", shoulder, elbow, 0.085, M["hoodie"], arm_bone)
        add_s(prefix + " | elbow fold", elbow, (0.078, 0.080, 0.082), M["hoodie_dark"], fore_bone)
        add_seg(prefix + " | forearm", elbow, wrist, 0.067, M["hoodie"], fore_bone)
        add_s(prefix + " | cuff", wrist, (0.071, 0.044, 0.074), M["hoodie_dark"], hand_bone)
        add_s(prefix + " | hand", hand, (0.061, 0.079, 0.046), M["skin"], hand_bone)

    # Relaxed, slightly tapered cargo trousers with articulated knees.
    for side, prefix in [(-1, "L"), (1, "R")]:
        sign = float(side)
        upper = "LeftUpLeg" if side < 0 else "RightUpLeg"
        lower = "LeftLeg" if side < 0 else "RightLeg"
        foot = "LeftFoot" if side < 0 else "RightFoot"
        toe = "LeftToeBase" if side < 0 else "RightToeBase"
        hip = (sign * 0.105, 0.82, 0.018)
        knee = (sign * 0.12, 0.51, 0.005)
        ankle = (sign * 0.14, 0.15, -0.015)
        add_s(prefix + " | hip volume", (sign * 0.105, 0.865, 0.008), (0.12, 0.13, 0.122), M["pants"], "Hips")
        add_seg(prefix + " | cargo thigh", hip, knee, 0.102, M["pants"], upper, 0.92)
        add_s(prefix + " | knee panel", knee, (0.091, 0.078, 0.098), M["pants_trim"], lower)
        add_seg(prefix + " | lower trouser", knee, ankle, 0.076, M["pants"], lower, 0.94)
        add_s(prefix + " | ankle cuff", ankle, (0.078, 0.052, 0.084), M["pants_trim"], foot)
        # External cargo pocket is deliberately shallow to avoid silhouette bulk.
        add_c(prefix + " | cargo pocket", (sign * 0.195, 0.65, -0.015), (0.035, 0.16, 0.105), M["pants_trim"], upper, 0.012)
        add_c(prefix + " | pocket flap", (sign * 0.197, 0.733, -0.015), (0.038, 0.035, 0.11), M["pants"], upper, 0.008)
        add_s(prefix + " | sneaker upper", (sign * 0.14, 0.105, -0.115), (0.104, 0.082, 0.177), M["shoe"], foot)
        add_s(prefix + " | sneaker toe", (sign * 0.14, 0.105, -0.225), (0.103, 0.074, 0.085), M["shoe"], toe)
        add_c(prefix + " | rubber sole", (sign * 0.14, 0.035, -0.145), (0.212, 0.035, 0.30), M["shoe_dark"], foot, 0.014)
        add_s(prefix + " | heel panel", (sign * 0.14, 0.112, 0.018), (0.092, 0.070, 0.060), M["shoe_accent"], foot)
        # Laces and eyelets are small but add scale cues in the close gameplay camera.
        for lace in range(3):
            y = 0.143 + lace * 0.018
            z = -0.16 + lace * 0.035
            add_c(prefix + " | lace %d" % lace, (sign * 0.14, y, z), (0.115, 0.008, 0.014), M["shoe_dark"], foot, 0.003)

    # Neck, face, ears and a deliberately visible hair silhouette (no helmet).
    add_s("Neck | skin", (0, 1.505, 0.012), (0.066, 0.092, 0.068), M["skin"], "Neck")
    add_s("Head | face", (0, 1.605, -0.004), (0.132, 0.158, 0.119), M["skin"], "Head")
    add_s("Hair | crown", (0, 1.714, 0.018), (0.132, 0.071, 0.12), M["hair"], "Head")
    add_s("Hair | fringe", (0, 1.682, -0.085), (0.115, 0.050, 0.066), M["hair"], "Head")
    for side in [-1, 1]:
        add_s("Hair | side lock", (side * 0.112, 1.625, 0.005), (0.038, 0.105, 0.055), M["hair"], "Head")
        add_s("Ear | skin", (side * 0.132, 1.605, 0.006), (0.026, 0.043, 0.031), M["skin"], "Head")
        add_s("Eye | dark", (side * 0.048, 1.619, -0.113), (0.012, 0.015, 0.008), M["hair"], "Head")
        add_s("Brow | dark", (side * 0.049, 1.646, -0.110), (0.026, 0.007, 0.008), M["hair"], "Head")
    add_s("Nose | skin", (0, 1.579, -0.128), (0.021, 0.033, 0.026), M["skin"], "Head")
    add_s("Mouth | shadow", (0, 1.548, -0.117), (0.027, 0.006, 0.006), M["skin_shadow"], "Head")
    # Hoodie zipper, pocket, drawstrings and restrained branding.
    add_c("Hoodie | front zipper", (0, 1.245, -0.132), (0.008, 0.30, 0.008), M["metal"], "Spine1", 0.002)
    add_c("Hoodie | kangaroo pocket", (0, 1.12, -0.125), (0.19, 0.075, 0.018), M["hoodie_dark"], "Spine1", 0.012)
    for side in [-1, 1]:
        between("Hoodie | drawstring", (side * 0.045, 1.39, -0.112), (side * 0.050, 1.235, -0.135), 0.004, M["deck_cream"], collection)
        add_s("Hoodie | drawstring tip", (side * 0.05, 1.228, -0.136), (0.008, 0.018, 0.008), M["deck_cream"], "Spine1")
    add_c("Hoodie | chest label", (0.12, 1.34, -0.126), (0.055, 0.028, 0.009), M["deck_cream"], "Spine2", 0.002)

    # Join deforming pieces into a single skinned draw call; material slots and weights are preserved.
    ensure_object_mode()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "Skater_Body_Skinned"
    body.data.name = "Skater_Body_Mesh"
    body.parent = rig
    arm_mod = body.modifiers.new("Skater Armature Deform", "ARMATURE")
    arm_mod.object = rig
    body["art_role"] = "Production skinned skater mesh; Mixamo-compatible canonical bone names"
    rig["art_role"] = "22-bone gameplay skeleton"
    rig.select_set(False)
    return rig, body, collection


def create_board():
    collection = make_collection("02 | SKATEBOARD - detailed hard-surface model")
    root = bpy.data.objects.new("SkateboardRoot", None)
    collection.objects.link(root)
    root.empty_display_type = "PLAIN_AXES"
    root.empty_display_size = 0.12

    # Concave maple deck with kicktails and rounded nose/tail silhouette.
    stations = 28
    across = 7
    verts = []
    top_count = stations * across
    for layer in range(2):
        for i in range(stations):
            t = -1.0 + 2.0 * i / (stations - 1)
            z = t * 0.415
            width = 0.112 * (0.82 + 0.18 * math.cos(abs(t) * math.pi * 0.5))
            kick = 0.072 * max(0.0, (abs(t) - 0.72) / 0.28) ** 2
            for j in range(across):
                u = -1.0 + 2.0 * j / (across - 1)
                x = u * width
                concave = 0.010 * (u * u)
                y_top = 0.018 + concave + kick
                y = y_top if layer == 0 else y_top - 0.018
                verts.append((x, y, z))
    faces = []
    material_ids = []
    for i in range(stations - 1):
        for j in range(across - 1):
            a = i * across + j
            faces.append((a, a + 1, a + across + 1, a + across))
            material_ids.append(1)
            b = top_count + a
            faces.append((b, b + across, b + across + 1, b + 1))
            material_ids.append(0)
        left_top = i * across
        right_top = i * across + across - 1
        faces.append((left_top, top_count + left_top, top_count + left_top + across, left_top + across))
        material_ids.append(0)
        faces.append((right_top, right_top + across, top_count + right_top + across, top_count + right_top))
        material_ids.append(0)
    for j in range(across - 1):
        faces.append((j, top_count + j, top_count + j + 1, j + 1))
        material_ids.append(0)
        a = (stations - 1) * across + j
        faces.append((a, a + 1, top_count + a + 1, top_count + a))
        material_ids.append(0)
    mesh = bpy.data.meshes.new("MapleDeck_ConcaveMesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(M["maple"])
    mesh.materials.append(M["grip"])
    deck = bpy.data.objects.new("Deck_Maple_Concave", mesh)
    collection.objects.link(deck)
    for polygon, material_index in zip(mesh.polygons, material_ids):
        polygon.material_index = material_index
        polygon.use_smooth = False
    parent_preserve_world(deck, root)

    # Underside colour blocks and pinstripe graphic.
    graphic = cube("Deck graphic | central panel", (0, -0.006, 0), (0.142, 0.007, 0.40), M["deck_graphic"], collection, bevel=0.018)
    parent_preserve_world(graphic, root)
    stripe = cube("Deck graphic | cream pinstripe", (0, -0.011, 0), (0.014, 0.006, 0.36), M["deck_cream"], collection, bevel=0.003)
    parent_preserve_world(stripe, root)

    # Trucks, kingpins, axles, four individually named wheels and hubs.
    for truck_index, z in enumerate((-0.255, 0.255)):
        base = cube("Truck_%d | baseplate" % truck_index, (0, -0.040, z), (0.21, 0.025, 0.12), M["metal"], collection, bevel=0.012)
        parent_preserve_world(base, root)
        hanger = cylinder("Truck_%d | hanger" % truck_index, (0, -0.073, z), 0.022, 0.31, M["metal"], collection, rotation=(0, math.pi * 0.5, 0), vertices=24)
        parent_preserve_world(hanger, root)
        kingpin = cylinder("Truck_%d | kingpin" % truck_index, (0, -0.057, z), 0.014, 0.09, M["steel_dark"], collection, vertices=16)
        parent_preserve_world(kingpin, root)
        for side, side_name in [(-1, "Left"), (1, "Right")]:
            wheel = cylinder("Wheel_%s_%s" % (truck_index, side_name), (side * 0.145, -0.109, z), 0.057, 0.048, M["wheel"], collection, rotation=(0, math.pi * 0.5, 0), vertices=40, bevel=0.004)
            parent_preserve_world(wheel, root)
            hub = cylinder("WheelHub_%s_%s" % (truck_index, side_name), (side * 0.171, -0.109, z), 0.026, 0.008, M["steel_dark"], collection, rotation=(0, math.pi * 0.5, 0), vertices=24)
            parent_preserve_world(hub, root)
    root["art_role"] = "Complete skateboard with concave deck, grip, trucks, axles and independently named wheel nodes"
    return root, collection


def create_skate_animation_source():
    collection = make_collection("03 | ANIMATION SOURCE - seven-bone skate motion rig")
    bones = [
        ("root", (0, 0.88, 0), (0, 1.02, 0), None),
        ("torso", (0, 1.02, 0), (0, 1.46, 0), "root"),
        ("head", (0, 1.46, 0), (0, 1.68, 0), "torso"),
        ("arm-left", (-0.18, 1.40, 0), (-0.46, 1.02, 0), "torso"),
        ("arm-right", (0.18, 1.40, 0), (0.46, 1.02, 0), "torso"),
        ("leg-left", (-0.10, 0.90, 0), (-0.14, 0.12, 0), "root"),
        ("leg-right", (0.10, 0.90, 0), (0.14, 0.12, 0), "root"),
    ]
    rig = make_armature("Skate_Animation_Source_Rig", collection, bones)
    rig["art_role"] = "Own-authored animation source retargeted onto the production skater skeleton"
    proxy = add_rig_proxy_mesh(rig, collection, "root", "SkateAnimation_SkeletonProxy")

    def action(name, frames, samples, loop=False):
        if rig.animation_data:
            rig.animation_data_clear()
        anim = bpy.data.actions.new(name)
        rig.animation_data_create()
        rig.animation_data.action = anim
        for frame, pose in samples:
            bpy.context.scene.frame_set(frame)
            for bone_name, values in pose.items():
                pbone = rig.pose.bones.get(bone_name)
                if not pbone:
                    continue
                pbone.rotation_mode = "XYZ"
                rotation = values.get("r", (0, 0, 0))
                pbone.rotation_euler = rotation
                pbone.location = values.get("l", (0, 0, 0))
                pbone.keyframe_insert(data_path="rotation_euler", frame=frame, group=bone_name)
                if "l" in values:
                    pbone.keyframe_insert(data_path="location", frame=frame, group=bone_name)
        for curve in getattr(anim, "fcurves", []):
            for point in curve.keyframe_points:
                point.interpolation = "BEZIER"
        anim.use_fake_user = True
        anim["loop_hint"] = loop
        return anim

    base = {
        "root": {"r": (0.02, 0.0, 0.0)},
        "torso": {"r": (0.12, 0.0, 0.015)},
        "head": {"r": (-0.03, 0.0, 0.0)},
        "arm-left": {"r": (-0.05, 0.0, -0.26)},
        "arm-right": {"r": (-0.05, 0.0, 0.26)},
        "leg-left": {"r": (0.15, 0.0, 0.0)},
        "leg-right": {"r": (0.15, 0.0, 0.0)},
    }
    action("skate-stand", 30, [(1, base), (30, base)], True)
    action("idle", 30, [
        (1, base),
        (8, {"root": {"r": (0.025, 0.015, 0.015)}, "torso": {"r": (0.10, -0.018, 0.02)}, "head": {"r": (-0.02, 0.02, 0.0)}}),
        (16, base),
        (24, {"root": {"r": (0.015, -0.015, -0.015)}, "torso": {"r": (0.13, 0.018, -0.02)}, "head": {"r": (-0.025, -0.02, 0.0)}}),
        (30, base),
    ], True)
    action("skate", 32, [
        (1, base),
        (9, {"root": {"r": (0.035, 0.0, 0.045)}, "torso": {"r": (0.16, 0.0, -0.025)}, "head": {"r": (-0.035, 0.0, 0.0)}, "arm-left": {"r": (-0.08, 0.0, -0.19)}, "arm-right": {"r": (-0.02, 0.0, 0.32)}}),
        (17, {"root": {"r": (0.02, 0.0, 0.0)}, "torso": {"r": (0.12, 0.0, 0.015)}, "head": {"r": (-0.03, 0.0, 0.0)}}),
        (25, {"root": {"r": (0.035, 0.0, -0.045)}, "torso": {"r": (0.16, 0.0, 0.055)}, "head": {"r": (-0.035, 0.0, 0.0)}, "arm-left": {"r": (-0.02, 0.0, -0.32)}, "arm-right": {"r": (-0.08, 0.0, 0.19)}}),
        (32, base),
    ], True)
    action("drive", 28, [
        (1, {"root": {"r": (0.04, 0.0, -0.015)}, "torso": {"r": (0.18, 0.0, 0.02)}, "arm-left": {"r": (-0.08, 0.0, -0.38)}, "arm-right": {"r": (-0.05, 0.0, 0.24)}, "leg-left": {"r": (0.18, 0.06, 0.15)}, "leg-right": {"r": (0.20, 0.0, 0.0)}}),
        (7, {"root": {"r": (0.09, 0.0, 0.0)}, "torso": {"r": (0.23, 0.0, -0.02)}, "arm-left": {"r": (-0.16, 0.0, -0.48)}, "arm-right": {"r": (0.02, 0.0, 0.30)}, "leg-left": {"r": (0.50, 0.02, 0.12)}, "leg-right": {"r": (0.16, 0.0, 0.0)}}),
        (14, {"root": {"r": (0.06, 0.0, 0.03)}, "torso": {"r": (0.17, 0.0, 0.02)}, "arm-left": {"r": (-0.04, 0.0, -0.30)}, "arm-right": {"r": (-0.10, 0.0, 0.20)}, "leg-left": {"r": (0.85, 0.0, 0.04)}, "leg-right": {"r": (0.15, 0.0, 0.0)}}),
        (21, {"root": {"r": (0.025, 0.0, 0.0)}, "torso": {"r": (0.11, 0.0, 0.015)}, "arm-left": {"r": (-0.02, 0.0, -0.22)}, "arm-right": {"r": (-0.05, 0.0, 0.24)}, "leg-left": {"r": (0.32, 0.0, 0.02)}, "leg-right": {"r": (0.16, 0.0, 0.0)}}),
        (28, {"root": {"r": (0.04, 0.0, -0.015)}, "torso": {"r": (0.18, 0.0, 0.02)}, "arm-left": {"r": (-0.08, 0.0, -0.38)}, "arm-right": {"r": (-0.05, 0.0, 0.24)}, "leg-left": {"r": (0.18, 0.06, 0.15)}, "leg-right": {"r": (0.20, 0.0, 0.0)}}),
    ], True)
    action("skate-air", 30, [
        (1, {"root": {"r": (-0.12, 0.0, 0.0), "l": (0, 0.12, 0)}, "torso": {"r": (-0.05, 0.0, 0.0)}, "head": {"r": (0.02, 0, 0)}, "arm-left": {"r": (-0.15, 0.0, -0.62)}, "arm-right": {"r": (-0.15, 0.0, 0.62)}, "leg-left": {"r": (0.62, 0.0, -0.04)}, "leg-right": {"r": (0.54, 0.0, 0.04)}}),
        (15, {"root": {"r": (-0.06, 0.0, 0.0), "l": (0, 0.18, 0)}, "torso": {"r": (-0.02, 0.0, 0.0)}, "arm-left": {"r": (-0.12, 0.0, -0.78)}, "arm-right": {"r": (-0.12, 0.0, 0.78)}, "leg-left": {"r": (0.76, 0.0, -0.04)}, "leg-right": {"r": (0.68, 0.0, 0.04)}}),
        (30, {"root": {"r": (-0.12, 0.0, 0.0), "l": (0, 0.12, 0)}, "torso": {"r": (-0.05, 0.0, 0.0)}, "head": {"r": (0.02, 0, 0)}, "arm-left": {"r": (-0.15, 0.0, -0.62)}, "arm-right": {"r": (-0.15, 0.0, 0.62)}, "leg-left": {"r": (0.62, 0.0, -0.04)}, "leg-right": {"r": (0.54, 0.0, 0.04)}}),
    ], True)
    action("skate-grab", 30, [
        (1, {"root": {"r": (-0.12, 0.0, 0.02), "l": (0, 0.14, 0)}, "torso": {"r": (0.22, 0.0, 0.02)}, "arm-left": {"r": (-0.12, 0.0, -0.65)}, "arm-right": {"r": (0.48, 0.0, 0.22)}, "leg-left": {"r": (0.62, 0.0, -0.05)}, "leg-right": {"r": (0.48, 0.0, 0.05)}}),
        (15, {"root": {"r": (-0.10, 0.0, 0.02), "l": (0, 0.18, 0)}, "torso": {"r": (0.30, 0.0, 0.02)}, "arm-left": {"r": (-0.08, 0.0, -0.72)}, "arm-right": {"r": (0.65, 0.0, 0.12)}, "leg-left": {"r": (0.70, 0.0, -0.06)}, "leg-right": {"r": (0.55, 0.0, 0.06)}}),
        (30, {"root": {"r": (-0.12, 0.0, 0.02), "l": (0, 0.14, 0)}, "torso": {"r": (0.22, 0.0, 0.02)}, "arm-left": {"r": (-0.12, 0.0, -0.65)}, "arm-right": {"r": (0.48, 0.0, 0.22)}, "leg-left": {"r": (0.62, 0.0, -0.05)}, "leg-right": {"r": (0.48, 0.0, 0.05)}}),
    ], True)
    action("jump", 24, [
        (1, {"root": {"r": (0.24, 0, 0)}, "torso": {"r": (0.24, 0, 0)}, "arm-left": {"r": (-0.05, 0, -0.25)}, "arm-right": {"r": (-0.05, 0, 0.25)}, "leg-left": {"r": (0.46, 0, 0)}, "leg-right": {"r": (0.46, 0, 0)}}),
        (6, {"root": {"r": (-0.10, 0, 0), "l": (0, 0.12, 0)}, "torso": {"r": (-0.05, 0, 0)}, "arm-left": {"r": (-0.15, 0, -0.65)}, "arm-right": {"r": (-0.15, 0, 0.65)}, "leg-left": {"r": (0.62, 0, 0)}, "leg-right": {"r": (0.62, 0, 0)}}),
        (16, {"root": {"r": (-0.12, 0, 0), "l": (0, 0.15, 0)}, "torso": {"r": (-0.02, 0, 0)}, "arm-left": {"r": (-0.12, 0, -0.62)}, "arm-right": {"r": (-0.12, 0, 0.62)}, "leg-left": {"r": (0.70, 0, 0)}, "leg-right": {"r": (0.66, 0, 0)}}),
        (24, base),
    ])
    action("fall", 28, [
        (1, base),
        (7, {"root": {"r": (0.08, 0.0, 0.52)}, "torso": {"r": (-0.12, 0.0, 0.76)}, "head": {"r": (0.08, 0.0, -0.30)}, "arm-left": {"r": (-0.4, 0.0, -1.0)}, "arm-right": {"r": (-0.3, 0.0, 1.05)}, "leg-left": {"r": (0.32, 0.0, -0.32)}, "leg-right": {"r": (0.2, 0.0, 0.38)}}),
        (16, {"root": {"r": (0.22, 0.0, 1.15), "l": (0, -0.12, 0)}, "torso": {"r": (-0.22, 0.0, 0.42)}, "head": {"r": (0.12, 0.0, -0.42)}, "arm-left": {"r": (-0.8, 0.0, -1.25)}, "arm-right": {"r": (-0.6, 0.0, 1.20)}, "leg-left": {"r": (0.72, 0.0, -0.55)}, "leg-right": {"r": (0.48, 0.0, 0.5)}}),
        (28, {"root": {"r": (0.22, 0.0, 1.15), "l": (0, -0.12, 0)}, "torso": {"r": (-0.22, 0.0, 0.42)}, "head": {"r": (0.12, 0.0, -0.42)}, "arm-left": {"r": (-0.8, 0.0, -1.25)}, "arm-right": {"r": (-0.6, 0.0, 1.20)}, "leg-left": {"r": (0.72, 0.0, -0.55)}, "leg-right": {"r": (0.48, 0.0, 0.5)}}),
    ])
    action("crouch", 18, [(1, base), (9, {"root": {"r": (0.34, 0, 0)}, "torso": {"r": (0.30, 0, 0)}, "leg-left": {"r": (0.62, 0, 0)}, "leg-right": {"r": (0.62, 0, 0)}}), (18, base)])
    action("ollie", 24, [(1, {"root": {"r": (0.32, 0, 0)}, "torso": {"r": (0.28, 0, 0)}, "leg-left": {"r": (0.54, 0, 0)}, "leg-right": {"r": (0.54, 0, 0)}}), (7, {"root": {"r": (-0.10, 0, 0)}, "torso": {"r": (-0.08, 0, 0)}, "arm-left": {"r": (-0.16, 0, -0.7)}, "arm-right": {"r": (-0.16, 0, 0.7)}, "leg-left": {"r": (0.7, 0, 0)}, "leg-right": {"r": (0.64, 0, 0)}}), (24, base)])
    action("kickflip", 24, [(1, base), (7, {"root": {"r": (-0.12, 0, 0)}, "torso": {"r": (-0.08, 0, 0)}, "arm-left": {"r": (-0.14, 0, -0.72)}, "arm-right": {"r": (-0.14, 0, 0.72)}, "leg-left": {"r": (0.72, 0.10, 0)}, "leg-right": {"r": (0.60, -0.1, 0)}}), (16, base), (24, base)])
    action("heelflip", 24, [(1, base), (7, {"root": {"r": (-0.12, 0, 0)}, "torso": {"r": (-0.08, 0, 0)}, "arm-left": {"r": (-0.14, 0, -0.72)}, "arm-right": {"r": (-0.14, 0, 0.72)}, "leg-left": {"r": (0.60, -0.1, 0)}, "leg-right": {"r": (0.72, 0.1, 0)}}), (16, base), (24, base)])
    action("pop-shove-it", 24, [(1, base), (8, {"root": {"r": (-0.08, 0, 0.24)}, "torso": {"r": (-0.05, 0, -0.22)}, "arm-left": {"r": (-0.14, 0, -0.72)}, "arm-right": {"r": (-0.14, 0, 0.72)}}), (16, base), (24, base)])
    action("boardslide", 24, [(1, base), (8, {"root": {"r": (0.02, 0, 0.36)}, "torso": {"r": (0.06, 0, -0.20)}, "arm-left": {"r": (-0.12, 0, -0.82)}, "arm-right": {"r": (-0.12, 0, 0.50)}, "leg-left": {"r": (0.36, 0, 0.08)}, "leg-right": {"r": (0.36, 0, -0.08)}}), (24, base)])
    return rig, proxy, collection


def create_recovery_source():
    collection = make_collection("04 | RECOVERY SOURCE - 22-bone ground get-up")
    bones = [
        ("pelvis", (0, 0.88, 0), (0, 1.00, 0), None),
        ("spine01", (0, 1.00, 0), (0, 1.15, 0), "pelvis"),
        ("spine02", (0, 1.15, 0), (0, 1.32, 0), "spine01"),
        ("spine03", (0, 1.32, 0), (0, 1.44, 0), "spine02"),
        ("neck01", (0, 1.44, 0), (0, 1.53, 0), "spine03"),
        ("head", (0, 1.53, 0), (0, 1.68, 0), "neck01"),
        ("claviclel", (-0.15, 1.40, 0), (-0.28, 1.39, 0), "spine03"),
        ("upperarml", (-0.28, 1.39, 0), (-0.42, 1.18, 0), "claviclel"),
        ("lowerarml", (-0.42, 1.18, 0), (-0.48, 0.98, 0), "upperarml"),
        ("handl", (-0.48, 0.98, 0), (-0.49, 0.88, 0), "lowerarml"),
        ("thighl", (-0.10, 0.89, 0), (-0.12, 0.53, 0), "pelvis"),
        ("calfl", (-0.12, 0.53, 0), (-0.14, 0.15, 0), "thighl"),
        ("footl", (-0.14, 0.15, 0), (-0.14, 0.09, -0.17), "calfl"),
        ("balll", (-0.14, 0.09, -0.17), (-0.14, 0.09, -0.28), "footl"),
        ("clavicler", (0.15, 1.40, 0), (0.28, 1.39, 0), "spine03"),
        ("upperarmr", (0.28, 1.39, 0), (0.42, 1.18, 0), "clavicler"),
        ("lowerarmr", (0.42, 1.18, 0), (0.48, 0.98, 0), "upperarmr"),
        ("handr", (0.48, 0.98, 0), (0.49, 0.88, 0), "lowerarmr"),
        ("thighr", (0.10, 0.89, 0), (0.12, 0.53, 0), "pelvis"),
        ("calfr", (0.12, 0.53, 0), (0.14, 0.15, 0), "thighr"),
        ("footr", (0.14, 0.15, 0), (0.14, 0.09, -0.17), "calfr"),
        ("ballr", (0.14, 0.09, -0.17), (0.14, 0.09, -0.28), "footr"),
    ]
    rig = make_armature("Ground_Recovery_Source_Rig", collection, bones)
    rig["art_role"] = "22-bone authored get-up source; bone names map to the production Mixamo-compatible skater rig"
    proxy = add_rig_proxy_mesh(rig, collection, "pelvis", "Recovery_SkeletonProxy")
    if rig.animation_data:
        rig.animation_data_clear()
    action = bpy.data.actions.new("Move_get_up_from_the_ground")
    rig.animation_data_create()
    rig.animation_data.action = action

    def key(frame, pose):
        bpy.context.scene.frame_set(frame)
        for name, values in pose.items():
            bone = rig.pose.bones.get(name)
            if not bone:
                continue
            bone.rotation_mode = "XYZ"
            bone.rotation_euler = values.get("r", (0, 0, 0))
            bone.location = values.get("l", (0, 0, 0))
            bone.keyframe_insert(data_path="rotation_euler", frame=frame, group=name)
            if "l" in values:
                bone.keyframe_insert(data_path="location", frame=frame, group=name)

    # Supine-to-kneeling-to-standing sequence, with arms bracing before the torso rises.
    key(1, {
        "pelvis": {"r": (0.10, 0.0, 1.28), "l": (0.0, -0.48, 0.0)},
        "spine01": {"r": (0.0, 0.0, -0.38)}, "spine02": {"r": (0.0, 0.0, -0.40)},
        "spine03": {"r": (0.0, 0.0, -0.28)}, "neck01": {"r": (0.0, 0.0, 0.16)},
        "head": {"r": (0.0, 0.0, 0.18)},
        "upperarml": {"r": (0.45, 0.0, -0.72)}, "lowerarml": {"r": (0.2, 0.0, -0.35)},
        "upperarmr": {"r": (-0.5, 0.0, 0.62)}, "lowerarmr": {"r": (0.25, 0.0, 0.30)},
        "thighl": {"r": (0.2, 0.0, -0.50)}, "calfl": {"r": (0.5, 0.0, 0.0)},
        "thighr": {"r": (-0.2, 0.0, 0.48)}, "calfr": {"r": (0.4, 0.0, 0.0)},
    })
    key(22, {
        "pelvis": {"r": (0.04, 0.0, 0.72), "l": (0.0, -0.18, 0.0)},
        "spine01": {"r": (0.0, 0.0, -0.18)}, "spine02": {"r": (0.0, 0.0, -0.24)},
        "spine03": {"r": (0.0, 0.0, -0.10)}, "neck01": {"r": (0.0, 0.0, 0.08)},
        "head": {"r": (0.0, 0.0, 0.05)},
        "upperarml": {"r": (0.18, 0.0, -0.32)}, "lowerarml": {"r": (0.8, 0.0, -0.18)},
        "upperarmr": {"r": (-0.18, 0.0, 0.30)}, "lowerarmr": {"r": (0.8, 0.0, 0.18)},
        "thighl": {"r": (0.68, 0.0, -0.08)}, "calfl": {"r": (0.90, 0.0, 0.0)},
        "thighr": {"r": (0.55, 0.0, 0.08)}, "calfr": {"r": (0.72, 0.0, 0.0)},
    })
    key(42, {
        "pelvis": {"r": (0.0, 0.0, 0.22), "l": (0.0, 0.0, 0.0)},
        "spine01": {"r": (0.0, 0.0, -0.08)}, "spine02": {"r": (0.0, 0.0, -0.12)},
        "spine03": {"r": (0.0, 0.0, -0.04)}, "neck01": {"r": (0.0, 0.0, 0.02)},
        "head": {"r": (0.0, 0.0, 0.0)},
        "upperarml": {"r": (0.0, 0.0, -0.16)}, "lowerarml": {"r": (0.42, 0.0, -0.06)},
        "upperarmr": {"r": (0.0, 0.0, 0.16)}, "lowerarmr": {"r": (0.42, 0.0, 0.06)},
        "thighl": {"r": (0.22, 0.0, 0.0)}, "calfl": {"r": (0.36, 0.0, 0.0)},
        "thighr": {"r": (0.22, 0.0, 0.0)}, "calfr": {"r": (0.36, 0.0, 0.0)},
    })
    key(68, {name: {"r": (0, 0, 0), "l": (0, 0, 0)} for name in [b[0] for b in bones]})
    for curve in getattr(action, "fcurves", []):
        for point in curve.keyframe_points:
            point.interpolation = "BEZIER"
    action.use_fake_user = True
    return rig, proxy, collection


def env_root(name, display_location, collection):
    root = bpy.data.objects.new(name, None)
    collection.objects.link(root)
    root.location = display_location
    root.empty_display_type = "PLAIN_AXES"
    root.empty_display_size = 0.32
    return root


def env_cube(root, name, loc, size, material, bevel=0.025):
    obj = cube(name, Vector(root.location) + Vector(loc), size, material, bevel=bevel)
    parent_preserve_world(obj, root)
    return obj


def env_cylinder(root, name, loc, radius, depth, material, rotation=None, bevel=0.0, vertices=24):
    obj = cylinder(name, Vector(root.location) + Vector(loc), radius, depth, material, rotation=rotation, vertices=vertices, bevel=bevel)
    parent_preserve_world(obj, root)
    return obj


def env_between(root, name, a, b, radius, material):
    offset = Vector(root.location)
    obj = between(name, offset + Vector(a), offset + Vector(b), radius, material)
    if obj:
        parent_preserve_world(obj, root)
    return obj


def create_environment_assets():
    collection = make_collection("05 | ENVIRONMENT KIT - modular course and city props")
    assets = []
    grid_x = [-15.0, -10.0, -5.0, 0.0, 5.0, 10.0]
    grid_z = [-8.0, 0.0, 8.0, 16.0]
    index = 0

    def root_for(name):
        nonlocal index
        loc = (grid_x[index % len(grid_x)], 0.0, grid_z[(index // len(grid_x)) % len(grid_z)])
        index += 1
        return env_root("ENV_" + name, loc, collection)

    # Transition quarterpipe: curved riding surface and side cheeks.
    r = root_for("Quarterpipe")
    profile = [(-1.65, 0.0), (-1.12, 0.0), (-0.76, 0.08), (-0.48, 0.28), (-0.27, 0.68), (-0.12, 1.20), (0.06, 1.62), (0.35, 1.70), (1.30, 1.70)]
    verts, faces = [], []
    for x in (-1.45, 1.45):
        for z, y in profile:
            verts.append((x + r.location.x, y + r.location.y, z + r.location.z))
    n = len(profile)
    for i in range(n - 1):
        faces.append((i, i + 1, n + i + 1, n + i))
    mesh = bpy.data.meshes.new("Quarterpipe_CurvedSurface")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(M["concrete"])
    ramp = bpy.data.objects.new("Quarterpipe | riding transition", mesh)
    collection.objects.link(ramp)
    parent_preserve_world(ramp, r)
    env_cube(r, "Quarterpipe | left cheek", (-1.50, 0.72, -0.12), (0.16, 1.48, 3.15), M["concrete_light"])
    env_cube(r, "Quarterpipe | right cheek", (1.50, 0.72, -0.12), (0.16, 1.48, 3.15), M["concrete_light"])
    env_cylinder(r, "Quarterpipe | steel coping", (0, 1.71, 0.28), 0.035, 2.98, M["metal"], (0, math.pi * 0.5, 0))
    assets.append(("quarterpipe", r))

    r = root_for("Kicker")
    env_cube(r, "Kicker | wedge body", (0, 0.22, 0), (2.15, 0.44, 1.45), M["concrete"], 0.06)
    env_cube(r, "Kicker | top deck", (0, 0.43, -0.50), (2.15, 0.08, 0.50), M["concrete_light"], 0.025)
    # Sloped upper plane as a low-poly wedge.
    v = [(-1.07, 0.42, 0.72), (1.07, 0.42, 0.72), (-1.07, 0.92, -0.72), (1.07, 0.92, -0.72),
         (-1.07, 0, 0.72), (1.07, 0, 0.72), (-1.07, 0, -0.72), (1.07, 0, -0.72)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    mesh = bpy.data.meshes.new("Kicker_WedgeMesh")
    mesh.from_pydata(v, [], f)
    mesh.materials.append(M["concrete"])
    obj = bpy.data.objects.new("Kicker | sloped riding face", mesh)
    collection.objects.link(obj)
    obj.location = r.location
    parent_preserve_world(obj, r)
    assets.append(("kicker", r))

    r = root_for("StairSet")
    for i in range(8):
        height = 0.18 * (i + 1)
        z = 1.30 - i * 0.40
        env_cube(r, "Stair | tread %02d" % i, (0, height * 0.5, z), (2.2, height, 0.42), M["concrete_light"], 0.018)
    for side in (-1.0, 1.0):
        env_between(r, "Stair | handrail %s" % side, (side * 1.10, 0.18, 1.50), (side * 1.10, 1.70, -1.55), 0.035, M["steel_dark"])
        for k in range(5):
            z = 1.25 - k * 0.62
            env_between(r, "Stair | rail post", (side * 1.10, 0.12, z), (side * 1.10, 0.50 + k * 0.22, z), 0.026, M["metal"])
    assets.append(("stair_set", r))

    r = root_for("Handrail")
    env_between(r, "Handrail | round steel tube", (0, 0.24, 1.85), (0, 0.84, -1.85), 0.038, M["metal"])
    for z in (-1.55, 1.55):
        env_cylinder(r, "Handrail | foot", (0, 0.10, z), 0.12, 0.07, M["steel_dark"])
        env_between(r, "Handrail | support", (0, 0.12, z), (0, 0.36 if z > 0 else 0.72, z), 0.028, M["steel_dark"])
    assets.append(("handrail", r))

    r = root_for("ManualPad")
    env_cube(r, "Manual pad | concrete core", (0, 0.34, 0), (2.6, 0.68, 1.12), M["concrete"], 0.05)
    env_cube(r, "Manual pad | polished coping", (0, 0.70, 0), (2.68, 0.055, 1.18), M["concrete_light"], 0.018)
    env_cube(r, "Manual pad | side stripe", (0, 0.38, -0.57), (2.3, 0.16, 0.025), M["paint_coral"], 0.005)
    assets.append(("manual_pad", r))

    r = root_for("Bench")
    for slat in range(4):
        z = -0.195 + slat * 0.13
        env_cube(r, "BenchSeatSlat_%02d" % slat, (0, 0.47, z), (1.52, 0.065, 0.105), M["wood_light"], 0.018)
    for side in (-0.57, 0.57):
        env_cube(r, "Bench | leg", (side, 0.25, 0.015), (0.075, 0.47, 0.075), M["steel_dark"], 0.018)
        env_cube(r, "Bench | back support", (side, 0.72, -0.29), (0.065, 0.75, 0.065), M["steel_dark"], 0.014)
    for slat in range(3):
        env_cube(r, "BenchBackSlat_%02d" % slat, (0, 0.66 + slat * 0.15, -0.31), (1.52, 0.09, 0.065), M["wood"], 0.014)
    assets.append(("bench", r))

    r = root_for("StreetLamp")
    env_cylinder(r, "Street lamp | base", (0, 0.14, 0), 0.18, 0.28, M["steel_dark"], bevel=0.02)
    env_cylinder(r, "Street lamp | pole", (0, 1.95, 0), 0.055, 3.55, M["metal"])
    env_between(r, "Street lamp | arm", (0, 3.45, 0), (0.52, 3.66, 0), 0.035, M["metal"])
    env_cube(r, "Street lamp | housing", (0.58, 3.60, 0), (0.50, 0.11, 0.24), M["steel_dark"], 0.04)
    env_cube(r, "Street lamp | diffuser", (0.58, 3.535, 0), (0.37, 0.025, 0.16), M["deck_cream"], 0.01)
    assets.append(("street_lamp", r))

    r = root_for("BusStop")
    for x in (-1.25, 1.25):
        for z in (-0.65, 0.65):
            env_cube(r, "Bus stop | post", (x, 1.25, z), (0.055, 2.5, 0.055), M["steel_dark"], 0.012)
    env_cube(r, "Bus stop | roof", (0, 2.52, 0), (2.75, 0.13, 1.65), M["metal"], 0.035)
    for x in (-0.78, 0.0, 0.78):
        env_cube(r, "Bus stop | smoked glass", (x, 1.22, -0.62), (0.72, 2.10, 0.025), M["glass"], 0.004)
    env_cube(r, "Bus stop | bench", (0, 0.48, 0.38), (1.55, 0.10, 0.42), M["wood_light"], 0.025)
    env_cube(r, "Bus stop | route sign", (1.26, 2.05, 0.15), (0.34, 0.52, 0.08), M["paint_teal"], 0.02)
    assets.append(("bus_stop", r))

    r = root_for("TrashCan")
    env_cylinder(r, "Trash can | shell", (0, 0.48, 0), 0.29, 0.92, M["steel_dark"], vertices=32, bevel=0.025)
    env_cylinder(r, "Trash can | lid", (0, 0.95, 0), 0.31, 0.075, M["metal"], vertices=32, bevel=0.02)
    env_cylinder(r, "Trash can | foot ring", (0, 0.09, 0), 0.30, 0.07, M["metal"], vertices=32)
    for a in range(12):
        angle = math.tau * a / 12
        env_cube(r, "Trash can | rib", (math.cos(angle) * 0.285, 0.48, math.sin(angle) * 0.285), (0.018, 0.72, 0.018), M["metal"], 0.004)
    env_cube(r, "Trash can | opening", (0, 0.90, -0.26), (0.20, 0.12, 0.09), M["rubber"], 0.02)
    assets.append(("trash_can", r))

    r = root_for("StreetTree")
    env_cylinder(r, "Tree | trunk", (0, 1.05, 0), 0.13, 2.10, M["wood"], vertices=20)
    for side in (-1, 1):
        env_between(r, "Tree | branch", (0, 1.25, 0), (side * 0.50, 2.0, 0.08), 0.055, M["wood"])
    for loc, radius in [((0, 2.30, 0), 0.82), ((-0.43, 2.10, 0.05), 0.55), ((0.43, 2.08, -0.02), 0.58), ((0.0, 2.78, 0.10), 0.58)]:
        obj = sphere("Tree | foliage crown", Vector(r.location) + Vector(loc), (radius, radius * 0.88, radius * 0.82), M["foliage"], collection, segments=18, rings=12)
        parent_preserve_world(obj, r)
    assets.append(("street_tree", r))

    r = root_for("PalmTree")
    env_cylinder(r, "Palm | trunk", (0, 2.0, 0), 0.16, 4.0, M["wood"], vertices=20)
    for i in range(9):
        angle = math.tau * i / 9
        start = (0, 3.72, 0)
        end = (math.cos(angle) * 1.25, 3.45 + (i % 3) * 0.10, math.sin(angle) * 1.25)
        env_between(r, "Palm | frond rib", start, end, 0.035, M["foliage_light"])
        for step in range(1, 5):
            t = step / 5
            px = math.cos(angle) * (1.25 * t)
            pz = math.sin(angle) * (1.25 * t)
            py = 3.72 - 0.45 * t + (i % 2) * 0.03
            side = Vector((-math.sin(angle), 0, math.cos(angle))) * (0.22 * (1 - t * 0.55))
            leaf1 = cube("Palm | leaf blade", Vector(r.location) + Vector((px, py, pz)) + side, (0.30, 0.025, 0.075), M["foliage"], bevel=0.025)
            parent_preserve_world(leaf1, r)
            leaf2 = cube("Palm | leaf blade", Vector(r.location) + Vector((px, py, pz)) - side, (0.30, 0.025, 0.075), M["foliage_light"], bevel=0.025)
            parent_preserve_world(leaf2, r)
    assets.append(("palm_tree", r))

    def create_urban_block(asset_name, wall_material, trim_material, accent_material, glass_material, style):
        r = root_for(asset_name)
        width = 4.22
        height = 7.85
        length = 30.0
        # A real volumetric shell, with a deeper ground-floor commercial base.
        env_cube(r, asset_name + " | structural shell", (0, height * 0.5, 0),
                 (width, height, length), wall_material, 0.045)
        env_cube(r, asset_name + " | ground plinth", (0, 0.42, 0),
                 (width + 0.12, 0.84, length + 0.10), trim_material, 0.025)
        # Sidewalk-facing façades are modelled on both long sides: the same
        # asset works on the left and right street edges without mirroring.
        for side in (-1.0, 1.0):
            face_x = side * (width * 0.5 + 0.035)
            env_cube(r, asset_name + " | continuous sill band", (face_x, 0.91, 0),
                     (0.10, 0.08, length), trim_material, 0.012)
            for floor_index, window_y in enumerate((1.75, 3.82, 5.90)):
                env_cube(r, asset_name + " | floor belt", (face_x, window_y + 0.70, 0),
                         (0.12, 0.075, length), trim_material, 0.012)
                for column in range(6):
                    z = -12.25 + float(column) * 4.90
                    if floor_index == 0 and column in (2, 3):
                        # Ground-level shop display with recessed glazed panels.
                        env_cube(r, asset_name + " | storefront reveal", (face_x, 1.48, z),
                                 (0.16, 1.62, 3.80), trim_material, 0.018)
                        env_cube(r, asset_name + " | storefront glass", (face_x + side * 0.095, 1.49, z),
                                 (0.045, 1.34, 3.50), glass_material, 0.008)
                        env_cube(r, asset_name + " | shop kickplate", (face_x + side * 0.13, 0.78, z),
                                 (0.055, 0.12, 3.55), accent_material, 0.012)
                        continue
                    # Deep-set window assembly: outer reveal, glazing, sill,
                    # lintel and two side jambs are separate physical pieces.
                    env_cube(r, asset_name + " | window reveal", (face_x, window_y, z),
                             (0.15, 1.18, 1.55), trim_material, 0.012)
                    env_cube(r, asset_name + " | window glass", (face_x + side * 0.092, window_y, z),
                             (0.045, 0.91, 1.25), glass_material, 0.006)
                    env_cube(r, asset_name + " | window sill", (face_x + side * 0.14, window_y - 0.57, z),
                             (0.20, 0.09, 1.68), accent_material, 0.012)
                    env_cube(r, asset_name + " | window lintel", (face_x + side * 0.12, window_y + 0.57, z),
                             (0.16, 0.085, 1.66), trim_material, 0.012)
                    for jamb in (-1.0, 1.0):
                        env_cube(r, asset_name + " | window jamb", (face_x + side * 0.12, window_y, z + jamb * 0.73),
                                 (0.16, 1.12, 0.095), trim_material, 0.010)
                    if style == 0 and floor_index == 1 and column in (1, 4):
                        # A projecting balcony with solid slab and metal balustrade.
                        balcony_x = face_x + side * 0.38
                        env_cube(r, asset_name + " | balcony slab", (balcony_x, window_y - 0.46, z),
                                 (0.78, 0.14, 2.05), trim_material, 0.022)
                        env_cube(r, asset_name + " | balcony top rail", (balcony_x + side * 0.29, window_y - 0.02, z),
                                 (0.055, 0.055, 2.00), M["metal"], 0.012)
                        env_cube(r, asset_name + " | balcony lower rail", (balcony_x + side * 0.29, window_y - 0.40, z),
                                 (0.05, 0.05, 2.00), M["metal"], 0.010)
                        for post in range(6):
                            pz = z - 0.88 + float(post) * 0.35
                            env_cube(r, asset_name + " | balcony baluster", (balcony_x + side * 0.29, window_y - 0.21, pz),
                                     (0.045, 0.40, 0.045), M["metal"], 0.008)
                    if style == 1 and floor_index == 1 and column in (0, 5):
                        # Deep awnings break up the shop's long elevation.
                        env_cube(r, asset_name + " | shop awning", (face_x + side * 0.32, window_y - 0.05, z),
                                 (0.62, 0.12, 1.75), accent_material, 0.025)
            # External condenser units, conduits and rainwater downpipes.
            for ac_index, ac_z in enumerate((-8.5, 8.5)):
                env_cube(r, asset_name + " | AC casing", (face_x + side * 0.22, 3.12, ac_z),
                         (0.38, 0.34, 0.72), M["steel_dark"], 0.025)
                env_cube(r, asset_name + " | AC grille", (face_x + side * 0.425, 3.12, ac_z),
                         (0.025, 0.22, 0.50), trim_material, 0.008)
            env_cube(r, asset_name + " | downpipe", (face_x + side * 0.10, 3.95, -14.25),
                     (0.075, 7.6, 0.075), M["metal"], 0.015)
            # A readable entry bay, with a dark recessed door and framed glass.
            env_cube(r, asset_name + " | entrance recess", (face_x + side * 0.10, 1.30, -0.15),
                     (0.16, 2.60, 1.42), M["steel_dark"], 0.018)
            env_cube(r, asset_name + " | entrance glazing", (face_x + side * 0.19, 1.34, -0.15),
                     (0.06, 2.12, 0.92), glass_material, 0.012)
            env_cube(r, asset_name + " | entrance header", (face_x + side * 0.18, 2.72, -0.15),
                     (0.24, 0.18, 1.62), accent_material, 0.022)
        # End elevations, parapet, roof access and HVAC plant give the block
        # a complete silhouette when seen from above or from crossing streets.
        for end in (-1.0, 1.0):
            end_z = end * (length * 0.5 + 0.035)
            env_cube(r, asset_name + " | end corner pilaster", (0, 3.9, end_z),
                     (width + 0.10, 7.8, 0.16), trim_material, 0.025)
            for floor_y in (1.8, 3.9, 6.0):
                env_cube(r, asset_name + " | end window", (0, floor_y, end_z + end * 0.095),
                         (1.28, 1.05, 0.045), glass_material, 0.012)
                env_cube(r, asset_name + " | end window sill", (0, floor_y - 0.56, end_z + end * 0.12),
                         (1.48, 0.09, 0.12), accent_material, 0.010)
        env_cube(r, asset_name + " | roof parapet inner", (0, 8.02, 0), (4.36, 0.34, 30.18), trim_material, 0.025)
        for side in (-1.0, 1.0):
            env_cube(r, asset_name + " | roof parapet side", (side * 2.14, 8.02, 0), (0.16, 0.36, 30.25), accent_material, 0.020)
        env_cube(r, asset_name + " | rooftop service room", (0, 8.60, 8.4), (1.65, 1.12, 2.15), wall_material, 0.035)
        for vent_z in (-6.5, -2.8, 1.0):
            env_cube(r, asset_name + " | roof ventilation unit", (0.9, 8.38, vent_z),
                     (0.75, 0.52, 0.85), M["metal"], 0.045)
        env_cylinder(r, asset_name + " | roof water tank", (-1.05, 8.72, -10.8), 0.52, 1.10, M["steel_dark"], vertices=24, bevel=0.025)
        root = r
        root["building_height"] = height
        assets.append((asset_name, root))

    create_urban_block("urban_apartment", M["brick"], M["concrete_light"], M["paint_coral"], M["glass"], 0)
    create_urban_block("urban_corner_shop", M["concrete"], M["paint_teal"], M["paint_yellow"], M["glass"], 1)
    create_urban_block("urban_warehouse", M["container"], M["container_rib"], M["paint_yellow"], M["glass"], 2)
    create_urban_block("urban_residential", M["concrete"], M["wood_light"], M["paint_coral"], M["glass"], 3)

    r = root_for("ShippingContainer")
    env_cube(r, "Container | shell", (0, 1.30, 0), (2.42, 2.60, 6.05), M["container"], 0.06)
    for side in (-1.0, 1.0):
        for rib in range(25):
            z = -2.90 + rib * 0.24
            env_cube(r, "Container | corrugation", (side * 1.225, 1.30, z), (0.045, 2.40, 0.055), M["container_rib"], 0.012)
    for z in (-2.91, 2.91):
        env_cube(r, "Container | end frame", (0, 1.30, z), (2.48, 2.67, 0.11), M["steel_dark"], 0.022)
    env_cube(r, "Container | door seam", (0.45, 1.30, 3.00), (0.035, 2.36, 0.04), M["metal"], 0.008)
    for x in (0.80, 1.00):
        env_cube(r, "Container | locking bar", (x, 1.30, 3.04), (0.035, 2.25, 0.055), M["metal"], 0.008)
    assets.append(("shipping_container", r))

    r = root_for("WoodPallet")
    for z in (-0.42, 0.0, 0.42):
        env_cube(r, "Pallet | runner", (0, 0.08, z), (1.05, 0.16, 0.18), M["wood"], 0.018)
    for x in (-0.47, -0.16, 0.16, 0.47):
        env_cube(r, "Pallet | top slat", (x, 0.19, 0), (0.24, 0.07, 1.10), M["wood_light"], 0.012)
    assets.append(("wood_pallet", r))

    r = root_for("Forklift")
    env_cube(r, "Forklift | chassis", (0, 0.48, 0), (1.32, 0.62, 2.0), M["paint_yellow"], 0.08)
    env_cube(r, "Forklift | counterweight", (0, 0.66, 0.88), (1.28, 0.75, 0.52), M["paint_yellow"], 0.08)
    env_cube(r, "Forklift | operator bay", (0, 1.12, -0.24), (0.95, 0.95, 0.86), M["steel_dark"], 0.05)
    for x in (-0.53, 0.53):
        for z in (-0.62, 0.76):
            env_cylinder(r, "Forklift | tyre", (x, 0.31, z), 0.27, 0.18, M["rubber"], (0, math.pi * 0.5, 0), vertices=24)
            env_cylinder(r, "Forklift | wheel hub", (x * 1.01, 0.31, z), 0.11, 0.19, M["metal"], (0, math.pi * 0.5, 0), vertices=20)
    for x in (-0.48, 0.48):
        env_cube(r, "Forklift | overhead post", (x, 1.70, -0.25), (0.07, 1.25, 0.07), M["metal"], 0.018)
    env_cube(r, "Forklift | overhead guard", (0, 2.34, -0.25), (1.05, 0.09, 1.0), M["metal"], 0.025)
    env_cube(r, "Forklift | mast", (0, 1.20, -1.08), (0.10, 1.85, 0.12), M["steel_dark"], 0.015)
    for x in (-0.35, 0.35):
        env_cube(r, "Forklift | fork", (x, 0.15, -1.60), (0.12, 0.10, 1.05), M["metal"], 0.02)
    assets.append(("forklift", r))

    r = root_for("RoadGuardrail")
    for z in (-1.6, -0.5, 0.6, 1.7):
        env_cube(r, "Guardrail | post", (0, 0.48, z), (0.10, 0.96, 0.10), M["steel_dark"], 0.018)
    env_cube(r, "Guardrail | upper beam", (0, 0.82, 0), (0.16, 0.14, 3.75), M["metal"], 0.045)
    env_cube(r, "Guardrail | lower beam", (0, 0.36, 0), (0.13, 0.10, 3.75), M["metal"], 0.025)
    assets.append(("road_guardrail", r))

    r = root_for("WindTurbine")
    env_cylinder(r, "Turbine | mast", (0, 2.7, 0), 0.09, 5.4, M["metal"], vertices=20)
    sphere("Turbine | hub", Vector(r.location) + Vector((0, 5.42, 0)), (0.19, 0.19, 0.19), M["steel_dark"], collection)
    hub = bpy.data.objects.get("Turbine | hub")
    parent_preserve_world(hub, r)
    for i in range(3):
        angle = math.tau * i / 3
        start = (0, 5.42, 0)
        end = (math.cos(angle) * 1.45, 5.42 + math.sin(angle) * 1.45, 0)
        env_between(r, "Turbine | blade spar", start, end, 0.075, M["concrete_light"])
        mid = (math.cos(angle) * 0.86, 5.42 + math.sin(angle) * 0.86, 0.0)
        blade = env_cube(r, "Turbine | blade", (mid[0], mid[1], mid[2]), (0.18, 1.25, 0.065), M["deck_cream"], 0.035)
        blade.rotation_euler.z = -angle
    assets.append(("wind_turbine", r))

    r = root_for("LifeguardTower")
    for x in (-0.85, 0.85):
        for z in (-0.65, 0.65):
            env_cube(r, "Lifeguard | support leg", (x, 1.0, z), (0.10, 2.0, 0.10), M["wood_light"], 0.02)
    env_cube(r, "Lifeguard | platform", (0, 2.05, 0), (2.0, 0.16, 1.55), M["wood"], 0.035)
    env_cube(r, "Lifeguard | cabin", (0, 2.78, 0), (1.45, 1.25, 1.10), M["deck_cream"], 0.05)
    env_cube(r, "Lifeguard | window front", (0, 2.88, -0.56), (0.98, 0.55, 0.025), M["glass"], 0.01)
    env_cube(r, "Lifeguard | roof", (0, 3.48, 0), (1.72, 0.14, 1.30), M["paint_coral"], 0.05)
    for i in range(6):
        env_cube(r, "Lifeguard | ladder rung", (1.05, 0.35 + i * 0.27, 0.75), (0.38, 0.045, 0.06), M["metal"], 0.01)
    assets.append(("lifeguard_tower", r))

    r = root_for("SurfboardRack")
    for x in (-0.65, 0.65):
        env_cube(r, "Surf rack | upright", (x, 0.66, 0), (0.075, 1.32, 0.08), M["steel_dark"], 0.018)
        env_cube(r, "Surf rack | foot", (x, 0.07, 0), (0.34, 0.12, 0.55), M["metal"], 0.018)
    env_cube(r, "Surf rack | crossbar", (0, 1.15, 0), (1.45, 0.07, 0.07), M["metal"], 0.016)
    for i, color in enumerate((M["paint_teal"], M["deck_cream"], M["paint_coral"])):
        board = cube("Surf rack | board %02d" % i, (-0.48 + i * 0.48, 0.82, 0.02), (0.28, 0.05, 1.18), color, bevel=0.12)
        board.rotation_euler.x = 0.08
        parent_preserve_world(board, r)
    assets.append(("surfboard_rack", r))

    for name, root in assets:
        root["asset_id"] = name
        root["export_path"] = "assets/environment/" + name + ".glb"
    return assets, collection


def add_preview_camera_and_lights():
    preview = make_collection("90 | PRESENTATION - camera and studio lighting")
    bpy.ops.object.camera_add(location=(8.8, 6.1, 9.6))
    camera = bpy.context.object
    camera.name = "ArtReview_Camera"
    camera.rotation_euler = (math.radians(63), 0, math.radians(42))
    move_to_collection(camera, preview)
    bpy.context.scene.camera = camera
    camera.data.lens = 48
    for name, location, energy, size in [
        ("Key | large softbox", (4.0, 7.0, 5.0), 1100, 5.0),
        ("Fill | cool softbox", (-5.0, 4.0, 1.0), 750, 4.0),
        ("Rim | warm strip", (0.0, 5.0, -6.0), 1250, 3.0),
    ]:
        bpy.ops.object.light_add(type="AREA", location=location)
        light = bpy.context.object
        light.name = name
        light.data.energy = energy
        light.data.shape = "DISK"
        light.data.size = size
        move_to_collection(light, preview)
    world = bpy.context.scene.world
    if world:
        world.color = (0.12, 0.12, 0.12)
    bpy.context.scene.render.engine = "BLENDER_EEVEE"
    bpy.context.scene.render.resolution_x = 1600
    bpy.context.scene.render.resolution_y = 1000
    bpy.context.scene.render.resolution_percentage = 70
    bpy.context.scene.render.image_settings.file_format = "PNG"
    bpy.context.scene.render.film_transparent = False


def export_selected(filepath, objects, animations=False):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    ensure_object_mode()
    bpy.ops.object.select_all(action="DESELECT")
    valid = [obj for obj in objects if obj and obj.name in bpy.data.objects]
    for obj in valid:
        obj.select_set(True)
    if valid:
        bpy.context.view_layer.objects.active = valid[0]
    kwargs = dict(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_animations=animations,
        export_skins=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
    )
    if animations:
        kwargs["export_animation_mode"] = "ACTIONS"
        kwargs["export_nla_strips"] = False
        kwargs["export_force_sampling"] = True
    bpy.ops.export_scene.gltf(**kwargs)
    if not os.path.exists(filepath) or os.path.getsize(filepath) < 256:
        raise RuntimeError("GLB export failed or produced an empty file: " + filepath)


def export_environment_asset(name, root):
    old_location = root.location.copy()
    root.location = (0, 0, 0)
    bpy.context.view_layer.update()
    # Merge static prop meshes by material into one renderable per asset.
    # This removes hundreds of tiny GLTF nodes from dense architecture while
    # preserving all material slots and the Blender source scene hierarchy.
    mesh_objects = [obj for obj in root.children_recursive if obj.type == "MESH"]
    if mesh_objects and name != "bench":
        ensure_object_mode()
        bpy.ops.object.select_all(action="DESELECT")
        for obj in mesh_objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = mesh_objects[0]
        bpy.ops.object.join()
        merged = bpy.context.object
        merged.name = "ENV_Mesh_" + name
        if merged.parent != root:
            parent_preserve_world(merged, root)
        objects = [root, merged] + [obj for obj in root.children_recursive if obj.type != "MESH"]
        print("ENV_MESH_MERGED", name, "source_meshes=", len(mesh_objects), "materials=", len(merged.data.materials))
    else:
        objects = [root] + list(root.children_recursive)
    path = os.path.join(ENV_DIR, name + ".glb")
    export_selected(path, objects, animations=False)
    root.location = old_location
    bpy.context.view_layer.update()
    return path


def main():
    clear_scene()
    char_rig, char_mesh, char_collection = create_character()
    board_root, board_collection = create_board()
    skate_anim_rig, skate_anim_proxy, skate_anim_collection = create_skate_animation_source()
    recovery_rig, recovery_proxy, recovery_collection = create_recovery_source()
    environment_assets, environment_collection = create_environment_assets()
    add_preview_camera_and_lights()

    # Save the editable source before exporting the runtime deliverables.
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = 72
    bpy.context.scene.render.filepath = os.path.join(ART_DIR, "NEON_PUSH_ArtReview.png")
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART_DIR, "NEON_PUSH_ArtSource.blend"))

    # These exact paths are already consumed by skater_3d.gd.
    export_selected(os.path.join(ASSET_DIR, "skateboarder.glb"), [char_rig, char_mesh], animations=False)
    board_objects = [board_root] + list(board_root.children_recursive)
    export_selected(os.path.join(ASSET_DIR, "skateboard.glb"), board_objects, animations=False)

    skate_source_path = os.path.join(ASSET_DIR, "kenney_mini_skate", "Models", "GLB format", "character-skate-boy.glb")
    export_selected(skate_source_path, [skate_anim_rig, skate_anim_proxy], animations=True)

    recovery_path = os.path.join(ASSET_DIR, "animations", "kinemiq", "GLB", "Move_get_up_from_the_ground.glb")
    export_selected(recovery_path, [recovery_rig, recovery_proxy], animations=True)

    env_paths = [export_environment_asset(name, root) for name, root in environment_assets]
    manifest = {
        "generator": "skate_game/art/blender/build_neon_push_assets.py",
        "blender_scene": "art/NEON_PUSH_ArtSource.blend",
        "runtime_models": {
            "skater": "assets/skateboarder.glb",
            "skateboard": "assets/skateboard.glb",
            "skate_animation_source": "assets/kenney_mini_skate/Models/GLB format/character-skate-boy.glb",
            "ground_recovery_source": "assets/animations/kinemiq/GLB/Move_get_up_from_the_ground.glb",
        },
        "skate_animation_clips": [
            "idle", "skate-stand", "skate", "drive", "skate-air", "skate-grab",
            "jump", "fall", "crouch", "ollie", "kickflip", "heelflip", "pop-shove-it", "boardslide"
        ],
        "recovery_animation_clips": ["Move_get_up_from_the_ground"],
        "target_skeleton_bones": [bone.name for bone in char_rig.data.bones],
        "skate_animation_source_bones": [bone.name for bone in skate_anim_rig.data.bones],
        "recovery_source_bones": [bone.name for bone in recovery_rig.data.bones],
        "environment_models": ["assets/environment/" + name + ".glb" for name, _ in environment_assets],
        "files": [],
    }
    outputs = [
        os.path.join(ART_DIR, "NEON_PUSH_ArtSource.blend"),
        os.path.join(ASSET_DIR, "skateboarder.glb"),
        os.path.join(ASSET_DIR, "skateboard.glb"),
        skate_source_path,
        recovery_path,
    ] + env_paths
    for path in outputs:
        manifest["files"].append({
            "path": os.path.relpath(path, ROOT).replace(os.sep, "/"),
            "bytes": os.path.getsize(path),
        })
    with open(os.path.join(ART_DIR, "asset_manifest.json"), "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, ensure_ascii=False, indent=2)
        handle.write("\n")

    print("NEON_PUSH_BLENDER_BUILD_OK")
    print("Skater bones:", len(char_rig.data.bones))
    print("Skate animation clips:", ", ".join(manifest["skate_animation_clips"]))
    print("Environment models:", len(environment_assets))
    print("Runtime assets exported:", len(outputs))


if __name__ == "__main__":
    main()
