class_name StormRegion
extends Node3D
## Standalone regional terrain for Avalanche. The visible mesh is also the
## exact trimesh collider. All regional modifiers are gameplay physics, not
## camera-dependent or decorative scoring triggers.
const Summit=preload("res://scripts/storm_summit_terrain.gd")
const NAMES:=["FACTORY MELTDOWN","URBAN SPRAWL","MOUNTAIN PASS","BEACH BONANZA","COSMIC CHAOS"]
const PROFILES:=[
	{"angle":0.22,"gravity":1.0,"friction":0.78,"drag":0.05,"description":"Industrial demolition yard"},
	{"angle":0.19,"gravity":1.0,"friction":0.90,"drag":0.07,"description":"Street medians deflect rolling tires"},
	{"angle":0.29,"gravity":1.0,"friction":0.72,"drag":0.035,"description":"Kilometer-scale alpine catchments and open glacial valley"},
	{"angle":0.25,"gravity":1.0,"friction":0.64,"drag":0.18,"description":"Sand dunes and wet shoreline slow tires"},
	{"angle":0.30,"gravity":0.34,"friction":0.48,"drag":0.025,"description":"Orbital deck, low gravity and banked ramps"}
]
const X0:=-122.0
const X1:=108.0
const Z0:=-38.0
const Z1:=38.0
const MOUNTAIN_X0:=-570.0
const MOUNTAIN_X1:=510.0
const MOUNTAIN_Z0:=-150.0
const MOUNTAIN_Z1:=150.0
const MOUNTAIN_STEP:=3.0
static func bounds(index:int)->Rect2:
	if index==2 and Summit.enabled():return Rect2(Summit.X0,Summit.Z0,Summit.X1-Summit.X0,Summit.Z1-Summit.Z0)
	return Rect2(MOUNTAIN_X0,MOUNTAIN_Z0,MOUNTAIN_X1-MOUNTAIN_X0,MOUNTAIN_Z1-MOUNTAIN_Z0) if index==2 else Rect2(X0,Z0,X1-X0,Z1-Z0)

static func _mountain_raw(x:float,z:float)->float:
	# Two broad open catchments, a rolling shoulder and alluvial valley.
	# Every force is gravity/contact; no route spline, guide wall or boost.
	var base:float=-x*.265 if x<0.0 else -x*.205
	var branch:float=8.0*cos(z*.051+sin(x*.005)*.55)
	var broad:float=3.6*sin(z*.024-x*.012)
	var ridges:float=1.8*sin(x*.047+z*.035)+1.2*sin(x*.024-z*.081)
	var valley:float=2.2*sin(x*.014)*sin(z*.033)
	return base+branch+broad+ridges+valley

static func _mountain_height(x:float,z:float)->float:
	# Barycentric interpolation of the exact 3 m terrain mesh diagonal,
	# including arbitrary camera and target-placing positions.
	var u:float=(x-MOUNTAIN_X0)/MOUNTAIN_STEP
	var v:float=(z-MOUNTAIN_Z0)/MOUNTAIN_STEP
	var ix:float=floor(u)
	var iz:float=floor(v)
	var fx:=u-ix
	var fz:=v-iz
	var ax:=MOUNTAIN_X0+ix*MOUNTAIN_STEP
	var az:=MOUNTAIN_Z0+iz*MOUNTAIN_STEP
	var a:=_mountain_raw(ax,az)
	var b:=_mountain_raw(ax+MOUNTAIN_STEP,az)
	var c:=_mountain_raw(ax,az+MOUNTAIN_STEP)
	var d:=_mountain_raw(ax+MOUNTAIN_STEP,az+MOUNTAIN_STEP)
	return a+(b-a)*fx+(c-a)*fz if fx+fz<=1.0 else d+(c-d)*(1.0-fx)+(b-d)*(1.0-fz)

var region:=0
var headless:=false
var hazards: Array[StaticBody3D]=[]
var terrain: StaticBody3D
var summit_height_cache:=PackedFloat64Array()

static func height_for(index:int,x:float,z:=0.0) -> float:
	if index==2:return Summit.height(x,z) if Summit.enabled() else _mountain_height(x,z)
	# 230 × 76 metre continuous arena. Launch hillside, intermediate
	# transition and long downstream demolition terraces use one mesh.
	var a:float=PROFILES[index].angle
	if x>=-2.0:
		var d:=x+2.0
		var downhill:float=[.105,.10,.155,.095,.135][index]
		var y:float=-d*downhill
		# Rounded terrace changes, not scripted acceleration or walls.
		var e:=smoothstep(0.0,12.0,d)
		match index:
			0:return y+e*.29*sin(d*.21)
			1:return y+e*(.32*sin(d*.14)+.20*sin(z*.30))
			2:return y+e*(.70*sin(z*.18+x*.065)+.46*sin(x*.21))
			3:return y+e*(.48*sin(x*.19+z*.13)+.29*sin(z*.27))
			4:return y+e*(.50*sin(d*.12)+pow(absf(z)/38.0,2.0)*.62)
		return y
	var base:=(-2.0-x)*tan(a)
	var envelope:=smoothstep(0.0,7.0,-2.0-x)
	match index:
		1:return base+envelope*.26*sin(x*.13+z*.15)
		2:return base+envelope*(sin(z*0.24+x*0.09)*0.82+sin(z*0.12-x*0.19)*0.30)
		3:return base+envelope*(sin(x*0.35+z*0.16)*0.42+sin(z*0.27)*0.34)
		4:return base+envelope*pow(absf(z)/38.0,2.0)*1.5
	return base

func runtime_height(x:float,z:float)->float:
	if not summit_height_cache.is_empty() and not Summit.legacy_queries():return Summit.height_from_cache(summit_height_cache,x,z)
	return height_for(region,x,z)

func build(index:int,low_detail:bool) -> void:
	region=index
	headless=low_detail
	var material:=_surface_material()
	_build_geometry(material)
	_build_landmarks()
	_lighting()

func _surface_material()->Material:
	if region==0:
		var concrete:=ShaderMaterial.new()
		concrete.shader=preload("res://shaders/avalanche_yard.gdshader")
		for pair in [["aggregate_albedo","albedo"],["aggregate_normal","normal"],["aggregate_rough","roughness"]]:
			concrete.set_shader_parameter(pair[0],load("res://assets/terrain/rocks_ground_01_"+pair[1]+".jpg"))
		return concrete
	if region==1 or region==4:
		var s:=ShaderMaterial.new()
		s.shader=preload("res://shaders/storm_regional_surface.gdshader")
		s.set_shader_parameter("map_type",region)
		s.set_shader_parameter("scan",load("res://assets/terrain/rocks_ground_01_albedo.jpg"))
		s.set_shader_parameter("scan_normal",load("res://assets/terrain/rocks_ground_01_normal.jpg"))
		return s
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/storm_regional_surface.gdshader")
	mat.set_shader_parameter("map_type",region)
	mat.set_shader_parameter("scan",load("res://assets/terrain/rock_ground_albedo.jpg"))
	mat.set_shader_parameter("scan_normal",load("res://assets/terrain/rock_ground_normal.jpg"))
	mat.set_shader_parameter("grass",load("res://assets/terrain/short_grass_albedo.jpg"))
	if region==2:mat.set_shader_parameter("alpine_snow",load("res://assets/terrain/snow_02_albedo.jpg"))
	return mat

func _build_geometry(material:Material)->void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	# Uniform grid at 1 m resolution, with an explicit vertex at the ramp
	# transition. Physics and graphics share positions and triangle winding.
	var dimensions:=bounds(region)
	var step:=MOUNTAIN_STEP if region==2 else 1.0
	var nx:=roundi(dimensions.size.x/step)
	var nz:=roundi(dimensions.size.y/step)
	# Each real aligned summit vertex sampled once instead of repeatedly
	# interpolating four analytic heights for every shared triangle.
	summit_height_cache=Summit.build_height_cache() if region==2 and Summit.enabled() else PackedFloat64Array()
	var cached:=summit_height_cache
	for i in nx:
		for j in nz:
			var x:=dimensions.position.x+float(i)*step
			var z:=dimensions.position.y+float(j)*step
			var va:=Vector3(x,cached[i*(nz+1)+j] if not cached.is_empty() else height_for(region,x,z),z)
			var vb:=Vector3(x+step,cached[(i+1)*(nz+1)+j] if not cached.is_empty() else height_for(region,x+step,z),z)
			var vc:=Vector3(x,cached[i*(nz+1)+j+1] if not cached.is_empty() else height_for(region,x,z+step),z+step)
			var vd:=Vector3(x+step,cached[(i+1)*(nz+1)+j+1] if not cached.is_empty() else height_for(region,x+step,z+step),z+step)
			for v in [va,vb,vc,vb,vd,vc]:
				st.set_uv(Vector2(v.x,v.z)*0.33)
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	st.generate_tangents()
	var mesh:=st.commit()
	terrain=StaticBody3D.new()
	terrain.name="RegionalTerrain"
	terrain.collision_layer=1
	terrain.collision_mask=0
	var pm:=PhysicsMaterial.new()
	pm.friction=PROFILES[region].friction
	pm.bounce=0.07
	terrain.physics_material_override=pm
	var shape:=CollisionShape3D.new()
	shape.shape=mesh.create_trimesh_shape()
	terrain.add_child(shape)
	var visual:=MeshInstance3D.new()
	visual.mesh=mesh
	terrain.add_child(visual)
	add_child(terrain)
	if region==2:
		if not headless:_mountain_horizon(material)
		return
	# Exterior apron and retaining structure match the expanded silhouette.
	# Outside the actual surface these are deliberately render-only.
	var base:=LabArena.material(Color("#656b62") if region!=3 else Color("#a79365"),0.08,0.87)
	if region!=4:
		_box(Vector3(290,.6,160),Vector3(-7,-22,0),base,false)
		for i in 23:
			var x:float=X0+5.0+float(i)*10.0
			var h:=height_for(region,x)-.75+22.0
			if h>0.0:_box(Vector3(10,h,75),Vector3(x,-22+h*.5,0),base,false)
	else:
		var metal:=LabArena.material(Color("#26394c"),.6,.4)
		for i in 23:
			var x:float=X0+5.0+float(i)*10.0
			_box(Vector3(10,.9,75),Vector3(x,height_for(region,x)-1.0,0),metal,false)

func _scenic_height(x:float,z:float)->float:
	var b:=bounds(2)
	var bx:=clampf(x,b.position.x,b.end.x)
	var bz:=clampf(z,b.position.y,b.end.y)
	var d:=Vector2(x-bx,z-bz).length()
	# The edge is continuous with the physical terrain before a visible
	# ravine falls away; far rocky crests are purely horizon scenery.
	var cliff:=50.0*smoothstep(0.0,45.0,d)
	var hills:float=(68.0+38.0*sin(x*.008+z*.004)+24.0*sin(x*.018-z*.011)+12.0*sin(x*.041+z*.035)+d*.095)*smoothstep(80.0,230.0,d)
	return (Summit.raw(bx,bz) if Summit.enabled() else _mountain_raw(bx,bz))-cliff+hills

func _mountain_horizon(material:Material)->void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	# Four-sided large visual terrain ring, no collision outside the
	# separately authored real arena. Shared boundary vertices every 30m.
	const OUTER_X0:=-1470.0
	const OUTER_Z0:=-1050.0
	const STEP:=30.0
	for i in 98:
		for j in 70:
			var x:=OUTER_X0+float(i)*STEP
			var z:=OUTER_Z0+float(j)*STEP
			var bnd:=bounds(2)
			if x>=bnd.position.x and x<bnd.end.x and z>=bnd.position.y and z<bnd.end.y:continue
			var a:=Vector3(x,_scenic_height(x,z),z)
			var b:=Vector3(x+STEP,_scenic_height(x+STEP,z),z)
			var c:=Vector3(x,_scenic_height(x,z+STEP),z+STEP)
			var d:=Vector3(x+STEP,_scenic_height(x+STEP,z+STEP),z+STEP)
			for v in [a,b,c,b,d,c]:
				st.set_uv(Vector2(v.x,v.z)*.33);st.add_vertex(v)
	st.index();st.generate_normals();st.generate_tangents()
	var mesh:=MeshInstance3D.new();mesh.mesh=st.commit()
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)

func _box(size:Vector3,pos:Vector3,mat:Material,hazard:bool)->Node3D:
	var n:Node3D
	if hazard:
		var body:=StaticBody3D.new()
		body.collision_layer=1
		body.collision_mask=0
		var shape:=CollisionShape3D.new()
		var boxshape:=BoxShape3D.new()
		boxshape.size=size
		shape.shape=boxshape
		body.add_child(shape)
		var pm:=PhysicsMaterial.new()
		pm.friction=PROFILES[region].friction
		pm.bounce=0.32 if region==4 else 0.12
		body.physics_material_override=pm
		hazards.append(body)
		n=body
	else:n=Node3D.new()
	n.position=pos
	n.add_child(LabArena.decoration(size,Vector3.ZERO,mat))
	add_child(n)
	return n

func _boulder(p:Vector3,scale_:float)->void:
	var body:=StaticBody3D.new()
	body.collision_layer=1
	body.collision_mask=0
	body.position=p
	var shape:=CollisionShape3D.new()
	var stone:=SphereShape3D.new()
	stone.radius=scale_*0.53
	shape.shape=stone
	body.add_child(shape)
	if not headless:
		var prop:Node3D=load("res://assets/models/boulder.glb").instantiate()
		prop.scale=Vector3.ONE*scale_
		prop.position.y=-scale_*0.20
		body.add_child(prop)
	add_child(body)
	hazards.append(body)

var rock_shapes:Array[Dictionary]=[]
func _collect_rock(n:Node3D,origin:Transform3D)->void:
	var t:=origin*n.transform
	if n is MeshInstance3D and n.mesh!=null:
		var hull:ConvexPolygonShape3D=(n as MeshInstance3D).mesh.create_convex_shape(true,true)
		if hull!=null:
			var baked:=PackedVector3Array()
			for p in hull.points:baked.append(t*p)
			rock_shapes.append({"points":baked})
	for c in n.get_children():
		if c is Node3D:_collect_rock(c,t)

func _mountain_rock(p:Vector3,scale_:float)->void:
	var scene:PackedScene=load("res://assets/models/boulder.glb")
	if rock_shapes.is_empty():
		var fixture:Node3D=scene.instantiate()
		_collect_rock(fixture,Transform3D.IDENTITY)
		fixture.free()
	var body:=StaticBody3D.new()
	body.position=p
	body.rotation.y=TAU*float(absf(sin(p.x*.174+p.z*.258)))
	body.collision_layer=1;body.collision_mask=0
	for entry in rock_shapes:
		var sh:=CollisionShape3D.new()
		var hull:=ConvexPolygonShape3D.new()
		var pts:=PackedVector3Array()
		for q in entry.points:pts.append(q*scale_)
		hull.points=pts;sh.shape=hull;body.add_child(sh)
	if not headless:
		var prop:Node3D=scene.instantiate();prop.scale*=scale_;body.add_child(prop)
		WebProfile.optimize_visual_tree(prop,900,true)
	add_child(body);hazards.append(body)

func _kilometer_landmarks()->void:
	# Real uneven scattered rock deflectors. Seats favor valley margins
	# while the broad mountain allows unrestricted lateral divergence.
	var rand:=RandomNumberGenerator.new();rand.seed=41133
	for i in 69:
		var x:float=-370.0+float(i%23)*36.0+rand.randf_range(-6,6)
		var z:float=[-97.0,98.0,0.0][i/23]+rand.randf_range(-16,16)
		_mountain_rock(Vector3(x,height_for(2,x,z)-.35,z),rand.randf_range(1.6,4.2))
	# Extra rocky shoulders outside launch area, actual collision geometry.
	for i in 20:
		var x:float=-380+float(i)*43.0
		var z:float=(-1.0 if i%2==0 else 1.0)*(58.0+rand.randf_range(-12,12))
		_mountain_rock(Vector3(x,height_for(2,x,z)-.20,z),rand.randf_range(1.3,3.8))
	if Summit.enabled():
		for i in 16:
			var x:float=-490.+float(i%8)*58.
			var z:float=(-1. if i<8 else 1.)*(92.+rand.randf_range(-18.,18.))
			_mountain_rock(Vector3(x,height_for(2,x,z)-.35,z),rand.randf_range(1.7,4.2))
	if not headless:
		for side in [-1,1]:
			for i in (66 if Summit.enabled() else 50):
				var x:float=bounds(2).position.x+float(i)*22.0
				var z:float=side*(bounds(2).end.y+15.0+float(i%5)*6.0)
				var tree:Node3D=load("res://assets/models/pine.glb").instantiate()
				tree.scale=Vector3.ONE*(1.4+float(i%4)*.3)
				tree.position=Vector3(x,height_for(2,x,z),z)
				add_child(tree)
				WebProfile.optimize_visual_tree(tree,1200,true)
			# Distant genuine terrain silhouettes; no in-bounds impostors.
			for i in 12:
				var x:float=bounds(2).position.x+20.+float(i)*90.0
				var z:float=side*(bounds(2).end.y+35.0+float(i%3)*16.0)
				var stone:Node3D=load("res://assets/models/boulder.glb").instantiate()
				stone.scale=Vector3.ONE*(18.0+float(i%3)*5.0)
				stone.position=Vector3(x,height_for(2,x,z)-6.0,z)
				add_child(stone)
				WebProfile.optimize_visual_tree(stone,900,true)

func _build_landmarks()->void:
	if region==2:
		_kilometer_landmarks()
		return
	var stone:=LabArena.material(Color("#777d81"),0.05,0.9)
	var dark:=LabArena.material(Color("#3a4655"),0.4,0.63)
	match region:
		0:
			var rust:=LabArena.material(Color("#995e43"),.25,.79)
			var yellow:=LabArena.material(Color("#dca13c"),.2,.7)
			for i in 12:
				var x:float=-106+i*17.0
				for sign in [-1,1]:
					var z:float=sign*42.0
					_box(Vector3(.35,5,.35),Vector3(x,height_for(region,x,z)+2.5,z),dark,false)
					_box(Vector3(11,.16,.18),Vector3(x,height_for(region,x,z)+5,z),yellow,false)
					_box(Vector3(9,3.2,5),Vector3(x,height_for(region,x,z)+1.2,sign*49.0),rust,false)
			for i in 6:
				var x:float=-38+i*17.0
				var z:float=-12+float(i%3)*12
				_box(Vector3(1.7,.32,2.3),Vector3(x,height_for(region,x,z)+.12,z),dark,true)
		1:
			# City streets with low, real staggered median islands and
			# road markings. The launch lane remains open around them.
			for i in 6:
				var x:float=-17.0+i*2.35
				var z:float=-12.0+float(i%3)*12.0
				var curb:=_box(Vector3(1.7,0.32,2.65),Vector3(x,height_for(region,x,z)+0.10,z),stone,true)
				curb.rotation.y=0.3 if i%2==0 else -0.3
			for side in [-1,1]:
				for i in 10:
					var x:float=-60.0+i*11.0
					var h:float=4.5+float(i%4)*2.1
					var facade:=LabArena.material(Color("#77818a") if i%2==0 else Color("#81705e"),0.05,0.83)
					_box(Vector3(8.7,h,7.8),Vector3(x,height_for(region,x,side*45.0)+h*.5-.4,side*45.0),facade,false)
					if not headless:
						for floor_no in int(h/1.8):
							for j in 4:
								_box(Vector3(1.30,1.05,0.065),Vector3(x-3.05+j*2.0,height_for(region,x,side*45.0)+.95+floor_no*1.6,side*41.07),dark,false)
		2:
			for i in 9:
				var x:float=-19.0+float(i%3)*5.0
				var z:float=-17.0+float(i)*4.2
				_boulder(Vector3(x,height_for(region,x,z)+0.36,z),0.8+float(i%3)*0.18)
			if not headless:
				for side in [-1,1]:
					for i in 15:
						var x:float=-62.0+i*7.1
						var z:float=side*(43.0+float(i%4)*2.65)
						var tree:Node3D=load("res://assets/models/pine.glb").instantiate()
						tree.scale=Vector3.ONE*(0.62+float(i%4)*0.14)
						tree.position=Vector3(x,height_for(region,x,z),z)
						add_child(tree)
				for i in 8:
					var x:float=-60.0+i*16.0
					var rock:=_box(Vector3(13.0,8.0+float(i%3)*2.0,15.0),Vector3(x,height_for(region,x,-52.0)+2.8,-52.0),stone,false)
					rock.rotation=Vector3(0.06*i,0.3*i,0.15)
		3:
			# Rocky drift barriers and wet shoreline beyond the target field.
			for i in 5:
				var x:float=-12.0+float(i%2)*4.8
				var z:float=-16.0+i*8.0
				_boulder(Vector3(x,height_for(region,x,z)+0.27,z),0.65)
			var water:=StandardMaterial3D.new()
			water.albedo_color=Color("#3c7d91")
			water.metallic=0.35
			water.roughness=0.26
			var deck:=LabArena.material(Color("#bba37d"),0,0.85)
			for side in [-1,1]:
				for i in 12:
					var x:float=-111.0+float(i)*19.0
					_box(Vector3(19,.10,24),Vector3(x,height_for(region,x,side*38.0)-1.0,side*51.0),water,false)
				for i in 6:
					var x:float=-10.0+i*10.0
					_box(Vector3(2.2,0.38,1.35),Vector3(x,height_for(region,x,side*42.0)+.15,side*42.0),deck,false)
		4:
			var neon:=StandardMaterial3D.new()
			neon.albedo_color=Color("#3d95a8")
			neon.emission_enabled=true
			neon.emission=Color("#2a9fae")
			neon.emission_energy_multiplier=1.6
			for i in 7:
				var x:float=-19.0+float(i%3)*5.0
				var z:float=-15.0+i*5.0
				var bumper:=_box(Vector3(1.8,0.30,1.75),Vector3(x,height_for(region,x,z)+0.1,z),dark,true)
				bumper.rotation.z=0.18
			for side in [-1,1]:
				for i in 13:
					var x:float=-62.0+i*8.5
					_box(Vector3(6.5,0.10,0.12),Vector3(x,height_for(region,x)+0.05,side*39.0),neon,false)
					if i%2==0:_box(Vector3(2.5,3.8,3.0),Vector3(x,height_for(region,x)+1.5,side*43.0),dark,false)
			if not headless:
				var planet:=MeshInstance3D.new()
				var sphere:=SphereMesh.new()
				sphere.radius=24.0
				sphere.height=48.0
				planet.mesh=sphere
				planet.material_override=LabArena.material(Color("#576e9d"),0.12,0.8)
				planet.position=Vector3(75,35,-115)
				add_child(planet)

	# Second and third sections carry physical terrain hazards; sparse
	# placement leaves independent channels for the rolling storm.
	for i in 7:
		var x:float=17.0+float(i)*11.0
		var z:float=(-1.0 if i%2==0 else 1.0)*(17.0+float(i%3)*4.0)
		var y:=height_for(region,x,z)
		match region:
			0:_box(Vector3(2.4,.48,1.9),Vector3(x,y+.20,z),dark,true)
			1:_box(Vector3(5.2,.45,1.4),Vector3(x,y+.20,z),stone,true)
			2:_boulder(Vector3(x,y+.55,z),1.25)
			3:_boulder(Vector3(x,y+.32,z),.75)
			4:
				var bank:=_box(Vector3(3.2,.4,2.4),Vector3(x,y+.16,z),dark,true)
				bank.rotation.z=.12
	# Scenic silhouettes along the entire expanded corridor.
	if not headless:
		for i in 9:
			var x:float=5+float(i)*11.0
			for side in [-1,1]:
				var z:float=side*43.0
				var y:=height_for(region,x,z)
				match region:
					1:
						var h:float=7.0+float(i%4)*4.0
						_box(Vector3(9,h,8),Vector3(x,y+h*.5,z),stone,false)
					2:
						var tree:Node3D=load("res://assets/models/pine.glb").instantiate()
						tree.scale=Vector3.ONE*(.85+float(i%3)*.2)
						tree.position=Vector3(x,y,z);add_child(tree)
					3:_box(Vector3(8,.12,18),Vector3(x,y-.8,z+side*7.0),LabArena.material(Color("#3c7d91"),.12,.28),false)
					4:_box(Vector3(4,4+float(i%3)*2,4),Vector3(x,y+2,z),dark,false)

func surface_drag(p:Vector3)->float:
	var amount:float=PROFILES[region].drag
	if region==3 and p.x>0.0 and absf(p.z)>12.5:
		return 0.95
	if region==2 and absf(p.z)>(140.0 if Summit.enabled() else 105.0):
		return .12
	return amount

func _lighting()->void:
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	var sky:=Sky.new()
	if region==4:
		var material:=ProceduralSkyMaterial.new()
		material.sky_top_color=Color("#080b1b")
		material.sky_horizon_color=Color("#131b32")
		material.ground_horizon_color=Color("#151e36")
		material.ground_bottom_color=Color("#090d1c")
		sky.sky_material=material
	else:
		var pano:=PanoramaSkyMaterial.new()
		pano.panorama=load("res://assets/skies/"+("snow_field_puresky.hdr" if region==2 else "table_mountain_1_puresky.hdr"))
		sky.sky_material=pano
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.background_energy_multiplier=0.7
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=0.38 if region==2 else 0.58
	env.ambient_light_sky_contribution=0.7
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled=not headless
	env.ssao_radius=1.5
	if region!=4:
		env.fog_enabled=true
		env.fog_density=.00032 if region==2 else .0007
		env.fog_light_color=Color("#9eb4c2")
		if region==2:env.fog_sky_affect=.20
	world.environment=env
	var exposure:=CameraAttributesPhysical.new()
	exposure.exposure_aperture=8.0
	exposure.exposure_shutter_speed=500.0
	exposure.exposure_sensitivity=100.0
	world.camera_attributes=exposure
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-29 if region==2 else -36,-125,0)
	sun.light_intensity_lux=60000.0
	sun.light_temperature=5400.0
	sun.shadow_enabled=not headless
	sun.directional_shadow_max_distance=110
	add_child(sun)
	if region==2:
		WebProfile.apply_environment(world,Color("#cfd8e2"),.30)
		WebProfile.apply_sun(sun,Color("#fff6e3"),.80)
		if WebProfile.compatibility():
			env.background_energy_multiplier=.58
			env.tonemap_exposure=.88
	else:
		WebProfile.apply_environment(world)
		WebProfile.apply_sun(sun)
