class_name DolomiteCliffFacetPilot
extends RefCounted
## Opt-in authored sub-grid fractured cliff geometry on surveyed native posts.
## Artwork, NOT a reconstruction of unsurveyed overhangs. Only coarse visual
## tiles; authoritative 1m streamed collision and matching fine visuals stay
## untouched. Core retains every original 2.5m survey post at exact elevation.
const NATIVE:=2.5
const TILE:=160.0
const INSET:=6.0
const MAX_VERTICAL:=3.2
const MAX_LATERAL:=.32
const MAX_TILES:=24
var profile:DolomiteSurveyTerrain
var origin:Vector2
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var uv:=PackedVector2Array()
var tangents:=PackedFloat32Array()
var colors:=PackedColorArray()
var metrics:Dictionary={}
static func allowed()->bool:return "--dolomite-survey-facet-pilot" in OS.get_cmdline_user_args() or mapwide_allowed()
static func mapwide_allowed()->bool:return "--dolomite-survey-facet-mapwide" in OS.get_cmdline_user_args()
# Select the steepest surveyed adaptive tiles; deterministic geographic
# criterion, not camera position or launch route. Actual source slope metric.
static func keys(mapwide:bool=false)->Dictionary:
	var j=JSON.parse_string(FileAccess.get_file_as_string(DolomiteSurveyCliffDetail.PATH+"schlern_visual_tiles.json"))
	if not j is Dictionary:return {}
	var eligible:Array=[]
	for r in j.get("tiles",[]):
		if (mapwide and float(r.fraction_45deg)>0.0) or (not mapwide and int(r.spacing_m)==2 and float(r.fraction_60deg)>=.30):eligible.append(r)
	eligible.sort_custom(func(a,b):
		var d:=float(a.fraction_60deg)-float(b.fraction_60deg)
		return d>0 if absf(d)>1e-7 else int(a.key[1])*32+int(a.key[0])<int(b.key[1])*32+int(b.key[0]))
	var out:Dictionary={}
	for i in (eligible.size() if mapwide else mini(eligible.size(),MAX_TILES)):
		var r:Dictionary=eligible[i];out[Vector2i(r.key[0],r.key[1])]=r
	return out
# Candidate ranking is camera-local and deterministic for a fixed pose. Every
# measured slope-bearing tile can be selected across the map; only 24 visual
# tiles resident. No fine collision tiles or physical movement are included.
static func select(candidates:Dictionary,centers:Dictionary,eye:Vector3,forward:Vector3,fov:float,pixels:float,excluded:Dictionary,limit:int=MAX_TILES)->Array[Vector2i]:
	var scores:Array[Dictionary]=[]
	var front:=forward.normalized()
	var right:=front.cross(Vector3.UP).normalized()
	if right.length_squared()<.5:right=Vector3.RIGHT
	var up:=right.cross(front).normalized()
	var tan_v:=tan(deg_to_rad(maxf(fov,10.0)*.5));var factor:=pixels/(2.0*tan_v)
	for k in candidates:
		if excluded.has(k) or not centers.has(k):continue
		var delta:Vector3=centers[k]-eye;var distance:=maxf(delta.length(),1.0);var depth:=delta.dot(front)
		var screen_size:=TILE*factor/distance
		if screen_size<18.0 or distance>6500.0:continue
		var row:Dictionary=candidates[k]
		var steep:=sqrt(float(row.fraction_60deg));var intermediate:=sqrt(float(row.fraction_45deg))
		var norm_h:=absf(delta.dot(right))/(maxf(depth,1.0)*tan_v*1.7778)
		var norm_v:=absf(delta.dot(up))/(maxf(depth,1.0)*tan_v)
		# Conservative relief-bearing tile sphere: steep faces span >160m
		# vertically, so don't cull a tall cliff by center height alone.
		var radius:=lerpf(115.0,230.0,steep)
		var slack_h:=radius/(maxf(depth,1.0)*tan_v*1.7778);var slack_v:=radius/(maxf(depth,1.0)*tan_v)
		if distance>240.0 and (depth<=0.0 or norm_h>1.0+slack_h or norm_v>1.0+slack_v):continue
		# Projected genuine steep-face significance outranks nearby flat
		# foreground when the camera is zoomed in on a distant massif.
		# For near oblique movement, preserve tiny individual real cliffs.
		var center_weight:=1.0-.45*clampf(sqrt(norm_h*norm_h+norm_v*norm_v),0.0,1.0)
		var slope_weight:=.08+.78*steep+.14*intermediate
		if distance<240.0:slope_weight=maxf(slope_weight,.55)
		var priority:=screen_size*center_weight*slope_weight
		scores.append({"key":k,"priority":priority})
	scores.sort_custom(func(a,b):
		var d:=float(a.priority)-float(b.priority)
		return d>0 if absf(d)>1e-7 else (a.key.y*32+a.key.x)<(b.key.y*32+b.key.x))
	var out:Array[Vector2i]=[]
	for i in mini(limit,scores.size()):out.append(scores[i].key)
	return out
static func random01(x:int,z:int,s:int)->float:
	# Integer harmonic-free spatial hash; different independent channels.
	var h:int=(x*73856093)^(z*19349663)^(s*83492791)
	h=(h^(h>>13))*1274126177;h=h^(h>>16)
	return float(h&0xffff)/65535.0
func _global(p:Vector2)->Vector3:return Vector3(p.x,profile.height(p.x,p.y),p.y)
func _normal(p:Vector3)->Vector3:
	return Vector3(profile.height(p.x-1.25,p.z)-profile.height(p.x+1.25,p.z),2.5,profile.height(p.x,p.z-1.25)-profile.height(p.x,p.z+1.25)).normalized()
func _vertex(p:Vector3,n:Vector3,facet:float)->void:
	vertices.append(Vector3(p.x-origin.x,p.y,p.z-origin.y));normals.append(n);uv.append(Vector2(p.x,p.z)/3.2)
	# White default for existing non-pilot material; optional terrain shader
	# can honor the real facet normal instead of replacing it by source atlas.
	colors.append(Color(1.0-facet*.8,1.0,1.0,1.0))
	var t:=(Vector3.RIGHT-n*n.x).normalized()
	if t.length_squared()<.5:t=Vector3.FORWARD
	tangents.append_array(PackedFloat32Array([t.x,t.y,t.z,-1.0]))
func _triangle(a:Vector3,b:Vector3,c:Vector3,facet:float=0.0)->void:
	var n:=(c-a).cross(b-a).normalized()
	if n.y<0.0:
		var swap:=b;b=c;c=swap;n=-n
	for p in [a,b,c]:
		var smooth:=_normal(p)
		_vertex(p,smooth.lerp(n,facet).normalized(),facet)
func _face(a:Vector3,b:Vector3,c:Vector3,ix:int,iz:int,split:int)->void:
	var n:=(c-a).cross(b-a).normalized()
	if n.y<0.0:
		var swap:=b;b=c;c=swap;n=-n
	metrics.base_triangles+=1
	# Avoid uniform faceting on the meadow/talus and preserve smooth normal
	# transitions on slopes. Vary fractured zones non-periodically by
	# 6x6m parent key and measured slope; no repeating noise stripes.
	var steep:=1.0-smoothstep(.19,.71,n.y)
	var choice:=random01(ix,iz,split+91)
	if steep<.05 or choice>lerpf(.18,.83,steep):
		_triangle(a,b,c,steep*.25)
		return
	var wa:=lerpf(.24,.43,random01(ix,iz,split+11))
	var wb:=lerpf(.23,.46,random01(ix,iz,split+22));var wc:=1.0-wa-wb
	var center:=a*wa+b*wb+c*wc
	var parent:=random01(floori(float(ix)/3.0),floori(float(iz)/3.0),97)
	var polarity:=1.0 if random01(ix,iz,split+51)>.44 else -1.0
	var scale:=steep*lerpf(.35,1.0,parent)*lerpf(.38,1.0,random01(ix,iz,split+37))
	var lateral:=Vector2(n.x,n.z).normalized()*MAX_LATERAL*scale*polarity
	# Constrain the authored center in the base triangle's XZ footprint.
	# This avoids overlapping/crossing height patches. Genuine overhangs
	# remain out of scope without an actual oblique 3D scan.
	var plane:=Vector2(center.x,center.z)
	var av:=Vector2(a.x,a.z);var bv:=Vector2(b.x,b.z);var cv:=Vector2(c.x,c.z)
	var sign0:=(bv-av).cross(cv-av)
	var trial:=plane+lateral
	for i in 5:
		var s1:=(bv-av).cross(trial-av)*sign0
		var s2:=(cv-bv).cross(trial-bv)*sign0
		var s3:=(av-cv).cross(trial-cv)*sign0
		if minf(s1,minf(s2,s3))>0.00001:break
		lateral*=.5;trial=plane+lateral
	var relief:=MAX_VERTICAL*scale*polarity
	center+=Vector3(lateral.x,relief,lateral.y)
	metrics.authored_centers+=1
	metrics.max_vertical=maxf(float(metrics.max_vertical),absf(relief))
	metrics.max_lateral=maxf(float(metrics.max_lateral),lateral.length())
	metrics.max_normal_offset=maxf(float(metrics.max_normal_offset),absf(Vector3(lateral.x,relief,lateral.y).dot(n)))
	var faceting:=lerpf(.33,.72,steep)*lerpf(.65,1.0,parent)
	_triangle(a,b,center,faceting);_triangle(b,c,center,faceting);_triangle(c,a,center,faceting)
func _side(outer:Array[Vector3],inner:Array[Vector3])->void:
	# Exactly one trapezoid per side. Monotonic normalized edge positions;
	# no displacement on source or tile border; original visual seam stays.
	var i:=0;var j:=0
	while i<outer.size()-1 or j<inner.size()-1:
		var oi:=float(i+1)/float(outer.size()-1) if i<outer.size()-1 else INF
		var ij:=float(j+1)/float(inner.size()-1) if j<inner.size()-1 else INF
		if oi<=ij:
			_triangle(outer[i],outer[i+1],inner[j]);i+=1
		else:
			_triangle(outer[i],inner[j+1],inner[j]);j+=1
func build_arrays(terrain:DolomiteSurveyTerrain,k:Vector2i,spacing:int)->Dictionary:
	profile=terrain;origin=profile.minimum+Vector2(k)*TILE
	vertices.clear();normals.clear();uv.clear();tangents.clear();colors.clear()
	metrics={"source_posts":0,"authored_centers":0,"base_triangles":0,"max_vertical":0.0,"max_lateral":0.0,"max_normal_offset":0.0,"max_source_post_error":0.0,"boundary_vertices":0}
	var a:=profile.field.origin
	var x0:=ceili((origin.x+INSET-a.x)/NATIVE);var z0:=ceili((origin.y+INSET-a.y)/NATIVE)
	var x1:=floori((origin.x+TILE-INSET-a.x)/NATIVE);var z1:=floori((origin.y+TILE-INSET-a.y)/NATIVE)
	var w:=x1-x0+1;var h:=z1-z0+1
	var posts:=PackedVector3Array();posts.resize(w*h)
	for iz in h:
		for ix in w:
			var srcx:=x0+ix;var srcz:=z0+iz;var p:=a+Vector2(srcx,srcz)*NATIVE
			var source_y:=float(profile.field.values[srcz*profile.field.width+srcx])-profile.datum_m
			var v:=Vector3(p.x,source_y,p.y);posts[iz*w+ix]=v
			metrics.source_posts+=1
			metrics.max_source_post_error=maxf(float(metrics.max_source_post_error),absf(profile.height(p.x,p.y)-source_y))
	for iz in h-1:
		for ix in w-1:
			var i:=iz*w+ix;var v0:=posts[i];var v1:=posts[i+1];var v2:=posts[i+w];var v3:=posts[i+w+1]
			# True surveyed cell corners preserved; choose shorter 3D diagonal,
			# which avoids a repeated single diagonal across rock faces.
			if v0.distance_squared_to(v3)<v1.distance_squared_to(v2):
				_face(v0,v1,v3,x0+ix,z0+iz,0);_face(v0,v3,v2,x0+ix,z0+iz,1)
			else:
				_face(v0,v1,v2,x0+ix,z0+iz,0);_face(v1,v3,v2,x0+ix,z0+iz,1)
	var edges:=TILE/int(spacing)
	for side in 4:
		var outer:Array[Vector3]=[];var inner:Array[Vector3]=[]
		for q in int(edges)+1:
			var t:=float(q*spacing);var p:=Vector2(t,0) if side==0 else (Vector2(TILE,t) if side==1 else (Vector2(TILE-t,TILE) if side==2 else Vector2(0,TILE-t)))
			outer.append(_global(origin+p));metrics.boundary_vertices+=1
		var length:=w if side==0 or side==2 else h
		for q in length:
			var index:=q if side==0 else (q*w+w-1 if side==1 else ((h-1)*w+(w-1-q) if side==2 else (h-1-q)*w))
			inner.append(posts[index])
		_side(outer,inner)
	metrics.triangles=vertices.size()/3
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX);arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_TANGENT]=tangents;arr[Mesh.ARRAY_COLOR]=colors
	return {"arrays":arr,"metrics":metrics.duplicate()}
func build(terrain:DolomiteSurveyTerrain,k:Vector2i,spacing:int)->ArrayMesh:
	var data:=build_arrays(terrain,k,spacing);return make_mesh(data.arrays)
static func make_mesh(arr:Array)->ArrayMesh:
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);return mesh
