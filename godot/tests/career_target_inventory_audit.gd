extends SceneTree
## Actual geometry and collision signatures independent of labels/materials,
## then real production terrain/target generators and geographic fields.
const Gear=preload("res://scripts/swiss/swiss_resort_target_family.gd")
const Whimsy=preload("res://scripts/whimsical_target_recipes.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:fails+=1
	print(("PASS " if ok else "FAIL ")+label)
func point_digest(points:PackedVector3Array,tr:Transform3D,scale:Vector3=Vector3.ONE)->String:
	var unique:Dictionary={}
	for raw in points:
		var p:=tr*(raw*scale)
		# 0.1mm canonical coordinates: point ordering or duplicate vertices
		# cannot masquerade as a new silhouette. No color/label in signature.
		unique["%d,%d,%d"%[roundi(p.x*10000.),roundi(p.y*10000.),roundi(p.z*10000.)]]=true
	var rows:=unique.keys();rows.sort()
	return "|".join(rows).sha256_text()
func signatures(parts:Array[Dictionary])->Dictionary:
	var visuals:Array[String]=[];var hulls:Array[String]=[]
	var valid:=not parts.is_empty();var mass:=0.0
	for part in parts:
		var points:=PackedVector3Array()
		var mesh:Mesh=part.mesh
		for i in mesh.get_surface_count():points.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		var hull:=PackedVector3Array()
		if part.shape is BoxShape3D:
			var a:=AABB(-part.shape.size*.5,part.shape.size)
			for i in 8:hull.append(a.get_endpoint(i))
		elif part.shape is ConvexPolygonShape3D:hull=part.shape.points
		valid=valid and not points.is_empty() and not hull.is_empty() and float(part.mass)>0.0 and part.material!=null
		visuals.append(point_digest(points,part.transform,part.scale))
		hulls.append(part.shape.get_class()+":"+point_digest(hull,part.transform))
		mass+=float(part.mass)
	visuals.sort();hulls.sort()
	return {"visual":"|".join(visuals).sha256_text(),"physical":"|".join(hulls).sha256_text(),"parts":parts.size(),"mass":mass,"valid":valid}
func blank_count(d:Dictionary,key:String)->void:d[key]=int(d.get(key,0))+1
func scene_counts(w:MountainWorld)->Dictionary:
	var out:Dictionary={"catalog":{},"ordinary":{},"light_cartons":0,"matched":true}
	for t in w.targets.get_children():
		if not t is DescentTarget:continue
		if t.career_light_mass>0:
			out.light_cartons+=1
			out.matched=out.matched and is_instance_valid(t.light_body)
		elif not t.prop_catalog_id.is_empty():
			blank_count(out.catalog,t.prop_catalog_id)
			var shapes:=0;var visuals:=0
			for c in t.get_children():
				if c is CollisionShape3D:shapes+=1;out.matched=out.matched and c.shape!=null
				if c is MeshInstance3D:visuals+=1
			out.matched=out.matched and shapes==visuals and shapes==t.prop_pieces.size()
		else:blank_count(out.ordinary,DescentTarget.KINDS[t.kind])
	return out
func canonical_registry(field:Node)->String:
	var rows:Array[String]=[]
	for tile in field.placements:
		for s in field.placements[tile]:rows.append(JSON.stringify([s.id,Vector2(s.position).x,Vector2(s.position).y,s.category,s.mass,s.radius]))
	rows.sort();return "\n".join(rows).sha256_text()
func run()->void:
	var visual_ids:Dictionary={};var physical_ids:Dictionary={};var per_region:Array=[]
	var whimsy_visual:Dictionary={};var whimsy_physics:Dictionary={}
	var aliases:Array=[]
	for region in 6:
		var tally:Dictionary={"catalog":RegionalTargetCatalog.ids(region).size(),"whimsical":Whimsy.ids(region).size(),"valid":true}
		for id in RegionalTargetCatalog.ids(region):
			var data:=signatures(RegionalTargetCatalog.build(id))
			tally.valid=tally.valid and data.valid and absf(data.mass-RegionalTargetCatalog.ASSEMBLED_KG[id])<.001
			if visual_ids.has(data.visual):aliases.append(["visual",id,visual_ids[data.visual]])
			if physical_ids.has(data.physical):aliases.append(["physical",id,physical_ids[data.physical]])
			visual_ids[data.visual]=id;physical_ids[data.physical]=id
		for id in Whimsy.ids(region):
			var data:=signatures(RegionalTargetCatalog.build(id))
			tally.valid=tally.valid and data.valid and absf(data.mass-Whimsy.MASS[id])<.001
			if visual_ids.has(data.visual) or whimsy_visual.has(data.visual):aliases.append(["whimsical visual",id])
			if physical_ids.has(data.physical) or whimsy_physics.has(data.physical):aliases.append(["whimsical physical",id])
			whimsy_visual[data.visual]=id;whimsy_physics[data.physical]=id
		per_region.append(tally)
	check(visual_ids.size()==102 and physical_ids.size()==102 and whimsy_visual.size()==13 and whimsy_physics.size()==13 and aliases.is_empty() and per_region.all(func(r):return r.valid),"102 catalog + 13 optional real independently distinct physical and visual recipes, not names/palette")
	print("GEOMETRY_AUDIT ",JSON.stringify({"catalog_visual":visual_ids.size(),"catalog_physical":physical_ids.size(),"optional_visual":whimsy_visual.size(),"optional_physical":whimsy_physics.size(),"aliases":aliases,"per_region":per_region}))
	var placed:Dictionary={}
	for region in [0,1,2,3]:
		var host:=Node3D.new();root.add_child(host)
		var w:=MountainWorld.new();w.enable_regional_caldera=true;host.add_child(w);w.build(region,false)
		if not w.regional_profile is IrishMappedTerrain:CareerStageTargets.build(w);CareerWildlifeSites.build(w)
		for animal in w.wildlife:animal.set_career_physical_scale()
		var data:=scene_counts(w)
		for id in data.catalog:placed[id]=true
		print("ACTUAL_CAREER_TARGET_AUDIT ",JSON.stringify({"stage":region,"profile":w.regional_profile.get_script().resource_path if w.regional_profile!=null else "compact","count":w.target_count,"catalog_distinct":data.catalog.size(),"catalog_counts":data.catalog,"ordinary":data.ordinary,"light_cartons":data.light_cartons,"matched":data.matched}))
		check(data.matched and data.catalog.size()==17,"actual regional career generator places all 17 matching mesh/hull recipe designs stage "+str(region))
		root.remove_child(host);host.queue_free();await physics_frame
	var swiss:=SwissTerrain.new();swiss.survey_detail_enabled=WorldPreviewProfile.enabled("--swiss-survey-detail");root.add_child(swiss);swiss.build()
	var landmarks:=SwissLandmarks.new();root.add_child(landmarks);landmarks.configure(swiss,false)
	var sf:=SwissTargetField.new();root.add_child(sf);sf.configure(swiss,true,landmarks)
	var categories:Dictionary={};var shape_classes:Dictionary={};var reps:Dictionary={};var registered:Dictionary={};var actual_gear:Dictionary={};var unique_ids:Dictionary={}
	for k in sf.placements:
		for spec in sf.placements[k]:
			blank_count(categories,spec.category);unique_ids[spec.id]=true
			var recipe:=str(spec.get("resort_recipe",""))
			if recipe.is_empty() and not reps.has(spec.category):reps[spec.category]=spec
			elif not recipe.is_empty():blank_count(registered,recipe)
	for category in reps:
		var body:=sf._spawn(reps[category]);var names:Array[String]=[]
		for c in body.get_children():
			if c is CollisionShape3D:names.append(c.shape.get_class())
		shape_classes[category]=names
		sf.remove_child(body);body.queue_free()
	for k in sf.placements:
		for spec in sf.placements[k]:
			var recipe:=str(spec.get("resort_recipe",""));if recipe.is_empty():continue
			var body:=sf._spawn(spec);var colliders:=0;var meshes:=0
			for child in body.get_children():
				if child is CollisionShape3D:colliders+=1
				if child is MeshInstance3D:meshes+=1
			if body.get_meta("resort_gear",false) and colliders==meshes and colliders>2 and body.get_meta("target_id")==spec.id and body.get_meta("target_category")==spec.category and absf(body.mass-float(spec.resort_mass))<.001:blank_count(actual_gear,recipe)
			sf.remove_child(body);body.queue_free()
	print("SWISS_TARGET_AUDIT ",JSON.stringify({"sites":sf.source_count,"unique_ids":unique_ids.size(),"registry_sha":canonical_registry(sf),"categories":categories,"physical_archetypes":shape_classes,"resort_registered":registered,"resort_actual_bodies":actual_gear,"opt_in":Gear.allowed()}))
	check(sf.source_count==unique_ids.size() and shape_classes.get("rock")==["SphereShape3D"] and shape_classes.get("ski_crate")==["BoxShape3D"] and shape_classes.get("chalet_crate")==["BoxShape3D"] and shape_classes.get("resort_barrel")==["BoxShape3D"],"actual baseline Swiss category names are only two physical geometric archetypes")
	if Gear.allowed():check(registered.size()==4 and registered==actual_gear and sf.resort_gear_sites.size()<=64,"all assigned Swiss family assemblies physically instantiate with exact masses, matched hulls and retained IDs")
	else:check(registered.is_empty() and actual_gear.is_empty() and sf.resort_gear_sites.is_empty(),"explicit/default negative leaves all actual generic Swiss placements unchanged")
	root.remove_child(sf);sf.queue_free();root.remove_child(landmarks);landmarks.queue_free();root.remove_child(swiss);swiss.queue_free();await physics_frame
	var everest:=EverestTerrain.new();root.add_child(everest)
	var ef:=EverestTargetField.new();root.add_child(ef);ef.configure(everest,true)
	var ecounts:Dictionary={};var ecats:Dictionary={};var actual:Dictionary={}
	for k in ef.placements:
		for spec in ef.placements[k]:
			blank_count(ecats,spec.category)
			var recipe:=str(spec.get("recipe",""));if recipe.is_empty():continue
			blank_count(ecounts,recipe)
			if actual.has(recipe):continue
			var body:=ef._spawn(spec);var colliders:=0;var meshes:=0
			for child in body.get_children():
				if child is CollisionShape3D:colliders+=1
				if child is MeshInstance3D:meshes+=1
			actual[recipe]=colliders==meshes and colliders>2 and body.get_meta("target_recipe")==recipe and absf(body.mass-RegionalTargetCatalog.ASSEMBLED_KG[recipe])<.001
			if actual[recipe]:placed[recipe]=true
			ef.remove_child(body);body.queue_free()
	print("EVEREST_TARGET_AUDIT ",JSON.stringify({"sites":ef.source_count,"categories":ecats,"registered_recipe_counts":ecounts,"actual_compound_types":actual.size(),"matched":actual.values().all(func(b):return b)}))
	check(actual.size()==17 and actual.values().all(func(v):return v),"actual Everest clean equipment has all17 physically instantiated catalog recipes")
	print("DEFAULT_CATALOG_COVERAGE ",placed.size()," of 102 (Swiss optional separately, noncatalog targets not counted)")
	check(placed.size()==85,"actual default catalog coverage is 85 distinct equipment recipes, not the full102 in geographic career")
	root.remove_child(ef);ef.queue_free();root.remove_child(everest);everest.queue_free();await physics_frame
	print("TARGET_INVENTORY_AUDIT ",checks-fails,"/",checks," failures=",fails)
	quit(0 if fails==0 else 1)
