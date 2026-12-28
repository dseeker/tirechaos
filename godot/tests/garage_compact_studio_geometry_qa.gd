extends SceneTree
## Actual Studio nodes and camera projection at measured compact viewport area.
## Headless geometry only; never claims rendered pixels or actual native/Web visual QA.
const Studio=preload("res://scripts/career_garage_studio.gd")
const Art=preload("res://scripts/career_tire_art.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func settle(n:=4)->void:
	for i in n:await process_frame
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:fails+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var studio:=Studio.new();root.add_child(studio);studio.custom_minimum_size.y=210.;studio.size=Vector2(481,210);studio.auto_orbit=false;await settle(12)
	var first_diameter:=0.;var last_diameter:=0.
	check(studio.view.size==Vector2i(481,210),"actual measured compact inner viewport dimensions")
	for id in Art.LOOK_IDS:
		var s:=Art.lookup(id)
		for level in 3:
			var design:=(level+1)%3
			studio.display_tire(id,design,level);await settle(3)
			var mesh:=studio.model;var cam:=studio.camera;var support:=studio.local_support;var view_size:=Vector2(studio.view.size)
			var projected:=Rect2()
			for i in 8:
				var point:=cam.unproject_position(mesh.to_global(support.get_endpoint(i)))
				projected=Rect2(point,Vector2.ZERO) if i==0 else projected.expand(point)
			var box:=mesh.mesh.get_aabb();var top:=cam.unproject_position(mesh.to_global(Vector3(0.,box.end.y,0.)));var bottom:=cam.unproject_position(mesh.to_global(Vector3(0.,box.position.y,0.)));var diameter:=top.distance_to(bottom)
			check(cam.position==Studio.HUMAN_EYE and is_equal_approx(cam.fov,Studio.HUMAN_FOV) and cam.projection==Camera3D.PROJECTION_PERSPECTIVE and mesh.scale==Vector3.ONE,"fixed eye and unscaled tire "+id+" "+str(level))
			check(absf(support.position.y+mesh.position.y-Studio.FLOOR_Y)<.00001 and absf(box.size.y-2.*float(s.radius))<maxf(.025,s.radius*.02),"actual physical diameter/support floor "+id+" "+str(level))
			check(projected.position.x>=0. and projected.position.y>=0. and projected.end.x<=view_size.x and projected.end.y<=view_size.y,"actual tire+fitting projected bounds inside whole compact viewport "+id+" "+str(level))
			check(studio.item_id==id and studio.design_id==design and studio.fitting_level==level,"actual independent livery/fitting selection "+id+" "+str(level))
			if level==0 and id==Art.LOOK_IDS[0]:first_diameter=diameter
			if level==0 and id==Art.LOOK_IDS[-1]:last_diameter=diameter
			print("GARAGE_COMPACT_PROJECTION ",JSON.stringify({"id":id,"design":design,"fitting":level,"view":[view_size.x,view_size.y],"eye":[cam.position.x,cam.position.y,cam.position.z],"fov":cam.fov,"bounds":[projected.position.x,projected.position.y,projected.end.x,projected.end.y],"diameter_m":box.size.y,"diameter_px":diameter,"floor_contact":support.position.y+mesh.position.y}))
	check(last_diameter/first_diameter>8.5 and last_diameter/first_diameter<12.5,"fixed-eye compact geometry preserves actual child-to-ultra scale contrast")
	print("GARAGE COMPACT STUDIO QA %d assertions, %d failures"%[checks,fails]);quit(1 if fails else 0)
