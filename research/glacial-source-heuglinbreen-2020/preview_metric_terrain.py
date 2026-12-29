import bpy,pathlib,sys,json,math
from mathutils import Vector
root=pathlib.Path(sys.argv[sys.argv.index("--")+1]);out=root/"terrain-preview";out.mkdir(exist_ok=True)
manifest=json.loads((root/"terrain-fragments"/"FRAGMENT-MANIFEST.json").read_text())
for path in sorted((root/"terrain-fragments").glob("*.glb")):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(path))
 scene=bpy.context.scene;obj=[o for o in scene.objects if o.type=="MESH"][0];mat=obj.data.materials[0]
 assert len(obj.data.uv_layers)>0 and mat.use_nodes
 nt=mat.node_tree;image_nodes=[n for n in nt.nodes if n.type=="TEX_IMAGE" and n.image]
 assert len(image_nodes)==1; tex=image_nodes[0]
 assert tuple(tex.image.size) in ((1184,1059),(875,843))
 coords=[obj.matrix_world @ v.co for v in obj.data.vertices]
 lo=Vector(tuple(min(v[i] for v in coords) for i in range(3)));hi=Vector(tuple(max(v[i] for v in coords) for i in range(3)))
 extent=hi-lo;center=(lo+hi)*.5;size=max(extent.x,extent.y)
 print("ACTUAL SOURCE TERRAIN",path.name,len(obj.data.vertices),len(obj.data.polygons),"bounds",lo,hi,"photo",tuple(tex.image.size),flush=True)
 scene.render.engine="CYCLES";scene.cycles.device="CPU";scene.cycles.samples=16;scene.cycles.use_denoising=False
 scene.render.resolution_x=960;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.render.image_settings.file_format="PNG"
 scene.render.threads_mode="FIXED";scene.render.threads=2
 scene.world=bpy.data.worlds.new("Neutral inspection sky");scene.world.use_nodes=True
 scene.world.node_tree.nodes["Background"].inputs[0].default_value=(.24,.27,.31,1);scene.world.node_tree.nodes["Background"].inputs[1].default_value=.65
 scene.view_settings.view_transform="AgX";scene.view_settings.exposure=0.;scene.view_settings.gamma=1.
 sun=bpy.data.lights.new("Neutral review sun","SUN");sun.energy=1.5;sun.angle=.12;sobj=bpy.data.objects.new("Neutral review sun",sun);scene.collection.objects.link(sobj);sobj.rotation_euler=Vector((.4,.6,-1)).to_track_quat("-Z","Y").to_euler()
 camera=bpy.data.cameras.new("Actual source fixed inspection");cam=bpy.data.objects.new("Actual source fixed inspection",camera);scene.collection.objects.link(cam);scene.camera=cam;camera.type="ORTHO";camera.ortho_scale=size*1.35
 for j,offset in enumerate((Vector((.8,-1,.7)),Vector((-.9,.7,.42)),Vector((.03,-.05,1.3)))):
  cam.location=center+offset*size;cam.rotation_euler=(center-cam.location).to_track_quat("-Z","Y").to_euler()
  scene.render.filepath=str(out/(path.stem+f"-lit{j}.png"));bpy.ops.render.render(write_still=True)
 # Actual source photographed diffuse, baked illumination, shown without relighting for independent texture inspection.
 outnode=next(n for n in nt.nodes if n.type=="OUTPUT_MATERIAL");em=nt.nodes.new("ShaderNodeEmission");nt.links.new(tex.outputs["Color"],em.inputs["Color"]);nt.links.new(em.outputs[0],outnode.inputs["Surface"])
 scene.view_settings.view_transform="Standard";scene.view_settings.exposure=0.;scene.view_settings.gamma=1.
 cam.location=center+Vector((.8,-1,.7))*size;cam.rotation_euler=(center-cam.location).to_track_quat("-Z","Y").to_euler()
 scene.render.filepath=str(out/(path.stem+"-source-photo-only.png"));bpy.ops.render.render(write_still=True)
print("ACTUAL METRIC SOURCE TERRAIN PREVIEWS COMPLETE")

