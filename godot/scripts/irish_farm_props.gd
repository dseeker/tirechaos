class_name IrishFarmProps
extends Node3D
## Irish Meadows only. Scanned six-stone variants, solid weathered timber,
## actual dry-stack collision compounds and bounded physically liberated
## capstones/rails. No new score targets or boundary walls.
# Short, open-ended remnants running approximately down the fall line,
# entirely out on separate flanks. x=start, y=side z, z=length in metres.
const WALL_SITES: Array[Vector3]=[Vector3(32,-48,5.0),Vector3(61,47,5.5),Vector3(88,-54,4.0)]
const SHELTER_SITES: Array[Vector2]=[Vector2(5,-14),Vector2(36,19),Vector2(66,-29)]
var world: Node3D
var stone_meshes: Array[Mesh]=[]
var web_base_batches:Dictionary={}
var web_base_render_count:=0
var stone_hulls: Array[PackedVector3Array]=[]
var wood: StandardMaterial3D
var wood_end: StandardMaterial3D
var barrel_metal: StandardMaterial3D
var roof: ShaderMaterial
var rng:=RandomNumberGenerator.new()
var sections: Dictionary={}
var body_sections: Dictionary={}
var static_stones:=0
var loose_stones:=0
var rail_count:=0
var shelter_count:=0
var destructible_count:=0
var rock_triangle_count:=0

func configure(w:Node3D)->void:
	world=w
	rng.seed=77191
	wood=LabArena.material(Color(0.78,0.80,0.77),0,0.85)
	wood.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	wood.albedo_texture=load("res://assets/terrain/farm_wood_albedo.jpg")
	wood.normal_enabled=true
	wood.normal_texture=load("res://assets/terrain/farm_wood_normal.jpg")
	wood.normal_scale=0.8
	wood.roughness_texture=load("res://assets/terrain/farm_wood_roughness.jpg")
	wood.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	wood_end=wood.duplicate() as StandardMaterial3D
	wood_end.albedo_color=Color(0.70,0.61,0.50)
	barrel_metal=LabArena.material(Color.WHITE,0.65,0.62)
	barrel_metal.albedo_texture=load("res://assets/models/barrel_barrel_03_diff_1k.jpg")
	barrel_metal.normal_enabled=true
	barrel_metal.normal_texture=load("res://assets/models/barrel_barrel_03_nor_gl_1k.jpg")
	barrel_metal.roughness_texture=load("res://assets/models/barrel_barrel_03_arm_1k.jpg")
	barrel_metal.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	barrel_metal.metallic_texture=barrel_metal.roughness_texture
	barrel_metal.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	roof=ShaderMaterial.new()
	roof.shader=preload("res://shaders/farm_roof.gdshader")
	var model:Node=load("res://assets/models/farm_wall_stones.glb").instantiate()
	var found:=model.find_children("*","MeshInstance3D",true,false)
	found.sort_custom(func(a,b):return str(a.name)<str(b.name))
	for visual in found:
		var mesh:Mesh=visual.mesh
		if mesh==null:continue
		stone_meshes.append(mesh)
		var hull:=mesh.create_convex_shape(true,true)
		var pts:PackedVector3Array=hull.points
		stone_hulls.append(pts)
		for surface in mesh.get_surface_count():
			var scanned_mat:=mesh.surface_get_material(surface) as StandardMaterial3D
			if scanned_mat!=null:scanned_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			rock_triangle_count+=mesh.surface_get_array_index_len(surface)/3
	model.free()

func _height(x:float,z:float)->float:
	return world.height(x,z)

func _new_body(id:String,position_:Vector3,tag:String)->StaticBody3D:
	var b:=StaticBody3D.new()
	b.name=id
	b.collision_layer=1
	b.collision_mask=4|8
	b.add_to_group(tag)
	b.add_to_group("irish_farm")
	var pm:=PhysicsMaterial.new()
	pm.friction=0.78
	pm.bounce=0.12
	b.physics_material_override=pm
	add_child(b)
	b.position=position_
	return b

func _stone_shape(index:int,size:Vector3)->ConvexPolygonShape3D:
	var pts:=PackedVector3Array()
	for point in stone_hulls[index]:pts.append(point*size)
	var shape:=ConvexPolygonShape3D.new()
	shape.points=pts
	return shape

func _stone_piece(parent:StaticBody3D,pose:Transform3D,size:Vector3,index:int)->Dictionary:
	# Normed scan vertices are centered in a unit cube; create a scaled
	# convex hull using the actual optimized scan, not a collision slab.
	if WebProfile.compatibility() and str(parent.name).ends_with("_Base"):
		# Anchored wall bases never disappear when a cap releases. Batch them
		# across sections, partitioned spatially for actual frustum culling.
		# Each existing CollisionShape3D remains attached to its original body.
		var tr:=parent.transform*Transform3D(pose.basis*Basis.from_scale(size),pose.origin)
		var key:=Vector3i(index,floori(tr.origin.x/18.0),floori(tr.origin.z/18.0))
		if not web_base_batches.has(key):web_base_batches[key]=[]
		web_base_batches[key].append(tr)
	else:
		var visual:=MeshInstance3D.new()
		visual.mesh=WebProfile.visual_mesh(stone_meshes[index],180)
		if WebProfile.compatibility():visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.transform=pose
		visual.scale=size
		parent.add_child(visual)
	var collision:=CollisionShape3D.new()
	collision.shape=_stone_shape(index,size)
	collision.transform=pose
	parent.add_child(collision)
	return {"kind":"stone","mesh":stone_meshes[index],"shape":collision.shape,"scale":size,"transform":pose,"mass":clampf(size.x*size.y*size.z*850.0,12.0,105.0),"material":null}

func build_walls()->void:
	if stone_meshes.is_empty():return
	for site in WALL_SITES:
		var length:float=site.z
		var section_count:=ceili(length/2.5)
		for s in section_count:
			var start:float=site.x+s*length/section_count
			var stop:float=site.x+(s+1)*length/section_count
			var mid:float=(start+stop)*0.5
			var z:float=site.y+.14*(mid-site.x)+.35*sin(mid*.16)
			var origin:=Vector3(mid,_height(mid,z),z)
			var id:="Wall_%02d_%02d"%[int(site.x),s]
			var base:=_new_body("Field"+id+"_Base",origin,"field_wall")
			var cap:=_new_body("Field"+id+"_Cap",origin,"field_wall")
			var capstones:Array[Dictionary]=[]
			var span:=stop-start
			for row in 2:
				var count:=4 if row==0 else 3
				for j in count:
					var x:float=start+(float(j)+.5)*span/float(count)
					var stone_z:float=site.y+.14*(x-site.x)+.35*sin(x*.16)+rng.randf_range(-.035,.035)
					var size:=Vector3(rng.randf_range(.60,.74) if row==0 else rng.randf_range(.48,.62),rng.randf_range(.23,.30),span/count*rng.randf_range(.91,1.04))
					var h:float=_height(x,stone_z)+.09+row*.21
					var p:=Vector3(x,h,stone_z)-origin
					var b:=Basis.from_euler(Vector3(rng.randf_range(-.10,.10),PI*.5+rng.randf_range(-.23,.23),rng.randf_range(-.12,.12)))
					_stone_piece(base,Transform3D(b,p),size,rng.randi_range(0,stone_meshes.size()-1))
					static_stones+=1
			for j in 3:
				var x:float=start+(float(j)+.5)*span/3.0
				var stone_z:float=site.y+.14*(x-site.x)+.35*sin(x*.16)+rng.randf_range(-.03,.03)
				var h:float=_height(x,stone_z)+.56+rng.randf_range(-.025,.035)
				var size:=Vector3(rng.randf_range(.44,.55),rng.randf_range(.22,.28),span/3.0*rng.randf_range(.81,.98))
				var b:=Basis.from_euler(Vector3(rng.randf_range(-.11,.11),PI*.5+rng.randf_range(-.25,.25),rng.randf_range(-.12,.12)))
				capstones.append(_stone_piece(cap,Transform3D(b,Vector3(x,h,stone_z)-origin),size,rng.randi_range(0,stone_meshes.size()-1)))
				loose_stones+=1
			_register(id,"dry_stone",base,cap,capstones)
	if WebProfile.compatibility():_flush_web_base_stones()

func _flush_web_base_stones()->void:
	for key in web_base_batches:
		var transforms:Array=web_base_batches[key]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=WebProfile.visual_mesh(stone_meshes[key.x],180)
		mm.instance_count=transforms.size()
		var origin:=Vector3(key.y*18.0,0,key.z*18.0)
		for i in transforms.size():
			var t:Transform3D=transforms[i]
			t.origin-=origin
			mm.set_instance_transform(i,t)
		var inst:=MultiMeshInstance3D.new()
		inst.name="WebWallBase_%d_%d_%d"%[key.x,key.y,key.z]
		inst.multimesh=mm
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		inst.position=origin
		web_base_render_count+=1
	web_base_batches.clear()

func _register(id:String,kind:String,base:StaticBody3D,breakable:StaticBody3D,pieces:Array[Dictionary])->void:
	sections[id]={"kind":kind,"base":base,"breakable":breakable,"pieces":pieces,"released":false}
	for b in [base,breakable]:
		b.add_to_group("farm_breakable")
		if kind=="timber":b.add_to_group("farm_timber")
		body_sections[b]=id
	destructible_count+=1

func timber_mesh(size:Vector3)->ArrayMesh:
	# Real chamfered timber section along X; wood grain UV flows along the
	# board's length, not uniformly stretched over a toy-colored cube.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(wood)
	var y:=size.y*0.5
	var z:=size.z*0.5
	var e:=minf(minf(y,z)*0.25,0.018)
	var corners: Array[Vector2]=[Vector2(-y+e,-z),Vector2(y-e,-z),Vector2(y,-z+e),Vector2(y,z-e),Vector2(y-e,z),Vector2(-y+e,z),Vector2(-y,z-e),Vector2(-y,-z+e)]
	var along:=size.x*0.5
	for i in corners.size():
		var a:=corners[i]
		var b:=corners[(i+1)%corners.size()]
		var vertices: Array[Vector3]=[Vector3(-along,a.x,a.y),Vector3(along,a.x,a.y),Vector3(along,b.x,b.y),Vector3(-along,b.x,b.y)]
		var us:float=(a-b).length()/0.8
		for j in [0,2,1,0,3,2]:
			st.set_uv(Vector2(us if j>=2 else 0.0,vertices[j].x/1.6+0.5))
			st.add_vertex(vertices[j])
	for end in [-1,1]:
		for i in corners.size():
			var a:=corners[i]
			var b:=corners[(i+1)%corners.size()]
			var tri: Array[Vector3]=[Vector3(end*along,0,0),Vector3(end*along,a.x,a.y),Vector3(end*along,b.x,b.y)]
			if end<0:tri.reverse()
			for v in tri:
				st.set_uv(Vector2(v.y/0.8+0.5,v.z/0.8+0.5))
				st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

func _beam(parent:Node3D,pose:Transform3D,size:Vector3,collidable:=true)->Dictionary:
	var mesh:=timber_mesh(size)
	var visual:=MeshInstance3D.new()
	visual.mesh=mesh
	parent.add_child(visual)
	visual.transform=pose
	var shape:=BoxShape3D.new()
	shape.size=size
	if collidable:
		var cs:=CollisionShape3D.new()
		cs.shape=shape
		cs.transform=pose
		parent.add_child(cs)
	return {"kind":"timber","mesh":mesh,"shape":shape,"scale":Vector3.ONE,"transform":pose,"mass":maxf(0.6,size.x*size.y*size.z*550.0),"material":null}

func _roof_sheet(length:float,span:float,slope:float)->ArrayMesh:
	# Corrugation follows the pitched rafter, each ridge has actual shape.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(roof)
	var n:=ceili(length/0.11)*4
	for i in n:
		var x:float=-length*0.5+length*float(i)/n
		var xx:float=-length*0.5+length*float(i+1)/n
		var h:=sin(x*TAU/0.11)*0.022
		var hh:=sin(xx*TAU/0.11)*0.022
		var a:=Vector3(x,h,0)
		var b:=Vector3(xx,hh,0)
		var c:=Vector3(x,h-span*slope,span)
		var d:=Vector3(xx,hh-span*slope,span)
		for v in [a,b,c,b,d,c]:
			st.set_uv(Vector2(v.x,v.z))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

# All source consumers can use the actual stage-specific shelter sites.
# Original static constants remain unchanged for ordinary/negative profiles.
func shelter_sites()->Array[Vector2]:
	var actual:Array[Vector2]=SHELTER_SITES.duplicate()
	if IrishStarterHardClearance.active(world):actual[0]=IrishStarterHardClearance.SHELTER_FLANK
	return actual

func build_shelters()->void:
	var actual:=shelter_sites()
	for station in actual.size():
		var p:Vector2=actual[station]
		var base_y:=_height(p.x,p.y)
		var shed:=_new_body("FarmShelter_%02d"%station,Vector3(p.x,base_y,p.y),"farm_structure")
		# Four posts and substantial longitudinal rafters form an open-sided
		# weathered field shelter. Pitch is 0.4 rise/run; individual boards
		# have bevels, gaps, slight variation, and real scanned grain.
		for sx in [-1,1]:
			for sz in [-1,1]:
				var lx:float=sx*1.72
				var lz:float=sz*1.14
				var dy:float=_height(p.x+lx,p.y+lz)-base_y
				_beam(shed,Transform3D(Basis(Vector3.BACK,PI/2),Vector3(lx,1.12+dy*0.5,lz)),Vector3(2.40+absf(dy),0.17,0.19))
		for z in [-1.12,1.12]:
			_beam(shed,Transform3D(Basis.IDENTITY,Vector3(0,2.38,z)),Vector3(3.92,0.17,0.17))
		for i in 12:
			var x:float=-1.64+i*0.30
			var y:float=0.92+rng.randf_range(-0.035,0.035)
			_beam(shed,Transform3D(Basis(Vector3.BACK,PI/2),Vector3(x,y,-1.16)),Vector3(1.75,0.276,0.055))
		# Short side slats leave the front and sides traversable, not an
		# invisible enclosing collision box.
		for side in [-1,1]:
			for i in 4:
				var zz:float=-1.0+i*0.30
				_beam(shed,Transform3D(Basis(Vector3.BACK,PI/2),Vector3(side*1.72,0.92,zz)),Vector3(1.75,0.06,0.275))
		for side in [-1,1]:
			var sheet:=MeshInstance3D.new()
			sheet.mesh=_roof_sheet(4.28,1.55,0.40)
			shed.add_child(sheet)
			sheet.position=Vector3(0,3.02,0)
			sheet.rotation.y=0.0 if side>0 else PI
			# Explicit thin sloping roof collision to match the modeled sheet.
			var cs:=CollisionShape3D.new()
			var shape:=BoxShape3D.new()
			shape.size=Vector3(4.28,0.11,1.64)
			cs.shape=shape
			cs.position=Vector3(0,2.70,side*0.76)
			cs.rotation.x=atan(0.40)*side
			shed.add_child(cs)
		shelter_count+=1
		_build_fence_station(station,p+Vector2(-0.5,4.0))

func _build_fence_station(station:int,p:Vector2)->void:
	for span in 3:
		var x:float=p.x+span*1.7
		var z:=p.y
		var origin:=Vector3(x+0.85,_height(x+0.85,z),z)
		var id:="Fence_%02d_%02d"%[station,span]
		var posts:=_new_body(id+"_Posts",origin,"farm_structure")
		var rails:=_new_body(id+"_Rails",origin,"farm_structure")
		# One shared post per span, last span adds the terminal post.
		for offset in ([-0.85,0.85] if span==2 else [-0.85]):
			var y:=_height(origin.x+offset,z)-origin.y
			_beam(posts,Transform3D(Basis(Vector3.BACK,PI/2),Vector3(offset,0.60+y,0)),Vector3(1.30,0.12,0.13))
		var parts:Array[Dictionary]=[]
		var dy:float=_height(x+1.70,z)-_height(x,z)
		var angle:=atan2(dy,1.7)
		for y in [0.46,0.94]:
			var size:=Vector3(sqrt(1.7*1.7+dy*dy),0.105,0.115)
			parts.append(_beam(rails,Transform3D(Basis(Vector3.BACK,angle),Vector3(0,y,-0.035)),size))
			rail_count+=1
		_register(id,"timber",posts,rails,parts)

func release(body:Node,incoming:Vector3,impulse:Vector3,tire_mass:float,contact:Vector3)->Dictionary:
	if not body_sections.has(body) or not impulse.is_finite() or not incoming.is_finite():return {}
	var id:String=body_sections[body]
	var record:Dictionary=sections[id]
	if record.released:return {}
	var threshold:=26.0 if record.kind=="timber" else 45.0
	if impulse.length()<threshold or incoming.length()<2.4:return {}
	var parent:StaticBody3D=record.breakable
	if not is_instance_valid(parent):return {}
	var total_mass:=0.0
	for part in record.pieces:total_mass+=float(part.mass)
	if total_mass<=0:return {}
	# Momentum credited to the pieces is a bounded fraction of the measured
	# static-contact impulse. The rest remains with the anchored structure.
	# Also cap launched kinetic energy to a fraction of actual tire energy.
	var kinetic:=0.5*tire_mass*incoming.length_squared()
	# The supported dry stack carries the vertical reaction. Transfer the
	# tangential component into loose capstones rather than driving them
	# through the fixed stones beneath. Timber rails take the full vector.
	var available:=impulse.slide(Vector3.UP) if record.kind=="dry_stone" else impulse
	var direction:=available.normalized()
	var weights:=PackedFloat32Array()
	var sum_weights:=0.0
	for part in record.pieces:
		var pose:Transform3D=parent.global_transform*part.transform
		var distance:=pose.origin.distance_to(contact)
		# Concentrate momentum at the contact side; remaining stones can
		# tumble under gravity without receiving a fictitious equal kick.
		var weight:float=1.0/pow(maxf(distance,0.28),3.0) if record.kind=="dry_stone" else float(part.mass)
		weights.append(weight)
		sum_weights+=weight
	var impulses:=PackedFloat32Array()
	var energy:=0.0
	for i in record.pieces.size():
		var transfer:=available.length()*0.72*weights[i]/maxf(sum_weights,0.001)
		impulses.append(transfer)
		energy+=0.5*transfer*transfer/float(record.pieces[i].mass)
	var energy_scale:=minf(1.0,sqrt(maxf(kinetic*0.4,0.0)/maxf(energy,0.001)))
	var bounded_energy:=energy*energy_scale*energy_scale
	if available.length()*energy_scale<2.0:return {}
	record.released=true
	parent.hide()
	parent.collision_layer=0
	parent.collision_mask=0
	var chunks:Array[RigidBody3D]=[]
	var pieces_trace:Array[Dictionary]=[]
	var momentum:=Vector3.ZERO
	for i in record.pieces.size():
		var part:Dictionary=record.pieces[i]
		var b:=RigidBody3D.new()
		b.name="FarmDebris_"+id+"_%02d"%i
		b.mass=part.mass
		b.collision_layer=8
		b.collision_mask=1|2|4|8
		b.contact_monitor=true
		b.max_contacts_reported=8
		b.linear_damp=0.12
		b.angular_damp=0.16
		var phys:=PhysicsMaterial.new()
		phys.friction=0.78
		phys.bounce=0.12
		b.physics_material_override=phys
		var shape:=CollisionShape3D.new()
		shape.shape=part.shape
		b.add_child(shape)
		var visual:=MeshInstance3D.new()
		visual.mesh=WebProfile.visual_mesh(part.mesh,180)
		if WebProfile.compatibility():visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.scale=part.scale
		b.add_child(visual)
		world.debris.add_child(b)
		var tr:Transform3D=parent.global_transform*part.transform
		b.global_transform=tr
		var piece_speed:=impulses[i]*energy_scale/b.mass
		b.linear_velocity=direction*piece_speed
		var arm:=tr.origin-contact
		b.angular_velocity=arm.cross(direction*piece_speed).limit_length(2.8)
		momentum+=b.linear_velocity*b.mass
		pieces_trace.append({"name":str(b.name),"mass":b.mass,"position":LabTrace.vec(b.global_position),"velocity":LabTrace.vec(b.linear_velocity)})
		chunks.append(b)
	return {"section":id,"material":record.kind,"body":str(body.name),"measured_impulse":LabTrace.vec(impulse),"transferred_impulse":LabTrace.vec(momentum),"total_mass":total_mass,"piece_count":chunks.size(),"initial_speed":momentum.length()/total_mass,"bounded_energy":bounded_energy,"tire_energy":kinetic,"pieces":pieces_trace,"chunks":chunks}

func snapshot()->Array[String]:
	var released:Array[String]=[]
	for id in sections:
		if sections[id].released:released.append(str(id))
	return released

func apply_snapshot(released:Array)->void:
	# Visual-only reconstruction: results freeze actual loose debris, while
	# existing replay transforms handle the liberated pieces.
	for id in sections:
		var b:StaticBody3D=sections[id].breakable
		if is_instance_valid(b):b.visible=not released.has(str(id))

func stone_fragment(index:int,size:Vector3)->Dictionary:
	if stone_meshes.is_empty():return {}
	var k:=posmod(index,stone_meshes.size())
	return {"mesh":stone_meshes[k],"shape":_stone_shape(k,size),"scale":size}

func statistics()->Dictionary:
	return {"stone_variants":stone_meshes.size(),"source_triangles":rock_triangle_count,"base_stones":static_stones,"loose_capstones":loose_stones,"fence_rails":rail_count,"shelters":shelter_count,"breakable_sections":destructible_count}
