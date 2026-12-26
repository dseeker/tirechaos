extends SceneTree
## Actual full regional stage, independently created baseline vs candidate.
const Relief=preload("res://scripts/irish_source_relief.gd")
const Sward=preload("res://scripts/irish_source_sward.gd")
const Cards=preload("res://scripts/irish_sward_card_source.gd")
const Unified=preload("res://scripts/irish_sward_unified.gd")
var g:Node3D
var out:=""
var mode:=""
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("_run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func _hash_records(a:Array)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for item in a:h.update(JSON.stringify(item).to_utf8_buffer())
	return h.finish().hex_encode()
func _terrain_records(w:MountainWorld,p:RegionalTerrainScale)->Array:
	var records:Array=[]
	for i in 9:
		for j in 9:
			var q:Vector2=p.minimum+p.dimensions()*Vector2(float(i)/8.,float(j)/8.)
			records.append([q.x,q.y,w.height(q.x,q.y),v(w.normal_at(q.x,q.y))])
	return records
func _target_records(w:MountainWorld)->Array:
	var records:Array=[]
	for t in w.targets.get_children():
		var d:=t as DescentTarget
		if d==null:continue
		records.append([d.target_id,d.kind,d.prop_catalog_id,v(d.graze_origin),d.career_light_mass])
	records.sort_custom(func(a,b):return str(a[0])<str(b[0]))
	return records
func _geo_records(geo:RegionalUplandLandscape)->Array:
	var records:Array=[]
	for item in geo.plans:
		records.append([item.sku,item.p.x,item.p.y,item.physical_radius])
	records.sort_custom(func(a,b):return str(a)<str(b))
	return records
func _plant_hash(ground:RegionalGroundEcology)->Dictionary:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	var count:=0;var batches:=0
	for table in [ground.live,ground.close_live]:
		var keys:Array=table.keys()
		keys.sort_custom(func(a,b):return str(a)<str(b))
		for key in keys:
			var r:Dictionary=table[key]
			h.update(str(key).to_utf8_buffer())
			for node:MultiMeshInstance3D in r.nodes:
				if not is_instance_valid(node):continue
				var m:=node.multimesh
				batches+=1;count+=m.instance_count
				for i in m.instance_count:
					var t:=node.global_transform*m.get_instance_transform(i)
					h.update(PackedFloat32Array([t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]).to_byte_array())
	return {"count":count,"batches":batches,"sha256":h.finish().hex_encode()}
func _sward_stats(field:Node3D)->Dictionary:
	var state:Dictionary=field.snapshot()
	var readback:=0;var max_error:=0.0;var stable:=true;var height_checked:=0
	var gain_min:=INF;var gain_max:=0.0;var gain_sum:=0.0
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	var roots:=HashingContext.new();roots.start(HashingContext.HASH_SHA256)
	for table in [field.core,field.extra]:
		var keys:Array=table.keys()
		keys.sort_custom(func(a,b):return str(a)<str(b))
		for key in keys:
			var data:Dictionary=table[key]
			for node:MultiMeshInstance3D in data.nodes:
				var mm:=node.multimesh
				stable=stable and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and node.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				readback+=mm.instance_count
				for i in mm.instance_count:
					var t:=node.global_transform*mm.get_instance_transform(i)
					var gain:=mm.get_instance_custom_data(i).a*Unified.MAX_GAIN
					gain_min=minf(gain_min,gain);gain_max=maxf(gain_max,gain);gain_sum+=gain
					h.update(PackedFloat32Array([t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]).to_byte_array())
					roots.update(PackedFloat32Array([t.origin.x,t.origin.y,t.origin.z]).to_byte_array())
					if i%13==0:
						max_error=maxf(max_error,absf(t.origin.y+Sward.SEAT-field.world.surface_fx_height(t.origin.x,t.origin.z)));height_checked+=1
	state["readback_count"]=readback;state["root_error"]=max_error;state["root_samples"]=height_checked;state["shadow_stable"]=stable
	state["pose_sha256"]=h.finish().hex_encode();state["root_sha256"]=roots.finish().hex_encode()
	state["gain_min"]=gain_min;state["gain_max"]=gain_max;state["gain_mean"]=gain_sum/maxi(1,readback)
	return state
func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--unified-review-mode="):mode=arg.trim_prefix("--unified-review-mode=")
	if out.is_empty() or mode not in ["baseline","candidate"] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		printerr("IRISH UNIFIED REVIEW needs real native Forward+ display");quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",0,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 4:await physics_frame
	var world:MountainWorld=g.world
	var geo:RegionalUplandLandscape=world.regional_upland_landscape
	if geo==null or geo.ground_ecology==null or world.biome!=0:
		printerr("IRISH UNIFIED REVIEW expected real Irish regional ecology");quit(3);return
	var ground:RegionalGroundEcology=geo.ground_ecology
	var candidate:=mode=="candidate"
	if not Relief.allowed(WebProfile.compatibility()) or world.ground_material.shader.resource_path.ends_with("_source_sward_unified.gdshader")!=candidate or not (world.ground_material.shader.resource_path.ends_with("_source_relief.gdshader") or world.ground_material.shader.resource_path.ends_with("_source_sward_unified.gdshader")):
		printerr("IRISH UNIFIED REVIEW unexpected material path ",world.ground_material.shader.resource_path);quit(4);return
	var optical:=true
	for m in ground.mats:optical=optical and m.shader.resource_path.ends_with("_source_relief.gdshader")
	if not optical:
		printerr("IRISH UNIFIED REVIEW unexpected actual botanical shader path");quit(5);return
	var sward:Node3D=ground.source_sward
	if not is_instance_valid(sward) or not Sward.allowed(WebProfile.compatibility()) or not Cards.allowed(WebProfile.compatibility()) or not sward.card_active or Unified.allowed(WebProfile.compatibility())!=candidate or sward.unified_active!=candidate:
		printerr("IRISH CARDS REVIEW unexpected active source");quit(8);return
	g.set_process(false);g.set_physics_process(false)
	g.camera.set_process(false);g.camera.set_physics_process(false)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	var p:RegionalTerrainScale=geo.profile
	var samples:=[["01-upper-turf",Vector2(.23,.31),.65,5.,.15],["02-upper-sward",Vector2(.23,.31),1.25,13.,1.2],["03-mid-sward",Vector2(.49,.67),1.5,17.,1.2],["04-lower-middle",Vector2(.77,.39),6.5,32.,1.2]]
	var ok:=true
	for sample in samples:
		var q:Vector2=p.minimum+p.dimensions()*sample[1]
		var eye:=Vector3(q.x,world.surface_fx_height(q.x,q.y)+float(sample[2]),q.y)
		var tx:float=q.x+float(sample[3]);var tz:float=q.y+float(sample[3])*.22
		var focus:=Vector3(tx,world.surface_fx_height(tx,tz)+float(sample[4]),tz)
		world.sync_region(eye);geo.sync(eye,Vector3.ZERO,true);ground.sync(eye,true)
		await physics_frame
		g.camera.global_position=eye;g.camera.look_at(focus);g.camera.fov=65.
		RenderingServer.render_loop_enabled=true
		for f in 3:await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		var saved:=im.save_png(out.path_join(str(sample[0])+".png"))
		RenderingServer.render_loop_enabled=false
		var plants:=_plant_hash(ground)
		var sward_stats:Dictionary=_sward_stats(sward)
		var draw_count:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var row:Dictionary={"label":sample[0],"eye":v(eye),"focus":v(focus),"basis":[v(g.camera.global_basis.x),v(g.camera.global_basis.y),v(g.camera.global_basis.z)],"fov":g.camera.fov,"terrain_height":world.height(q.x,q.y),"surface_height":world.surface_fx_height(q.x,q.y),"plant_count":plants.count,"plant_batches":plants.batches,"plant_poses_sha256":plants.sha256,"pixels":[im.get_width(),im.get_height()],"sward":sward_stats,"draw_calls":draw_count,"primitives":primitives}
		rows.append(row)
		print("IRISH UNIFIED MATCH ",JSON.stringify(row)," saved=",saved)
		ok=ok and saved==OK and plants.count>0 and sward_stats.instances>1000 and sward_stats.readback_count==sward_stats.instances and sward_stats.root_error<.004 and sward_stats.shadow_stable
	var suns:Array=[]
	for child in world.find_children("*","DirectionalLight3D",true,false):
		var sun:=child as DirectionalLight3D
		suns.append([v(sun.global_basis.x),v(sun.global_basis.y),v(sun.global_basis.z),sun.light_intensity_lux,sun.light_energy,[sun.light_color.r,sun.light_color.g,sun.light_color.b],sun.shadow_enabled])
	var env:Environment=world.env
	var manifest:Dictionary={"mode":mode,"source_sha":OS.get_environment("GITHUB_SHA"),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"source_sward_active":true,"card_active":true,"unified_active":candidate,"ground_shader":world.ground_material.shader.resource_path,"plant_shaders":ground.mats.map(func(m):return m.shader.resource_path),"terrain_sha256":_hash_records(_terrain_records(world,p)),"targets_sha256":_hash_records(_target_records(world)),"target_count":world.target_count,"hazard_count":world.hazard_count,"geo_count":geo.plans.size(),"geo_sha256":_hash_records(_geo_records(geo)),"environment":[env.tonemap_mode,env.tonemap_exposure,env.background_intensity,env.ambient_light_energy,ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")],"suns":suns,"views":rows}
	var file:=FileAccess.open(out.path_join("manifest.json"),FileAccess.WRITE)
	if file==null:quit(6);return
	file.store_string(JSON.stringify(manifest,"  "))
	print("IRISH SOURCE UNIFIED MANIFEST ",JSON.stringify(manifest))
	quit(0 if ok else 7)
