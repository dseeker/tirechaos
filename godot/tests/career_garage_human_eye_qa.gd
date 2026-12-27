extends SceneTree
## Actual live showroom surface, fixed camera and true-sized actual tire mesh.
## Native optional files are direct SubViewport readbacks; background references
## are diagnostic only to measure actual visible tire pixels, never marketing.
const Studio=preload("res://scripts/career_garage_studio.gd")
const Art=preload("res://scripts/career_tire_art.gd")
var checks:=0
var failures:=0
var path:=""
var shadow_refs:=false
var studio:SubViewportContainer
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func settle(n:=4)->void:
	for i in n:await process_frame
func snap(name:String)->void:
	if path.is_empty() or DisplayServer.get_name()=="headless":return
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var im:Image=studio.view.get_texture().get_image()
	check(im.save_png(path.path_join(name+".png"))==OK,"actual showroom image "+name)
func bounds_pixels()->Rect2:
	var mesh:MeshInstance3D=studio.model
	var box:=mesh.mesh.get_aabb();var area:=Rect2()
	for i in 8:
		var p:Vector2=studio.camera.unproject_position(mesh.to_global(box.get_endpoint(i)))
		if i==0:area=Rect2(p,Vector2.ZERO)
		else:area=area.expand(p)
	return area
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):path=arg.trim_prefix("--capture-dir=")
		if arg=="--capture-shadow-refs":shadow_refs=true
	if not path.is_empty():DirAccess.make_dir_recursive_absolute(path)
	root.size=Vector2i(1280,720)
	studio=Studio.new();root.add_child(studio);studio.size=Vector2(640,640);studio.auto_orbit=false
	await settle(12)
	for i in Art.LOOK_IDS.size():
		var id:String=Art.LOOK_IDS[i];var spec:=Art.lookup(id)
		studio.display_tire(id,0,0);await settle(3)
		var cam:Camera3D=studio.camera;var mesh:MeshInstance3D=studio.model;var box:=mesh.mesh.get_aabb()
		var eye:=cam.position;var center:Vector3=studio.target_center
		var pitch:=rad_to_deg(atan2(center.y-eye.y,Vector2(center.x-eye.x,center.z-eye.z).length()))
		var area:=bounds_pixels();var vsize:=Vector2(studio.view.size)
		var floor_px:=cam.unproject_position(Vector3(0.,Studio.FLOOR_Y,0.))
		var upper:=cam.unproject_position(mesh.to_global(Vector3(0.,box.end.y,0.)))
		var lower:=cam.unproject_position(mesh.to_global(Vector3(0.,box.position.y,0.)))
		var diameter:=upper.distance_to(lower)
		check(cam.projection==Camera3D.PROJECTION_PERSPECTIVE and eye==Studio.HUMAN_EYE and is_equal_approx(cam.fov,Studio.HUMAN_FOV),id+" fixed human eye and FOV")
		check(mesh.scale==Vector3.ONE and absf((box.position.y+mesh.position.y)-Studio.FLOOR_Y)<.00001,id+" true unscaled mesh floor contact")
		check(absf(box.size.y-2.*float(spec.radius))<maxf(.025,spec.radius*.02),id+" real diameter matches source nominal envelope")
		check((-cam.basis.z).dot((center-eye).normalized())>.9999,id+" pitch toward actual center, not camera translation")
		check(area.position.x>=0. and area.position.y>=0. and area.end.x<=vsize.x and area.end.y<=vsize.y,id+" actual projected bounds fully in fixed view")
		check(diameter/box.size.y>70. and diameter/box.size.y<145.,id+" real projected metre scale at fixed camera")
		check(studio.contact_key.position==Studio.CONTACT_KEY_POSITION and is_equal_approx(studio.contact_key.light_intensity_lumens,Studio.CONTACT_KEY_LUMENS) and studio.contact_key.shadow_enabled and studio.primary_key.shadow_enabled,id+" identical real fixed studio lights and enabled geometry shadows")
		var row={"id":id,"eye":[eye.x,eye.y,eye.z],"fov":cam.fov,"pitch_deg":pitch,"target_y":center.y,"mesh_scale":[mesh.scale.x,mesh.scale.y,mesh.scale.z],"floor_contact_y":box.position.y+mesh.position.y,"actual_diameter_m":box.size.y,"reference_meter_m":1.,"floor_contact_px":[floor_px.x,floor_px.y],"contact_key":[studio.contact_key.position.x,studio.contact_key.position.y,studio.contact_key.position.z],"contact_key_lumens":studio.contact_key.light_intensity_lumens,"floor_color":str(studio.FLOOR_COLOR),"projected_diameter_px":diameter,"projected_bounds":[area.position.x,area.position.y,area.end.x,area.end.y],"viewport":[vsize.x,vsize.y]}
		rows.append(row);print("GARAGE HUMAN EYE ",JSON.stringify(row))
		await snap("%02d-%s"%[i+1,id])
		if not path.is_empty() and DisplayServer.get_name()!="headless":
			mesh.visible=false;await snap("background-%02d-%s"%[i+1,id]);mesh.visible=true
			if shadow_refs:
				# Diagnostic only: actual same camera, same lit model; toggle real
				# shadow casting to measure ground darkening. Restore immediately.
				studio.primary_key.shadow_enabled=false;studio.contact_key.shadow_enabled=false
				await snap("no-shadows-%02d-%s"%[i+1,id])
				studio.primary_key.shadow_enabled=true;studio.contact_key.shadow_enabled=true
	var ratio:float=rows[-1].projected_diameter_px/rows[0].projected_diameter_px
	check(rows[0].pitch_deg<0. and rows[-1].pitch_deg>0.,"small look downward and giant look upward from same eye")
	check(ratio>8.5 and ratio<12.5,"fixed-camera child-to-ultra actual projected scale contrast")
	studio.size=Vector2(330,350);await settle(5)
	studio.display_tire(Art.LOOK_IDS[-1],0,1);await settle(3)
	var narrow:=bounds_pixels();var ns:=Vector2(studio.view.size)
	check(studio.camera.position==Studio.HUMAN_EYE and is_equal_approx(studio.camera.fov,Studio.HUMAN_FOV),"narrow hero layout never zooms or moves human eye")
	check(narrow.position.x>=0. and narrow.position.y>=0. and narrow.end.x<=ns.x and narrow.end.y<=ns.y,"giant tire fits actual narrow hero view")
	check(absf(studio.local_support.position.y+studio.model.position.y-Studio.FLOOR_Y)<.00001,"actual fitted support remains at floor")
	if not path.is_empty():
		var f:=FileAccess.open(path.path_join("human-eye-report.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify({"rows":rows,"child_to_ultra_projected_ratio":ratio,"checks":checks,"failures":failures},"  "));f.close()
	print("CAREER GARAGE HUMAN EYE QA checks=",checks," failures=",failures," child_to_ultra_projected_ratio=",ratio)
	quit(int(failures>0))
