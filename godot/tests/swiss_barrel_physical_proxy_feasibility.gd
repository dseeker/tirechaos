extends RefCounted
## Main-thread source adapter retained for the existing feasibility QA.
## Actual clipping has moved to the pure numeric worker-safe helper.
const Numeric=preload("res://tests/swiss_barrel_numeric_proxy.gd")
const BANDS:=Numeric.BANDS
const MIN_CLIP_M:=Numeric.MIN_CLIP_M
const MARGIN:=Numeric.MARGIN
static var _cache:Dictionary={}
static func clip_poly(poly:PackedVector3Array,n:Vector3,s:float,cut:PackedVector3Array)->Dictionary:return Numeric.clip_poly(poly,n,s,cut)
static func support(pts:PackedVector3Array,n:Vector3)->float:return Numeric.support(pts,n)
static func source_faces(src:Dictionary)->Array[PackedVector3Array]:return Numeric.source_faces(src)
static func numeric_source(src:Dictionary)->Dictionary:
	# Main thread alone resolves Mesh and copies exact imported positions.
	var visible:PackedVector3Array=src.mesh.get_faces()
	for i in visible.size():visible[i]-=Vector3(src.center)
	return {"hull":src.hull,"indices":src.faces,"visible":visible}
static func prepare(src:Dictionary)->Dictionary:
	if not _cache.is_empty() and _cache.mesh==src.mesh:return _cache.data
	var data:=numeric_source(src)
	var cache:=Numeric.prepare(data.hull,data.indices,data.visible)
	if cache.is_empty():return {}
	_cache={"mesh":src.mesh,"data":cache}
	return cache
static func build(src:Dictionary,visible:PackedVector3Array,patches:Array,scale:float)->Dictionary:
	return Numeric.build(prepare(src),visible,patches,scale)
