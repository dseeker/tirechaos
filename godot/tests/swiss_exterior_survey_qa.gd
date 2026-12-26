extends SceneTree
var checks:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.release_m=SwissTerrain.TRUE_SUMMIT_M;w.build()
	var p:=w.summit_position();await physics_frame;await physics_frame
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*10.,p-Vector3.UP*10.,1)
	var before:=root.world_3d.direct_space_state.intersect_ray(ray)
	var old:=SwissScenic.new();root.add_child(old);old.configure(w,true)
	var exterior:=SwissScenic.new();root.add_child(exterior);exterior.configure(w,true,true)
	var patch:=exterior.exterior_patch
	check(is_instance_valid(patch) and patch.data_ready and is_instance_valid(patch.mesh_instance),"official source grid and actual exterior render mesh load")
	if not is_instance_valid(patch) or not patch.data_ready:quit(1);return
	var mesh_arrays:=patch.mesh_instance.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=mesh_arrays[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=mesh_arrays[Mesh.ARRAY_INDEX]
	check(vertices.size()==529*401 and indices.size()/3==528*400*2 and patch.triangle_count==422400,"actual complete national 10m patch mesh topology exactly matches source posts")
	check(patch.core_posts==465*337 and patch.core_posts+patch.apron_posts==vertices.size(),"exact core and bounded 320m apron counts")
	var core_bad:=0;var seam_bad:=0;var seam_n:=0;var max_seam:=0.0;var max_delta:=0.0
	for z in SwissExteriorSurveyPatch.HEIGHT:
		for x in SwissExteriorSurveyPatch.WIDTH:
			var idx:=z*SwissExteriorSurveyPatch.WIDTH+x;var v:=vertices[idx];var q:=Vector2(v.x,v.z)
			if patch.in_core(q):
				var delta:=absf(v.y-patch.source_heights[idx]);max_delta=maxf(max_delta,delta)
				if delta>.0001:core_bad+=1
			if x==0 or z==0 or x==SwissExteriorSurveyPatch.WIDTH-1 or z==SwissExteriorSurveyPatch.HEIGHT-1:
				seam_n+=1;var delta:=absf(v.y-old.legacy_rendered_ground(q));max_seam=maxf(max_seam,delta)
				if delta>.0002:seam_bad+=1
	check(core_bad==0 and max_delta<=.0001,"all actual core render vertices preserve original sampled survey height exactly")
	check(seam_bad==0 and seam_n==1856,"all 1856 actual perimeter source-mesh posts exactly seat on existing coarse ring triangle planes")
	check(exterior.exterior_replaced_cells==825 and exterior.exterior_transition_cells==116 and exterior.triangle_count==old.triangle_count+90,"only 825 wholly exterior old cells replaced;116 adjacent original triangles subdivided on same plane")
	var shared_bad:=0
	for v in exterior.exterior_seam_vertices:
		var q:=Vector2(v.x,v.z);var delta:=absf(v.y-patch.height_at(q));max_seam=maxf(max_seam,delta)
		if delta>.0002:shared_bad+=1
	check(shared_bad==0 and exterior.exterior_seam_vertices.size()==116*17,"all actual shared ring subdivisions coincide with exterior patch edges")
	# Verify actual triangle surface queries on non-grid coordinates, independent
	# barycentric reconstruction from final submitted Mesh arrays.
	var exact:=0;var total:=0
	for z in range(0,400,17):
		for x in range(0,528,23):
			var i:=z*529+x;var u:=.37;var v:=.41
			var a:=vertices[i];var b:=vertices[i+1];var c:=vertices[i+529]
			var pos:=a+(b-a)*u+(c-a)*v;var h:=patch.height_at(Vector2(pos.x,pos.z))
			total+=1;exact+=int(absf(pos.y-h)<.001)
			u=.68;v=.72;var d:=vertices[i+530];pos=d+(c-d)*(1.-u)+(b-d)*(1.-v)
			total+=1;exact+=int(absf(pos.y-patch.height_at(Vector2(pos.x,pos.z)))<.001)
	check(exact==total,"actual rendered triangle interpolation matches exterior height queries across core and apron")
	var sky:=SwissSurveyedSkyline.new();root.add_child(sky);sky.configure(exterior,true)
	var shifted:=0;var source_bad:=0;var floor_n:=0;var roof_n:=0;var all_core:=true
	var min_embed:=INF;var max_embed:=0.0;var min_roof:=INF
	for bld in sky.geometry_records:
		if absf(bld.offset)>.000001:shifted+=1
		var lowest:=INF
		for v in bld.floor:
			floor_n+=1;var q:=Vector2(v.x,v.z)
			if not patch.in_core(q):all_core=false
			var embed:float=patch.original_survey_at(q)-v.y
			lowest=minf(lowest,embed);min_embed=minf(min_embed,embed);max_embed=maxf(max_embed,embed)
			if embed<2.-.003:source_bad+=1
		if absf(lowest-3.)>1.003:source_bad+=1
		for v in bld.roof:
			roof_n+=1;var q:=Vector2(v.x,v.z)
			if not patch.in_core(q):all_core=false
			var clearance:float=v.y-patch.original_survey_at(q)
			min_roof=minf(min_roof,clearance)
			if clearance<.247:source_bad+=1
	check(sky.exact_national_seating and sky.seated_count>162 and sky.source_count==621 and sky.source_count==sky.seated_count+sky.rejected_count,"more real surveyed buildings match original national datum without moving their source geometry")
	check(shifted==0 and sky.max_seat_offset_m==0.0 and source_bad==0 and all_core and floor_n>500 and roof_n>500,"every accepted surveyed building retained EXACT LV95/LN02, documented 3m underground foundation min 2-4m and all original roof points above terrain")
	print("ACTUAL SOURCE FOUNDATION CHECK ",floor_n," floor/ ",roof_n," roof samples; global min embed ",min_embed," deepest ",max_embed," minimum roof clearance ",min_roof)
	check(exterior.find_children("*","CollisionObject3D",true,false).is_empty() and sky.find_children("*","CollisionObject3D",true,false).is_empty(),"exterior ground and real skyline add no collision objects")
	await physics_frame;await physics_frame
	var after:=root.world_3d.direct_space_state.intersect_ray(ray)
	check(not before.is_empty() and not after.is_empty() and before.collider==after.collider and before.position.distance_to(after.position)<.001,"actual unchanged Jolt ray contact on original playable release terrain")
	var old_sky:=SwissSurveyedSkyline.new();old_sky.configure(old,false)
	for index in [3,4]:
		var site:Dictionary=SwissTerrain.VALLEYS[index]
		var q:Vector2=w.local_from_lv95(site.lv95)
		var eye:=Vector3(q.x,w.height(q.x,q.y)+18.,q.y)
		var old_visible:=_roof_visibility(w,old,old_sky,eye)
		var new_visible:=_roof_visibility(w,exterior,sky,eye)
		print("EXACT EXISTING VISTA ",site.name," old coarse roof points=",old_visible," national source roof points=",new_visible)
		check(new_visible>old_visible and new_visible>100,"actual additional original source roof visibility from existing "+site.name+" vantage")
	old_sky.free()
	print("EXTERIOR SOURCE QA ",checks," checks, ",failed," failures; actual mesh interpolation ",exact,"/",total,", seam posts ",seam_n," shared ",exterior.exterior_seam_vertices.size()," max seam m ",max_seam," exact core max ",max_delta," accepted floors ",floor_n," old ring tri ",old.triangle_count," new ",exterior.triangle_count);quit(failed)

func _roof_visibility(world:SwissTerrain,ring:SwissScenic,sky:SwissSurveyedSkyline,eye:Vector3)->int:
	var count:=0
	for r in sky.geometry_records:
		var top:Vector3=r.roof[0]
		for v:Vector3 in r.roof:
			if v.y>top.y:top=v
		top.y+=float(r.offset)
		var clear:=true
		var steps:=ceili(Vector2(top.x-eye.x,top.z-eye.z).length()/20.)
		for i in range(1,steps):
			var p:=eye.lerp(top,float(i)/float(steps));var q:=Vector2(p.x,p.z)
			var h:float=world.height(q.x,q.y) if q.x>=SwissScenic.MIN_WORLD.x and q.x<=SwissScenic.MAX_WORLD.x and q.y>=SwissScenic.MIN_WORLD.y and q.y<=SwissScenic.MAX_WORLD.y else ring.exterior_rendered_ground(q)
			if p.y<h+.4:clear=false;break
		if clear:count+=1
	return count
