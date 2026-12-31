extends SceneTree
# Diagnostic only: true shadow-only caster projected from the existing
# analytic cloud volume. Flat receiver scene deliberately isolates renderer.
# This is not a game render, cloud system integration, or physical GPU FPS.
var ground:Node3D
var caster:MeshInstance3D
var sun:DirectionalLight3D
var cam:Camera3D
var out:=""
var metrics:Dictionary={}
func _initialize()->void:call_deferred("run")
func fractf(x:float)->float:return x-floorf(x)
func fract3(v:Vector3)->Vector3:return Vector3(fractf(v.x),fractf(v.y),fractf(v.z))
func hash31(p:Vector3)->float:
 p=fract3(p*Vector3(.1031,.11369,.13787))
 var d:=p.dot(Vector3(p.y,p.z,p.x)+Vector3.ONE*19.19)
 p+=Vector3.ONE*d
 return fractf((p.x+p.y)*p.z)
func noise3(p:Vector3)->float:
 var i:=p.floor();var f:=p-i;f=f*f*(Vector3.ONE*3.-f*2.)
 var a:=lerpf(lerpf(hash31(i),hash31(i+Vector3(1,0,0)),f.x),lerpf(hash31(i+Vector3(0,1,0)),hash31(i+Vector3(1,1,0)),f.x),f.y)
 var b:=lerpf(lerpf(hash31(i+Vector3(0,0,1)),hash31(i+Vector3(1,0,1)),f.x),lerpf(hash31(i+Vector3(0,1,1)),hash31(i+Vector3(1,1,1)),f.x),f.y)
 return lerpf(a,b,f.z)
func density_cloud(p:Vector3,phase:float,cover:float)->float:
 var h:float=(p.y-1400.)/1500.
 var edge:=smoothstep(0.,.16,h)*(1.-smoothstep(.67,1.,h))
 var q:Vector3=(p+Vector3(phase*9.,0.,phase*3.))*.00070
 var n:=noise3(q)*.63+noise3(q*2.31+Vector3(14.2,2.1,4.6))*.25+noise3(q*5.17)*.12
 var threshold:=lerpf(.76,.33,cover)
 return smoothstep(threshold,threshold+.20,n)*edge
func transmittance(origin:Vector3,d:Vector3,phase:float,cover:float)->float:
 var start:float=(1400.-origin.y)/d.y;var finish:float=(2900.-origin.y)/d.y
 var step:float=(finish-start)/14.;var trans:=1.
 for i in 14:
  var p:=origin+d*(start+(float(i)+.5)*step)
  var den:=density_cloud(p,phase,cover)
  if den>.005:trans*=exp(-den*step*.0032)
  if trans<.015:break
 return trans

func mat(color:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=color;m.roughness=.85;return m
func mesh(shape:Mesh,pos:Vector3,m:Material)->MeshInstance3D:
 var node:=MeshInstance3D.new();node.mesh=shape;node.material_override=m;ground.add_child(node);node.position=pos;return node
func grab(name:String)->void:
 for i in 2:
  await process_frame
  await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image()
 if im.get_size()!=Vector2i(1280,720) or im.save_png(out.path_join(name+".png"))!=OK:
  printerr("invalid actual diagnostic frame ",name);quit(2)
func run()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
 var probe_only:bool="--probe-only" in OS.get_cmdline_user_args()
 if out.is_empty() or (DisplayServer.get_name()=="headless" and not probe_only):quit(2);return
 DirAccess.make_dir_recursive_absolute(out)
 ground=Node3D.new();root.add_child(ground);current_scene=ground
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#b7c8db")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#dce8f8");env.ambient_light_energy=.25
 env.tonemap_mode=Environment.TONE_MAPPER_AGX
 var we:=WorldEnvironment.new();we.environment=env
 var ca:=CameraAttributesPhysical.new();ca.exposure_aperture=8.;ca.exposure_sensitivity=125.;ca.exposure_shutter_speed=250.;we.camera_attributes=ca;ground.add_child(we)
 var plane:=PlaneMesh.new();plane.size=Vector2(1840,1360)
 mesh(plane,Vector3(560,0,0),mat(Color("#7b9560")))
 var e:=deg_to_rad(43.1);var az:=deg_to_rad(216.)
 var d:=Vector3(sin(az)*cos(e),sin(e),-cos(az)*cos(e))
 sun=DirectionalLight3D.new();ground.add_child(sun);sun.basis=Basis.looking_at(-d,Vector3.UP)
 sun.light_intensity_lux=64000.;sun.light_temperature=5900.;sun.light_angular_distance=.86
 sun.shadow_enabled=true;sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
 sun.directional_shadow_max_distance=145.;sun.directional_shadow_split_1=.075;sun.directional_shadow_split_2=.22;sun.directional_shadow_split_3=.48;sun.directional_shadow_blend_splits=true
 sun.shadow_bias=.045;sun.shadow_normal_bias=.43
 # Native diagnostic texture is direct optical depth from the same
 # source density, not a terrain tint. It lives at the true cloud plane.
 var shift:=Vector2(d.x,d.z)*1400./d.y
 var lower:=Vector2(-360,-680)+shift;var span:=Vector2(1840,1360)
 var sz:=Vector2i(121,89);var im:=Image.create(sz.x,sz.y,false,Image.FORMAT_RF)
 var dark:Array[Vector2]=[];var light:Array[Vector2]=[]
 for j in sz.y:
  for i in sz.x:
   var p:=lower+span*Vector2(float(i)/(sz.x-1),float(j)/(sz.y-1))
   var t:=transmittance(Vector3(p.x,1400.,p.y),d,0.,.35)
   im.set_pixel(i,j,Color(t,0.,0.))
   var q:=p-shift
   if q.x>=-100. and q.x<=1200. and absf(q.y)<420.:
    if t<.43:dark.append(q)
    if t>.57:light.append(q)
 var best:=INF;var dpos:=Vector2.ZERO;var lpos:=Vector2.ZERO
 for q in dark:
  for r in light:
   var dist:=q.distance_to(r)
   if dist<best:best=dist;dpos=q;lpos=r
 if not is_finite(best) or best>100.:printerr("no near sample pair ",best);quit(2);return
 print("actual source dark/light pair distance ",best," ",dpos," -> ",lpos)
 var show_map:=im.duplicate();show_map.convert(Image.FORMAT_RGB8);show_map.save_png(out.path_join("source-transmittance.png"))
 if probe_only:quit();return
 var box:=BoxMesh.new();box.size=Vector3(4.,4.,4.);var stone:=mat(Color("#b8b8b8"))
 mesh(box,Vector3(dpos.x,2.,dpos.y),stone);mesh(box,Vector3(lpos.x,2.,lpos.y),stone)
 var cp:=PlaneMesh.new();cp.size=span
 var shader:=Shader.new()
 shader.code="""shader_type spatial;
 render_mode cull_disabled,depth_draw_opaque;
 uniform sampler2D transmittance:filter_linear,repeat_disable;
 uniform vec2 cloud_lower;uniform vec2 cloud_span;
 varying vec3 world_p;
 void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
 void fragment(){float t=texture(transmittance,clamp((world_p.xz-cloud_lower)/cloud_span,vec2(0),vec2(1))).r;ALPHA=1.0-t;ALPHA_SCISSOR_THRESHOLD=.5;}
 """
 var m:=ShaderMaterial.new();m.shader=shader;m.set_shader_parameter("transmittance",ImageTexture.create_from_image(im));m.set_shader_parameter("cloud_lower",lower);m.set_shader_parameter("cloud_span",span)
 caster=mesh(cp,Vector3(lower.x+span.x*.5,1400.,lower.y+span.y*.5),m)
 caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
 cam=Camera3D.new();ground.add_child(cam);cam.current=true;cam.fov=55;cam.near=.1;cam.far=8000.
 var middle:Vector2=(dpos+lpos)*.5
 var extent:=maxf(35.,best*1.05)
 cam.global_position=Vector3(middle.x-extent*.45,extent*.85,middle.y-extent*.60);cam.look_at(Vector3(middle.x,0.,middle.y))
 # In OFF, keep same source geometry but hide shadow-only caster entirely.
 caster.visible=false;await grab("near-off")
 caster.visible=true;await grab("near-on")
 var near_dark:=cam.unproject_position(Vector3(dpos.x,4.,dpos.y));var near_light:=cam.unproject_position(Vector3(lpos.x,4.,lpos.y))
 var near_dark_ground:=cam.unproject_position(Vector3(dpos.x+5.,.01,dpos.y+5.));var near_light_ground:=cam.unproject_position(Vector3(lpos.x+5.,.01,lpos.y+5.))
 cam.global_position+=Vector3(12.,2.,-7.);cam.look_at(Vector3(middle.x,0.,middle.y))
 caster.visible=false;await grab("shift-off")
 caster.visible=true;await grab("shift-on")
 var shift_dark:=cam.unproject_position(Vector3(dpos.x,4.,dpos.y));var shift_light:=cam.unproject_position(Vector3(lpos.x,4.,lpos.y))
 var shift_dark_ground:=cam.unproject_position(Vector3(dpos.x+5.,.01,dpos.y+5.));var shift_light_ground:=cam.unproject_position(Vector3(lpos.x+5.,.01,lpos.y+5.))
 cam.global_position=Vector3(540,600,-600);cam.look_at(Vector3(560,0,0))
 caster.visible=false;await grab("far-stock-off")
 caster.visible=true;await grab("far-stock-on")
 # Separate diagnostic only; not a recommendation to reduce near PSSM
 # resolution or ship the long shadow budget.
 sun.directional_shadow_max_distance=2000.
 caster.visible=false;await grab("far-long-off")
 caster.visible=true;await grab("far-long-on")
 var report:Dictionary={"diagnostic_only":true,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"cloud_base_m":1400,"source_cover":.35,"source_phase":0,"near_shadow_receiver_distance_m":145,"far_diagnostic_shadow_receiver_distance_m":2000,"dark_ground":[dpos.x,dpos.y],"light_ground":[lpos.x,lpos.y],"pair_separation_m":best,"dark_screen":[near_dark.x,near_dark.y],"light_screen":[near_light.x,near_light.y],"shift_dark_screen":[shift_dark.x,shift_dark.y],"shift_light_screen":[shift_light.x,shift_light.y],"dark_ground_screen":[near_dark_ground.x,near_dark_ground.y],"light_ground_screen":[near_light_ground.x,near_light_ground.y],"shift_dark_ground_screen":[shift_dark_ground.x,shift_dark_ground.y],"shift_light_ground_screen":[shift_light_ground.x,shift_light_ground.y],"source_dark_trans":transmittance(Vector3(dpos.x,0,dpos.y),d,0.,.35),"source_light_trans":transmittance(Vector3(lpos.x,0,lpos.y),d,0.,.35)}
 var file:=FileAccess.open(out.path_join("cloud-caster.json"),FileAccess.WRITE);file.store_string(JSON.stringify(report));file.close()
 print(JSON.stringify(report));quit()
