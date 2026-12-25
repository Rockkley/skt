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

clips = {animation.get("name", "") for animation in skate_anim.get("animations", [])}
required_clips = {"drive", "skate", "skate-air", "skate-grab", "skate-stand", "fall", "jump"}
missing_clips = sorted(required_clips - clips)
if missing_clips:
    raise RuntimeError("Skate animation GLB missing clips: " + ", ".join(missing_clips))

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

print("BLENDER_ASSET_SMOKE_OK")
print("Hero mesh: %d meshes, %d bones" % (len(hero.get("meshes", [])), len(bone_names)))
print("Skate clips: " + ", ".join(sorted(clips)))
print("Recovery clip: Move_get_up_from_the_ground")
print("Environment models: %d" % len(environment))
