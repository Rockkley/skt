#!/usr/bin/env python3
"""Validate Blender GLB deliverables without third-party Python modules."""
import json
import os
import struct
import sys

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else "skate_game")


def read_glb(path):
    with open(path, "rb") as stream:
        header = stream.read(12)
        if len(header) != 12:
            raise RuntimeError(f"Truncated GLB header: {path}")
        magic, version, total_length = struct.unpack("<4sII", header)
        if magic != b"glTF" or version != 2:
            raise RuntimeError(f"Invalid GLB v2 header: {path}")
        if total_length != os.path.getsize(path):
            raise RuntimeError(f"GLB length mismatch: {path}")
        while stream.tell() < total_length:
            chunk_header = stream.read(8)
            if len(chunk_header) != 8:
                raise RuntimeError(f"Truncated GLB chunk header: {path}")
            chunk_length, chunk_type = struct.unpack("<II", chunk_header)
            chunk = stream.read(chunk_length)
            if len(chunk) != chunk_length:
                raise RuntimeError(f"Truncated GLB chunk: {path}")
            if chunk_type == 0x4E4F534A:
                return json.loads(chunk.decode("utf-8").rstrip(" \t\r\n\0"))
    raise RuntimeError(f"Missing GLB JSON chunk: {path}")


def require(path):
    full = os.path.join(ROOT, path)
    if not os.path.isfile(full) or os.path.getsize(full) < 256:
        raise RuntimeError(f"Missing or unexpectedly small asset: {path}")
    return full


hero = read_glb(require("assets/skateboarder.glb"))
board = read_glb(require("assets/skateboard.glb"))
skate_anim = read_glb(require("assets/kenney_mini_skate/Models/GLB format/character-skate-boy.glb"))
recovery = read_glb(require("assets/animations/kinemiq/GLB/Move_get_up_from_the_ground.glb"))

if not hero.get("meshes") or not hero.get("skins"):
    raise RuntimeError("Skater GLB must contain a mesh and a skin.")
if not board.get("meshes"):
    raise RuntimeError("Skateboard GLB has no mesh.")
hero_skin = hero["skins"][0]
hero_nodes = hero.get("nodes", [])
bone_names = {hero_nodes[index].get("name", "") for index in hero_skin.get("joints", [])}
required_bones = {
    "Hips", "Spine", "Spine1", "Spine2", "Head",
    "LeftArm", "RightArm", "LeftUpLeg", "RightUpLeg",
    "LeftLeg", "RightLeg", "LeftFoot", "RightFoot",
}
missing = sorted(required_bones - bone_names)
if missing:
    raise RuntimeError("Skater GLB missing required rig bones: " + ", ".join(missing))

required_clips = {
    "idle", "skate-stand", "skate", "drive", "skate-air", "skate-grab",
    "jump", "fall", "crouch", "ollie", "kickflip", "heelflip",
    "pop-shove-it", "boardslide",
}
skate_animations = skate_anim.get("animations", [])
clips = {animation.get("name", "") for animation in skate_animations}
missing_clips = sorted(required_clips - clips)
if missing_clips:
    raise RuntimeError("Skate animation GLB missing clips: " + ", ".join(missing_clips))
# Blender's glTF exporter may emit an additional helper/action record. Validate
# each required gameplay clip exactly once, without rejecting unrelated extras.
clip_name_counts = {
    name: sum(1 for animation in skate_animations if animation.get("name", "") == name)
    for name in required_clips
}
duplicate_clips = sorted(name for name, count in clip_name_counts.items() if count > 1)
if duplicate_clips:
    raise RuntimeError("Duplicate required skate animation clips: " + ", ".join(duplicate_clips))

# Validate actual GLTF animation channels, not just animation names. Every required
# clip must animate multiple joints of the seven-bone skate rig over a non-zero
# time interval. This catches empty actions and clips accidentally exported
# with only a static pose.
skate_skins = skate_anim.get("skins", [])
if not skate_skins:
    raise RuntimeError("Skate animation source must contain a skinned rig.")
skate_nodes = skate_anim.get("nodes", [])
skate_joint_indices = set(skate_skins[0].get("joints", []))
skate_joint_names = {
    skate_nodes[index].get("name", "")
    for index in skate_joint_indices
    if index < len(skate_nodes)
}
required_source_bones = {
    "root", "torso", "head", "arm-left", "arm-right", "leg-left", "leg-right",
}
if not required_source_bones.issubset(skate_joint_names):
    raise RuntimeError(
        "Skate animation source rig is missing bones: "
        + ", ".join(sorted(required_source_bones - skate_joint_names))
    )

validated_clips = set()
for animation in skate_animations:
    animation_name = animation.get("name", "<unnamed>")
    if animation_name not in required_clips:
        continue
    channels = animation.get("channels", [])
    samplers = animation.get("samplers", [])
    animated_joints = set()
    animated_paths = set()
    time_intervals = []
    for channel in channels:
        target = channel.get("target", {})
        node_index = target.get("node")
        if node_index is None or node_index >= len(skate_nodes):
            continue
        node_name = skate_nodes[node_index].get("name", "")
        if node_index in skate_joint_indices:
            animated_joints.add(node_name)
            animated_paths.add((node_name, target.get("path", "")))
        sampler_index = channel.get("sampler")
        if sampler_index is None or sampler_index >= len(samplers):
            raise RuntimeError(
                "Animation %s references a missing sampler." % animation_name
            )
        input_index = samplers[sampler_index].get("input")
        accessors = skate_anim.get("accessors", [])
        if input_index is None or input_index >= len(accessors):
            raise RuntimeError(
                "Animation %s has a missing time accessor." % animation_name
            )
        time_accessor = accessors[input_index]
        if time_accessor.get("count", 0) < 2:
            raise RuntimeError(
                "Animation %s contains a single-sample track." % animation_name
            )
        bounds = time_accessor.get("min", []) + time_accessor.get("max", [])
        if len(bounds) < 2 or bounds[1] <= bounds[0]:
            raise RuntimeError(
                "Animation %s has no non-zero time range." % animation_name
            )
        time_intervals.append((bounds[0], bounds[1]))
    if len(animated_joints) < 3:
        raise RuntimeError(
            "Animation %s only animates %d rig joints; expected at least 3."
            % (animation_name, len(animated_joints))
        )
    if len(animated_paths) < 3 or not time_intervals:
        raise RuntimeError(
            "Animation %s has insufficient animated bone channels."
            % animation_name
        )
    validated_clips.add(animation_name)

if validated_clips != required_clips:
    raise RuntimeError(
        "Required skate clips were not fully validated: "
        + ", ".join(sorted(required_clips - validated_clips))
    )

recovery_clips = {animation.get("name", "") for animation in recovery.get("animations", [])}
if "Move_get_up_from_the_ground" not in recovery_clips:
    raise RuntimeError("Recovery GLB missing Move_get_up_from_the_ground clip.")
recovery_bone_names = {
    recovery.get("nodes", [])[index].get("name", "")
    for index in recovery.get("skins", [{}])[0].get("joints", [])
} if recovery.get("skins") else set()
required_recovery_bones = {
    "pelvis", "spine01", "spine02", "spine03", "neck01", "head",
    "claviclel", "upperarml", "lowerarml", "handl", "thighl", "calfl", "footl", "balll",
    "clavicler", "upperarmr", "lowerarmr", "handr", "thighr", "calfr", "footr", "ballr",
}
missing_recovery = sorted(required_recovery_bones - recovery_bone_names)
if missing_recovery:
    raise RuntimeError("Recovery GLB missing source rig bones: " + ", ".join(missing_recovery))

environment = [
    "quarterpipe", "kicker", "stair_set", "handrail", "manual_pad", "bench",
    "street_lamp", "bus_stop", "trash_can", "street_tree", "palm_tree",
    "urban_apartment", "urban_corner_shop", "urban_warehouse", "urban_residential",
    "shipping_container", "wood_pallet", "forklift", "road_guardrail",
    "wind_turbine", "lifeguard_tower", "surfboard_rack",
]
for name in environment:
    path = require("assets/environment/" + name + ".glb")
    if not read_glb(path).get("meshes"):
        raise RuntimeError("Environment model has no mesh: " + name)

manifest_path = require("art/asset_manifest.json")
with open(manifest_path, "r", encoding="utf-8") as stream:
    manifest = json.load(stream)
if len(manifest.get("environment_models", [])) != len(environment):
    raise RuntimeError("Asset manifest environment model count does not match.")
manifest_clips = set(manifest.get("skate_animation_clips", []))
if manifest_clips != required_clips:
    raise RuntimeError("Asset manifest skate clip list does not match exported GLB animations.")

print("BLENDER_ASSET_SMOKE_OK")
print("Hero mesh: %d meshes, %d bones" % (len(hero.get("meshes", [])), len(bone_names)))
print("Skate clips: " + ", ".join(sorted(clips)))
print("Recovery clip: Move_get_up_from_the_ground")
print("Environment models: %d" % len(environment))
