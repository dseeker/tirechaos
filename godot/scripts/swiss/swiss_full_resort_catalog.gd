extends RefCounted
## Registered-seated actual source recipe equipment, independent default-off.
## Original registered target identity/mass/category/score remain immutable.
## Optional actual compound body has its declared source design mass.
const FLAG:="--swiss-resort-full-catalog-review"
const RADIUS_FLAG:="--swiss-resort-catalog-jolt-radius-review"
const QUALIFIED_FLAG:="--swiss-resort-catalog-qualified14-review"
const HELD_RECIPES:PackedStringArray=["resort_map_board","snowboard_stand","wood_toboggan"]
const RADIUS_RECIPES:PackedStringArray=["resort_map_board","ski_lift_sheave","snow_fence","snow_groomer_track"]
const SPACING:=160.0
const MIN_RELEASE:=180.0
const HEAVY_RELEASE:=400.0
const MARGIN:=.001
const CLEARANCE:=.015
const PER_QUADRANT:=1
const LODGE:PackedStringArray=["ski_rack","ski_boots","lodge_chair","ski_goggles_case","lodge_wood_box","ski_tuning_bench","resort_map_board"]
static var _cache:Dictionary={}

static func allowed()->bool:return WorldPreviewProfile.enabled(FLAG)
static func recipes()->Array:return RegionalTargetCatalog.ids(4)
static func qualified_requested()->bool:return WorldPreviewProfile.enabled(QUALIFIED_FLAG)
static func qualified_eligible(recipe:String)->bool:
	# Explicit opt-in is fail-closed when the required radius correction is
	# missing/rolled back. Never silently fall through to unqualified 17.
	return allowed() and WorldPreviewProfile.enabled(RADIUS_FLAG) and recipe not in HELD_RECIPES
static func stock_radius(recipe:String)->bool:
	return allowed() and recipe in RADIUS_RECIPES and WorldPreviewProfile.enabled(RADIUS_FLAG)
static func _quadrant(p:Vector2)->int:return (1 if p.x>=0. else 0)+(2 if p.y>=0. else 0)

static func source(recipe:String)->Dictionary:
	if _cache.has(recipe):return _cache[recipe]
	if recipe not in recipes():return {}
	var parts:Array[Dictionary]=[];var points:=PackedVector3Array();var faces:=PackedVector3Array()
	var mass:=0.;var weighted:=Vector3.ZERO
	for original in RegionalTargetCatalog.build(recipe):
		var part:Dictionary=original.duplicate()
		var visual:Mesh=part.mesh;var tr:Transform3D=part.transform;var scale:Vector3=part.scale
		var all_faces:=visual.get_faces();var local:Dictionary={}
		if all_faces.is_empty():return {}
		for q in all_faces:local[q*scale]=true;faces.append(tr*(q*scale))
		if local.size()<4:return {}
		var shape:Shape3D;var shape_transform:=tr
		if original.shape is BoxShape3D:
			# Use actual rendered primitive bounds, not the original rounded
			# builder parameter (some thin rails differ by 16–25 microns).
			var b:=AABB(local.keys()[0],Vector3.ZERO)
			for q:Vector3 in local:b=b.expand(q)
			var box:=BoxShape3D.new();box.size=b.size
			if not stock_radius(recipe):box.margin=MARGIN
			shape=box
			shape_transform=tr*Transform3D(Basis.IDENTITY,b.get_center())
			for q:Vector3 in local:points.append(tr*q)
		else:
			# Primitive source pieces are convex. Use actual visual vertices,
			# not the lossy simplified source proxy; Jolt computes their hull.
			var convex:=ConvexPolygonShape3D.new();convex.points=PackedVector3Array(local.keys())
			if not stock_radius(recipe):convex.margin=MARGIN
			shape=convex
			for q:Vector3 in convex.points:points.append(tr*q)
		part.shape=shape;part.shape_transform=shape_transform;parts.append(part)
		var local_center:=visual.get_aabb().get_center()*scale
		mass+=float(part.mass);weighted+=(tr*local_center)*float(part.mass)
	if parts.is_empty() or points.is_empty() or mass<=0. or not is_finite(mass):return {}
	var bounds:=AABB(points[0],Vector3.ZERO)
	for q in points:bounds=bounds.expand(q)
	var result:Dictionary={"parts":parts,"vertices":points,"faces":faces,"mass":mass,"com":weighted/mass,"bounds":bounds}
	_cache[recipe]=result
	return result

static func _release_clear(p:Vector2,recipe:String)->bool:
	var minimum:=HEAVY_RELEASE if float(RegionalTargetCatalog.ASSEMBLED_KG.get(recipe,0.))>=45. or recipe=="snow_fence" else MIN_RELEASE
	for release in [Vector2(-10,10),Vector2(-30,-90),Vector2(70,50),SwissTerrain.TRUE_SUMMIT_M,SwissTerrain.SOUTHWEST_RIDGE_M]:
		if p.distance_to(release)<minimum:return false
	return true
static func _context(world:SwissTerrain,spec:Dictionary,recipe:String)->bool:
	var p:Vector2=spec.position
	if spec.get("whimsical",false) or not str(spec.get("resort_recipe","")).is_empty() or not str(spec.get("light_resort_recipe","")).is_empty() or not str(spec.get("full_resort_recipe","")).is_empty() or spec.category=="rock" or not _release_clear(p,recipe):return false
	if world.outside_map(Vector3(p.x,world.height(p.x,p.y),p.y)) or world.in_lake(p.x,p.y):return false
	var altitude:=world.absolute_elevation(p.x,p.y)
	if world.normal_at(p.x,p.y).y<.94:return false
	var surface:=world.surface_kind(p.x,p.y)
	if recipe in LODGE:
		return spec.category in ["chalet_crate","resort_barrel"] and altitude>=1150. and altitude<=2200. and surface=="GRASS"
	return spec.category in ["ski_crate","resort_barrel"] and altitude>=1850. and altitude<=2550. and surface in ["POWDER","GRASS"]

static func _bounds_clear(p:Vector2,radius:float,landmarks:Node,world:SwissTerrain)->bool:
	if not is_instance_valid(landmarks):return true
	for body in landmarks.buildings:
		if not is_instance_valid(body):continue
		var q:=Vector2(body.global_position.x,body.global_position.z)
		if q.distance_to(p)>80.:continue
		for c in body.get_children():
			if not c is CollisionShape3D or c.shape==null:continue
			var center:=Vector2(c.global_position.x,c.global_position.z)
			var extent:=0.0
			if c.shape is BoxShape3D:
				var box:=AABB(-c.shape.size*.5,c.shape.size)
				for j in 8:
					var v:Vector3=c.global_basis*box.get_endpoint(j)
					extent=maxf(extent,Vector2(v.x,v.z).length())
			elif c.shape is ConvexPolygonShape3D:
				for point in c.shape.points:
					var v:Vector3=c.global_basis*point
					extent=maxf(extent,Vector2(v.x,v.z).length())
			else:extent=8.
			if center.distance_to(p)<extent+radius+2.:return false
	var tile:=world._chunk_key(Vector3(p.x,world.height(p.x,p.y),p.y))
	for z in [-1,0,1]:
		for x in [-1,0,1]:
			for site in landmarks.tree_sites.get(tile+Vector2i(x,z),[]):
				var at:Vector3=site.p
				if p.distance_to(Vector2(at.x,at.z))<radius+float(site.radius)+2.:return false
	return true

static func _cell(p:Vector2,step:float,base:Vector2)->Vector3i:
	var uv:Vector2=(p-base)/step
	var i:=Vector2i(uv.floor());var local:=uv-Vector2(i)
	return Vector3i(i.x,i.y,int(local.x+local.y>1.))

static func seat(world:SwissTerrain,p:Vector2,src:Dictionary,yaw:float)->Dictionary:
	if src.is_empty():return {}
	var n:=world.normal_at(p.x,p.y)
	if not n.is_finite() or n.y<.90:return {}
	var axis:=Vector3(cos(yaw),0,sin(yaw)).slide(n).normalized()
	var basis:=Basis(axis,n,axis.cross(n));var upper:=-INF;var contact:=Vector3.ZERO
	var lo:=Vector2.INF;var hi:=-Vector2.INF;var radius:=0.
	var residual_low:=INF;var residual_high:=-INF
	var center_height:=world.height(p.x,p.y)
	var grid_origin:Vector2=SwissTerrain.DEM.origin_m
	# The common 2m subdivision is aligned with the actual base 10m and
	# active surveyed 2m triangulation. Fast path within one affine face.
	var step:float=SwissSurveyDetail.SOURCE_STEP
	var common:=_cell(p+Vector2((basis*src.vertices[0]).x,(basis*src.vertices[0]).z),step,grid_origin)
	var one_face:=true
	for v:Vector3 in src.vertices:
		var q:=basis*v;var local:=Vector2(q.x,q.z);var at:=p+local
		lo=Vector2(minf(lo.x,local.x),minf(lo.y,local.y));hi=Vector2(maxf(hi.x,local.x),maxf(hi.y,local.y));radius=maxf(radius,local.length())
		if _cell(at,step,grid_origin)!=common:one_face=false
		var h:=world.height(at.x,at.y);var d:=h-q.y
		if d>upper:upper=d;contact=q
		var plane:=center_height-(n.x*local.x+n.z*local.y)/n.y
		var residual:=h-plane
		residual_low=minf(residual_low,residual);residual_high=maxf(residual_high,residual)
	if not is_finite(upper) or not is_finite(residual_low) or radius>1.40:return {}
	# For shapes straddling a terrain facet, exact maximum of affine ground
	# height minus downward convex face occurs at polygon-intersection
	# vertices. Unlike vertex-only seating this covers intervening crests.
	if not one_face:
		var source_faces:PackedVector3Array=src.faces
		for i in range(0,source_faces.size(),3):
			var a:=basis*source_faces[i];var b:=basis*source_faces[i+1];var c:=basis*source_faces[i+2]
			var face_normal:Vector3=(c-a).cross(b-a).normalized()
			if face_normal.y>=-.00001:continue
			var f:=PackedVector2Array([Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)])
			var f0:=Vector2(minf(f[0].x,minf(f[1].x,f[2].x)),minf(f[0].y,minf(f[1].y,f[2].y)))
			var f1:=Vector2(maxf(f[0].x,maxf(f[1].x,f[2].x)),maxf(f[0].y,maxf(f[1].y,f[2].y)))
			var g0:=Vector2i(((p+f0-grid_origin)/step).floor());var g1:=Vector2i(((p+f1-grid_origin)/step).floor())
			for iz in range(g0.y,g1.y+1):
				for ix in range(g0.x,g1.x+1):
					var o:=grid_origin+Vector2(ix,iz)*step-p
					var first:=PackedVector2Array([o,o+Vector2(step,0.),o+Vector2(0.,step)])
					var second:=PackedVector2Array([o+Vector2(step,step),o+Vector2(0.,step),o+Vector2(step,0.)])
					for tr in [first,second]:
						for poly in Geometry2D.intersect_polygons(f,tr):
							for q:Vector2 in poly:
								var at:=p+q
								var height_on_face:=a.y-(face_normal.x*(q.x-a.x)+face_normal.z*(q.y-a.z))/face_normal.y
								var terrain_y:=world.height(at.x,at.y)
								var delta:=terrain_y-height_on_face
								var residual:=terrain_y-(center_height-(n.x*q.x+n.z*q.y)/n.y)
								residual_low=minf(residual_low,residual);residual_high=maxf(residual_high,residual)
								if delta>upper:upper=delta;contact=Vector3(q.x,height_on_face,q.y)
	var at:=p+Vector2(contact.x,contact.z)
	if absf(world.height(at.x,at.y)-contact.y-upper)>.001:return {}
	for q in [lo,hi,Vector2(lo.x,hi.y),Vector2(hi.x,lo.y)]:
		var v:Vector2=p+q
		if world.outside_map(Vector3(v.x,world.height(v.x,v.y),v.y)) or world.in_lake(v.x,v.y):return {}
	return {"transform":Transform3D(basis,Vector3(p.x,upper+CLEARANCE,p.y)),"radius":radius,"spread":residual_high-residual_low,"normal_y":n.y,"support":contact,"upper":upper,"single_face":one_face}

static func assign_registered(placements:Dictionary,world:SwissTerrain,landmarks:Node=null)->Array[Dictionary]:
	var selected:Array[Dictionary]=[]
	if not allowed():return selected
	var candidates:Array[Dictionary]=[]
	for tile in placements:
		for spec in placements[tile]:
			if spec.category!="rock" and not spec.get("whimsical",false):candidates.append(spec)
	for recipe in recipes():
		var src:=source(recipe)
		if src.is_empty():continue
		candidates.sort_custom(func(a,b):
			var ah:=str(a.id,"/",recipe).hash();var bh:=str(b.id,"/",recipe).hash()
			return str(a.id)<str(b.id) if ah==bh else ah<bh)
		var counts:=[0,0,0,0]
		for spec in candidates:
			var p:Vector2=spec.position;var quadrant:=_quadrant(p)
			if counts[quadrant]>=PER_QUADRANT or not _context(world,spec,recipe):continue
			if selected.any(func(other):return p.distance_to(Vector2(other.position))<SPACING):continue
			var at:=seat(world,p,src,deg_to_rad(float(posmod(str(spec.id).hash(),360))))
			if at.is_empty() or at.spread>.06 or not _bounds_clear(p,at.radius,landmarks,world):continue
			spec.full_resort_recipe=recipe
			selected.append({"id":spec.id,"recipe":recipe,"position":p,"category":spec.category,"original_mass_kg":spec.mass,"assembly_mass_kg":src.mass,"support_spread_m":at.spread,"radius_m":at.radius})
			counts[quadrant]+=1
			if counts==[PER_QUADRANT,PER_QUADRANT,PER_QUADRANT,PER_QUADRANT]:break
	return selected

static func build_rigid(body:RigidBody3D,spec:Dictionary,world:SwissTerrain,visual:bool,landmarks:Node=null)->bool:
	var recipe:=str(spec.get("full_resort_recipe",""))
	if not allowed() or recipe not in recipes():return false
	if qualified_requested() and not qualified_eligible(recipe):return false
	var src:=source(recipe);var p:Vector2=spec.position
	var at:=seat(world,p,src,deg_to_rad(float(posmod(str(spec.id).hash(),360))))
	if src.is_empty() or at.is_empty() or at.spread>.09 or world.surface_kind(p.x,p.y) in ["ICE","WATER"] or not _bounds_clear(p,at.radius,landmarks,world):return false
	for part in src.parts:
		var collider:=CollisionShape3D.new();collider.shape=part.shape;collider.transform=part.shape_transform;body.add_child(collider)
		if visual:
			var mesh:=MeshInstance3D.new();mesh.mesh=part.mesh;mesh.material_override=part.material;mesh.transform=part.transform;mesh.scale=part.scale;body.add_child(mesh)
	body.mass=src.mass;body.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM;body.center_of_mass=src.com;body.transform=at.transform
	body.set_meta("target_recipe",recipe);body.set_meta("full_resort_gear",true);body.set_meta("full_resort_original_mass_kg",spec.mass);body.set_meta("full_resort_support_spread_m",at.spread)
	return true
