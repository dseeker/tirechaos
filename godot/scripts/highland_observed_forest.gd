class_name HighlandObservedForest
extends Node3D
## Historical raised-surface crown proxies, NOT a known current individual tree census.
## Visual source models outside playable rectangle only. No collision or scoring changes.
const PLAN="res://assets/elevation/highland_historical_canopy_plan.json"
const PLAN_HASH="ff77a2084b7f6ae145c3a53da5a7ec402928d832668b9e9d8fdc0f19b1aaea17"
const ROOT="res://assets/highland_observed_forest/"
const SOURCE_HASH="0137c48560b396f0052e76d3b51cd21042b0c0773c3315aa2ff4d2a15f16d954"
const IDS=["grey-alder","rowan","silver-birch"]
var status:="uninitialized"
var models:Dictionary={}
var sites:Array=[]
var groups:Array=[]
var max_seat_error:=0.0
var rejected_fit:=0
var current_triangles:=0
var peak_triangles:=0
var full_count:=0
var lod_count:=[0,0,0]
var last_signature:=""
var refresh:=0.0
var active:=false

static func allowed(p:Variant,art:Variant)->bool:
	return not OS.has_feature("web") and p!=null and p.has_method("highland_survey_snapshot") and art!=null and art.observed and HighlandSurveyCliffDetail.allowed() and "--highland-observed-forest" in OS.get_cmdline_user_args()

func _read(path:String,hash:String)->Dictionary:
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=hash:return {}
	var result:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	return result if result is Dictionary else {}

func _fail(reason:String)->bool:
	status=reason
	return false

func _source_model(path:String,row:Dictionary)->Dictionary:
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=str(row.decoded_sha256):return {}
	var source:=load(path) as PackedScene
	if source==null:return {}
	var r:=source.instantiate() as Node3D
	var box:=AABB()
	var parts:Array=[]
	var tris:=0
	var textured:=0
	for n in r.find_children("*","MeshInstance3D",true,false):
		var mi:=n as MeshInstance3D
		if mi.mesh==null:continue
		var t:=mi.transform
		var anc:=mi.get_parent()
		while anc!=r:
			t=(anc as Node3D).transform*t
			anc=anc.get_parent()
		t=r.transform*t
		var b:=t*mi.mesh.get_aabb()
		box=b if parts.is_empty() else box.merge(b)
		var nt:=int(mi.mesh.get_faces().size()/3)
		tris+=nt
		for surface in mi.mesh.get_surface_count():
			var m:=mi.mesh.surface_get_material(surface) as BaseMaterial3D
			if m!=null and m.albedo_texture!=null:textured+=1
		parts.append({"mesh":mi.mesh,"pose":t,"tris":nt})
	r.free()
	if tris!=int(row.triangles_raw) or textured<3 or parts.size()!=3:return {}
	return {"box":box,"parts":parts,"tris":tris,"textured":textured}

func _interval(a:PackedFloat32Array,value:float)->int:
	var i:=0
	var j:=a.size()-1
	while j-i>1:
		var mid:=int((i+j)/2)
		if a[mid]<=value:i=mid
		else:j=mid
	return i

func _seat(p:Variant,q:Vector2,ax:PackedFloat32Array,az:PackedFloat32Array)->float:
	var i:=_interval(ax,q.x)
	var j:=_interval(az,q.y)
	var f:float=(q.x-ax[i])/(ax[i+1]-ax[i])
	var g:float=(q.y-az[j])/(az[j+1]-az[j])
	var a:float=p.height(ax[i],az[j])
	var b:float=p.height(ax[i+1],az[j])
	var c:float=p.height(ax[i],az[j+1])
	var d:float=p.height(ax[i+1],az[j+1])
	return a+(b-a)*f+(c-a)*g if f+g<=1. else d+(c-d)*(1.-f)+(b-d)*(1.-g)

func setup(p:Variant,art:Variant)->bool:
	var plan:=_read(PLAN,PLAN_HASH)
	var src:=_read(ROOT+"NATIVE-SOURCES.json",SOURCE_HASH)
	if plan.is_empty() or src.is_empty():return _fail("missing pinned original sources")
	if str(p.get("field").manifest.original_float32_le_sha256)!=str(plan.original_DTM_float32_sha256) or plan.records.size()!=478:return _fail("source DTM mismatch")
	var bounds:Rect2=p.surveyed_apron_bounds()
	var step:float=p.surveyed_apron_spacing()
	if absf(step-8.)>.001:return _fail("expected native 8m original apron")
	var ax:PackedFloat32Array=ScenicTerrainApron.axis(p.minimum.x,p.maximum.x,float(p.coarse_spacing_m),step,bounds.position.x,bounds.end.x).full
	var az:PackedFloat32Array=ScenicTerrainApron.axis(p.minimum.y,p.maximum.y,float(p.coarse_spacing_m),step,bounds.position.y,bounds.end.y).full
	for id in IDS:
		var lods:Array=[]
		for level in 3:
			var row:Dictionary={}
			for item in src.files:
				if item.model==id and int(item.lod)==level:row=item
			if row.is_empty():return _fail("missing source model manifest")
			var m:=_source_model(ROOT+str(row.path),row)
			if m.is_empty():return _fail("source native model rejected: "+str(row.path))
			lods.append(m)
		var canon:AABB=lods[0].box
		for level in 3:
			var box:AABB=lods[level].box
			var ratio:=canon.size/box.size
			if ratio.x<.7 or ratio.y<.7 or ratio.z<.7 or ratio.x>1.35 or ratio.y>1.35 or ratio.z>1.35:return _fail("source LOD footprint mismatch")
			var bas:=Basis.from_scale(ratio)
			var origin:=Vector3(box.get_center().x,box.position.y,box.get_center().z)
			lods[level]["normalize"]=Transform3D(bas,-(bas*origin))
		models[id]=lods
	var eligible:=0
	for row in plan.records:
		if not row.eligible_collision_preserving_exterior:continue
		eligible+=1
		var q:=Vector2(float(row.world_xz[0]),float(row.world_xz[1]))
		var h:=float(row.source_crown_height_p90_m)
		var w:=float(row.source_equiv_crown_width_m)
		var margin:=q.distance_to(q.clamp(p.minimum,p.maximum))
		if margin<w*.5+3.-.005 or not row.source_crown_fully_covered or int(art.class_at(q))!=int(row.observed_2024_class):return _fail("site role/bounds mismatch "+str(row.id))
		var y:float=p.height(q.x,q.y)
		var seat:=_seat(p,q,ax,az)
		if absf(y-float(row.source_dtm_y_m))>.003 or absf(seat-float(row.expected_visual_apron_y_m))>.02 or absf(seat-y)>.555:return _fail("source seat mismatch "+str(row.id))
		var best:=""
		var bestcost:=INF
		var fit:=Vector3.ONE
		for id in IDS:
			var b:AABB=models[id][0].box
			var sy:=h/b.size.y
			var sx:=w/sqrt(b.size.x*b.size.z)
			if sx/sy<.55 or sx/sy>1.8:continue
			var cost:=absf(log(sx/sy))
			if int(row.observed_2024_class)==18 and id=="rowan":cost-=.1
			if cost<bestcost:
				best=id
				bestcost=cost
				fit=Vector3(sx,sy,sx)
		if best.is_empty():
			rejected_fit+=1
			continue
		var angle:=float(int(row.source_row_col[0])*31+int(row.source_row_col[1])*71)*.021
		var pose:=Transform3D(Basis(Vector3.UP,angle)*Basis.from_scale(fit),Vector3(q.x,seat-.035,q.y))
		sites.append({"id":row.id,"model":best,"pose":pose,"source_height":h,"source_width":w,"seat_delta":seat-y})
		max_seat_error=maxf(max_seat_error,absf(seat-y))
	if eligible!=50 or sites.size()<40:return _fail("insufficient measured canopy fit")
	active=true
	status="verified exterior source-anchored historical canopy proxies"
	_rebuild(Vector3.ZERO)
	return true

func _process(delta:float)->void:
	if not active:return
	refresh+=delta
	if refresh<.35:return
	refresh=0.
	var c:=get_viewport().get_camera_3d()
	if c!=null:_rebuild(c.global_position)

func _rebuild(camera:Vector3)->void:
	var ranked:Array=[]
	for i in sites.size():
		var pos:Vector3=sites[i].pose.origin
		ranked.append({"i":i,"d":pos.distance_to(camera)})
	ranked.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.d<b.d)
	var assignment:Dictionary={}
	var full:=0
	var counts:=[0,0,0]
	var cost:=0
	for r in ranked:
		var s:Dictionary=sites[r.i]
		var level:=0 if r.d<70. and full<16 else (1 if r.d<180. else 2)
		if level==0:full+=1
		counts[level]+=1
		cost+=int(models[s.model][level].tris)
		assignment[r.i]=level
	var signature:=""
	for i in sites.size():signature+=str(assignment[i])
	if signature==last_signature:return
	last_signature=signature
	if cost>1100000:
		push_error("Historical forest source budget exceeded")
		return
	for node in groups:
		remove_child(node)
		node.queue_free()
	groups.clear()
	for id in IDS:
		for level in 3:
			var m:Dictionary=models[id][level]
			var transforms:Array=[]
			for i in sites.size():
				if sites[i].model==id and int(assignment[i])==level:transforms.append(sites[i].pose*m.normalize)
			if transforms.is_empty():continue
			for part in m.parts:
				var mm:=MultiMesh.new()
				mm.transform_format=MultiMesh.TRANSFORM_3D
				mm.mesh=part.mesh
				mm.instance_count=transforms.size()
				for i in transforms.size():mm.set_instance_transform(i,transforms[i]*part.pose)
				var node:=MultiMeshInstance3D.new()
				node.multimesh=mm
				node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level<2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(node)
				groups.append(node)
	current_triangles=cost
	peak_triangles=maxi(peak_triangles,cost)
	full_count=full
	lod_count=counts

func snapshot()->Dictionary:
	return {"status":status,"active":active,"source_plan_hash":PLAN_HASH,"native_source_manifest_hash":SOURCE_HASH,"eligible_exterior_source_sites":50,"actual_exterior_proxies":sites.size(),"playable_source_records_not_rendered":398,"rejected_model_shape":rejected_fit,"maximum_source_apron_seat_delta_m":max_seat_error,"current_triangles":current_triangles,"peak_triangles":peak_triangles,"full_source_lod_count":full_count,"lod_counts":lod_count,"visual_groups":groups.size(),"collision_nodes":0,"no_playable_solid_visual_trunks":true}

