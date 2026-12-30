import bpy,pathlib,json,math
from mathutils import Vector
p=pathlib.Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(p/'official-objaverse-source.glb'))
scene=bpy.context.scene
mesh=[o for o in scene.objects if o.type=='MESH'];vertices=sum(len(o.data.vertices) for o in mesh);triangles=sum(len(o.data.polygons) for o in mesh)
assert vertices>300000 and triangles==485900,(vertices,triangles)
coords=[o.matrix_world@Vector(v) for o in mesh for v in o.bound_box];bounds=[[min(v[i] for v in coords) for i in range(3)],[max(v[i] for v in coords) for i in range(3)]]
scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=8;scene.cycles.use_denoising=False;scene.render.resolution_x=640;scene.render.resolution_y=480;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.film_transparent=False;scene.render.threads_mode='FIXED';scene.render.threads=2
scene.world=bpy.data.worlds.new('Neutral Source Preview');scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.025,.025,.025,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=1
scene.view_settings.view_transform='Standard';scene.view_settings.look='None';scene.view_settings.exposure=0;scene.view_settings.gamma=1
bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO';cam.data.clip_start=.1;cam.data.clip_end=200
views=[('01-actual-entire-source',(36,-44,37),(0,0,0),57),('02-actual-hut-sunlit-roof',(15,-14,9),(-.7,3.2,2.4),16),('03-actual-hut-shadow-roof',(-15,12,8),(-.7,3.2,2.4),16)]
rows=[]
for name,eye,target,size in views:
 cam.location=eye;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.ortho_scale=size;scene.render.filepath=str(p/(name+'.png'));bpy.ops.render.render(write_still=True);rows.append({'name':name,'actual_camera_position':eye,'actual_camera_aim':target,'actual_orthographic_scale_archive_units':size,'rendered_png':name+'.png'})
(p/'actual-blender-source-preview.json').write_text(json.dumps({'actual_source_mesh_vertices':vertices,'actual_source_triangles':triangles,'actual_imported_bounds_archive_units':bounds,'actual_renderer':'Blender Cycles CPU','actual_source_material_original_unlit':True,'actual_source_current_lighting':'original baked illumination only; neutral world, no lights, standard view; no authored albedo or relight','physical_scale_claim':False,'gameplay_claim':False,'rows':rows},indent=2)+'\n')
