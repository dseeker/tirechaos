class_name MeadowScatterBake
extends Resource
## Editor/CLI-built deterministic vegetation recipe, data only. Coordinates
## are global map metres. No player, target or score mutation.
const VERSION:=1
const CELL:=12.0
const STRIDE:=6
const RNG_SEED:=177315
@export var version:int=VERSION
@export var profile:String="web"
@export var bounds:Rect2=Rect2()
@export var catalog:PackedInt32Array
@export var terrain_signature:String
@export var layout_backend:String="native_seeded"
@export var clearance_signature:String
@export var cells:Dictionary={}
# Kilometre-scale regional maps store reusable official authoring templates,
# not millions of eager world transforms. Runtime projects only live cells.
@export var regional_templates:Dictionary={}
@export var regional_signatures:PackedStringArray
@export var regional_cell_count:=0
@export var count:int=0

static func triangulated_height(world:MountainWorld,p:Vector2)->float:
	# Production legacy slope mesh uses the same triangle interpolation for
	# collision and rendering. Never anchor foliage to a smoothed analytic proxy.
	return world.surface_fx_height(p.x,p.y)

static func regional_signature(profile:RegionalTerrainScale)->String:
	var values:=PackedFloat32Array([profile.stage,profile.minimum.x,profile.minimum.y,profile.maximum.x,profile.maximum.y,profile.finish_x,profile.drop,profile.fine_spacing_m,float(profile.dense_geometry)])
	for x in range(int(profile.minimum.x),int(profile.maximum.x)+1,80):
		for z in range(int(profile.minimum.y),int(profile.maximum.y)+1,80):
			values.append(roundf(profile.collision_height(float(x)+.37,float(z)+.21)*10000.0)/10000.0)
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(values.to_byte_array())
	return digest.finish().hex_encode()

static func regional_surface_grid(world:MountainWorld,cell:Vector2i)->Dictionary:
	# A 12m cell aligns to the regional 1m and 2m physical grids.
	var profile:=world.regional_profile as RegionalTerrainScale
	var step:=profile.fine_spacing_m
	var side:=int(CELL)/step+1
	var origin:=Vector2(cell)*CELL
	var heights:=PackedFloat64Array()
	heights.resize(side*side)
	for i in side:
		for j in side:heights[i*side+j]=profile.height(origin.x+i*step,origin.y+j*step)
	return {"origin":origin,"step":step,"side":side,"heights":heights}

static func regional_surface_sample(grid:Dictionary,p:Vector2)->Vector2:
	var local:Vector2=(p-grid.origin)/float(grid.step)
	var side:int=grid.side
	var ix:=clampi(floori(local.x),0,side-2)
	var iz:=clampi(floori(local.y),0,side-2)
	var u:=clampf(local.x-ix,0.,1.);var v:=clampf(local.y-iz,0.,1.)
	var heights:PackedFloat64Array=grid.heights
	var a:=heights[ix*side+iz];var b:=heights[(ix+1)*side+iz]
	var c:=heights[ix*side+iz+1];var d:=heights[(ix+1)*side+iz+1]
	var h:=a+(b-a)*u+(c-a)*v
	var dx:=b-a;var dz:=c-a
	if u+v>1.0:
		h=d+(c-d)*(1.0-u)+(b-d)*(1.0-v);dx=d-c;dz=d-b
	dx/=float(grid.step);dz/=float(grid.step)
	return Vector2(h,1.0/sqrt(1.0+dx*dx+dz*dz))

func regional_mode()->bool:return not regional_templates.is_empty()

func has_cell(cell:Vector2i)->bool:
	if not regional_mode():return cells.has(cell)
	return bounds.intersects(Rect2(Vector2(cell)*CELL,Vector2.ONE*CELL))

func template_cell(world:MountainWorld,cell:Vector2i,meta:PackedInt32Array,small:Array[int],tall:Array[int],grid:Dictionary)->PackedFloat32Array:
	var mode:="normal"
	var mid:=Vector2(cell)*CELL+Vector2.ONE*CELL*.5
	# Original dense launch habitat retained, dense grass elsewhere is
	# moderate true-scale individual detail on top of photographed turf.
	if profile=="high" and Rect2(Vector2(-26,-52),Vector2(185,104)).has_point(mid):mode="launch"
	var templates:Array=regional_templates.get(mode,[])
	if templates.is_empty():return PackedFloat32Array()
	var cell_hash:=posmod(cell.x*92821+cell.y*68917,2147483647)
	var source:PackedFloat32Array=templates[cell_hash%templates.size()]
	var twist:=float(posmod(cell.x*97+cell.y*313,4))*PI*.5
	var mirror:=1.0 if posmod(cell.x*31+cell.y*19,2)==0 else -1.0
	var transforms:Array[Transform3D]=[]
	for i in range(0,source.size(),4):
		var raw:=Vector2((source[i]-CELL*.5)*mirror,source[i+1]-CELL*.5).rotated(twist)+mid
		var yaw:float=source[i+2]*mirror+twist
		transforms.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*source[i+3]),Vector3(raw.x,0,raw.y)))
	var kind:="radial_high" if profile=="high" and mode=="normal" else profile
	return consume_layout_cell(world,cell,kind,meta,small,tall,grid,transforms,regional_surface_grid(world,cell))

static func signature(world:MountainWorld)->String:
	var values:PackedFloat32Array=PackedFloat32Array([world.biome,world.finish_x])
	for x in range(-24,135,12):
		for z in range(-48,49,12):values.append(roundf(world.height(x,z)*1000.0)/1000.0)
	var bytes:=values.to_byte_array()
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(bytes)
	return digest.finish().hex_encode()

static func _add_exclusion(grid:Dictionary,p:Vector2,radius:float)->void:
	var cell:=Vector2i(floori(p.x/CELL),floori(p.y/CELL))
	if not grid.has(cell):grid[cell]=[]
	grid[cell].append(Vector3(p.x,p.y,radius))

static func exclusion_grid(world:MountainWorld,include_wildlife:=true)->Dictionary:
	var grid:Dictionary={}
	for target in world.targets.get_children():
		if target is DescentTarget:
			if not include_wildlife and target.kind>=3:continue
			var r:=.45
			if target.kind>=3:r=maxf(.45,DescentTarget.ANIMAL_SIZES[target.kind-3].length()*.24)
			_add_exclusion(grid,Vector2(target.position.x,target.position.z),r)
	if is_instance_valid(world.scenery):
		for body in world.scenery.fixed:
			if is_instance_valid(body):
				var r:=.58 if body.get_meta("scenery_kind","")=="tree" else .42
				_add_exclusion(grid,Vector2(body.global_position.x,body.global_position.z),r)
	if is_instance_valid(world.irish_rock_field):
		for entry in world.irish_rock_field.records:
			var t:Transform3D=entry.transform
			var sz:Vector3=entry.mesh.get_aabb().size*t.basis.get_scale()
			_add_exclusion(grid,Vector2(entry.body.global_position.x,entry.body.global_position.z),maxf(sz.x,sz.z)*.46)
	if is_instance_valid(world.regional_upland_landscape):
		for d in world.regional_upland_landscape.planned_exclusions:_add_exclusion(grid,Vector2(d.x,d.y),d.z)
	return grid

static func scene_clearance_signature(world:MountainWorld)->String:
	var grid:=exclusion_grid(world,false)
	var keys:=grid.keys();keys.sort_custom(func(a,b):return a.x<b.x or (a.x==b.x and a.y<b.y))
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256)
	for key in keys:
		var records:Array=grid[key].duplicate()
		records.sort_custom(func(a,b):return a.x<b.x or (is_equal_approx(a.x,b.x) and (a.y<b.y or (is_equal_approx(a.y,b.y) and a.z<b.z))))
		for e:Vector3 in records:digest.update(PackedInt32Array([roundi(e.x*100.0),roundi(e.y*100.0),roundi(e.z*100.0)]).to_byte_array())
	return digest.finish().hex_encode()

static func clear_site(grid:Dictionary,p:Vector2,padding:=0.02)->bool:
	var cell:=Vector2i(floori(p.x/CELL),floori(p.y/CELL))
	for x in range(-1,2):
		for z in range(-1,2):
			for e:Vector3 in grid.get(cell+Vector2i(x,z),[]):
				if p.distance_squared_to(Vector2(e.x,e.y))<pow(e.z+padding,2):return false
	return true

static func build(world:MountainWorld,area:Rect2,kind:String,meta:PackedInt32Array,small:Array[int],tall:Array[int])->MeadowScatterBake:
	var result:=MeadowScatterBake.new()
	result.profile=kind;result.bounds=area;result.catalog=meta;result.terrain_signature=signature(world);result.clearance_signature=scene_clearance_signature(world)
	if meta.size()!=4 or small.is_empty():return result
	var grid:=exclusion_grid(world)
	var first:=Vector2i(floori(area.position.x/CELL),floori(area.position.y/CELL))
	var last:=Vector2i(ceili(area.end.x/CELL),ceili(area.end.y/CELL))
	for ix in range(first.x,last.x):
		for iz in range(first.y,last.y):
			var cell:=Vector2i(ix,iz)
			var records:=build_cell(world,cell,kind,meta,small,tall,grid)
			# Build the full deterministic cell first; clipping a requested
			# subregion does not shift RNG state or alter an overlapping cell.
			var filtered:=PackedFloat32Array()
			for i in range(0,records.size(),STRIDE):
				if area.has_point(Vector2(records[i+1],records[i+3])):
					for j in STRIDE:filtered.append(records[i+j])
			if filtered.size()>0:
				result.cells[cell]=filtered
				result.count+=filtered.size()/STRIDE
	return result

static func build_cell(world:MountainWorld,cell:Vector2i,kind:String,meta:PackedInt32Array,small:Array[int],tall:Array[int],grid:Dictionary)->PackedFloat32Array:
	var web:=kind=="web"
	var n:=6 if web else (38 if kind=="high" else 8)
	var spacing:=CELL/float(n)
	var rng:=RandomNumberGenerator.new()
	rng.seed=RNG_SEED+cell.x*73856093+cell.y*19349663+(1 if web else (2 if kind=="low" else 3))*83492791
	var origin:=Vector2(cell)*CELL
	var out:=PackedFloat32Array()
	var cell_hash:=posmod(cell.x*92821+cell.y*68917,2147483647)
	for ix in n:
		for iz in n:
			var p:=origin+Vector2(ix+rng.randf(),iz+rng.randf())*spacing
			var yaw:=rng.randf()*TAU
			var scale:=rng.randf_range(.76,1.35)
			var chance:=rng.randf()
			var pick:=rng.randi()
			var tall_chance:=rng.randf()
			var bunch_chance:=rng.randf()
			var slope:=world.normal_at(p.x,p.y).y
			if slope<.76 or not clear_site(grid,p):continue
			if world.outside_map(Vector3(p.x,world.height(p.x,p.y),p.y)) or world.in_lake(p.x,p.y):continue
			var exposure:=world.earth_exposure(p.x,p.y)
			var band:=.55+.25*sin(p.x*.21+p.y*.13)+.18*cos(p.y*.31-p.x*.083)
			var soil:=maxf(.52*smoothstep(.70,.94,exposure),.72*smoothstep(.16,.42,1.0-slope))
			# Naturally scattered taller grass in moist, low-exposure pockets.
			var cover:=clampf(.78-.70*soil+.11*(band-.5),.12,.88)
			if chance>cover:continue
			var window:=mini(small.size(),2 if web else 3)
			var idx:int=small[posmod(cell_hash+int(pick%window),small.size())]
			if not tall.is_empty() and tall_chance<(.075 if web else .035)*band:
				idx=tall[posmod(cell_hash,tall.size())]
			elif meta[1]>0 and bunch_chance<(.045 if web else .035)*band:
				idx=meta[0]+posmod(cell_hash,meta[1])
			_write(out,world,p,idx,yaw,scale)
	# Sparse botanical pockets. Deterministic independent cell placement;
	# flowers and low herbs prefer grass, avoid rocks and target silhouettes.
	var patch:=origin+Vector2(rng.randf_range(1.0,11.0),rng.randf_range(1.0,11.0))
	var patch_roll:=rng.randf()
	if patch_roll<(.36 if web else .58) and world.earth_exposure(patch.x,patch.y)<.66:
		for i in (1 if web else 3):
			var p:=patch+Vector2(rng.randf_range(-.65,.65),rng.randf_range(-.65,.65))
			var use_flower:=rng.randf()<.46
			var index:=meta[0]+meta[1]
			if use_flower:index+=rng.randi_range(0,meta[2]-1)
			else:index+=meta[2]+rng.randi_range(0,meta[3]-1)
			var yaw:=rng.randf()*TAU;var scale:=rng.randf_range(.75,1.2)
			if world.normal_at(p.x,p.y).y<.84 or not clear_site(grid,p,.2) or world.in_lake(p.x,p.y):continue
			if world.outside_map(Vector3(p.x,world.height(p.x,p.y),p.y)):continue
			_write(out,world,p,index,yaw,scale)
	return out

static func consume_layout_cell(world:MountainWorld,cell:Vector2i,kind:String,meta:PackedInt32Array,small:Array[int],tall:Array[int],grid:Dictionary,transforms:Array[Transform3D],surface_grid:Dictionary={})->PackedFloat32Array:
	var web:=kind=="web"
	var n:=6 if web else (38 if kind=="high" else (20 if kind=="radial_high" else 8))
	var spacing:=CELL/float(n)
	var rng:=RandomNumberGenerator.new()
	rng.seed=RNG_SEED+cell.x*73856093+cell.y*19349663+991
	var cell_hash:=posmod(cell.x*92821+cell.y*68917,2147483647)
	var occupied:Dictionary={}
	var out:=PackedFloat32Array()
	var cell_bounds:=Rect2(Vector2(cell)*CELL,Vector2.ONE*CELL)
	# Official ProtonScatter candidate transforms (position, yaw and uniform
	# scale) are consumed in their generated order. Adapt only ground height
	# and biome filtering, not the chosen authored horizontal transform.
	for tr in transforms:
		var p:=Vector2(tr.origin.x,tr.origin.z)
		var chance:=rng.randf()
		var pick:=rng.randi()
		var tall_chance:=rng.randf()
		var bunch_chance:=rng.randf()
		if not cell_bounds.has_point(p) or not clear_site(grid,p):continue
		var surf:=regional_surface_sample(surface_grid,p) if not surface_grid.is_empty() else Vector2(world.height(p.x,p.y),world.normal_at(p.x,p.y).y)
		var slope:=surf.y
		if slope<.76 or world.in_lake(p.x,p.y) or world.outside_map(Vector3(p.x,surf.x,p.y)):continue
		var exposure:=world.earth_exposure(p.x,p.y)
		var band:=.55+.25*sin(p.x*.21+p.y*.13)+.18*cos(p.y*.31-p.x*.083)
		var soil:=maxf(.52*smoothstep(.70,.94,exposure),.72*smoothstep(.16,.42,1.0-slope))
		var cover:=clampf(.78-.70*soil+.11*(band-.5),.12,.88)
		if chance>cover:continue
		# Bounded Poisson-like rejection on the random point domain. Margin
		# from cell edges gives neighboring cells the same minimum gap.
		var min_gap:=spacing*.23
		var local:=p-cell_bounds.position
		if minf(minf(local.x,local.y),minf(CELL-local.x,CELL-local.y))<min_gap*.5:continue
		var k:=Vector2i(floori(p.x/min_gap),floori(p.y/min_gap))
		var too_close:=false
		for x in range(-1,2):
			for z in range(-1,2):
				for prev:Vector2 in occupied.get(k+Vector2i(x,z),[]):
					if p.distance_squared_to(prev)<min_gap*min_gap:too_close=true
		if too_close:continue
		if not occupied.has(k):occupied[k]=[]
		occupied[k].append(p)
		var idx:=small[posmod(cell_hash+int(pick%mini(small.size(),2 if web else 3)),small.size())]
		# On the sparse Web profile, show genuine taller source plants
		# in fertile pockets instead of nearly invisible short tufts only.
		# Keep native dense grass and dry/rocky soil proportions unchanged.
		var lush:=clampf((1.0-soil)*band,0.0,1.0)
		var tall_rate:=.10+.17*lush if web else .035*band
		var bunch_rate:=.07+.18*lush if web else .035*band
		if tall_chance<tall_rate and not tall.is_empty():idx=tall[posmod(cell_hash,tall.size())]
		elif bunch_chance<bunch_rate and meta[1]>0:idx=meta[0]+posmod(cell_hash,meta[1])
		# Genuine data from the authoring stack: sparse herb/flower accents
		# are chosen in the same habitat from approved existing source variants.
		if chance<(.016 if web else .002) and exposure<.60 and slope>.84 and clear_site(grid,p,.18):
			idx=meta[0]+meta[1]+(int(pick%meta[2]) if pick%2==0 else meta[2]+int(pick%meta[3]))
		var scale:=clampf(tr.basis.get_scale().x*.76,.76,1.25)
		if web and (idx in tall or (idx>=meta[0] and idx<meta[0]+meta[1])):scale=maxf(scale,.96)
		_write(out,world,p,idx,tr.basis.get_euler().y,scale,surf.x if not surface_grid.is_empty() else NAN)
	return out

static func _write(data:PackedFloat32Array,world:MountainWorld,p:Vector2,index:int,yaw:float,scale:float,ground:float=NAN)->void:
	# Packed arrays are reference-counted; append_array changes the passed
	# container's data (no Variant/object serialization, deterministic order).
	data.append_array(PackedFloat32Array([index,p.x,(triangulated_height(world,p) if is_nan(ground) else ground)-.009,p.y,yaw,scale]))

func is_valid_for(world:MountainWorld,kind:String,meta:PackedInt32Array)->bool:
	if version!=VERSION or profile!=kind or catalog!=meta or count<=0:return false
	if regional_mode():
		if not world.regional_profile is IrishRegionalTerrain:return false
		return regional_signature(world.regional_profile) in regional_signatures and bounds==Rect2(world.regional_profile.minimum,world.regional_profile.dimensions())
	return world.regional_profile==null and terrain_signature==signature(world) and clearance_signature==scene_clearance_signature(world)

func placement_digest()->String:
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256)
	if regional_mode():
		for mode in ["normal","launch"]:
			for t:PackedFloat32Array in regional_templates.get(mode,[]):hash.update(t.to_byte_array())
		for signature in regional_signatures:hash.update(signature.to_utf8_buffer())
		return hash.finish().hex_encode()
	var keys:=cells.keys();keys.sort_custom(func(a,b):return a.x<b.x or (a.x==b.x and a.y<b.y))
	for key in keys:
		hash.update(PackedInt32Array([key.x,key.y]).to_byte_array())
		hash.update((cells[key] as PackedFloat32Array).to_byte_array())
	return hash.finish().hex_encode()
