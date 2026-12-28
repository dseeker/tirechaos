extends SceneTree
## Actual production registered DEM sampler/landmarks and source geometry, no
## full geographic render scene/player motion. Actual compound resource spawn.
const Catalog=preload("res://scripts/swiss/swiss_full_resort_catalog.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func registry_hash(field:Node)->String:
	var rows:Array[String]=[]
	for tile in field.placements:
		for s in field.placements[tile]:rows.append(JSON.stringify([s.id,Vector2(s.position).x,Vector2(s.position).y,s.category,s.mass,s.radius]))
	rows.sort();return "\n".join(rows).sha256_text()
func shape_points(shape:Shape3D)->PackedVector3Array:
	if shape is BoxShape3D:
		var points:=PackedVector3Array();var b:=AABB(-shape.size*.5,shape.size)
		for i in 8:points.append(b.get_endpoint(i))
		return points
	return shape.points if shape is ConvexPolygonShape3D else PackedVector3Array()
func run()->void:
	var geometry:Dictionary={};var geometry_rows:Array[String]=[]
	for recipe in Catalog.recipes():
		var src:=Catalog.source(recipe);check(not src.is_empty(),"actual existing catalog geometry "+recipe)
		if src.is_empty():quit(1);return
		var valid:=true;var mass:=0.;var points:Array[String]=[];var max_point_error:=0.;var max_bounds_error:=0.;var margins:Array[float]=[]
		for part in src.parts:
			mass+=float(part.mass)
			var visual_points:Dictionary={};var visual_box:=AABB()
			for q:Vector3 in part.mesh.get_faces():
				var v:Vector3=q*Vector3(part.scale)
				if visual_points.is_empty():visual_box=AABB(v,Vector3.ZERO)
				visual_box=visual_box.expand(v);visual_points[v]=true
			var hull:=shape_points(part.shape);var offset:Vector3=(part.transform.affine_inverse()*part.shape_transform).origin;var hull_box:=AABB(hull[0]+offset,Vector3.ZERO)
			for shape_point in hull:
				var q:Vector3=shape_point+offset
				hull_box=hull_box.expand(q)
				var nearest:=0.
				if not visual_points.has(q):
					nearest=INF
					for v:Vector3 in visual_points:nearest=minf(nearest,q.distance_to(v))
				max_point_error=maxf(max_point_error,nearest);valid=valid and nearest<.00001
				points.append(str((part.transform*q).snapped(Vector3.ONE*.0001)))
			max_bounds_error=maxf(max_bounds_error,maxf(hull_box.position.distance_to(visual_box.position),hull_box.end.distance_to(visual_box.end)))
			var expected_margin:float=BoxShape3D.new().margin if Catalog.stock_radius(recipe) else Catalog.MARGIN
			margins.append(part.shape.margin)
			valid=valid and hull.size()>=4 and max_bounds_error<.00001 and absf(part.shape.margin-expected_margin)<.000001 and part.material!=null
		points.sort();var signature:="\n".join(points).sha256_text()
		check(valid and absf(mass-float(RegionalTargetCatalog.ASSEMBLED_KG[recipe]))<.001 and src.com.is_finite(),"all physical child hull points/visual bounds match and finite declared mass "+recipe)
		geometry[recipe]={"components":src.parts.size(),"mass":mass,"bounds":vec(src.bounds.size),"com":vec(src.com),"geometry_sha":signature,"max_corner_error_m":max_point_error,"max_bounds_error_m":max_bounds_error,"shape_margin_caps_m":margins}
		geometry_rows.append(signature)
	check(geometry_rows.duplicate().size()==17 and geometry_rows.all(func(q):return geometry_rows.count(q)==1),"17 source-matched distinct actual compound geometries")
	var world:=SwissTerrain.new();root.add_child(world)
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var landmarks:=SwissLandmarks.new();root.add_child(landmarks);landmarks.configure(world,false)
	var start:=Time.get_ticks_msec()
	var field:=SwissTargetField.new();root.add_child(field);field.configure(world,true,landmarks)
	var ms:=Time.get_ticks_msec()-start
	var registry:=registry_hash(field);var selected:Dictionary={};var counts:Dictionary={};var actual:Dictionary={};var spaced:=true;var fallback:=0;var fallback_valid:=true;var fallback_ids:Array[String]=[];var selection_rows:Array[String]=[];var selected_info:Array[Dictionary]=[]
	for info in field.resort_catalog_sites:
		var id:String=info.id;var p:Vector2=info.position
		spaced=spaced and not selected.has(id)
		for q:Vector2 in selected.values():spaced=spaced and p.distance_to(q)>=160.
		selected[id]=p;counts[info.recipe]=int(counts.get(info.recipe,0))+1;selection_rows.append(str(info.id,"/",info.recipe,"/",p));selected_info.append(info)
	for list in field.placements.values():
		for s in list:
			var recipe:=str(s.get("full_resort_recipe",""))
			if recipe.is_empty():continue
			var body:=field._spawn(s);var cols:=0;var meshes:=0
			for c in body.get_children():
				if c is CollisionShape3D:cols+=1
				elif c is MeshInstance3D:meshes+=1
			if body.get_meta("full_resort_gear",false) and cols==meshes and cols==geometry[recipe].components and body.get_meta("target_id")==s.id and body.get_meta("target_category")==s.category and body.get_meta("base_points")==440 and absf(body.mass-float(geometry[recipe].mass))<.001 and body.center_of_mass.distance_to(Catalog.source(recipe).com)<.00001 and body.freeze and body.collision_layer==2 and body.collision_mask==5 and body.continuous_cd:
				actual[recipe]=int(actual.get(recipe,0))+1
			else:
				fallback+=1;fallback_ids.append(s.id)
				var pos:Vector2=s.position;var r:float=s.radius
				var old_position:=Vector3(pos.x,world.height(pos.x,pos.y)+r/maxf(world.normal_at(pos.x,pos.y).y,.67)+.06,pos.y)
				var old_shape:=Vector3(r*1.6,r*1.25,r*1.4)
				var child:Node=body.get_child(0) if body.get_child_count()>0 else null
				fallback_valid=fallback_valid and cols==1 and meshes==1 and child is CollisionShape3D and child.shape is BoxShape3D and child.shape.size==old_shape and body.position==old_position and absf(body.mass-float(s.mass))<.001 and body.get_meta("target_id")==s.id and body.get_meta("target_category")==s.category and body.get_meta("base_points")==440 and body.freeze and body.collision_layer==2 and body.collision_mask==5 and body.continuous_cd
			body.free()
	selection_rows.sort()
	check(field.source_count==8976 and registry=="8ff8bb8248c07775fc4715d1d234cb557cccef7aa1c75105d6f56b399abc74e8","actual original compact 10m DEM registry unchanged across flags")
	check(spaced,"all actual existing registered seats unique/disjoint and 160m apart")
	if Catalog.allowed():
		var expected:=counts.duplicate()
		if Catalog.qualified_requested():
			for recipe in counts:
				if not Catalog.qualified_eligible(recipe):expected.erase(recipe)
		check(counts.size()==17 and actual==expected and field.resort_catalog_sites.size()==68 and counts.values().all(func(n):return n==4) and fallback==68-expected.size()*4 and fallback_valid,"same17 source selections, only approved actual compounds and exact stock fallback identities/shape/seat/mass/score")
	else:check(counts.is_empty() and actual.is_empty() and fallback==0,"default/explicit negative leaves original registry and generic target roster")
	print("FULL_SWISS_CATALOG_INVENTORY ",JSON.stringify({"active":Catalog.allowed(),"registry_count":field.source_count,"registry_sha":registry,"selected_counts":counts,"actual_counts":actual,"fallback":fallback,"fallback_valid":fallback_valid,"fallback_ids":fallback_ids,"qualified_requested":Catalog.qualified_requested(),"spaced":spaced,"selected_sha":("\n".join(selection_rows)).sha256_text(),"geometry":geometry,"selection":selected_info,"configure_ms":ms}))
	field.queue_free();world.queue_free();landmarks.queue_free();await process_frame
	print("SWISS FULL CATALOG INVENTORY ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
