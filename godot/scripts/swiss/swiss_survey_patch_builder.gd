class_name SwissSurveyPatchBuilder
extends RefCounted
## Pure data worker. Never accesses scene nodes, Renderer, PhysicsServer,
## ResourceLoader or mutable game state. Each job owns a frozen source snapshot.
const ORIGIN:=Vector2(-4960,-5280)
const D:=1025
const W:=83
const MICRO:=160.0
const TILE_POSTS:=321
var base:PackedFloat32Array
var ponds:Array
var residual:PackedByteArray
var micro:Vector2i
var origin:Vector2
var coarse:Vector2i
var mapped_road_roles:=PackedByteArray()
func build(job:Dictionary)->Dictionary:
	var t:=Time.get_ticks_usec()
	base=job.base;ponds=job.ponds;micro=job.key;origin=ORIGIN+Vector2(micro)*MICRO;coarse=Vector2i(floori(micro.x/4.),floori(micro.y/4.))
	residual=job.get("residual",PackedByteArray())
	mapped_road_roles=job.get("mapped_road_roles",PackedByteArray())
	if residual.is_empty():
		var path:String=job.get("source_path","")
		if path.is_empty() or not FileAccess.file_exists(path):return {"key":micro,"valid":false,"status":"unavailable"}
		var packed:=FileAccess.get_file_as_bytes(path)
		if packed.is_empty():return {"key":micro,"valid":false,"status":"corrupt_empty"}
		# The caller supplies the path from the authoritative pilot/full policy.
		residual=packed.decompress(TILE_POSTS*TILE_POSTS*2,FileAccess.COMPRESSION_DEFLATE)
	if residual.size()!=TILE_POSTS*TILE_POSTS*2:return {"key":micro,"valid":false,"status":"corrupt_decode"}
	var heights:=PackedFloat32Array();heights.resize(W*W)
	for z in W:
		for x in W:heights[z*W+x]=_post(origin+Vector2(x-1,z-1)*2.0)
	var verts:=PackedVector3Array();var normals:=PackedVector3Array();var idx:=PackedInt32Array()
	verts.resize(81*81);normals.resize(81*81)
	for z in 81:
		for x in 81:
			var p:=origin+Vector2(x,z)*2.0;var j:=(z+1)*W+x+1;var i:=z*81+x;var w:=_weight(p)
			verts[i]=Vector3(x*2.,heights[j],z*2.)
			if w>0:
				var n:=Vector3(heights[j-1]-heights[j+1],4.,heights[j-W]-heights[j+W]).normalized()
				normals[i]=n if w>=.999 else _base_visual_normal(p).lerp(n,w).normalized()
			else:normals[i]=_base_visual_normal(p)
	idx.resize(80*80*6);var f:=0
	for z in 80:
		for x in 80:
			var i:=z*81+x
			for j in [i,i+1,i+81,i+1,i+82,i+81]:idx[f]=j;f+=1
	var groups:Dictionary={}
	for i in range(0,idx.size(),3):
		var a:=verts[idx[i]];var b:=verts[idx[i+1]];var c:=verts[idx[i+2]];var mid:=Vector3(origin.x,0,origin.y)+(a+b+c)/3.0
		var kind:=_kind(mid,(c-a).cross(b-a).normalized().y)
		if not groups.has(kind):groups[kind]=[]
		var faces:Array=groups[kind];faces.append(a);faces.append(b);faces.append(c)
	for kind in groups.keys():groups[kind]=PackedVector3Array(groups[kind])
	return {"key":micro,"valid":true,"heights":heights,"vertices":verts,"normals":normals,"indices":idx,"faces":groups,"ms":float(Time.get_ticks_usec()-t)/1000.0}
func _sample(ix:int,iz:int,ponds_enabled:=true)->float:
	var h:float=base[clampi(iz,0,D-1)*D+clampi(ix,0,D-1)]-1000.0
	if not ponds_enabled:return h
	var p:=ORIGIN+Vector2(ix,iz)*10.0
	for pond in ponds:
		var d:float=p.distance_to(pond.center)/float(pond.radius)
		if d<1.0:
			var desired:float=float(pond.level)+lerpf(-float(pond.depth),.20,smoothstep(.12,.78,d));h=lerpf(desired,h,smoothstep(.80,1.,d))
	return h
func _base(p:Vector2,with_ponds:=true)->float:
	var g:Vector2=(p-ORIGIN)/10.0;var u:=clampf(g.x,0.,1024.);var v:=clampf(g.y,0.,1024.);var ix:=mini(int(u),1023);var iz:=mini(int(v),1023);u-=float(ix);v-=float(iz)
	var h00:=_sample(ix,iz,with_ponds);var h10:=_sample(ix+1,iz,with_ponds);var h01:=_sample(ix,iz+1,with_ponds)
	if u+v<=1:return h00+(h10-h00)*u+(h01-h00)*v
	var h11:=_sample(ix+1,iz+1,with_ponds);return h11+(h01-h11)*(1-u)+(h10-h11)*(1-v)
func _edge(p:Vector2)->float:
	var q:=p-origin;return smoothstep(0.,8.,minf(minf(q.x,MICRO-q.x),minf(q.y,MICRO-q.y)))
func _weight(p:Vector2)->float:
	var w:=_edge(p)
	for pond in ponds:
		var d:float=p.distance_to(pond.center);var radius:float=pond.radius;w*=smoothstep(radius*1.05,radius+18.,d)
	return w
func _post(p:Vector2)->float:
	var with_ponds:=false
	for pond in ponds:
		if p.distance_to(pond.center)<float(pond.radius)+15.:with_ponds=true;break
	var h:=_base(p,with_ponds);var w:=_weight(p)
	if w<=0:return h
	var q:Vector2=(p-ORIGIN-Vector2(coarse)*640.)/2.;var x:=clampi(roundi(q.x),0,TILE_POSTS-1);var z:=clampi(roundi(q.y),0,TILE_POSTS-1)
	return h+float(residual.decode_s16((z*TILE_POSTS+x)*2))*.01*w
func _vn(ix:int,iz:int)->Vector3:return Vector3(_sample(ix-1,iz)-_sample(ix+1,iz),20.,_sample(ix,iz-1)-_sample(ix,iz+1)).normalized()
func _base_visual_normal(p:Vector2)->Vector3:
	var g:Vector2=(p-ORIGIN)/10.;var u:=clampf(g.x,0.,1024.);var v:=clampf(g.y,0.,1024.);var ix:=mini(int(u),1023);var iz:=mini(int(v),1023);u-=float(ix);v-=float(iz)
	return _vn(ix,iz).lerp(_vn(ix+1,iz),u).lerp(_vn(ix,iz+1).lerp(_vn(ix+1,iz+1),u),v).normalized()
func _kind(p:Vector3,ny:float)->String:
	for pond in ponds:
		if Vector2(p.x,p.z).distance_to(pond.center)<float(pond.radius)*1.02 and p.y<float(pond.level):return "WATER"
	var road:=SwissRegionalRoadMask.kind_at(mapped_road_roles,Vector2(p.x,p.z))
	if not road.is_empty():return road
	var altitude:=p.y+1000.;var snowline:=2100.+90.*sin(p.x*.004+p.z*.003)+70.*cos(p.z*.006-p.x*.003)
	if altitude>snowline-45. and ny>.74 and (sin(p.x*.013+p.z*.011)*cos(p.z*.018-p.x*.007)>.46 or ny>.96):return "ICE"
	if altitude>snowline and ny>.66:return "POWDER"
	return "ROCK" if ny<.76 else "GRASS"
