extends RefCounted
## Isolated, explicit browser QA. Separate actual World3D draw only.
## Never calls game input, scene, scoring, camera, physics, or settings methods.
const MaterialWitness=preload("res://scripts/web_hard_impact_scope_review_qa.gd")
const TARGET_ID:="B0-SITE-07"
# Actual independently observed source legal carton contact center, not a spawned prop.
const SOURCE_CENTER:=Vector3(28.719635,139.30476,-.268119)
const SIZE:=Vector2i(960,540)
const SAMPLE_OFFSETS:=[0,1,3,6,9,12]
const MAX_IMAGE_BYTES:=2_000_000
const EVENTS:=["launch","career_launch_loadout","career_launch_energy","career_hit","score","career_light_carton_impact","audio_cue","impact_spectacle","impact_cinematic_enter","slow_motion_enter"]
var host:Node
var viewport:SubViewport
var camera:Camera3D
var pending:Dictionary={}
var first_hit:Dictionary={}
var last_pre:Dictionary={}
var rows:Array=[]
var events:Array=[]
var hit_draw:=-1
var target_draws:=0
var finished:=false
var started:=false
var did_launch:=false

func attach(node:Node)->void:
	if not OS.has_feature("web") or not "--web-material-contact-review" in OS.get_cmdline_user_args() or "--no-web-material-contact-review" in OS.get_cmdline_user_args():return
	if not bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('qa') === '1' && new URLSearchParams(location.search).get('material-contact-review') === '1'")):return
	host=node
	JavaScriptBridge.eval("window.__tireChaosMaterialContact={state:'waiting',rows:[],events:[]}")
	RenderingServer.frame_pre_draw.connect(_before_draw)
	RenderingServer.frame_post_draw.connect(_after_draw)

func _done(error:="")->void:
	if finished:return
	finished=true
	if RenderingServer.frame_pre_draw.is_connected(_before_draw):RenderingServer.frame_pre_draw.disconnect(_before_draw)
	if RenderingServer.frame_post_draw.is_connected(_after_draw):RenderingServer.frame_post_draw.disconnect(_after_draw)
	if is_instance_valid(viewport):
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		viewport.queue_free()
	var q:Dictionary={"state":"captured" if error.is_empty() else "red","error":error,"target":TARGET_ID,"source_center":LabTrace.vec(SOURCE_CENTER),"actual_first_hit":first_hit,"pre":last_pre,"rows":rows,"events":events,"actual_target_draws":target_draws,"capture_only_not_terminal":true}
	JavaScriptBridge.eval("window.__tireChaosMaterialContact="+JSON.stringify(q))

func capture_event(kind:String,run:int,data:Dictionary)->void:
	if finished or not is_instance_valid(host) or not kind in EVENTS:return
	var scene:=host.get_tree().current_scene
	if not is_instance_valid(scene) or not "biome" in scene or scene.biome!=0:return
	if kind=="career_launch_loadout":
		if started:_done("actual duplicate loadout in isolated contact review");return
		started=true
	if kind=="launch":
		if did_launch or not started:_done("actual missing loadout or duplicate launch in isolated contact review");return
		did_launch=true
	if not started:return
	if events.size()>=48:_done("actual selected event ledger overflow");return
	var record:Dictionary={"event":kind,"run_id":run,"tick":int(scene.tick),"physics_frame":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"data":data.duplicate(true)}
	events.append(record)
	if kind=="career_hit" and first_hit.is_empty():
		if str(data.get("target",""))!=TARGET_ID or str(data.get("evidence_type",""))!="solver_manifold" or float(data.get("evidence_ns",0.))<=0.:
			_done("actual first legal contact is not intended genuine solver carton");return
		first_hit=record.duplicate(true)

func _create_view(scene:Node)->void:
	viewport=SubViewport.new();viewport.name="MaterialContactInspectionViewport";viewport.size=SIZE
	host.add_child(viewport);viewport.world_3d=scene.get_viewport().find_world_3d()
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	camera=Camera3D.new();viewport.add_child(camera);camera.fov=55.;camera.near=.04;camera.far=1500.
	camera.make_current()

func _before_draw()->void:
	if finished or not did_launch or not is_instance_valid(host):return
	var scene:=host.get_tree().current_scene
	if not is_instance_valid(scene) or not "world" in scene or not "tire" in scene or not "career_hits" in scene or not "camera" in scene:return
	if scene.biome!=0 or not is_instance_valid(scene.tire) or not is_instance_valid(scene.camera):return
	if scene.state!="RUNNING":return
	if not is_instance_valid(viewport):
		if scene.tire.global_position.distance_to(SOURCE_CENTER)>8.:return
		_create_view(scene)
	var main:Viewport=scene.get_viewport()
	if main.get_camera_3d()!=scene.camera or viewport.get_camera_3d()!=camera or viewport.find_world_3d()!=main.find_world_3d():_done("actual inspection world/camera mismatch");return
	viewport.scaling_3d_mode=main.scaling_3d_mode;viewport.scaling_3d_scale=main.scaling_3d_scale;viewport.msaa_3d=main.msaa_3d;viewport.use_taa=main.use_taa;viewport.screen_space_aa=main.screen_space_aa
	camera.cull_mask=scene.camera.cull_mask
	var eye:=SOURCE_CENTER+Vector3(-1.9,1.3,1.9)
	eye.y=maxf(eye.y,float(scene.world.height(eye.x,eye.z))+1.05)
	camera.global_position=eye;camera.look_at(SOURCE_CENTER+Vector3(0.,.12,0.),Vector3.UP)
	pending={"process":Engine.get_process_frames(),"physics":Engine.get_physics_frames(),"tick":int(scene.tick),"camera":MaterialWitness.transform(camera.global_transform),"body":MaterialWitness.transform(scene.tire.global_transform)}

func _after_draw()->void:
	if finished or pending.is_empty() or not is_instance_valid(host) or not is_instance_valid(camera):return
	var scene:=host.get_tree().current_scene
	if not is_instance_valid(scene) or not is_instance_valid(scene.tire):_done("actual scene disappeared");return
	var process:=Engine.get_process_frames();var physics:=Engine.get_physics_frames()
	if pending.process!=process or pending.physics!=physics or pending.tick!=int(scene.tick) or pending.camera!=MaterialWitness.transform(camera.global_transform) or pending.body!=MaterialWitness.transform(scene.tire.global_transform):_done("actual pre/post-draw pose mismatch");return
	if scene.get_viewport().get_camera_3d()!=scene.camera or viewport.get_camera_3d()!=camera or viewport.find_world_3d()!=scene.get_viewport().find_world_3d():_done("actual inspection replaced game camera");return
	target_draws+=1
	if target_draws>180:_done("bounded actual acquired contact draw overflow");return
	var after:=not first_hit.is_empty()
	if after and hit_draw<0:hit_draw=target_draws
	var offset:=target_draws-hit_draw if after else -1
	var take:bool=(not after and (target_draws==1 or target_draws%4==0)) or (after and offset in SAMPLE_OFFSETS)
	if take:
		var w:Dictionary=MaterialWitness.snapshot(scene,camera)
		if w.is_empty() or bool(w.truncated):_done("actual material witness unavailable or truncated");return
		var image:=viewport.get_texture().get_image()
		if image==null or image.is_empty() or image.get_width()!=SIZE.x or image.get_height()!=SIZE.y:_done("actual inspection PNG source invalid");return
		var png:=image.save_png_to_buffer()
		if png.is_empty() or png.size()>MAX_IMAGE_BYTES or process!=Engine.get_process_frames() or physics!=Engine.get_physics_frames():_done("actual same-draw PNG bound failed");return
		var row:Dictionary={"actual_draw":target_draws,"offset_from_first_observed_hit":offset,"process_frame":process,"physics_frame":physics,"tick":int(scene.tick),"time_scale":Engine.time_scale,"actual_projection_camera":pending.camera,"actual_tire_framed":camera.is_position_in_frustum(scene.tire.global_position),"actual_source_center_framed":camera.is_position_in_frustum(SOURCE_CENTER),"actual_image_size":[SIZE.x,SIZE.y],"png":Marshalls.raw_to_base64(png),"witness":w}
		if after:rows.append(row)
		else:last_pre=row
	pending.clear()
	if after and offset==SAMPLE_OFFSETS[-1]:
		if last_pre.is_empty() or rows.size()!=SAMPLE_OFFSETS.size():_done("actual precontact and complete selected postcontact sequence required");return
		_done()
