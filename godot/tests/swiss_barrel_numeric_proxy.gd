extends RefCounted
## Pure numeric source hull clipping. No engine Nodes, Mesh, Shape or
## PhysicsServer access and no mutable static cache. Worker-safe inputs
## and outputs are isolated value-only packed arrays/dictionaries.
const BANDS:=8
const OVERLAP_SOURCE_M:=.006
const MIN_CLIP_M:=.003
const MIN_EPS:=.0000001
const MARGIN:=.001

static func clip_poly(poly:PackedVector3Array,n:Vector3,s:float,cut:PackedVector3Array)->Dictionary:
	var out:=PackedVector3Array()
	if poly.size()<3:return {"poly":out,"cut":cut}
	var a:=poly[-1];var da:=n.dot(a)-s
	for b in poly:
		var db:=n.dot(b)-s
		if (da<=MIN_EPS)!=(db<=MIN_EPS):
			var t:=clampf(da/(da-db),0.,1.);var q:=a.lerp(b,t)
			out.append(q);cut.append(q)
		if db<=MIN_EPS:out.append(b)
		a=b;da=db
	return {"poly":out,"cut":cut}

static func clip_faces(faces:Array[PackedVector3Array],n:Vector3,s:float)->Array[PackedVector3Array]:
	var out:Array[PackedVector3Array]=[];var cut:=PackedVector3Array()
	for poly in faces:
		var result:=clip_poly(poly,n,s,cut);cut=result.cut
		if result.poly.size()>=3:out.append(result.poly)
	var distinct:Dictionary={}
	for p in cut:distinct[p.snapped(Vector3.ONE*.000001)]=p
	if distinct.size()>=3:
		var caps:Array=distinct.values();var c:=Vector3.ZERO
		for p:Vector3 in caps:c+=p
		c/=float(caps.size())
		var x:=Vector3.RIGHT.slide(n).normalized()
		if x.length_squared()<.5:x=Vector3.BACK.slide(n).normalized()
		var z:=n.cross(x).normalized()
		caps.sort_custom(func(a,b):return atan2((a-c).dot(z),(a-c).dot(x))<atan2((b-c).dot(z),(b-c).dot(x)))
		out.append(PackedVector3Array(caps))
	return out

static func points(faces:Array[PackedVector3Array])->PackedVector3Array:
	var seen:Dictionary={};var out:=PackedVector3Array()
	for poly in faces:
		for p in poly:
			var key:=p.snapped(Vector3.ONE*.000001)
			if not seen.has(key):seen[key]=true;out.append(p)
	return out

static func support(pts:PackedVector3Array,n:Vector3)->float:
	var best:=-INF
	for p in pts:best=maxf(best,p.dot(n))
	return best

static func source_faces(src:Dictionary)->Array[PackedVector3Array]:
	var out:Array[PackedVector3Array]=[]
	var hull:PackedVector3Array=src.hull;var indices:PackedInt32Array=src.faces
	for i in range(0,indices.size(),3):
		out.append(PackedVector3Array([hull[indices[i]],hull[indices[i+1]],hull[indices[i+2]]]))
	return out

# Static source identity and y coordinates are immutable for this existing
# asset. Cache exact base slabs and triangle/edge witnesses in source space;
# all runtime candidate builds would still need an asynchronous budget.
static func prepare(source_hull:PackedVector3Array,indices:PackedInt32Array,source_visible:PackedVector3Array)->Dictionary:
	if source_hull.size()<4 or source_hull.size()>512 or indices.is_empty() or indices.size()>4096 or indices.size()%3!=0 or source_visible.is_empty() or source_visible.size()>20000 or source_visible.size()%3!=0:return {}
	for q in source_hull:
		if not q.is_finite():return {}
	for q in source_visible:
		if not q.is_finite():return {}
	for i in indices:
		if i<0 or i>=source_hull.size():return {}
	var lo:=INF;var hi:=-INF
	for p in source_hull:lo=minf(lo,p.y);hi=maxf(hi,p.y)
	var band_height:=(hi-lo)/BANDS
	var overlap:=minf(band_height*.20,OVERLAP_SOURCE_M)
	var source:=source_faces({"hull":source_hull,"faces":indices})
	var slabs:Array[Dictionary]=[]
	for band in BANDS:
		var bottom:=maxf(lo,lo+band*band_height-overlap)
		var top:=minf(hi,lo+(band+1)*band_height+overlap)
		var geom:=clip_faces(clip_faces(source,Vector3.DOWN,-bottom),Vector3.UP,top)
		var original:=points(geom)
		if original.size()<4:return {}
		# Maximum affine support of a triangle clipped to y planes is at
		# retained source vertices or exact source edges/plane intersections.
		# Dent deformation leaves y unchanged, so witness indices and lerps
		# are identical on every original-topology deformed mesh.
		var direct:=PackedInt32Array();var edges:=PackedInt32Array();var fractions:=PackedFloat32Array()
		for i in range(0,source_visible.size(),3):
			var a:=source_visible[i];var b:=source_visible[i+1];var c:=source_visible[i+2]
			if maxf(a.y,maxf(b.y,c.y))<bottom or minf(a.y,minf(b.y,c.y))>top:continue
			for j in 3:
				var k:=i+j;var p:=source_visible[k]
				if p.y>=bottom and p.y<=top:direct.append(k)
				var next:=i+(j+1)%3;var q:=source_visible[next]
				for y in [bottom,top]:
					if (p.y<y and q.y>y) or (p.y>y and q.y<y):
						edges.append(k);edges.append(next);fractions.append((y-p.y)/(q.y-p.y))
		slabs.append({"geom":geom,"original":original,"bottom":bottom,"top":top,"direct":direct,"edges":edges,"fractions":fractions})
	return {"visible":source_visible,"slabs":slabs,"overlap":overlap}

static func build(cache:Dictionary,visible:PackedVector3Array,patches:Array,scale:float)->Dictionary:
	if cache.is_empty() or visible.is_empty() or visible.size()%3!=0 or not is_finite(scale) or scale<=.01 or scale>4.0 or patches.is_empty() or patches.size()>5:return {}
	if cache.is_empty() or cache.visible.size()!=visible.size():return {}
	var original_visible:PackedVector3Array=cache.visible
	for i in visible.size():
		if not visible[i].is_finite() or absf(visible[i].y-original_visible[i].y)>.000001:return {}
	var dirs:Array[Vector3]=[]
	for p in patches:
		if not p is Dictionary or not p.has("angle") or typeof(p.angle) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(p.angle)):return {}
		dirs.append(Vector3(cos(float(p.angle)),0,sin(float(p.angle))))
	var slabs:Array[Dictionary]=[];var changed:=0;var max_clip:=0.
	for base:Dictionary in cache.slabs:
		var geom:Array[PackedVector3Array]=[];geom.assign(base.geom)
		var original:PackedVector3Array=base.original
		var visual_support:Array[float]=[]
		for dir in dirs:visual_support.append(-INF)
		for index:int in base.direct:
			var p:=visible[index]
			for k in dirs.size():visual_support[k]=maxf(visual_support[k],p.dot(dirs[k]))
		for i in base.fractions.size():
			var p:=visible[base.edges[i*2]].lerp(visible[base.edges[i*2+1]],base.fractions[i])
			for k in dirs.size():visual_support[k]=maxf(visual_support[k],p.dot(dirs[k]))
		var clips:Array[Dictionary]=[]
		for k in dirs.size():
			var d:=dirs[k];var original_support:=support(original,d)
			var clipped_support:=visual_support[k]
			if not is_finite(clipped_support):return {}
			# Retain a quarter of the visible dent as physical safety backing;
			# shape never cuts inside actual visible source triangle support.
			var clip:=maxf(0.,original_support-clipped_support)*.75
			if clip*scale<MIN_CLIP_M:continue
			var plane:=original_support-clip
			geom=clip_faces(geom,d,plane)
			clips.append({"normal":d,"support":plane,"visual_support":clipped_support,"physical_clip_m":clip*scale})
			max_clip=maxf(max_clip,clip*scale)
		var hull:=points(geom)
		if hull.size()<4:return {}
		var physical:=PackedVector3Array()
		for q in hull:physical.append(q*scale)
		if not clips.is_empty():changed+=1
		slabs.append({"points":physical,"bottom":float(base.bottom)*scale,"top":float(base.top)*scale,"clips":clips})
	if changed==0:return {}
	return {"bands":slabs,"changed":changed,"max_clip_m":max_clip,"overlap_m":float(cache.overlap)*scale}
