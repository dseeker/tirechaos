extends SceneTree
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func ray_match(world:EverestTerrain,x:float,z:float)->bool:
	var q:=PhysicsRayQueryParameters3D.create(Vector3(x,6000,z),Vector3(x,-200,z),1)
	var result:=world.get_world_3d().direct_space_state.intersect_ray(q)
	return not result.is_empty() and result.collider.is_in_group(EverestTerrain.COLLISION_GROUP) and absf(result.position.y-world.height(x,z))<0.03
func run()->void:
	var game=load("res://scenes/everest_true_scale.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	var w:EverestTerrain=game.world
	var dem=EverestTerrain.DEM
	check(dem.dimensions==Vector2i(257,257) and dem.spacing_m==30.0 and dem.elevation_m.size()==66049,"actual 7.68 by 7.68 km GLO-30 grid at one world metre per metre")
	var min_alt:=INF
	var max_alt:=-INF
	for h in dem.elevation_m:
		min_alt=minf(min_alt,h)
		max_alt=maxf(max_alt,h)
	check(absf(min_alt-5116.88)<0.05 and absf(max_alt-8736.64)<0.05,"unscaled satellite elevation 5116.88 to 8736.64 m")
	var summit:=w.summit_position()
	check(summit.is_equal_approx(Vector3(60,3736.64,-120)),"actual source summit cell centered at local high elevation")
	check(w.absolute_elevation(summit.x,summit.z)-w.absolute_elevation(3600,0)>2600.0,"east source valley has more than 2.6 km vertical relief")
	check(w.absolute_elevation(summit.x,summit.z)-w.absolute_elevation(3120,1800)>2400.0,"southeast source valley has genuine alternate descent")
	var steep:=0
	var moderate:=0
	for z in range(-1500,5400,60):
		for x in range(-3600,3600,60):
			var slope:=rad_to_deg(acos(clampf(w.normal_at(x,z).y,-1,1)))
			if slope>=50.0:steep+=1
			if slope>=15.0 and slope<=35.0:moderate+=1
	check(steep>100 and moderate>100,"source contains both genuine >50-degree cliffs and moderate slopes")
	print("SLOPE PROBES steep=",steep," moderate=",moderate)
	check(w.coarse.size()==64 and w.fine.size()<=9,"64 coarse visual chunks, bounded near collision ring")
	check(w.outside_map(Vector3(3841,900,0)) and not w.outside_map(Vector3(3800,900,0)),"actual full-scale map boundary")
	var valid:=true
	for point in [Vector2(12.7,-110.9),Vector2(-20.1,-46.4),Vector2(300.4,524.8),Vector2(-503.3,-1023.2),Vector2(960.2,0.8),Vector2(-959.1,459.7)]:
		valid=valid and ray_match(w,point.x,point.y)
	check(valid,"six actual Jolt ray hits agree with exact source triangle heights across near chunk edges")
	# Check corresponding fine/coarse boundary vertices all exist at source
	# heights. No skirt/hole conceals a discontinuous edge.
	var coarse:Mesh=w._coarse_mesh(Vector2i(4,2))
	var vertices:PackedVector3Array=coarse.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var match_edge:=true
	for i in range(0,33):
		for point in [w._vertex(Vector2i(4,2),0,i),w._vertex(Vector2i(4,2),32,i),w._vertex(Vector2i(4,2),i,0),w._vertex(Vector2i(4,2),i,32)]:
			match_edge=match_edge and vertices.has(point)
	check(match_edge,"all fine/coarse tile perimeter vertices coincide with exact source DEM")
	var before:=w.total_builds
	w.request_chunks(Vector3(3050,w.height(3050,3500),3500),Vector3(120,0,45))
	await frames(3)
	check(w.total_builds>before and w.fine.size()<=10,"predictive active collider replacement stays bounded after multi-kilometer shift")
	check(ray_match(w,3077.3,3532.9),"streamed distant region has actual exact collision height")
	check(w.reached_valley(Vector3(3600,w.height(3600,0)+1,0)) and not w.reached_valley(summit),"broad altitude and radial-distance valley milestone, no terminal boundary")
	var trials:Array[Dictionary]=[]
	for aim in [90.0,120.0,180.0,270.0]:
		game.reset()
		await frames(4)
		game.launch(24.0,aim)
		for i in 28800:
			await physics_frame
			if game.state!="RUNNING":break
		var finish:Vector3=game.tire.position
		var horizontal:=Vector2(finish.x-summit.x,finish.z-summit.z).length()
		var drop:float=summit.y+5000.0-game.lowest_altitude
		var row={"heading":aim,"state":game.state,"valley_seen":game.valley_seen,"horizontal_m":horizontal,"drop_m":drop,"path_m":game.path_length,"top_speed_mps":game.top_speed,"contacts":game.contact_count,"longest_airtime_s":game.largest_airtime,"active_chunks":w.fine.size(),"end":[finish.x,finish.y,finish.z]}
		trials.append(row)
		print("NATURAL ROUTE ",JSON.stringify(row))
		check(finish.is_finite() and game.top_speed>24.0 and game.contact_count>0 and game.state!="RUNNING","heading %.0f genuine gravity-driven run with actual contacts and finite completion"%aim)
	var max_drop:=0.0
	var max_sep:=0.0
	var max_path:=0.0
	var finishes:=0
	for t in trials:
		max_drop=maxf(max_drop,float(t.drop_m))
		max_path=maxf(max_path,float(t.path_m))
		if t.valley_seen:finishes+=1
		for b in trials:
			max_sep=maxf(max_sep,Vector2(t.end[0],t.end[2]).distance_to(Vector2(b.end[0],b.end[2])))
	check(max_sep>400.0,"different natural launch headings diverge across real terrain")
	check(max_drop>2000.0 and max_path>3000.0,"natural route demonstrates multi-kilometer vertical relief and travel")
	check(finishes>=1,"at least one untampered natural summit launch reaches altitude-based valley")
	check(w.max_resident<=10,"bounded streaming residency across all actual launches")
	print("TRUE SCALE RESULT valley_finishes=",finishes," maxdrop=",max_drop," maxpath=",max_path," maxendpointsep=",max_sep," builds=",w.total_builds)
	print("EVEREST TRUE SCALE QA %d assertions, %d failures"%[tests,failures])
	quit(failures)
