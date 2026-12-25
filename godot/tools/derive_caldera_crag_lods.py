"""Generate UV-preserving geometry-only weathered outcrop LODs from the actual
audited Poly Haven scan derivatives. Rebind the original PBR maps in Godot.
blender --background --python tools/derive_caldera_crag_lods.py -- <project root>
"""
import bpy
import sys
from pathlib import Path
root = Path(sys.argv[sys.argv.index("--") + 1])
for id in ("caldera_crag_a", "caldera_crag_b"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(root / "assets/models" / (id + ".glb")))
    meshes = [x for x in bpy.context.scene.objects if x.type == "MESH"]
    assert len(meshes) == 1
    obj = meshes[0]
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    tris = sum(len(p.vertices)-2 for p in obj.data.polygons)
    mod = obj.modifiers.new("SourceScanLOD", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = min(1.0, 360 / tris)
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.clear()
    out = root / "assets/models" / (id + "_lod360.glb")
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB",
                              export_materials="NONE", export_texcoords=True,
                              export_normals=True, export_tangents=False,
                              use_selection=True)
    print("CALDERA CRAG LOD", id, tris, "->", sum(len(p.vertices)-2 for p in obj.data.polygons),
          "UVs", len(obj.data.uv_layers), "path", out)
