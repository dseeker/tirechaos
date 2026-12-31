class_name IrishMeadowRenderLod
extends RefCounted
## Pure visual tile plan. Four-metre complete Irish surface, exact two-metre
## tiles around the *actual* authored water footprint. Never builds shapes,
## moves tires, changes the regional profile or selects physical tiles.
const BASE_SPACING:=4
const WATER_SPACING:=2
const WATER_PAD_M:=4.0
const TILE:=RegionalTerrainScale.TILE

static func active(profile:RegionalTerrainScale,bridges:bool)->bool:
	return bridges and profile is IrishRegionalTerrain and not profile is IrishMappedTerrain and profile.fine_spacing_m==WATER_SPACING and ExperimentalFeatures.runtime_requested(&"irish_meadow_render_lod_review") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_render_lod_review").is_empty()

static func water_near(profile:IrishRegionalTerrain,area:Rect2)->bool:
	if not profile.rolling_meadows_active:return false
	for site in profile.meadow_pond_sites:
		# Actual pond distance denominator <= 1.11, water cutoff 1.02.
		# 1.14 safely encloses all actual irregular shoreline; add one
		# 4m visual cell to keep wet edges away from adaptive seam.
		var pad:Vector2=Vector2(site.radii)*(1.36 if profile.natural_banks_active else 1.14)+Vector2.ONE*WATER_PAD_M
		var extent:=Rect2(Vector2(site.center)-pad,pad*2.)
		if area.intersects(extent,true):return true
	if profile.tributary_active:
		var trib=IrishRegionalTerrain.TRIBUTARY
		var tx0:=maxf(area.position.x-float(WATER_PAD_M),trib.START)
		var tx1:=minf(area.end.x+float(WATER_PAD_M),trib.END)
		if tx0<=tx1:
			for i in ceili((tx1-tx0)/2.)+1:
				var x:=minf(tx1,tx0+float(i)*2.)
				var b:Vector2=trib.water_bounds(x)
				if b.y-b.x>.25 and b.y+WATER_PAD_M>=area.position.y and b.x-WATER_PAD_M<=area.end.y:return true
	var model=IrishRegionalTerrain.MEADOWS
	var lo:=maxf(area.position.x-float(WATER_PAD_M),model.RIVER_START)
	var hi:=minf(area.end.x+float(WATER_PAD_M),model.RIVER_END)
	if lo>hi:return false
	# Actual meander sampled every two metres; derivative bound from
	# terrain source is < .61 legacy and < 1.12 in the C² lower reach. The
	# 4m pad covers neighbouring cells and between-post movement.
	for i in ceili((hi-lo)/2.)+1:
		var x:=minf(hi,lo+float(i)*2.)
		var left:float=model.river_water_width(x,-1.,profile.natural_banks_active,profile.pool_riffle_active,profile.lower_brook_active)
		var right:float=model.river_water_width(x,1.,profile.natural_banks_active,profile.pool_riffle_active,profile.lower_brook_active)
		if maxf(left,right)<.25:continue
		var center:float=model.river_center(x,profile.lower_brook_active)
		if center+right+WATER_PAD_M>=area.position.y and center-left-WATER_PAD_M<=area.end.y:return true
	return false

static func spacings(profile:IrishRegionalTerrain)->Dictionary:
	var out:Dictionary={}
	var dims:=Vector2i(profile.dimensions()/TILE)
	for iz in dims.y:
		for ix in dims.x:
			var k:=Vector2i(ix,iz)
			var origin:=profile.minimum+Vector2(k)*TILE
			out[k]=WATER_SPACING if water_near(profile,Rect2(origin,Vector2.ONE*TILE)) else BASE_SPACING
	return out

static func visual_mesh(profile:RegionalTerrainScale,origin:Vector3,spacing:int,indices:PackedInt32Array,render_normals:bool=true)->ArrayMesh:
	# Same grid/diagonal as the stock visual and authoritative 2m
	# collision. Packed arrays avoid per-vertex SurfaceTool calls.
	var cells:=TILE/spacing;var count:=(cells+1)*(cells+1)
	var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array();var tan:=PackedFloat32Array()
	v.resize(count);n.resize(count);uv.resize(count)
	if render_normals:tan.resize(count*4)
	for ix in cells+1:
		for iz in cells+1:
			var i:=ix*(cells+1)+iz;var x:=float(ix*spacing);var z:=float(iz*spacing)
			var wx:=origin.x+x;var wz:=origin.z+z
			v[i]=Vector3(x,profile.height(wx,wz),z)
			var normal:=profile.normal_at(wx,wz) if render_normals else Vector3.UP
			n[i]=normal;uv[i]=Vector2(wx,wz)/3.2
			if render_normals:
				var t:=(Vector3.RIGHT-normal*normal.x).normalized()
				if t.length_squared()<.5:t=Vector3.FORWARD
				tan[i*4]=t.x;tan[i*4+1]=t.y;tan[i*4+2]=t.z;tan[i*4+3]=-1.
	var ar:=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=v;ar[Mesh.ARRAY_NORMAL]=n;ar[Mesh.ARRAY_TEX_UV]=uv;ar[Mesh.ARRAY_INDEX]=indices
	if render_normals:ar[Mesh.ARRAY_TANGENT]=tan
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);return mesh

static func workload(plan:Dictionary,stock_spacing:int)->Dictionary:
	var counts:Dictionary={};var vertices:=0;var triangles:=0
	for k in plan:
		var spacing:int=plan[k];var cells:=TILE/spacing
		counts[str(spacing)]=int(counts.get(str(spacing),0))+1
		vertices+=(cells+1)*(cells+1);triangles+=cells*cells*2
	var stock_cells:=TILE/stock_spacing
	return {"tiles":plan.size(),"tile_counts_by_spacing":counts,"base_vertices":vertices,"base_triangles":triangles,"stock_triangles":plan.size()*stock_cells*stock_cells*2,"stock_vertices":plan.size()*(stock_cells+1)*(stock_cells+1)}
