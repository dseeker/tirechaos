class_name TireLiveryCatalog
extends RefCounted
## Pure cosmetic design catalog: stock, custom, elite. No unlocks, scoring,
## physics parameters, mass, contact, tread relief or functional fittings.
const ATLAS_PATH:="res://assets/career_tires/livery/sidewall_livery_masks.png"
const IDS:=["child_bike", "adult_bike", "wheelbarrow", "motorcycle", "mini_car", "luxury_car", "suv", "forklift", "skid_steer", "heavy_truck", "tractor", "monster_truck", "quarry_loader", "mining_truck", "ultra_mining_truck"]
const DESIGNS:={
	"child_bike":[["Red Comet", "COMET", "#c54a42", "#f1b85f", "#e8ded3", "spark"], ["Sunburst", "SUNBURST", "#d8a53d", "#b74e69", "#fff0c1", "ray"]],
	"adult_bike":[["Club Sprint", "SPRINT", "#b53946", "#ddd4c6", "#f2eadc", "speed"], ["Brassline", "BRASSLINE", "#bca166", "#263d48", "#e3d8b8", "double"]],
	"wheelbarrow":[["Garden Clay", "GARDEN", "#ac6947", "#748b4a", "#e9d8b7", "block"], ["Workshop", "WORKSHOP", "#487f9c", "#b4c9cf", "#ede6d3", "dash"]],
	"motorcycle":[["Apex Circuit", "APEX", "#c64843", "#dcdad8", "#f2e9df", "speed"], ["Midnight Track", "MIDNIGHT", "#b5965d", "#697b88", "#e4dabe", "pinstripe"]],
	"mini_car":[["Metro Mint", "METRO", "#56a999", "#d7ddd1", "#f3ece0", "double"], ["Pocket Rally", "RALLY", "#b43e3e", "#d6c6a9", "#efe3d1", "speed"]],
	"luxury_car":[["Atelier Titanium", "ATELIER", "#9eaeb7", "#536b89", "#e3e6e3", "pinstripe"], ["Obsidian Copper", "OBSIDIAN", "#a16b52", "#76818c", "#dcd3cc", "dash"]],
	"suv":[["Expedition", "EXPEDITION", "#c57b43", "#b5a479", "#ded8bd", "chevron"], ["Glacier Trek", "GLACIER", "#4f91a4", "#bfc9c8", "#edf0ea", "dash"]],
	"forklift":[["Safety Line", "SAFETY", "#d0aa3e", "#505a5a", "#f1d78d", "hazard"], ["Logistics Blue", "LOGISTICS", "#4e95af", "#99aab3", "#dfe9e8", "dash"]],
	"skid_steer":[["Site Marker", "SITE", "#cb733b", "#5b6468", "#e7d5b9", "hazard"], ["Concrete Crew", "CONCRETE", "#bfaa62", "#8e979d", "#e9e3cb", "block"]],
	"heavy_truck":[["Freightline", "FREIGHT", "#4d76a3", "#aab8bf", "#e0e6e7", "double"], ["Night Haul", "NIGHTHAUL", "#c19450", "#526477", "#e7d9b8", "dash"]],
	"tractor":[["Field Green", "FIELD", "#64834d", "#c0b46b", "#e8e0bd", "double"], ["Estate Red", "ESTATE", "#ab4b43", "#c7baa0", "#e9d9c0", "pinstripe"]],
	"monster_truck":[["Arena Pulse", "PULSE", "#3e9fa8", "#b96e9f", "#e2e6df", "spark"], ["Volt Monster", "VOLT", "#a2b64c", "#465765", "#e3ebc6", "chevron"]],
	"quarry_loader":[["Quarry Signal", "QUARRY", "#c58840", "#727e83", "#e6d8b6", "hazard"], ["Copper Pit", "COPPER", "#ae6860", "#646970", "#e2d4c8", "chevron"]],
	"mining_truck":[["Deep Pit", "DEEP PIT", "#d1ad48", "#42617e", "#e8d6a5", "hazard"], ["Blue Ore", "BLUE ORE", "#4c759d", "#aebdc1", "#e4e9e0", "block"]],
	"ultra_mining_truck":[["Titan Fleet", "TITAN", "#507fa7", "#c3a251", "#e8dfc7", "double"], ["Platinum Shift", "PLATINUM", "#aab9bd", "#807b9d", "#e7e9e3", "pinstripe"]],
}
static var _texture:Texture2D
static func id_for(tire_id:Variant)->String:
	if tire_id is int:
		return IDS[tire_id] if tire_id>=0 and tire_id<IDS.size() else ""
	return str(tire_id) if str(tire_id) in IDS else ""
static func design_count()->int:return 3
static func presets(tire_id:Variant)->Array[Dictionary]:
	var id:=id_for(tire_id)
	if id.is_empty():return []
	var result:Array[Dictionary]=[]
	for i in 3:result.append(preset(id,i))
	return result
static func preset(tire_id:Variant,design_id:int)->Dictionary:
	var id:=id_for(tire_id)
	if id.is_empty() or design_id<0 or design_id>2:return {}
	if design_id==0:
		return {"id":0,"state":"stock","name":"Stock","accent":Color("#777e82"),"primary":Color("#777e82"),"secondary":Color("#575c5e"),"ink":Color("#8c9295"),"motif":"plain","description":"Neutral charcoal rubber; original photographed material and geometry."}
	var row:Array=DESIGNS[id][design_id-1]
	var primary:=Color(str(row[2]));var secondary:=Color(str(row[3]));var ink:=Color(str(row[4]))
	return {"id":design_id,"state":"custom" if design_id==1 else "elite","name":str(row[0]),"lettering":str(row[1]),"accent":primary,"primary":primary,"secondary":secondary,"ink":ink,"motif":str(row[5]),"description":"Original %s sidewall print and narrow rim-adjacent color accents. Cosmetic only."%str(row[5])}
static func texture()->Texture2D:
	if _texture==null:
		if ResourceLoader.exists(ATLAS_PATH):_texture=load(ATLAS_PATH) as Texture2D
		# Raw-source fallback for headless resource fixture before import;
		# production export uses the normal imported Texture2D.
		if _texture==null and FileAccess.file_exists(ATLAS_PATH):
			var im:=Image.new()
			if im.load_png_from_buffer(FileAccess.get_file_as_bytes(ATLAS_PATH))==OK:
				im.generate_mipmaps();_texture=ImageTexture.create_from_image(im)
	return _texture
static func linear_color(c:Color)->Vector3:
	var x:=c.srgb_to_linear()
	return Vector3(x.r,x.g,x.b)
static func apply_material(material:ShaderMaterial,tire_id:Variant,design_id:int)->bool:
	var id:=id_for(tire_id);var p:=preset(id,design_id)
	if material==null or material.shader==null or p.is_empty() or material.shader.resource_path!="res://shaders/career_tire_preview.gdshader":return false
	var index:=IDS.find(id)
	material.set_shader_parameter("livery_neutral",true)
	material.set_shader_parameter("livery_index",-1 if design_id==0 else index*2+design_id-1)
	material.set_shader_parameter("livery_primary",linear_color(p.primary))
	material.set_shader_parameter("livery_secondary",linear_color(p.secondary))
	material.set_shader_parameter("livery_ink",linear_color(p.ink))
	if design_id>0:
		var tex:=texture()
		if tex==null:
			material.set_shader_parameter("livery_index",-1);return false
		material.set_shader_parameter("livery_masks",tex)
	return true
static func apply(visual_root:Node3D,tire_id:Variant,design_id:int,_radius:float=0.,_width:float=0.)->Node3D:
	# The actual existing shader is on the physical visual mesh. No child
	# overlay is needed, and the painted accents deform with tire contact.
	if visual_root==null:return null
	if visual_root is MeshInstance3D and visual_root.material_override is ShaderMaterial:
		if apply_material(visual_root.material_override,tire_id,design_id):return visual_root
	for node:MeshInstance3D in visual_root.find_children("*","MeshInstance3D",true,false):
		if node.material_override is ShaderMaterial and apply_material(node.material_override,tire_id,design_id):return node
	return null
static func thumbnail_path(tire_id:Variant,design_id:int)->String:
	var id:=id_for(tire_id)
	if id.is_empty() or design_id<0 or design_id>2:return ""
	var reviewed:=CareerIndividualTireSource.thumbnail_path(id,design_id)
	if not reviewed.is_empty():return reviewed
	var p:="res://assets/career_tires/garage/%s.png"%id if design_id==0 else "res://assets/career_tires/garage/livery/%s-%d.png"%[id,design_id]
	# No fabricated premade bitmap; callers render actual mesh or show a
	# stock image with explicit accent swatch until native proof is baked.
	return p if ResourceLoader.exists(p) else ""

