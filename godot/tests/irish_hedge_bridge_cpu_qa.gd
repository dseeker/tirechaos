extends SceneTree
## Read-only actual ordinary READY source-plan preflight, not a native GPU
## MultiMesh buffer or rendered-continuity witness. No tire/camera mutation.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	ck(DisplayServer.get_name()=="headless","headless source-plan preflight only")
	var game:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	var world:MountainWorld=game.world
	var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow
	var mosaic:Node3D=meadow.mosaic;var broad:Node3D=mosaic.broad
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_mapped_hedge_bridge_review")
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and is_instance_valid(broad.mapped_field) and mosaic.hedge_detail_active and is_instance_valid(broad.hedge_bridge)==expected,"actual mapped source READY, expected bridge flag")
	var originals:=PackedStringArray();var bridges:Array=[];var cells:Dictionary={};var by_tile:Dictionary={}
	for key in broad.plans:
		for row:Dictionary in broad.plans[key]:
			if bool(row.get("mapped_hedge_bridge",false)):
				bridges.append(row);by_tile[key]=int(by_tile.get(key,0))+1
			else:
				originals.append(str(row.id)+"|"+str(row.pose))
				if row.has("mapped_hedge_cell"):cells[row.mapped_hedge_cell]=row
				elif row.has("mapped_hedge_support_cell"):cells[row.mapped_hedge_support_cell]=row
	var errors:=0;var seat_max:=0.0;var max_midpoint:=0.0;var tris:=0;var allocation_tris:=0;var pairs:Dictionary={}
	for row:Dictionary in bridges:
		var a:Vector2i=row.bridge_pair_a;var b:Vector2i=row.bridge_pair_b;var p:Vector2=row.p
		var d:=b-a;var pair:=str(a)+"|"+str(b)
		var good:bool=abs(d.x)+abs(d.y)==1 and not pairs.has(pair) and cells.has(a) and cells.has(b)
		if not good:errors+=1;continue
		pairs[pair]=true
		var p0:Vector2=cells[a].p;var p1:Vector2=cells[b].p
		max_midpoint=maxf(max_midpoint,p.distance_to((p0+p1)*.5))
		var pose:Transform3D=row.pose
		var seat:=absf(pose.origin.y-world.surface_fx_height(p.x,p.y))
		seat_max=maxf(seat_max,seat)
		good=good and absf(p0.distance_to(p1)-2.0)<=.02 and p.distance_to((p0+p1)*.5)<=.121 and broad.mapped_field._class_cell(a)==5 and broad.mapped_field._class_cell(b)==5
		good=good and broad.hedge_bridge._source_footprint(p,row.bridge_direction,row.bridge_length,row.bridge_width) and mosaic._safe(p,row.radius,false,true) and not world.in_lake(p.x,p.y) and absf(seat-.008)<.00015
		good=good and float(row.bridge_length)>=1.38 and float(row.bridge_length)<=1.78 and float(row.bridge_width)>=.66 and float(row.bridge_width)<=1.01 and float(row.bridge_height)>=.59 and float(row.bridge_height)<=.91
		if not good:errors+=1
		tris+=int(broad.far_model_tris[int(row.id)]);allocation_tris+=int(broad.allocation_model_tris[int(row.id)])
	var snap:Dictionary=broad.snapshot().hedge_bridge
	ck(errors==0,"all actual allocated CPU bridge roots exact cardinal source dry class5 footprint physical clearance and seated pose")
	ck((bridges.size()>=150 and bridges.size()<=IrishMappedHedgeBridge.CAP and tris<=IrishMappedHedgeBridge.ACTUAL_FAR_TRI_CAP and bridges.size()==int(snap.get("actual_selected_bridge_roots",-1)) and tris==int(snap.get("actual_selected_far_triangles",-1)) and allocation_tris==int(snap.get("allocation_budget_triangles",-1)) and by_tile.size()==int(snap.get("actual_selected_tiles",-1))) if expected else bridges.is_empty(),"actual allocation exact counts and actual source triangle caps; no bridges when disabled")
	ck(mosaic.find_children("*","CollisionObject3D",true,false).is_empty() and game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty(),"visual source preflight no new solid body or gameplay mutation")
	var names:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):names.append(str(world.get_path_to(child)))
	names.sort();originals.sort()
	print("IRISH_HEDGE_BRIDGE_CPU_QA "+JSON.stringify({"expected":expected,"actual_bridge_source_plan_roots":bridges.size(),"actual_bridge_source_plan_tiles":by_tile.size(),"actual_bridge_source_plan_triangles":tris,"actual_bridge_source_plan_allocation_triangles":allocation_tris,"errors":errors,"max_midpoint_m":max_midpoint,"max_seat_m":seat_max,"original_source_plan_roots":originals.size(),"original_source_plan_sha256":JSON.stringify(Array(originals)).sha256_text(),"body_names_sha256":JSON.stringify(Array(names)).sha256_text(),"bridge_source_snapshot":snap,"checks":checks,"failures":failures,"native_gpu_buffer_claim":false}))
	game.trace.close();quit(1 if failures>0 else 0)
