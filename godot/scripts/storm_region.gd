class_name StormRegion
extends Node3D
## Standalone regional terrain for Avalanche. The visible mesh is also the
## exact trimesh collider. All regional modifiers are gameplay physics, not
## camera-dependent or decorative scoring triggers.
const NAMES:=["FACTORY MELTDOWN","URBAN SPRAWL","MOUNTAIN PASS","BEACH BONANZA","COSMIC CHAOS"]
const PROFILES:=[
	{"angle":0.22,"gravity":1.0,"friction":0.78,"drag":0.05,"description":"Industrial demolition yard"},
	{"angle":0.19,"gravity":1.0,"friction":0.90,"drag":0.07,"description":"Street medians deflect rolling tires"},
	{"angle":0.29,"gravity":1.0,"friction":0.72,"drag":0.12,"description":"Undulating alpine rock and boulder deflection"},
	{"angle":0.25,"gravity":1.0,"friction":0.64,"drag":0.18,"description":"Sand dunes and wet shoreline slow tires"},
	{"angle":0.30,"gravity":0.34,"friction":0.48,"drag":0.025,"description":"Orbital deck, low gravity and banked ramps"}
]
const X0:=-69.0
const X1:=46.0
const Z0:=-24.0
const Z1:=24.0
var region:=0
var headless:=false
var hazards: Array[StaticBody3D]=[]
var terrain: StaticBody3D

static func height_for(index:int,x:float,z:=0.0) -> float:
	var a:float=PROFILES[index].angle
	var base:=maxf(0.0,(-2.0-x)*tan(a))
	if x>=-2.0:return 0.0
	var envelope:=smoothstep(0.0,7.0,-2.0-x)
	match index:
		2:
			return maxf(0.0,base+envelope*(sin(z*0.24+x*0.09)*0.82+sin(z*0.12-x*0.19)*0.30))
		3:
			return maxf(0.0,base+envelope*(sin(x*0.35+z*0.16)*0.42+sin(z*0.27)*0.34))
		4:
			return maxf(0.0,base+envelope*pow(absf(z)/24.0,2.0)*1.5)
	return base

func build(index:int,low_detail:bool) -> void:
	region=index
	headless=low_detail
	var material:=_surface_material()
	_build_geometry(material)
	_build_landmarks()
	_lighting()

func _surface_material()->Material:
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
	return mat

func _build_geometry(material:Material)->void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	# Uniform grid at 1 m resolution, with an explicit vertex at the ramp
	# transition. Physics and graphics share positions and triangle winding.
	const NX:=115
	const NZ:=48
	for i in NX:
		for j in NZ:
			var x:=X0+float(i)
			var z:=Z0+float(j)
			var va:=Vector3(x,height_for(region,x,z),z)
			var vb:=Vector3(x+1.0,height_for(region,x+1.0,z),z)
			var vc:=Vector3(x,height_for(region,x,z+1.0),z+1.0)
			var vd:=Vector3(x+1.0,height_for(region,x+1.0,z+1.0),z+1.0)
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
	var base:=LabArena.material(Color("#656b62") if region!=3 else Color("#a79365"),0.08,0.87)
	if region!=4:
		_box(Vector3(185,0.6,130),Vector3(-19,-0.83,0),base,false)
		# Solid-looking embankment from region terrain to surroundings;
		# these are exterior visuals, not a second hidden collision mesh.
		for i in 12:
			var x:float=-65.0+i*5.5
			var h:=height_for(region,x)-0.6
			if h>0.0:_box(Vector3(5.5,h,46.8),Vector3(x,h*0.5-0.65,0),base,false)
	else:
		var metal:=LabArena.material(Color("#26394c"),0.60,0.4)
		_box(Vector3(114,0.9,48),Vector3(-11.5,-1.15,0),metal,false)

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

func _build_landmarks()->void:
	var stone:=LabArena.material(Color("#777d81"),0.05,0.9)
	var dark:=LabArena.material(Color("#3a4655"),0.4,0.63)
	match region:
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
					_box(Vector3(8.7,h,7.8),Vector3(x,h*0.5-0.4,side*30),facade,false)
					if not headless:
						for floor_no in int(h/1.8):
							for j in 4:
								_box(Vector3(1.30,1.05,0.065),Vector3(x-3.05+j*2.0,0.35+floor_no*1.6+0.6,side*26.07),dark,false)
		2:
			for i in 9:
				var x:float=-19.0+float(i%3)*5.0
				var z:float=-17.0+float(i)*4.2
				_boulder(Vector3(x,height_for(region,x,z)+0.36,z),0.8+float(i%3)*0.18)
			if not headless:
				for side in [-1,1]:
					for i in 15:
						var x:float=-62.0+i*7.1
						var z:float=side*(26.0+float(i%4)*2.65)
						var tree:Node3D=load("res://assets/models/pine.glb").instantiate()
						tree.scale=Vector3.ONE*(0.62+float(i%4)*0.14)
						tree.position=Vector3(x,0,z)
						add_child(tree)
				for i in 8:
					var x:float=-60.0+i*16.0
					var rock:=_box(Vector3(13.0,8.0+float(i%3)*2.0,15.0),Vector3(x,2.8,-45.0),stone,false)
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
				_box(Vector3(175,0.10,42),Vector3(-11,-0.39,side*46),water,false)
				for i in 6:
					var x:float=-10.0+i*10.0
					_box(Vector3(2.2,0.38,1.35),Vector3(x,0.15,side*27),deck,false)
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
					_box(Vector3(6.5,0.10,0.12),Vector3(x,height_for(region,x)+0.05,side*22.6),neon,false)
					if i%2==0:_box(Vector3(2.5,3.8,3.0),Vector3(x,height_for(region,x)+1.5,side*27.5),dark,false)
			if not headless:
				var planet:=MeshInstance3D.new()
				var sphere:=SphereMesh.new()
				sphere.radius=24.0
				sphere.height=48.0
				planet.mesh=sphere
				planet.material_override=LabArena.material(Color("#576e9d"),0.12,0.8)
				planet.position=Vector3(75,35,-115)
				add_child(planet)

func surface_drag(p:Vector3)->float:
	var amount:float=PROFILES[region].drag
	if region==3 and p.x>0.0 and absf(p.z)>12.5:
		return 0.95
	if region==2 and p.x<-2.0 and absf(p.z)>14.0:
		return 0.25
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
	env.ambient_light_energy=0.58
	env.ambient_light_sky_contribution=0.7
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled=not headless
	env.ssao_radius=1.5
	if region!=4:
		env.fog_enabled=true
		env.fog_density=0.0012 if region==2 else 0.0007
		env.fog_light_color=Color("#9eb4c2")
	world.environment=env
	var exposure:=CameraAttributesPhysical.new()
	exposure.exposure_aperture=8.0
	exposure.exposure_shutter_speed=500.0
	exposure.exposure_sensitivity=100.0
	world.camera_attributes=exposure
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36,-125,0)
	sun.light_intensity_lux=60000.0
	sun.light_temperature=5400.0
	sun.shadow_enabled=not headless
	sun.directional_shadow_max_distance=110
	add_child(sun)
	WebProfile.apply_environment(world)
	WebProfile.apply_sun(sun)
