extends SceneTree
# Actual source model/mesh, source coverage and controlled real camera
# tile streaming test. No native raster, tire, shader visual claim,
# editor performance, or actual game route qualification.
class SourceWorld extends Node3D:
	var regional_profile:IrishDingleCoherentTerrain
	func surface_kind(x:float,z:float)->String:return regional_profile.surface_kind(x,z)
	func in_lake(x:float,z:float)->bool:return regional_profile.water_site_at(x,z)>=0
	func surface_fx_height(x:float,z:float)->float:return regional_profile.collision_height(x,z)
	func normal_at(x:float,z:float)->Vector3:return regional_profile.normal_at(x,z)
var errors:Array[String]=[]
var checks:=0
func _initialize()->void:call_deferred("_run")
func check(v:bool,n:String)->void:
	checks+=1
	if not v:errors.append(n);push_error(n)
func _actual_root_check(h:IrishDingleCPhotoSward,rows:Array[Dictionary])->Dictionary:
	var bad:=0;var seen:Dictionary={};var oids:Dictionary={};var max_height:=0.
	for q in rows:
		var p:Vector2=q.p;var source:=h.authority.source_support(p)
		if seen.has(q.root_id) or source.is_empty() or int(source.source_oid)!=int(q.source_oid) or int(source.source_class)!=int(q.source_class) or h.world.in_lake(p.x,p.y) or h.world.surface_kind(p.x,p.y)!="GRASS":bad+=1
		seen[q.root_id]=true;oids[int(q.source_oid)]=true
		var tr:Transform3D=q.pose
		var mesh:Dictionary=h.catalog[int(q.role)]
		var half:Vector2=mesh.footprint+Vector2.ONE*.015
		# Independent actual root seat and visible pose dimensions, exact
		# source native geometry, no source-unsupported artificial fill.
		if not tr.origin.is_finite() or absf(tr.origin.y+h.world.surface_fx_height(p.x,p.y)*-1.)>.0271 or float(q.max_blade_m)>.12 or not half.is_finite():bad+=1
		var actual_normal:Vector3=h.world.normal_at(p.x,p.y)
		if absf(tr.basis.x.dot(actual_normal))>.0001 or absf(tr.basis.z.dot(actual_normal))>.0001 or tr.basis.y.normalized().dot(actual_normal)<.9999 or absf(tr.basis.x.length()-1.)>.0001 or absf(tr.basis.z.length()-1.)>.0001:bad+=1
		for x in [-1.,1.]:
			for z in [-1.,1.]:
				var corner:Vector3=tr*Vector3(float(x)*half.x,0.,float(z)*half.y)
				var ground:float=h.world.surface_fx_height(corner.x,corner.z)
				if not is_finite(ground) or corner.y-ground>.03:bad+=1
		max_height=maxf(max_height,float(q.max_blade_m))
	return {"rows":rows.size(),"bad":bad,"unique_ids":seen.size(),"source_oids":oids.size(),"max_blade_m":max_height}
func _run()->void:
	var profile:=IrishDingleCoherentTerrain.new();profile.configure(0)
	check(profile.actual_dingle_c_active,"exact native C profile")
	var source:=IrishDingleCSurfaceHabitat.new();check(source.configure(profile),"exact native habitat authority")
	var world:=SourceWorld.new();world.regional_profile=profile;root.add_child(world)
	var h:IrishDingleCPhotoSward
	var model_only:=OS.get_cmdline_user_args().has("--source-model-only")
	var expected:=OS.get_cmdline_user_args().has("--expect-photo-sward")
	var records:Array[Dictionary]=[]
	var low:IrishDingleCLowHabitat
	var initial_low_receipt:Dictionary={};var original_plan_parts:Array[String]=[]
	if model_only:
		h=IrishDingleCPhotoSward.new();world.add_child(h)
		h.world=world;h.authority=source
		check(h._init_catalog(),"actual source photographic texture and mesh import")
	else:
		low=IrishDingleCLowHabitat.new();world.add_child(low)
		var started:=Time.get_ticks_usec()
		check(low.configure(world,source,Vector2(-10.,-210.)),"actual existing low flora and optional photo source configured")
		var setup_usec:=Time.get_ticks_usec()-started
		low.set_process(false);low.set_physics_process(false)
		h=low.photo_sward
		check(is_instance_valid(h)==expected,"actual feature positive/stock/explicit negative")
		initial_low_receipt=low.snapshot();initial_low_receipt["source_only_setup_wall_usec"]=setup_usec
		var old_roles:Dictionary={}
		for tile in low.live.values():
			for row in tile.rows:
				var role:int=row.role;old_roles[str(role)]=int(old_roles.get(str(role),0))+1
		for q:Vector2 in [Vector2(32,56),Vector2(62,-6),Vector2(472,104),Vector2(792,336),Vector2(814,284),Vector2(1044,-150),Vector2(-10,-210)]:
			original_plan_parts.append(str(low.plan(low._key(q))))
		var plan_bytes:PackedByteArray="\n".join(PackedStringArray(original_plan_parts)).to_utf8_buffer()
		initial_low_receipt["original_geographic_plan_sha256"]=IrishDingleCSurfaceHabitat.digest(plan_bytes)
		initial_low_receipt["actual_rendered_original_roles"]=old_roles
		check(not bool(initial_low_receipt.actual_tread_observer_bound),"isolated actual unbound solver observer explicit, no fake tread")
		if not expected:
			check(not is_instance_valid(h) and int(old_roles.get("0",0))>0 and low.previous_key==low._key(Vector2(-12.,0.)),"disabled retains actual original lawn source geometry and old initialization")
			_finish({"scope":"actual existing low flora stock or explicit-negative only","initial_low":initial_low_receipt});return
		check(int(old_roles.get("0",0))==0 and int(old_roles.get("1",0))==0 and int(old_roles.get("2",0))>0,"positive replaces only fern cards; actual original flowers remain")
		check(low.materials.has(h.materials[0]) and low.materials.has(h.materials[1]),"actual photo shader materials included in existing observer owner list")
		check(h.initial_source_center==Vector2(-10.,-210.) and h.previous_near==h._key(Vector2(-10.,-210.),0) and h.previous_mid==h._key(Vector2(-10.,-210.),1),"actual positive initialized at explicitly supplied geographic crest, no old opening stream")
	check(h.catalog.size()==4 and h.materials.size()==2,"actual four source metric blade patch meshes and two shader tiers")
	for row:Dictionary in h.catalog:
		var mesh:ArrayMesh=row.mesh
		var actual_faces:=int(mesh.get_faces().size()/3)
		check(actual_faces==int(row.blades)*8 and actual_faces==int(row.triangles),"actual source blade topology")
		check(float(row.min_blade_m)>.030 and float(row.max_blade_m)<.09 and Vector2(row.footprint).length()<.83,"actual source metric blade shape")
		records.append({"tier":row.tier,"variant":row.variant,"actual_blades":row.blades,"actual_faces":actual_faces,"min_blade_m":row.min_blade_m,"max_blade_m":row.max_blade_m,"actual_footprint":str(row.footprint)})
	var geographic:Array[Dictionary]=[];var all_rows:Array[Dictionary]=[]
	# Fixed geographic source fields; deliberately unrelated to player
	# launch heading, camera target or observed tire trajectory.
	for q:Vector2 in [Vector2(32,56),Vector2(62,-6),Vector2(472,104),Vector2(792,336),Vector2(814,284),Vector2(1044,-150),Vector2(-10,-210)]:
		for tier in 2:
			var k:=h._key(q,tier);var rows:=h.plan(k,tier)
			var receipt:=_actual_root_check(h,rows)
			check(int(receipt.bad)==0,"actual source roots and physical soil seat")
			check(str(rows)==str(h.plan(k,tier)),"exact geographic root repeat")
			var count:=0;var tile:=IrishDingleCPhotoSward.NEAR_TILE if tier==0 else IrishDingleCPhotoSward.MID_TILE
			var grid:=IrishDingleCPhotoSward.NEAR_GRID if tier==0 else IrishDingleCPhotoSward.MID_GRID
			for i in grid:
				for j in grid:
					var p:Vector2=(Vector2(k)+Vector2((float(i)+.5)/grid,(float(j)+.5)/grid))*tile
					if source.is_physical_grass_source(p) and not world.in_lake(p.x,p.y):count+=1
			receipt["site"]=str(q);receipt["tier"]=tier;receipt["nominal_physically_owned_grass_cell_centers"]=count;geographic.append(receipt);all_rows.append_array(rows)
	check(all_rows.size()>350,"actual multi-district geographic source coverage")
	if model_only:
		check(h.get_child_count()==0 and h.live.is_empty(),"source-model only no world geometry registration")
		_finish({"scope":"actual photo-source mesh and geographic source root plan only","meshes":records,"geographic":geographic});return
	var camera:=Camera3D.new();world.add_child(camera);camera.current=true
	var added_count:=0;var removed_count:=0;var visible_churn:=0;var route_valid:=true
	var max_sync_usec:=0;var all_sync_usec:=0;var max_fade_envelope_triangles:=0;var max_fade_envelope_blades:=0
	var prev:=Vector2(-10.,-210.)
	h.sync(prev)
	for i in 121:
		var p:=Vector2(-10.+float(i)*.45,-210.)
		camera.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+.68,p.y)
		var old:=h.live.duplicate()
		var begun:=Time.get_ticks_usec()
		if not h.sync(Vector2(camera.global_position.x,camera.global_position.z)):route_valid=false;break
		var duration:=Time.get_ticks_usec()-begun;max_sync_usec=maxi(max_sync_usec,duration);all_sync_usec+=duration
		var envelope_triangles:=0;var envelope_blades:=0
		for tile in h.live.values():
			var fade_far:=IrishDingleCPhotoSward.NEAR_FADE_END if int(tile.tier)==0 else IrishDingleCPhotoSward.MID_FADE_END
			var start_fade:=0. if int(tile.tier)==0 else IrishDingleCPhotoSward.NEAR_FADE_START
			for row in tile.roots:
				var d:float=Vector2(row.p).distance_to(p)
				if d<fade_far and d>=start_fade:envelope_triangles+=int(row.triangles);envelope_blades+=int(row.blade_count)
		max_fade_envelope_triangles=maxi(max_fade_envelope_triangles,envelope_triangles);max_fade_envelope_blades=maxi(max_fade_envelope_blades,envelope_blades)
		for id in h.live:
			if old.has(id):continue
			added_count+=1
			var tile:Dictionary=h.live[id]
			var far:=IrishDingleCPhotoSward.NEAR_FADE_END if int(tile.tier)==0 else IrishDingleCPhotoSward.MID_FADE_END
			for q in tile.roots:
				if Vector2(q.p).distance_to(p)<far-.001:visible_churn+=1
		for id in old:
			if h.live.has(id):continue
			removed_count+=1
			var tile:Dictionary=old[id]
			var far:=IrishDingleCPhotoSward.NEAR_FADE_END if int(tile.tier)==0 else IrishDingleCPhotoSward.MID_FADE_END
			for q in tile.roots:
				if Vector2(q.p).distance_to(prev)<far-.001:visible_churn+=1
		prev=p
	check(route_valid and added_count>0 and removed_count>0 and visible_churn==0,"actual controlled camera tile movement only outside exact shader fade envelope")
	var live_receipt:=h.snapshot()
	check(int(live_receipt.actual_source_geometry_roots)>0 and int(live_receipt.actual_photo_blades)>0 and int(live_receipt.peak_triangles)<=IrishDingleCPhotoSward.MAX_TRIANGLES,"actual source geometry budget")
	check(float(live_receipt.actual_loaded_fade_safety_m)>.5 and int(live_receipt.actual_new_colliders)==0,"actual source stream margin and zero physical bodies")
	_finish({"scope":"actual controlled-camera source geometry lifecycle; no raster, no actual player/tire/tread proof","meshes":records,"geographic":geographic,"actual_source":live_receipt,"actual_added_tiles":added_count,"actual_removed_tiles":removed_count,"actual_visible_root_churn":visible_churn,"initial_low":initial_low_receipt,"source_only_sync_total_wall_usec":all_sync_usec,"source_only_max_sync_wall_usec":max_sync_usec,"max_shader_fade_envelope_triangle_proxy":max_fade_envelope_triangles,"max_shader_fade_envelope_blade_proxy":max_fade_envelope_blades})
func _finish(receipt:Dictionary)->void:
	print(JSON.stringify({"checks":checks,"errors":errors,"receipt":receipt}))
	quit(0 if errors.is_empty() else 1)
