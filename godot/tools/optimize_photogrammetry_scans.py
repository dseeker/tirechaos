"""Blender 4.3: recenter original mesh variants, make bounded LODs, keep UVs."""
import bpy, json, pathlib, sys
from mathutils import Vector
base=pathlib.Path(sys.argv[sys.argv.index('--')+1]).resolve()
raw=base/'raw'
out=base/'geometry'
out.mkdir(exist_ok=True)
budgets={'rock_09':(850,160),'rock_moss_set_02':(550,120),'tree_stump_01':(3600,600),'dry_branches_medium_01':(900,500),'dead_tree_trunk':(3600,700)}
stats={}
def activate(o):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=o
    o.select_set(True)
def triangles(mesh):
    mesh.calc_loop_triangles()
    return len(mesh.loop_triangles)
def bounds(mesh):
    return [min(x.co[k] for x in mesh.vertices) for k in range(3)],[max(x.co[k] for x in mesh.vertices) for k in range(3)]
for asset,(n,f) in budgets.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(raw/asset/f'{asset}_1k.gltf'))
    originals=sorted([obj for obj in bpy.context.scene.objects if obj.type=='MESH'],key=lambda x:x.name)
    rows=[]
    for i,src in enumerate(originals):
        nm=f'variant_{i:02d}'
        oldname=src.name
        # Bake exact world-space transform (including source scale and orientation).
        rawmesh=src.data.copy()
        rawmesh.transform(src.matrix_world)
        lo,hi=bounds(rawmesh)
        pivot=Vector(((lo[0]+hi[0])/2,(lo[1]+hi[1])/2,lo[2]))
        for v in rawmesh.vertices:v.co-=pivot
        rawmesh.update()
        blo,bhi=bounds(rawmesh)
        source_tri=triangles(rawmesh)
        row={'name':nm,'source_node':oldname,'source_triangles':source_tri,'size_m_blender_xyz':[round(bhi[k]-blo[k],6) for k in range(3)],'tiers':{}}
        for tag,target in [('near',n),('far',f)]:
            obj=bpy.data.objects.new(nm+'_'+tag,rawmesh.copy())
            bpy.context.collection.objects.link(obj)
            activate(obj)
            m=obj.modifiers.new('BUDGETED_TRIANGLES','DECIMATE');m.decimate_type='COLLAPSE';m.ratio=min(1.,target/source_tri);m.use_collapse_triangulate=True
            bpy.ops.object.modifier_apply(modifier=m.name)
            l,h=bounds(obj.data)
            # Restore measured full-size extents after decimation (no popping in LOD).
            for v in obj.data.vertices:
                for k in range(3):
                    if h[k]-l[k]>0.000001:v.co[k]=blo[k]+(v.co[k]-l[k])*(bhi[k]-blo[k])/(h[k]-l[k])
            obj.data.update()
            # This asset is an opaque natural object, no duplicate visual copies at runtime.
            row['tiers'][tag]={'triangles':triangles(obj.data), 'size_m_blender_xyz':[round(bounds(obj.data)[1][k]-bounds(obj.data)[0][k],6) for k in range(3)], 'uv_layers':len(obj.data.uv_layers)}
        bpy.data.objects.remove(src,do_unlink=True)
        rows.append(row)
    for o in list(bpy.context.scene.objects):
        if o.type!='MESH':bpy.data.objects.remove(o,do_unlink=True)
    bpy.ops.export_scene.gltf(filepath=str(out/f'{asset}.gltf'),export_format='GLTF_SEPARATE',export_materials='NONE',export_normals=True,export_texcoords=True,export_tangents=True,export_apply=True,export_yup=True)
    stats[asset]=rows
    print('OPTIMIZED',asset, json.dumps(rows),flush=True)
(out/'optimize_manifest.json').write_text(json.dumps(stats,indent=2)+'\n')
