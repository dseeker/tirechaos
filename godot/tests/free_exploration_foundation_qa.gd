extends SceneTree
## Lightweight real-Jolt fixture (flat test plane is NOT a campaign map).
class FixtureWorld extends MountainWorld:
	var map_slope:=false
	func height(x:float,z:float)->float:return x*.15+sin(z*.2)*1.5 if map_slope else 0.
	func surface_fx_height(_x:float,_z:float)->float:return 0.
	func normal_at(x:float,_z:float)->Vector3:return Vector3(.9,.43589,0) if x>20 else Vector3.UP
	func surface_kind(x:float,_z:float)->String:return "LAVA" if x<-20 else "GRASS"
	func physical_bounds()->Array:return [-50.,50.,-50.,50.]
	func outside_map(p:Vector3)->bool:return absf(p.x)>50 or absf(p.z)>50 or p.y<-1
	func sync_region(_p:Vector3,_v:Vector3=Vector3.ZERO)->void:pass
class FixtureGame extends Node3D:
	var state:="READY"
	var career:=CareerRuntime.new()
	var tire:RigidBody3D
	var world:FixtureWorld
	func explore_ready()->bool:return state=="READY"
	func explore_stage_index()->int:return 0
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label);if not ok:fails+=1
func run()->void:
	var p:=CareerProgress.new();var normal_before:=p.clean_stars.duplicate()
	check(not p.stage_available(5,CareerProgress.Mode.PRACTICE),"ordinary practice still cannot skip career gates")
	check(p.available_tires_for_mode(CareerProgress.Mode.PRACTICE).size()==1,"ordinary practice tires not granted")
	var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var r:=CareerRuntime.new();r.setup_exploration()
	check(r.read_only and r.exploring(),"isolated ephemeral runtime")
	check(not r.set_mode(CareerProgress.Mode.CAREER),"exploration cannot switch to career in memory")
	check(not CareerRuntime.new().set_mode(CareerProgress.Mode.EXPLORE),"normal runtime cannot enter exploration via career API")
	for stage in range(6):check(r.progress.stage_available(stage,r.mode),"all stages open in exploration %d"%stage)
	check(r.progress.available_tires_for_mode(r.mode).size()==15,"all 15 tires available only in exploration")
	check(r.select(14) and not r.choose_equip(1),"largest tire available; no career powers granted")
	check(r.begin(5),"actual exploration token can begin hardest stage")
	var result:=r.finish(999999,true,"RUN COMPLETE",false,{"hit_count":8,"hit_ids":["1","2","3","4","5","6","7","8"]})
	check(not result.get("recorded",true) and not result.get("passed",true) and result.get("stars",-1)==0,"score cannot award career record, pass or medal")
	check(r.progress.clean_stars==normal_before and r.progress.records.is_empty() and r.progress.earned_abilities().is_empty(),"no earned record or medal changed")
	r.save();var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(save_after==save_before,"no career save bytes written even when save called explicitly")
	# Exercise every atlas band using an explicitly downsampled copy of the
	# authored texture. Preserve the actual texture and reference metadata.
	CareerTireArt.ensure_height();var original_atlas:=CareerTireArt._height;var atlas:=original_atlas.duplicate() as Image
	atlas.resize(410,1024,Image.INTERPOLATE_LANCZOS);CareerTireArt._height=atlas
	for index in CareerTireArt.LOOK_IDS.size():
		var id:String=CareerTireArt.LOOK_IDS[index];var before_spec:=CareerTireArt.lookup(id);var ok:=true
		for v in [0.0,0.25,0.5,0.75,1.0]:
			for u in [-.1,0.,.122,.5,.999,1.1]:
				var a:=CareerTireArt.height_sample(index,u,v);var b:=CareerTireArt.height_sample(index,u,v)
				ok=ok and is_finite(a) and a>=0.0 and a<=1.0 and a==b
		check(ok and CareerTireArt.lookup(id)==before_spec,"downsampled 1024px tread band deterministic, physical spec unchanged: "+id)
	CareerTireArt._height=original_atlas
	var g:=FixtureGame.new();root.add_child(g);g.career.setup_exploration();g.world=FixtureWorld.new();g.add_child(g.world)
	g.world.surface=StaticBody3D.new();g.world.surface.collision_layer=1;g.world.add_child(g.world.surface)
	var floor_shape:=CollisionShape3D.new();var plane:=BoxShape3D.new();plane.size=Vector3(100,1,100);floor_shape.shape=plane;floor_shape.position.y=-.5;g.world.surface.add_child(floor_shape)
	g.tire=RigidBody3D.new();g.tire.freeze=true;g.tire.position=Vector3(0,1.0,0);g.add_child(g.tire)
	await physics_frame;await physics_frame
	var spec:=CareerTireArt.lookup("child_bike")
	var good:=await FreeExplorePlacement.validate(g,g.world,Vector2(12.,7.),spec,0.)
	check(good.get("ok",false) and absf(float(good.get("ground_y",999)))<.01,"confirmed physical Jolt ground ray and shape clearance")
	check(g.tire.position==Vector3(0,1,0),"validation alone does not teleport tire")
	check(not (await FreeExplorePlacement.validate(g,g.world,Vector2(100,0),spec,0.)).get("ok",true),"off-map rejected")
	check(not (await FreeExplorePlacement.validate(g,g.world,Vector2(-30,0),spec,0.)).get("ok",true),"lava rejected")
	check(not (await FreeExplorePlacement.validate(g,g.world,Vector2(30,0),spec,0.)).get("ok",true),"steep ground rejected")
	var obstacle:=StaticBody3D.new();obstacle.position=Vector3(10,1,0);obstacle.collision_layer=1;g.world.add_child(obstacle);var cs:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(2,2,2);cs.shape=box;obstacle.add_child(cs)
	await physics_frame;await physics_frame
	check(not (await FreeExplorePlacement.validate(g,g.world,Vector2(10,0),spec,0.)).get("ok",true),"obstacle cannot masquerade as ground")
	g.state="RUNNING";check(not (await FreeExplorePlacement.validate(g,g.world,Vector2(12,7),spec,0.)).get("ok",true),"rolling placement denied")
	g.state="READY";var panel:=FreeExplorePanel.attach(g);panel.open();await process_frame
	check(panel.visible and panel.map.map_texture!=null and panel.tire_picker.item_count==15 and panel.stage_picker.item_count==6,"map planner has true world height illustration and stage/tire choices")
	var old:=g.tire.position;panel.map.selected=Vector2(12,7);panel._picked(panel.map.selected);panel.zoom_slider.value=4.
	var key:=InputEventAction.new();key.action="ui_right";key.pressed=true;panel.map._gui_input(key)
	check(panel.map.selected.x>12.,"keyboard/controller directional action nudges proposed marker")
	panel.close()
	check(not panel.visible and g.tire.position==old,"map zoom and cancel don't move tire")
	g.world.map_slope=true;panel.map.configure(g.world,Vector2.ZERO)
	var contour_ok:=panel.map.contour_segments.size()>0 and panel.map.contour_segments.size()%2==0
	for vertex in panel.map.contour_segments:contour_ok=contour_ok and vertex.is_finite() and vertex.x>=0 and vertex.x<=1 and vertex.y>=0 and vertex.y<=1
	check(contour_ok,"true interpolated topographic contour segments remain finite and within map")
	# Actual scene resources compile with normal project autoloads; no heavy scene instantiated.
	for path in ["res://scenes/descent_explore.tscn","res://scenes/everest_nextgen_stage.tscn","res://scenes/swiss_nextgen_stage.tscn"]:
		check(load(path) is PackedScene,"scene resolves "+path)
	g.queue_free();await process_frame
	print("FREE EXPLORATION FOUNDATION QA ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
