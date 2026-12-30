class_name IrishSligoNativeMaterial
extends RefCounted
## Categorical source atlas, exact bytes. Authored material recipes are visual
## interpretation only, never source photography or physical land use.
const CLASS_NAMES=["UNMAPPED_OFFICIAL","Amenity Grassland","Bare Peat","Bare Soil and Disturbed Ground","Blanket Bog","Broadleaved Forest and Woodland","Buildings","Coniferous Forest","Cultivated Land","Cutover Bog","Dry Heath","Exposed Rock and Sediments","Hedgerows","Improved Grassland","Other Artificial Surfaces","Raised Bog","Rivers and Streams","Scrub","Transitional Forest","Treelines","Ways","Wet Grassland","Wet Heath"]
# grass, damp soil, rock, compact gravel; one explicit recipe per source class.
const WEIGHTS=[
	Vector4(1,0,0,0),Vector4(.95,.05,0,0),Vector4(.08,.92,0,0),Vector4(.10,.60,.05,.25),
	Vector4(.50,.50,0,0),Vector4(.65,.35,0,0),Vector4(.0,.0,.35,.65),Vector4(.42,.55,.03,0),
	Vector4(.25,.55,0,.20),Vector4(.25,.75,0,0),Vector4(.70,.20,.10,0),Vector4(.05,.05,.85,.05),
	Vector4(.77,.23,0,0),Vector4(.96,.04,0,0),Vector4(.05,.05,.25,.65),Vector4(.48,.52,0,0),
	Vector4(.0,.55,.45,0),Vector4(.65,.25,.10,0),Vector4(.55,.42,.03,0),Vector4(.65,.35,0,0),
	Vector4(.10,.04,.14,.72),Vector4(.75,.25,0,0),Vector4(.62,.30,.08,0)]
const TINTS=[
	Color.WHITE,Color("d9e8ca"),Color("66513f"),Color("c9b698"),Color("9d9b6e"),Color("91a06f"),
	Color("a9a39a"),Color("82947b"),Color("b8a98b"),Color("8b6d50"),Color("b6a77a"),
	Color("c1c3ba"),Color("798d54"),Color("d4e4ae"),Color("b1b1a9"),Color("a2a170"),
	Color("657e80"),Color("94a373"),Color("889d72"),Color("82975e"),Color("c0bbab"),
	Color("9ebd91"),Color("98a67e")]
var fault:=""
var atlas_sha:=""
var atlas:Image
func build_class_atlas(source:IrishSligoNativeGrid)->Image:
	if not source.loaded:return null
	var bytes:=PackedByteArray()
	for ty in IrishSligoNativeGrid.TY:
		var band:Array[PackedByteArray]=[]
		for tx in IrishSligoNativeGrid.TX:
			var item:=source.tile(Vector2i(tx,ty))
			if item.is_empty():fault=source.fault;return null
			band.append(item["class"])
		for row in (161 if ty==IrishSligoNativeGrid.TY-1 else 160):
			for tx in IrishSligoNativeGrid.TX:
				var count:=161 if tx==IrishSligoNativeGrid.TX-1 else 160
				bytes.append_array(band[tx].slice(row*161,row*161+count))
	atlas_sha=IrishSligoNativeGrid._sha(bytes)
	if bytes.size()!=IrishSligoNativeGrid.WIDTH*IrishSligoNativeGrid.HEIGHT or atlas_sha!=IrishSligoNativeGrid.CLASS_SHA:
		fault="exact complete original categorical atlas failed";return null
	atlas=Image.create_from_data(IrishSligoNativeGrid.WIDTH,IrishSligoNativeGrid.HEIGHT,false,Image.FORMAT_R8,bytes)
	return atlas
func material(source:IrishSligoNativeGrid)->ShaderMaterial:
	if build_class_atlas(source)==null:return null
	var shader:=load("res://shaders/irish_sligo_native_ground.gdshader") as Shader
	if shader==null:return null
	var m:=ShaderMaterial.new();m.shader=shader
	m.set_shader_parameter("classes",ImageTexture.create_from_image(atlas))
	var weights:=PackedVector4Array(WEIGHTS)
	var tints:=PackedVector4Array()
	for tint in TINTS:tints.append(Vector4(tint.r,tint.g,tint.b,tint.a))
	m.set_shader_parameter("class_weights",weights);m.set_shader_parameter("class_tints",tints)
	for spec in [["grass","leafy_grass"],["soil","damp_field"],["rock","rock_ground"],["gravel","grass_path_2"]]:
		for channel in ["albedo","normal","roughness"]:
			var tex:=load("res://assets/terrain/%s_%s.jpg"%[spec[1],channel]) as Texture2D
			if tex==null:fault="credited PBR input missing";return null
			m.set_shader_parameter("%s_%s"%[spec[0],channel],tex)
	return m
