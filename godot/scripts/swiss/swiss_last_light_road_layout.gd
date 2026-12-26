extends RefCounted
## Canonical source-derived source-tree layout and exact photographed track.
## Placement candidates are derived from aerial foliage responses, not a
## surveyed tree inventory. Runtime never downloads or randomizes sites.
const FOLDER:="res://assets/swiss_last_light/road/"
const FILE:=FOLDER+"road_source_layout.json"
const SHA:="0fb41610bbcd2ee24f82c51ad37e43a17d74c792879b3e142d4c87ce876ff4bb"
const MASK:=FOLDER+"road_landcover_10cm.png"
const MASK_RAW_SHA:="ee23af0eec67667873cca1ce626f40028bd9364cf7031f1c92dc6eb91d3385cf"
const DTM:=FOLDER+"road_dtm_50cm.bin"
const DTM_SHA:="2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c"
const ORIGIN:=Vector2(3520,800)
const END:=Vector2(3680,960)
const MICRO:=Vector2i(53,38)
const CHUNK:=Vector2i(13,9)
const FLAG_SHARED:="--swiss-last-light-road-shared"
const FLAG_ART:="--swiss-last-light-road-art"

static func requested()->bool:return not WebProfile.compatibility() and (FLAG_SHARED in OS.get_cmdline_user_args() or FLAG_ART in OS.get_cmdline_user_args())
static func art()->bool:return requested() and FLAG_ART in OS.get_cmdline_user_args()
static func contains(p:Vector2)->bool:return p.x>=ORIGIN.x and p.x<END.x and p.y>=ORIGIN.y and p.y<END.y
static func verified()->Dictionary:
	if not requested() or not FileAccess.file_exists(FILE) or FileAccess.get_sha256(FILE)!=SHA:return {}
	var d:Variant=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not d is Dictionary or d.get("source_dtm_sha256","")!=DTM_SHA or d.get("landcover_raw_sha256","")!=MASK_RAW_SHA:return {}
	if d.get("region_xz",[])!=[3520.,800.,3680.,960.] or int(d.get("candidate_count",0))!=260:return {}
	var sources:Array=d.get("source_inputs",[])
	if sources.size()!=2 or sources[0].sha256!="ba3aa0a209c2a137123bcf55a548c0359cdd771acdff16a40b889566e75a3a03" or sources[1].sha256!="968eaac42a8d909cd73ee4a35d5b0883e6889c677fc7a6621c65f4ea95948068":return {}
	return d

static func centerline(layout:Dictionary)->Array[Vector2]:
	var r:Array[Vector2]=[]
	for p in layout.get("road_centerline_xz",[]):r.append(Vector2(p[0],p[1]))
	return r
static func distance(p:Vector2,layout:Dictionary)->Vector2:
	var line:=centerline(layout);var widths:Array=layout.road_half_width_m
	var best:=INF;var half:=0.
	for i in line.size()-1:
		var a:=line[i];var r:=line[i+1]-a
		var t:=clampf((p-a).dot(r)/r.length_squared(),0,1)
		var d:=p.distance_to(a+r*t)
		if d<best:best=d;half=lerpf(float(widths[i]),float(widths[i+1]),t)
	return Vector2(best,half)
static func mask_verified()->bool:
	if not ResourceLoader.exists(MASK):return false
	# Source mode checks decoded native mask bytes, independent of PNG
	# encoder version. Export uses pinned source layout and imported resource.
	if not FileAccess.file_exists(MASK):return OS.has_feature("template")
	var im:=Image.new()
	if im.load(ProjectSettings.globalize_path(MASK))!=OK or im.get_size()!=Vector2i(1600,1600):return false
	im.convert(Image.FORMAT_RGB8)
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(im.get_data())
	return ctx.finish().hex_encode()==MASK_RAW_SHA
