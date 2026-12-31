class_name IrishFieldPatchwork
extends RefCounted
## Pure actual terrain-aware source-field topology. Shared clipped Voronoi
## cells yield unique boundary edges and junctions; actual dry/terrain/
## occupancy determines each flexible source hedge root. No physics.
const SPACING:=170.0
const CELL:=96.0
const SEED:=297436
var world:Node3D
var field:RefCounted
var sites:Array[Dictionary]=[]
var polygons:Dictionary={}
var edges:Dictionary={}
var junctions:Dictionary={}
var rows_by_tile:Dictionary={}
var source_ok:=false
var planned_edge_roots:=0
var planned_open_gaps:=0
var actual_selected_edges:=0
var actual_selected_edge_roots:=0
var actual_selected_junctions:=0
var actual_selected_closed_fields:=0
var actual_interior_patches:=0
var actual_selected_field_types:Dictionary={}
var noise:=FastNoiseLite.new()

func configure(land:Node3D,actual_field:RefCounted,build_geometry:bool=true)->bool:
	world=land;field=actual_field
	if not ExperimentalFeatures.runtime_requested(&"irish_field_patchwork_review") or not ExperimentalFeatures.unavailable_reason(&"irish_field_patchwork_review").is_empty():return false
	noise.seed=SEED;noise.frequency=.021;noise.fractal_octaves=3
	_seed_fields()
	if sites.size()<12:return false
	if not build_geometry:source_ok=true;return true
	_clip_fields()
	_build_shared_edges()
	_author_root_rows()
	source_ok=polygons.size()>=12 and edges.size()>=20 and junctions.size()>=5
	return source_ok

func _key(p:Vector2)->Vector2i:return Vector2i(floori(p.x/CELL),floori(p.y/CELL))
func _dry(p:Vector2,strict:bool=true)->bool:
	return field._dry(p) and not field._protected(p) and world.normal_at(p.x,p.y).y>=(.83 if strict else .78) and world.lake_distance(p.x,p.y)>1.30 and is_finite(world.surface_fx_height(p.x,p.y))
func _seed_fields()->void:
	var minimum:Vector2=field.minimum;var maximum:Vector2=field.maximum
	var first:=Vector2i(floori(minimum.x/SPACING),floori(minimum.y/SPACING))
	var last:=Vector2i(ceili(maximum.x/SPACING),ceili(maximum.y/SPACING))
	for x in range(first.x,last.x):
		for z in range(first.y,last.y):
			var rng:=RandomNumberGenerator.new();rng.seed=SEED+x*73856093+z*19349663
			var center:=(Vector2(x,z)+Vector2(.5,.5))*SPACING
			var best:=Vector2.INF;var score:=-INF
			for i in 12:
				var p:=center+Vector2(rng.randf_range(-.37,.37),rng.randf_range(-.37,.37))*SPACING
				if not _dry(p):continue
				var n:Vector3=world.normal_at(p.x,p.y)
				var cover:=.5+.5*noise.get_noise_2d(p.x,p.y)
				# Prefer plausible flatter pasture shelves while retaining
				# irregular real location variation, not a row of seeds.
				var value:=n.y*.72+cover*.18+rng.randf_range(0,.12)
				if value>score:best=p;score=value
			if not best.is_finite():continue
			var id:="F_%d_%d"%[x,z]
			sites.append({"id":id,"p":best,"type":rng.randi_range(0,2)})

func _clip(poly:Array[Vector2],mid:Vector2,normal:Vector2)->Array[Vector2]:
	var out:Array[Vector2]=[]
	if poly.is_empty():return out
	var previous:=poly[-1];var v0:=(previous-mid).dot(normal)
	for current:Vector2 in poly:
		var v1:=(current-mid).dot(normal)
		if (v0<=.001)!=(v1<=.001):
			var t:=clampf(v0/(v0-v1),0.0,1.0)
			out.append(previous.lerp(current,t))
		if v1<=.001:out.append(current)
		previous=current;v0=v1
	return out

func _clip_fields()->void:
	var minimum:Vector2=field.minimum+Vector2.ONE*9.0;var maximum:Vector2=field.maximum-Vector2.ONE*9.0
	for site in sites:
		var p:Vector2=site.p
		var poly:Array[Vector2]=[minimum,Vector2(maximum.x,minimum.y),maximum,Vector2(minimum.x,maximum.y)]
		for other in sites:
			if other.id==site.id:continue
			var q:Vector2=other.p
			poly=_clip(poly,(p+q)*.5,q-p)
			if poly.size()<3:break
		if poly.size()>=3:polygons[site.id]={"points":poly,"type":site.type,"seed":p}

func _point_key(p:Vector2)->Vector2i:return Vector2i(roundi(p.x*4.0),roundi(p.y*4.0))
func _edge_key(a:Vector2,b:Vector2)->String:
	var u:=_point_key(a);var v:=_point_key(b)
	if u.x>v.x or (u.x==v.x and u.y>v.y):
		var temp:=u;u=v;v=temp
	return "%d_%d_%d_%d"%[u.x,u.y,v.x,v.y]

func _build_shared_edges()->void:
	var possible:Dictionary={}
	for id:String in polygons:
		var row:Dictionary=polygons[id];var points:Array=row.points
		for i in points.size():
			var a:Vector2=points[i];var b:Vector2=points[(i+1)%points.size()]
			if a.distance_to(b)<12.0:continue
			var key:=_edge_key(a,b)
			if not possible.has(key):possible[key]={"a":a,"b":b,"owners":[]}
			if not id in possible[key].owners:possible[key].owners.append(id)
	var keys:=possible.keys();keys.sort()
	for key:String in keys:
		var row:Dictionary=possible[key]
		# Never hedge the exterior map rim: interior boundary must have
		# two actual adjacent field polygons sharing this exact source edge.
		if row.owners.size()!=2:continue
		edges[key]=row
		for p:Vector2 in [row.a,row.b]:
			var k:=_point_key(p)
			if not junctions.has(k):junctions[k]={"p":p,"edges":[]}
			junctions[k].edges.append(key)
	for k in junctions.keys():
		var j:Dictionary=junctions[k]
		if j.edges.size()<3 or not _dry(j.p,false):junctions.erase(k)

func _author_root_rows()->void:
	for id:String in edges:
		var row:Dictionary=edges[id];var a:Vector2=row.a;var b:Vector2=row.b
		var delta:=b-a;var length:=delta.length();var axis:=delta.normalized();var cross:=Vector2(-axis.y,axis.x)
		var rng:=RandomNumberGenerator.new();rng.seed=SEED+hash(id)
		var count:=maxi(2,ceili(length/rng.randf_range(1.55,1.95)))
		var gap_center:=rng.randf_range(.27,.73)
		var gap_width:=rng.randf_range(9.0,17.0)/length if length>35.0 else 0.0
		if gap_width>0.0:planned_open_gaps+=1
		var created:=0
		for i in count+1:
			var u:=float(i)/float(count)
			if gap_width>0.0 and absf(u-gap_center)<gap_width*.5:continue
			var raw:=a+delta*u
			var n:Vector3=world.normal_at(raw.x,raw.y)
			var tangent:=Vector2(-n.z,n.x).normalized()
			if tangent.dot(axis)<0.0:tangent=-tangent
			# Shared endpoints stay exact. Interior edge bends follow
			# local real contour orientation + bounded geospatial noise.
			var bend:=noise.get_noise_2d(raw.x,raw.y)*6.8+tangent.dot(cross)*3.2
			var p:=raw+cross*(sin(u*PI)*bend+rng.randf_range(-.24,.24)*sin(u*PI))
			if not _dry(p,false):
				var found:=false
				for offset in [-1.4,1.4,-2.8,2.8]:
					var trial:=p+cross*float(offset)*sin(u*PI)
					if _dry(trial,false):p=trial;found=true;break
				if not found:continue
			var key:=_key(p)
			if not rows_by_tile.has(key):rows_by_tile[key]=[]
			rows_by_tile[key].append({"p":p,"edge":id,"scale":rng.randf_range(.39,.50),"yaw":rng.randf()*TAU})
			planned_edge_roots+=1;created+=1
			# Irregular thicker hedge sections and junction corners use a
			# second real flexible shrub root, not a painted dark line.
			var massing:=noise.get_noise_2d(p.x*.62+17.0,p.y*.62-29.0)
			if (massing>.17 and i%3==0) or (i<2 and i%2==0 and junctions.has(_point_key(a))):
				var side_sign:=1.0 if massing>.25 else -1.0
				var q:=p+cross*side_sign*rng.randf_range(1.05,1.42)
				if _dry(q,false):
					var side_key:=_key(q)
					if not rows_by_tile.has(side_key):rows_by_tile[side_key]=[]
					rows_by_tile[side_key].append({"p":q,"edge":id,"scale":rng.randf_range(.33,.46),"yaw":rng.randf()*TAU})
					planned_edge_roots+=1;created+=1
		row["planned_roots"]=created

func _nearest_site(p:Vector2)->Dictionary:
	var nearest:Dictionary={};var distance:=INF
	for site in sites:
		var d:=p.distance_squared_to(site.p)
		if d<distance:nearest=site;distance=d
	return nearest

## Pure shared field-type weights for matching source-ground material only.
## R grazed, G rough meadow, B lush rough grass. Smooth actual nearest /
## second-nearest source seed transition; never paints hedge geometry.
func sample_field_type(p:Vector2)->Vector3:
	if not source_ok or sites.is_empty() or not p.is_finite() or not Rect2(field.minimum,field.maximum-field.minimum).has_point(p) or world.in_lake(p.x,p.y):return Vector3.ZERO
	var nearest:=INF
	for site in sites:nearest=minf(nearest,p.distance_to(site.p))
	var weights:=Vector3.ZERO
	for site in sites:
		var difference:=p.distance_to(site.p)-nearest
		if difference>=24.0:continue
		var strength:=1.0-smoothstep(0.0,24.0,maxf(0.0,difference))
		weights[int(site.type)]+=strength
	var total:=weights.x+weights.y+weights.z
	return weights/total if total>.0001 else Vector3.ZERO

func _near_edge(p:Vector2)->bool:
	var key:=_key(p)
	for x in range(-1,2):
		for z in range(-1,2):
			for row in rows_by_tile.get(key+Vector2i(x,z),[]):
				if p.distance_squared_to(row.p)<49.0:return true
	return false

func append(key:Vector2i,rows:Array[Dictionary],mosaic:Node3D)->void:
	for row in rows_by_tile.get(key,[]):
		var before:=rows.size()
		mosaic._append(rows,row.p,0,row.scale,row.yaw,false,true)
		if rows.size()>before:
			rows[-1]["corridor"]=true;rows[-1]["field_edge_id"]=row.edge
	# Actual irregular field-interior low meadow communities. One field
	# type is grazed (minimal tall patches); others host rough grass
	# clusters. Source near lawn stays independent, no painted polygons.
	var rng:=RandomNumberGenerator.new();rng.seed=SEED+3317+key.x*73856093+key.y*19349663
	var origin:=Vector2(key)*CELL
	for i in 9:
		var p:=origin+Vector2(rng.randf_range(5.0,CELL-5.0),rng.randf_range(5.0,CELL-5.0))
		if not _dry(p) or _near_edge(p) or world.surface_kind(p.x,p.y)!="GRASS":continue
		var site:=_nearest_site(p)
		if site.is_empty() or site.type==0 or (site.type==1 and rng.randf()<.63):continue
		for count in (2 if site.type==2 else 1):
			var q:=p+Vector2(rng.randf_range(-1.6,1.6),rng.randf_range(-1.6,1.6))
			if _key(q)!=key or _near_edge(q):continue
			var before:=rows.size()
			mosaic._append(rows,q,3,rng.randf_range(.58,1.04),rng.randf()*TAU,false,false)
			if rows.size()>before:
				rows[-1]["field_patch_type"]=int(site.type);rows[-1]["field_site_id"]=site.id

func measure_selected(selections:Dictionary)->void:
	var selected:Dictionary={}
	for rows in selections.values():
		for row in rows:
			if row.has("field_edge_id"):
				var id:String=row.field_edge_id
				if not selected.has(id):selected[id]=[]
				selected[id].append(row.p);actual_selected_edge_roots+=1
			if row.has("field_patch_type"):
				var kind:=String.num_int64(int(row.field_patch_type))
				actual_selected_field_types[kind]=int(actual_selected_field_types.get(kind,0))+1
				actual_interior_patches+=1
	var viable:Dictionary={}
	for id:String in selected:
		if selected[id].size()>=4:viable[id]=true
	actual_selected_edges=viable.size()
	for j in junctions.values():
		var branches:=0;var p:Vector2=j.p
		for id:String in j.edges:
			if not viable.has(id):continue
			for q:Vector2 in selected[id]:
				if p.distance_squared_to(q)<=36.0:branches+=1;break
		if branches>=3:actual_selected_junctions+=1
	for id:String in polygons:
		var all_edges:=0;var valid_edges:=0
		for e:String in edges:
			if not id in edges[e].owners:continue
			all_edges+=1
			if viable.has(e):valid_edges+=1
		if all_edges>=3 and valid_edges==all_edges:actual_selected_closed_fields+=1

func snapshot()->Dictionary:
	return {"source_ok":source_ok,"field_sites":sites.size(),"actual_field_polygons":polygons.size(),"shared_interior_edges":edges.size(),"actual_geographic_junctions":junctions.size(),"planned_edge_roots":planned_edge_roots,"preserved_open_gaps":planned_open_gaps,"actual_selected_edge_roots":actual_selected_edge_roots,"actual_selected_edges":actual_selected_edges,"actual_selected_junctions":actual_selected_junctions,"actual_selected_closed_fields":actual_selected_closed_fields,"actual_interior_patches":actual_interior_patches,"actual_selected_field_types":actual_selected_field_types,"source_seed_spacing_m":SPACING,"physics_or_score_writes":0}

