"""Geometry-only LODs from the actual existing licensed Poly Haven sources.

blender --background --python tools/derive_upland_hlod.py -- <godot root>
Preserve source UVs and material identity. Woody/rock shape uses collapse
decimation; foliage retains complete connected cards, never clipped halves.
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
# Per source material targets, near then far. Match by actual source name.
TREE = {
    "windswept_tree": (
        {"island_tree_02": 2000, "island_tree_02_branches": 2600, "island_tree_02_leaves": 5200},
        {"island_tree_02": 250, "island_tree_02_branches": 540, "island_tree_02_leaves": 1000}),
    "pine": (
        {"pine_sapling_small_bark": 63, "pine_sapling_small_twig": 1750},
        {"pine_sapling_small_bark": 63, "pine_sapling_small_twig": 390}),
    "alpine_fir": (
        {"fir_sapling_medium_branches_dead": 420, "fir_sapling_medium_branches": 1300, "fir_sapling_medium_twigs": 5700},
        {"fir_sapling_medium_branches_dead": 85, "fir_sapling_medium_branches": 280, "fir_sapling_medium_twigs": 1060}),
}
def tri_count(obj):
    return sum(len(f.vertices)-2 for f in obj.data.polygons)
def simplify(obj, target):
    total = tri_count(obj)
    if total <= target:
        return
    bpy.context.view_layer.objects.active = obj
    mod = obj.modifiers.new("SourceScanLOD", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = target / total
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
def foliage(obj, target, seed, far):
    total = tri_count(obj)
    if total <= target:
        return
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    pending = set(bm.verts)
    islands = []
    while pending:
        v = pending.pop()
        stack = [v]
        group = [v]
        while stack:
            a = stack.pop()
            for e in a.link_edges:
                b = e.other_vert(a)
                if b in pending:
                    pending.remove(b)
                    stack.append(b)
                    group.append(b)
        faces = set(f for v in group for f in v.link_faces)
        if faces:
            tri = sum(len(f.verts)-2 for f in faces)
            center = sum((v.co for v in group), Vector()) / len(group)
            islands.append((center, group, tri))
    # Deterministic complete islands with broadly stratified selection.
    islands.sort(key=lambda i: (round(i[0].x,5),round(i[0].y,5),round(i[0].z,5),len(i[1])))
    rng = random.Random(seed)
    rng.shuffle(islands)
    keep = set()
    count = 0
    enlarge = min(2.40 if far else 1.65, math.sqrt(total/target)*0.63)
    for center, group, tri in islands:
        if count + tri > target and count > 0:
            continue
        count += tri
        keep.update(group)
        # Enlarge a complete original needle/card island, not random clipped
        # faces. It covers similar canopy area at the projected LOD size.
        for v in group:
            v.co = center + (v.co-center)*max(1.0,enlarge)
        if count >= target-3:
            break
    if count < target*0.25:  # connected geometry, use native decimation instead
        bm.free()
        simplify(obj,target)
        return
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v not in keep],context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return [x for x in bpy.context.scene.objects if x.type=="MESH"]
def plain_materials():
    # Keep glTF source names for exact runtime material rebinding, omit images.
    for mat in bpy.data.materials:
        mat.use_nodes=False
        mat.diffuse_color=(0.5,0.5,0.5,1.0)
def export(objects,path):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",
                              export_materials="EXPORT",export_texcoords=True,
                              export_normals=True,export_tangents=False,
                              use_selection=True)
def active_material(obj):
    idx=obj.data.polygons[0].material_index
    return obj.data.materials[idx].name.removesuffix(".001")
for source,budgets in TREE.items():
    for far,targets in enumerate(budgets):
        objs=load(out/(source+".glb"))
        assert len(objs)==1
        obj=objs[0]
        bpy.context.view_layer.objects.active=obj
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.separate(type="MATERIAL")
        bpy.ops.object.mode_set(mode="OBJECT")
        objs=[x for x in bpy.context.scene.objects if x.type=="MESH"]
        counts={}
        for i,obj in enumerate(objs):
            name=active_material(obj)
            limit=targets[name]
            leaves=("leaves" in name or "twig" in name or name=="island_tree_02_branches")
            if leaves: foliage(obj,limit,10731+far*333+i*71,bool(far))
            else: simplify(obj,limit)
            counts[name]=tri_count(obj)
        # Combine into single native MultiMesh-capable source with retained
        # material surfaces; same source coordinate system and UVs.
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objs:obj.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        bpy.ops.object.join()
        plain_materials()
        file=out/(source+("_upland_far.glb" if far else "_upland_near.glb"))
        export([bpy.context.view_layer.objects.active],file)
        print("UPLAND TREE",source,"far" if far else "near",counts)
# Weathered substantial boulder and 3 distinct mossy source geometry stones.
for far,limit in ((False,2200),(True,330)):
    objs=load(out/"boulder.glb")
    # Original photogrammetry asset contains split source vertices at UV
    # seams. Weld spatially identical positions; loop UVs remain per-face.
    bm=bmesh.new();bm.from_mesh(objs[0].data)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00008)
    bm.to_mesh(objs[0].data);bm.free()
    simplify(objs[0],limit);plain_materials()
    assert tri_count(objs[0])<=limit, "Boulder LOD budget not achieved"
    export(objs,out/("boulder_upland_far.glb" if far else "boulder_upland_near.glb"))
    print("UPLAND BOULDER",far,tri_count(objs[0]))
# Three full original wall-stone source geometries, LODs are their true
# topology decimations, normalized source sizes and moss UVs retained.
for far,limit in ((False,1200),(True,220)):
    objs=load(out/"farm_wall_stones.glb")
    objs=sorted(objs,key=lambda o:o.name)
    keep=[objs[i] for i in [0,2,4]]
    for obj in keep:simplify(obj,limit)
    plain_materials()
    export(keep,out/("upland_moss_stones_far.glb" if far else "upland_moss_stones_near.glb"))
    print("UPLAND MOSS",far,[tri_count(o) for o in keep])
# Low plant source has two actual UV-mapped leaf variants, material bound
# to the original photographed atlas by Godot; complete card sampling.
for far,limit in ((False,450),(True,150)):
    objs=load(root/"assets/irish_surface/shrub_03.glb")
    objs.sort(key=lambda x:x.name)
    for i,obj in enumerate(objs):foliage(obj,limit,38651+i*41+far*901,bool(far))
    export(objs,out/("upland_scrub_far.glb" if far else "upland_scrub_near.glb"))
    print("UPLAND SCRUB",far,[tri_count(o) for o in objs])
