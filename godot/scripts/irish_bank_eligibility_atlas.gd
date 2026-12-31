class_name IrishBankEligibilityAtlas
extends RefCounted
## Pure visual, directly sampled from the live physical water/ground source.
## No authored shore mask, static texture, collision or gameplay changes.
const ID=&"irish_meadow_bank_eligibility_review"
const DX:=.5
const DZ:=.5
const MAX_DISTANCE:=3.5
const BUCKET:=2.0
const MAX_TILE_WIDTH:=181
const MAX_ATLAS_HEIGHT:=4096
var tiles:Array[Dictionary]=[]
var stats:Dictionary={}
var origins:=PackedVector4Array()
var sizes:=PackedVector4Array()
var lower:=false
var tributary:=false
var source:Node3D
var wet_buckets:Dictionary={}
var row_water_levels:Dictionary={}

func _key(p:Vector2)->Vector2i:return Vector2i(floori(p.x/BUCKET),floori(p.y/BUCKET))
func _center(kind:int,x:float)->float:
	if kind==3:return IrishRegionalTerrain.MEADOWS.river_center(x,lower)
	if kind==4:return IrishRegionalTerrain.TRIBUTARY.center(x)
	return 0.
func _position(tile:Dictionary,row:int,col:int)->Vector2:
	var x:float=float(tile.x)+float(row)*DX
	return Vector2(x,float(tile.z)+float(col)*DZ+_center(int(tile.kind),x))
func _add_tile(kind:int,x0:float,x1:float,z0:float,z1:float)->bool:
	var nx:=ceili((x1-x0)/DX)+1
	var nz:=ceili((z1-z0)/DZ)+1
	if nx<2 or nz<2 or nz>MAX_TILE_WIDTH:return false
	var tile:Dictionary={"kind":kind,"x":x0,"z":z0,"cols":nz,"rows":nx}
	var diagonal:float=sqrt(DX*DX+DZ*DZ)
	for row in range(nx-1):
		var x:=x0+row*DX
		var c0:=_center(kind,x)
		var c1:=_center(kind,x+DX)
		var cm:=_center(kind,x+.5*DX)
		diagonal=maxf(diagonal,sqrt(DX*DX+pow(DZ+absf(c1-c0)+2.*absf(cm-(c0+c1)*.5),2.)))
	# Every texel influences only its adjacent cell corners. Retain a
	# margin for floating-point coordinates/curve interpolation and only
	# admit posts sufficiently near a genuine wet source point.
	tile.diagonal=diagonal
	tile.radius=minf(2.5,MAX_DISTANCE-diagonal-.15)
	if float(tile.radius)<1.1:return false
	var points:=PackedVector2Array()
	var ids:=PackedInt32Array()
	points.resize(nx*nz);ids.resize(nx*nz)
	for row in nx:
		for col in nz:
			var index:=row*nz+col
			var p:=_position(tile,row,col)
			var site:int=source.water_site_at(p.x,p.y)
			points[index]=p;ids[index]=site
			if site>=0:
				# Canonical ponds have a constant datum; flowing site levels
				# depend only on x. Reuse an actual successful source query
				# per site/row during this single immutable build.
				var level_key:=Vector2i(roundi(p.x/DX),site)
				if not row_water_levels.has(level_key):row_water_levels[level_key]=float(source.water_surface_at(p.x,p.y))
				var entry:=Vector4(p.x,p.y,float(row_water_levels[level_key]),float(site))
				var key:=_key(p)
				if not wet_buckets.has(key):wet_buckets[key]=PackedVector4Array()
				var bucket:PackedVector4Array=wet_buckets[key]
				bucket.append(entry);wet_buckets[key]=bucket
	tile.points=points;tile.ids=ids;tiles.append(tile)
	return true

func configure(land:Node3D)->bool:
	tiles.clear();stats.clear();wet_buckets.clear();row_water_levels.clear();source=land
	if not is_instance_valid(source) or not source.has_irish_meadow_water():return false
	var profile:IrishRegionalTerrain=source.regional_profile
	if profile==null or not profile.natural_banks_active or profile.meadow_pond_sites.size()!=3:return false
	lower=profile.lower_brook_active;tributary=profile.tributary_active
	for i in 3:
		var site:Dictionary=profile.meadow_pond_sites[i]
		var center:Vector2=site.center;var r:Vector2=site.radii*1.36+Vector2.ONE*MAX_DISTANCE
		if not _add_tile(i,floorf((center.x-r.x)/DX)*DX,ceilf((center.x+r.x)/DX)*DX,floorf((center.y-r.y)/DZ)*DZ,ceilf((center.y+r.y)/DZ)*DZ):return false
	var m=IrishRegionalTerrain.MEADOWS
	var finish:float=m.LOWER.WATER_END_FINISH if lower else m.RIVER_END-32.
	if not _add_tile(3,m.RIVER_START+25.-MAX_DISTANCE,finish+MAX_DISTANCE,-13.,13.):return false
	if tributary:
		var t=IrishRegionalTerrain.TRIBUTARY
		if not _add_tile(4,t.START,t.END,-13.,13.):return false
	var count:=0;var wet_count:=0;var eligible:=0;var per_site:Dictionary={};var per_tile:Array=[]
	for tile in tiles:
		var cols:int=tile.cols;var rows:int=tile.rows
		var points:PackedVector2Array=tile.points;var ids:PackedInt32Array=tile.ids
		var img:=Image.create(cols,rows,false,Image.FORMAT_RGBA8)
		img.fill(Color(0,0,0,0))
		var present:=0;var local_wet:=0;var max_dist:=0.;var min_dist:=999.
		var radius:float=tile.radius
		var moat:float=float(tile.diagonal)+.15
		for i in points.size():
			count+=1
			if ids[i]>=0:
				local_wet+=1;wet_count+=1;continue
			var p:=points[i]
			var key:=_key(p)
			var nearest:=radius*radius
			var winner:=Vector4.ZERO;var found:=false
			for dx in range(-2,3):
				for dz in range(-2,3):
					var bucket:PackedVector4Array=wet_buckets.get(key+Vector2i(dx,dz),PackedVector4Array())
					for candidate in bucket:
						var d:=p.distance_squared_to(Vector2(candidate.x,candidate.y))
						if d<nearest:nearest=d;winner=candidate;found=true
			if not found:continue
			var distance:=sqrt(nearest)
			# Erode the analytic shore mask away from sampled wet points by
			# more than the maximum cell diagonal. Prevent a wet source
			# sample from contributing through interpolation or padding.
			if distance<=moat:continue
			var rise:float=source.surface_fx_height(p.x,p.y)-winner.z
			if rise<-.015 or rise>.55:continue
			var weight:=smoothstep(moat,moat+.25,distance)*(1.-smoothstep(1.35,radius,distance))
			if weight<.004:continue
			img.set_pixel(i%cols,floori(float(i)/cols),Color(weight,distance/MAX_DISTANCE,(winner.w+1.)/8.,1.))
			var site_key:=str(int(winner.w));per_site[site_key]=int(per_site.get(site_key,0))+1
			present+=1;eligible+=1;max_dist=maxf(max_dist,distance);min_dist=minf(min_dist,distance)
		tile.erase("points");tile.erase("ids");tile.image=img
		per_tile.append({"site":tile.kind,"size":[cols,rows],"wet_posts":local_wet,"eligible_posts":present,"nearest_wet_max_m":max_dist,"nearest_wet_min_m":min_dist,"cell_diagonal_max_m":tile.diagonal,"interpolated_reach_bound_m":max_dist+float(tile.diagonal)+.15})
	wet_buckets.clear()
	var actual_level_query_count:=row_water_levels.size();row_water_levels.clear()
	stats={"source":"actual_live_physical_water_site_and_surface_fx_height","posts":count,"actual_water_level_queries":actual_level_query_count,"wet_posts":wet_count,"eligible_posts":eligible,"sites":per_site,"tiles":per_tile,"extra_sampler_count":0,"max_distance_m":MAX_DISTANCE}
	return eligible>0 and per_site.size()>=4

func layout(start_height:int,width:int)->int:
	origins.resize(5);sizes.resize(5)
	var height:=start_height
	for tile in tiles:
		if int(tile.cols)>width:return -1
		var k:int=tile.kind
		tile.origin=Vector2i(1,height+1)
		origins[k]=Vector4(1.,height+1.,tile.x,tile.z)
		sizes[k]=Vector4(tile.cols,tile.rows,DX,DZ)
		height+=int(tile.rows)+2
	if height>MAX_ATLAS_HEIGHT:return -1
	stats["runtime_atlas_added_rows"]=height-start_height
	return height
