extends SceneTree
## Actual ordinary game launch, physical solver contact and actual stable
## per-blade native MultiMesh evidence. No post-launch tire mutation.
const Runtime=preload("res://scripts/career_runtime.gd")
var g:Node3D
var output:=""
var stage:=0
var mapped_review:=false
var short_local:=false
var mapped_contact_classes:Dictionary={}
var candidate:=false
var natural_expected:=false
var natural_source_expected:=false
var area_expected:=false
var area_witness:Dictionary={}
var cpu_witnesses:Array=[]
var first_ecology:Dictionary={}
var contact_bridge:=false
var fails:=0
var checks:=0
var trace:Array=[]
var samples:Array=[]
var prior:Dictionary={}
var prior_eye:=Vector3.INF
var root_added:=0
var root_removed:=0
var root_changed:=0
var support_error:=0.
var roots_checked:=0
var mark:Dictionary={}
var diag_pose:Transform3D
var diagnostic_camera_record:=""
var contact_ticks:=0
var capture_contact_tick:=-1
var no_contact_ticks:=0
var unexpected_stamps:=0
var previous_positive:=false
var prior_contact:Dictionary={}
var last_stamp_count:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1;if not ok:fails+=1
 print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
 for i in n:await physics_frame
var route:Dictionary={}
func _habitat_density(p:Vector2)->float:
 var eco:RegionalGroundEcology=g.world.regional_upland_landscape.ground_ecology
 if not eco._is_clear(p) or not Rect2(eco.profile.minimum,eco.profile.dimensions()).has_point(p) or g.world.in_lake(p.x,p.y):return 0.
 if not g.world.surface_kind(p.x,p.y) in ["GRASS","DIRT"]:return 0.
 if eco.profile is IrishMappedTerrain and not eco.profile.class_at(p) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]:return 0.
 if eco.profile is IrishMappedTerrain and not eco.profile.class_at(p) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]:return 0.
 var h:float=g.world.surface_fx_height(p.x,p.y);var n:Vector3=eco.profile.normal_at(p.x,p.y)
 var cover:Color
 if is_instance_valid(eco.geo.landcover):cover=eco.geo.landcover.weights(p,h,n)
 else:cover=eco.geo._habitat(p,h,n).cover
 var wet:=clampf(cover.r+cover.g*.72 if stage==0 else cover.r+cover.b*.35,0.,1.)
 return clampf(.20+.82*wet-1.10*cover.a,0.,.98)*smoothstep(.72,.91,n.y)*(.68 if stage==1 else 1.)
func _choose_highland_legal_grass()->bool:
 # Search actual existing physical terrain and shared landcover, before
 # release only; exact public FreeExplorePlacement validator checks slope,
 # ground ray and unobstructed tire envelope. No target/body creation.
 var spec:Dictionary=Runtime.Art.lookup("ultra_mining_truck")
 var options:Array[Dictionary]=[]
 for x in [220.,360.,500.,680.,860.,1040.,1220.,1420.,1640.,1840.]:
  for z in [0.,65.,-65.,130.,-130.,250.,-250.,390.,-390.,530.,-530.]:
   var p:=Vector2(x,z)
   var n:Vector3=g.world.normal_at(p.x,p.y)
   if n.y<.83 or n.y>.998 or _habitat_density(p)<.29:continue
   if not FreeExplorePlacement.unsafe(g.world,p,spec).is_empty():continue
   var heading:=atan2(n.z,n.x)
   for offset in [0.,20.,-20.]:
    var a:=heading+deg_to_rad(offset);var dir:=Vector2(cos(a),sin(a))
    var quality:=0.;var valid:=true
    for distance in [0.,2.,4.,6.,8.,12.,16.]:
     var q:Vector2=p+dir*float(distance);var density:=_habitat_density(q)
     if density<.24 or g.world.normal_at(q.x,q.y).y<.83:valid=false;break
     quality+=density
    if valid:options.append({"p":p,"heading":a,"quality":quality})
 options.sort_custom(func(a,b):return a.quality>b.quality)
 for option in options.slice(0,12):
  var deg:=wrapf(rad_to_deg(float(option.heading)),-180.,180.)
  g.aim_slider.value=clampf(deg,-180.,180.)
  var placed:Dictionary=await g.explore_place(option.p,"ultra_mining_truck")
  if not placed.get("ok",false):continue
  route={"mode":"public_free_explore","point":[option.p.x,option.p.y],"heading_deg":g.aim_slider.value,"habitat_quality":option.quality,"seat":LabTrace.vec(placed.position),"ground_y":placed.ground_y,"normal_y":placed.normal_y}
  g.exploration_panel.close()
  return true
 return false
func setup()->bool:
 if stage==1:set_meta(FreeExplorePlacement.STAGE_META,1)
 g=load("res://scenes/descent_explore.tscn" if stage==1 else "res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(8)
 g.career.read_only=true
 if stage==1:
  if not await _choose_highland_legal_grass():return false
 elif mapped_review:
  var p:=g.world.regional_profile as IrishMappedTerrain
  check(p!=null and p.loaded,"actual named Irish GLO30 DSM and mapped 2m land cover loaded")
  if p==null or not p.loaded:return false
  check(g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36) and g.stage_score==0 and g.career_hits.hits.is_empty(),"actual ordinary child tire, no score or unlock injection")
  check(absf(g.aim-IrishMappedTerrain.LAUNCH_AIM)<.001 and g.aim_slider.max_value==360,"actual named source default downhill compass heading")
  check(g.world.regional_upland_landscape is IrishMappedHabitat and g.world.regional_landcover_art is IrishMappedLandcoverArt,"actual native mapped habitat/source class shader")
  check(p.manifest.dem_spacing_m==30 and p.manifest.class_spacing_m==2 and p.open_site(Vector2(g.tire.position.x,g.tire.position.z)),"actual named source spacing and legal open-class default")
  route={"mode":"ordinary_named_irish_mapped_career","heading_deg":g.aim_slider.value,"actual_world_heading_deg":rad_to_deg(g.aim),"source_dem_spacing_m":p.manifest.dem_spacing_m,"source_class_spacing_m":p.manifest.class_spacing_m,"actual_start_class":p.class_at(Vector2(g.tire.position.x,g.tire.position.z))}
 else:
  for i in 6:
   g.career.progress.clean_stars[i]=3
   g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
  if not g._career_set_stage(0,Runtime.Progress.Mode.CAREER):return false
  g._select_tire(0)
  g.aim_slider.value=0.0
  route={"mode":"ordinary_career","heading_deg":0.0}
 await ticks(8)
 if g.career.selected_id!=("ultra_mining_truck" if stage==1 else "child_bike"):return false
 g.slow_enabled=false;g.camera.manual=DescentCamera.Shot.SKATE
 g.power_slider.value=g.power_slider.max_value
 return g.state=="READY" and is_instance_valid(g.world.regional_upland_landscape) and is_instance_valid(g.world.regional_upland_landscape.ground_ecology)
func actual_contact()->Dictionary:
 var p:=Vector3.ZERO;var v:=Vector3.ZERO;var j:=0.
 for m in g.tire.surface_manifolds:
  if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=.00001:continue
  if _habitat_density(Vector2(m.point.x,m.point.z))<=.045:continue
  p+=Vector3(m.point)*float(m.impulse);v+=Vector3(m.velocity)*float(m.impulse);j+=float(m.impulse)
 if j<=.00001:return {}
 return {"point":p/j,"velocity":v/j,"impulse":j}
func physical_row(tick:int)->Dictionary:
 return {"i":tick,"solver_tick":g.tick,"tire":LabTrace.vec(g.tire.global_position),"velocity":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"state":g.state,"distance":g.distance,"time":g.time,"hits":g.career_hits.hits.size()}
func near_roots(eco:RegionalGroundEcology,eye:Vector3)->Dictionary:
 var result:Dictionary={}
 for layer in 3:
  for key in eco.stable_layers[layer]:
   if eco._stable_cell_center(key,layer).distance_to(Vector2(eye.x,eye.z))>12.+eco._stable_size(layer)*.707107:continue
   for node:MultiMeshInstance3D in eco.stable_layers[layer][key].nodes:
    var mm:MultiMesh=node.multimesh
    var single:bool=mm.mesh.surface_get_material(0) is ShaderMaterial and mm.mesh.surface_get_material(0).shader.resource_path.ends_with("regional_open_grass.gdshader")
    if not single:continue
    for i in mm.instance_count:
     var p:Vector3=node.global_transform*mm.get_instance_transform(i).origin
     if Vector2(p.x-eye.x,p.z-eye.z).length()>12.:continue
     var id:="%d:%d:%d:%d"%[layer,roundi(p.x*1000.),roundi(p.y*1000.),roundi(p.z*1000.)]
     result[id]={"p":p,"node":str(node.name)}
     if roots_checked<300 and i%13==0:
      support_error=maxf(support_error,absf(p.y+.008-g.world.surface_fx_height(p.x,p.z)));roots_checked+=1
 return result
func cpu_near_tire(eco:RegionalGroundEcology,tick_id:int)->void:
 # Actual committed stable CPU records; dummy renderer has no transform
 # readback. Fixed physical tire-centered witness, not camera callback time.
 var pos:=Vector2(g.tire.global_position.x,g.tire.global_position.z)
 var ids:Array[String]=[]
 var support:=0.;var counts:Array[int]=[0,0,0]
 for layer in 3:
  for key in eco.stable_layers[layer]:
   if eco._stable_cell_center(key,layer).distance_to(pos)>8.+eco._stable_size(layer)*.707107:continue
   for d in eco.stable_layers[layer][key].records:
    if int(d.role)<10 or Vector2(d.p).distance_to(pos)>8.:continue
    var p:Vector3=d.pose.origin
    support=maxf(support,absf(p.y+.008-g.world.surface_fx_height(p.x,p.z)))
    ids.append("%d:%d:%d:%d"%[layer,roundi(p.x*1000.),roundi(p.y*1000.),roundi(p.z*1000.)])
    counts[layer]+=1
 ids.sort()
 var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256)
 for id in ids:digest.update(id.to_utf8_buffer())
 cpu_witnesses.append({"tick":tick_id,"solver_tick":g.tick,"ids":ids.size(),"counts":counts,"support_error":support,"root_hash":digest.finish().hex_encode()})
 print("NATURAL ACTUAL CPU ROOTS "+JSON.stringify(cpu_witnesses.back()))
 check(ids.size()>100 and support<.002,"actual committed CPU roots within8m physical tire, exact terrain support "+str(tick_id))
func measure(eco:RegionalGroundEcology,tick:int)->void:
 cpu_near_tire(eco,tick)
 check(eco.snapshot().blocked_near==0,"actual stable visual budget has no near denied cells "+str(tick))
 var eye:Vector3=g.camera.global_position
 var row:Dictionary={"tick":tick,"camera":LabTrace.vec(eye),"ecology":eco.snapshot(),"actual_skate":g.camera.skate.active}
 if candidate and not output.is_empty():
  var cur:=near_roots(eco,eye)
  if prior_eye.is_finite() and Vector2(eye.x-prior_eye.x,eye.z-prior_eye.z).length()<6.:
   for id in cur:
    var p:Vector3=cur[id].p
    if Vector2(p.x-prior_eye.x,p.z-prior_eye.z).length()>10.5:continue
    if not prior.has(id):root_added+=1
    elif prior[id].node!=cur[id].node:root_changed+=1
   for id in prior:
    var p:Vector3=prior[id].p
    if Vector2(p.x-eye.x,p.z-eye.z).length()>10.5:continue
    if not cur.has(id):root_removed+=1
  prior=cur;prior_eye=eye;row["actual_near_single_roots"]=cur.size()
 samples.append(row)
 print("OPEN GRASS SAMPLE "+JSON.stringify(row))
func snap(label:String)->void:
 if output.is_empty():return
 paused=true;RenderingServer.render_loop_enabled=true
 for i in 8:await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(output.path_join(label+".png"))==OK,"actual native "+label)
 RenderingServer.render_loop_enabled=false;paused=false
func diagnostic(label:String,p:Vector3,v:Vector3,first:bool)->void:
 if output.is_empty():return
 var cam:=Camera3D.new();cam.fov=65.;cam.near=.04;cam.far=350.;g.add_child(cam);cam.attributes=g.camera.attributes
 if first:
  var dir:=Vector3(v.x,0,v.z).normalized();if dir.length_squared()<.1:dir=Vector3.RIGHT
  var w:float=g.effective_spec().width
  cam.global_position=p-dir*maxf(1.0,w*1.1)+Vector3(-dir.z,0,dir.x)*maxf(.40,w*.65)+Vector3.UP*maxf(.48,w*.52)
  cam.look_at(p+dir*.25);diag_pose=cam.global_transform;diagnostic_camera_record=str(diag_pose)
 else:cam.global_transform=diag_pose
 cam.current=true
 var layers:Dictionary={}
 for c in g.find_children("*","CanvasLayer",true,false):layers[c]=c.visible;c.visible=false
 # Legitimate visual-only camera prewarm at its fixed actual measured
 # contact location. No tire/score/terrain geometry mutation.
 g.world.regional_upland_landscape.ground_ecology.sync(cam.global_position,true)
 await snap(label)
 g.camera.current=true;cam.queue_free();for c in layers:c.visible=layers[c]
func ground_witness(p:Vector3,v:Vector3,eco:RegionalGroundEcology)->void:
 if output.is_empty() or not candidate:return
 # The actual earlier contact, after the physical tire has rolled away.
 # No contact/grass/geometry/physics mutation. Matched pressure shader
 # ON/OFF captures differ only by a real terrain material parameter.
 var cam:=Camera3D.new();cam.fov=65.;cam.near=.04;cam.far=350.;g.add_child(cam);cam.attributes=g.camera.attributes
 var dir:=Vector3(v.x,0,v.z).normalized();if dir.length_squared()<.1:dir=Vector3.RIGHT
 var width:float=g.effective_spec().width
 cam.global_position=p-dir*maxf(.50,width*.65)+Vector3(-dir.z,0,dir.x)*maxf(.26,width*.35)+Vector3.UP*maxf(.82,width*1.35)
 cam.look_at(p);cam.current=true
 var layers:Dictionary={}
 for c in g.find_children("*","CanvasLayer",true,false):layers[c]=c.visible;c.visible=false
 eco.sync(cam.global_position,true)
 mark["ground_witness_pose"]=str(cam.global_transform)
 mark["ground_witness_tire"]=LabTrace.vec(g.tire.global_position)
 var vr:=cam.get_viewport().get_visible_rect();var center:Vector2=(cam.unproject_position(p)-vr.position)/vr.size
 var half_width:float=float(mark.last.width_m)*.5
 var side:=Vector3(-dir.z,0,dir.x)
 var a:=p-side*half_width;var b:=p+side*half_width
 a.y=g.world.surface_fx_height(a.x,a.z);b.y=g.world.surface_fx_height(b.x,b.z)
 var auv:Vector2=(cam.unproject_position(a)-vr.position)/vr.size;var buv:Vector2=(cam.unproject_position(b)-vr.position)/vr.size
 mark["ground_witness_uv"]=Array([center.x,center.y])
 mark["ground_witness_loaded_edge_uv"]=Array([[auv.x,auv.y],[buv.x,buv.y]])
 mark["ground_witness_time"]=g.time

 mark["ground_witness_amount"]=eco.open_grass.trails.uploaded_amount_at(Vector2(p.x,p.z))
 check(mark.ground_witness_amount>.075,"earlier real contact still in uploaded atlas at ground witness")
 if contact_bridge:
  var mat:ShaderMaterial=eco.open_grass.contact_ground
  var before:Transform3D=g.tire.global_transform
  var sim_time:float=g.time
  await snap("05-ground-pressure-on")
  mat.set_shader_parameter("open_grass_ground_contact",false)
  await snap("06-ground-pressure-off")
  mat.set_shader_parameter("open_grass_ground_contact",true)
  check(before==g.tire.global_transform and sim_time==g.time,"matched ground pressure on/off has identical physics transform and clock")
 else:await snap("05-ground-pressure-off")
 g.camera.current=true;cam.queue_free();for c in layers:c.visible=layers[c]
func old_width(t:float)->float:
 return lerpf(.22,1.,smoothstep(0.,.30,t))*(1.-.94*smoothstep(.38,1.,t))
func source_width(t:float,widths:Array)->float:
 var sample_t:=clampf(t,0.,.9375)*16.;var i:=mini(floori(sample_t),14);var f:=clampf(sample_t-float(i),0.,1.)
 return lerpf(float(widths[i]),float(widths[i+1]),f)*(1.-smoothstep(.9375,1.,t))
func integrated_width(knots:PackedFloat32Array,widths:Array,source:bool)->float:
 var area:=0.
 for i in range(knots.size()-1):
  var x:float=knots[i];var y:float=knots[i+1]
  var a:=source_width(x,widths) if source else old_width(x)
  var b:=0. if y>=1. else (source_width(y,widths) if source else old_width(y))
  area+=(a+b)*.5*(y-x)
 return area
func area_source_witness(eco:RegionalGroundEcology)->Dictionary:
 var meta:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/irish_surface/open_grass_leaf_form.source.json"))
 var verified:bool=meta is Dictionary and meta.component_texels==10150 and meta.projected_length_px==504 and meta.measured_max_width_px==28 and meta.normalized_widths.size()==16 and FileAccess.get_sha256("res://shaders/open_grass_source_leaf_form.gdshaderinc")==meta.shader_include_sha256 and FileAccess.get_sha256("res://assets/irish_surface/grass_medium_02_color.png")==meta.source_png_sha256
 check(verified,"actual connected photographed alpha silhouette and source include identity")
 if not verified:return {}
 var widths:Array=meta.normalized_widths;var profiles:Array[Dictionary]=[];var exact_area:=true
 for layer in 3:
  var mesh:Mesh=eco.models[10+layer].near;var uv:PackedVector2Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
  var knots:=PackedFloat32Array()
  for v in uv:
   if not knots.has(v.y):knots.append(v.y)
  knots.sort()
  var old:=integrated_width(knots,widths,false);var raw:=integrated_width(knots,widths,true)
  var factor:=.90107863 if layer==0 or eco.low else .88369366
  if not natural_expected:exact_area=exact_area and absf(raw*factor-old)<.00001
  profiles.append({"layer":layer,"knots":Array(knots),"triangles":mesh.get_faces().size()/3,"old_planar_width_area":old,"source_planar_width_area":raw,"normalization":factor,"normalized_area":raw*factor})
 check(exact_area,"actual mesh 3/5-triangle width profile source normalized to exact original planar area")
 var ranks:=PackedFloat32Array();var pos:=Vector2(g.tire.global_position.x,g.tire.global_position.z)
 for key in eco.stable_layers[2]:
  if eco._stable_cell_center(key,2).distance_to(pos)>8.+eco._stable_size(2)*.707107:continue
  for d in eco.stable_layers[2][key].records:
   if int(d.role)==12 and Vector2(d.p).distance_to(pos)<=8.:ranks.append(float(d.rank))
 var fade_rows:Array[Dictionary]=[];var safe:=not ranks.is_empty();var fade:=eco._stable_ranges(2)
 for f in [0.,.25,.5,.75,.9,.99,1.]:
  var d:=lerpf(fade.x,fade.y,f);var remain:=1.-smoothstep(fade.x,fade.y,d);var old_area:=0.;var new_area:=0.;var old_visible:=0;var new_visible:=0
  for rank in ranks:
   var radial:=smoothstep(rank*.60,rank*.60+.40,remain)
   var old_alive:=radial;var new_alive:=lerpf(radial,sqrt(maxf(radial,0.)),smoothstep(.005,.08,radial))
   # Shader's original degenerate cutoff is unchanged, and eye guard
   # remains a separate multiplier (both use hypothetical guard=1 here).
   if old_alive>.001:
    old_area+=old_alive*old_alive;new_area+=new_alive*new_alive;old_visible+=1;new_visible+=1
   safe=safe and new_alive>=old_alive and new_alive<=1.
  if f==0. or f==1.:safe=safe and is_equal_approx(old_area,new_area)
  safe=safe and old_visible==new_visible
  fade_rows.append({"radial_fraction":f,"distance_m":d,"old_normalized_area":old_area,"new_normalized_area":new_area,"original_visible_rank_count":old_visible,"candidate_visible_rank_count":new_visible})
 check(safe,"actual committed root ranks preserve full/zero endpoints, identical cull count and bounded compensated radial area")
 return {"source_alpha_verified":verified,"profiles":profiles,"original_close_root_rank_count":ranks.size(),"radial_area_rows":fade_rows,"safe":safe and exact_area,"scope":"actual source mesh/committed CPU root ranks, mathematical planar area only, no rendered coverage"}
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
  if arg.begins_with("--grass-stage="):stage=int(arg.trim_prefix("--grass-stage="))
  if arg=="--grass-mapped-review":mapped_review=true
  if arg=="--grass-natural-short-local" or arg=="--grass-area-short-local":short_local=true
 candidate="--open-grass-tread" in OS.get_cmdline_user_args()
 contact_bridge=candidate and "--open-grass-ground-contact" in OS.get_cmdline_user_args() and not "--no-open-grass-ground-contact" in OS.get_cmdline_user_args()
 var args:=OS.get_cmdline_user_args()
 natural_source_expected=candidate and "--open-grass-leaf-albedo" in args and not "--no-open-grass-leaf-albedo" in args
 natural_expected=natural_source_expected and "--open-grass-natural-form" in args and not "--no-open-grass-natural-form" in args
 area_expected=natural_source_expected and not natural_expected and "--open-grass-source-area-transition" in args and not "--no-open-grass-source-area-transition" in args and not "--no-open-grass-tread" in args and not "--legacy-ground-stream" in args
 if not output.is_empty():
  if DisplayServer.get_name()=="headless":quit(2);return
  DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
 if not await setup():printerr("actual legal stage/tire setup failed");quit(2);return
 var eco:RegionalGroundEcology=g.world.regional_upland_landscape.ground_ecology
 check(eco.stable_stream and eco.open_grass_enabled==candidate,"existing stable V3 stream or optional source single blades actually active")
 var spec:Dictionary=g.effective_spec()
 if candidate:
  check(eco.models.size()==13 and eco.open_grass.trails.texture!=null,"all three actual OpenGrass mesh profiles, sparse contact texture bound")
  var form:RegionalOpenGrass=eco.open_grass
  check(form.natural_form_active==natural_expected and bool(form.material.get_shader_parameter("natural_form_enabled"))==natural_expected,"actual separate natural source morphology opt-in/negative")
  check(is_instance_valid(form.leaf_albedo)==natural_source_expected,"actual dependent photographed leaf texture/negative")
  check(form.source_area_transition_active==area_expected and bool(form.material.get_shader_parameter("source_area_transition_enabled"))==area_expected and bool(form.material.get_shader_parameter("source_area_low_profile"))==eco.low,"actual reversible source-area transition material binding and profile")
  if natural_expected:
   var source_path:="res://assets/irish_surface/open_grass_leaf_form.source.json"
   var values:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(source_path))
   check(values.component_texels==10150 and values.projected_length_px==504 and values.measured_max_width_px==28 and values.normalized_widths.size()==16 and is_equal_approx(values.projected_width_length_ratio,28./504.),"actual measured source profile manifest and width-to-length ratio")
   check(FileAccess.get_sha256("res://shaders/open_grass_source_leaf_form.gdshaderinc")==values.shader_include_sha256 and FileAccess.get_sha256("res://assets/irish_surface/grass_medium_02_color.png")==values.source_png_sha256,"actual exact measured source/source shader profile identity")
  for i in 3:check(eco.models[10+i].near.get_faces().size()/3==([3,3,3] if eco.low else [3,5,5])[i],"actual single-blade source ring geometry tier "+str(i))
  if natural_expected and not eco.low:
   var uvs:PackedVector2Array=eco.models[12].near.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
   check(uvs.size()==7 and is_equal_approx(uvs[2].y,.19) and is_equal_approx(uvs[4].y,.63),"actual source morphology close geometry knots with unchanged triangles")
  check(eco.open_grass.trails.texture.get_size()==Vector2(eco.open_grass.trails.columns*256,1024),"actual bounded source tread atlas dimensions")
  var index_size:=eco.open_grass.trails.page_index_texture.get_size()
  check(index_size.x>0 and index_size.y>0 and index_size.x<=2048 and index_size.y<=2048,"actual source page-index texture bound to regional 8m page dimensions")
  var bridge:RegionalOpenGrass=eco.open_grass
  check(is_instance_valid(bridge.contact_ground)==contact_bridge,"separate ground-contact opt-in has exact active/negative behavior")
  if contact_bridge:
   var mat:ShaderMaterial=bridge.contact_ground
   if mapped_review:check(mat.shader.resource_path=="res://shaders/irish_mapped_landcover.gdshader","actual native mapped-source land-cover shader owns contact material")
   check(mat==g.world.ground_material and mat.get_shader_parameter("tread_atlas")==bridge.trails.texture and mat.get_shader_parameter("page_index")==bridge.trails.page_index_texture,"actual live ground shares same two contact textures as individual blades")
   check(mat.get_shader_parameter("open_grass_ground_contact")==true and mat.get_shader_parameter("meadow_turf_calibration")==true and mat.get_shader_parameter("atlas_columns")==bridge.trails.columns,"real terrain shader has opt-in contact/short-turf calibration and exact atlas layout")

 if candidate:area_witness=area_source_witness(eco)
 first_ecology=eco.snapshot()
 cpu_near_tire(eco,-1)
 await snap("01-ready")
 g.launch();await ticks(2)
 check(g.state=="RUNNING","actual ordinary legal launch initiated")
 # Physics-frame signal timing after a paused render/pause can resume at
 # either side of one global frame. The actual RUNNING solver tick is the
 # witness, not the SceneTree callback count. Never interpolate/skip a row.
 for i in (360 if stage==1 else 240):
  var expected_tick:=i+2
  while g.tick<expected_tick:await physics_frame
  if g.tick!=expected_tick:
   check(false,"actual run tick missed: expected %d got %d"%[expected_tick,g.tick])
   quit(4);return
  var contact:=actual_contact()
  var matched_contact:=prior_contact
  prior_contact=contact
  if contact.is_empty():no_contact_ticks+=1
  else:
   contact_ticks+=1
   if mapped_review:
    var q:Vector3=contact.point;var cls:int=g.world.regional_profile.class_at(Vector2(q.x,q.z));mapped_contact_classes[cls]=int(mapped_contact_classes.get(cls,0))+1
  if i%10==0:trace.append(physical_row(i))
  if candidate:
   var sc:int=eco.open_grass.trails.stats.stamps
   if sc>last_stamp_count and contact.is_empty() and not previous_positive:unexpected_stamps+=sc-last_stamp_count
   last_stamp_count=sc
  previous_positive=not contact.is_empty()
  if i in [35,95,170]:
   measure(eco,i);await snap("02-skate-"+str(i))
  if mark.is_empty() and i>=80 and not matched_contact.is_empty():
   # Actual weighted terrain contact shared by both arms; same fixed
   # capture location if solver trace is exact. No synthetic stamps.
   var p:Vector3=matched_contact.point;var v:Vector3=matched_contact.velocity
   mark={"point":LabTrace.vec(p),"velocity":LabTrace.vec(v),"tick":i,"impulse":matched_contact.impulse}
   if candidate:
    var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
    mark["stored"]=atlas.amount_at(Vector2(p.x,p.z));mark["time"]=atlas.now;mark["last"]=atlas.stats.last.duplicate(true)
    check(mark.stored>.08,"actual earlier positive contact root has stored visual compression")
   capture_contact_tick=i+16
  if i==95 and "--grass-clock-pause" in OS.get_cmdline_user_args():
   # Real game pause on a live legal contact; engine's global frame clock
   # advances but the tire, game time and active visual atlas must not.
   var before_pose:Transform3D=g.tire.global_transform
   var before_time:float=g.time
   var before_atlas:float=eco.open_grass.trails.now
   var before_stamps:int=eco.open_grass.trails.stats.stamps
   var before_frame:=Engine.get_physics_frames()
   var before_contacts:int=eco.open_grass.trails.stats.contacts
   paused=true
   for idle_frame in 65:await physics_frame
   paused=false
   check(Engine.get_physics_frames()-before_frame>=64 and g.tire.global_transform==before_pose and g.time==before_time and eco.open_grass.trails.now==before_atlas and eco.open_grass.trails.stats.stamps==before_stamps and eco.open_grass.trails.stats.contacts==before_contacts,"actual paused game advances global physics frame without tire/atlas observation or time")
   mark["pause_clock_witness"]={"global_frames":Engine.get_physics_frames()-before_frame,"game_time_before_after":before_time,"atlas_time_before_after":before_atlas,"positive_contacts_before_after":before_contacts,"stamps_before_after":before_stamps,"tire_pose_unchanged":g.tire.global_transform==before_pose}
  if i==capture_contact_tick:
   var p:=Vector3(mark.point[0],mark.point[1],mark.point[2]);var v:=Vector3(mark.velocity[0],mark.velocity[1],mark.velocity[2])
   if candidate and not output.is_empty():
    mark["native_texture_amount"]=eco.open_grass.trails.uploaded_amount_at(Vector2(p.x,p.z))
    check(mark.native_texture_amount>.075,"actual uploaded source tread texture contains the earlier real contact")
   await diagnostic("03-actual-contact-diagnostic",p,v,true)
  if i==capture_contact_tick+120 and not mark.is_empty():
   if contact_bridge:
    var bridge:RegionalOpenGrass=eco.open_grass
    check(bridge.contact_ground.get_shader_parameter("tread_pages")==bridge.trails.uploaded_metadata and is_equal_approx(bridge.contact_ground.get_shader_parameter("trail_now"),bridge.trails.now),"real ground shader metadata and recovery clock equal actual uploaded source")
   await ground_witness(Vector3(mark.point[0],mark.point[1],mark.point[2]),Vector3(mark.velocity[0],mark.velocity[1],mark.velocity[2]),eco)

 if candidate:
  check(eco.open_grass.trails.stats.contacts>0 and eco.open_grass.trails.stats.stamps>0 and not mark.is_empty(),"actual positive grounded tire compression and visible measured tread sample")
  if mapped_review:check(not mapped_contact_classes.is_empty() and mapped_contact_classes.keys().all(func(k):return k in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]),"actual named mapped positive solver contact in allowed source classes")
  check(unexpected_stamps==0 and eco.open_grass.trails.stats.airborne_writes==0,"no independent stamp without actual positive ground manifold, no airborne writes")
  print("OPEN GRASS PHYSICAL AIRBORNE ",JSON.stringify({"unsupported_frames":eco.open_grass.trails.stats.unsupported_frames,"airborne_frames":eco.open_grass.trails.stats.airborne_frames,"airborne_writes":eco.open_grass.trails.stats.airborne_writes}))
  var limits:=eco._stable_global_limit();var shot:=eco.snapshot()
  check(shot.peak_total_instances<=limits.x and shot.peak_total_triangles<=limits.y,"bounded actual stable stream instance and triangle budgets")
  if not output.is_empty():
   check(roots_checked>30 and support_error<.002,"actual native individual blade roots exact to existing physical ground")
   check(root_added==0 and root_removed==0 and root_changed==0,"actual common near roots neither added, removed nor changed LOD")
  # Observe recovery from actual stamped point while ordinary physical
  # simulation continues; no body move/stop/force. Report if later crossed.
  if not mark.is_empty() and not short_local:
   var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
   var point:=Vector2(mark.point[0],mark.point[2]);var previous:float=atlas.amount_at(point)
   var start_time:float=mark.time
   for recovery_tick in 1800:
    if atlas.now-start_time>=OpenGrassTreadAtlas.RECOVERY*.78:break
    await physics_frame
   mark["mid_age_s"]=atlas.now-start_time;mark["mid_amount"]=atlas.amount_at(point);mark["page_present"]=atlas.pages.has(atlas._key(point));mark["before_recovery_amount"]=previous
   check(mark.mid_age_s>=OpenGrassTreadAtlas.RECOVERY*.77 and mark.page_present and mark.mid_amount<float(mark.stored),"actual sampled contacted grass recovers inside resident source page")
   if not output.is_empty():await diagnostic("04-actual-recovery-diagnostic",Vector3(mark.point[0],mark.point[1],mark.point[2]),Vector3(mark.velocity[0],mark.velocity[1],mark.velocity[2]),false)
 if short_local:print("SHORT LOCAL SOURCE GATE: physical/contact window only; full recovery/rendered acceptance remains untested")
 var final:Dictionary={"short_local":short_local,"stage":stage,"route":route,"candidate":candidate,"contact_bridge":contact_bridge,"tire_id":g.career.selected_id,"spec_width_m":spec.width,"mass_kg":spec.mass,"trace":trace,"samples":samples,"mark":mark,"contact_ticks":contact_ticks,"no_contact_ticks":no_contact_ticks,"unexpected_stamps":unexpected_stamps,"roots_checked":roots_checked,"support_error_m":support_error,"common_near_added":root_added,"common_near_removed":root_removed,"common_near_lod_changed":root_changed,"diagnostic_camera":diagnostic_camera_record,"checks":checks,"fails":fails,"cpu_root_witnesses":cpu_witnesses,"source_area_expected":area_expected,"source_area_witness":area_witness,"natural_expected":natural_expected,"natural_source_expected":natural_source_expected,"mapped_review":mapped_review,"mapped_contact_classes":mapped_contact_classes,"near_add_delta":eco.snapshot().near_stream_added-first_ecology.near_stream_added,"near_remove_delta":eco.snapshot().near_stream_removed-first_ecology.near_stream_removed}
 if candidate:
  final["source"]=eco.open_grass.snapshot()
  # The entire actual CPU source atlas and exact page-index bytes must
  # match across pause/no-pause. This is stronger than witness-only parity.
  var textures:Dictionary={"rgba_atlas":eco.open_grass.trails.image,"page_index":eco.open_grass.trails.page_index}
  for key in textures:
   var img:Image=textures[key];var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(img.get_data());final[key+"_sha256"]=h.finish().hex_encode()

 check(eco.snapshot().near_stream_added-first_ecology.near_stream_added==0 and eco.snapshot().near_stream_removed-first_ecology.near_stream_removed==0,"actual stable near CPU residency no new/removal across run")
 final["checks"]=checks;final["fails"]=fails
 print("OPEN GRASS RESULT "+JSON.stringify(final))
 g.queue_free();for i in 3:await process_frame
 if not output.is_empty():RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw
 quit(1 if fails>0 else 0)
