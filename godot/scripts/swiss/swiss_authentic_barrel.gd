extends RefCounted
## Existing licensed Poly Haven Barrel 03 asset, uniform scale and source
## convex hull. Keep registered target identity/mass/score and solver.
const FLAG:="--swiss-authentic-barrel-review"
const ASSET:="res://assets/models/barrel.glb"
const CONTACT_META:="geographic_contact_material"
const Topology=preload("res://scripts/swiss/swiss_barrel_hull_data.gd")
const CLEARANCE:=.004
const MARGIN:=.001
static var _source:Dictionary={}
static func allowed()->bool:
	var args:=OS.get_cmdline_user_args()
	return FLAG in args and "--no-swiss-authentic-barrel-review" not in args
static func source()->Dictionary:
	if not _source.is_empty():return _source
	var scene:=load(ASSET) as PackedScene
	if scene==null:return {}
	var root:=scene.instantiate()
	var meshes:=root.find_children("*","MeshInstance3D",true,false)
	if meshes.size()!=1:root.free();return {}
	var mi:=meshes[0] as MeshInstance3D
	var mesh:=mi.mesh
	# This specific authored asset has a single identity-transformed mesh.
	if mesh==null or mi.get_parent()!=root or mi.transform!=Transform3D.IDENTITY:
		root.free();return {}
	root.free()
	var faces:=mesh.get_faces()
	var area:=0.0;var weighted:=Vector3.ZERO
	for i in range(0,faces.size(),3):
		var a:=faces[i];var b:=faces[i+1];var c:=faces[i+2]
		var weight:float=(b-a).cross(c-a).length()*.5
		area+=weight;weighted+=(a+b+c)*(weight/3.0)
	if area<=.001:return {}
	# Uniform thin-shell estimate from actual rendered triangle area;
	# not a measured manufacturer's mass distribution.
	var center:=weighted/area
	# Exact source convex topology from established Qhull tooling. Verify
	# imported positions before applying the precomputed hull: reject a
	# changed asset rather than silently use mismatched stale geometry.
	var seen:Dictionary={}
	for q in faces:seen[q]=true
	if seen.size()!=749:return {}
	var pts:=PackedVector3Array()
	for q:Vector3 in Topology.VERTICES:
		if not seen.has(q):return {}
		pts.append(q-center)
	var triangles:=PackedInt32Array(Topology.TRIANGLES)
	for i in range(0,triangles.size(),3):
		var a:Vector3=Topology.VERTICES[triangles[i]]
		var b:Vector3=Topology.VERTICES[triangles[i+1]]
		var c:Vector3=Topology.VERTICES[triangles[i+2]]
		var n:Vector3=(b-a).cross(c-a).normalized()
		for q:Vector3 in seen:
			if n.dot(q-a)>.000002:return {}
	_source={"mesh":mesh,"center":center,"hull":pts,"source_area":area,"faces":triangles}
	return _source

static func _world_bounds(pts:PackedVector3Array,basis:Basis)->AABB:
	var bounds:=AABB(basis*pts[0],Vector3.ZERO)
	for q in pts:bounds=bounds.expand(basis*q)
	return bounds

static func plan(spec:Dictionary,world:SwissTerrain)->Dictionary:
	if str(spec.get("category",""))!="resort_barrel" or world==null:return {}
	var src:=source()
	if src.is_empty():return {}
	var p:Vector2=spec.position;var r:=float(spec.radius)
	if not p.is_finite() or not is_finite(r) or r<=0.0:return {}
	var n:=world.normal_at(p.x,p.y)
	if not n.is_finite() or n.y<.68:return {}
	var yaw:=deg_to_rad(float(posmod(str(spec.id).hash(),360)))
	var axis:=Vector3(cos(yaw),0,sin(yaw)).slide(n).normalized()
	var basis:=Basis(axis,n,axis.cross(n))
	var bounds:=_world_bounds(src.hull,basis)
	# Limit height and both horizontal half-extents to old BoxShape bounds;
	# also allow collision margin. The authentic round footprint is narrower.
	var unit_x:=maxf(absf(bounds.position.x),absf(bounds.end.x))
	var unit_z:=maxf(absf(bounds.position.z),absf(bounds.end.z))
	var factor:=minf((1.25*r-2.0*MARGIN)/bounds.size.y,minf((.8*r-MARGIN)/unit_x,(.7*r-MARGIN)/unit_z))
	if not is_finite(factor) or factor<=.01:return {}
	var pts:=PackedVector3Array()
	var rotated:=PackedVector3Array()
	for q:Vector3 in src.hull:
		pts.append(q*factor);rotated.append(basis*(q*factor))
	var occupied:=_world_bounds(pts,basis)
	var lo:=p+Vector2(occupied.position.x,occupied.position.z)
	var hi:=p+Vector2(occupied.end.x,occupied.end.z)
	if world.outside_map(Vector3(lo.x,world.height(lo.x,lo.y),lo.y)) or world.outside_map(Vector3(hi.x,world.height(hi.x,hi.y),hi.y)):return {}
	# Exact current Swiss height is piecewise triangular on aligned 10m/2m
	# grids. The common 2m subdivision matches both triangulations, including
	# current survey feather boundaries. Clip each downward convex face to
	# each overlapping terrain triangle; the plane difference is affine,
	# so its maximum is at an intersection polygon vertex. This finds
	# physical support even between authored mesh vertices.
	var grid_origin:Vector2=SwissTerrain.DEM.origin_m
	var step:=SwissSurveyDetail.SOURCE_STEP
	var a:=Vector2i(((lo-grid_origin)/step).floor())
	var b:=Vector2i(((hi-grid_origin)/step).floor())
	var lower:=-INF;var upper:=-INF;var planes:=0;var contact:=Vector3.ZERO
	for q in rotated:
		var at:=p+Vector2(q.x,q.z)
		var d:=world.height(at.x,at.y)-q.y
		if d>lower:lower=d;contact=q
	upper=lower
	var triangles:PackedInt32Array=src.faces
	for z in range(a.y,b.y+1):
		for x in range(a.x,b.x+1):
			var o:=grid_origin+Vector2(x,z)*step
			var h00:=world.height(o.x,o.y)
			var h10:=world.height(o.x+step,o.y)
			var h01:=world.height(o.x,o.y+step)
			var h11:=world.height(o.x+step,o.y+step)
			var local:=o-p
			var corners:=[local,local+Vector2(step,0),local+Vector2(0,step),local+Vector2(step,step)]
			var first:=PackedVector2Array([corners[0],corners[1],corners[2]])
			var second:=PackedVector2Array([corners[3],corners[2],corners[1]])
			for i in range(0,triangles.size(),3):
				var v0:=rotated[triangles[i]]
				var v1:=rotated[triangles[i+1]]
				var v2:=rotated[triangles[i+2]]
				var normal:Vector3=(v1-v0).cross(v2-v0).normalized()
				if normal.y>=-.00001:continue
				var face:=PackedVector2Array([Vector2(v0.x,v0.z),Vector2(v1.x,v1.z),Vector2(v2.x,v2.z)])
				for t in [first,second]:
					for poly in Geometry2D.intersect_polygons(face,t):
						for q:Vector2 in poly:
							var uv:=(q-local)/step
							var terrain_y:=h00+uv.x*(h10-h00)+uv.y*(h01-h00) if t==first else h11+(1.0-uv.x)*(h01-h11)+(1.0-uv.y)*(h10-h11)
							var hull_y:=v0.y-(normal.x*(q.x-v0.x)+normal.z*(q.y-v0.z))/normal.y
							var delta:=terrain_y-hull_y
							if delta>upper:
								upper=delta;contact=Vector3(q.x,hull_y,q.y)
			planes+=2
	if not is_finite(upper) or not is_finite(lower):return {}
	var support:=p+Vector2(contact.x,contact.z)
	# Clip coordinates are local and numeric precision is bounded. Validate
	# the computed supporting point against the real current height sampler.
	if absf(world.height(support.x,support.y)-contact.y-upper)>.001:return {}
	return {"transform":Transform3D(basis,Vector3(p.x,upper+CLEARANCE,p.y)),"points":pts,"scale":factor,"center":src.center,"mesh":src.mesh,"seat_lower":lower,"seat_upper":upper,"support":contact,"planes":planes}

static func attach(body:RigidBody3D,spec:Dictionary,world:SwissTerrain,visual:bool)->bool:
	if not allowed():return false
	var at:=plan(spec,world)
	if at.is_empty():return false
	var collider:=CollisionShape3D.new();collider.name="BarrelSourceHull"
	var shape:=ConvexPolygonShape3D.new();shape.points=at.points;shape.margin=MARGIN;collider.shape=shape
	# Explicit structural material for independent actual-contact foley
	# candidate if enabled; metadata alone never changes the legacy mix.
	collider.set_meta(CONTACT_META,"metal")
	body.add_child(collider)
	var mi:MeshInstance3D
	if visual:
		mi=MeshInstance3D.new();mi.name="BarrelSourceMesh";mi.mesh=at.mesh
		mi.scale=Vector3.ONE*float(at.scale);mi.position=-Vector3(at.center)*float(at.scale)
		body.add_child(mi)
	body.transform=at.transform
	body.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass=Vector3.ZERO
	# Solver auto-inertia remains the conservative convex solid estimate.
	body.set_meta("authentic_swiss_barrel",true)
	body.set_meta("barrel_source_scale",at.scale)
	body.set_meta("barrel_seat_between_vertices_m",float(at.seat_upper)-float(at.seat_lower))
	var dent_script=preload("res://scripts/swiss/swiss_barrel_dent_body.gd")
	if dent_script.allowed():
		body.set_script(dent_script)
		body.call("configure_shell",at.mesh,at.center,at.scale,mi)
	return true
