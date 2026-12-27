class_name MontanaiaPilotTerrain
extends DolomiteRadialTerrain
## Optional authentic new native region. Exact RDN2008 source metres.
## Pilot has a deliberately bounded 2.56km map, not the existing 5.12km Schlern.
const FLAG:="--dolomite-montanaia-pilot"
var field:=MontanaiaPilotField.new()
var loaded:=false
var refuge:=Vector2.ZERO
var original_mesh:RefCounted
func configure(index:int=2)->void:
	super.configure(index)
	loaded=field.initialize()
	if not loaded:return
	# Retain a true 20m measured exterior apron on every side; fixed 160m tile
	# streamer needs exactly 16x16 tiles. All 2601² source posts retained.
	minimum=field.origin+Vector2(20,20);maximum=minimum+Vector2(2560,2560)
	coarse_spacing_m=4;enable_dense_geometry();fine_spacing_m=1
	if not OS.has_feature("web") and ("--dolomite-montanaia-original-mesh" in OS.get_cmdline_user_args() or "--dolomite-montanaia-expanded-mesh" in OS.get_cmdline_user_args()):
		var expanded:bool="--dolomite-montanaia-expanded-mesh" in OS.get_cmdline_user_args()
		var source_script:="res://scripts/montanaia_expanded_mesh_source.gd" if expanded else "res://scripts/montanaia_original_mesh_source.gd"
		var candidate:RefCounted=load(source_script).new()
		if candidate.initialize(self):original_mesh=candidate
		else:push_warning("Original Montanaia mesh disabled; exact prior terrain retained: "+str(candidate.status))
	var q:Array=field.manifest.refuge_world_xz;refuge=Vector2(q[0],q[1])
	finish_x=refuge.distance_to(ORIGIN);valley_y=float(field.manifest.terrain_elevation_range_m[0])-field.datum
	drop=height(ORIGIN.x,ORIGIN.y)-valley_y
	if original_mesh!=null:
		for row in target_layout():
			if row.get("source_seat_unavailable",false):
				push_warning("Original source cannot retain legal target support at "+str(row.site)+"; untouched prior pilot retained")
				original_mesh=null;drop=height(ORIGIN.x,ORIGIN.y)-valley_y;break
func base_dtm_height(x:float,z:float)->float:return field.height(x,z) if loaded else super.height(x,z)
func height(x:float,z:float)->float:
	if original_mesh!=null and original_mesh.covers(x,z):
		var source_y:float=original_mesh.height_at(x,z)
		if is_finite(source_y):return source_y
	return base_dtm_height(x,z)
func collision_height(x:float,z:float)->float:
	if original_mesh!=null and original_mesh.covers(x,z):
		var source_y:float=original_mesh.height_at(x,z)
		if is_finite(source_y):return source_y
	# The old 1m terrain triangulation is retained exactly outside the cut.
	return super.collision_height(x,z)
func absolute_elevation(x:float,z:float)->float:return field.absolute_height(x,z)
func surveyed_apron_bounds()->Rect2:return Rect2(field.origin,Vector2(2600,2600))
func surveyed_apron_height(p:Vector2)->float:return height(p.x,p.y)
func surveyed_apron_normal(p:Vector2)->Vector3:return normal_at(p.x,p.y)
func surveyed_apron_spacing()->float:return 4.0
func outside(p:Vector3)->bool:
	if p.x<minimum.x or p.x>maximum.x or p.z<minimum.y or p.z>maximum.y:return true
	# Actual 3D source can contain accessible overhangs below its upper height query.
	if original_mesh!=null:
		var in_source:bool=original_mesh.inside_original(p.x,p.z) if original_mesh.has_method("inside_original") else original_mesh.inner.has_point(Vector2(p.x,p.z))
		if in_source:return p.y<float(original_mesh.source_min_y)-10.0
	return p.y<height(p.x,p.z)-10.0
func inside(p:Vector2,margin:=0.0)->bool:return p.x>=minimum.x+margin and p.x<=maximum.x-margin and p.y>=minimum.y+margin and p.y<=maximum.y-margin
func radius_at(a:float)->float:
	var v:=Vector2(sin(a),-cos(a));var r:=INF
	if absf(v.x)>0.0001:r=minf(r,((maximum.x-ORIGIN.x) if v.x>0 else (minimum.x-ORIGIN.x))/v.x)
	if absf(v.y)>0.0001:r=minf(r,((maximum.y-ORIGIN.y) if v.y>0 else (minimum.y-ORIGIN.y))/v.y)
	return maxf(0.0,r-24.0)
func destination(p:Vector3)->int:
	# Actual mapped lower refuge area is an optional milestone, never an
	# endpoint, automatic win, magnetic attractor or terrain constraint.
	if outside(p) or p.y>height(p.x,p.z)+3.0:return -1
	return 0 if Vector2(p.x,p.z).distance_to(refuge)<90.0 else -1
func destination_positions()->Array[Vector3]:return [Vector3(refuge.x,height(refuge.x,refuge.y),refuge.y)]
func base_dtm_normal(p:Vector2)->Vector3:
	const H:=.25
	return Vector3(base_dtm_height(p.x-H,p.y)-base_dtm_height(p.x+H,p.y),H*2.,base_dtm_height(p.x,p.y-H)-base_dtm_height(p.x,p.y+H)).normalized()
func safe_site(p:Vector2,normal_y:=.82)->bool:
	return inside(p,12.0) and normal_at(p.x,p.y).y>=normal_y
func original_safe_site(p:Vector2,normal_y:=.82)->bool:
	return inside(p,12.0) and base_dtm_normal(p).y>=normal_y
# Native opt-in physical target accessibility. Keep every authored X/Z, kind,
# ID, scoring value and real solver contact rule. Select visible box size by
# terrain clearance and stable support, not a rehearsed tire trajectory.
func _accessible_carton_fits(q:Vector2,size:Vector3)->bool:
	var n:=normal_at(q.x,q.y)
	if n.y<.82:return false
	var axis:=Vector3.RIGHT.slide(n).normalized()
	var b:=Basis(axis,n,axis.cross(n))
	var support_min:=INF;var support_max:=-INF
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			var offset:Vector3=b*Vector3(size.x*.5*sx,-size.y*.5,size.z*.5*sz)
			if not inside(q+Vector2(offset.x,offset.z),1.):return false
			var y:=collision_height(q.x+offset.x,q.y+offset.z)-offset.y
			if not is_finite(y):return false
			support_min=minf(support_min,y);support_max=maxf(support_max,y)
	return support_max-support_min<=.24
func _apply_accessible_cartons(rows:Array[Dictionary])->void:
	if OS.has_feature("web") or "--dolomite-montanaia-accessible-targets" not in OS.get_cmdline_user_args():return
	var stock:=CareerLightCarton.SIZE
	var stock_area:=2.*(stock.x*stock.y+stock.x*stock.z+stock.y*stock.z)
	for i in rows.size():
		var row:=rows[i]
		if int(row.kind)!=0 or float(row.light_mass)<=0.:continue
		var q:Vector2=row.site
		# Three physically realistic carton envelopes remain sparse and varied.
		# Source support, not player path, decides whether each can be accommodated.
		var sizes:Array[Vector3]=[Vector3(1.2,.45,.95),Vector3(.95,.35,.80),Vector3(.72,.26,.74)]
		if i%3==1:sizes=[Vector3(.95,.35,.80),Vector3(.72,.26,.74)]
		if i%3==2:sizes=[Vector3(.72,.26,.74),Vector3(.95,.35,.80)]
		for size in sizes:
			if not _accessible_carton_fits(q,size):continue
			var area:=2.*(size.x*size.y+size.x*size.z+size.y*size.z)
			rows[i]["light_size"]=size
			rows[i]["light_mass"]=CareerLightCarton.MASS*area/stock_area
			break
const SHELF_FLAG:="--dolomite-montanaia-natural-shelf-targets"
const SHELF_MANIFEST_SHA:="52e8a2c55d8e052df218368215b9ccb3ac5fca1a699f077aebb8a3c09f612b8b"
var shelf_bounds_cache:Dictionary={}
func _catalog_footprint(id:String)->Dictionary:
	if shelf_bounds_cache.has(id):return shelf_bounds_cache[id]
	var pieces:=RegionalTargetCatalog.build(id)
	if pieces.is_empty():return {}
	var low:=Vector3(INF,INF,INF);var high:=Vector3(-INF,-INF,-INF)
	var role:="wood";var largest:=0.
	for piece in pieces:
		var sh:=piece.shape as Shape3D
		if sh==null:continue
		var debug_mesh:=sh.get_debug_mesh()
		if debug_mesh==null:continue
		var bounds:=debug_mesh.get_aabb()
		for a in 2:
			for b in 2:
				for c in 2:
					var v:=bounds.position+Vector3(bounds.size.x*a,bounds.size.y*b,bounds.size.z*c)
					var local:Vector3=piece.transform*v
					low=low.min(local);high=high.max(local)
		if float(piece.mass)>largest:largest=float(piece.mass);role=str(piece.role)
	if not low.is_finite() or not high.is_finite():return {}
	var data:={"low":low,"high":high,"kind":2 if role in ["stone","ice"] else (1 if role=="metal" else 0)}
	shelf_bounds_cache[id]=data
	return data
func _catalog_seat(q:Vector2,id:String)->Dictionary:
	var footprint:=_catalog_footprint(id)
	if footprint.is_empty() or not safe_site(q,.84):return {}
	var n:=normal_at(q.x,q.y);var axis:=Vector3.RIGHT.slide(n).normalized()
	var basis:=Basis(axis,n,axis.cross(n))
	var lo:Vector3=footprint.low;var hi:Vector3=footprint.high
	if hi.x-lo.x>5.0 or hi.z-lo.z>5.0:return {}
	var required_min:=INF;var required_max:=-INF
	# Conservative actual collider union lower envelope supports the visible
	# physical prop on an authentic surveyed shelf, not player path.
	for x in [lo.x,hi.x,0.]:
		for z in [lo.z,hi.z,0.]:
			var v:Vector3=basis*Vector3(x,lo.y,z)
			if not inside(q+Vector2(v.x,v.z),2.):return {}
			var y:=collision_height(q.x+v.x,q.y+v.z)-v.y
			if not is_finite(y):return {}
			required_min=minf(required_min,y);required_max=maxf(required_max,y)
	if required_max-required_min>.28:return {}
	return {"seat_y":required_max+.025,"seat_basis":basis,"kind":footprint.kind,"support_range_m":required_max-required_min}
func _append_natural_shelves(rows:Array[Dictionary])->void:
	if OS.has_feature("web") or SHELF_FLAG not in OS.get_cmdline_user_args() or original_mesh==null:return
	var path:="res://assets/elevation/dolomite_montanaia/natural_shelf_review/MONTANAIA-NATURAL-SHELF-PROPOSALS.json"
	if FileAccess.get_sha256(path)!=SHELF_MANIFEST_SHA:return
	var data=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("source_dtm_sha256","")!=field.manifest.get("raw_float32_sha256",""):return
	var accepted:=0;var rejected:=0;var kinds:=[];var old_count:=rows.size()
	if old_count!=70:
		print("MONTANAIA NATURAL SHELF TARGETS REJECT ",JSON.stringify({"reason":"existing final authored deck count not 70","actual_count":old_count}))
		return
	for proposal in data.proposals:
		var q:=Vector2(float(proposal.x),float(proposal.z))
		var clear:=true
		for i in rows.size():
			var minsep:=13.0 if i<old_count else 32.0
			if q.distance_to(rows[i].site)<minsep-.01:clear=false;break
		if not clear:rejected+=1;continue
		var name:=str(proposal.catalog_id)
		var seat:=_catalog_seat(q,name)
		if seat.is_empty():rejected+=1;continue
		rows.append({"site":q,"kind":seat.kind,"light_mass":0.0,"catalog_id":name,"explicit_target_id":str(proposal.proposed_target_id),"seat_y":seat.seat_y,"seat_basis":seat.seat_basis,"source_shelf_support_range_m":seat.support_range_m})
		accepted+=1
		if name not in kinds:kinds.append(name)
	print("MONTANAIA NATURAL SHELF TARGETS ",JSON.stringify({"verified_manifest":SHELF_MANIFEST_SHA,"original_count":old_count,"accepted":accepted,"rejected":rejected,"distinct_models":kinds,"no_player_path_input":true}))
func target_layout()->Array[Dictionary]:
	# Fixed, dispersed world sites from the actual source geometry only, not
	# a rehearsed tire path. No site or score moves after release.
	var out:Array[Dictionary]=[];var used:Array[Vector2]=[]
	var rng:=RandomNumberGenerator.new();rng.seed=982031
	for sector in 8:
		var bearing:=TAU*float(sector)/8.0
		for ring in 12:
			var r:float=[22,48,88,150,245,380,550,760,1010,1290,1590,1850][ring]
			if r+10.0>radius_at(bearing):continue
			var accept:=Vector2.INF
			for attempt in 16:
				var q:=radial_site(bearing+rng.randf_range(-.24,.24),r+rng.randf_range(-14.0,14.0))
				if not original_safe_site(q):continue
				if used.any(func(old):return old.distance_to(q)<12.0):continue
				accept=q;break
			if not accept.is_finite():continue
			used.append(accept)
			var kind:int=0 if ring<4 or ring%3==0 else [1,2,4,7][rng.randi_range(0,3)]
			out.append({"site":accept,"kind":kind,"light_mass":.18 if kind==0 else 0.0})
	if original_mesh!=null:
		# Retain original authored X/Z deck and RNG globally. Only inside the changed physical
		# source footprint, independently re-seat props on actual measured safe support.
		for i in out.size():
			var q:Vector2=out[i].site
			if not original_mesh.covers(q.x,q.y) or safe_site(q):continue
			var actual:=Vector2.INF
			for radius in [1.,2.,3.,5.,8.,12.,16.,20.]:
				for j in 24:
					var angle:=TAU*float(j)/24.
					var candidate:=q+Vector2(cos(angle),sin(angle))*float(radius)
					if not original_mesh.covers(candidate.x,candidate.y) or not safe_site(candidate):continue
					var clear:=true
					for k in out.size():
						if k!=i and candidate.distance_to(out[k].site)<12.:clear=false;break
					if clear:actual=candidate;break
				if actual.is_finite():break
			if not actual.is_finite():
				out[i]["source_seat_unavailable"]=true
			else:
				out[i]["prior_xz"]=q;out[i]["site"]=actual;out[i]["source_reseated"]=true
	_apply_accessible_cartons(out)
	return out
# Source-only all-bearing summit gravity fan, opt-in balance experiment.
# Existing 160 real authored sites stay fixed; no tire route or score input.
const CATCHMENT_FLAG:="--dolomite-montanaia-launch-catchment-targets"
const CATCHMENT_MANIFEST_SHA:="f08316e2160834502e2fe6da49c9369b075e5be74c6fe9d8e2231b5cd19e06d8"
func _append_summit_catchments(rows:Array[Dictionary])->void:
	if OS.has_feature("web") or CATCHMENT_FLAG not in OS.get_cmdline_user_args() or original_mesh==null:return
	var path:="res://assets/elevation/dolomite_montanaia/natural_shelf_review/MONTANAIA-SUMMIT-CATCHMENT-PROPOSALS.json"
	if FileAccess.get_sha256(path)!=CATCHMENT_MANIFEST_SHA:return
	var data=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("source_dtm_sha256","")!=field.manifest.get("raw_float32_sha256",""):return
	var accepted:=0;var rejected:=0;var kinds:=[];var old_count:=rows.size()
	if old_count!=160 or int(data.existing_targets)!=160:
		print("MONTANAIA SUMMIT CATCHMENT REJECT ",JSON.stringify({"reason":"existing final source deck count not 160","actual_count":old_count}));return
	for proposal in data.proposals:
		var q:=Vector2(float(proposal.x),float(proposal.z))
		var clear:=true
		for i in rows.size():
			var minsep:=9.0 if i<old_count else 12.0
			if q.distance_to(rows[i].site)<minsep-.01:clear=false;break
		if not clear:rejected+=1;continue
		var name:=str(proposal.catalog_id)
		var seat:=_catalog_seat(q,name)
		if seat.is_empty():rejected+=1;continue
		rows.append({"site":q,"kind":seat.kind,"light_mass":0.0,"catalog_id":name,"explicit_target_id":str(proposal.proposed_target_id),"seat_y":seat.seat_y,"seat_basis":seat.seat_basis,"source_shelf_support_range_m":seat.support_range_m})
		accepted+=1
		if name not in kinds:kinds.append(name)
	print("MONTANAIA SUMMIT CATCHMENT TARGETS ",JSON.stringify({"verified_manifest":CATCHMENT_MANIFEST_SHA,"original_count":old_count,"accepted":accepted,"rejected":rejected,"distinct_models":kinds,"no_player_path_input":true,"bearing_seeds":data.bearing_seeds,"viable_source_seeds":data.viable_seed_count}))

func natural_shelf_layout(existing:Array[Dictionary])->Array[Dictionary]:
	var rows:Array[Dictionary]=existing.duplicate()
	_append_natural_shelves(rows)
	_append_summit_catchments(rows)
	var extra:Array[Dictionary]=[]
	for i in range(existing.size(),rows.size()):extra.append(rows[i])
	return extra
func survey_snapshot()->Dictionary:
	return {"profile":"montanaia_pilot","source_spacing_m":1.0,"source_sha256":field.manifest.get("source_sha256",""),"verified_source_posts":field.samples.size(),"bounds_world":[minimum.x,minimum.y,maximum.x,maximum.y],"actual_grid_height_hash":field.manifest.get("raw_float32_sha256",""),"launch_elevation_m":absolute_elevation(ORIGIN.x,ORIGIN.y),"refuge_elevation_m":absolute_elevation(refuge.x,refuge.y),"no_authored_elevation":original_mesh==null,"original_registered_mesh":original_mesh.snapshot() if original_mesh!=null else {}}
