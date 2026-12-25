"""Generate small *real scan* derivatives, not a second downloaded asset.

blender --background --python tools/derive_caldera_clast_lods.py -- <project root>
"""
import bpy
import sys
from pathlib import Path
root = Path(sys.argv[sys.argv.index("--") + 1])
source = root / "assets/models/caldera_angular_stone.glb"
for count in (300, 120):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes = [x for x in bpy.context.scene.objects if x.type == "MESH"]
    assert len(meshes) == 1
    obj = meshes[0]
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    tris = sum(len(p.vertices)-2 for p in obj.data.polygons)
    mod = obj.modifiers.new("SourceScanLOD", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = count / tris
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.clear()
    out = root / f"assets/models/caldera_angular_stone_lod{count}.glb"
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB",
                              export_materials="NONE", export_texcoords=True,
                              export_normals=True, export_tangents=False,
                              use_selection=True)
    print("CALDERA SCAN LOD", count, sum(len(p.vertices)-2 for p in obj.data.polygons),
          "UVs", len(obj.data.uv_layers), "path", out)
