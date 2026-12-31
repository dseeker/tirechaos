extends Node3D
# Standalone renderer capability proof, not a game screenshot. Both actual
# CC0 source ground textures are rendered as ordinary opaque PBR terrain;
# the exact production positive water shaders must show their real change.
var ground:MeshInstance3D
var water:MeshInstance3D
var cam:Camera3D
var sediment:StandardMaterial3D
var grass:StandardMaterial3D
var shader_kind:="brook"
var stage:=0
var out:=""
var frame_ready:=false
func arg(key:String)->String:
 for a in OS.get_cmdline_user_args():
  if a.begins_with(key+"="):return a.trim_prefix(key+"=")
 return ""
func source_material(base:String)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_texture=load(base+"_albedo.jpg")
 m.normal_enabled=true;m.normal_texture=load(base+"_normal.jpg")
 m.roughness_texture=load(base+"_orm.jpg")
 m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.ao_enabled=true;m.ao_texture=load(base+"_orm.jpg");m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 m.uv1_scale=Vector3(10.,10.,1.);m.roughness=1.
 return m
func _ready()->void:
 shader_kind=arg("--shader")
 if OS.has_feature("web"):
  shader_kind=str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('shader') || 'brook'"))
 if shader_kind not in ["brook","pond"]:shader_kind="brook"
 out=arg("--capture-dir")
 var compatibility:=RenderingServer.get_current_rendering_method()=="gl_compatibility"
 var sky_tex:Texture2D=load("res://assets/skies/sunflowers_puresky.hdr")
 var env:=Environment.new();env.background_mode=Environment.BG_SKY
 var sky:=Sky.new();var sm:=PanoramaSkyMaterial.new();sm.panorama=sky_tex;sky.sky_material=sm;env.sky=sky
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color(.9,.91,.94);env.ambient_light_energy=.7
 var we:=WorldEnvironment.new();we.environment=env;add_child(we)
 var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-43.,-35.,0.);sun.light_energy=1.;add_child(sun)
 sediment=source_material("res://assets/terrain/highland_survey/wet_mud")
 grass=source_material("res://assets/irish_meadow_material/grass001")
 ground=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(12.,12.);ground.mesh=plane;ground.position.y=-.25;ground.material_override=sediment;add_child(ground)
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var xy:=[Vector2(-3.,-3.),Vector2(3.,-3.),Vector2(-3.,3.),Vector2(3.,3.)]
 for i in [0,2,1,1,2,3]:
  var p:Vector2=xy[i]
  st.set_uv((p+Vector2(3.,3.))/6.);st.set_color(Color(.25,0.,0.,1.));st.set_normal(Vector3.UP);st.add_vertex(Vector3(p.x,0.,p.y))
 water=MeshInstance3D.new();water.mesh=st.commit();water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var mat:=ShaderMaterial.new()
 var path:="res://shaders/irish_meadow_brook_optical.gdshader"
 if shader_kind=="pond":path="res://shaders/irish_meadow_pond_optical_web.gdshader" if compatibility else "res://shaders/irish_meadow_pond_optical.gdshader"
 mat.shader=load(path)
 mat.render_priority=-2;mat.set_shader_parameter("sky_panorama",sky_tex);mat.set_shader_parameter("sky_energy",.82);mat.set_shader_parameter("sun_direction",Vector3(-.4291786,.6832738,.5907137).normalized());mat.set_shader_parameter("meadow_water_art",true)
 if shader_kind=="pond":
  var depth:=Image.create(32,32,false,Image.FORMAT_R8 if compatibility else Image.FORMAT_RF)
  depth.fill(Color(.125 if compatibility else .25,0,0))
  mat.set_shader_parameter("bed_depth",ImageTexture.create_from_image(depth));mat.set_shader_parameter("tarn_center",Vector2.ZERO);mat.set_shader_parameter("tarn_radii",Vector2(3.,3.));mat.set_shader_parameter("water_level",0.);mat.set_shader_parameter("meadow_natural_banks",true)
 water.material_override=mat;add_child(water)
 cam=Camera3D.new();cam.fov=52.;cam.near=.04;cam.far=120.;add_child(cam);cam.current=true
 await apply_phase(0)
 if not out.is_empty() and not OS.has_feature("web"):
  DirAccess.make_dir_recursive_absolute(out)
  for i in range(6):
   await apply_phase(i)
   var image:=get_viewport().get_texture().get_image()
   if image==null or image.save_png(out.path_join("phase_%d.png"%i))!=OK:get_tree().quit(2);return
  get_tree().quit(0)
func apply_phase(i:int)->void:
 stage=i;frame_ready=false
 ground.material_override=grass if i in [2,3] else sediment
 water.visible=i in [0,2,4]
 cam.position=Vector3(0.,6.,.7) if i<4 else Vector3(-5.4,2.1,3.8)
 cam.look_at(Vector3.ZERO)
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
 frame_ready=true
 var mat:=water.material_override as ShaderMaterial
 var state={"phase":stage,"ready":true,"shader":mat.shader.resource_path,"renderer":RenderingServer.get_current_rendering_method(),"ground":(ground.material_override as StandardMaterial3D).albedo_texture.resource_path,"water":water.visible,"camera":[cam.position.x,cam.position.y,cam.position.z]}
 print("ACTUAL OPTICAL BUFFER ",JSON.stringify(state))
 if OS.has_feature("web"):JavaScriptBridge.eval("window.__opticalBuffer = "+JSON.stringify(state))
func _unhandled_key_input(event:InputEvent)->void:
 if frame_ready and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE:
  apply_phase((stage+1)%6)
