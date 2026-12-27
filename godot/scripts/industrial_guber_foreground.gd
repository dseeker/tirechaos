extends RefCounted
## Optional native photographic material pass. Only original visual meshes are
## changed; no new collider, force, score, material friction, or launch rule.
const FLAG="--industrial-guber-foreground"
const DIR="res://assets/industrial_guber_foreground/"
const MANIFEST_SHA="a77d215d41298bd89aead1d5302595a5f5b306a246a5eb8210626a2f68e45bf9"
var textures:Dictionary={}
var stats:Dictionary={"source_materials":0,"panels":0}
var panel_materials:Array[StandardMaterial3D]=[]
static func allowed()->bool:
 return not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args() and "--industrial-guber-source" in OS.get_cmdline_user_args() and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()=="forward_plus")
static func source_pack_present()->bool:
 const GEO=preload("res://scripts/industrial_guber_exterior.gd")
 var path:=GEO.DIR+"guber_source_manifest.json"
 if FileAccess.get_sha256(path)!=GEO.MANIFEST_SHA:return false
 var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not manifest is Dictionary:return false
 for row in manifest.files.values():
  var local:=GEO.DIR+str(row.file)
  if FileAccess.get_sha256(local)!=row.sha256 or FileAccess.get_file_as_bytes(local).size()!=int(row.bytes):return false
 for row in manifest.pbr.assets:
  if FileAccess.get_sha256(GEO.DIR+str(row.file))!=row.sha256:return false
 return true
func configure()->bool:
 var path:=DIR+"guber-foreground-materials.json"
 if FileAccess.get_sha256(path)!=MANIFEST_SHA:return false
 var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not manifest is Dictionary or manifest.assets.size()!=12:return false
 for row in manifest.assets:
  var source:=DIR+str(row.file)
  if FileAccess.get_sha256(source)!=row.sha256 or FileAccess.get_file_as_bytes(source).size()!=int(row.bytes):return false
  var image:=Image.load_from_file(source)
  if image==null or image.get_size()!=Vector2i(int(row.texture_size),int(row.texture_size)) or image.generate_mipmaps(row.role=="nor_gl")!=OK:return false
  textures[str(row.asset)+"/"+str(row.role)]=ImageTexture.create_from_image(image)
 stats.source_materials=4
 panel_materials.append(_panel_material("rusty_painted_metal",2.2))
 panel_materials.append(_panel_material("container_side",1.94))
 panel_materials.append(IndustrialArt.scan("reference_weathered_sheet",Color.WHITE,2.0))
 return textures.size()==12
func ground(old:ShaderMaterial)->ShaderMaterial:
 var m:=ShaderMaterial.new();m.shader=preload("res://shaders/industrial_guber_foreground_ground.gdshader")
 for key in ["concrete_color","concrete_normal","concrete_arm","gravel_color","gravel_normal","gravel_rough"]:
  m.set_shader_parameter(key,old.get_shader_parameter(key))
 for pair in [["asphalt","tarred_gravel"],["aggregate","gravel_floor_02"]]:
  for key in [["color","Diffuse"],["normal","nor_gl"],["arm","arm"]]:
   m.set_shader_parameter(pair[0]+"_"+key[0],textures[pair[1]+"/"+key[1]])
 return m
func _panel_material(asset:String,metres:float)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_texture=textures[asset+"/Diffuse"]
 m.normal_enabled=true;m.normal_texture=textures[asset+"/nor_gl"];m.normal_scale=.90
 var arm:Texture2D=textures[asset+"/arm"]
 m.roughness=1.;m.roughness_texture=arm;m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.ao_enabled=true;m.ao_texture=arm;m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 m.metallic=1.;m.metallic_texture=arm;m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
 m.uv1_scale=Vector3(11.58/metres,2.35/metres,1.)
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m
func panel(body:StaticBody3D,size:Vector3,index:int,side:float)->void:
 # Existing solid container envelope retained. Real corrugation already in
 # photo normal; avoid superimposing the old unrelated repeated geometry.
 var quad:=QuadMesh.new();quad.size=Vector2(size.x-.42,size.y-.30)
 var node:=MeshInstance3D.new();node.name="GuberScannedContainerSide";node.mesh=quad
 node.material_override=panel_materials[index%3];node.position=Vector3(0,0,side*(size.z*.5+.005));node.rotation.y=0. if side>0. else PI
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;node.add_to_group("industrial_reference_visual");node.add_to_group("industrial_guber_foreground_visual")
 body.add_child(node,true);stats.panels+=1
