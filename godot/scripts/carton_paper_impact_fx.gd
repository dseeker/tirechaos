class_name CartonPaperImpactFX
extends Node3D
## Optional material-specific decorative paper only. Actual released carton
## RigidBody3D panels, shapes, masses, impulse, scoring and audio remain owned
## by the original career contact/release path. No new bodies or colliders.
const ID:=&"irish_carton_impact_paper_fx_review"
const GROUP:="actual_carton_paper_contact_shards"
const LIVE_CAP:=4
const BOARD_THICKNESS_M:=.0026
var batches:Array[MultiMeshInstance3D]=[]
var pieces:Array[Dictionary]=[]
var age:=0.
var metrics:Dictionary={}
var visible_count:=0
var peak_visible:=0
var visible_flutter:=0
static func enabled()->bool:
	return ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty() and ImpactContactAtlas.enabled() and MaterialShardFX.enabled()
static func outline(variant:int)->PackedVector2Array:
	match variant:
		0:return PackedVector2Array([Vector2(-.50,-.13),Vector2(-.31,-.44),Vector2(-.10,-.31),Vector2(.16,-.48),Vector2(.48,-.17),Vector2(.38,.25),Vector2(.13,.46),Vector2(-.28,.34)])
		1:return PackedVector2Array([Vector2(-.46,-.34),Vector2(-.09,-.46),Vector2(.08,-.29),Vector2(.44,-.37),Vector2(.49,.04),Vector2(.24,.43),Vector2(-.12,.30),Vector2(-.45,.19)])
		_:return PackedVector2Array([Vector2(-.50,-.15),Vector2(-.23,-.27),Vector2(-.06,-.48),Vector2(.31,-.32),Vector2(.48,.12),Vector2(.21,.46),Vector2(-.17,.23),Vector2(-.39,.43)])
static func _face_uv(p:Vector3,length:float,width:float)->Vector2:
	return Vector2(.5+p.x/length,.5+p.z/width)
static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,desired:Vector3,length:float,width:float,edge:bool,print_face:float)->void:
	var normal:Vector3=(b-a).cross(c-a).normalized()
	if normal.dot(desired)<0.:
		var old:=b;b=c;c=old;normal=-normal
	# Godot faces are clockwise, normal is still outward.
	var points:Array[Vector3]=[a,c,b]
	var edge_len:float=maxf(.0001,a.distance_to(b))
	for i in 3:
		var point:Vector3=points[i]
		var uv:=_face_uv(point,length,width)
		var source_uv:=Vector2(point.x,point.z)/.38
		if edge:
			uv=Vector2(0.,0.) if i==0 else (Vector2(0.,1.) if i==1 else Vector2(1.,0.))
			source_uv=Vector2(uv.x*edge_len,uv.y*BOARD_THICKNESS_M)/.38
		st.set_normal(normal);st.set_uv(uv);st.set_uv2(source_uv)
		st.set_color(Color(0. if edge else print_face,1. if edge else 0.,1.,1.))
		st.add_vertex(point)
static func paper_mesh(variant:int,length:float,seed:int)->ArrayMesh:
	var width:float=length*[.73,.90,.62][variant]
	var rim:=outline(variant)
	var top:=PackedVector3Array();var bottom:=PackedVector3Array()
	var half:=minf(BOARD_THICKNESS_M*.5,length*.08)
	for i in rim.size():
		var p:Vector2=rim[i]
		# A bent, asymmetric paper sail with an offset crease, not a cuboid.
		var bend:float=length*(.19*pow(absf(p.x+.10),1.2)+.13*p.y*sin(float(variant)+p.x*3.1)+.035*sin(float(i)*2.1+variant))
		top.append(Vector3(p.x*length,bend+half,p.y*width))
		bottom.append(Vector3(p.x*length,bend-half,p.y*width))
	var tc:=Vector3(-.06*length,half-.018*length,.035*width)
	var bc:=tc-Vector3.UP*half*2.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		var j: int=(i+1)%rim.size()
		_tri(st,tc,top[i],top[j],Vector3.UP,length,width,false,.55)
		_tri(st,bc,bottom[j],bottom[i],Vector3.DOWN,length,width,false,.10)
		var outward:=Vector3((rim[i].x+rim[j].x)*.5,0.,(rim[i].y+rim[j].y)*.5).normalized()
		_tri(st,top[i],bottom[i],top[j],outward,length,width,true,0.)
		_tri(st,top[j],bottom[i],bottom[j],outward,length,width,true,0.)
	st.set_material(CartonSurfaceArt.material(seed))
	st.generate_tangents()
	return st.commit()
static func plan(radius:float,energy:float,web:bool,budget:int)->Dictionary:
	var force:=clampf(log(1.+maxf(0.,energy))/log(15001.),.15,1.)
	var count:=mini(budget,roundi(lerpf(11.,23.,force)))
	if web:count=mini(count,14)
	return {"force":force,"count":maxi(0,count),"base_m":clampf(radius*(.27+.14*force),.026,.100),"cap_m":clampf(radius*.44,.040,.170)}
static func spawn(parent:Node3D,contact:Vector3,incoming:Vector3,radius:float,energy:float,impulse:float,web:bool,budget:int)->Dictionary:
	if not enabled() or not contact.is_finite() or not incoming.is_finite() or impulse<=0. or budget<=0 or DisplayServer.get_name()=="headless":return {}
	var p:=plan(radius,energy,web,budget)
	if int(p.count)<=0:return {}
	var f:Node3D=load("res://scripts/carton_paper_impact_fx.gd").new()
	var live:Array[Node]=[]
	for n in parent.get_tree().get_nodes_in_group(GROUP):
		if not n.is_queued_for_deletion():live.append(n)
	while live.size()>=LIVE_CAP:live.pop_front().queue_free()
	parent.add_child(f);f.global_position=contact;f.add_to_group(GROUP)
	f.call("_build",incoming,contact,maxf(.05,radius),maxf(0.,energy),impulse,p)
	return f.call("snapshot")
func _build(incoming:Vector3,contact:Vector3,radius:float,energy:float,impulse:float,p:Dictionary)->void:
	var rng:=RandomNumberGenerator.new()
	# Private event-local random sequence; no global/production legacy seed writes.
	rng.seed=absi(hash([roundi(contact.x*16.),roundi(contact.y*16.),roundi(contact.z*16.),roundi(impulse*8.),"paper"]))
	var force:float=p.force
	var count:int=p.count
	var direction:=Vector3(incoming.x,0.,incoming.z).normalized()
	if direction.length_squared()<.01:direction=Vector3.RIGHT
	var side:=Vector3.UP.cross(direction).normalized()
	var maximum:=0.;var minimum:=INF
	for variant in 3:
		var amount:=floori(float(count+2-variant)/3.)
		var node:=MultiMeshInstance3D.new();node.name="Actual paper tear "+str(variant+1)
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=paper_mesh(variant,float(p.base_m)*[.68,1.,1.25][variant],int(rng.randi_range(0,20000)))
		mm.instance_count=amount;mm.visible_instance_count=0;node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node);batches.append(node)
		for j in amount:
			var scale:=rng.randf_range(.66,1.14)
			var extent:float=mm.mesh.get_aabb().size.length()*scale
			if extent>float(p.cap_m):scale*=float(p.cap_m)/extent;extent=float(p.cap_m)
			maximum=maxf(maximum,extent);minimum=minf(minimum,extent)
			var axis:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
			if axis.length_squared()<.01:axis=Vector3.UP
			var orientation:=Basis.from_euler(Vector3(rng.randf_range(-PI,PI),rng.randf_range(-PI,PI),rng.randf_range(-PI,PI)))
			var speed:=clampf(1.65+incoming.length()*.10+force*1.6,1.8,5.3)
			var v:Vector3=(direction*rng.randf_range(-.34,.74)+side*rng.randf_range(-.86,.86)+Vector3.UP*rng.randf_range(.40,.92))*speed
			# Actual contact origin plus only paper-size jitter and clearance;
			# no spawning at an authored stage/camera position.
			var start:=direction*rng.randf_range(-.018,.018)+side*rng.randf_range(-.024,.024)+Vector3.UP*rng.randf_range(.025,.065)
			pieces.append({"variant":variant,"p":start,"v":v,"axis":axis,"orientation":orientation,"spin":rng.randf_range(-7.,7.)+2.,"phase":rng.randf_range(0.,TAU),"frequency":rng.randf_range(9.,19.),"scale":scale,"extent":extent,"life":rng.randf_range(.83,1.23),"basis":orientation.scaled(Vector3.ONE*scale),"visible":false})
	metrics={"kind":"actual_carton_paper","material":"torn curved kraft board","texture":CartonSurfaceArt.COLOR_MAP.resource_path,"normal_texture":CartonSurfaceArt.NORMAL_MAP.resource_path,"roughness_texture":CartonSurfaceArt.ROUGH_MAP.resource_path,"mesh_type":"ArrayMesh bent closed irregular paper","mesh_variants":batches.size(),"triangles_per_variant":32,"count":pieces.size(),"max_extent_m":maximum,"min_extent_m":minimum,"board_thickness_m":BOARD_THICKNESS_M,"radius_m":radius,"source_impulse_ns":impulse,"source_energy_j":energy,"actual_contact":[contact.x,contact.y,contact.z],"rolling_contact":false,"shadow_casting":false,"physical_colliders":0,"visual_only":true,"emission":false,"opaque_rough_material":true,"private_event_rng":true}
	_process(0.)
func _process(delta:float)->void:
	age+=delta
	var cam:=get_viewport().get_camera_3d()
	var counts:=PackedInt32Array([0,0,0]);visible_count=0;visible_flutter=0
	for q in pieces:
		q.visible=false
		if age>=float(q.life):continue
		var flutter:float=sin(float(q.phase)+age*float(q.frequency))
		var v:Vector3=q.v
		# Lightweight foil drag and gust/flutter, decorative only. Direction
		# inherited from actual hit and not targeted toward the camera.
		v+=(Vector3.DOWN*6.4+Vector3(q.axis)*flutter*1.8)*delta
		v*=exp(-1.65*delta);q.v=v;q.p+=v*delta
		var local:Vector3=q.p
		if local.y<-.42:continue
		var wp:=global_position+local
		if is_instance_valid(cam) and (cam.is_position_behind(wp) or cam.global_position.distance_to(wp)<maxf(.17,float(q.extent)*2.5)):continue
		var spin:float=float(q.spin)*age+.55*flutter
		var cross_axis:=Vector3(q.axis).cross(Vector3.UP).normalized()
		if cross_axis.length_squared()<.001:cross_axis=Vector3.RIGHT
		var orientation:Basis=q.orientation
		var basis:=Basis(cross_axis,.38*sin(float(q.phase)+age*float(q.frequency)*.72))*Basis(Vector3(q.axis),spin)*orientation
		basis=basis.scaled(Vector3.ONE*float(q.scale));q.basis=basis;q.visible=true
		var i:int=q.variant
		batches[i].multimesh.set_instance_transform(counts[i],Transform3D(basis,local));counts[i]+=1
		visible_count+=1;visible_flutter+=int(absf(flutter)>.15 and age>.015)
	for i in batches.size():batches[i].multimesh.visible_instance_count=counts[i]
	peak_visible=maxi(peak_visible,visible_count)
	if age>1.25:queue_free()
func snapshot()->Dictionary:
	var result:=metrics.duplicate(true)
	result["actual_visible"]=visible_count;result["actual_peak_visible"]=peak_visible;result["actual_fluttering"]=visible_flutter
	var view:=get_viewport().get_camera_3d()
	var max_bbox_px:=0.;var total_bbox_px:=0.
	if is_instance_valid(view):
		for q in pieces:
			if not bool(q.visible):continue
			var box:=batches[int(q.variant)].multimesh.mesh.get_aabb()
			var tr:=Transform3D(q.basis,global_position+Vector3(q.p))
			var minimum:=Vector2(INF,INF);var maximum:=Vector2(-INF,-INF);var valid:=true
			for i in 8:
				var point:=tr*box.get_endpoint(i)
				if view.is_position_behind(point):valid=false;break
				var screen:=view.unproject_position(point)
				minimum=minimum.min(screen);maximum=maximum.max(screen)
			if not valid:continue
			var area:float=maxf(0.,maximum.x-minimum.x)*maxf(0.,maximum.y-minimum.y)
			max_bbox_px=maxf(max_bbox_px,area);total_bbox_px+=area
	result["projected_piece_bbox_px2_max"]=max_bbox_px;result["projected_piece_bbox_px2_sum"]=total_bbox_px
	return result
