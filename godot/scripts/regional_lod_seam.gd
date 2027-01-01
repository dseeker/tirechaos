class_name RegionalLodSeam
extends RefCounted
## Exact visual-only connector between two sampled heightfield edge curves.
## Both source meshes retain their real vertices, normals and colliders.
## Equal LODs meet exactly, so no redundant downward walls are generated.
## At differing LODs, the small gap is filled between the actual two linear
## edge curves only (not to an arbitrary depth). A crossing is split at the
## common point so the strip never self-overlaps or introduces a false wall.
const EPS:=0.00001
static func allowed()->bool:return "--baseline-regional-seams" not in OS.get_cmdline_user_args()
static func edge_height(profile:RegionalTerrainScale,origin:Vector2,along:Vector2,t:float,spacing:int)->float:
	var step:=float(spacing)
	var lo:=floorf(t/step)*step;var hi:=minf(float(RegionalTerrainScale.TILE),lo+step)
	var a:=origin+along*lo;var b:=origin+along*hi
	var h0:=profile.height(a.x,a.y)
	if hi-lo<EPS:return h0
	return lerpf(h0,profile.height(b.x,b.y),(t-lo)/(hi-lo))
static func append_face(vertices:PackedVector3Array,indices:PackedInt32Array,a:Vector3,b:Vector3,c:Vector3)->void:
	if (b-a).cross(c-a).length_squared()<EPS*EPS:return
	var start:=vertices.size();vertices.append(a);vertices.append(b);vertices.append(c)
	# Two orientations: normal terrain material remains one-sided elsewhere.
	# Exactly one orientation survives culling in any given view.
	indices.append_array(PackedInt32Array([start,start+1,start+2,start,start+2,start+1]))
static func _point(origin:Vector2,along:Vector2,t:float,h:float)->Vector3:
	var p:=origin+along*t;return Vector3(p.x,h,p.y)
# Cache each actual post once instead of repeatedly evaluating expensive
# authored terrain noise for both endpoints of every segment.
static func _samples(profile:RegionalTerrainScale,origin:Vector2,along:Vector2,spacing:int)->PackedFloat64Array:
	var values:=PackedFloat64Array();var count:=ceili(float(RegionalTerrainScale.TILE)/spacing)
	for i in count+1:
		var p:=origin+along*minf(float(RegionalTerrainScale.TILE),float(i*spacing));values.append(profile.height(p.x,p.y))
	return values
static func _sample_interp(values:PackedFloat64Array,t:float,spacing:int)->float:
	var i:=mini(floori(t/spacing),values.size()-1)
	if i==values.size()-1:return values[i]
	var hi:=minf(float(RegionalTerrainScale.TILE),float((i+1)*spacing));var lo:=float(i*spacing)
	return lerpf(values[i],values[i+1],(t-lo)/maxf(hi-lo,EPS))
static func edge_geometry(profile:RegionalTerrainScale,origin:Vector2,along:Vector2,spacing_a:int,spacing_b:int)->Dictionary:
	var vertices:=PackedVector3Array();var indices:=PackedInt32Array()
	var area:=0.0;var max_gap:=0.0;var crossings:=0
	if spacing_a==spacing_b:return {"vertices":vertices,"indices":indices,"area_m2":area,"max_gap_m":max_gap,"crossings":crossings}
	var post_a:=_samples(profile,origin,along,spacing_a);var post_b:=_samples(profile,origin,along,spacing_b)
	var step:=mini(spacing_a,spacing_b)
	var segments:=ceili(float(RegionalTerrainScale.TILE)/step)
	for i in segments:
		var t0:=float(i*step);var t1:=minf(float(RegionalTerrainScale.TILE),float((i+1)*step))
		var a0:=_sample_interp(post_a,t0,spacing_a);var a1:=_sample_interp(post_a,t1,spacing_a)
		var b0:=_sample_interp(post_b,t0,spacing_b);var b1:=_sample_interp(post_b,t1,spacing_b)
		var d0:=a0-b0;var d1:=a1-b1
		max_gap=maxf(max_gap,maxf(absf(d0),absf(d1)))
		if absf(d0)<EPS and absf(d1)<EPS:continue
		var v00:=_point(origin,along,t0,a0);var v01:=_point(origin,along,t0,b0)
		var v10:=_point(origin,along,t1,a1);var v11:=_point(origin,along,t1,b1)
		if d0*d1<0.0:
			var f:=d0/(d0-d1);var cross:=_point(origin,along,lerpf(t0,t1,f),lerpf(a0,a1,f))
			append_face(vertices,indices,v00,v01,cross);append_face(vertices,indices,cross,v10,v11)
			area+=(t1-t0)*.5*(absf(d0)*f+absf(d1)*(1.0-f));crossings+=1
		else:
			append_face(vertices,indices,v00,v01,v10);append_face(vertices,indices,v01,v11,v10)
			area+=(t1-t0)*.5*(absf(d0)+absf(d1))
	return {"vertices":vertices,"indices":indices,"area_m2":area,"max_gap_m":max_gap,"crossings":crossings}
static func mesh(profile:RegionalTerrainScale,geometry:Dictionary)->ArrayMesh:
	var vertices:PackedVector3Array=geometry.vertices;var indices:PackedInt32Array=geometry.indices
	if vertices.is_empty():return null
	var normals:=PackedVector3Array();var uvs:=PackedVector2Array();var tangents:=PackedFloat32Array()
	normals.resize(vertices.size());uvs.resize(vertices.size());tangents.resize(vertices.size()*4)
	# Use the actual smooth ground normal/tangent, not a black vertical-wall
	# face normal. Adjacent material's world-projected PBR remains continuous.
	var normal_cache:Dictionary={}
	for i in vertices.size():
		var v:=vertices[i];var q:=Vector2(v.x,v.z)
		if not normal_cache.has(q):
			normal_cache[q]=(profile as IrishDingleCoherentTerrain).visual_normal_at(q) if profile is IrishDingleCoherentTerrain and (profile as IrishDingleCoherentTerrain).visual_normal_active else profile.normal_at(v.x,v.z)
		var n:Vector3=normal_cache[q];normals[i]=n;uvs[i]=q/3.2
		var t:=(Vector3.RIGHT-n*n.x).normalized()
		if t.length_squared()<.5:t=Vector3.FORWARD
		tangents[i*4]=t.x;tangents[i*4+1]=t.y;tangents[i*4+2]=t.z;tangents[i*4+3]=-1.0
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_TANGENT]=tangents;arrays[Mesh.ARRAY_INDEX]=indices
	var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return result
