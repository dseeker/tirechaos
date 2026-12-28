extends SceneTree
## Lightweight actual production sampler and compound-resource inventory:
## actual source DEM height/ponds/landmarks and registered target generator,
## but no full terrain mesh, renderer, game scene or player collision.
const Art=preload("res://scripts/swiss/swiss_light_resort_art.gd")
const Gear=preload("res://scripts/swiss/swiss_light_resort_family.gd")
const Prior=preload("res://scripts/swiss/swiss_resort_target_family.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func registry_hash(field:Node)->String:
	var rows:Array[String]=[]
	for tile in field.placements:
		for s in field.placements[tile]:rows.append(JSON.stringify([s.id,Vector2(s.position).x,Vector2(s.position).y,s.category,s.mass,s.radius]))
	rows.sort();return "\n".join(rows).sha256_text()
func signature(parts:Array[Dictionary])->String:
	var rows:Array[String]=[]
	for p in parts:
		var vertices:PackedVector3Array=[]
		if p.shape is ConvexPolygonShape3D:vertices=p.shape.points
		elif p.shape is BoxShape3D:
			for i in 8:vertices.append(AABB(-p.shape.size*.5,p.shape.size).get_endpoint(i))
		var v:Array[String]=[]
		for q in vertices:v.append(str((p.transform*q).snapped(Vector3.ONE*.0001)))
		v.sort();rows.append("|".join(v))
	rows.sort();return "\n".join(rows).sha256_text()
func run()->void:
	var art_signatures:Dictionary={}
	for id in Art.IDS:
		var parts:=Art.build(id);var mass:=0.;var valid:=true;var pts:=PackedVector3Array();var tri:=0
		for p in parts:
			mass+=float(p.mass);valid=valid and p.mass>0. and p.mesh!=null and p.shape!=null and p.material!=null
			var mesh_points:Dictionary={}
			var physical_visual_bounds:=AABB()
			for i in p.mesh.get_surface_count():
				for q:Vector3 in p.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var v:Vector3=q*Vector3(p.scale)
					if mesh_points.is_empty():physical_visual_bounds=AABB(v,Vector3.ZERO)
					mesh_points[v]=true;physical_visual_bounds=physical_visual_bounds.expand(v)
			if p.shape is ConvexPolygonShape3D:
				valid=valid and p.shape.points.size()>=4 and p.shape.margin<=.00101
				var bounds:=AABB(p.shape.points[0],Vector3.ZERO)
				for q in p.shape.points:bounds=bounds.expand(q);valid=valid and mesh_points.has(q)
				valid=valid and bounds.position.distance_to(physical_visual_bounds.position)<.00001 and bounds.end.distance_to(physical_visual_bounds.end)<.00001
			elif p.shape is BoxShape3D:valid=valid and p.shape.margin<=.00101 and Vector3(p.shape.size).distance_to(physical_visual_bounds.size)<.00001
			else:valid=false
		pts=WhimsicalTargetSites.vertices(parts)
		valid=valid and not pts.is_empty() and absf(mass-float(Art.KG[id]))<.001
		var b:=AABB(pts[0],Vector3.ZERO)
		for p in pts:b=b.expand(p)
		check(valid and parts.size()>6,"actual matching bounded component physical hulls, visual meshes and mass for "+id)
		print("LIGHT_GEAR_ART ",JSON.stringify({"id":id,"parts":parts.size(),"mass":mass,"bounds":str(b.size),"geometry_sha":signature(parts),"legacy_geometry_sha":signature(RegionalTargetCatalog.build(id))}))
		check(signature(parts)!=signature(RegionalTargetCatalog.build(id)),"actual adult-scale new geometry differs from original primitive catalog "+id)
		art_signatures[id]=signature(parts)
	var unique:Dictionary={}
	for value in art_signatures.values():unique[value]=true
	check(unique.size()==4,"four actual distinct designs")
	var world:=SwissTerrain.new();root.add_child(world)
	# Exact authored pond initialization from production build, but no
	# coarse/fine render meshes, survey renderer, or physical player scene.
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		world.ponds.append({"center":p,"radius":22.0 if i==3 else 24.0,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var landmarks:=SwissLandmarks.new();root.add_child(landmarks);landmarks.configure(world,false)
	var field:=SwissTargetField.new();root.add_child(field);field.configure(world,true,landmarks)
	var registry:=registry_hash(field)
	var prior_by_id:Dictionary={};var selected_by_id:Dictionary={};var counts:Dictionary={};var actual:Dictionary={};var spaced:=true;var fallback:=0
	for info in field.resort_gear_sites:prior_by_id[info.id]=info.position
	for info in field.light_gear_sites:
		var id:String=info.id;var p:Vector2=info.position
		spaced=spaced and not prior_by_id.has(id) and not selected_by_id.has(id)
		for q:Vector2 in prior_by_id.values():spaced=spaced and p.distance_to(q)>=160.
		for q:Vector2 in selected_by_id.values():spaced=spaced and p.distance_to(q)>=160.
		selected_by_id[id]=p;counts[info.recipe]=int(counts.get(info.recipe,0))+1
	for tile in field.placements:
		for spec in field.placements[tile]:
			if str(spec.get("light_resort_recipe","")).is_empty():continue
			var body:=field._spawn(spec);var colliders:=0;var meshes:=0
			var weighted:=Vector3.ZERO;var assembly:=0.
			for part in Art.build(spec.light_resort_recipe):weighted+=Vector3(part.component_center)*float(part.mass);assembly+=float(part.mass)
			var com:=weighted/assembly
			for c in body.get_children():
				if c is CollisionShape3D:colliders+=1
				elif c is MeshInstance3D:meshes+=1
			if body.get_meta("light_resort_gear",false) and colliders==meshes and colliders>6 and body.get_meta("target_id")==spec.id and body.get_meta("target_category")==spec.category and absf(body.mass-float(spec.light_resort_mass))<.001 and body.center_of_mass.distance_to(com)<.00001:
				var id:String=spec.light_resort_recipe;actual[id]=int(actual.get(id,0))+1
			else:fallback+=1
			field.remove_child(body);body.queue_free()
	var prev_rows:Array[String]=[]
	for id in prior_by_id:prev_rows.append(str(id,"/",prior_by_id[id]))
	prev_rows.sort();var prior_sha:="\n".join(prev_rows).sha256_text()
	var new_rows:Array[String]=[]
	for id in selected_by_id:new_rows.append(str(id,"/",selected_by_id[id]))
	new_rows.sort();var new_sha:="\n".join(new_rows).sha256_text()
	print("LIGHT_SWISS_REGISTRY ",JSON.stringify({"count":field.source_count,"sha":registry,"prior_count":prior_by_id.size(),"prior_sha":prior_sha,"light_sha":new_sha,"new_counts":counts,"actual_counts":actual,"fallback":fallback,"spaced":spaced,"active":Gear.allowed(),"prior_active":Prior.allowed()}))
	check(field.source_count==8976 and registry=="8ff8bb8248c07775fc4715d1d234cb557cccef7aa1c75105d6f56b399abc74e8","exact actual DEM-only source registry unchanged across flags")
	check(spaced,"new actual seats unique/disjoint and 160m apart from previous family")
	if Gear.allowed():check(counts.size()==4 and actual==counts and field.light_gear_sites.size()==32 and counts.values().all(func(n):return n==8),"four sparse existing seat designs each eight actual compound bodies with exact mass, bounded COM and ID")
	else:check(counts.is_empty() and actual.is_empty() and fallback==0,"default/explicit negative leaves original registry and generic/matching previous field")
	if Prior.allowed():check(field.resort_gear_sites.size()==64 and prior_sha=="f86e52df9a33bc5ba4a48c3e436119e806b42e52af8b455f7b30a23dd002c72a","previous four-family exact 64 registered seat identities retained")
	else:check(field.resort_gear_sites.is_empty(),"previous independent flag remains off")
	print("SWISS_LIGHT_RESOURCE_INVENTORY ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
