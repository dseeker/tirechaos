extends Node3D
## Tiny independent actual engine proof; never used by product.
var responsive:=false
var baseline:=Vector2i.ZERO
var button:Button
var camera:Camera3D
var hits:=0
var frame:=0
var capture_key:Array=[]
var capture_epoch:=0
var stable_frames:=0
var readback:Array=[]
var readback_epoch:=-1
func vec(v:Vector2)->Array:return [v.x,v.y]
func size_i(v:Vector2i)->Array:return [v.x,v.y]
func _ready()->void:
	var win:=get_tree().root
	baseline=win.content_scale_size
	responsive=String(JavaScriptBridge.eval("new URLSearchParams(location.search).get('probe') || 'stock'"))=="responsive"
	var mesh:=MeshInstance3D.new();mesh.mesh=BoxMesh.new();add_child(mesh)
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#efad44");mesh.material_override=mat
	camera=Camera3D.new();add_child(camera);camera.position=Vector3(0,0,4);camera.look_at(Vector3.ZERO);camera.current=true
	var layer:=CanvasLayer.new();add_child(layer)
	button=Button.new();layer.add_child(button);button.position=Vector2(24,24);button.size=Vector2(120,52);button.text="ACTUAL HIT";button.pressed.connect(func():hits+=1)
func _capture_render_target(epoch:int)->void:
	await RenderingServer.frame_post_draw
	if epoch!=capture_epoch:return
	var win:=get_tree().root
	var rid:=RenderingServer.viewport_get_texture(win.get_viewport_rid())
	var img:=RenderingServer.texture_2d_get(rid)
	readback=vec(img.get_size()) if img!=null and not img.is_empty() else []
	readback_epoch=epoch
func _process(_dt:float)->void:
	frame+=1
	var win:=get_tree().root
	var backing:=DisplayServer.window_get_size()
	var ratio:=DisplayServer.screen_get_scale()
	if responsive and ratio>0.0 and backing.x>0 and backing.y>0:
		# Resize logical UI only; CANVAS_ITEMS keeps actual render target pixels.
		var desired:=Vector2i(roundi(float(backing.x)/ratio),roundi(float(backing.y)/ratio))
		if desired.x>=720 and desired.y>=400 and desired.x<=1600 and desired.y<=900 and win.content_scale_size!=desired:
			win.content_scale_size=desired
	var next_key:Array=[backing,win.content_scale_size]
	if capture_key!=next_key:
		capture_key=next_key;capture_epoch+=1;stable_frames=0;readback=[];readback_epoch=-1
	else:
		stable_frames+=1
		if stable_frames==4:call_deferred("_capture_render_target",capture_epoch)
	var v:=win.get_visible_rect()
	var xf:=win.get_final_transform()
	var r:=button.get_global_rect()
	var center:=camera.unproject_position(Vector3.ZERO)
	var status:Dictionary={"actual_web":OS.has_feature("web"),"renderer":RenderingServer.get_current_rendering_method(),"responsive":responsive,"baseline":size_i(baseline),"frame":frame,"logical":vec(v.size),"backing":size_i(backing),"ratio":ratio,"texture_metadata":vec(win.get_texture().get_size()),"render_readback":readback,"readback_epoch":readback_epoch,"capture_epoch":capture_epoch,"scaling_3d_scale":win.scaling_3d_scale,"content_scale_size":size_i(win.content_scale_size),"content_mode":win.content_scale_mode,"content_aspect":win.content_scale_aspect,"transform":[xf.x.x,xf.x.y,xf.y.x,xf.y.y,xf.origin.x,xf.origin.y],"camera_uv":vec((center-v.position)/v.size),"button":[r.position.x,r.position.y,r.size.x,r.size.y],"hits":hits}
	JavaScriptBridge.eval("window.__actualViewportProbe="+JSON.stringify(status))
