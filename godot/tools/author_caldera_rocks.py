import bpy,sys,pathlib,json
source=pathlib.Path(sys.argv[sys.argv.index('--')+1])
dest=pathlib.Path(sys.argv[sys.argv.index('--')+2])
for asset,label,budget in [('rock_face_01','caldera_crag_a',7200),('rock_face_02','caldera_crag_b',6800),('rock_07','caldera_angular_stone',4000)]:
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(source/asset/f'{asset}.gltf'))
 meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
 print('ASSET',asset,'meshes',len(meshes))
 for o in meshes:
  tris=sum(max(0,len(p.vertices)-2) for p in o.data.polygons)
  bpy.context.view_layer.objects.active=o;o.select_set(True)
  mod=o.modifiers.new('Game mesh silhouette budget','DECIMATE');mod.decimate_type='COLLAPSE';mod.ratio=min(1.,budget/tris)
  bpy.ops.object.modifier_apply(modifier=mod.name)
  after=sum(max(0,len(p.vertices)-2) for p in o.data.polygons)
  print('GEOMETRY',o.name,tris,'->',after,'bounds',list(o.dimensions))
 bpy.ops.export_scene.gltf(filepath=str(dest/f'{label}.glb'),export_format='GLB',export_image_format='AUTO',export_apply=True,export_yup=True)
