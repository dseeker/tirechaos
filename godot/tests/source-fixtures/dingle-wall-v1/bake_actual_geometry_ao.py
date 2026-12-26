import bpy,pathlib,math
from mathutils import Vector
D=pathlib.Path(__file__).parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(D/'dingle-source-wall-v1.glb'))
o=[o for o in bpy.context.scene.objects if o.type=='MESH'][0];print('actual mesh',o.name,len(o.data.vertices),len(o.data.polygons));bpy.context.view_layer.objects.active=o;o.select_set(True)
m=o.active_material;m.use_nodes=True;nt=m.node_tree;image=bpy.data.images.new('Exact cropped source mesh geometric AO',width=1024,height=1024,alpha=False);image.colorspace_settings.name='Non-Color'; node=nt.nodes.new('ShaderNodeTexImage');node.image=image; nt.nodes.active=node
for n in nt.nodes:n.select=False
node.select=True
s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=16;s.cycles.use_denoising=False;s.render.bake.margin=6
if s.world is None:s.world=bpy.data.worlds.new('AO world')
s.world.color=(1,1,1)
bpy.ops.object.bake(type='AO')
image.filepath_raw=str(D/'dingle-source-wall-v1-geometry-ao.png');image.file_format='PNG';image.save();print('actual geometry AO baked',image.filepath_raw)
