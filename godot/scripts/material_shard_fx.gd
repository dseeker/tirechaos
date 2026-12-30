class_name MaterialShardFX
extends Node3D
## Medium-size decorative debris, not dust and not physical rigid fragments.
## Real solver/event callers only; closed, irregular, source-textured solid
## meshes tumble ballistically with a private deterministic RNG. No Body3D,
## no collision or score changes. Separate opt-in experimental tier.
const GROUP="material_contact_shards"
const WOOD=0
const METAL=1
const MINERAL=2
const RUBBER=3
const SOIL=4
const SOURCE_PATHS:Array[String]=[
	"res://assets/terrain/farm_wood_albedo.jpg",
	"res://assets/models/barrel_barrel_03_diff_1k.jpg",
	"res://assets/terrain/rock_ground_02_albedo.jpg",
	"res://assets/tires/tire_scan_color.jpg",
	"res://assets/terrain/grass_path_2_albedo.jpg"]
const MATERIAL_NAMES:Array[String]=["weathered wood splinter","torn barrel sheet","mineral stone chip","torn tire rubber","soil clod"]
const LIVE_CAP:=5
var batches:Array[MultiMeshInstance3D]=[]
var particles:Array[Dictionary]=[]
var age:=0.
var total_spawned:=0
var peak_visible:=0
var visible_count:=0
var max_extent:=0.
var min_extent:=INF
var actual_tumbled:=0
var source_kind:=0
var rolling:=false
var metrics:Dictionary={}
static func enabled()->bool:
	return ExperimentalFeatures.runtime_requested(&"material_shard_tier")

# Only confirmed hard-contact callsites may use the new scoped tier.
# Existing rolling/shared enabled() remains unchanged.
static func hard_impact_enabled()->bool:
	return enabled() or ImpactContactAtlas.scoped_impact_only_active()
static func _outline(variant:int)->PackedVector2Array:
	# Jagged, tapered and distinctly asymmetric silhouettes, no cuboids.
	match variant:
		0:return PackedVector2Array([Vector2(-.50,-.04),Vector2(-.28,-.43),Vector2(-.07,-.32),Vector2(.16,-.51),Vector2(.50,-.13),Vector2(.23,.12),Vector2(-.04,.47),Vector2(-.31,.25)])
		1:return PackedVector2Array([Vector2(-.50,.19),Vector2(-.16,-.49),Vector2(.05,-.22),Vector2(.43,-.38),Vector2(.50,.07),Vector2(.14,.37),Vector2(-.08,.24),Vector2(-.34,.49)])
		_:return PackedVector2Array([Vector2(-.50,-.26),Vector2(-.11,-.44),Vector2(.04,-.23),Vector2(.50,-.08),Vector2(.34,.30),Vector2(.05,.46),Vector2(-.13,.14),Vector2(-.36,.41)])
static func _material(kind:int)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_texture=load(SOURCE_PATHS[kind]) as Texture2D
	m.albedo_color=Color(1.,1.,1.)
	m.roughness=[.79,.65,.92,.89,.95][kind]
	m.metallic=.55 if kind==METAL else 0.
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	# No emission, no billboard, no transparency: a lit, rough solid.
	return m
static func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,kind:int,variant:int,dim:Vector3,facet:float)->void:
	var normal:Vector3=(b-a).cross(c-a).normalized()
	var center:Vector3=(a+b+c)/3.
	if normal.dot(center)<0.:
		var old:=b;b=c;c=old;normal=-normal
	var vertical:=absf(normal.y)>.45
	for point in [a,b,c]:
		# Wood grain in provider texture runs vertically, along shard length.
		var u:float=.15+.19*variant+(point.z/maxf(.001,dim.z))*.070
		if not vertical:u+=point.y/maxf(.001,dim.y)*.035
		var v:float=.38+point.x/maxf(.001,dim.x)*.22
		if kind not in [WOOD,RUBBER]:u=.21+variant*.19+point.x/maxf(.001,dim.x)*.12;v=.38+point.z/maxf(.001,dim.z)*.12+point.y/maxf(.001,dim.y)*.08
		st.set_normal(normal);st.set_uv(Vector2(u,v));st.set_color(Color(facet,facet,facet,1.));st.add_vertex(point)
static func solid_mesh(kind:int,variant:int,length:float)->ArrayMesh:
	var width:float=length*([.36,.42,.78,.35,.80][kind])*[.92,1.16,.83][variant]
	var thickness:float=length*([.105,.04,.57,.10,.53][kind])*[1.1,.8,1.0][variant]
	var dim:=Vector3(length,thickness,width)
	var outline:=_outline(variant);var top:=PackedVector3Array();var bottom:=PackedVector3Array()
	for i in outline.size():
		var p:Vector2=outline[i]
		var taper:=maxf(.14,1.-absf(p.x)*1.58) if kind in [WOOD,RUBBER,METAL] else .80
		var uneven:=1.+.23*sin(float(i)*2.1+variant*.8)
		top.append(Vector3(p.x*length,thickness*.5*taper*uneven,p.y*width))
		bottom.append(Vector3(p.x*length+thickness*.10*sin(i*1.7),-thickness*.45*taper*(2.-uneven),p.y*width*.91))
	var top_center:=Vector3(length*.025,thickness*.61,width*.027)
	var bottom_center:=Vector3(-length*.02,-thickness*.52,-width*.04)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in top.size():
		var j:=(i+1)%top.size()
		var tint:=.86+.12*sin(float(i)*1.9+variant)
		_triangle(st,top_center,top[i],top[j],kind,variant,dim,tint)
		_triangle(st,bottom_center,bottom[j],bottom[i],kind,variant,dim,.74+tint*.16)
		_triangle(st,top[i],bottom[i],bottom[j],kind,variant,dim,.76+tint*.20)
		_triangle(st,top[i],bottom[j],top[j],kind,variant,dim,.79+tint*.16)
	st.set_material(_material(kind))
	return st.commit()

static func spawn(parent:Node3D,point:Vector3,incoming:Vector3,kind:int,radius:float,energy:float,impulse:float,web:bool,budget:int,rolling_contact:=false)->Dictionary:
	if not enabled():return {}
	return _spawn_checked(parent,point,incoming,kind,radius,energy,impulse,web,budget,rolling_contact)
static func spawn_hard_impact(parent:Node3D,point:Vector3,incoming:Vector3,kind:int,radius:float,energy:float,impulse:float,web:bool,budget:int)->Dictionary:
	if not hard_impact_enabled():return {}
	return _spawn_checked(parent,point,incoming,kind,radius,energy,impulse,web,budget,false)
static func _spawn_checked(parent:Node3D,point:Vector3,incoming:Vector3,kind:int,radius:float,energy:float,impulse:float,web:bool,budget:int,rolling_contact:bool)->Dictionary:
	if impulse<=0. or not point.is_finite() or DisplayServer.get_name()=="headless" or budget<=0:return {}
	var f:=MaterialShardFX.new();parent.add_child(f);f.global_position=point
	# Cap whole game live batches; separate stage resets remove children.
	var live:Array[Node]=[]
	for n in parent.get_tree().get_nodes_in_group(GROUP):
		if not n.is_queued_for_deletion() and n is MaterialShardFX and n.rolling==rolling_contact:live.append(n)
	while live.size()>=(3 if rolling_contact else LIVE_CAP):live.pop_front().queue_free()
	f.add_to_group(GROUP);f.source_kind=clampi(kind,WOOD,SOIL);f.rolling=rolling_contact
	f._build(incoming,maxf(.05,radius),maxf(0.,energy),impulse,web,budget)
	return f.snapshot()

func _build(incoming:Vector3,radius:float,energy:float,impulse:float,web:bool,budget:int)->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=absi(hash([roundi(global_position.x*16.),roundi(global_position.y*16.),roundi(global_position.z*16.),roundi(impulse*8.),source_kind]))
	var force:=clampf(log(1.+energy)/log(15001.),.15,1.)
	var count:=mini(budget,roundi(lerpf(9.,28.,force)))
	if web:count=mini(count,14)
	if rolling:count=mini(budget,3 if web else 5)
	var base:=clampf(radius*(.11+.10*force),.018,.123)
	if source_kind==WOOD:base=clampf(radius*(.14+.13*force),.025,.135)
	if source_kind==RUBBER:base=clampf(radius*(.07+.075*force),.012,.084)
	if rolling:base=clampf(radius*(.035+.035*force),.013,.044)
	var dir:=Vector3(incoming.x,0.,incoming.z).normalized()
	if dir.length_squared()<.01:dir=Vector3.RIGHT
	var side:=Vector3.UP.cross(dir).normalized()
	for variant in 3:
		var amount:int=floori(float(count+2-variant)/3.)
		var node:=MultiMeshInstance3D.new()
		node.name="Solid "+MATERIAL_NAMES[source_kind]+" "+str(variant+1)
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=solid_mesh(source_kind,variant,base*[.77,1.,1.12][variant]);mm.instance_count=amount;mm.visible_instance_count=0
		node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node);batches.append(node)
		for j in amount:
			var scale:=rng.randf_range(.60,1.17)
			var extent:float=mm.mesh.get_aabb().size.length()*scale
			min_extent=minf(min_extent,extent);max_extent=maxf(max_extent,extent)
			var axis:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
			if axis.length_squared()<.01:axis=Vector3.UP
			var orientation:=Basis.from_euler(Vector3(rng.randf_range(-PI,PI),rng.randf_range(-PI,PI),rng.randf_range(-PI,PI)))
			var speed:=clampf(2.6+incoming.length()*.18+force*2.7,2.4,9.4)
			var velocity:Vector3=(dir*rng.randf_range(-.28,1.)+side*rng.randf_range(-1.,1.)+Vector3.UP*rng.randf_range(.40,.92))*speed
			if source_kind==WOOD:
				# Keep substantial splinters readable around the orbit instead
				# of shooting all of them out of the picture vertically.
				speed=clampf(2.4+incoming.length()*.09+force*1.5,2.4,6.2)
				velocity=(dir*rng.randf_range(-.45,.90)+side*rng.randf_range(-1.05,1.05)+Vector3.UP*rng.randf_range(.21,.62))*speed
			var life:=rng.randf_range(.72,1.18)
			if rolling:
				velocity=(-dir*rng.randf_range(.15,.55)+side*rng.randf_range(-.9,.9)+Vector3.UP*rng.randf_range(.32,.68))*clampf(1.+incoming.length()*.12,1.3,3.8)
				life=rng.randf_range(.24,.53)
			particles.append({"variant":variant,"p":Vector3(rng.randf_range(-.018,.018),rng.randf_range(.01,.055),rng.randf_range(-.018,.018)),"v":velocity,"axis":axis,"orientation":orientation,"spin":rng.randf_range(-12.,12.)+3.0,"scale":scale,"extent":extent,"life":life})
	total_spawned=particles.size()
	metrics={"kind":source_kind,"material":MATERIAL_NAMES[source_kind],"texture":SOURCE_PATHS[source_kind],"mesh_type":"ArrayMesh closed jagged solid","mesh_variants":batches.size(),"triangles_per_variant":32,"count":total_spawned,"max_extent_m":max_extent,"min_extent_m":min_extent,"radius_m":radius,"source_impulse_ns":impulse,"source_energy_j":energy,"rolling_contact":rolling,"shadow_casting":false,"physical_colliders":0,"visual_only":true,"emission":false,"opaque_rough_material":true}
	_process(0.)

func _process(delta:float)->void:
	age+=delta
	var cam:=get_viewport().get_camera_3d()
	var counts:=PackedInt32Array([0,0,0]);visible_count=0;actual_tumbled=0
	for q in particles:
		if age>=float(q.life):continue
		q.v+=Vector3.DOWN*9.82*delta;q.p+=Vector3(q.v)*delta
		var p:Vector3=q.p
		if p.y<-.50:continue
		var world_p:=global_position+p
		if is_instance_valid(cam):
			# No enormous near-lens block or off-camera budget. True fragments
			# remain everywhere; this only hides small decorative solids.
			if cam.global_position.distance_to(world_p)<maxf(.20,float(q.extent)*2.8) or cam.is_position_behind(world_p):continue
		var i:int=q.variant
		var mm:=batches[i].multimesh
		var spin:float=float(q.spin)*age
		var initial_orientation:Basis=q.orientation
		var spin_axis:Vector3=q.axis
		var basis:=Basis(spin_axis,spin)*initial_orientation
		basis=basis.scaled(Vector3.ONE*float(q.scale))
		mm.set_instance_transform(counts[i],Transform3D(basis,p));counts[i]+=1;visible_count+=1
		actual_tumbled+=int(absf(spin)>.08)
	for i in batches.size():batches[i].multimesh.visible_instance_count=counts[i]
	peak_visible=maxi(peak_visible,visible_count)
	if age>1.25:queue_free()
func snapshot()->Dictionary:
	var d:=metrics.duplicate(true);d["actual_visible"]=visible_count;d["actual_peak_visible"]=peak_visible;d["actual_tumbled"]=actual_tumbled
	return d
