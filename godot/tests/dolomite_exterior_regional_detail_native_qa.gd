extends SceneTree
# Actual native geographic source geometry inspection. Public Free Exploration
# stage, real source meshes, unchanged source materials, and identical fixed
# world poses. Not a released camera gameplay portrayal or physics route.
const H=preload("res://scripts/dolomite_geographic_horizon.gd")
const Review=preload("res://scripts/dolomite_exterior_regional_detail.gd")
const STOCK=preload("res://shaders/dolomite_geographic_horizon.gdshader")
const DRAW_FRAMES:=32
const SITES:=[
	["02-full-weight-visible-relief",Vector2(4096.875,5471.875),Vector3(3927.730,1817.504,5533.439),Vector3(4096.875,1714.773,5471.875),1681.7171875,1741.8295776367186,Rect2(3800,5160,600,600)],
	["03-positive-contrast-visible-relief",Vector2(4128.125,4803.125),Vector3(4230.731,1768.405,5085.033),Vector3(4128.125,1677.975,4803.125),1680.025,1669.9259399414063,Rect2(3840,4520,600,600)],
	["04-negative-contrast-visible-relief",Vector2(5365.625,2553.125),Vector3(5186.310,1860.383,2568.813),Vector3(5365.625,1830.115,2553.125),1815.5453125,1838.6839111328127,Rect2(5080,2240,600,600)]]
var triangle_bins:Dictionary={}
var g:Variant
var cam:Camera3D
var stream:RegionalTerrainStream
var profile:DolomiteSurveyTerrain
var horizon:DolomiteGeographicHorizon
var out:=""
var arm:=""
var requested_gpu:=-1
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func sha(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func write_report(path:String,row:Dictionary)->bool:
	var f:=FileAccess.open(out.path_join(path),FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(row,"  ")+"\n");f.close();return true
func pose(n:Node3D)->Array:
	var t:=n.global_transform
	return [LabTrace.vec(t.origin),LabTrace.vec(t.basis.x),LabTrace.vec(t.basis.y),LabTrace.vec(t.basis.z)]
func geometry_witness()->Dictionary:
	var rows:Dictionary={};var total:=0;var vcount:=0;var shared:ShaderMaterial
	for c in stream.get_children():
		if not c is MeshInstance3D or not (String(c.name).begins_with("GeographicHorizon") or String(c.name).begins_with("GeographicRegional25m_")):continue
		var m:=c as MeshInstance3D
		check(m.mesh is ArrayMesh and m.mesh.get_surface_count()==1 and m.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and m.get_child_count()==0,"actual render-only existing horizon node "+String(m.name))
		if not m.mesh is ArrayMesh:continue
		var a:Array=m.mesh.surface_get_arrays(0);var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var ii:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var count:=int(ii.size()/3);total+=count;vcount+=vv.size()
		var area:=0.0;var min_area:=INF
		for i in range(0,ii.size(),3):
			var p:=vv[ii[i]];var q:=vv[ii[i+1]];var r:=vv[ii[i+2]]
			var v:=Vector2(q.x-p.x,q.z-p.z).cross(Vector2(r.x-p.x,r.z-p.z))*.5
			min_area=minf(min_area,v);area+=v
		check(min_area>0.0 and vv.size()==nn.size(),"actual nondegenerate geometry "+String(m.name))
		rows[String(m.name)]={"triangle_count":count,"vertices":vv.size(),"arrays_sha256":sha(a),"vertex_normal_uv_sha256":sha([vv,nn,a[Mesh.ARRAY_TEX_UV]]),"area_xz":area,"min_triangle_area_xz":min_area,"transform":pose(m),"cast_shadow":m.cast_shadow}
		if not String(m.name).begins_with("GeographicHorizonSurveySeam_"):
			var mat:=m.material_override as ShaderMaterial
			if shared==null:shared=mat
			check(mat!=null and shared==mat,"actual shared exterior material "+String(m.name))
	check(rows.size()==(47 if arm=="positive" else 32) and shared!=null,"actual original exterior meshes and independent qualified regional patches")
	if arm!="positive":check(total==502280 and vcount==260300,"actual exact original horizon geometry counts")
	return {"rows":rows,"triangles":total,"vertices":vcount}
func exterior_material()->ShaderMaterial:
	for c in stream.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("GeographicHorizonLOD_0_"):return c.material_override as ShaderMaterial
	return null
func material_witness()->Dictionary:
	var material:=exterior_material()
	check(material!=null and material.shader.resource_path==STOCK.resource_path,"actual unchanged original exterior source shader")
	if material==null:return {}
	var old_inputs:Dictionary={}
	for k in ["regional_macro","landcover_a","landcover_b"]:
		var t:Texture2D=material.get_shader_parameter(k)
		check(t!=null,"actual unchanged original source uniform "+k)
		if t!=null:
			var im:=t.get_image()
			check(im!=null and not im.is_empty(),"actual existing texture readback "+k)
			if im!=null:old_inputs[k]={"path":t.resource_path,"size":[t.get_width(),t.get_height()],"actual_readback_sha":Review.digest(im.get_data())}
	check(bool(material.get_shader_parameter("has_regional_macro")) and bool(material.get_shader_parameter("has_landcover")),"actual original macro/landcover still bound")
	return {"shader":material.shader.resource_path,"old_inputs":old_inputs}
func physical_shapes()->Dictionary:
	var rows:Array=[]
	var keys:Array=stream.fine.keys();keys.sort_custom(func(a,b):return a.x<b.x or (a.x==b.x and a.y<b.y))
	for k in keys:
		var s:CollisionShape3D=stream.fine[k].shape
		check(s.shape is HeightMapShape3D and s.get_parent()==stream.collider and not s.disabled,"actual physical ground shape "+str(k))
		var h:=s.shape as HeightMapShape3D
		if h!=null:rows.append([[k.x,k.y],pose(s),h.map_width,h.map_depth,sha(h.map_data)])
	return {"fine_count":rows.size(),"fine_source_shapes":rows,"shape_sha256":sha(rows),"actual_playable_bounds":stream.snapshot().physical_bounds,"actual_collider_layer":stream.collider.collision_layer,"actual_collider_mask":stream.collider.collision_mask,"actual_collision_grid_m":profile.fine_spacing_m}
func targets()->Dictionary:
	var rows:Array=[]
	for n in g.world.targets.get_children():
		if n is DescentTarget:
			var t:=n as DescentTarget
			rows.append([t.target_id,t.kind,LabTrace.vec(t.global_position),LabTrace.vec(t.graze_origin),t.career_light_mass,t.prop_catalog_id,t.prop_mass,t.collision_layer,t.collision_mask,t.broken])
	rows.sort_custom(func(a,b):return String(a[0])<String(b[0]))
	check(rows.size()>0,"actual existing target identities")
	return {"count":rows.size(),"sha256":sha(rows)}
func environment_witness()->Dictionary:
	var environments:Array=[];var suns:Array=[]
	for n in g.find_children("*","WorldEnvironment",true,false):
		var e:Environment=n.environment
		if e!=null:
			var physical:Dictionary={}
			if n.camera_attributes is CameraAttributesPhysical:
				var a:CameraAttributesPhysical=n.camera_attributes
				physical={"aperture":a.exposure_aperture,"inverse_shutter":a.exposure_shutter_speed,"iso":a.exposure_sensitivity}
			environments.append({"name":String(n.name),"effective_world_physical_camera":physical,"tone_map":e.tonemap_mode,"exposure":e.tonemap_exposure,"background_intensity":e.background_intensity,"background_energy":e.background_energy_multiplier,"ambient_source":e.ambient_light_source,"ambient_energy":e.ambient_light_energy,"fog_density":e.fog_density,"fog_enabled":e.fog_enabled,"sky_mode":e.background_mode})
	for n in g.find_children("*","DirectionalLight3D",true,false):
		suns.append({"name":String(n.name),"pose":pose(n),"lux":n.light_intensity_lux,"energy":n.light_energy,"shadows":n.shadow_enabled,"shadow_distance":n.directional_shadow_max_distance})
	check(not environments.is_empty() and not suns.is_empty(),"actual existing native environment and lighting")
	return {"environments":environments,"directional_lights":suns}
func camera_attributes()->Dictionary:
	if cam.attributes is CameraAttributesPhysical:
		var a:CameraAttributesPhysical=cam.attributes
		return {"aperture":a.exposure_aperture,"inverse_shutter":a.exposure_shutter_speed,"iso":a.exposure_sensitivity,"focal_mm":a.frustum_focal_length,"focus_m":a.frustum_focus_distance}
	return {}
func tire_row()->Dictionary:
	return {"position":LabTrace.vec(g.tire.global_position),"linear_velocity":LabTrace.vec(g.tire.linear_velocity),"angular_velocity":LabTrace.vec(g.tire.angular_velocity),"pose":pose(g.tire),"score":g.stage_score,"distance":g.total_path,"hits":g.career_hits.hits.keys(),"state":g.state,"shots":g.shots}
func in_review_region(lo:Vector2,hi:Vector2)->bool:
	for site in SITES:
		var rect:Rect2=site[6]
		if hi.x>=rect.position.x and hi.y>=rect.position.y and lo.x<=rect.end.x and lo.y<=rect.end.y:return true
	return false
func actual_mesh_los_index()->void:
	triangle_bins.clear()
	for child in stream.get_children():
		if not child is MeshInstance3D or not (String(child.name).begins_with("GeographicHorizonLOD_0_") or String(child.name).begins_with("GeographicRegional25m_")):continue
		var m:=child as MeshInstance3D;var a:=m.mesh.surface_get_arrays(0);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		for i in range(0,ix.size(),3):
			var x:=m.global_transform*vs[ix[i]];var y:=m.global_transform*vs[ix[i+1]];var z:=m.global_transform*vs[ix[i+2]]
			var lo:=Vector2(minf(x.x,minf(y.x,z.x)),minf(x.z,minf(y.z,z.z)));var hi:=Vector2(maxf(x.x,maxf(y.x,z.x)),maxf(x.z,maxf(y.z,z.z)))
			if not in_review_region(lo,hi):continue
			for iz in range(floori(lo.y/40.),floori(hi.y/40.)+1):
				for jx in range(floori(lo.x/40.),floori(hi.x/40.)+1):
					var key:=Vector2i(jx,iz)
					if not triangle_bins.has(key):triangle_bins[key]=[]
					triangle_bins[key].append([x,y,z])
	check(not triangle_bins.is_empty(),"actual emitted source triangle spatial query, no terrain reconstruction")
func actual_emitted_height(p:Vector2)->float:
	var key:=Vector2i(floori(p.x/40.),floori(p.y/40.))
	for tri in triangle_bins.get(key,[]):
		var a:Vector3=tri[0];var b:Vector3=tri[1];var c:Vector3=tri[2]
		var aa:=Vector2(a.x,a.z);var xx:=Vector2(b.x-a.x,b.z-a.z);var zz:=Vector2(c.x-a.x,c.z-a.z)
		var d:=p-aa;var denom:=xx.cross(zz)
		if absf(denom)<.00001:continue
		var u:=d.cross(zz)/denom;var v:=xx.cross(d)/denom
		if u>=-.00001 and v>=-.00001 and u+v<=1.00001:return a.y+(b.y-a.y)*u+(c.y-a.y)*v
	return NAN
func actual_mesh_los(eye:Vector3,target:Vector3)->Dictionary:
	var gap:=INF;var valid:=0
	for i in range(100):
		var t:=lerpf(.01,.985,float(i)/99.0);var p:=eye.lerp(target,t)
		var y:=actual_emitted_height(Vector2(p.x,p.z))
		if is_finite(y):gap=minf(gap,p.y-y);valid+=1
	return {"actual_emitted_mesh_samples":valid,"min_clearance_m":gap,"source_analytic_only":true,"raster_visibility_claim":false}
func capture(label:String,source_point:Vector3,aim:Vector3=Vector3.INF,eye:Vector3=Vector3.INF)->Dictionary:
	if eye.is_finite():cam.global_position=eye;cam.look_at(aim);cam.fov=40.0
	var landscape:Variant=g.world.regional_upland_landscape
	if landscape!=null and is_instance_valid(landscape.get("dense_forest")):landscape.dense_forest.sync_view(cam.global_position,g.tire.global_position,true)
	RenderingServer.render_loop_enabled=true
	for i in DRAW_FRAMES:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image!=null and image.get_size()==Vector2i(960,540),"actual native raster "+label)
	if image==null:return {}
	var path:=out.path_join(label+".png")
	check(image.save_png(path)==OK,"actual native PNG "+label)
	var logical:=root.get_visible_rect();check(logical.size==Vector2(1600,900),"actual logical source viewport")
	var proj:=cam.unproject_position(source_point);var pixel:Variant=null
	if proj.is_finite() and cam.is_position_in_frustum(source_point) and not cam.is_position_behind(source_point):
		var uv:=(proj-logical.position)/logical.size
		var pp:=Vector2i(roundi(uv.x*960.),roundi(uv.y*540.))
		if pp.x>=0 and pp.x<960 and pp.y>=0 and pp.y<540:pixel=[pp.x,pp.y]
	var row:Dictionary={"name":label,"camera":pose(cam),"actual_projection_sha256":sha(cam.get_camera_projection()),"fov":cam.fov,"near":cam.near,"far":cam.far,"actual_camera_attributes":camera_attributes(),"logical":[logical.size.x,logical.size.y],"framebuffer":[960,540],"actual_source_point":LabTrace.vec(source_point),"projected_source_pixel":pixel,"actual_png_sha256":FileAccess.get_sha256(path),"draw_frames":DRAW_FRAMES,"qa_fixed_exterior_view":eye.is_finite()}
	if eye.is_finite():
		row["actual_emitted_source_los"]=actual_mesh_los(eye,source_point)
		check(pixel!=null and int(row.actual_emitted_source_los.actual_emitted_mesh_samples)==100 and float(row.actual_emitted_source_los.min_clearance_m)>.15,"actual emitted source sightline and source projection "+label)
	check(write_report(label+".json",row),"actual frame raw metadata")
	RenderingServer.render_loop_enabled=false
	return row
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--regional-relief-view-out="):out=a.trim_prefix("--regional-relief-view-out=")
		elif a.begins_with("--selected-cpu-index="):requested_gpu=a.trim_prefix("--selected-cpu-index=").to_int()
	arm="positive" if Review.requested() else ("negative" if "--no-dolomite-exterior-regional-detail-review" in args else "stock")
	var positive:=arm=="positive"
	check(not out.is_empty() and DirAccess.dir_exists_absolute(out) and requested_gpu>=0 and DisplayServer.get_name()=="X11" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan" and RenderingServer.get_rendering_device()!=null and not OS.has_feature("web") and not OS.has_feature("mobile"),"actual independent native Forward+ context")
	check(WorldPreviewProfile.dolomite_geographic_active() and WorldPreviewProfile.enabled("--dolomite-survey-geographic-landcover"),"actual named geographic source and landcover")
	if failed!=0:quit(failed);return
	seed(9127)
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
	RenderingServer.render_loop_enabled=false
	set_meta(FreeExplorePlacement.STAGE_META,2)
	check(change_scene_to_file(FreeExplorePlacement.SCENE)==OK,"actual public Free Exploration geographic stage entry")
	await ticks(8);g=current_scene
	check(is_instance_valid(g) and g.scene_file_path==FreeExplorePlacement.SCENE and g.exploration_mode and g.career.exploring() and g.career.read_only and g.state=="READY" and g.tire.freeze,"actual legal parked source stage")
	if failed!=0:RenderingServer.render_loop_enabled=true;quit(failed);return
	if is_instance_valid(g.exploration_panel) and g.exploration_panel.visible:g.exploration_panel.close()
	await ticks(4)
	stream=g.world.regional_stream;cam=g.camera;profile=g.world.regional_profile as DolomiteSurveyTerrain
	check(stream!=null and cam!=null and profile!=null and profile.loaded and absf(profile.datum_m-900.0)<.0001 and cam.far>=64000.0,"actual existing surveyed source owner/apron/camera")
	if failed!=0:RenderingServer.render_loop_enabled=true;quit(failed);return
	horizon=DolomiteGeographicHorizon.new()
	check(horizon.configure(profile),"actual source horizon setup")
	var metrics:Dictionary=stream.geographic_horizon_metrics
	check(metrics.mesh_count==(47 if positive else 32) and bool(metrics.get("regional_2p5m_detail",{}).get("active",false))==positive and metrics.has("regional_2p5m_detail")==positive,"actual source geometry and optional regional detail flag")
	if positive:check(int(metrics.regional_2p5m_detail.get("actual_replaced_40m_cells",0))==675 and metrics.regional_2p5m_detail.get("actual_patch_meshes",[]).size()==3,"actual 675 old cells replaced by three real source patches")
	var before_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
	var geo:=geometry_witness();var shapes:=physical_shapes();var initial_targets:=targets();var initial_tire:=tire_row();var material:=material_witness();var environment:=environment_witness()
	if failed!=0:RenderingServer.render_loop_enabled=true;quit(failed);return
	g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);stream.set_process(false);g.process_mode=Node.PROCESS_MODE_DISABLED;cam.make_current();hide_canvas(root)
	actual_mesh_los_index()
	var frames:Array=[]
	frames.append(await capture("01-real-ready-camera-hud-hidden",SITES[0][3]))
	for site in SITES:
		var xz:Vector2=site[1];var y:=actual_emitted_height(xz)
		check(is_finite(y) and absf(y-float(site[5] if positive else site[4]))<.035,"actual emitted source ground elevation at predeclared target "+str(site[0]))
		frames.append(await capture(site[0],Vector3(xz.x,y+3.,xz.y),site[3],site[2]))
	var after_save:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
	check(geo==geometry_witness() and shapes==physical_shapes() and initial_targets==targets() and initial_tire==tire_row() and environment==environment_witness() and before_save==after_save and frames.size()==4,"actual geometry/collision/target/tire/save unchanged, no launch or scoring")
	var report={"arm":arm,"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"actual_adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":requested_gpu,"actual_geometry":geo,"actual_horizon_metrics":metrics,"actual_physical_shapes":shapes,"actual_targets":initial_targets,"actual_parked_tire":initial_tire,"actual_material":material,"actual_environment":environment,"actual_settings":{"quality":settings.values.get("quality"),"contact_shadows":settings.values.get("contact_shadows"),"outdoor_atmosphere":settings.values.get("outdoor_atmosphere")},"actual_frames":frames,"saved_before":before_save,"saved_after":after_save,"failure_count":failed,"no_launch_score":true,"art_acceptance":false,"geology_claim":false}
	check(write_report("report.json",report),"actual native source view report")
	print("DOLOMITE_EXTERIOR_2P5M_NATIVE_VIEWS "+JSON.stringify({"arm":arm,"actual_frames":frames.size(),"failures":failed}))
	g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw;quit(failed)
