"""Rich visual foliage-only derivatives of existing licensed source scans.

The existing physical wood surfaces, root centers and layout bounds are
NOT regenerated. Runtime appends these full source leaf/twig islands to
the exact original near/far woody surfaces; existing collider unchanged.

blender --background --python tools/derive_upland_rich_canopies.py -- <godot root>
"""
import bpy
import bmesh
import random
import math
import sys
from pathlib import Path
from mathutils import Vector
root = Path(sys.argv[sys.argv.index("--") + 1])
out = root / "assets/models"
BUDGET = {
    "windswept_tree": (
        {"island_tree_02_leaves": 15000, "island_tree_02_branches": 5000},
        {"island_tree_02_leaves": 3000, "island_tree_02_branches": 1200}),
    "pine": (
        {"pine_sapling_small_twig": 4250},
        {"pine_sapling_small_twig": 1250}),
    "alpine_fir": (
        {"fir_sapling_medium_twigs": 16500},
        {"fir_sapling_medium_twigs": 3950}),
}
def tri_count(obj):
    return sum(len(f.vertices)-2 for f in obj.data.polygons)
def material(obj):
    return obj.data.materials[obj.data.polygons[0].material_index].name.removesuffix(".001")
def complete_islands(obj,target,seed,medium):
    total=tri_count(obj)
    bm=bmesh.new();bm.from_mesh(obj.data)
    pending=set(bm.verts)
    islands=[]
    while pending:
        v=pending.pop();stack=[v];group=[v]
        while stack:
            a=stack.pop()
            for edge in a.link_edges:
                b=edge.other_vert(a)
                if b in pending:
                    pending.remove(b);stack.append(b);group.append(b)
        faces=set(f for v in group for f in v.link_faces)
        if faces:
            tri=sum(len(f.verts)-2 for f in faces)
            center=sum((v.co for v in group),Vector())/len(group)
            islands.append((center,group,tri))
    islands.sort(key=lambda i:(round(i[0].x,5),round(i[0].y,5),round(i[0].z,5),len(i[1])))
    rng=random.Random(seed)
    rng.shuffle(islands)
    keep=set();count=0
    enlarge=min(2.7 if medium else 1.52,math.sqrt(total/target)*.8)
    for center,group,tri in islands:
        if count+tri>target and count>0:continue
        count+=tri;keep.update(group)
        for v in group:v.co=center+(v.co-center)*max(1.0,enlarge)
        if count>=target-3:break
    assert target*.8<=count<=target,(obj.name,count,target)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v not in keep],context="VERTS")
    bm.to_mesh(obj.data);bm.free()
    return count,len(islands)
for id,modes in BUDGET.items():
    for mid,targets in enumerate(modes):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(out/(id+".glb")))
        objs=[x for x in bpy.context.scene.objects if x.type=="MESH"]
        assert len(objs)==1
        obj=objs[0]
        bpy.context.view_layer.objects.active=obj
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.separate(type="MATERIAL")
        bpy.ops.object.mode_set(mode="OBJECT")
        canopy=[]
        report={}
        for i,obj in enumerate([x for x in bpy.context.scene.objects if x.type=="MESH"]):
            name=material(obj)
            if name not in targets:continue
            count,n=complete_islands(obj,targets[name],73499+mid*814+i*301,bool(mid))
            report[name]=(count,n)
            canopy.append(obj)
        assert len(canopy)==len(targets)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in canopy:obj.select_set(True)
        bpy.context.view_layer.objects.active=canopy[0]
        if len(canopy)>1:bpy.ops.object.join()
        for mat in bpy.data.materials:
            mat.use_nodes=False
            mat.diffuse_color=(.5,.5,.5,1.0)
        file=out/(id+("_upland_canopy_mid.glb" if mid else "_upland_canopy_near.glb"))
        bpy.ops.export_scene.gltf(filepath=str(file),export_format="GLB",
                                  export_materials="EXPORT",export_texcoords=True,
                                  export_normals=True,export_tangents=False,
                                  use_selection=True)
        print("UPLAND RICH FOLIAGE",id,"mid" if mid else "near",report)
