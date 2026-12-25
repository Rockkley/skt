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
    print(f"BLENDER_BATCH_OK assets={len(names)} version={bpy.app.version_string}")

if __name__ == "__main__":
    main()
