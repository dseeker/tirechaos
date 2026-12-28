extends SceneTree
## Actual game scene, manually positioned and explicitly non-gameplay matched inspection cameras.
var output:=""
func _initialize()->void:call_deferred("run")
func snap(lab:Node3D,label:String,pos:Vector3,target:Vector3,fov_deg:float)->Dictionary:
	var c:Camera3D=lab.camera;c.global_position=pos;c.look_at(target,Vector3.UP);c.fov=fov_deg
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var dest:=output.path_join(label+".png");var ok:=image.save_png(dest)==OK
	return {"label":label,"position":LabTrace.vec(c.global_position),"target":LabTrace.vec(target),"fov":c.fov,"far":c.far,"size":[image.get_width(),image.get_height()],"save_ok":ok,"sha256":FileAccess.get_sha256(dest)}
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless" or not "--review-quarry-far-plane" in OS.get_cmdline_user_args():quit(2);return
	DirAccess.make_dir_recursive_absolute(output);seed(9127)
	var lab:Node3D=load("res://scenes/tire_lab.tscn").instantiate();root.add_child(lab)
	for i in 12:await physics_frame
	var yard:IndustrialCourse=lab.arena
	var expected:= "--review-quarry-source" in OS.get_cmdline_user_args() and "--review-quarry-compact-yard" in OS.get_cmdline_user_args()
	assert(yard.get_meta("quarry_source_preview_active",false)==expected and lab.camera.far==4500.0)
	paused=true
	for layer in lab.find_children("*","CanvasLayer",true,false):layer.visible=false
	var views:Array=[]
	views.append(await snap(lab,"wide-quarry-horizon",Vector3(35,yard.surface_height(35,0)+100,-100),Vector3(260,yard.surface_height(260,0)+5,0),70.0))
	views.append(await snap(lab,"ground-launch-yard",Vector3(6,yard.surface_height(6,-6)+1.45,-6),Vector3(42,yard.surface_height(42,0)+1.4,0),64.0))
	views.append(await snap(lab,"ground-quarry-transfer",Vector3(165,yard.surface_height(165,9)+2.4,9),Vector3(260,yard.surface_height(260,0)+2.0,0),70.0))
	var report:Dictionary={"source_active":expected,"renderer":RenderingServer.get_current_rendering_method(),"render_driver":RenderingServer.get_current_rendering_driver_name(),"inspection_only":true,"views":views}
	print("QUARRY_MATCHED_VIEWS ",JSON.stringify(report));var f:=FileAccess.open(output.path_join("report.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	paused=false;lab.queue_free();await process_frame;await RenderingServer.frame_post_draw;quit(0 if views.all(func(q):return q.save_ok) else 1)
