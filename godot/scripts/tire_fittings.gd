class_name TireFittings
extends RefCounted
## Original game-only mechanical fitting catalog. Separate from cosmetic
## livery and existing arcade ability "ice_studs". No save or score writes.
const Progress=preload("res://scripts/career_progress.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const IDS=["stock","snow_chains","ice_studs","reinforced_tread","traction_lugs"]
# Game design knobs, not manufacturer specifications. Modest mass and
# friction and restitution trade-offs; no launch power or hit award multiplier.
const CATALOG={
	"stock":{"label":"Stock","desc":"Factory tread • neutral","mass_fraction":0.0,"bounce_multiplier":1.0,"grip":{}},
	"snow_chains":{"label":"Alpine Chain Set","desc":"Snow and ice grip • extra rolling weight, reduced bounce","mass_fraction":0.09,"bounce_multiplier":0.84,"grip":{"ICE":1.45,"POWDER":1.26,"GRASS":0.90,"DIRT":0.92,"BASALT":0.85}},
	"ice_studs":{"label":"Glacier Studs","desc":"Blunt metallic traction pins • less grip on dry rock","mass_fraction":0.035,"bounce_multiplier":0.94,"grip":{"ICE":1.48,"POWDER":1.12,"GRASS":0.97,"DIRT":0.94,"BASALT":0.84}},
	"reinforced_tread":{"label":"Forge Reinforcement","desc":"Massive shoulder blocks • greater inertia, reduced rebound","mass_fraction":0.14,"bounce_multiplier":0.88,"grip":{"ICE":0.88,"POWDER":0.94,"GRASS":1.05,"DIRT":1.09,"BASALT":1.15}},
	"traction_lugs":{"label":"Moorland Cleats","desc":"Wide rubber traction blocks • better soft ground, less ice grip","mass_fraction":0.065,"bounce_multiplier":0.92,"grip":{"ICE":0.79,"POWDER":1.10,"GRASS":1.20,"DIRT":1.28,"BASALT":0.93}}
}
# Exact two family-appropriate options per real class, independent of the
# three cosmetic styles. Level is selection slot, not strictly better power.
const LEVELS={
	"child_bike":["stock","traction_lugs","ice_studs"],
	"adult_bike":["stock","traction_lugs","ice_studs"],
	"wheelbarrow":["stock","traction_lugs","reinforced_tread"],
	"motorcycle":["stock","ice_studs","reinforced_tread"],
	"mini_car":["stock","ice_studs","snow_chains"],
	"luxury_car":["stock","ice_studs","snow_chains"],
	"suv":["stock","traction_lugs","snow_chains"],
	"forklift":["stock","reinforced_tread","traction_lugs"],
	"skid_steer":["stock","traction_lugs","reinforced_tread"],
	"heavy_truck":["stock","reinforced_tread","snow_chains"],
	"tractor":["stock","traction_lugs","snow_chains"],
	"monster_truck":["stock","reinforced_tread","snow_chains"],
	"quarry_loader":["stock","traction_lugs","reinforced_tread"],
	"mining_truck":["stock","snow_chains","reinforced_tread"],
	"ultra_mining_truck":["stock","snow_chains","reinforced_tread"]
}

static func lookup(id:String)->Dictionary:
	return CATALOG.get(id,{}).duplicate(true)

static func id_for_level(tire_id:String,level:int)->String:
	var choices:Array=LEVELS.get(tire_id,[])
	return str(choices[level]) if level>=0 and level<choices.size() else ""

static func level_for_id(tire_id:String,id:String)->int:
	return LEVELS.get(tire_id,[]).find(id)

static func level_catalog(tire_id:String)->Array[Dictionary]:
	var options:Array[Dictionary]=[]
	for level in range(3):
		var id:=id_for_level(tire_id,level)
		if id.is_empty():return []
		var row:=lookup(id)
		row["level"]=level;row["fitting_id"]=id;row["tire_id"]=tire_id
		options.append(row)
	return options

static func compatible(id:String,tire_id:String)->bool:
	return level_for_id(tire_id,id)>=0 and CATALOG.has(id)

# The real authenticated progression object must be passed. Explore often
# owns an ephemeral empty profile; never substitute that for earned mastery.
# A normal scored mastery replay is intentionally blocked until caller
# provides an explicit no-record variant (or future separate record lane).
static func allowed(id:String,tire_id:String,progress:CareerProgress,mode:int,recordless:bool,developer_recordless:bool=false)->bool:
	if not compatible(id,tire_id):return false
	if id=="stock":return true
	# Trusted runtime alone supplies this explicit read-only DEV context.
	if developer_recordless and recordless and mode in [Progress.Mode.PRACTICE,Progress.Mode.EXPLORE]:return true
	if progress==null or not progress.mastery_unlocked() or not progress.can_select_tire(tire_id):return false
	return recordless and mode in [Progress.Mode.MASTERY,Progress.Mode.PRACTICE,Progress.Mode.EXPLORE]

static func resolve(id:String,tire_id:String,progress:CareerProgress,mode:int,recordless:bool,developer_recordless:bool=false)->Dictionary:
	# Return inert stock unless every gate succeeds. Never mutate progress.
	var selected:=id if allowed(id,tire_id,progress,mode,recordless,developer_recordless) else "stock"
	return {"fitting_id":selected,"tire_id":tire_id,"requested_id":id,"recordless":recordless,"allowed":selected==id}

# Runtime revalidates the token at actual launch; do not trust UI-supplied
# quantities. Stock returns exact legacy mass/inertia/friction.
static func adjusted_spec(stock:Dictionary,id:String,progress:CareerProgress,mode:int,recordless:bool,developer_recordless:bool=false)->Dictionary:
	var result:=stock.duplicate(true)
	var tire_id:=str(stock.get("id",""))
	if not allowed(id,tire_id,progress,mode,recordless,developer_recordless) or id=="stock":return result
	result.mass=float(stock.mass)*(1.0+float(CATALOG[id].mass_fraction))
	if stock.has("bounce"):result.bounce=float(stock.bounce)*float(CATALOG[id].bounce_multiplier)
	return result

static func ring_inertia(stock:Dictionary,stock_inertia:Vector3,id:String,progress:CareerProgress,mode:int,recordless:bool,developer_recordless:bool=false)->Vector3:
	if not allowed(id,str(stock.get("id","")),progress,mode,recordless,developer_recordless) or id=="stock":return stock_inertia
	# Add distributed exterior ring mass, not a fictional launch force.
	var extra:=float(stock.mass)*float(CATALOG[id].mass_fraction)
	var axial:=extra*pow(float(stock.radius),2.0)
	var diametric:=0.5*axial+extra*pow(float(stock.width),2.0)/12.0
	return stock_inertia+Vector3(diametric,diametric,axial)

static func grip_multiplier(id:String,tire_id:String,surface:String,progress:CareerProgress,mode:int,recordless:bool,developer_recordless:bool=false)->float:
	if not allowed(id,tire_id,progress,mode,recordless,developer_recordless) or id=="stock":return 1.0
	# Water/lava untouched; no environmental immunity or hazard bypass.
	return float(CATALOG[id].grip.get(surface,1.0))

static func yield_energy_multiplier(id:String,tire_id:String,material:String,tread_contact:bool,progress:CareerProgress,mode:int,recordless:bool,developer_recordless:bool=false)->float:
	# Bounded game-only proxy for smaller, harder tread contact patch.
	# Caller must classify brittle wood/thin sheet explicitly and use measured
	# solver energy. No generic target damage, force or score multiplier.
	if not tread_contact or not allowed(id,tire_id,progress,mode,recordless,developer_recordless):return 1.0
	if id=="ice_studs" and material in ["brittle_wood","thin_sheet_metal"]:return .90
	return 1.0

static func _material(color:Color,metallic:float,roughness:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color;m.metallic=metallic;m.roughness=roughness
	return m

static func _instances(root:Node3D,name:String,mesh:Mesh,poses:Array[Transform3D],mat:Material,showroom_bounds:=false)->void:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=poses.size()
	for i in poses.size():mm.set_instance_transform(i,poses[i])
	var visual:=MultiMeshInstance3D.new()
	visual.name=name;visual.multimesh=mm;visual.material_override=mat
	# Optional showroom camera metadata only. The exact CPU poses already
	# supplied to MultiMesh provide a conservative bound before any renderer
	# redraw/readback. No fitting geometry, transform, surface or physics
	# behavior changes. Ordinary gameplay/default showroom skip this work.
	if showroom_bounds and not poses.is_empty():
		var box:=mesh.get_aabb()
		var bounds:=AABB(poses[0]*box.get_endpoint(0),Vector3.ZERO)
		for pose in poses:
			for corner in 8:bounds=bounds.expand(pose*box.get_endpoint(corner))
		visual.set_meta("garage_visual_bounds",bounds)
	root.add_child(visual)

static func _section_radius(spec:Dictionary,z:float,outer:Array)->float:
	var offset:=absf(z)
	for j in range(1,outer.size()):
		var a:Vector2=outer[j-1];var b:Vector2=outer[j]
		if offset<=b.y and b.y>a.y+0.000001:
			var r:=lerpf(a.x,b.x,inverse_lerp(a.y,b.y,offset))
			# Actual flat giant crown uses Vector2 (float32). A 1.365m
			# nominal value can round 9.5nm outward. Only the opt-in visual
			# fitting radius is clamped to its exact existing physical bounds.
			return clampf(r,float(spec.bead_radius),float(spec.radius)) if CareerGiantTireSource.active(str(spec.id)) else r
	return float(spec.radius)-0.25*(float(spec.radius)-float(spec.bead_radius))

static func _pose(angle:float,z:float,r:float,scale:Vector3,twist:=0.0,lean:=0.0)->Transform3D:
	var n:=Vector3(cos(angle),sin(angle),0)
	var a:=Vector3(-sin(angle),cos(angle),0)
	# Geometry uses the same local Z axle as CareerTireArt.
	var basis:=Basis(a,n,a.cross(n)).rotated(a,lean).rotated(n,twist).scaled_local(scale)
	return Transform3D(basis,n*r+Vector3(0,0,z))

# Pure preview geometry; locked items may be inspected in garage. No collider,
# force, damage, gameplay state or actual equipment permission is implied.
# This is stylized high-quality game art, NOT physical installation guidance.
static func build_visual(id:String,tire_id:String,showroom_bounds:=false)->Node3D:
	var root:=Node3D.new();root.name="MechanicalFitting"
	if id=="stock" or not compatible(id,tire_id):return root
	var spec:=Art.lookup(tire_id)
	if spec.is_empty():return root
	var radius:=float(spec.radius)
	var width:=float(spec.width)
	var outer:Array=Art.profile(spec).positive_outer
	var rank:=Progress.TIRE_IDS.find(tire_id)
	var transforms:Array[Transform3D]=[]
	var metal:=_material(Color("#858d8e"),.88,.34)
	var polished:=_material(Color("#9da6aa"),.90,.28)
	var bands:=_material(Color("#292d2e"),.08,.72)
	if id=="snow_chains":
		# Visible alternating rounded chain links across the crown and two
		# circumferential keeper rows, following the actual tyre cross-section.
		var link:=TorusMesh.new();link.inner_radius=.52;link.outer_radius=1.0;link.rings=12;link.ring_segments=8
		var size:=minf(width*.085,radius*.037)
		var rows:=20+2*(rank%5)
		for j in rows:
			var theta:=TAU*float(j)/float(rows)
			for k in 6:
				var z:=lerpf(-width*.33,width*.33,float(k)/5.)
				var r:=_section_radius(spec,z,outer)+size*.50
				transforms.append(_pose(theta,z,r,Vector3(size*.80,size,size*1.35),0.0,.90 if k%2 else 0.0))
		for sign_value in [-1.0,1.0]:
			var z:float=sign_value*width*.34
			var keeper_count:=clampi(ceili(TAU*radius/(size*2.0)),64,192)
			for j in keeper_count:
				var theta:=TAU*float(j)/float(keeper_count)
				transforms.append(_pose(theta,z,_section_radius(spec,z,outer)+size*.45,Vector3(size*1.18,size*.65,size*.75),0.0,.95 if j%2 else 0.0))
		_instances(root,"RoundedChainLinks",link,transforms,metal,showroom_bounds)
	elif id=="ice_studs":
		# Blunt round traction caps; no pointed projectile/weapon geometry.
		var cap:=CylinderMesh.new();cap.top_radius=.68;cap.bottom_radius=1.;cap.height=1.;cap.radial_segments=10;cap.rings=1
		var size:=minf(width*.038,radius*.018)
		var rows:=2 if spec.family in ["bike","motorcycle"] else 3
		var count:=40+4*(rank%5)
		for row in rows:
			var z:=lerpf(-width*.22,width*.22,float(row)/float(rows-1))
			for j in count:
				var theta:=TAU*(float(j)+float(row)*.33)/float(count)
				transforms.append(_pose(theta,z,_section_radius(spec,z,outer)+size*.25,Vector3(size,size*.85,size)))
		_instances(root,"BluntMetalStuds",cap,transforms,polished,showroom_bounds)
	else:
		var block:=BoxMesh.new();block.size=Vector3.ONE
		var count:=(32 if id=="reinforced_tread" else 20)+4*(rank%4)
		var height:=minf(width*.065,radius*.022)
		for side in [-1.0,1.0]:
			var z:float=side*width*.23
			for j in count:
				var theta:=TAU*(float(j)+(0.5 if side>0.0 else 0.0))/float(count)
				var sc:=Vector3(radius*.074,height,width*.27) if id=="reinforced_tread" else Vector3(radius*.10,height,width*.38)
				transforms.append(_pose(theta,z,_section_radius(spec,z,outer)+height*.16,sc,side*(.20 if id=="reinforced_tread" else .45)))
		_instances(root,"ReinforcedShoulderBlocks" if id=="reinforced_tread" else "RubberTractionCleats",block,transforms,bands,showroom_bounds)
	return root
