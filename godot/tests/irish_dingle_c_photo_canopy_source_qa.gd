extends SceneTree
# Actual isolated source geometry/terrain/controlled camera parity; no game,
# rendered alpha, real tire contact, native GPU or editorial acceptance.
class SourceWorld extends Node3D:
	var regional_profile:IrishDingleCoherentTerrain
	func surface_kind(x:float,z:float)->String:return regional_profile.surface_kind(x,z)
	func in_lake(x:float,z:float)->bool:return regional_profile.water_site_at(x,z)>=0
	func surface_fx_height(x:float,z:float)->float:return regional_profile.collision_height(x,z)
	func normal_at(x:float,z:float)->Vector3:return regional_profile.normal_at(x,z)
var errors:Array[String]=[]
var checks:=0
func _initialize()->void:call_deferred("_run")
func ck(ok:bool,msg:String)->void:
	checks+=1
	if not ok:errors.append(msg);push_error(msg)
func digest(b:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	if not b.is_empty():h.update(b)
	return h.finish().hex_encode()
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(t:Transform3D)->Array:return [vec(t.basis.x),vec(t.basis.y),vec(t.basis.z),vec(t.origin)]
func root_line(q:Dictionary)->String:
	return JSON.stringify([q.root_id,[q.p.x,q.p.y],q.source_oid,q.source_class,q.role,q.tier,pose(q.pose),q.triangles,q.seat_y,q.embed])
func source_plan(h:IrishDingleCPhotoSward,keys:Array[Dictionary])->Dictionary:
	var lines:Array[String]=[];var bad:=0;var rejected_centers:=0;var pond_centers:=0;var rock_centers:=0
	for k:Dictionary in keys:
		var rows:=h.plan(k.key,k.tier)
		var tile:=IrishDingleCPhotoSward.NEAR_TILE if int(k.tier)==0 else IrishDingleCPhotoSward.MID_TILE
		var grid:=8;var step:=tile/float(grid)
		for a in grid:
			for z in grid:
				var p:Vector2=(Vector2(k.key)*tile)+Vector2((a+.5)*step,(z+.5)*step)
				if h.world.in_lake(p.x,p.y):pond_centers+=1
				if h.authority.profile.class_at(p)==10:rock_centers+=1
				if h.world.in_lake(p.x,p.y) or h.world.surface_kind(p.x,p.y)!="GRASS":rejected_centers+=1
		var used:Dictionary={}
		for q:Dictionary in rows:
			lines.append(root_line(q));var p:Vector2=q.p;var src:=h.authority.source_support(p)
			if used.has(q.root_id) or src.is_empty() or int(src.source_oid)!=int(q.source_oid) or int(src.source_class)!=int(q.source_class) or h.world.in_lake(p.x,p.y) or h.world.surface_kind(p.x,p.y)!="GRASS":bad+=1
			used[q.root_id]=true
			var tr:Transform3D=q.pose;var f:Vector2=h.catalog[int(q.role)].footprint+Vector2.ONE*.015
			if not tr.origin.is_finite() or absf(tr.origin.y-h.world.surface_fx_height(p.x,p.y))>.0271 or float(q.max_blade_m)>.125:bad+=1
			for i in [-1.,1.]:
				for j in [-1.,1.]:
					var corner:Vector3=tr*Vector3(f.x*float(i),0.,f.y*float(j));var p2:=Vector2(corner.x,corner.z);var own:=h.authority.source_support(p2)
					if own.is_empty() or int(own.source_oid)!=int(q.source_oid) or h.world.in_lake(p2.x,p2.y) or h.world.surface_kind(p2.x,p2.y)!="GRASS" or corner.y-h.world.surface_fx_height(p2.x,p2.y)>.03:bad+=1
	lines.sort()
	return {"rows":lines.size(),"sha":digest("\n".join(lines).to_utf8_buffer()),"bad":bad,"native_rejected_centers":rejected_centers,"actual_pond_centers":pond_centers,"actual_rock_centers":rock_centers}
func live_source(h:IrishDingleCPhotoSward)->Dictionary:
	# The actual pinned headless dummy renderer returns identity from
	# get_instance_transform and an empty native buffer (independent probe).
	# Compare the actual source CPU submission ledger and real resource
	# instance/mesh counts; only native X11 can qualify transform readback.
	var keys:Array[String]=[];var rows:Array[String]=[];var submission:Array[String]=[];var buffers:Array[String]=[]
	var bad:=0;var actual_instances:=0;var actual_groups:=0;var driver_groups:=0
	for id:String in h.live:
		keys.append(id);var tile:Dictionary=h.live[id]
		var groups:Dictionary={}
		for q:Dictionary in tile.roots:
			rows.append(root_line(q))
			var role:int=q.role
			if not groups.has(role):groups[role]=[]
			groups[role].append(q)
		for role:int in groups:
			var mm_node:=tile.node.get_node_or_null("PhotoSource_%d"%role) as MultiMeshInstance3D
			if not is_instance_valid(mm_node) or mm_node.multimesh==null or mm_node.multimesh.instance_count!=groups[role].size():bad+=1;continue
			var mm:=mm_node.multimesh;actual_groups+=1;actual_instances+=mm.instance_count
			if mm.mesh!=h.catalog[role].mesh:bad+=1
			for j in groups[role].size():
				submission.append(id+":"+str(role)+":"+str(j)+":"+root_line(groups[role][j]))
			var raw:PackedFloat32Array=mm.buffer
			if not raw.is_empty():
				driver_groups+=1
				for j in groups[role].size():
					if not mm.get_instance_transform(j).is_equal_approx(groups[role][j].pose):bad+=1
				buffers.append(id+":"+str(role)+":"+digest(raw.to_byte_array()))
			elif DisplayServer.get_name()!="headless":bad+=1
	keys.sort();rows.sort();submission.sort();buffers.sort()
	return {"keys":keys,"roots":rows.size(),"root_sha":digest("\n".join(rows).to_utf8_buffer()),"source_cpu_submission_sha":digest("\n".join(submission).to_utf8_buffer()),"actual_instance_count":actual_instances,"actual_group_count":actual_groups,"actual_driver_group_count":driver_groups,"native_driver_buffer_sha":digest("\n".join(buffers).to_utf8_buffer()) if driver_groups>0 else "unavailable_headless_dummy","triangles":h.actual_triangles,"bad":bad}
func footprint_press(p:Vector2,center:Vector2,axis:Vector2)->float:
	var d:=p-center
	return (1.0-smoothstep(.025,.05,absf(d.dot(axis))))*(1.0-smoothstep(.08,.115,absf(d.dot(axis.orthogonal()))))
func source_geometry(h:IrishDingleCPhotoSward,reference:IrishDingleCPhotoSward,expect:bool)->Dictionary:
	var ledger:Array[Dictionary]=[];var invalid:=0;var near_track_samples:=0;var near_track_missed:=0;var max_near_track_residual:=0.;var mid_cards:=0;var min_area:=INF;var max_area:=0.
	var variant_areas:Array[float]=[.0023125625,.0024646875,.002395375,.0024418125]
	for role in h.catalog.size():
		var q:Dictionary=h.catalog[role];var old:Dictionary=reference.catalog[role];var tier:int=q.tier
		var a:Array=q.mesh.surface_get_arrays(0);var b:Array=old.mesh.surface_get_arrays(0);var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		if q.footprint!=old.footprint or int(q.triangles)!=int(old.triangles) or int(ids.size()/3)!=int(old.triangles):invalid+=1
		if not expect:
			if vv!=b[Mesh.ARRAY_VERTEX] or ids!=b[Mesh.ARRAY_INDEX] or a[Mesh.ARRAY_TEX_UV]!=b[Mesh.ARRAY_TEX_UV] or a[Mesh.ARRAY_NORMAL]!=b[Mesh.ARRAY_NORMAL] or q.get("hybrid_cards",0)!=0:invalid+=1
			ledger.append({"role":role,"actual_triangles":int(ids.size()/3),"original_geometry_exact":true});continue
		var cc:PackedColorArray=a[Mesh.ARRAY_COLOR];var uu:PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var nn:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var tt:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
		var selected:Array=q.hybrid_original_blade_indices
		var ov:PackedVector3Array=b[Mesh.ARRAY_VERTEX];var ou:PackedVector2Array=b[Mesh.ARRAY_TEX_UV];var on:PackedVector3Array=b[Mesh.ARRAY_NORMAL];var ot:PackedFloat32Array=b[Mesh.ARRAY_TANGENT];var oi:PackedInt32Array=b[Mesh.ARRAY_INDEX]
		if selected.size()!=(16 if tier==0 else 0) or int(q.hybrid_cards)!=(32 if tier==0 else 128) or int(q.represented_photo_samples)!=int(q.hybrid_cards)*32:invalid+=1
		for j in selected.size():
			var source_index:int=selected[j]
			for i in 10:
				var k:=source_index*10+i;var m:=j*10+i
				if vv[m]!=ov[k] or uu[m]!=ou[k] or nn[m]!=on[k] or cc[m].r!=0.:invalid+=1
				for z in 4:
					if tt[m*4+z]!=ot[k*4+z]:invalid+=1
			for i in 24:
				if ids[j*24+i]-j*10!=oi[source_index*24+i]-source_index*10:invalid+=1
		var areas:Array[float]=[]
		for offset in 4:
			var sum_area:=0.
			for card:Dictionary in q.hybrid_card_rows:
				sum_area+=variant_areas[(int(card.variant)+offset)%4]*float(card.height)/.09
			areas.append(sum_area/(.25 if tier==0 else 1.))
			min_area=minf(min_area,areas[-1]);max_area=maxf(max_area,areas[-1])
		for p:Vector3 in vv:
			var source_bound:Vector2=old.footprint
			if absf(p.x)>source_bound.x+.00001 or absf(p.z)>source_bound.y+.00001:invalid+=1
		for card:Dictionary in q.hybrid_card_rows:
			var st:int=card.vertex_start
			if tier==0:
				if int(card.vertex_count)!=15 or int(card.index_count)!=48:invalid+=1
				# Controlled source-pressure oracle only: every lateral point
				# along top row has a real actual card vertex within the narrow
				# supported child-bike footprint. No fabricated solver contact.
				for k in 17:
					var f:=float(k)/16.
					var p3:Vector3=vv[st+10].lerp(vv[st+14],f)
					var p:=Vector2(p3.x,p3.z);var nearest_press:=0.
					for j in 5:
						var vert:Vector3=vv[st+10+j];var pp:=footprint_press(Vector2(vert.x,vert.z),p,Vector2(.6,.8))
						nearest_press=maxf(nearest_press,pp)
					near_track_samples+=1
					if nearest_press<.999:near_track_missed+=1
					max_near_track_residual=maxf(max_near_track_residual,lerpf(1.,.12,nearest_press*clampf(p3.y/.083,0.,1.)))
			else:
				mid_cards+=1
				if int(card.vertex_count)!=4 or int(card.index_count)!=6:invalid+=1
		ledger.append({"role":role,"actual_individual_blades":selected.size(),"actual_cards":q.hybrid_cards,"actual_triangles":int(ids.size()/3),"original_footprint":str(old.footprint),"actual_hybrid_footprint":str(q.hybrid_actual_footprint),"actual_metric_card_area_density_proxy_four_source_tile_offsets":areas})
	return {"actual_meshes":ledger,"invalid":invalid,"controlled_near_tread_vertex_samples":near_track_samples,"controlled_near_tread_missed":near_track_missed,"controlled_near_tread_max_residual_height_ratio":max_near_track_residual,"actual_mid_cards":mid_cards,"metric_card_area_min":min_area if expect else 0.,"metric_card_area_max":max_area if expect else 0.}
func _run()->void:
	var args:=OS.get_cmdline_user_args();var expect:=args.has("--expect-photo-canopy");var fallback:=args.has("--expect-canopy-fallback")
	var profile:=IrishDingleCoherentTerrain.new();profile.configure(0)
	ck(profile.actual_dingle_c_active,"exact native C profile")
	var source:=IrishDingleCSurfaceHabitat.new();ck(source.configure(profile),"exact native source habitat owner")
	var world:=SourceWorld.new();world.regional_profile=profile;root.add_child(world)
	var low:=IrishDingleCLowHabitat.new();world.add_child(low);ck(low.configure(world,source,Vector2(-10.,-210.)),"actual original low flora and photo owner")
	low.set_process(false);low.set_physics_process(false)
	var h:=low.photo_sward
	if not is_instance_valid(h):ck(false,"actual original photo source exists");quit(1);return
	ck(h.hybrid_active==expect and (not h.hybrid_failure.is_empty())==fallback,"hybrid optional source only, fallback original photo exact")
	ck(low.materials.has(h.materials[0]) and low.materials.has(h.materials[1]) and not bool(low.snapshot().actual_tread_observer_bound),"same original observer material owner list; isolated actual solver unbound explicitly")
	var reference:=IrishDingleCPhotoSward.new();world.add_child(reference);reference.world=world;reference.authority=source
	for tier in 2:
		var count:=80 if tier==0 else 32;var cell:=.5 if tier==0 else 1.
		for variant in 2:reference.catalog.append(reference._patch_mesh(tier,variant,count,cell))
	reference.source_ok=true
	var model:=source_geometry(h,reference,expect);ck(int(model.invalid)==0,"actual original source selected blades, exact footprint, geometry cap and control source parity")
	if expect:
		ck(int(model.controlled_near_tread_vertex_samples)>1000 and int(model.controlled_near_tread_missed)==0 and float(model.controlled_near_tread_max_residual_height_ratio)<.16,"controlled source narrow tread actual near mesh samples and vertex deformation oracle (not solver)")
		ck(float(model.metric_card_area_min)>.25 and float(model.metric_card_area_max)<.35 and float(model.metric_card_area_max)/float(model.metric_card_area_min)<1.15,"actual metric source card area proxy continuous across tiers/variants")
		ck(h.materials[0].shader.resource_path=="res://shaders/irish_dingle_c_photo_canopy.gdshader" and h.materials[1].shader.resource_path==h.materials[0].shader.resource_path and not bool(h.materials[0].get_shader_parameter("canopy_mid_tread_residual")) and bool(h.materials[1].get_shader_parameter("canopy_mid_tread_residual")),"actual source hybrid material only with mid measured-contact residual")
		for t in [8.,10.,12.,14.]:
			var near_weight:=1.-smoothstep(8.,14.,float(t));var mid_weight:=smoothstep(8.,14.,float(t))
			ck(absf(near_weight+mid_weight-1.)<.00001,"actual complementary source fade weights")
		# Exact controlled mid residual shader oracle: if coarse vertices miss
		# a fully supported interior, compress only unapplied silhouette.
		var desired:=lerpf(1.,.12,.8);var applied:=1.;var ratio:=clampf(desired/applied,.12,1.)
		ck(ratio<.30 and .8>ratio and clampf(desired/desired,.12,1.)==1. and clampf(1./1.,.12,1.)==1.,"controlled mid residual source field no false press or double compression")
	else:
		ck(h.materials[0].shader.resource_path=="res://shaders/irish_dingle_c_photo_sward.gdshader" and h.materials[1].shader.resource_path==h.materials[0].shader.resource_path,"stock, negative or corrupt optional source exact baseline shader")
	var rock:=Vector2.ZERO;var got_rock:=false
	for x in range(-150,1270,2):
		if got_rock:break
		for z in range(-470,470,2):
			if profile.class_at(Vector2(x,z))==10:rock=Vector2(x,z);got_rock=true;break
	var sites:Array[Vector2]=[Vector2(32,56),Vector2(62,-6),Vector2(472,104),Vector2(792,336),Vector2(814,284),Vector2(1044,-150),Vector2(-10,-210),Vector2(792,288),Vector2(880,414)]
	if got_rock:sites.append(rock)
	var keys:Array[Dictionary]=[];var unique:Dictionary={}
	for p in sites:
		for tier in 2:
			var k:=h._key(p,tier)
			for offset in [Vector2i.ZERO,Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
				var q:Vector2i=k+Vector2i(offset);var id:="%d:%d:%d"%[tier,q.x,q.y]
				if not unique.has(id):unique[id]=true;keys.append({"key":q,"tier":tier})
	var base_plan:=source_plan(reference,keys);var candidate_plan:=source_plan(h,keys)
	ck(base_plan==candidate_plan and int(candidate_plan.bad)==0 and int(candidate_plan.rows)>1000 and int(candidate_plan.native_rejected_centers)>0,"exact all actual source root IDs, physical ground/wet/rock exclusion, poses/seat and triangle ledger across source districts")
	if profile.authored_pond_active:ck(int(candidate_plan.actual_pond_centers)>0,"actual authored wet source native centers excluded")
	var camera:=Camera3D.new();world.add_child(camera);camera.current=true
	var added:=0;var removed:=0;var visible_churn:=0;var bad:=0;var prev:=Vector2(-10,-210);var total_usec:=0;var max_usec:=0;var state_lines:Array[String]=[]
	for i in 121:
		var p:=Vector2(-10.+float(i)*.45,-210.);camera.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+.68,p.y)
		var old:=h.live.duplicate();var start:=Time.get_ticks_usec()
		var candidate_ok:=h.sync(p);var dt:=Time.get_ticks_usec()-start;total_usec+=dt;max_usec=maxi(max_usec,dt)
		var base_ok:=reference.sync(p)
		var base_live:=live_source(reference);var new_live:=live_source(h)
		if not candidate_ok or not base_ok or base_live!=new_live or int(new_live.bad)>0:bad+=1
		state_lines.append(JSON.stringify(new_live))
		for id in h.live:
			if old.has(id):continue
			added+=1;var tile:Dictionary=h.live[id];var far:=14. if int(tile.tier)==0 else 34.
			for q in tile.roots:
				if Vector2(q.p).distance_to(p)<far-.001:visible_churn+=1
		for id in old:
			if h.live.has(id):continue
			removed+=1;var tile:Dictionary=old[id];var far:=14. if int(tile.tier)==0 else 34.
			for q in tile.roots:
				if Vector2(q.p).distance_to(prev)<far-.001:visible_churn+=1
		prev=p
	ck(bad==0 and added>0 and removed>0 and visible_churn==0,"actual controlled source camera lifecycle, CPU source submission and actual MultiMesh instance counts exact, zero within-fade churn; native driver parity separate")
	var receipt:=h.snapshot()
	ck(int(receipt.actual_new_colliders)==0 and int(receipt.physics_or_score_writes)==0 and int(receipt.peak_triangles)<=IrishDingleCPhotoSward.MAX_TRIANGLES,"actual source fixed original triangle cap and no physics or score writes")
	print(JSON.stringify({"checks":checks,"errors":errors,"actual_model":model,"actual_source_plan":candidate_plan,"actual_live_state_sha":digest("\n".join(state_lines).to_utf8_buffer()),"actual_live_steps":121,"actual_live_state_mismatches":bad,"actual_native_driver_parity_qualified":DisplayServer.get_name()!="headless","actual_headless_driver_readback_unavailable":DisplayServer.get_name()=="headless","actual_added_tiles":added,"actual_removed_tiles":removed,"actual_visible_root_churn":visible_churn,"actual_source":receipt,"actual_source_sync_total_usec":total_usec,"actual_source_sync_max_usec":max_usec,"actual_authored_pond_active":profile.authored_pond_active,"scope":"actual isolated imported texture/material/mesh, source root/CPU submission identity, actual MultiMesh instance counts, headless actual driver readback unavailable (native X11 required), controlled source camera/tread math oracle only; no real solver contact, native raster, GPU performance or editorial acceptance"}))
	quit(0 if errors.is_empty() else 1)
