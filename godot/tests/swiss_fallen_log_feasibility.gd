extends RefCounted
## HELD TEST-ONLY existing native CC0 scan. Not a game runtime adapter.
## Preserve original registered identity, points and mass in compact QA.
const FLAG:="--feasibility-fallen-log"
const NEGATIVE:="--no-feasibility-fallen-log"
const SOURCE_ASSET:="dead_tree_trunk"
const TOPOLOGY=preload("res://tests/swiss_deadwood_hull_data.gd")
const MAX_SITES:=24
const SITE_GAP:=180.
static func clearance()->float:return .024 if "--fallen-log-clearance24" in OS.get_cmdline_user_args() else .004
static func stable_facet()->bool:return "--fallen-log-stable-facet" in OS.get_cmdline_user_args()
static func custom_com()->bool:return "--fallen-log-custom-com" in OS.get_cmdline_user_args()
const MARGIN:=.001
static var _checked:=false
static var _source:Dictionary={}

static func allowed(args:PackedStringArray=OS.get_cmdline_user_args(),web:bool=OS.has_feature("web"))->bool:
	return not web and FLAG in args and NEGATIVE not in args

static func source()->Dictionary:
	if _checked:return _source
	_checked=true
	var pairs:=PhotogrammetryDetail.variants(SOURCE_ASSET)
	if pairs.size()!=1 or pairs[0].variant!="variant_00":return {}
	var near:Mesh=pairs[0].near
	if near.get_surface_count()!=1:return {}
	var mat:=near.surface_get_material(0) as StandardMaterial3D
	if mat==null or mat.albedo_texture==null or mat.normal_texture==null or mat.roughness_texture==null:return {}
	var seen:Dictionary={}
	for q in near.get_faces():seen[q]=true
	if seen.size()!=TOPOLOGY.SOURCE_VERTEX_COUNT:return {}
	var pts:=PackedVector3Array()
	for q:Vector3 in TOPOLOGY.VERTICES:
		if not seen.has(q):return {}
		pts.append(q-TOPOLOGY.CENTER)
	var triangles:=PackedInt32Array(TOPOLOGY.TRIANGLES)
	# Exact original source positions and outward planes. Reject changed
	# asset rather than fit a loose bounding box or introduce unseen mesh.
	for i in range(0,triangles.size(),3):
		var a:Vector3=TOPOLOGY.VERTICES[triangles[i]]
		var b:Vector3=TOPOLOGY.VERTICES[triangles[i+1]]
		var c:Vector3=TOPOLOGY.VERTICES[triangles[i+2]]
		var n:Vector3=(b-a).cross(c-a).normalized()
		for q:Vector3 in seen:
			if n.dot(q-a)>.000002:return {}
	_source={"mesh":near,"center":TOPOLOGY.CENTER,"hull":pts,"triangles":triangles}
	return _source

static func _bounds(pts:PackedVector3Array,basis:Basis)->AABB:
	var bounds:=AABB(basis*pts[0],Vector3.ZERO)
	for q in pts:bounds=bounds.expand(basis*q)
	return bounds

# Choose an actual stable underside support facet (no fake flat bottom).
# Align it to the real local plane and require vertical COM projection
# inside the supporting triangle. Retain the closest natural scan roll.
static func _stable_basis(src:Dictionary,world_frame:Basis)->Dictionary:
	var pts:PackedVector3Array=src.hull
	var triangles:PackedInt32Array=src.triangles
	var best:Dictionary={};var best_score:=-INF
	for i in range(0,triangles.size(),3):
		var a:=pts[triangles[i]];var b:=pts[triangles[i+1]];var c:=pts[triangles[i+2]]
		var n:Vector3=(b-a).cross(c-a).normalized()
		if n.y>-.70 or absf(n.x)>.15:continue
		var up:Vector3=-n
		var forward:=Vector3.RIGHT.slide(up).normalized()
		var local_frame:=Basis(forward,up,forward.cross(up))
		var basis:=world_frame*local_frame.transposed()
		var gravity:=basis.transposed()*Vector3.DOWN
		var denom:=n.dot(gravity)
		if denom<.60:continue
		var q:=gravity*(n.dot(a)/denom)
		var d0:float=(b-a).cross(q-a).dot(n)/(b-a).length()
		var d1:float=(c-b).cross(q-b).dot(n)/(c-b).length()
		var d2:float=(a-c).cross(q-c).dot(n)/(a-c).length()
		var margin:=minf(d0,minf(d1,d2))
		if margin<.003:continue
		var score:float=-n.y
		if score>best_score:
			best_score=score;best={"basis":basis,"face":[triangles[i],triangles[i+1],triangles[i+2]],"margin":margin}
	return best

static func plan(spec:Dictionary,world:SwissTerrain)->Dictionary:
	# A loose log belongs only below the local tree-line on moderate grass.
	# Avoid the source resort's snowy pistes, water, and original rock seeds.
	if spec.get("category")!="chalet_crate" or spec.get("whimsical",false):return {}
	var p:Vector2=spec.position;var r:=float(spec.radius);var mass:=float(spec.mass)
	if not p.is_finite() or not is_finite(r) or not is_finite(mass) or r<=0. or mass<=0.:return {}
	if world.absolute_elevation(p.x,p.y)>1750. or world.in_lake(p.x,p.y) or world.surface_kind(p.x,p.y)!="GRASS":return {}
	# Same deterministic woodland habitat signal as SwissLandmarks, with
	# village exclusion; not a claim that a real tree occupied this site.
	if sin(p.x*.015+cos(p.y*.011))*cos(p.y*.013)<.18:return {}
	for village in SwissTerrain.VALLEYS:
		if p.distance_to(world.local_from_lv95(village.lv95))<176.:return {}
	var n:=world.normal_at(p.x,p.y)
	if not n.is_finite() or n.y<.85:return {}
	var src:=source()
	if src.is_empty():return {}
	# Stable independent orientation, not a lane or player trajectory.
	var yaw:=deg_to_rad(float(posmod(str(spec.id).hash(),360)))
	var axis:=Vector3(cos(yaw),0,sin(yaw)).slide(n).normalized()
	var world_frame:=Basis(axis,n,axis.cross(n))
	var stable:Dictionary={}
	if stable_facet():
		stable=_stable_basis(src,world_frame)
		if stable.is_empty():return {}
	var basis:Basis=stable.basis if not stable.is_empty() else world_frame
	var bounds:=_bounds(src.hull,basis)
	var unit_x:=maxf(absf(bounds.position.x),absf(bounds.end.x))
	var unit_z:=maxf(absf(bounds.position.z),absf(bounds.end.z))
	var factor:=minf((1.25*r-2.*MARGIN)/bounds.size.y,minf((.8*r-MARGIN)/unit_x,(.7*r-MARGIN)/unit_z))
	# Keep a plausible log size and old mass. Density is from a convex
	# solid proxy, not a measured density of the scanned organic source.
	# Refuse very small dense obstacles rather than change the mass.
	if not is_finite(factor) or factor<.40:return {}
	var density:=mass/(TOPOLOGY.VOLUME*factor*factor*factor)
	if density<300. or density>950.:return {}
	var pts:=PackedVector3Array();var rotated:=PackedVector3Array()
	for q:Vector3 in src.hull:
		pts.append(q*factor);rotated.append(basis*(q*factor))
	var occupied:=_bounds(pts,basis)
	var lo:=p+Vector2(occupied.position.x,occupied.position.z)
	var hi:=p+Vector2(occupied.end.x,occupied.end.z)
	if world.outside_map(Vector3(lo.x,world.height(lo.x,lo.y),lo.y)) or world.outside_map(Vector3(hi.x,world.height(hi.x,hi.y),hi.y)):return {}
	# Exact current piecewise triangular terrain support, including the
	# aligned 2m fine-grid triangles and current feathered height sampler.
	# Clip every downward convex face to terrain triangles before placing.
	var grid_origin:Vector2=SwissTerrain.DEM.origin_m
	var step:=SwissSurveyDetail.SOURCE_STEP
	var a:=Vector2i(((lo-grid_origin)/step).floor())
	var b:=Vector2i(((hi-grid_origin)/step).floor())
	var lower:=-INF;var upper:=-INF;var contact:=Vector3.ZERO
	for q in rotated:
		var at:=p+Vector2(q.x,q.z)
		if world.in_lake(at.x,at.y):return {}
		var d:=world.height(at.x,at.y)-q.y
		if d>lower:lower=d;contact=q
	upper=lower
	var triangles:PackedInt32Array=src.triangles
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
				var v0:=rotated[triangles[i]];var v1:=rotated[triangles[i+1]];var v2:=rotated[triangles[i+2]]
				var normal:Vector3=(v1-v0).cross(v2-v0).normalized()
				if normal.y>=-.00001:continue
				var face:=PackedVector2Array([Vector2(v0.x,v0.z),Vector2(v1.x,v1.z),Vector2(v2.x,v2.z)])
				for t in [first,second]:
					for poly in Geometry2D.intersect_polygons(face,t):
						for q:Vector2 in poly:
							var uv:=(q-local)/step
							var terrain_y:=h00+uv.x*(h10-h00)+uv.y*(h01-h00) if t==first else h11+(1.-uv.x)*(h01-h11)+(1.-uv.y)*(h10-h11)
							var hull_y:=v0.y-(normal.x*(q.x-v0.x)+normal.z*(q.y-v0.z))/normal.y
							var delta:=terrain_y-hull_y
							if delta>upper:upper=delta;contact=Vector3(q.x,hull_y,q.y)
	if not is_finite(upper) or not is_finite(lower):return {}
	var support:=p+Vector2(contact.x,contact.z)
	if absf(world.height(support.x,support.y)-contact.y-upper)>.001:return {}
	for index:int in stable.get("face",[]):
		var q:=rotated[index]
		if upper+q.y-world.height(p.x+q.x,p.y+q.z)>.006:return {}
	return {"transform":Transform3D(basis,Vector3(p.x,upper+clearance(),p.y)),"points":pts,"scale":factor,"density":density,"center":src.center,"mesh":src.mesh,"support":contact,"between_vertices":upper-lower,"stable_margin_m":float(stable.get("margin",0.0))*factor}

static func choose(placements:Dictionary,world:SwissTerrain)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if source().is_empty():return out
	var candidates:Array[Dictionary]=[]
	var accepted:Array[Vector2]=[]
	for cell in placements:
		for spec in placements[cell]:
			if spec.category=="chalet_crate" and not spec.get("whimsical",false) and float(spec.radius)>=.55 and world.absolute_elevation(spec.position.x,spec.position.y)<=1750.:
				candidates.append(spec)
	# Deterministic non-mutating stock registration; separate selection.
	candidates.sort_custom(func(a,b):
		var ah:=posmod(str(a.id).hash(),2147483647);var bh:=posmod(str(b.id).hash(),2147483647)
		return str(a.id)<str(b.id) if ah==bh else ah<bh)
	for spec in candidates:
		var p:Vector2=spec.position
		if accepted.any(func(other):return p.distance_to(other)<SITE_GAP):continue
		if plan(spec,world).is_empty():continue
		out.append(spec);accepted.append(p)
		if out.size()>=MAX_SITES:break
	return out

static func assign(placements:Dictionary,world:SwissTerrain)->Array[String]:
	var out:Array[String]=[]
	if not allowed():return out
	for spec in choose(placements,world):
		spec["fallen_log_review"]=true;out.append(spec.id)
	return out

static func attach(body:RigidBody3D,spec:Dictionary,world:SwissTerrain,visual:bool)->bool:
	if not allowed() or not bool(spec.get("fallen_log_review",false)):return false
	var at:=plan(spec,world)
	if at.is_empty():return false
	var cs:=CollisionShape3D.new();cs.name="FallenLogSourceHull"
	var shape:=ConvexPolygonShape3D.new();shape.points=at.points;shape.margin=MARGIN;cs.shape=shape
	cs.set_meta("geographic_contact_material","wood")
	body.add_child(cs)
	if visual:
		var mi:=MeshInstance3D.new();mi.name="FallenLogSourceMesh";mi.mesh=at.mesh
		mi.scale=Vector3.ONE*float(at.scale);mi.position=-Vector3(at.center)*float(at.scale);body.add_child(mi)
	body.transform=at.transform
	if custom_com():
		body.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM;body.center_of_mass=Vector3.ZERO
	else:body.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_AUTO
	body.set_meta("target_variant","fallen_deadwood")
	body.set_meta("fallen_log_scale",at.scale)
	body.set_meta("fallen_log_proxy_density_kg_m3",at.density)
	return true
