"""UV-preserving geometry-only near and far forms of the existing audited
Poly Haven Mountainside scan. Original photographs/materials are rebound at
runtime, never re-encoded. Blender --background --python <script> -- godot
"""
import bpy
import sys
from pathlib import Path
root=Path(sys.argv[sys.argv.index('--')+1])
for label,cap in [('near',4800),('far',600)]:
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(root/'assets/models/alpine_cliff.glb'))
 objs=[o for o in bpy.context.scene.objects if o.type=='MESH'];assert len(objs)==1
 o=objs[0];bpy.context.view_layer.objects.active=o;o.select_set(True)
 n=sum(len(p.vertices)-2 for p in o.data.polygons)
 mod=o.modifiers.new('OriginalScanMetricLOD','DECIMATE');mod.decimate_type='COLLAPSE';mod.ratio=min(1.,cap/n);mod.use_collapse_triangulate=True
 bpy.ops.object.modifier_apply(modifier=mod.name);o.data.materials.clear()
 dest=root/'assets/models'/f'dolomite_cliff_{label}.glb'
 bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',export_materials='NONE',export_texcoords=True,export_normals=True,export_tangents=False,use_selection=True)
 print('DOLOMITE SOURCE LOD',label,n,'->',sum(len(p.vertices)-2 for p in o.data.polygons),'UVs',len(o.data.uv_layers),dest)
