extends SceneTree
# Controlled actual short normal-mode setup/release, no natural run claim.
# --dev-all-tires must use an isolated user data dir.
const Grid=preload("res://scripts/storm_launch_grid.gd")
const Select=preload("res://scripts/mode_tire_selection.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+label)
func positions_ok(spec:Dictionary,bounds:Rect2,launch_x:float,mountain:bool)->bool:
	var grid:=Grid.layout(spec,bounds,launch_x,mountain)
	var count:=mini(500,int(grid.get("capacity",0)))
	if count<100:return false
	var envelope:float=grid.envelope
	var minimum:=2.*envelope+.20 # leaves ±.05 real release jitter margin
	for pattern in 4:
		var cells:Dictionary={}
		for i in count:
			var p:=Grid.position(grid,i,launch_x,pattern,false)
			if not p.is_finite() or p.x-envelope<bounds.position.x or p.x+envelope>bounds.end.x or p.y-envelope<bounds.position.y or p.y+envelope>bounds.end.y:return false
			var key:=Vector2i(floori(p.x/minimum),floori(p.y/minimum))
			for dx in [-1,0,1]:
				for dz in [-1,0,1]:
					for other in cells.get(key+Vector2i(dx,dz),[]):
						if p.distance_to(other)<minimum:return false
			if not cells.has(key):cells[key]=[]
			cells[key].append(p)
		for i in 5:
			var p:=Grid.position(grid,i,launch_x,pattern,true)
			if not p.is_finite() or p.y-envelope<bounds.position.y or p.y+envelope>bounds.end.y:return false
	return true

func run()->void:
	var all_fit:=true
	var total:=0
	for tire_id in CareerProgress.TIRE_IDS:
		var spec:=Art.lookup(tire_id)
		for region in 5:
			var bounds:=StormRegion.bounds(region)
			var launch:float=-425. if region==2 else -54.
			if region==2 and StormRegion.Summit.enabled():launch=StormRegion.Summit.LAUNCH_X
			all_fit=all_fit and positions_ok(spec,bounds,launch,region==2)
			total+=1
		# Explicit both old and new mountain bounds regardless active flag.
		all_fit=all_fit and positions_ok(spec,Rect2(-570,-150,1080,300),-425.,true)
		all_fit=all_fit and positions_ok(spec,Rect2(-960,-180,1560,360),-850.,true)
		total+=2
	check(all_fit and total==105,"all 15 actual class dimensions × all regions + both mountain extents, four patterns, no initial sphere overlaps/out-of-map slots")
	var huge:=Art.lookup("ultra_mining_truck")
	var small_map:=Grid.layout(huge,Rect2(-122,-38,230,76),-54.,false)
	var summit_map:=Grid.layout(huge,Rect2(-960,-180,1560,360),-850.,true)
	check(small_map.capacity>=100 and small_map.capacity<300 and summit_map.capacity>=500,"actual ultra mining tire capacity explicitly limits compact maps but fits 500 summit")
	print("ULTRA CAPACITY "+JSON.stringify({"compact":small_map,"summit":summit_map}))
	var g:AvalancheGame=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	check(g.tire_selection.selected_id.is_empty() and g.tire_shapes.size()==3 and is_equal_approx(g.tire_shapes[0].radius,.32) and g._record_path(0,100)=="user://tire-storm-result-0-100.json","calibrated mixed stock defaults and exact legacy record path")
	check(g.tire_selection.developer and g.tire_picker.item_count==16 and g.tire_selection.recordless() and g.layout_save_button.disabled,"DEV all 15 actual class choices plus mixed, recordless layout/score guard")
	var chosen:=g.select_storm_tire("ultra_mining_truck")
	check(chosen and g.tire_selection.selected_id=="ultra_mining_truck" and g.tire_shapes.size()==1,"select real ultra class from actual game API")
	check(g.count_menu.is_item_disabled(1) and g.count_menu.is_item_disabled(2) and not g.count_menu.is_item_disabled(0),"compact actual 300/500 options explicitly disabled")
	g.tire_count=500;g._update_hud()
	check(g.release_button.disabled and not g.begin(),"invalid count blocked rather than silently resizing bodies/count")
	g.tire_count=100;g.pattern=1;g._update_hud()
	check(not g.release_button.disabled and g.begin(),"actual permitted 100 giant-tire release through normal game")
	for i in 650:
		await physics_frame
		if g.phase=="RELEASE" and g.released==100:break
	check(g.released==100 and g.active.size()==100 and g.pool.size()==100,"all 100 real giant rigid bodies activated in normal release")
	var actual:=true
	var expected_i:=Runtime.ring_inertia(huge)
	var expected_friction:float=Runtime.FRICTION[CareerProgress.TIRE_IDS.find("ultra_mining_truck")]
	var expected_bounce:float=Runtime.BOUNCE[CareerProgress.TIRE_IDS.find("ultra_mining_truck")]
	for tire in g.active:
		var cylinder: CylinderShape3D=tire.get_child(0).shape
		actual=actual and is_equal_approx(tire.mass,float(huge.mass)) and tire.inertia.distance_to(expected_i)<.005 and is_equal_approx(cylinder.radius,float(huge.radius)) and is_equal_approx(cylinder.height,float(huge.width)) and is_equal_approx(tire.physics_material_override.friction,expected_friction) and is_equal_approx(tire.physics_material_override.bounce,expected_bounce)
	check(actual,"actual body collider radius, width, finite mass, ring inertia, compound friction and bounce unchanged from real career spec")
	var sample:=g.pool[0]
	var direct:=PhysicsServer3D.body_get_direct_state(sample.get_rid())
	check(direct!=null and absf(1./direct.inverse_mass-float(huge.mass))<.05,"actual Jolt solver finite giant mass readback")
	var aabb:=g.tire_meshes[0].get_aabb()
	check(absf(aabb.size.x-float(huge.radius)*2.)<.08 and absf(aabb.size.z-float(huge.width))<.08 and g.tire_materials[0]!=null,"actual carcass mesh dimensions/material, not proxy scale")
	check(not g.select_storm_tire("child_bike") and g.tire_selection.selected_id=="ultra_mining_truck","selection locked while running")
	var c:=InputEventKey.new();c.keycode=KEY_C;c.pressed=true
	g._unhandled_input(c)
	check(g.camera_view==1,"actual manual C remains selectable in custom run")
	for i in 30:await physics_frame
	var moving:=0
	for tire in g.active:
		if tire.linear_velocity.length()>.1:moving+=1
	check(moving>90,"genuine unassisted custom pool motion after release")
	g.stop_storm()
	check(g.phase=="RESULTS" and g.result.recordless and not g.result.record_saved and not g._save_result() and not FileAccess.file_exists(g._record_path(0,100)),"DEV result cannot update even per-class record; actual stop remains recordless")
	g.reset_planning()
	# Synthetic in-memory clean policy fixture: not actual earned progress.
	# Verifies ordinary selector gating and record identity without writes.
	g.tire_selection.developer=false;g.tire_selection.capture=false
	g.tire_selection.progress=CareerProgress.new()
	check(not g.select_storm_tire("ultra_mining_truck"),"ordinary fresh career cannot select locked giant")
	check(g.select_storm_tire("child_bike") and g._record_path(0,100)=="user://tire-storm-result-0-100-tire-child_bike.json","normal earned bicycle class gets separate local record namespace")
	check(g.select_storm_tire("") and g._record_path(0,100)=="user://tire-storm-result-0-100.json" and g.tire_shapes.size()==3,"return to legacy mixed no record or collider pollution")
	g.tire_selection.capture=true
	check(not g._storm_recordless() and g.select_storm_tire("child_bike") and g._storm_recordless(),"legacy stock capture regression retains isolated records; custom capture always recordless")
	g.select_storm_tire("")
	check(g.begin(true),"actual legacy stock five-tire preview starts")
	for i in 300:
		await physics_frame
		if g.phase=="PREVIEW" and g.released==5:break
	var stock_exact:=g.active.size()==5
	for i in g.active.size():
		var body:=g.active[i]
		var variant:=int(str(body.name).get_slice("_",1))%3
		var shape:CylinderShape3D=body.get_child(0).shape
		var radius:float=[.32,.40,.48][variant]
		stock_exact=stock_exact and is_equal_approx(shape.radius,radius) and is_equal_approx(shape.height,radius*.65) and is_equal_approx(body.mass,20.*pow(radius/.4,2.)) and is_equal_approx(body.physics_material_override.friction,.72) and is_equal_approx(body.physics_material_override.bounce,.32)
	check(stock_exact,"actual mixed preview after class switch restores exact legacy radii widths masses friction and bounce")
	g.stop_storm()
	print("SELECTOR ACTUAL "+JSON.stringify({"mass_kg":huge.mass,"radius_m":huge.radius,"width_m":huge.width,"inertia":str(expected_i),"moving":moving,"compact_capacity":small_map.capacity,"summit_capacity":summit_map.capacity}))
	print("AVALANCHE TIRE SELECTOR QA %d assertions, %d failures"%[checks,bad])
	quit(1 if bad else 0)
