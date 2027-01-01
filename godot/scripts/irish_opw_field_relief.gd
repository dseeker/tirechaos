extends RefCounted
## OPW actual 2 m bare-earth source crops in a geographically inspired
## Irish game composite. Source payloads retain exact centimetres and mask
## completeness; no source NoData interpolation or synthetic gap filling.
## Source locations are not this game's geography. One shared physical height.
const MEADOWS=preload("res://scripts/irish_rolling_meadows.gd")
const ROOT="res://assets/elevation/irish_opw_fields/"
const FIELD_SPECS:=[
	{"id":"suir_a","origin":Vector2(128.,-220.),"width":140,"height":140,"transpose":false,"gain":.90,"hash":"f5c4a79fb2549cf99d68271bcfa9bc149b8e9e1dab7925cf3709321169110a6a"},
	{"id":"suir_b","origin":Vector2(326.,-220.),"width":240,"height":180,"transpose":false,"gain":.75,"hash":"d57608cc081fdd113f6562fd2e34191994c252085280d52fe1652bcb0d4cbb0d"},
	{"id":"suir_c","origin":Vector2(188.,-10.),"width":180,"height":240,"transpose":true,"gain":.90,"hash":"ecede626665c9fe6e8bf870b81f866a449afef712036155e5fb90ec0caba45ec"},
	{"id":"west_e","origin":Vector2(160.,70.),"width":100,"height":100,"transpose":false,"gain":.85,"hash":"d8bebdc68d7cc6884b8ee49643eed7469d74f709453203eb2c1e445827933123"},
	{"id":"donegal_f","origin":Vector2(500.,58.),"width":100,"height":180,"transpose":true,"gain":1.0,"hash":"27495ac44659755e1dcdb5687cf0d6633be4a95bbea0a725460a40ee6ec8c821"}
]
const KERNEL:=[1.,4.,6.,4.,1.]
class FieldPatch:
	var id:String
	var origin:Vector2
	var extent:Vector2
	var width:int
	var height:int
	var transposed:bool
	var gain:float
	var source_hash:String
	var values:PackedFloat32Array
	func weight(p:Vector2)->float:
		var q:=p-origin
		var m:=minf(minf(q.x,q.y),minf(extent.x-q.x,extent.y-q.y))
		return smoothstep(0.,62.,m) if m>0. else 0.
	func sample(p:Vector2)->float:
		var q:Vector2=(p-origin)*.5
		if transposed:q=Vector2(q.y,q.x)
		var x:int=clampi(floori(q.x),0,width-2)
		var y:int=clampi(floori(q.y),0,height-2)
		var u:float=clampf(q.x-float(x),0.,1.)
		var v:float=clampf(q.y-float(y),0.,1.)
		var i:=y*width+x
		return gain*lerpf(lerpf(values[i],values[i+1],u),lerpf(values[i+width],values[i+width+1],u),v)
var _patches:Array[FieldPatch]=[]
var load_ms:=0.0
func configure()->bool:
	_patches.clear()
	var start:=Time.get_ticks_usec()
	for spec in FIELD_SPECS:
		var patch:=_read_patch(spec)
		if patch==null:
			_patches.clear()
			return false
		_patches.append(patch)
	load_ms=float(Time.get_ticks_usec()-start)*.001
	return _patches.size()==FIELD_SPECS.size()
func _read_patch(spec:Dictionary)->FieldPatch:
	var r:=ResourceLoader.load(ROOT+String(spec.id)+".tres")
	if r==null:return null
	var w:int=int(r.get_meta("width",-1));var h:int=int(r.get_meta("height",-1))
	if w!=int(spec.width) or h!=int(spec.height):return null
	var cm_origin:int=int(r.get_meta("cm_origin",-999999))
	var plane:Vector3=r.get_meta("plane",Vector3.INF)
	if not plane.is_finite() or cm_origin<0:return null
	var source:=Marshalls.base64_to_raw(String(r.get_meta("gzip_cm_le","")))
	var raw:=source.decompress(w*h*2,FileAccess.COMPRESSION_GZIP)
	if raw.size()!=w*h*2:return null
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
	var digest:=hash.finish().hex_encode()
	if digest!=String(spec.hash) or digest!=String(r.get_meta("raw_sha256","")):return null
	var out:=FieldPatch.new()
	out.id=String(spec.id);out.origin=spec.origin;out.width=w;out.height=h
	out.transposed=bool(spec.transpose);out.gain=float(spec.gain);out.source_hash=digest
	out.extent=Vector2(h-1,w-1)*2. if out.transposed else Vector2(w-1,h-1)*2.
	var a:=PackedFloat32Array();a.resize(w*h)
	var temp:=PackedFloat32Array();temp.resize(w*h)
	var values:=PackedFloat32Array();values.resize(w*h)
	for y in range(h):
		for x in range(w):
			var i:=y*w+x
			# Source centimetres are lossless. The plane removes source absolute
			# altitude and overall slope so the fictional descent's large-scale
			# drop stays intact. A finite 5-tap low-pass controls tire-local
			# survey roughness; the source has zero missing samples.
			var actual:=float(cm_origin+raw.decode_u16(i*2))*.01
			a[i]=actual-(plane.x+plane.y*float(x)*2.+plane.z*float(y)*2.)
	for y in range(h):
		for x in range(w):
			var total:=0.
			for k in range(5):total+=float(KERNEL[k])*a[y*w+clampi(x+k-2,0,w-1)]
			temp[y*w+x]=total*.0625
	for y in range(h):
		for x in range(w):
			var total:=0.
			for k in range(5):total+=float(KERNEL[k])*temp[clampi(y+k-2,0,h-1)*w+x]
			values[y*w+x]=total*.0625
	out.values=values
	return out
static func protection(x:float,z:float,lower:bool=false)->float:
	# Leave the entire protected early rolling starter, outer geomorphology
	# sectors, polygonal water masks, wetland bank shoulders and river
	# longitudinal datum untouched. Continuous fades begin OUTSIDE those
	# exact areas, never alter water crossings or source placement.
	if x<=116. or x>=840. or absf(z)>=220.:return 0.
	var m:=smoothstep(116.,174.,x)*(1.-smoothstep(782.,840.,x))*(1.-smoothstep(160.,220.,absf(z)))
	var protected_bank:=maxf(28.,MEADOWS.river_bank_extent(x,lower)+3.) if lower else 28.
	m*=smoothstep(protected_bank,protected_bank+48.,absf(z-MEADOWS.river_center(x,lower)))
	if m<=0.:return 0.
	var p:=Vector2(x,z)
	for plan in MEADOWS.POND_PLANS:
		var d:=((p-Vector2(plan.center))/Vector2(plan.radii)).length()
		var radii:Vector2=plan.radii
		# Express the fade outside the protected pond contour in physical
		# metres, not normalized radius; a small pond otherwise has a steep
		# artificial shoulder even though its actual water mask is unchanged.
		m*=smoothstep(0.,42.,(d-4.6)*minf(radii.x,radii.y))
		if m<=0.:return 0.
	return m
func correction(x:float,z:float,old_rolling:float,lower:bool=false)->float:
	if _patches.is_empty():return 0.
	var m:=protection(x,z,lower)
	if m<=0.:return 0.
	var p:=Vector2(x,z)
	var total:=0.
	var sum:=0.
	var uncovered:=1.
	for patch in _patches:
		var w:=patch.weight(p)
		if w<=0.:continue
		sum+=w*patch.sample(p);total+=w
		uncovered*=1.-w
	if total<=0.:return 0.
	# In a broad fully covered field replace the old periodic relief with
	# real source residual; overlapping source fields cross-fade, no seams.
	return (sum/total-old_rolling)*(1.-uncovered)*m
func replacement_weight(x:float,z:float,lower:bool=false)->float:
	# Exact analytic coefficient of original authored rolling displaced by the
	# existing native OPW source. Used only when a separate broad saddle
	# candidate needs to avoid removing any true native field relief.
	if _patches.is_empty():return 0.
	var m:=protection(x,z,lower)
	if m<=0.:return 0.
	var p:=Vector2(x,z);var uncovered:=1.
	for patch in _patches:uncovered*=1.-patch.weight(p)
	return (1.-uncovered)*m
func local_source_contour(id:String,q:Vector2)->float:
	# Measured source-local metre position, independent of protected world
	# blend/mask. Never clamp or extrapolate an absent source crop.
	for patch in _patches:
		if patch.id!=id:continue
		if q.x<0. or q.y<0. or q.x>patch.extent.x or q.y>patch.extent.y:return NAN
		return patch.sample(patch.origin+q)
	return NAN
func diagnostics()->Dictionary:
	var rows:Array[Dictionary]=[]
	var posts:=0
	for patch in _patches:
		posts+=patch.values.size()
		rows.append({"id":patch.id,"source_hash":patch.source_hash,"posts":patch.values.size(),"origin":[patch.origin.x,patch.origin.y],"extent":[patch.extent.x,patch.extent.y],"gain":patch.gain,"transposed":patch.transposed})
	return {"count":_patches.size(),"posts":posts,"source_spacing_m":2.,"load_ms":load_ms,"patches":rows}
