extends SceneTree
## Actual scene layout; default/no-flag snapshot records old identities.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"eligible actual Caldera stage")
	for i in 4:await physics_frame
	var w:MountainWorld=g.world
	var old:Array=[]
	for t in w.targets.get_children():
		if not str(t.target_id).begins_with("B3-EXP-"):old.append([t.target_id,t.prop_catalog_id,t.position,t.basis])
	var rock:Array=[]
	if is_instance_valid(w.caldera_rock_landscape):
		for d in w.caldera_rock_landscape.placements:rock.append([d.p,d.radius,d.sku])
		if is_instance_valid(w.caldera_rock_landscape.distributed):
			for d in w.caldera_rock_landscape.distributed.plans:rock.append([d.p,d.radius,d.get("sku",-1)])
	var arches:Array=[]
	for a in w.voxel_outcrops:arches.append([str(a.name),a.position,a.radius_m])
	print("BASELINE_LAYOUT ",JSON.stringify({"targets":old.size(),"target_digest":str(old.hash()),"rock_count":rock.size(),"rock_digest":str(rock.hash()),"arches":arches.size(),"arch_digest":str(arches.hash())}))
	if not CalderaExpeditionTargets.enabled(w):
		check(w.caldera_expedition_sites.is_empty(),"default flag off: no new equipment")
		quit(int(failures>0));return
	var sites:Array[Dictionary]=w.caldera_expedition_sites
	var bands:Dictionary={};var sectors:Dictionary={};var types:Dictionary={};var near_count:=0;var parity:=true;var rays:=0
	var min_distance:=INF
	for i in sites.size():
		var d:Dictionary=sites[i]
		var t:=w.targets.get_node(NodePath(d.id)) as DescentTarget
		bands[d.band]=bands.get(d.band,0)+1;sectors[d.sector]=sectors.get(d.sector,0)+1;types[d.catalog]=true
		near_count+=int(d.near)
		parity=parity and t.prop_pieces.size()==t.find_children("*","CollisionShape3D",true,false).size() and t.prop_pieces.size()==t.find_children("*","MeshInstance3D",true,false).size() and is_equal_approx(t.prop_mass,float(RegionalTargetCatalog.ASSEMBLED_KG[d.catalog])) and t.collision_layer==2 and d.lava_clearance_m>4.0 and d.seat_spread_m<=.24
		for j in range(i):min_distance=minf(min_distance,d.position.distance_to(sites[j].position))
		# Every target is a real Jolt body, but ray one station per band/sector
		# at a time (the actual streamed terrain patch must be active).
		if d.sector==d.band%8 or d.near and d.band==0:
			w.sync_region(t.position)
			await physics_frame;await physics_frame
			var found:=false
			for part in t.prop_pieces:
				var pos:Vector3=t.global_transform*part.transform.origin
				var ray:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*2,pos-Vector3.UP*.1,2)
				var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty() and hit.collider==t:found=true;break
			if found:rays+=1
			else:print("MISSED SOLVER RAY ",d.id)
		print("EXPEDITION_SITE ",JSON.stringify({"id":d.id,"type":d.catalog,"band":d.band,"sector":d.sector,"position":[d.position.x,d.position.y],"radius_m":d.radius_m,"seat_spread_m":d.seat_spread_m,"normal_y":d.normal_y,"lava_clearance_m":d.lava_clearance_m,"mass_kg":t.prop_mass}))
	check(sites.size()<=CalderaExpeditionTargets.MAX_TARGETS and sites.size()>=48,"bounded mapwide additional density")
	check(bands.size()==9 and sectors.size()==8 and near_count>=16,"all compass sectors and distance bands, sparse launch opportunities")
	check(types.size()>=8 and parity,"diverse unscaled existing geometry, real catalog mass and visibility/collision parity")
	check(min_distance>=3.0,"separate equipment footprints, not contiguous barriers")
	check(rays>=12,"actual layer-2 Jolt rays hit local and remote catalog bodies")
	print("EXPEDITION_LAYOUT ",JSON.stringify({"count":sites.size(),"near":near_count,"bands":bands,"sectors":sectors,"types":types.size(),"minimum_separation_m":min_distance,"rays":rays}))
	quit(int(failures>0))
