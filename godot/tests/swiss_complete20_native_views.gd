extends SceneTree
# Actual native Forward+ diagnostic. Each arm uses real public Free Exploration
# and four genuine READY placements. Released camera is captured separately
# from fixed, same-world-pose terrain inspection cameras; no launch/score.
const DRAW_FRAMES:=16
const SCENE:="res://scenes/swiss_nextgen_stage.tscn"
const PHOTO_PATH:="res://assets/elevation/swiss/photo/swiss_photo_macro_2048.jpg"
const PHOTO_SHA:="3777fef1380e6d4a1aa552cea9ff674b9a65e39db4f9719cb73b5037d1c4dd67"
# Source points and absolute matched eye/look chosen before native capture
# from the exact prior 10m and actual registered 2m source witness. The eye
# is 14m above max old/new source support at its own horizontal location.
const SITES:=[
	["WN",Vector2(-4455.3,-1465.4),Vector3(-4452.495,1357.608,-1484.897),Vector3(-4459.557,1346.379,-1458.627),1347.11743178864,1351.79199186713,"ICE"],
	["EN",Vector2(3114.7,-3949.4),Vector3(3133.649,254.903,-3954.781),Vector3(3106.78,242.545,-3950.529),245.067119528771,249.950693540275,"GRASS"],
	["WS",Vector2(-3925.3,754.6),Vector3(-3908.007,1301.088,764.031),Vector3(-3930.162,1272.426,748.247),1272.52004419205,1278.06611327082,"POWDER"],
	["ES",Vector2(544.7,3632.6),Vector3(535.264,1028.805,3615.309),Vector3(545.35,981.731,3640.574),987.40265507996,982.665053455159,"GRASS"]]
var failed:=0
var out:=""
var arm:=""
var requested_cpu_index:=-1
var g:Variant
var source_photo:Image
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func draws(n:int)->void:
	for i in n:await RenderingServer.frame_post_draw
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(t:Transform3D)->Array:return [vec(t.origin),vec(t.basis.x),vec(t.basis.y),vec(t.basis.z)]
func digest(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func write_json(path:String,data:Dictionary)->bool:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(data,"  ")+"\n");f.close();return true
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func target_hash()->Dictionary:
	var rows:Array=[]
	for specs in g.targets.placements.values():
		for q in specs:
			rows.append([q.id,q.position.x,q.position.y,q.radius,q.category,q.mass,str(q.get("recipe","")),bool(q.get("whimsical",false))])
	rows.sort_custom(func(a,b):return String(a[0])<String(b[0]))
	return {"count":rows.size(),"hash":JSON.stringify(rows).sha256_text()}
func ground_ray(p:Vector2)->Dictionary:
	var h:float=g.world.height(p.x,p.y);var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,h+80.0,p.y),Vector3(p.x,h-80.0,p.y),1)
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider.is_in_group(SwissTerrain.COLLISION_GROUP):return {}
	return {"height":hit.position.y,"normal":vec(hit.normal)}
func actual_geometry(p:Vector2)->Dictionary:
	var w:SwissTerrain=g.world;var d:SwissSurveyDetail=w.survey_detail
	var micro:=d.micro_at(p);var patch:Node3D=w.detail_patch_nodes.get(micro)
	var mesh_rows:Array=[]
	if patch!=null:
		for m in patch.get_children():
			if m is MeshInstance3D:
				var a:Array=m.mesh.surface_get_arrays(0);mesh_rows.append({"vertices":a[Mesh.ARRAY_VERTEX].size(),"indices":a[Mesh.ARRAY_INDEX].size(),"hash":digest(a)})
	return {"height":w.height(p.x,p.y),"base":w._base_height(p.x,p.y),"normal":vec(w.normal_at(p.x,p.y)),"ray":ground_ray(p),"source_active":d.active.has(micro),"active":d.active.size(),"cache":d.cache.size(),"mesh_rows":mesh_rows,"surface_kind":w.surface_kind(p.x,p.y),"material":w.visual_material.shader.resource_path}
func attrs(c:Camera3D)->Dictionary:
	if c.attributes is CameraAttributesPhysical:
		var a:CameraAttributesPhysical=c.attributes
		return {"aperture":a.exposure_aperture,"inverse_shutter":a.exposure_shutter_speed,"sensitivity":a.exposure_sensitivity,"focal_mm":a.frustum_focal_length,"focus_m":a.frustum_focus_distance,"near":a.frustum_near,"far":a.frustum_far,"auto_exposure":a.auto_exposure_enabled}
	return {}
func canvas_states(n:Node,out_rows:Array)->void:
	if n is CanvasLayer:out_rows.append([n,n.visible]);n.visible=false
	for c in n.get_children():canvas_states(c,out_rows)
func capture(name:String,c:Camera3D,kind:String,p:Vector2)->Dictionary:
	await draws(DRAW_FRAMES)
	var im:Image=root.get_texture().get_image()
	check(im!=null and im.get_size()==Vector2i(960,540),"actual native framebuffer "+name)
	if im==null:return {}
	var path:=out.path_join(name+".png")
	check(im.save_png(path)==OK,"actual native PNG "+name)
	var logical:=root.get_visible_rect().size
	var src:=Vector2i(floori((p.x+4960.0)/5.0),floori((p.y+5280.0)/5.0));var rgb:=source_photo.get_pixel(src.x,src.y)
	var row:Dictionary={"name":name,"camera_role":kind,"actual_camera_current":c.current,"pose":pose(c.global_transform),"projection_sha256":digest(c.get_camera_projection()),"fov":c.fov,"near":c.near,"far":c.far,"attributes":attrs(c),"logical":[logical.x,logical.y],"framebuffer":[im.get_width(),im.get_height()],"actual_full_frame_sha256":FileAccess.get_sha256(path),"draw_frames":DRAW_FRAMES,"source_reference":{"photo_sha256":PHOTO_SHA,"dated_2022_source_texel":[src.x,src.y],"dated_photo_rgb":[rgb.r,rgb.g,rgb.b],"pixel_m":5,"is_reference_not_albedo":true},"tire_position":vec(g.tire.global_position)}
	check(row.actual_camera_current and row.actual_full_frame_sha256.length()==64 and not row.attributes.is_empty(),"actual camera/optics/readback "+name)
	check(write_json(out.path_join(name+".json"),row),"raw frame metadata saved "+name)
	return row
func mesh_y(a:Array,p:Vector2)->float:
	var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for i in range(0,ix.size(),3):
		var c:=vs[ix[i]];var x:=vs[ix[i+1]];var z:=vs[ix[i+2]]
		var cc:=Vector2(c.x,c.z);var xx:=Vector2(x.x-c.x,x.z-c.z);var zz:=Vector2(z.x-c.x,z.z-c.z)
		var d:=p-cc;var denom:=xx.cross(zz)
		if absf(denom)<.00001:continue
		var u:=d.cross(zz)/denom;var v:=xx.cross(d)/denom
		if u>=-.00001 and v>=-.00001 and u+v<=1.00001:return c.y+(x.y-c.y)*u+(z.y-c.y)*v
	return NAN
func actual_all_coarse(positive:bool)->Dictionary:
	var w:SwissTerrain=g.world;var l:SwissLandmarks=g.landmarks
	var rows:Array=[];var edges:Dictionary={};var tree_rows:Array=[];var samples:Array=[];var vertices:=0;var indices:=0;var normals:=0
	var analytic_tiles:Array=[];var analytic_mismatches:=0;var analytic_nonpond_mismatches:=0;var analytic_max_y_m:=0.0
	check(w.coarse.size()==256,"actual all256 playable visual coarse meshes")
	for z in 16:
		for x in 16:
			var k:=Vector2i(x,z);var m:MeshInstance3D=w.coarse[k]
			var a:=m.mesh.surface_get_arrays(0);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var vertex_exact:=true;var edge:Dictionary={}
			var tile_analytic_mismatches:=0;var tile_nonpond_mismatches:=0;var tile_analytic_max_y_m:=0.0;var tile_typed_mismatches:=0
			for v in vs:
				var px:=roundi(v.x/10.);var pz:=roundi(v.z/10.)
				var raw_y:float=w._sample_vertex(x*64+px,z*64+pz)
				var expected:Vector3=w._vertex(k,px,pz)
				# Actual runtime packs Vector3 components into engine real_t. Pond
				# lerpf returns a GDScript float; preserve its analytic delta as
				# a separate witness, not a tolerance on actual mesh equality.
				vertex_exact=vertex_exact and absf(v.x-float(px)*10.)<.001 and absf(v.z-float(pz)*10.)<.001 and v==expected
				tile_typed_mismatches+=int(v!=expected)
				if v.y!=raw_y:
					tile_analytic_mismatches+=1;tile_analytic_max_y_m=maxf(tile_analytic_max_y_m,absf(v.y-raw_y))
					var world_point:Vector2=SwissTerrain.DEM.origin_m+Vector2(x*64+px,z*64+pz)*SwissTerrain.DEM.spacing_m
					var in_pond:=false
					for pond in w.ponds:
						if world_point.distance_to(pond.center)<float(pond.radius):in_pond=true;break
					tile_nonpond_mismatches+=int(not in_pond)
				if px in [0,64] or pz in [0,64]:edge[Vector2i(px,pz)]=v.y
			check(vertex_exact and vs.size()==(5248 if positive else 1472) and ix.size()==(12672 if positive else 3648) and ns.size()==vs.size() and edge.size()==256,"actual every emitted source vertex/array and exact full perimeter "+str(k))
			if tile_analytic_mismatches>0:analytic_tiles.append([x,z])
			analytic_mismatches+=tile_analytic_mismatches;analytic_nonpond_mismatches+=tile_nonpond_mismatches;analytic_max_y_m=maxf(analytic_max_y_m,tile_analytic_max_y_m)
			vertices+=vs.size();normals+=ns.size();indices+=ix.size()
			edges[k]=edge
			rows.append({"tile":[x,z],"actual_stride":w.visual_coarse_stride_for_chunk(k),"actual_vertices":vs.size(),"actual_normals":ns.size(),"actual_indices":ix.size(),"actual_mesh_sha256":digest(a),"actual_typed_vertex_mismatches":tile_typed_mismatches,"raw_analytic_y_mismatches":tile_analytic_mismatches,"raw_analytic_nonpond_mismatches":tile_nonpond_mismatches,"raw_analytic_max_y_m":tile_analytic_max_y_m})
			var origin:=w._chunk_origin(k)
			for local in [Vector2(7.3,13.2),Vector2(319.1,330.7),Vector2(637.7,633.1)]:
				var actual:=mesh_y(a,local);var q:Vector2=Vector2(origin.x,origin.z)+local
				var seat:=l._coarse_render_height(q,k)
				check(is_finite(actual) and absf(actual-seat)<.015,"actual original visual root seat samples exact emitted fan "+str(k))
				samples.append({"tile":[x,z],"local":[local.x,local.y],"actual_mesh_y":actual,"actual_root_seat_y":seat})
			if not w.fine.has(k) and l.far_forest.has(k) and not l.tree_sites.get(k,[]).is_empty():
				var site:Dictionary=l.tree_sites[k][0]
				var n:MultiMeshInstance3D=l.far_forest[k]
				var actual_root:=n.global_transform*n.multimesh.get_instance_transform(0).origin
				var q:=Vector2(site.p.x,site.p.z);var local:=q-Vector2(origin.x,origin.z);var expected:=mesh_y(a,local)
				check(not l.near_ids.has(site.id) and actual_root.distance_squared_to(Vector3(q.x,expected,q.y))<.0009,"actual emitted inactive visual tree root sits on actual emitted mesh "+str(site.id))
				tree_rows.append({"tile":[x,z],"site":site.id,"point":[q.x,q.y],"actual_visual_root":vec(actual_root),"actual_mesh_y":expected})
	check(analytic_tiles==[[5,7],[6,7],[10,7],[14,8],[14,9],[11,15]] and analytic_mismatches>0 and analytic_nonpond_mismatches==0 and analytic_max_y_m>0.0,"actual retained analytic mismatch only in the four original authored ponds, exact typed runtime representation")
	var seam_count:=0;var max_seam:=0.0
	for z in 16:
		for x in 16:
			var k:=Vector2i(x,z);var e:Dictionary=edges[k]
			if x<15:
				var other:Dictionary=edges[k+Vector2i(1,0)]
				for i in 65:max_seam=maxf(max_seam,absf(float(e[Vector2i(64,i)])-float(other[Vector2i(0,i)])))
				seam_count+=1
			if z<15:
				var other:Dictionary=edges[k+Vector2i(0,1)]
				for i in 65:max_seam=maxf(max_seam,absf(float(e[Vector2i(i,64)])-float(other[Vector2i(i,0)])))
				seam_count+=1
	check(seam_count==480 and max_seam==0.0 and tree_rows.size()>0 and samples.size()==768,"actual all480 shared visible seams and all-region source root samples")
	var bytes:=vertices*12+normals*12+indices*4
	check(bytes==(45219840 if positive else 12779520),"actual emitted position/normal/index byte budget")
	return {"rows":rows,"actual_vertices":vertices,"actual_normals":normals,"actual_indices":indices,"actual_raw_array_bytes":bytes,"actual_seams":seam_count,"actual_max_seam_m":max_seam,"actual_root_samples":samples,"actual_real_inactive_tree_roots":tree_rows,"raw_analytic_pond_tiles":analytic_tiles,"raw_analytic_y_mismatches":analytic_mismatches,"raw_analytic_nonpond_mismatches":analytic_nonpond_mismatches,"raw_analytic_max_y_m":analytic_max_y_m}
func native_quality()->Dictionary:
	return {"scale":root.scaling_3d_scale,"msaa":int(root.msaa_3d),"taa":root.use_taa,"screen_aa":int(root.screen_space_aa),"anisotropy":int(root.anisotropic_filtering_level)}
func entitlement_hash(p:CareerProgress)->String:return digest([p.clean_stars,p.clean_scores,p.mastery_stars,p.mastery_scores,p.records,p.available_tires()])
func native_memory()->Dictionary:
	return {"renderer_reported_video_bytes":int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),"static_memory_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),"actual_render_primitives":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),"actual_render_draw_calls":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),"software_renderer_diagnostic_not_hardware":true}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--swiss-complete20-native-out="):out=a.trim_prefix("--swiss-complete20-native-out=")
		elif a.begins_with("--selected-cpu-index="):requested_cpu_index=a.trim_prefix("--selected-cpu-index=").to_int()
	for f in ["--v04-world-preview","--true-scale-swiss","--swiss-survey-detail","--swiss-survey-complete-detail-review","--no-swiss-terrain3d","--no-swiss-survey-crags","--no-swiss-photo-macro","--no-swiss-surface-detail","--no-surveyed-cinema-lighting"]:
		check(f in args,"explicit matched diagnostic source flag "+f)
	check(not WorldPreviewProfile.enabled("--swiss-survey-crags") and not WorldPreviewProfile.enabled("--swiss-photo-macro") and not WorldPreviewProfile.enabled("--swiss-surface-detail") and not ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting"),"other material/light reviews intentionally off")
	arm="positive" if ExperimentalFeatures.runtime_requested(&"swiss_complete_coarse20_review") else ("negative" if "--no-swiss-complete-coarse20-review" in args else "stock")
	var positive:=arm=="positive"
	check(not out.is_empty() and DirAccess.dir_exists_absolute(out),"isolated native evidence directory")
	var rd:=RenderingServer.get_rendering_device()
	check(DisplayServer.get_name()=="X11" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan" and rd!=null and requested_cpu_index>=0 and not OS.has_feature("web") and not WebProfile.compatibility() and bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),"actual desktop Vulkan Forward+ renderer, physical light and explicit adapter index")
	if failed!=0:quit(failed);return
	var adapter:=RenderingServer.get_video_adapter_name()
	check(not adapter.is_empty(),"actual native adapter readback")
	source_photo=Image.new();var loaded:=source_photo.load(ProjectSettings.globalize_path(PHOTO_PATH))
	check(loaded==OK and source_photo.get_size()==Vector2i(2048,2048) and FileAccess.get_sha256(PHOTO_PATH)==PHOTO_SHA,"actual dated real geographic photo reference, not bound as albedo")
	if failed!=0:quit(failed);return
	seed(9127)
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
	var actual_settings:Dictionary={"quality":settings.values.get("quality"),"contact_shadows":settings.values.get("contact_shadows"),"outdoor_atmosphere":settings.values.get("outdoor_atmosphere")}
	check(actual_settings=={"quality":2,"contact_shadows":false,"outdoor_atmosphere":0},"same controlled High native actual baseline settings")
	if failed!=0:quit(failed);return
	var saved_before:=save_hash()
	set_meta(FreeExplorePlacement.STAGE_META,4)
	check(change_scene_to_file(FreeExplorePlacement.SCENE)==OK,"actual public Free Exploration entry")
	for i in 180:
		await physics_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path==SCENE:
			g=current_scene;break
	check(is_instance_valid(g),"actual Swiss geographic stage handoff")
	if failed!=0:quit(failed);return
	await frames(4)
	check(g.visual and g.career.exploring() and g.career.read_only and g.state=="READY" and g.world.survey_detail.complete_archive_active and g.world.complete_coarse20_active==positive and is_instance_valid(g.exposure) and not is_instance_valid(g.terrain3d_visual),"actual native stage source and real Explore authority")
	check(target_hash()=={"count":8977,"hash":"a0f459084854d4fce69185e16730854a674ce715c73988557069f4c8dbbdee33"},"same immutable actual target identity/mass/recipe as prior exact physical proof")
	if failed!=0:quit(failed);return
	var en:WorldEnvironment=g.find_children("*","WorldEnvironment",true,false)[0]
	var sun:DirectionalLight3D=g.find_children("*","DirectionalLight3D",true,false)[0]
	var environment:Dictionary={"tonemap":en.environment.tonemap_mode,"exposure":en.environment.tonemap_exposure,"sky_intensity":en.environment.background_intensity,"sky_energy":en.environment.background_energy_multiplier,"fog":en.environment.fog_density,"ambient_energy":en.environment.ambient_light_energy,"sun_lux":sun.light_intensity_lux,"sun_pose":pose(sun.global_transform),"sun_shadow_enabled":sun.shadow_enabled,"sun_shadow_range":sun.directional_shadow_max_distance,"sun_shadow_mode":sun.directional_shadow_mode,"real_stage_exposure":[g.exposure.exposure_aperture,g.exposure.exposure_shutter_speed,g.exposure.exposure_sensitivity]}
	var original_quality:=native_quality()
	check(root.scaling_3d_scale==1.0 and root.msaa_3d==Viewport.MSAA_2X and root.use_taa and root.screen_space_aa==Viewport.SCREEN_SPACE_AA_DISABLED and root.anisotropic_filtering_level==Viewport.ANISOTROPY_16X,"actual unchanged original High quality scale, AA and filtering")
	var before_entitlements:=entitlement_hash(g.career.progress)
	var coarse:=actual_all_coarse(positive)
	check(write_json(out.path_join("actual-coarse-source-witness.json"),coarse),"raw actual coarse source witness saved before gate")
	if failed!=0:quit(failed);return
	var result:Array=[]
	for site in SITES:
		var label:String=site[0];var p:Vector2=site[1];var expected:float=site[5]
		var placement:Dictionary=await g.explore_place(p,"child_bike")
		check(placement.get("ok",false),"actual legal parked Explore placement "+label)
		if not placement.get("ok",false):break
		if is_instance_valid(g.exploration_panel) and g.exploration_panel.visible:g.exploration_panel.close()
		await frames(3)
		var geometry:=actual_geometry(p)
		check(absf(float(geometry.height)-expected)<.025 and absf(float(geometry.ray.get("height",1e20))-float(geometry.height))<.035 and geometry.source_active and geometry.surface_kind==site[6],"actual prior source height/surface/native mesh and Jolt "+label)
		check(geometry.active<=10 and geometry.cache<=6 and geometry.mesh_rows.size()==1 and int(geometry.mesh_rows[0].vertices)==6561 and int(geometry.mesh_rows[0].indices)==38400,"same bounded original source residency and actual positive mesh "+label)
		g.director.make_current()
		var ready:=await capture(label+"-01-real-ready",g.director,"released Ready gameplay camera with HUD",p)
		var qa:=Camera3D.new();qa.name="HeldSourceInspectionCamera";g.add_child(qa)
		var optical:CameraAttributesPhysical=g.exposure.duplicate() as CameraAttributesPhysical
		optical.frustum_focal_length=24.0;optical.frustum_focus_distance=25.0;optical.frustum_near=.08;optical.frustum_far=g.director.far
		qa.attributes=optical;qa.near=.08;qa.far=g.director.far
		qa.global_position=site[2];qa.look_at(site[3],Vector3.UP);qa.make_current()
		var canvases:Array=[];canvas_states(g,canvases)
		var inspect:=await capture(label+"-02-fixed-source-inspection",qa,"QA matched fixed source inspection, no gameplay camera claim",p)
		for q in canvases:
			if is_instance_valid(q[0]):q[0].visible=q[1]
		g.director.make_current();qa.queue_free();await process_frame
		result.append({"site":label,"source_point":[p.x,p.y],"placement":placement,"geometry":geometry,"real_ready":ready,"fixed_inspection":inspect})
		check(g.state=="READY" and g.tire.freeze and g.stage_score==0 and g.hit_ids.is_empty() and target_hash().hash=="a0f459084854d4fce69185e16730854a674ce715c73988557069f4c8dbbdee33","no launch or score, actual source target identity "+label)
	check(result.size()==4 and saved_before==save_hash(),"all four distinct real regions and career file unchanged")
	var memory:=native_memory()
	check(native_quality()==original_quality,"actual quality profile unchanged after all real source raster frames")
	# Separate actual Jolt prefix; suppress rendering only AFTER real native
	# PNGs. This is solver evidence, not a rendered gameplay performance claim.
	RenderingServer.render_loop_enabled=false
	var route_rows:Array=[]
	var power:=float(CareerLaunchProfile.speed_range(g.spec).y)
	check(g.launch(power,175.34),"actual ordinary legal ES launch after same parked source captures")
	if failed!=0:quit(failed);return
	for tick in 600:
		await physics_frame
		var p:Vector3=g.tire.position;var v:Vector3=g.tire.linear_velocity;var av:Vector3=g.tire.angular_velocity
		check(p.is_finite() and v.is_finite() and av.is_finite(),"actual native solver finite row "+str(tick))
		route_rows.append({"tick":tick,"state":g.state,"position":vec(p),"velocity":vec(v),"spin":vec(av),"path":g.path_length,"score":g.stage_score,"hits":g.hit_ids.size(),"active":g.world.survey_detail.active.size(),"cache":g.world.survey_detail.cache.size(),"target_count":g.targets.live.size()})
		if g.state!="RUNNING":break
	var hit_points:=0;var hits:=0
	for e in g.score_events:
		if e.event=="physical_target_hit":hit_points+=int(e.data.base_points);hits+=1
		if e.event=="ledger_reward":hit_points+=int(e.data.points)
	check(route_rows.size()==600 and float(g.path_length)>3.0 and hit_points==g.stage_score and hits==g.hit_ids.size(),"actual 600-tick native solver prefix and score conservation")
	check(g.world.survey_detail.peak_active<=10 and g.world.survey_detail.peak_cache<=6 and g.world.max_resident<=14 and g.targets.peak_live<=128 and save_hash()==saved_before and entitlement_hash(g.career.progress)==before_entitlements and target_hash().hash=="a0f459084854d4fce69185e16730854a674ce715c73988557069f4c8dbbdee33","actual solver source/target/career residency bounds")
	check(write_json(out.path_join("actual-native-solver-route.json"),{"rows":route_rows,"actual_render_loop_suppressed":true,"actual_ordinary_legal_launch":true,"actual_terminal_claim":false}),"actual solver raw saved")
	var report={"arm":arm,"actual_adapter":adapter,"requested_cpu_index":requested_cpu_index,"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"actual_display":DisplayServer.get_name(),"environment":environment,"actual_settings":actual_settings,"source_manifest_sha256":SwissSurveyDetail.COMPLETE_MANIFEST_SHA,"source_reference_sha256":PHOTO_SHA,"rows":result,"actual_coarse":coarse,"actual_native_quality":original_quality,"actual_native_memory":memory,"actual_solver_route_sha256":FileAccess.get_sha256(out.path_join("actual-native-solver-route.json")),"failure_count":failed,"saved_before":saved_before,"saved_after":save_hash(),"native_art_accepted":false,"actual_parked_views":true,"actual_solver_prefix":true,"actual_terminal_claim":false}
	check(write_json(out.path_join("report.json"),report),"native report saved")
	print("SWISS_COMPLETE20_NATIVE "+JSON.stringify({"arm":arm,"actual_regions":result.size(),"failures":failed,"actual_adapter":adapter}))
	g.trace.close()
	quit(failed)
