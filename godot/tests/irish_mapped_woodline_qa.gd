extends SceneTree
const Art=preload("res://scripts/irish_mapped_woodline_art.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1;print("PASS ",label)
	else:failed+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("_run")
func _run()->void:
	check(Art.allowed(false,PackedStringArray([Art.FLAG])) and not Art.allowed(false,PackedStringArray([])) and not Art.allowed(true,PackedStringArray([Art.FLAG])) and not Art.allowed(false,PackedStringArray([Art.FLAG,"--no-irish-mapped-woodlines"])),"native explicit-only mapped woodline; Web/default unchanged")
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 8:await physics_frame
	var world:MountainWorld=g.world
	if not world.regional_profile is IrishMappedTerrain or not world.regional_upland_landscape is IrishMappedHabitat:
		check(false,"actual mapped Irish stage missing");quit(1);return
	var geo:IrishMappedHabitat=world.regional_upland_landscape
	var field:IrishMappedWoodlineArt=geo.woodline_art
	if not is_instance_valid(field):
		check(false,"actual mapped woodline visual layer missing");quit(1);return
	g.set_process(false);g.set_physics_process(false)
	var profile:IrishMappedTerrain=world.regional_profile
	check(profile.manifest.files["classes.bin"].raw_sha256=="0ef4235e4f24a007803ef4c002854de7db480ce3ff0a496f35bd7991e3c23f90" and profile.loaded,"authenticated exact National Land Cover 2m raster already verified by source loader")
	var stats:=field.snapshot()
	print("IRISH WOODLINE STATS ",JSON.stringify(stats))
	check(stats.count>=80 and stats.count<=Art.MAX_SITES and int(stats.class_counts.get(7,0))>30 and int(stats.class_counts.get(8,0))>10 and int(stats.class_counts.get(10,0))>10,"sparse measured treeline and woodland edge coverage in source classes")
	var all_ok:=true;var ids:Dictionary={}
	for i in field.records.size():
		var d:Dictionary=field.records[i];var q:Vector2=d.p;var t:Transform3D=d.pose;var m:Dictionary=field.palette[d.species]
		var base:Vector3=m.base
		all_ok=all_ok and not ids.has(d.id) and profile.class_at(q)==d.class_id and d.class_id in [7,8,10] and not profile.open_site(q)
		all_ok=all_ok and d.support>=3 and (d.class_id==7 or field._edge(d.pixel.x,d.pixel.y)) and q.distance_to(IrishMappedTerrain.START)>=185. and geo._clear(q,2.4,true)
		all_ok=all_ok and d.height>=5.5 and d.height<=12.8 and absf((t*base).y+Art.ROOT_SEAT-world.surface_fx_height(q.x,q.y))<.003
		for j in i:all_ok=all_ok and q.distance_squared_to(field.records[j].p)>=Art.MIN_GAP*Art.MIN_GAP-.002
		ids[d.id]=true
	check(all_ok,"every representative root uses source class, actual field-edge support, clearance, root seating, guard and min spacing")
	check(field.palette[0].meshes[0]==geo.models[0].ultra_far and int(field.palette[1].counts[0])==5446 and int(field.palette[1].counts[2])==11108,"actual existing Poly Haven broadleaf LOD and official Tevy birch LOD1/2 source meshes")
	check(field.find_children("*","CollisionObject3D",true,false).is_empty() and geo.plans.size()==geo.base_macro_count and geo.layout_digest()==geo.base_layout_digest,"no physical tree/scored object or existing plan change")
	var replay:=IrishMappedWoodlineArt.new()
	var rebuilt:=replay.prepare(geo) and replay.digest==field.digest and replay.records.size()==field.records.size()
	replay.free()
	check(rebuilt,"independent actual class raster planner deterministic across full map")
	var site:Dictionary=field.records[0];var q:Vector2=site.p
	var at:=Vector3(q.x,world.surface_fx_height(q.x,q.y)+2.,q.y)
	world.sync_region(at);geo.sync(at,Vector3.ZERO,true)
	await physics_frame
	var near_stats:=field.snapshot()
	var count:=0;var tris:=0;var stable:=true
	for group in field.groups.values():
		var node:MultiMeshInstance3D=group.node
		count+=node.multimesh.instance_count
		tris+=int(node.multimesh.mesh.get_faces().size()/3)*node.multimesh.instance_count
		stable=stable and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON and node.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	check(count==field.records.size() and tris==near_stats.live_triangles and near_stats.near_count>0 and tris<=Art.TRI_CAP and stable,"actual native LOD source instance/triangle budget and stable tree shadows")
	var h:=world.height(q.x,q.y)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+2.,q.y),Vector3(q.x,h-2.,q.y),1)
	var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(float(hit.position.y)-h)<.4 and field.find_children("*","CollisionObject3D",true,false).is_empty(),"actual Jolt terrain still seats at source geometric site, visual woodline no collider")
	print("IRISH WOODLINE QA ",passed,"/",passed+failed)
	quit(failed)
