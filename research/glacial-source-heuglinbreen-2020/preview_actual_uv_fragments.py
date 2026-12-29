import bpy,math,pathlib,sys,json
from mathutils import Vector
args=sys.argv[sys.argv.index("--")+1:];root=pathlib.Path(args[0]);out=root/"preview";out.mkdir(exist_ok=True)
for path in sorted((root/"fragments").glob("*.glb")):
 if path.stem not in ("crevasse-ridge-609790","front-cliff-18196","embedded-serac-506583"):continue
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(path))
 scene=bpy.context.scene
 obj=[o for o in scene.objects if o.type=="MESH"][0]
 # Actual source UV and embedded exact photographed source crop.
 assert len(obj.data.uv_layers)>0
 mat=obj.data.materials[0];assert mat.use_nodes
 print("ACTUAL IMPORT",path.name,"verts",len(obj.data.vertices),"polys",len(obj.data.polygons),"attribute",[(x.name,x.data_type,x.domain) for x in obj.data.color_attributes],"material nodes",[n.type for n in mat.node_tree.nodes],flush=True)
 textures=[n.image for n in mat.node_tree.nodes if n.type=="TEX_IMAGE" and n.image is not None]
 assert len(textures)==1 and tuple(textures[0].size) in ((187,201),(197,204),(168,166),(203,204));print('ACTUAL SOURCE UV TEXTURE',tuple(textures[0].size),flush=True)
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
 if path.stem=="embedded-serac-506583":
  # Pure geometric burial diagnostic. Existing source asset stays untouched.
  edge_counts={}
  for poly in obj.data.polygons:
   for a,b in poly.edge_keys:
    key=tuple(sorted((a,b)));edge_counts[key]=edge_counts.get(key,0)+1
  border={j for edge,count in edge_counts.items() if count==1 for j in edge}
  assert border
  coords=[obj.matrix_world @ vert.co for vert in obj.data.vertices]
  plane=max(coords[j].z for j in border)+.03
  maxz=max(q.z for q in coords);exposed=sum(q.z>plane for q in coords)/len(coords)
  assert maxz-plane>.45
  print("ACTUAL OPEN EDGE BURIAL",len(border),"plane",plane,"top",maxz,"visible source delta",maxz-plane,"exposed vertices",exposed,flush=True)
  bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,plane))
  terrain=bpy.context.object;terrain.name="Authored neutral inspection plane (not game terrain)"
  white=bpy.data.materials.new("Authored neutral snow plane");white.diffuse_color=(.55,.59,.65,1);white.use_nodes=True;bs=white.node_tree.nodes.get("Principled BSDF");bs.inputs["Base Color"].default_value=(.55,.59,.65,1);bs.inputs["Roughness"].default_value=.9;terrain.data.materials.append(white)
  for j,eye in enumerate((Vector((5,-7,4.7)),Vector((-6,6,2.1)))):
   cam.location=eye;cam.rotation_euler=(-eye).to_track_quat("-Z","Y").to_euler()
   scene.render.filepath=str(out/(path.stem+f"-buried{j}.png"));bpy.ops.render.render(write_still=True)
print("ACTUAL SOURCE PREVIEWS COMPLETE")
