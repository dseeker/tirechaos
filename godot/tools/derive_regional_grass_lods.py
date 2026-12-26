"""Geometry-only complete blade islands from original CC0 Poly Haven grass.
No texture regeneration. Reproducible native LODs for regional vegetation.
blender --background --python tools/derive_regional_grass_lods.py -- <godot root>
"""
import bpy,bmesh,sys,random,math
from pathlib import Path
from mathutils import Vector
root=Path(sys.argv[sys.argv.index("--")+1])
for kind,targets in {"grass_medium_01":{"tall_a":(100,38),"tall_b":(100,38),"tall_c":(110,40)},"grass_medium_02":{"a":(145,52),"c":(165,60)}}.items():
 for lod in range(2):
  bpy.ops.wm.read_factory_settings(use_empty=True)
  bpy.ops.import_scene.gltf(filepath=str(root/"assets/irish_surface"/(kind+".glb")))
  keep=[]
  for obj in sorted([o for o in bpy.context.scene.objects if o.type=="MESH"],key=lambda o:o.name):
   target=targets.get(obj.name)
   if target is None:continue
   target=target[lod]
   bm=bmesh.new();bm.from_mesh(obj.data);bm.verts.ensure_lookup_table()
   pending=set(bm.verts);islands=[]
   while pending:
    a=min(pending,key=lambda v:v.index);pending.remove(a);stack=[a];group=[a]
    while stack:
     a=stack.pop()
     for edge in a.link_edges:
      b=edge.other_vert(a)
      if b in pending:pending.remove(b);stack.append(b);group.append(b)
    faces=set(f for v in group for f in v.link_faces)
    if faces:
     tris=sum(len(f.verts)-2 for f in faces)
     anchor=sum((v.co for v in group),Vector())/len(group)
     low=min(v.co.z for v in group)
     islands.append((anchor,group,tris,low))
   islands.sort(key=lambda i:(i[0].x,i[0].y,i[0].z,min(v.index for v in i[1])))
   seed=sum(ord(c) for c in obj.name)+11837+lod*513
   random.Random(seed).shuffle(islands)
   selected=set();count=0
   for center,group,tris,low in islands:
    if count+tris>target and count>0:continue
    count+=tris;selected.update(group)
    # Widen whole blade while retaining root-to-tip height.
    for v in group:
     v.co.x=center.x+(v.co.x-center.x)*(1.55 if lod==0 else 1.9)
     v.co.y=center.y+(v.co.y-center.y)*(1.55 if lod==0 else 1.9)
   assert count>=target*.65 and count<=target,(obj.name,count,target)
   bmesh.ops.delete(bm,geom=[v for v in bm.verts if v not in selected],context="VERTS")
   bm.to_mesh(obj.data);bm.free()
   print("GRASS",kind,lod,obj.name,count,len(islands))
   keep.append(obj)
  assert len(keep)==len(targets)
  bpy.ops.object.select_all(action="DESELECT")
  for obj in keep:obj.select_set(True)
  for mat in bpy.data.materials:mat.use_nodes=False;mat.diffuse_color=(.4,.5,.3,1)
  bpy.ops.export_scene.gltf(filepath=str(root/"assets/models/upland_ground"/(kind+("-near.glb" if lod==0 else "-far.glb"))),export_format="GLB",export_materials="EXPORT",export_texcoords=True,export_normals=True,use_selection=True)
