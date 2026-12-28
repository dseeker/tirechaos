extends SceneTree
## Actual real Studio camera projection, no rendered-pixel claim. Explicit
## current-tire detail once; all independent fitting/livery previews remain safe.
const Studio=preload("res://scripts/career_garage_studio.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const DetailView=preload("res://scripts/garage_detail_view_review.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func settle(n:=4)->void:
	for i in n:await process_frame
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:fails+=1
	print(("PASS " if ok else "FAIL ")+msg)
func rect_for(studio:SubViewportContainer)->Rect2:
	var area:=Rect2();var mesh:MeshInstance3D=studio.model;var cam:Camera3D=studio.camera;var support:AABB=studio.local_support
	for i in 8:
		var p:=cam.unproject_position(mesh.to_global(support.get_endpoint(i)))
		area=Rect2(p,Vector2.ZERO) if i==0 else area.expand(p)
	return area
func diameter(studio:SubViewportContainer)->float:
	var mesh:MeshInstance3D=studio.model;var cam:Camera3D=studio.camera;var box:=mesh.mesh.get_aabb()
	return cam.unproject_position(mesh.to_global(Vector3(0.,box.end.y,0.))).distance_to(cam.unproject_position(mesh.to_global(Vector3(0.,box.position.y,0.))))
func fixed_eye(studio:SubViewportContainer)->bool:return studio.camera.position==Studio.HUMAN_EYE and is_equal_approx(studio.camera.fov,Studio.HUMAN_FOV) and not studio.detail_view_active
func dims()->Array[Vector2i]:
	# Actual measured inner view from legal 960x540 compact-composed,
	# 1280x720 independent, and 1920x810 independent UI fixtures.
	return [Vector2i(461,330),Vector2i(566,330),Vector2i(484,330),Vector2i(481,150)]
func run()->void:
	check(DetailView.enabled(),"Detail control available by default")
	var studio:=Studio.new();root.add_child(studio);studio.auto_orbit=false;await settle(5)
	for dim in dims():
		studio.custom_minimum_size.y=float(dim.y);studio.size=Vector2(dim);await settle(5)
		check(studio.view.size==dim,"actual configured Studio viewport "+str(dim))
		for id in Art.LOOK_IDS:
			studio.display_tire(id,0,0);await settle(2)
			check(fixed_eye(studio),"new tire resets exact true-scale eye and lens "+id+" "+str(dim))
			var true_px:=diameter(studio)
			check(studio.set_detail_view(true),"explicit Detail View request accepted "+id+" "+str(dim))
			var held:float=studio.detail_distance
			var close_px:=diameter(studio)
			if id=="child_bike":check(close_px>true_px*3.,"explicit small tire close-up gives visibly greater projected diameter "+str(dim))
			for level in 3:
				var design:=(level+1)%3
				studio.display_tire(id,design,level);await settle(2)
				check(studio.detail_view_active and is_equal_approx(studio.detail_distance,held) and studio.design_id==design and studio.fitting_level==level,"explicit same-tire detail framing retained across independent previews "+id+" "+str(level))
				var union:=Rect2();var first:=true
				for yaw_angle in [-PI/2.,0.,PI/2.]:
					studio.angle=yaw_angle;studio._pose();var area:=rect_for(studio)
					union=area if first else union.merge(area);first=false
				var view:=Vector2(studio.view.size)
				check(union.position.x>=0. and union.position.y>=0. and union.end.x<=view.x and union.end.y<=view.y,"actual tire+fitting yaw envelope wholly inside detail frustum "+id+" "+str(level))
				check(studio.model.scale==Vector3.ONE and is_equal_approx(studio.camera.fov,Studio.HUMAN_FOV) and absf(studio.local_support.position.y+studio.model.position.y-Studio.FLOOR_Y)<.00001,"unchanged mesh scale, floor and fixed lens "+id+" "+str(level))
				print("GARAGE_DETAIL_PROJECTION ",JSON.stringify({"viewport":[dim.x,dim.y],"id":id,"fitting":level,"design":design,"true_px":true_px,"detail_px":close_px,"distance":held,"bounds":[union.position.x,union.position.y,union.end.x,union.end.y],"lens":studio.camera.fov,"scale":[studio.model.scale.x,studio.model.scale.y,studio.model.scale.z]}))
			# Leave Detail active deliberately; next inspection must restore true scale.
		check(studio.set_detail_view(false) and fixed_eye(studio),"explicit True Scale restores exact eye after detail "+str(dim))
	studio.display_tire(Art.LOOK_IDS[0],0,0);studio.set_detail_view(true)
	studio.custom_minimum_size.y=520.;studio.size=Vector2(330,520);await settle(4)
	check(fixed_eye(studio),"narrow real resized viewport restores True Scale rather than implicit changed distance")
	studio.size=Vector2(566,520);await settle(4);studio.set_detail_view(true);studio.hide();await settle(3)
	check(fixed_eye(studio),"actual Studio visibility closure restores true scale")
	print("GARAGE DETAIL STUDIO QA %d assertions, %d failures"%[checks,fails]);quit(1 if fails else 0)
