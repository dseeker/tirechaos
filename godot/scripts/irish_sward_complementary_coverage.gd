class_name IrishSwardComplementaryCoverage
extends RefCounted
## Optional cosmetic density handoff. Every texel counts actual accepted
## near-sward roots; masks never synthesize coverage from the camera radius.
const CELL:float=2.0
const SUBCELL:float=.25
const BINS:int=8
const SIDE_CELLS:int=19
const SIDE:int=SIDE_CELLS*BINS
const HALF:int=9
const SOURCE_DOMINANT:float=.65
const SOURCE_OTHER_MAX:float=.20
var cells:Dictionary={}
var image:Image
var texture:ImageTexture
var origin:Vector2i=Vector2i.ZERO
var dirty:bool=true
var initialized:bool=false
var uploads:int=0
var covered_bins:int=0

static func eligible(web:bool,renderer:String,low:bool,stage:int,requested:bool,lush_active:bool,kind:String)->bool:
	return requested and lush_active and not web and renderer=="forward_plus" and not low and stage==0 and kind in ["grass","turf"]

static func source_qualified(cover:Color)->bool:
	return cover.r>=SOURCE_DOMINANT and cover.a<SOURCE_OTHER_MAX and cover.r>=maxf(cover.g,cover.b)

static func root_counts(key:Vector2i,roots:Array[Dictionary])->PackedByteArray:
	var result:=PackedByteArray();result.resize(BINS*BINS);result.fill(0)
	var base:=Vector2(key)*CELL
	for record in roots:
		var p:Vector3=record.root
		var b:=Vector2i(((Vector2(p.x,p.z)-base)/SUBCELL).floor())
		if b.x<0 or b.y<0 or b.x>=BINS or b.y>=BINS:continue
		var index:int=b.y*BINS+b.x
		# Preserve exact accepted count, no synthetic density. Under the
		# original 24x24 jittered grid this is at most 9 per .25m bin.
		result[index]=mini(255,int(result[index])+1)
	return result

func add_cell(key:Vector2i,counts:PackedByteArray,allowed:PackedByteArray)->void:
	assert(counts.size()==BINS*BINS and allowed.size()==counts.size())
	var qualified:=counts.duplicate()
	for i in qualified.size():
		if allowed[i]==0:qualified[i]=0
	cells[key]=qualified
	dirty=true

func remove_cell(key:Vector2i)->void:
	if cells.erase(key):dirty=true

func refresh(focus:Vector2)->bool:
	var new_origin:=Vector2i((focus/CELL).floor())-Vector2i(HALF,HALF)
	if initialized and not dirty and new_origin==origin:return false
	origin=new_origin;initialized=true;dirty=false
	# R8 exact count/255, decoded as count in the shader. Unrepresented
	# bins are zero. No interpolated bleed onto another source class.
	image=Image.create_empty(SIDE,SIDE,false,Image.FORMAT_R8)
	image.fill(Color(0,0,0,1));covered_bins=0
	for key_variant in cells:
		var key:Vector2i=key_variant
		var offset:Vector2i=(key-origin)*BINS
		if offset.x<0 or offset.y<0 or offset.x+BINS>SIDE or offset.y+BINS>SIDE:continue
		var data:PackedByteArray=cells[key]
		for y in BINS:
			for x in BINS:
				var count:int=data[y*BINS+x]
				if count<=0:continue
				image.set_pixel(offset.x+x,offset.y+y,Color(float(count)/255.,0,0,1))
				if count>=8:covered_bins+=1
	if texture==null:texture=ImageTexture.create_from_image(image)
	else:texture.update(image)
	uploads+=1;return true

func count_at(point:Vector2)->int:
	if not initialized or image==null:return 0
	var b:=Vector2i(((point-Vector2(origin)*CELL)/SUBCELL).floor())
	if b.x<0 or b.y<0 or b.x>=SIDE or b.y>=SIDE:return 0
	return roundi(image.get_pixel(b.x,b.y).r*255.)

func snapshot()->Dictionary:
	return {"active":true,"resident_cells":cells.size(),"covered_bins_ge8":covered_bins,"image_px":[SIDE,SIDE],"origin_cell":[origin.x,origin.y],"uploads":uploads,"source_dominant":SOURCE_DOMINANT,"source_other_max":SOURCE_OTHER_MAX}

func bind(material:ShaderMaterial,eye:Vector3)->void:
	# Called only by grass/turf materials explicitly selected at startup.
	material.set_shader_parameter("sward_lod_enabled",initialized and texture!=null)
	if not initialized or texture==null:return
	material.set_shader_parameter("sward_lod_counts",texture)
	material.set_shader_parameter("sward_lod_origin",Vector2(origin)*CELL)
	material.set_shader_parameter("sward_lod_eye",eye)
