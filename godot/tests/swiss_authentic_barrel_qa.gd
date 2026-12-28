extends SceneTree
# Resource-only: actual source model/hull and 10m / source2m Swiss height
# sampling, production registration/spawn, no terrain meshes or player.
const Barrel=preload("res://scripts/swiss/swiss_authentic_barrel.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func run()->void:
	var src:=Barrel.source()
	check(not src.is_empty() and src.hull.size()==156 and src.faces.size()==924 and src.mesh.get_faces().size()==4419,"actual licensed single 1473-triangle mesh and exact source convex topology")
	if src.is_empty():quit(1);return
	var faces:PackedVector3Array=src.mesh.get_faces()
	var center:Vector3=src.center;var mesh:Mesh=src.mesh
	var mismatch:=0.0
	for i in 96:
		var y:=1.0-2.0*(float(i)+.5)/96.0
		var d:=Vector3(sqrt(1-y*y)*cos(i*2.399963),y,sqrt(1-y*y)*sin(i*2.399963))
		var source_max:=-INF;var hull_max:=-INF
		for q in faces:source_max=maxf(source_max,(q-center).dot(d))
		for q:Vector3 in src.hull:hull_max=maxf(hull_max,q.dot(d))
		mismatch=maxf(mismatch,absf(source_max-hull_max))
	check(mismatch<=.00001,"96 source/hull support directions agree within 10 micrometers")
	var area:=0.;var weighted:=Vector3.ZERO
	for i in range(0,faces.size(),3):
		var a:=faces[i];var b:=faces[i+1];var c:=faces[i+2]
		var w:float=(b-a).cross(c-a).length()*.5
		area+=w;weighted+=(a+b+c)*(w/3.0)
	check(absf(area-float(src.source_area))<.00001 and (weighted/area).distance_to(center)<.00001 and mesh.get_aabb().has_point(center),"actual area-weighted thin shell center lies in source volume")
	var material:StandardMaterial3D=mesh.surface_get_material(0)
	check(material.albedo_texture!=null and material.normal_texture!=null and material.metallic_texture!=null and material.roughness_texture!=null,"existing imported licensed PBR source maps intact")
	print("BARREL_SOURCE ",JSON.stringify({"hull_count":src.hull.size(),"triangles":faces.size()/3,"source_bounds":str(mesh.get_aabb()),"center":str(center),"area":area,"support_error_m":mismatch}))
	var w:=SwissTerrain.new();root.add_child(w)
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		w.ponds.append({"center":p,"radius":22.0 if i==3 else 24.0,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var field:=SwissTargetField.new();root.add_child(field);field.configure(w,true)
	var records:Array[String]=[];var barrel_specs:Array[Dictionary]=[];var crate:Dictionary={}
	for k in field.placements:
		for spec:Dictionary in field.placements[k]:
			records.append(JSON.stringify([spec.id,Vector2(spec.position).x,Vector2(spec.position).y,spec.category,spec.mass,spec.radius]))
			if spec.category=="resort_barrel":barrel_specs.append(spec)
			elif spec.category in ["ski_crate","chalet_crate"] and crate.is_empty():crate=spec
	records.sort();var hash:="\n".join(records).sha256_text()
	check(records.size()==field.source_count and field.source_count==8976 and barrel_specs.size()==2263 and hash=="8ff8bb8248c07775fc4715d1d234cb557cccef7aa1c75105d6f56b399abc74e8","exact actual DEM-only source registration unchanged: 8976 entries, 2263 barrel categories")
	check(Barrel.plan(crate,w).is_empty() and Barrel.plan({"category":"resort_barrel","radius":0.0,"position":Vector2.ZERO},w).is_empty() and Barrel.plan({"id":"outside","category":"resort_barrel","radius":.5,"position":Vector2(1e6,1e6)},w).is_empty(),"invalid, outside or non-barrel specs reject without changing legacy fallback")
	barrel_specs.sort_custom(func(a,b):return float(a.radius)<float(b.radius))
	var selected:Array[Dictionary]=[]
	for i in 20:selected.append(barrel_specs[roundi(float(i)*(barrel_specs.size()-1)/19.)])
	var baseline:=field._spawn(crate);check(not baseline.get_meta("authentic_swiss_barrel",false) and baseline.get_child(0).shape is BoxShape3D and baseline.mass==crate.mass,"unrelated crate path remains original");baseline.free()
	var accepted:=0;var rejected:=0;var max_clearance:=0.;var min_clearance:=INF;var max_overbound:=0.;var max_ratio:=0.;var placement_rows:Array[String]=[]
	for spec in selected:
		var at:=Barrel.plan(spec,w);var body:=field._spawn(spec)
		var changed:bool=body.get_meta("authentic_swiss_barrel",false)
		check(body.get_meta("target_id")==spec.id and body.get_meta("target_category")==spec.category and body.get_meta("base_points")==440 and absf(body.mass-float(spec.mass))<.00001 and body.freeze and body.collision_layer==2 and body.collision_mask==5 and body.continuous_cd,"registered identity, score, mass, frozen streaming lifecycle and CCD "+str(spec.id))
		if Barrel.allowed() and not at.is_empty():
			accepted+=1
			var sh:CollisionShape3D=body.get_node_or_null("BarrelSourceHull")
			var mi:MeshInstance3D=body.get_node_or_null("BarrelSourceMesh")
			var ok:=changed and sh!=null and mi!=null
			if not ok:check(false,"missing source assembly");body.free();continue
			check(sh.shape is ConvexPolygonShape3D and sh.shape.points.size()==src.hull.size() and sh.get_meta(Barrel.CONTACT_META)=="metal" and mi.mesh==src.mesh and body.center_of_mass_mode==RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM and body.center_of_mass==Vector3.ZERO,"actual matching convex collider, source mesh, explicit metal role and centered shell COM "+str(spec.id))
			var renderer_center:Vector3=mi.transform*center
			check(renderer_center.length()<.00001 and sh.shape.margin<=.00101,"visual/collision shell COM origin and small margin "+str(spec.id))
			var bounds:=AABB(body.basis*sh.shape.points[0],Vector3.ZERO);var local_clearance:=INF
			for q:Vector3 in sh.shape.points:
				var v:=body.transform*q
				bounds=bounds.expand(body.basis*q);local_clearance=minf(local_clearance,v.y-w.height(v.x,v.z))
			# Check actual triangle vertices and sampled face interiors in
			# addition to conservative convex plane support.
			for i in range(0,faces.size(),3):
				var aa:=faces[i];var bb:=faces[i+1];var cc:=faces[i+2]
				for q in [aa,bb,cc,(aa+bb+cc)/3.0,(aa+bb)/2.0,(bb+cc)/2.0,(cc+aa)/2.0]:
					var v:Vector3=body.transform*(mi.transform*q)
					local_clearance=minf(local_clearance,v.y-w.height(v.x,v.z))
			var x_ratio:float=(maxf(absf(bounds.position.x),absf(bounds.end.x))+Barrel.MARGIN)/(.8*float(spec.radius))
			var z_ratio:float=(maxf(absf(bounds.position.z),absf(bounds.end.z))+Barrel.MARGIN)/(.7*float(spec.radius))
			var y_ratio:float=(bounds.size.y+2.*Barrel.MARGIN)/(1.25*float(spec.radius))
			max_ratio=maxf(max_ratio,maxf(x_ratio,maxf(y_ratio,z_ratio)))
			var bound:float=body.get_meta("barrel_seat_between_vertices_m")
			var support:Vector3=body.position+Vector3(at.support)
			var support_clearance:=support.y-w.height(support.x,support.z)
			max_overbound=maxf(max_overbound,bound);max_clearance=maxf(max_clearance,local_clearance);min_clearance=minf(min_clearance,local_clearance)
			check(local_clearance>=.0038 and local_clearance<=.030 and maxf(x_ratio,maxf(y_ratio,z_ratio))<=1.00001 and absf(support_clearance-Barrel.CLEARANCE)<.001,"conservative terrain seat and no enlarged obstacle "+str(spec.id))
		else:
			rejected+=1
			var shape:CollisionShape3D=body.get_child(0)
			check(not changed and shape.shape is BoxShape3D and shape.shape.size==Vector3(spec.radius*1.6,spec.radius*1.25,spec.radius*1.4) and body.center_of_mass_mode==RigidBody3D.CENTER_OF_MASS_MODE_AUTO,"exact legacy fallback/negative "+str(spec.id))
		placement_rows.append(JSON.stringify([spec.id,str(body.transform),str(body.get_child(0).shape.get_class()),body.mass,body.get_meta("base_points")]))
		body.free()
	check(accepted>=16 if Barrel.allowed() else accepted==0 and rejected==20,"bounded authentic source conversion only under positive flag")
	print("BARREL_REGISTRY ",JSON.stringify({"count":field.source_count,"barrels":barrel_specs.size(),"registry_sha":hash,"active":Barrel.allowed(),"accepted":accepted,"fallback":rejected,"minimum_clearance_m":min_clearance if accepted>0 else 0.,"max_clearance_m":max_clearance,"max_between_vertices_m":max_overbound,"max_legacy_extent_ratio":max_ratio,"placement_sha":"\n".join(placement_rows).sha256_text()}))
	# Actual source2m survey resource; activate one micro data window without
	# creating physical meshes or loading full rendered terrain.
	var tested:=false
	w.survey_detail=SwissSurveyDetail.new()
	for spec in barrel_specs:
		var p:Vector2=spec.position;var key:=w.survey_detail.micro_at(p)
		if not w.survey_detail._has_source(key):continue
		if not w.survey_detail._load(w.survey_detail.chunk_at(key)):continue
		w.survey_detail.active[key]=true
		var at:=Barrel.plan(spec,w)
		if not at.is_empty():
			var clearance:=INF
			for q:Vector3 in at.points:
				var v:Vector3=at.transform*q;clearance=minf(clearance,v.y-w.height(v.x,v.z))
			var actual_body:=field._spawn(spec)
			tested=clearance>=.0038 and clearance<=.030 and bool(actual_body.get_meta("authentic_swiss_barrel",false))==Barrel.allowed() and actual_body.get_meta("target_id")==spec.id
			actual_body.free()
			print("BARREL_SURVEY ",JSON.stringify({"id":spec.id,"micro":str(key),"actual_height_difference":w.height(p.x,p.y)-w._base_height(p.x,p.y),"clearance_m":clearance,"seat_between_vertices_m":float(at.seat_upper)-float(at.seat_lower)}))
			break
		w.survey_detail.active.clear()
	check(tested,"actual 2m source detail height query supports bounded barrel seat without render or mesh build")
	print("SWISS AUTHENTIC BARREL QA ",checks," assertions, ",bad," failures")
	quit(1 if bad>0 else 0)
