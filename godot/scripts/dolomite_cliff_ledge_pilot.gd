class_name DolomiteCliffLedgePilot
extends DolomiteCliffFacetPilot
## Authored contiguous stratigraphic relief veneer on the original native
## measured core. Underlying source surface and all collision unchanged.
## NOT a surveyed overhang or a reconstruction of actual visible rock beds.
const MAX_DEPTH:=4.8
const MAX_OVERLAY_TRIANGLES:=15000
const EMBED:=.20
const BED_SPACING:=22.0
const MIN_INSET:=9.0
const MAX_INSET:=151.0
var warp:=FastNoiseLite.new()
var joint:=FastNoiseLite.new()
var macro:=FastNoiseLite.new()
var relief_metrics:Dictionary={}
var simplification:=0
static func ledges_allowed()->bool:return "--dolomite-survey-facet-ledges" in OS.get_cmdline_user_args()
# Remove previous per-triangle fans; exact native corner data, smooth
# survey normals and existing transition ring remain underlying geometry.
func _face(a:Vector3,b:Vector3,c:Vector3,_ix:int,_iz:int,_split:int)->void:
	metrics.base_triangles+=1;_triangle(a,b,c,0.0)
# Nonperiodic bed intervals, 6..38m. Warped strata across a variable natural
# face; no uniform sinusoidal contour stripes or isolated stamped lozenges.
func _bed(i:int)->float:return float(i)*BED_SPACING+lerpf(-8.0,8.0,random01(i,93,43))
func _q(p:Vector3)->float:return p.y+.045*p.x-.025*p.z+13.0*warp.get_noise_3d(p.x,p.y*.46,p.z)+5.0*macro.get_noise_2d(p.x,p.z)
func _vertex_data(p:Vector3,n:Vector3)->Dictionary:return {"p":p,"n":n,"q":_q(p)}
func _clip(poly:Array,bound:float,keep_high:bool)->Array:
	var out:Array=[]
	if poly.is_empty():return out
	var prev:Dictionary=poly[-1];var vprev:=float(prev.q);var before:=vprev>=bound-1e-8 if keep_high else vprev<=bound+1e-8
	for item in poly:
		var cur:Dictionary=item;var vcur:=float(cur.q);var inside:=vcur>=bound-1e-8 if keep_high else vcur<=bound+1e-8
		if before!=inside:
			var t:=clampf((bound-vprev)/(vcur-vprev),0.0,1.0)
			out.append({"p":Vector3(prev.p).lerp(cur.p,t),"n":Vector3(prev.n).lerp(cur.n,t).normalized(),"q":bound})
		if inside:out.append(cur)
		prev=cur;vprev=vcur;before=inside
	return out
func _strength(p:Vector3,n:Vector3)->float:
	var local:=Vector2(p.x-origin.x,p.z-origin.y)
	# Fade from exact shared tile boundary to natural isolated steep regions.
	# Entire overlay ends embedded before the original transition ring.
	var edge:=minf(minf(local.x,local.y),minf(TILE-local.x,TILE-local.y))
	var mask:=smoothstep(8.5,23.0,edge)*(1.0-smoothstep(.22,.62,n.y))
	# Joint groups and interrupted bedding; not repeated globally. Vertical
	# face shares XZ coordinates, hence faults naturally run down the wall.
	var joints:=joint.get_noise_2d(p.x,p.z)
	var discontinuity:=smoothstep(-.40,.23,joints)
	var regional:=.5+.5*macro.get_noise_3d(p.x,p.y*.52,p.z)
	return mask*lerpf(.18,1.0,discontinuity)*lerpf(.52,1.0,regional)
func _depth(item:Dictionary,bed:int,lo:float,hi:float,d0:float,d1:float)->float:
	var p:Vector3=item.p;var n:Vector3=item.n
	var phase:=clampf((float(item.q)-lo)/maxf(hi-lo,.001),0.0,1.0)
	# Relief amplitude varies irregularly by elevation family and local joint
	# coherence. Underlying source anchors stay untouched in surface zero.
	var a:=lerpf(2.6,MAX_DEPTH,random01(bed,97,5))
	# Different beds terminate at different joint columns rather than
	# wrapping every formation in uniform, repetitive horizontal ribbons.
	var bed_joint:=smoothstep(-.30,.35,joint.get_noise_3d(p.x,float(bed)*19.0,p.z))
	var interruption:=lerpf(.10,1.0,bed_joint)
	# Independent slowly varying buttresses retain sculptural volume even
	# at stratigraphic troughs. Both functions continuous at shared edges.
	var mass:=smoothstep(-.17,.48,macro.get_noise_3d(p.x,p.y*.80,p.z))*1.7
	var strength:=_strength(p,n)
	return -EMBED+strength*minf(MAX_DEPTH,mass+a*interruption*lerpf(d0,d1,phase))
func _emit(v:Vector3,n:Vector3)->void:
	vertices.append(Vector3(v.x-origin.x,v.y,v.z-origin.y));normals.append(n);uv.append(Vector2(v.x,v.z)/3.2);colors.append(Color(.08,0.0,1.0,1.0))
	var tangent:=(Vector3.RIGHT-n*n.x).normalized()
	if tangent.length_squared()<.5:tangent=Vector3.FORWARD
	tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,-1.0]))
func _offset(item:Dictionary,d:float)->Vector3:
	var p:Vector3=item.p;var n:Vector3=item.n
	# Nearly horizontal extrusion creates actual terrace/shelf shoulders,
	# rather than changing y of narrow projected cells into scratches.
	var outward:=Vector3(n.x,n.y*.20,n.z).normalized()
	return p+outward*d
func _piece(poly:Array,bed:int,lo:float,hi:float,d0:float,d1:float)->void:
	if poly.size()<3:return
	var depths:Array[float]=[];var pp:Array[Vector3]=[];var max_d:=-INF
	for v in poly:
		var d:=_depth(v,bed,lo,hi,d0,d1);depths.append(d);max_d=maxf(max_d,d);pp.append(_offset(v,d))
	# Never draw a duplicate coplanar survey triangle. At mask/bed trough
	# the veneer embeds behind the real source and naturally disappears.
	if max_d<.025:return
	for i in range(1,poly.size()-1):
		var a:=pp[0];var b:=pp[i];var c:=pp[i+1]
		var face:=(c-a).cross(b-a);var area:=face.length()*.5
		if area<.006:continue
		var source_n:=(Vector3(poly[0].n)+Vector3(poly[i].n)+Vector3(poly[i+1].n)).normalized()
		var n:=face.normalized()
		# Retain connectivity/winding along adjacent measured triangles; a
		# true shoulder can be steep or gently downward. Do not orient by Y.
		var alignment:=n.dot(source_n)
		if alignment<-.05:
			relief_metrics.rejected_fold_triangles+=1;continue
		var swap:=alignment<0.0
		if swap:n=-n
		var alpha:=.43
		var na:=Vector3(poly[0].n).lerp(n,alpha).normalized();var nb:=Vector3(poly[i].n).lerp(n,alpha).normalized();var nc:=Vector3(poly[i+1].n).lerp(n,alpha).normalized()
		_emit(a,na)
		if swap:_emit(c,nc);_emit(b,nb)
		else:_emit(b,nb);_emit(c,nc)
		relief_metrics.overlay_triangles+=1;relief_metrics.max_depth_m=maxf(float(relief_metrics.max_depth_m),max_d);relief_metrics.overlay_area_m2+=area
		if max_d>1.0:relief_metrics.visible_relief_area_m2+=area
func _overlay_triangle(a:Dictionary,b:Dictionary,c:Dictionary)->void:
	var q0:=minf(float(a.q),minf(float(b.q),float(c.q)));var q1:=maxf(float(a.q),maxf(float(b.q),float(c.q)))
	var s:=maxf(_strength(a.p,a.n),maxf(_strength(b.p,b.n),_strength(c.p,c.n)))
	if s<(0.055 if simplification<2 else .20):return
	var start:=floori(q0/BED_SPACING)-1;var end:=floori(q1/BED_SPACING)+2
	for i in range(start,end+1):
		var bed0:=_bed(i);var bed1:=_bed(i+1)
		if bed1<q0 or bed0>q1:continue
		# Shape distinguishes sheet-like sedimentary benches and irregular
		# erosion, with varying thickness/asymmetry per bed. Trough goes
		# slightly inside the original cliff, crest extends boundedly.
		var shoulder:=lerpf(.11,.35,random01(i,29,6));var tail:=lerpf(.52,.84,random01(i,29,7))
		var phase:Array=[0.0,shoulder,tail,1.0] if simplification==0 else [0.0,shoulder,1.0]
		var height:Array=[0.0,1.0,lerpf(.36,.86,random01(i,29,8)),0.0] if simplification==0 else [0.0,1.0,0.0]
		for k in range(phase.size()-1):
			var lo:=lerpf(bed0,bed1,phase[k]);var hi:=lerpf(bed0,bed1,phase[k+1]);if hi<q0 or lo>q1:continue
			var poly:=_clip(_clip([a,b,c],lo,true),hi,false)
			_piece(poly,i,lo,hi,height[k],height[k+1])
func _generate_veneer(vv:PackedVector3Array,nn:PackedVector3Array)->void:
	vertices=PackedVector3Array();normals=PackedVector3Array();uv=PackedVector2Array();tangents=PackedFloat32Array();colors=PackedColorArray()
	relief_metrics={"overlay_triangles":0,"overlay_area_m2":0.0,"visible_relief_area_m2":0.0,"max_depth_m":0.0,"qualifying_source_triangles":0,"rejected_fold_triangles":0}
	# Only native core triangles, not border strips. Continuous shared edges
	# clipped using deterministic q and source gradient.
	for i in range(0,vv.size(),3):
		var a:=vv[i];var b:=vv[i+1];var c:=vv[i+2]
		if minf(minf(a.x,b.x),c.x)<MIN_INSET or minf(minf(a.z,b.z),c.z)<MIN_INSET or maxf(maxf(a.x,b.x),c.x)>MAX_INSET or maxf(maxf(a.z,b.z),c.z)>MAX_INSET:continue
		if minf(minf(nn[i].y,nn[i+1].y),nn[i+2].y)>.57:continue
		var o:=Vector3(origin.x,0,origin.y)
		relief_metrics.qualifying_source_triangles+=1
		_overlay_triangle(_vertex_data(a+o,nn[i]),_vertex_data(b+o,nn[i+1]),_vertex_data(c+o,nn[i+2]))
func build_arrays(terrain:DolomiteSurveyTerrain,k:Vector2i,spacing:int)->Dictionary:
	var base:=super.build_arrays(terrain,k,spacing)
	# Source array remains verified native core. New contiguous veneer is
	# built as second mesh surface; actual base positions not modified.
	warp.seed=17731;warp.frequency=.016;warp.fractal_octaves=2
	joint.seed=72113;joint.frequency=.044;joint.fractal_octaves=2
	macro.seed=191783;macro.frequency=.0055;macro.fractal_octaves=2
	var vv:PackedVector3Array=base.arrays[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=base.arrays[Mesh.ARRAY_NORMAL]
	# Explicit tile-level budget. Lower contour subdivision complexity across
	# the entire tile, rather than truncating an arbitrary geographic strip.
	for lod in 3:
		simplification=lod;_generate_veneer(vv,nn)
		if int(relief_metrics.overlay_triangles)<=MAX_OVERLAY_TRIANGLES:break
	if int(relief_metrics.overlay_triangles)>MAX_OVERLAY_TRIANGLES:
		vertices.clear();normals.clear();uv.clear();tangents.clear();colors.clear();relief_metrics.overlay_triangles=0;relief_metrics.overlay_area_m2=0.0;relief_metrics.visible_relief_area_m2=0.0;relief_metrics.max_depth_m=0.0;relief_metrics.budget_base_only=true
	else:relief_metrics.budget_base_only=false
	relief_metrics.simplification_level=simplification
	metrics=base.metrics.duplicate();metrics.merge(relief_metrics,true)
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX);arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_TANGENT]=tangents;arr[Mesh.ARRAY_COLOR]=colors
	return {"arrays":base.arrays,"block_arrays":arr if not vertices.is_empty() else [],"metrics":metrics.duplicate()}
func build(terrain:DolomiteSurveyTerrain,k:Vector2i,spacing:int)->ArrayMesh:
	var result:=build_arrays(terrain,k,spacing);return make_ledge_mesh(result.arrays,result.block_arrays)
static func make_ledge_mesh(base:Array,overlay:Array)->ArrayMesh:
	var mesh:=DolomiteCliffFacetPilot.make_mesh(base)
	if not overlay.is_empty():mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,overlay)
	return mesh
