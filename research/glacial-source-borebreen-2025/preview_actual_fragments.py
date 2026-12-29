import bpy,math,pathlib,sys,json
from mathutils import Vector
args=sys.argv[sys.argv.index("--")+1:];root=pathlib.Path(args[0]);out=root/"preview";out.mkdir(exist_ok=True)
for path in sorted((root/"fragments").glob("*.glb")):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(path))
 scene=bpy.context.scene
 obj=[o for o in scene.objects if o.type=="MESH"][0]
 # The actual imported GLB source COLOR_0 and normals, no new texture.
 assert len(obj.data.color_attributes)>0
 mat=obj.data.materials[0];assert mat.use_nodes
 print("ACTUAL IMPORT",path.name,"verts",len(obj.data.vertices),"polys",len(obj.data.polygons),"attribute",[(x.name,x.data_type,x.domain) for x in obj.data.color_attributes],"material nodes",[n.type for n in mat.node_tree.nodes],flush=True)
 color=[n for n in mat.node_tree.nodes if n.type in ("VERTEX_COLOR","ATTRIBUTE")]
 assert len(color)>0
 scene.render.engine="CYCLES";scene.cycles.device="CPU";scene.cycles.samples=24;scene.cycles.use_denoising=False
 scene.render.resolution_x=720;scene.render.resolution_y=540;scene.render.resolution_percentage=100;scene.render.image_settings.file_format="PNG"
 scene.render.threads_mode="FIXED";scene.render.threads=2
 scene.world=bpy.data.worlds.new("Neutral inspection sky");scene.world.use_nodes=True
 scene.world.node_tree.nodes["Background"].inputs[0].default_value=(.24,.27,.31,1);scene.world.node_tree.nodes["Background"].inputs[1].default_value=.65
 scene.view_settings.view_transform="AgX";scene.view_settings.exposure=0.;scene.view_settings.gamma=1.
 def light(name,pos,power,size):
  data=bpy.data.lights.new(name,"AREA");data.energy=power;data.shape="DISK";data.size=size
  node=bpy.data.objects.new(name,data);scene.collection.objects.link(node);node.location=pos;node.rotation_euler=(-node.location).to_track_quat("-Z","Y").to_euler()
 light("Broad neutral key",Vector((4,-6,9)),900,5);light("Neutral fill",Vector((-5,3,4)),350,4)
 camera=bpy.data.cameras.new("Inspection fixed ortho");cam=bpy.data.objects.new("Inspection fixed ortho",camera);scene.collection.objects.link(cam);scene.camera=cam;camera.type="ORTHO";camera.ortho_scale=4.8
 # GLTF importer converts measured game Y-up into Blender Z-up automatically.
 for j,eye in enumerate((Vector((5,-7,4.7)),Vector((-6,6,2.1)),Vector((4,-4,-1.7)))):
  cam.location=eye;cam.rotation_euler=(-eye).to_track_quat("-Z","Y").to_euler()
  scene.render.filepath=str(out/(path.stem+f"-view{j}.png"));bpy.ops.render.render(write_still=True)
print("ACTUAL SOURCE PREVIEWS COMPLETE")
