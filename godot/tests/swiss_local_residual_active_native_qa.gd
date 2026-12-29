extends "res://tests/swiss_local_residual_source_route.gd"
## Native active positive renderer proof, ordinary bounded physical route,
## fixed near/far/seam inspection after independent genuine parked reset.
## Not a trailer camera or visual/whole-stage acceptance claim.
const Pixel=preload("res://tests/helpers/framebuffer_projection.gd")
const NATIVE_TICKS:=120
const DRAW_FRAMES:=32
const CANDIDATES:=[Vector2(-416.75,447.75),Vector2(-457.25,461.25),Vector2(-428.75,447.75),Vector2(-380.75,430.75),Vector2(-401.25,515.75),Vector2(-411.75,520.25),Vector2(-386.75,438.75),Vector2(-404.75,537.25)]
var requested_index:=-1
func save_json(name:String,value:Variant)->void:
 var f:=FileAccess.open(out.path_join(name),FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(value));f.close()
func raw_sha(data:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func fract3(q:Vector3)->Vector3:return q-q.floor()
func hash2(p:Vector2)->float:
 var q:=fract3(Vector3(p.x,p.y,p.x)*.1031);q+=Vector3.ONE*q.dot(Vector3(q.y,q.z,q.x)+Vector3.ONE*33.33)
 var a:float=(q.x+q.y)*q.z;return a-floorf(a)
func noise2(p:Vector2)->float:
 var i:=p.floor();var f:=p-i;f=f*f*(Vector2(3,3)-2.0*f)
 return lerpf(lerpf(hash2(i),hash2(i+Vector2(1,0)),f.x),lerpf(hash2(i+Vector2(0,1)),hash2(i+Vector2(1,1)),f.x),f.y)
func actual_cover_proxy(p:Vector3,normal:Vector3,realist:bool)->Vector3:
 # Exact source formula mirrored on actual live render triangle interpolated
 # normal; CPU arithmetic is approximate, not a GPU shader readback.
 var xz:=Vector2(p.x,p.z);var altitude:=p.y+1000.0
 var snowline:=2100.0+90.0*sin(p.x*.004+p.z*.003)+70.0*cos(p.z*.006-p.x*.003)
 var snow:=smoothstep(snowline-120.0,snowline+160.0,altitude)
 var macro:=noise2(xz*.011)*.55+noise2(xz*.003)*.45
 var rocky:=smoothstep(.17,.37,1.0-clampf(normal.y,0.0,1.0))
 var scoured:=clampf(Vector2(normal.x,normal.z).length()*(.42+.35*macro),0.0,.38)
 var edge:=clampf(snow*(1.0-rocky)*(1.0-.45*scoured)+.08*(macro-.5)*snow,0.0,1.0)
 var exposed:=smoothstep(.39,.73,noise2(xz*.014+Vector2.ONE*p.y*.021)*.57+noise2(xz*.005)*.43)
 var hill:=smoothstep(.08,.27,1.0-normal.y)*exposed*.36 if realist else 0.0
 var stone:=clampf(rocky+.14*smoothstep(.58,.88,macro)*(1.0-edge)+scoured*snow*.20+hill*(1.0-edge),0.0,1.0-edge)
 return Vector3(edge,stone,1.0-edge-stone)
func actual_render_surface(w:SwissTerrain,p:Vector2)->Dictionary:
 var key:=w.survey_detail.micro_at(p)
 if not w.detail_patch_nodes.has(key):return {}
 var patch:Node3D=w.detail_patch_nodes[key]
 for child in patch.get_children():
  if not child is MeshInstance3D:continue
  var m:MeshInstance3D=child;var a:Array=m.mesh.surface_get_arrays(0);var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var ind:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  var local:Vector3=m.to_local(Vector3(p.x,0,p.y));var q:=Vector2(local.x,local.z)
  for i in range(0,ind.size(),3):
   var u:=vv[ind[i]];var v:=vv[ind[i+1]];var z:=vv[ind[i+2]]
   var b:=Vector2(u.x,u.z);var e:=Vector2(v.x,v.z)-b;var f:=Vector2(z.x,z.z)-b;var d:=q-b;var den:=e.cross(f)
   if absf(den)<.000001:continue
   var wt1:=d.cross(f)/den;var wt2:=e.cross(d)/den;var wt0:=1.0-wt1-wt2
   if minf(wt0,minf(wt1,wt2))<-.00001:continue
   var point:=m.to_global(u*wt0+v*wt1+z*wt2);var normal:Vector3=(m.global_basis*(nn[ind[i]]*wt0+nn[ind[i+1]]*wt1+nn[ind[i+2]]*wt2)).normalized()
   if absf(point.y-w.height(p.x,p.y))>.003:return {}
   return {"position":point,"normal":normal,"actual_microtile":[key.x,key.y],"actual_tri_vertices":[LabTrace.vec(m.to_global(u)),LabTrace.vec(m.to_global(v)),LabTrace.vec(m.to_global(z))],"bary":[wt0,wt1,wt2],"physical_source_height":w.height(p.x,p.y),"actual_mesh_array_hash":sha(a)}
 return {}
func select_real_rock(g:Node3D,w:SwissTerrain,im:Image)->Dictionary:
 var sun:DirectionalLight3D=g.find_children("*","DirectionalLight3D",true,false)[0]
 var best:Dictionary={};var best_score:=-1.;var rows:Array=[]
 for p in CANDIDATES:
  var q:=actual_render_surface(w,p)
  if q.is_empty():continue
  var point:Vector3=q.position;var normal:Vector3=q.normal
  var cover:=actual_cover_proxy(point,normal,bool(w.visual_material.get_shader_parameter("swiss_village_realist")))
  var pixel:=Vector2i(roundi((p.x+500.0)*2.0-.5),roundi((p.y-360.0)*2.0-.5));var d:=im.get_pixelv(pixel)
  var weight:=d.a*smoothstep(.20,.75,cover.y)*(1.0-cover.x);var strength:=Vector3(d.r,d.g,d.b).length()*weight
  var direct:=normal.dot(sun.global_basis.z)
  var result:={"source_xz_m":[p.x,p.y],"actual_position":LabTrace.vec(point),"actual_interpolated_render_normal":LabTrace.vec(normal),"actual_mesh_source":q.actual_mesh_array_hash,"actual_microtile":q.actual_microtile,"actual_tri_vertices":q.actual_tri_vertices,"actual_triangle_barycentric":q.bary,"actual_physical_source_height":q.physical_source_height,"cpu_source_cover_proxy_snow_rock_grass":LabTrace.vec(cover),"actual_source_signed_rgba":[d.r,d.g,d.b,d.a],"cpu_source_weight_proxy":weight,"estimated_visual_normal_delta_magnitude":strength,"actual_source_sun_dot":direct,"selection_source_only":true}
  rows.append(result)
  # Select on immutable source geometry, never measured images/arm.
  var score:=strength*maxf(.15,direct)
  if cover.y>.35 and strength>.08 and score>best_score:best=result;best_score=score
 return {"actual_candidates":rows,"selected":best,"source_sun_direction":LabTrace.vec(sun.global_basis.z),"cpu_proxy_not_gpu_class_readback":true}
func hide_ui(node:Node)->void:
 if node is CanvasLayer:node.visible=false
 for child in node.get_children():hide_ui(child)
func shot(g:Node3D,label:String,eye:Vector3,target:Vector3,up:Vector3,vfov:float)->Dictionary:
 var cam:EverestScaleDirector=g.director;cam.make_current();cam.global_position=eye;cam.look_at(target,up)
 var physical:CameraAttributesPhysical=g.exposure.duplicate();physical.frustum_near=.12;physical.frustum_far=12000.;physical.frustum_focal_length=12.0/tan(deg_to_rad(vfov*.5));physical.frustum_focus_distance=maxf(.2,eye.distance_to(target));cam.attributes=physical
 for i in DRAW_FRAMES:await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image();assert(image!=null and not image.is_empty() and image.get_size()==Vector2i(960,540))
 var p:Variant=Pixel.camera_pixel(cam,target,image);assert(p is Dictionary and p.logical_viewport_extent==[1600.0,900.0] and p.actual_framebuffer_extent==[960,540] and absf(p.normalized_xy[0]-.5)<.00001 and absf(p.normalized_xy[1]-.5)<.00001)
 var dest:=out.path_join(label+".png");assert(image.save_png(dest)==OK)
 return {"label":label,"eye":LabTrace.vec(eye),"target":LabTrace.vec(target),"basis_x":LabTrace.vec(cam.global_basis.x),"basis_y":LabTrace.vec(cam.global_basis.y),"basis_z":LabTrace.vec(cam.global_basis.z),"physical_fov":physical.get_fov(),"physical_focus":physical.frustum_focus_distance,"source_projection":p,"sha256":FileAccess.get_sha256(dest),"render_scope":"fixed actual parked QA view, not released gameplay camera or marketing"}
func run()->void:
 var args:=OS.get_cmdline_user_args()
 for a in args:
  if a.begins_with("--route-arm="):arm=a.trim_prefix("--route-arm=")
  elif a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
  elif a.begins_with("--selected-cpu-index="):requested_index=a.trim_prefix("--selected-cpu-index=").to_int()
 if arm not in ["stock","positive","negative"] or out.is_empty() or requested_index<0 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":quit(2);return
 assert("--no-swiss-surface-detail" in args and "--swiss-survey-detail" in args and "--no-swiss-terrain3d" in args)
 var positive:=arm=="positive";check(ExperimentalFeatures.runtime_requested(&"swiss_local_residual")==positive,"actual native requested arm and negative precedence")
 var device:=RenderingServer.get_rendering_device();assert(device!=null)
 var limit:int=device.limit_get(RenderingDevice.LIMIT_MAX_TEXTURES_PER_SHADER_STAGE);assert(limit>=12)
 var im:=Local.validated_image();assert(im!=null)
 var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
 var settings:=root.get_node("PlayerSettings");var saved_off:bool=not settings.experimental_values["swiss_local_residual"];var saved_profile_sha:=FileAccess.get_sha256(settings.SAVE_PATH);assert(saved_off and not saved_profile_sha.is_empty())
 settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
 seed(9127);var g:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(g)
 g.use_profile(fixture(),CareerProgress.Mode.CAREER,true);await frames(3);assert(g.select_release(4));await frames(3)
 var w:SwissTerrain=g.world;var m:=w.visual_material;assert(w.survey_detail!=null and g.tire.freeze and g.state=="READY")
 check(m.shader.resource_path==(Local.BASELINE_RESIDUAL if positive else Local.BASELINE),"actual native original or dedicated positive shader active, no headless fallback")
 var expected_samplers:Array[String]=["snow_albedo","rock_albedo","leafy_meadow","grass_albedo","snow_normal","rock_normal","grass_normal","snow_roughness","rock_roughness","grass_roughness","swiss_photo_macro"]
 if positive:expected_samplers.append("swiss_local_normal_delta")
 var actual_uniforms:Array[String]=[];var actual_samplers:Array[String]=[]
 for u in m.shader.get_shader_uniform_list():
  var label:=String(u.name);actual_uniforms.append(label)
  if int(u.type)==TYPE_OBJECT:actual_samplers.append(label)
 expected_samplers.sort();actual_samplers.sort();actual_uniforms.sort()
 assert(actual_samplers==expected_samplers and ("swiss_local_normal_delta" in actual_uniforms)==positive)
 var enhanced_choice:=Local.choice(Local.ENHANCED,true,true,false,false,true,"forward_plus",false,limit)
 assert(enhanced_choice==(Local.ENHANCED_RESIDUAL if limit>=17 else Local.ENHANCED))
 var texture_proof:={}
 if positive:
  var tx:=m.get_shader_parameter("swiss_local_normal_delta") as Texture2D;assert(tx!=null and tx.get_size()==Vector2(400,400))
  var readback:=tx.get_image();assert(readback!=null and readback.has_mipmaps() and readback.get_format()==Image.FORMAT_RGBAH and raw_sha(readback.get_data())==Local.RAW_SHA)
  texture_proof={"actual_size":[400,400],"actual_runtime_texture_readback_sha":raw_sha(readback.get_data()),"actual_runtime_readback_not_user_gpu_proof":true,"actual_mips":readback.get_mipmap_count(),"actual_texture_format":readback.get_format()}
 else:check(m.shader.resource_path==Local.BASELINE,"no added shader sampler on stock or explicit negative")
 save_json("native-binding.json",{"arm":arm,"actual_native_active_positive":positive,"actual_saved_off":saved_off,"actual_saved_settings_sha":saved_profile_sha,"actual_shader":m.shader.resource_path,"actual_texture_proof":texture_proof,"actual_device_texture_stage_limit":limit,"actual_native_sampler_parameters":actual_samplers,"actual_enhanced_capacity_choice_not_rendered":enhanced_choice,"renderer":RenderingServer.get_current_rendering_method(),"render_driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":requested_index})
 var actual_support:=source_support(w);var initial_geometry:=physical_world(w);var placements:=target_source(g);assert(placements.count==8977)
 var ready_pos:Vector3=g.tire.position;check(g.launch(14.0,120.0),"actual native normal ordinary earned SUV launch bearing120")
 var start:Vector3=g.tire.position;var route:Array=[];var contacts:=0;var in_source_count:=0
 for tick in NATIVE_TICKS:
  await physics_frame
  var p:Vector3=g.tire.position;var v:Vector3=g.tire.linear_velocity;var spin:Vector3=g.tire.angular_velocity
  if p.x>=-500 and p.x<=-300 and p.z>=360 and p.z<=560:in_source_count+=1
  for q in g.tire.surface_manifolds:
   if is_instance_valid(q.collider) and q.collider.is_in_group(SwissTerrain.COLLISION_GROUP) and q.impulse>0:contacts+=1
  route.append([tick+1,LabTrace.vec(p),LabTrace.vec(v),LabTrace.vec(spin),g.path_length,g.stage_score,g.hit_ids.size(),w.surface_kind(p.x,p.z),g.state]);assert(g.state=="RUNNING")
 check(route.size()==NATIVE_TICKS and in_source_count==NATIVE_TICKS and contacts>0 and start.distance_to(g.tire.position)>1.0,"actual active native moving body legal bounded 120-tick route within exact source")
 var final_geometry:=physical_world(w);var actual_events:Array=g.events.duplicate(true);var actual_score_events:Array=g.score_events.duplicate(true)
 save_json("actual-physical-route.json",{"source_support":actual_support,"initial_geometry":initial_geometry,"final_geometry":final_geometry,"source_target_placements":placements,"actual_ready_position":LabTrace.vec(ready_pos),"actual_start_position":LabTrace.vec(start),"actual_rows":route,"actual_row_sha256":sha(route),"actual_events":actual_events,"actual_score_events":actual_score_events,"actual_local_source_ticks":in_source_count,"actual_positive_terrain_manifolds":contacts,"natural_terminal_claim":false})
 # Separate genuinely fresh parked stage, not a same-world profile reset.
 # Actual prior native stock/negative RED proved the public profile reset
 # regenerates authored targets from changed release8977 -> 8980. Never
 # ignore mutated topology or use stale stage/world/material pointers.
 var old_shader_path:String=m.shader.resource_path
 g.queue_free();await process_frame;await physics_frame
 assert(not is_instance_valid(g) and not is_instance_valid(w))
 seed(9127);g=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(g)
 g.use_profile(fixture(),CareerProgress.Mode.CAREER,true);await frames(3);assert(g.select_release(4));await frames(3)
 w=g.world;m=w.visual_material
 assert(is_instance_valid(w) and is_instance_valid(m) and g.world==w and w.visual_material==m and w.is_inside_tree() and g.state=="READY" and g.tire.freeze and m.shader.resource_path==old_shader_path)
 var fresh_support:=source_support(w);var fresh_geometry:=physical_world(w);var fresh_targets:=target_source(g)
 save_json("actual-fresh-parked-source.json",{"fresh_source_support":fresh_support,"fresh_initial_geometry":fresh_geometry,"fresh_target_placements":fresh_targets,"actual_source_shader_path":m.shader.resource_path,"old_world_freed_and_new_current_rebound":true})
 assert(fresh_support==actual_support and fresh_geometry==initial_geometry and fresh_targets==placements and fresh_targets.count==8977)
 if positive:
  var fresh_texture:=m.get_shader_parameter("swiss_local_normal_delta") as Texture2D;assert(fresh_texture!=null and raw_sha(fresh_texture.get_image().get_data())==Local.RAW_SHA)
 g.set_process(false);g.set_physics_process(false);g.director.set_process(false);g.director.set_physics_process(false);hide_ui(root)
 var source_view:=select_real_rock(g,w,im);save_json("actual-source-candidates.json",source_view);var q:Dictionary=source_view.selected;assert(not q.is_empty())
 var point:=Vector3(q.actual_position[0],q.actual_position[1],q.actual_position[2]);var normal:=Vector3(q.actual_interpolated_render_normal[0],q.actual_interpolated_render_normal[1],q.actual_interpolated_render_normal[2]);var eye:=point+normal*8.0+Vector3.UP*3.0;eye.y=maxf(eye.y,w.height(eye.x,eye.z)+2.0)
 var near:=await shot(g,"01-actual-rock-near",eye,point,Vector3.UP,45.0)
 var far:=await shot(g,"02-source-far-fade",point+Vector3.UP*330.0,point,Vector3.FORWARD,50.0)
 # Entire registered source altitude range2522.9058..2575.5664 ->
 # even the highest source surface is >277m from this vertical far eye.
 assert(far.eye[1]+1000.0-2575.56640625>210.0)
 var edge:=Vector3(-500.0,w.height(-500.0,point.z),point.z)
 var seam:=await shot(g,"03-nonrepeated-source-seam",edge+Vector3.UP*14.0,edge,Vector3.FORWARD,60.0)
 assert(seam.eye[0]==-500.0 and seam.basis_x==[1.0,0.0,0.0] and seam.basis_z==[0.0,1.0,0.0])
 var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing";check(save_before==save_after,"actual read-only career profile unchanged")
 var report:={"arm":arm,"actual_native_active_positive":positive,"actual_shader":m.shader.resource_path,"actual_texture_proof":texture_proof,"actual_device_texture_stage_limit":limit,"actual_native_sampler_parameters":actual_samplers,"actual_enhanced_capacity_choice_not_rendered":enhanced_choice,"renderer":RenderingServer.get_current_rendering_method(),"render_driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":requested_index,"source_support":actual_support,"initial_geometry":initial_geometry,"final_geometry":final_geometry,"source_target_placements":placements,"actual_ready_position":LabTrace.vec(ready_pos),"actual_start_position":LabTrace.vec(start),"actual_rows":route,"actual_row_sha256":sha(route),"actual_events":actual_events,"actual_score_events":actual_score_events,"actual_local_source_ticks":in_source_count,"actual_positive_terrain_manifolds":contacts,"actual_profile_unchanged":save_before==save_after,"actual_saved_off":saved_off,"actual_saved_settings_unchanged":saved_profile_sha==FileAccess.get_sha256(settings.SAVE_PATH),"actual_saved_settings_sha":saved_profile_sha,"natural_terminal_claim":false,"actual_fresh_parked_world_rebound":true,"actual_fresh_parked_initial_geometry":fresh_geometry,"actual_fresh_parked_targets":fresh_targets,"actual_fresh_parked_source_support":fresh_support,"actual_parked_source_candidate_selection":source_view,"actual_views":[near,far,seam],"visual_acceptance":false,"checks":n,"failures":failed}
 var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report));f.close();print("SWISS LOCAL RESIDUAL ACTUAL NATIVE QA %d assertions, %d failures"%[n,failed]);quit(failed)
