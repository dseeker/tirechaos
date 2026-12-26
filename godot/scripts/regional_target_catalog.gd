class_name RegionalTargetCatalog
extends RefCounted
## Region-authored equipment and natural-object silhouettes with actual
## component meshes, matched convex hulls and finite masses. Uses existing
## licensed PBR maps. Original geometry recipes, not downloaded scans.
const Whimsy=preload("res://scripts/whimsical_target_recipes.gd")
const REGIONS:Array[Array]=[
	["milk_churn","straw_roll","livestock_trough","wheelbarrow","farm_gate","orchard_ladder","feed_sacks","milking_stool","watering_can","beehive_box","produce_basket","farm_boot_pull","garden_hose_reel","pitchfork_rack","apple_press","hen_feeder","fence_spool"],
	["log_bundle","picnic_table","waymarker","camping_chair","birdhouse_post","wagon_wheel","rucksack","woodland_stile","park_bench","trail_bin","fishing_bucket","canoe_paddles","woodcut_sawbuck","birdwatch_scope","trail_footbridge","camp_lantern","folding_camp_table"],
	["climbing_rope","rescue_sled","alpine_sawhorse","limestone_sample_rack","rockfall_barrier","wheel_chocks","mountain_bivouac","cable_reel","climbing_crashpad","avalanche_probe_stand","rock_hammer_case","climber_helmet","portable_steps","mountain_packframe","rock_sampling_sieve","stone_cairn","alpine_stove_case"],
	["survey_tripod","field_generator","valve_stand","sample_canisters","vent_cage","warning_cones","road_barricade","equipment_trolley","ash_sampling_bucket","lava_monitor_case","duct_elbow","portable_fan","fire_watch_cabinet","radiator_stack","survey_battery_cart","folding_sign","hose_manifold"],
	["ski_rack","snowboard_stand","lift_seat","snow_shovel_rack","snow_fence","ski_boots","lodge_chair","trail_poles","snowshoe_pair","ski_goggles_case","wood_toboggan","lodge_wood_box","snow_groomer_track","ski_tuning_bench","resort_map_board","snow_cannon_shell","ski_lift_sheave"],
	["expedition_duffel","oxygen_rack","camp_cookware","field_stretcher","survey_antenna","ice_axe_bundle","insulated_flasks","summit_marker","expedition_flag_tripod","insulated_food_cache","mountaineer_crampons","satellite_dish","portable_solar_panel","ice_core_carrier","glacier_route_ladder","camp_windbreak","snow_anchor"]
]
const LABELS:Dictionary={
	"milk_churn":"MILK CHURN","straw_roll":"ROLLED STRAW BALE","livestock_trough":"LIVESTOCK TROUGH","wheelbarrow":"FARM WHEELBARROW","farm_gate":"FIELD GATE","orchard_ladder":"ORCHARD LADDER","feed_sacks":"FEED SACKS","milking_stool":"MILKING STOOL",
	"log_bundle":"FALLEN LOG BUNDLE","picnic_table":"PICNIC TABLE","waymarker":"WOODLAND WAYMARKER","camping_chair":"CAMPING CHAIR","birdhouse_post":"EMPTY BIRDHOUSE","wagon_wheel":"WAGON WHEEL","rucksack":"HIKER RUCKSACK","woodland_stile":"WOODLAND STILE",
	"climbing_rope":"CLIMBING ROPE COIL","rescue_sled":"ALPINE RESCUE SLED","alpine_sawhorse":"ALPINE SAWHORSE","limestone_sample_rack":"LIMESTONE SAMPLE RACK","rockfall_barrier":"ROCKFALL BARRIER","wheel_chocks":"STONE WHEEL CHOCKS","mountain_bivouac":"MOUNTAIN BIVOUAC","cable_reel":"CABLE REEL",
	"survey_tripod":"SURVEY TRIPOD","field_generator":"FIELD GENERATOR","valve_stand":"INERT VALVE STAND","sample_canisters":"SAMPLE CANISTER RACK","vent_cage":"VENT CAGE","warning_cones":"WARNING CONES","road_barricade":"ROAD BARRICADE","equipment_trolley":"EQUIPMENT TROLLEY",
	"ski_rack":"SKI RACK","snowboard_stand":"SNOWBOARD STAND","lift_seat":"SKI LIFT SEAT","snow_shovel_rack":"SNOW SHOVELS","snow_fence":"SNOW FENCE PANEL","ski_boots":"SKI BOOT PAIR","lodge_chair":"LODGE CHAIR","trail_poles":"TRAIL POLE BUNDLE",
	"expedition_duffel":"EXPEDITION DUFFEL","oxygen_rack":"INERT CYLINDER RACK","camp_cookware":"COLD CAMP COOKWARE","field_stretcher":"FIELD STRETCHER","survey_antenna":"SURVEY ANTENNA","ice_axe_bundle":"CLIMBING TOOL BUNDLE","insulated_flasks":"INSULATED FLASK SET","summit_marker":"EXPEDITION MARKER",
	"watering_can":"GARDEN WATERING CAN","beehive_box":"EMPTY BEEHIVE","produce_basket":"WICKER PRODUCE BASKET","farm_boot_pull":"BOOT SCRAPER FRAME","garden_hose_reel":"GARDEN HOSE REEL","pitchfork_rack":"FARM TOOL RACK","apple_press":"FARM FRUIT PRESS","hen_feeder":"EMPTY POULTRY FEEDER","fence_spool":"FENCE WIRE SPOOL",
	"park_bench":"WOODLAND PARK BENCH","trail_bin":"WOODLAND LITTER BIN","fishing_bucket":"ANGLER BUCKET","canoe_paddles":"CANOE PADDLE PAIR","woodcut_sawbuck":"LOG SAWBUCK","birdwatch_scope":"BIRDWATCHING SCOPE","trail_footbridge":"PORTABLE FOOTBRIDGE","camp_lantern":"CAMPING LANTERN","folding_camp_table":"FOLDING CAMP TABLE",
	"climbing_crashpad":"BOULDERING CRASH PAD","avalanche_probe_stand":"ALPINE PROBE STAND","rock_hammer_case":"GEOLOGIST TOOL CASE","climber_helmet":"CLIMBING HELMET","portable_steps":"ALPINE ACCESS STEPS","mountain_packframe":"EXPEDITION PACK FRAME","rock_sampling_sieve":"ROCK SAMPLE SIEVE","stone_cairn":"LOOSE STONE CAIRN","alpine_stove_case":"ALPINE STOVE CARRIER",
	"ash_sampling_bucket":"ASH SAMPLE PAIL","lava_monitor_case":"VOLCANIC SENSOR CASE","duct_elbow":"VENTILATION DUCT ELBOW","portable_fan":"INDUSTRIAL AIR FAN","fire_watch_cabinet":"EMPTY SAFETY CABINET","radiator_stack":"COOLING RADIATOR PACK","survey_battery_cart":"INERT BATTERY CART","folding_sign":"FOLDING HAZARD SIGN","hose_manifold":"INERT HOSE MANIFOLD",
	"snowshoe_pair":"SNOWSHOE PAIR","ski_goggles_case":"SKI GOGGLE CASE","wood_toboggan":"WOODEN TOBOGGAN","lodge_wood_box":"LODGE FIREWOOD BOX","snow_groomer_track":"SPARE GROOMER TRACK","ski_tuning_bench":"SKI SERVICE BENCH","resort_map_board":"FREESTANDING PISTE MAP","snow_cannon_shell":"INERT SNOW CANNON SHELL","ski_lift_sheave":"SPARE LIFT SHEAVE",
	"expedition_flag_tripod":"EXPEDITION ROUTE FLAG","insulated_food_cache":"INSULATED FOOD CACHE","mountaineer_crampons":"CRAMPON PAIR","satellite_dish":"EXPEDITION SATELLITE DISH","portable_solar_panel":"EXPEDITION SOLAR PANEL","ice_core_carrier":"ICE CORE CARRIER","glacier_route_ladder":"GLACIER CROSSING LADDER","camp_windbreak":"EXPEDITION WINDBREAK","snow_anchor":"GLACIER SNOW ANCHOR"
}
# Estimated real-world assembled mass for hollow or solid game props.
# Geometry volumes alone overestimate folded sheet, tubular and fabric items.
const ASSEMBLED_KG:Dictionary={
	"milk_churn":18.0,"straw_roll":92.0,"livestock_trough":66.0,"wheelbarrow":24.0,"farm_gate":40.0,"orchard_ladder":14.0,"feed_sacks":48.0,"milking_stool":9.0,
	"log_bundle":200.0,"picnic_table":84.0,"waymarker":17.0,"camping_chair":6.0,"birdhouse_post":18.0,"wagon_wheel":35.0,"rucksack":12.0,"woodland_stile":68.0,
	"climbing_rope":9.0,"rescue_sled":29.0,"alpine_sawhorse":32.0,"limestone_sample_rack":155.0,"rockfall_barrier":230.0,"wheel_chocks":105.0,"mountain_bivouac":34.0,"cable_reel":78.0,
	"survey_tripod":12.0,"field_generator":105.0,"valve_stand":140.0,"sample_canisters":41.0,"vent_cage":86.0,"warning_cones":12.0,"road_barricade":36.0,"equipment_trolley":46.0,
	"ski_rack":46.0,"snowboard_stand":34.0,"lift_seat":75.0,"snow_shovel_rack":15.0,"snow_fence":36.0,"ski_boots":5.0,"lodge_chair":19.0,"trail_poles":7.0,
	"expedition_duffel":22.0,"oxygen_rack":46.0,"camp_cookware":12.0,"field_stretcher":18.0,"survey_antenna":24.0,"ice_axe_bundle":7.0,"insulated_flasks":8.0,"summit_marker":11.0,
	"watering_can":2.5,"beehive_box":17.0,"produce_basket":3.4,"farm_boot_pull":14.0,"garden_hose_reel":9.0,"pitchfork_rack":11.0,"apple_press":52.0,"hen_feeder":5.0,"fence_spool":22.0,
	"park_bench":46.0,"trail_bin":27.0,"fishing_bucket":3.0,"canoe_paddles":4.2,"woodcut_sawbuck":25.0,"birdwatch_scope":7.5,"trail_footbridge":72.0,"camp_lantern":1.4,"folding_camp_table":12.0,
	"climbing_crashpad":8.0,"avalanche_probe_stand":5.0,"rock_hammer_case":13.0,"climber_helmet":0.55,"portable_steps":42.0,"mountain_packframe":8.0,"rock_sampling_sieve":11.0,"stone_cairn":84.0,"alpine_stove_case":9.0,
	"ash_sampling_bucket":8.0,"lava_monitor_case":18.0,"duct_elbow":33.0,"portable_fan":42.0,"fire_watch_cabinet":51.0,"radiator_stack":65.0,"survey_battery_cart":54.0,"folding_sign":7.0,"hose_manifold":38.0,
	"snowshoe_pair":3.2,"ski_goggles_case":1.1,"wood_toboggan":16.0,"lodge_wood_box":49.0,"snow_groomer_track":51.0,"ski_tuning_bench":32.0,"resort_map_board":37.0,"snow_cannon_shell":88.0,"ski_lift_sheave":32.0,
	"expedition_flag_tripod":4.0,"insulated_food_cache":28.0,"mountaineer_crampons":2.2,"satellite_dish":15.0,"portable_solar_panel":17.0,"ice_core_carrier":34.0,"glacier_route_ladder":12.0,"camp_windbreak":7.0,"snow_anchor":3.2
}
static var materials:Dictionary={}
static var geometry:Dictionary={}
const DENSITY:Dictionary={"wood":520.0,"metal":7800.0,"paint":520.0,"rubber":450.0,"cloth":90.0,"straw":110.0,"stone":1800.0,"ice":880.0,"rope":380.0,"orange":380.0,"blue":380.0}
const PALETTE:Dictionary={"piano":"#242a2d","ivory":"#e6dfc9","duck_yellow":"#dbb837","beak":"#d77635","cheese":"#deb667","cheese_gold":"#b77c31","ceramic":"#e4d8c6","ceramic_blue":"#4f7495","phone_red":"#a83f37","glass_blue":"#436477","glass_teal":"#6c9b9e","boot_brown":"#70513b","lamp_glass":"#958b71","snow":"#dce4e5","paint":"#647776","rubber":"#333639","cloth":"#68746b","straw":"#978555","ice":"#b9d1da","rope":"#846d4c","orange":"#b76c38","blue":"#446b7d"}
static func ids(region:int)->Array:
	return REGIONS[clampi(region,0,REGIONS.size()-1)]
static func label(id:String)->String:
	return str(Whimsy.LABELS.get(id,LABELS.get(id,id.to_upper())))

static func material(role:String)->StandardMaterial3D:
	if materials.has(role):return materials[role]
	var m:=StandardMaterial3D.new()
	m.roughness=.91
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match role:
		"wood":
			m.albedo_texture=load("res://assets/terrain/farm_wood_albedo.jpg")
			m.normal_enabled=true
			m.normal_texture=load("res://assets/terrain/farm_wood_normal.jpg")
			m.roughness_texture=load("res://assets/terrain/farm_wood_roughness.jpg")
		"metal":
			m.albedo_texture=load("res://assets/models/barrel_barrel_03_diff_1k.jpg")
			m.normal_enabled=true
			m.normal_texture=load("res://assets/models/barrel_barrel_03_nor_gl_1k.jpg")
			m.roughness_texture=load("res://assets/models/barrel_barrel_03_arm_1k.jpg")
			m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.metallic=.63
			m.metallic_texture=m.roughness_texture
			m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		"stone":
			m.albedo_texture=load("res://assets/terrain/rock_ground_albedo.jpg")
			m.normal_enabled=true
			m.normal_texture=load("res://assets/terrain/rock_ground_normal.jpg")
			m.roughness_texture=load("res://assets/terrain/rock_ground_roughness.jpg")
		"ice":
			m.albedo_texture=load("res://assets/terrain/glacial_ice_albedo.jpg")
			m.normal_enabled=true
			m.normal_texture=load("res://assets/terrain/glacial_ice_normal.jpg")
			m.roughness=.42
		_:
			m.albedo_color=Color(str(PALETTE.get(role,"#69655f")))
			if role in ["ceramic","ceramic_blue","glass_blue","glass_teal","lamp_glass","duck_yellow","beak"]:
				m.roughness=.32 if role in ["ceramic","ceramic_blue","glass_blue","glass_teal","lamp_glass"] else .54
			if role=="straw":
				m.albedo_texture=load("res://assets/terrain/leafy_grass_albedo.jpg")
				m.normal_enabled=true
				m.normal_texture=load("res://assets/terrain/leafy_grass_normal.jpg")
				m.normal_scale=.45
			if role in ["paint","orange","blue"]:
				m.normal_enabled=true
				m.normal_texture=load("res://assets/models/barrel_barrel_03_nor_gl_1k.jpg")
				m.normal_scale=.20
	materials[role]=m
	return m

class Builder:
	var parts:Array[Dictionary]=[]
	func _piece(form:String,p:Vector3,size:Vector3,role:String,basis:=Basis.IDENTITY,fill:=1.0)->void:
		var key:=form+":"+str(size)
		var data:Dictionary=RegionalTargetCatalog.geometry.get(key,{})
		if data.is_empty():
			var mesh:Mesh
			var shape:Shape3D
			var scale:=Vector3.ONE
			var volume:=size.x*size.y*size.z
			match form:
				"box":
					var v:=BoxMesh.new();v.size=size;mesh=v
					var b:=BoxShape3D.new();b.size=size;shape=b
				"cylinder","cone":
					var v:=CylinderMesh.new()
					v.bottom_radius=size.x*.5
					v.top_radius=size.x*.5 if form=="cylinder" else size.x*.11
					v.height=size.y;v.radial_segments=18;v.rings=2;mesh=v
					scale.z=size.z/size.x
					volume*=PI*.25 if form=="cylinder" else .42
				"round":
					var v:=SphereMesh.new();v.radius=size.x*.5;v.height=size.y;v.radial_segments=18;v.rings=8;mesh=v
					scale.z=size.z/size.x;volume*=PI/6
				"wedge":
					var v:=PrismMesh.new();v.size=size;mesh=v;volume*=.50
				_:
					var v:=BoxMesh.new();v.size=size;mesh=v
			if shape==null:
				var raw:=mesh.create_convex_shape(true,true)
				var points:=PackedVector3Array()
				for q in raw.points:points.append(q*scale)
				var hull:=ConvexPolygonShape3D.new();hull.points=points;shape=hull
			data={"mesh":mesh,"shape":shape,"scale":scale,"volume":volume}
			RegionalTargetCatalog.geometry[key]=data
		var m:=maxf(.04,float(data.volume)*float(RegionalTargetCatalog.DENSITY.get(role,500.0))*fill)
		parts.append({"mesh":data.mesh,"shape":data.shape,"scale":data.scale,"transform":Transform3D(basis,p),"material":RegionalTargetCatalog.material(role),"role":role,"mass":m})
	func box(p:Vector3,s:Vector3,role:String,rot:Vector3=Vector3.ZERO,fill:=1.0)->void:_piece("box",p,s,role,Basis.from_euler(rot),fill)
	func cyl(p:Vector3,s:Vector3,role:String,rot:Vector3=Vector3.ZERO,fill:=1.0)->void:_piece("cylinder",p,s,role,Basis.from_euler(rot),fill)
	func cone(p:Vector3,s:Vector3,role:String,rot:Vector3=Vector3.ZERO,fill:=1.0)->void:_piece("cone",p,s,role,Basis.from_euler(rot),fill)
	func round_(p:Vector3,s:Vector3,role:String,rot:Vector3=Vector3.ZERO,fill:=1.0)->void:_piece("round",p,s,role,Basis.from_euler(rot),fill)
	func wedge(p:Vector3,s:Vector3,role:String,rot:Vector3=Vector3.ZERO,fill:=1.0)->void:_piece("wedge",p,s,role,Basis.from_euler(rot),fill)
	func rod(a:Vector3,b:Vector3,r:float,role:String,fill:=1.0)->void:
		var d:=b-a
		if d.length()<.001:return
		var y:=d.normalized()
		var x:=Vector3.FORWARD.cross(y).normalized()
		if x.length_squared()<.2:x=Vector3.RIGHT.cross(y).normalized()
		var z:=x.cross(y)
		_piece("cylinder",(a+b)*.5,Vector3(2*r,d.length(),2*r),role,Basis(x,y,z),fill)
	func rail(a:Vector3,b:Vector3,w:float,role:String)->void:
		var d:=b-a
		if d.length()<.001:return
		var x:=d.normalized()
		var y:=Vector3.UP.slide(x).normalized()
		if y.length_squared()<.2:y=Vector3.BACK.slide(x).normalized()
		_piece("box",(a+b)*.5,Vector3(d.length(),w,w),role,Basis(x,y,x.cross(y)),1.0)
	func wheel(p:Vector3,r:float,w:float,role:String)->void:
		cyl(p,Vector3(r*2,w,r*2),role,Vector3(0,0,PI/2),.42)
		cyl(p,Vector3(r*.62,w*1.14,r*.62),"metal",Vector3(0,0,PI/2),.30)
	func ring(p:Vector3,r:float,thick:float,role:String,n:=8)->void:
		for i in n:
			var a:=TAU*float(i)/n
			var b:=TAU*float(i+1)/n
			rod(p+Vector3(cos(a)*r,sin(a)*r,0),p+Vector3(cos(b)*r,sin(b)*r,0),thick,role)
	func finish()->Array[Dictionary]:
		var bottom:=INF
		for part in parts:
			var hull:=part.shape as ConvexPolygonShape3D
			if hull!=null:
				for p in hull.points:bottom=minf(bottom,(part.transform*p).y)
			else:
				var box:AABB=part.mesh.get_aabb()
				for i in 8:bottom=minf(bottom,(part.transform*box.get_endpoint(i)).y)
		for part in parts:
			var tr:Transform3D=part.transform
			tr.origin.y-=bottom+.48
			part.transform=tr
		return parts

static func build(id:String)->Array[Dictionary]:
	var b:=Builder.new()
	if Whimsy.has(id):Whimsy.author(b,id)
	match id:
		"milk_churn":
			b.cyl(Vector3(0,.35,0),Vector3(.55,.65,.55),"metal",Vector3.ZERO,.10)
			b.cone(Vector3(0,.74,0),Vector3(.55,.16,.55),"metal",Vector3.ZERO,.13)
			b.cyl(Vector3(0,.89,0),Vector3(.32,.23,.32),"metal",Vector3.ZERO,.15)
			b.cyl(Vector3(0,1.02,0),Vector3(.40,.065,.40),"metal")
			for x in [-.27,.27]:b.rod(Vector3(x,.65,-.09),Vector3(x,.90,-.09),.026,"metal")
		"straw_roll":
			b.cyl(Vector3(0,.55,0),Vector3(1.05,.95,1.05),"straw",Vector3(0,0,PI/2))
			for x in [-.31,.31]:b.cyl(Vector3(x,.55,0),Vector3(1.07,.035,1.07),"rope",Vector3(0,0,PI/2),.08)
		"livestock_trough":
			b.box(Vector3(0,.24,0),Vector3(1.43,.08,.56),"wood")
			for z in [-.29,.29]:b.box(Vector3(0,.43,z),Vector3(1.48,.35,.075),"wood",Vector3(z*.35,0,0))
			for x in [-.72,.72]:
				b.box(Vector3(x,.43,0),Vector3(.075,.35,.58),"wood")
				b.box(Vector3(x*.75,.11,0),Vector3(.10,.24,.64),"wood")
		"wheelbarrow":
			b.box(Vector3(0,.52,0),Vector3(.78,.06,.47),"metal",Vector3.ZERO,.4)
			for z in [-.25,.25]:b.box(Vector3(0,.71,z),Vector3(.94,.33,.045),"metal",Vector3(z*.70,0,0),.55)
			b.box(Vector3(.46,.68,0),Vector3(.05,.30,.48),"metal",Vector3(0,0,-.3),.55)
			for z in [-.19,.19]:
				b.rail(Vector3(-.66,.47,z),Vector3(.80,.31,z),.045,"wood")
				b.rod(Vector3(-.38,.47,z),Vector3(-.43,.05,z),.025,"metal")
			b.wheel(Vector3(.51,.21,0),.20,.12,"rubber")
		"farm_gate":
			for x in [-.63,.63]:b.box(Vector3(x,.63,0),Vector3(.11,1.26,.11),"wood")
			for y in [.18,.47,.76,1.05]:b.box(Vector3(0,y,0),Vector3(1.32,.08,.085),"wood")
			b.rail(Vector3(-.58,.16,.05),Vector3(.58,1.11,.05),.085,"wood")
		"orchard_ladder":
			for x in [-.24,.24]:b.rail(Vector3(x,.04,.16),Vector3(x,1.60,-.18),.067,"wood")
			for i in 6:b.box(Vector3(0,.20+i*.24,.12-i*.052),Vector3(.48,.06,.07),"wood")
		"feed_sacks":
			for p in [Vector3(-.24,.28,0),Vector3(.24,.27,0),Vector3(0,.70,.04)]:
				b.round_(p,Vector3(.52,.56,.43),"cloth",Vector3(.12,0,.18))
				b.round_(p+Vector3(.0,.27,0),Vector3(.14,.11,.14),"rope")
		"milking_stool":
			b.cyl(Vector3(0,.55,0),Vector3(.50,.11,.50),"wood")
			for i in 3:
				var a:=TAU*i/3.0
				b.rod(Vector3(cos(a)*.15,.52,sin(a)*.15),Vector3(cos(a)*.25,.03,sin(a)*.25),.049,"wood")
		"log_bundle":
			for p in [Vector3(-.18,.21,-.19),Vector3(.16,.21,.19),Vector3(0,.58,0)]:
				b.cyl(p,Vector3(.34,1.40,.34),"wood",Vector3(0,0,PI/2))
			for x in [-.36,.38]:b.box(Vector3(x,.44,0),Vector3(.047,.69,.76),"rope",Vector3.ZERO,.11)
		"picnic_table":
			for z in [-.18,0,.18]:b.box(Vector3(0,.79,z),Vector3(1.38,.075,.17),"wood")
			for z in [-.49,.49]:b.box(Vector3(0,.44,z),Vector3(1.25,.08,.25),"wood")
			for x in [-.49,.49]:
				b.rail(Vector3(x,.06,-.55),Vector3(x,.75,.22),.09,"wood")
				b.rail(Vector3(x,.06,.55),Vector3(x,.75,-.22),.09,"wood")
				b.box(Vector3(x,.39,0),Vector3(.12,.09,1.17),"wood")
		"waymarker":
			b.box(Vector3(0,.72,0),Vector3(.11,1.44,.12),"wood")
			b.box(Vector3(.19,1.20,.02),Vector3(.65,.18,.07),"wood")
			b.wedge(Vector3(.54,1.20,.02),Vector3(.21,.17,.07),"paint",Vector3(0,0,-PI/2))
			b.box(Vector3(-.16,.94,.02),Vector3(.56,.15,.07),"blue")
		"camping_chair":
			b.box(Vector3(0,.46,0),Vector3(.51,.06,.47),"cloth",Vector3.ZERO,.75)
			b.box(Vector3(0,.78,.26),Vector3(.51,.64,.06),"cloth",Vector3(-.20,0,0),.75)
			for x in [-.25,.25]:
				b.rod(Vector3(x,.05,.22),Vector3(x,.48,-.22),.025,"metal")
				b.rod(Vector3(x,.05,-.22),Vector3(x,.99,.31),.025,"metal")
				b.rod(Vector3(x,.69,.28),Vector3(x,.69,-.20),.027,"rubber")
		"birdhouse_post":
			b.box(Vector3(0,.58,0),Vector3(.12,1.16,.12),"wood")
			b.box(Vector3(0,1.34,.0),Vector3(.37,.37,.31),"wood")
			b.wedge(Vector3(0,1.61,0),Vector3(.47,.22,.40),"wood")
			b.rod(Vector3(0,1.31,-.17),Vector3(0,1.31,-.27),.027,"wood")
		"wagon_wheel":
			b.ring(Vector3(0,.56,0),.49,.047,"wood",8)
			for i in 4:
				var a:=TAU*float(i)/4.0
				b.rail(Vector3(cos(a)*.09,.56+sin(a)*.09,0),Vector3(cos(a)*.45,.56+sin(a)*.45,0),.067,"wood")
			b.cyl(Vector3(0,.56,0),Vector3(.20,.17,.20),"metal",Vector3(PI/2,0,0),.5)
		"rucksack":
			b.round_(Vector3(0,.46,0),Vector3(.49,.87,.37),"cloth",Vector3.ZERO)
			b.round_(Vector3(0,.28,-.20),Vector3(.36,.34,.22),"blue")
			b.cyl(Vector3(0,.91,.01),Vector3(.18,.50,.18),"rope",Vector3(0,0,PI/2))
			for x in [-.17,.17]:b.box(Vector3(x,.42,.18),Vector3(.06,.68,.045),"rubber")
		"woodland_stile":
			for x in [-.42,.42]:
				b.box(Vector3(x,.60,.21),Vector3(.11,1.20,.13),"wood")
				b.rail(Vector3(x,.05,-.53),Vector3(x,.91,.22),.12,"wood")
			for i in 3:b.box(Vector3(0,.18+i*.26,-.37+i*.21),Vector3(.88,.09,.26),"wood")
			b.box(Vector3(0,1.02,.21),Vector3(.98,.11,.11),"wood")
		"climbing_rope":
			for i in 4:b.cyl(Vector3(0,.10+i*.09,0),Vector3(.58,.095,.58),"rope",Vector3.ZERO,.55)
			b.rod(Vector3(.27,.12,0),Vector3(.52,.05,.25),.035,"rope")
			b.round_(Vector3(.55,.06,.30),Vector3(.13,.12,.19),"metal",Vector3.ZERO,.4)
		"rescue_sled":
			for z in [-.22,.22]:
				b.rail(Vector3(-.70,.10,z),Vector3(.63,.10,z),.075,"metal")
				b.rod(Vector3(.63,.10,z),Vector3(.80,.25,z),.032,"metal")
			b.box(Vector3(0,.25,0),Vector3(1.42,.08,.55),"orange")
			for x in [-.37,.37]:b.box(Vector3(x,.32,0),Vector3(.075,.04,.56),"rubber")
		"alpine_sawhorse":
			b.box(Vector3(0,.86,0),Vector3(1.23,.17,.16),"wood")
			for x in [-.43,.43]:
				for z in [-.37,.37]:b.rail(Vector3(x,.05,z),Vector3(x,.82,0),.10,"wood")
				b.box(Vector3(x,.38,0),Vector3(.10,.08,.51),"wood")
		"limestone_sample_rack":
			for x in [-.42,.42]:b.box(Vector3(x,.51,0),Vector3(.10,1.02,.45),"wood")
			for y in [.19,.61]:
				b.box(Vector3(0,y,0),Vector3(.88,.07,.45),"wood")
				for x in [-.23,.23]:b.wedge(Vector3(x,y+.17,0),Vector3(.34,.28,.33),"stone",Vector3(0,x,0))
		"rockfall_barrier":
			for x in [-.59,.59]:b.rod(Vector3(x,.04,0),Vector3(x,1.24,0),.05,"metal")
			for y in [.18,.67,1.18]:b.rod(Vector3(-.59,y,0),Vector3(.59,y,0),.035,"metal")
			for x in [-.30,0,.30]:b.rod(Vector3(x,.17,0),Vector3(x,1.17,0),.019,"metal")
			for x in [-.59,.59]:b.box(Vector3(x,.05,0),Vector3(.27,.10,.55),"stone")
		"wheel_chocks":
			for x in [-.29,.29]:
				b.wedge(Vector3(x,.21,0),Vector3(.50,.40,.48),"stone",Vector3(0,PI/2,0))
				b.rod(Vector3(x,.25,.25),Vector3(x,.40,.25),.035,"metal")
		"mountain_bivouac":
			b.wedge(Vector3(0,.59,0),Vector3(1.41,1.16,1.02),"cloth",Vector3.ZERO,.25)
			b.rod(Vector3(-.68,.04,0),Vector3(-.68,1.16,0),.025,"metal")
			b.rod(Vector3(.68,.04,0),Vector3(.68,1.16,0),.025,"metal")
			b.rod(Vector3(-.69,1.12,0),Vector3(.69,1.12,0),.025,"metal")
			b.box(Vector3(-.68,.30,0),Vector3(.024,.55,.44),"blue")
		"cable_reel":
			b.cyl(Vector3(0,.48,0),Vector3(.65,.80,.65),"rope",Vector3(0,0,PI/2),.45)
			for x in [-.41,.41]:
				b.cyl(Vector3(x,.48,0),Vector3(.95,.075,.95),"wood",Vector3(0,0,PI/2))
				b.cyl(Vector3(x*1.11,.48,0),Vector3(.25,.08,.25),"metal",Vector3(0,0,PI/2),.4)
		"survey_tripod":
			for i in 3:
				var a:=TAU*i/3.0
				b.rod(Vector3(cos(a)*.52,.05,sin(a)*.52),Vector3(0,1.20,0),.034,"metal",.35)
			b.cyl(Vector3(0,1.22,0),Vector3(.30,.11,.30),"metal",Vector3.ZERO,.3)
			b.box(Vector3(0,1.39,0),Vector3(.32,.25,.22),"orange")
			b.cyl(Vector3(0,1.40,-.18),Vector3(.16,.14,.16),"metal",Vector3(PI/2,0,0),.3)
		"field_generator":
			b.box(Vector3(0,.39,0),Vector3(.83,.58,.52),"paint")
			for z in [-.28,.28]:
				for y in [.25,.38,.51]:b.box(Vector3(0,y,z),Vector3(.66,.035,.025),"metal",Vector3.ZERO,.3)
			b.rail(Vector3(-.45,.76,0),Vector3(.45,.76,0),.045,"metal")
			for x in [-.35,.35]:b.rod(Vector3(x,.66,0),Vector3(x,.77,0),.025,"metal")
			b.box(Vector3(0,.08,0),Vector3(.86,.12,.56),"rubber")
		"valve_stand":
			b.cyl(Vector3(0,.56,0),Vector3(.22,1.08,.22),"metal",Vector3.ZERO,.18)
			b.cyl(Vector3(0,.18,0),Vector3(.47,.12,.47),"metal")
			b.cyl(Vector3(0,.69,0),Vector3(.38,.48,.38),"metal",Vector3(0,0,PI/2),.3)
			b.ring(Vector3(.32,.73,0),.21,.025,"metal",8)
			b.rod(Vector3(.32,.52,0),Vector3(.32,.94,0),.026,"metal")
		"sample_canisters":
			b.box(Vector3(0,.12,0),Vector3(.80,.17,.48),"metal",Vector3.ZERO,.25)
			for x in [-.25,0,.25]:
				b.cyl(Vector3(x,.43,0),Vector3(.20,.56,.20),"metal",Vector3.ZERO,.13)
				b.cyl(Vector3(x,.72,0),Vector3(.23,.055,.23),"orange")
		"vent_cage":
			b.cyl(Vector3(0,.45,0),Vector3(.46,.78,.46),"metal",Vector3.ZERO,.12)
			b.cone(Vector3(0,.90,0),Vector3(.73,.18,.73),"metal",Vector3(0,0,PI),.12)
			for x in [-.29,.29]:
				for z in [-.29,.29]:b.rod(Vector3(x,.06,z),Vector3(x,.84,z),.025,"metal")
			b.box(Vector3(0,.06,0),Vector3(.72,.12,.72),"metal",Vector3.ZERO,.24)
		"warning_cones":
			for x in [-.31,.31]:
				b.box(Vector3(x,.05,0),Vector3(.51,.10,.51),"rubber")
				b.cone(Vector3(x,.48,0),Vector3(.43,.79,.43),"orange",Vector3.ZERO,.35)
				b.cyl(Vector3(x,.54,0),Vector3(.24,.10,.24),"paint",Vector3.ZERO,.20)
		"road_barricade":
			for x in [-.48,.48]:
				b.rail(Vector3(x,.05,-.30),Vector3(x,1.03,0),.07,"metal")
				b.rail(Vector3(x,.05,.30),Vector3(x,1.03,0),.07,"metal")
			for y in [.50,.87]:
				b.box(Vector3(0,y,0),Vector3(1.25,.16,.065),"orange")
				for x in [-.39,0,.39]:b.box(Vector3(x,y,-.04),Vector3(.13,.13,.015),"paint",Vector3(0,0,-.28))
		"equipment_trolley":
			b.box(Vector3(0,.29,0),Vector3(1.02,.12,.57),"metal",Vector3.ZERO,.24)
			for x in [-.37,.37]:b.wheel(Vector3(x,.15,0),.14,.14,"rubber")
			for z in [-.24,.24]:b.rod(Vector3(-.42,.35,z),Vector3(-.61,.94,z),.034,"metal",.45)
			b.rod(Vector3(-.61,.94,-.24),Vector3(-.61,.94,.24),.036,"rubber")
			b.box(Vector3(.10,.53,0),Vector3(.45,.36,.41),"orange")
		"ski_rack":
			for x in [-.43,.43]:b.box(Vector3(x,.58,0),Vector3(.10,1.16,.28),"wood")
			b.box(Vector3(0,.19,0),Vector3(.93,.09,.37),"wood")
			b.box(Vector3(0,.87,0),Vector3(.93,.09,.21),"wood")
			for x in [-.24,-.11,.11,.24]:b.box(Vector3(x,.88,-.08),Vector3(.105,1.64,.045),"blue",Vector3(-.13,0,0))
		"snowboard_stand":
			for x in [-.29,.29]:
				b.box(Vector3(x,.77,0),Vector3(.26,1.49,.045),"paint",Vector3(-.16,0,0))
				for y in [.54,.94]:b.box(Vector3(x,y,-.04),Vector3(.14,.13,.07),"rubber")
			b.box(Vector3(0,.09,.05),Vector3(.81,.18,.41),"wood")
		"lift_seat":
			b.box(Vector3(0,.64,0),Vector3(.94,.11,.44),"blue")
			b.box(Vector3(0,.96,.20),Vector3(.94,.48,.10),"blue")
			for x in [-.47,.47]:
				b.rod(Vector3(x,.62,0),Vector3(x,1.44,.16),.035,"metal")
				b.rod(Vector3(x,.62,-.25),Vector3(x,.83,-.25),.033,"metal")
			b.rod(Vector3(-.47,1.44,.16),Vector3(.47,1.44,.16),.035,"metal")
		"snow_shovel_rack":
			b.box(Vector3(0,.08,0),Vector3(.84,.16,.42),"wood")
			for x in [-.26,0,.26]:
				b.box(Vector3(x,.31,.06),Vector3(.28,.42,.065),"blue",Vector3(-.18,0,0))
				b.rod(Vector3(x,.48,.04),Vector3(x,1.24,-.17),.025,"metal",.4)
				b.rod(Vector3(x-.07,1.24,-.17),Vector3(x+.07,1.24,-.17),.025,"rubber")
		"snow_fence":
			for x in [-.55,.55]:b.rail(Vector3(x,.06,.12),Vector3(x,1.22,-.12),.10,"wood")
			for y in [.26,.54,.88,1.15]:b.box(Vector3(0,y,.10-y*.20),Vector3(1.25,.12,.08),"wood")
		"ski_boots":
			for x in [-.19,.19]:
				b.round_(Vector3(x,.16,-.08),Vector3(.34,.26,.56),"rubber")
				b.round_(Vector3(x,.43,.08),Vector3(.32,.58,.34),"blue")
				b.box(Vector3(x,.06,-.08),Vector3(.34,.09,.58),"rubber")
				for y in [.29,.50]:b.box(Vector3(x,y,-.12),Vector3(.29,.05,.04),"metal")
		"lodge_chair":
			b.box(Vector3(0,.51,0),Vector3(.52,.10,.51),"wood")
			for x in [-.21,.21]:
				for z in [-.21,.21]:b.rail(Vector3(x,.04,z),Vector3(x,.51,z),.075,"wood")
				b.rail(Vector3(x,.51,.22),Vector3(x,1.03,.28),.075,"wood")
			for y in [.73,.94]:b.box(Vector3(0,y,.25),Vector3(.51,.14,.07),"wood")
		"trail_poles":
			b.box(Vector3(0,.10,0),Vector3(.52,.18,.40),"wood")
			for i in 5:
				var x:float=(float(i)-2)*.092
				b.rod(Vector3(x,.14,0),Vector3(x+.12,1.26-.06*i,.07),.022,"metal",.35)
				b.rod(Vector3(x+.12,1.12-.06*i,.07),Vector3(x+.12,1.30-.06*i,.07),.036,"orange")
		"expedition_duffel":
			b.round_(Vector3(0,.36,0),Vector3(1.05,.63,.58),"orange")
			for x in [-.25,.25]:
				b.box(Vector3(x,.36,0),Vector3(.09,.66,.59),"rubber",Vector3.ZERO,.13)
				b.rod(Vector3(x,.67,-.10),Vector3(x,.78,.12),.035,"rope")
		"oxygen_rack":
			for x in [-.29,.0,.29]:
				b.cyl(Vector3(x,.50,0),Vector3(.25,.94,.25),"metal",Vector3.ZERO,.17)
				b.round_(Vector3(x,1.0,0),Vector3(.18,.15,.18),"paint")
			b.box(Vector3(0,.12,0),Vector3(.90,.16,.44),"metal",Vector3.ZERO,.2)
			b.box(Vector3(0,.70,.13),Vector3(.87,.08,.08),"rubber")
		"camp_cookware":
			b.cyl(Vector3(0,.13,0),Vector3(.57,.24,.57),"metal",Vector3.ZERO,.15)
			b.cyl(Vector3(0,.35,0),Vector3(.48,.24,.48),"metal",Vector3.ZERO,.12)
			b.cyl(Vector3(0,.50,0),Vector3(.50,.06,.50),"metal")
			b.round_(Vector3(0,.58,0),Vector3(.12,.13,.12),"rubber")
			b.rod(Vector3(.22,.40,0),Vector3(.47,.49,0),.028,"metal",.45)
		"field_stretcher":
			for z in [-.23,.23]:b.rod(Vector3(-.88,.21,z),Vector3(.88,.21,z),.042,"metal",.45)
			b.box(Vector3(0,.25,0),Vector3(1.32,.06,.54),"orange")
			for x in [-.55,.55]:b.box(Vector3(x,.12,0),Vector3(.06,.22,.51),"metal",Vector3.ZERO,.2)
			b.round_(Vector3(.46,.33,0),Vector3(.26,.17,.36),"cloth")
		"survey_antenna":
			b.box(Vector3(0,.08,0),Vector3(.67,.14,.58),"metal",Vector3.ZERO,.2)
			b.rod(Vector3(0,.12,0),Vector3(0,1.65,0),.035,"metal",.4)
			for y in [1.13,1.44]:b.rod(Vector3(-.47,y,0),Vector3(.47,y,0),.019,"metal")
			b.rod(Vector3(0,1.24,-.35),Vector3(0,1.24,.35),.019,"metal")
			b.box(Vector3(0,.47,.10),Vector3(.26,.49,.18),"orange")
		"ice_axe_bundle":
			b.box(Vector3(0,.08,0),Vector3(.58,.14,.48),"cloth")
			for i in 3:
				var x:float=(float(i)-1)*.16
				b.rod(Vector3(x,.13,.04),Vector3(x+.12,.96,-.11),.027,"metal",.45)
				b.rail(Vector3(x-.12,.94,-.11),Vector3(x+.24,.94,-.11),.045,"metal")
				b.rod(Vector3(x-.12,.94,-.11),Vector3(x-.16,.86,-.11),.020,"metal")
		"insulated_flasks":
			for x in [-.25,.25]:
				b.cyl(Vector3(x,.39,0),Vector3(.39,.70,.39),"blue",Vector3.ZERO,.22)
				b.cyl(Vector3(x,.79,0),Vector3(.31,.14,.31),"metal",Vector3.ZERO,.3)
			b.box(Vector3(0,.07,0),Vector3(1.0,.13,.45),"cloth")
		"summit_marker":
			for i in 3:
				var a:=TAU*float(i)/3.0
				b.rod(Vector3(cos(a)*.40,.04,sin(a)*.40),Vector3(0,.67,0),.035,"metal",.6)
			b.rod(Vector3(0,.64,0),Vector3(0,1.74,0),.027,"metal",.5)
			b.box(Vector3(.37,1.51,0),Vector3(.73,.43,.035),"orange",Vector3.ZERO,.35)
		"watering_can":
			b.cyl(Vector3(0,.29,0),Vector3(.42,.44,.28),"metal")
			b.round_(Vector3(0,.54,0),Vector3(.14,.14,.12),"metal")
			b.rod(Vector3(.17,.30,0),Vector3(.55,.62,0),.045,"metal")
			b.cyl(Vector3(.56,.64,0),Vector3(.15,.07,.15),"metal")
			b.ring(Vector3(-.22,.39,0),.16,.023,"metal")
		"beehive_box":
			b.box(Vector3(0,.17,0),Vector3(.61,.32,.55),"wood")
			b.box(Vector3(0,.51,0),Vector3(.59,.34,.54),"wood")
			b.box(Vector3(0,.71,0),Vector3(.68,.09,.63),"metal")
			b.box(Vector3(0,.24,-.29),Vector3(.31,.055,.04),"wood")
			b.box(Vector3(0,.06,0),Vector3(.67,.1,.61),"wood")
		"produce_basket":
			b.cyl(Vector3(0,.23,0),Vector3(.58,.4,.42),"rope")
			b.cyl(Vector3(0,.46,0),Vector3(.64,.07,.44),"wood")
			b.rod(Vector3(-.28,.44,0),Vector3(-.23,.74,0),.025,"rope")
			b.rod(Vector3(-.23,.74,0),Vector3(.23,.74,0),.025,"rope")
			b.rod(Vector3(.23,.74,0),Vector3(.28,.44,0),.025,"rope")
		"farm_boot_pull":
			b.box(Vector3(0,.06,0),Vector3(.63,.12,.45),"wood")
			b.box(Vector3(-.25,.25,0),Vector3(.09,.39,.45),"wood")
			b.box(Vector3(.25,.25,0),Vector3(.09,.39,.45),"wood")
			b.box(Vector3(0,.14,0),Vector3(.55,.13,.09),"metal")
			b.box(Vector3(0,.32,0),Vector3(.55,.06,.10),"metal")
		"garden_hose_reel":
			b.cyl(Vector3(0,.39,0),Vector3(.48,.29,.48),"rubber",Vector3(0,0,1.5708))
			b.cyl(Vector3(-.16,.39,0),Vector3(.59,.04,.59),"blue",Vector3(0,0,1.5708))
			b.cyl(Vector3(.16,.39,0),Vector3(.59,.04,.59),"blue",Vector3(0,0,1.5708))
			b.rod(Vector3(-.27,.05,-.28),Vector3(-.27,.72,0),.025,"metal")
			b.rod(Vector3(.27,.05,.28),Vector3(.27,.72,0),.025,"metal")
			b.rod(Vector3(-.27,.72,0),Vector3(.27,.72,0),.025,"metal")
		"pitchfork_rack":
			b.box(Vector3(0,.07,0),Vector3(.7,.13,.37),"wood")
			b.rod(Vector3(-.22,.12,0),Vector3(-.12,1.24,0),.035,"wood")
			b.rod(Vector3(.19,.12,0),Vector3(.20,1.16,0),.035,"wood")
			b.box(Vector3(-.12,1.23,0),Vector3(.31,.08,.08),"metal")
			b.rod(Vector3(-.27,1.23,0),Vector3(-.27,1.49,0),.015,"metal")
			b.rod(Vector3(-.12,1.23,0),Vector3(-.12,1.49,0),.015,"metal")
			b.rod(Vector3(.03,1.23,0),Vector3(.03,1.49,0),.015,"metal")
			b.box(Vector3(.2,1.17,0),Vector3(.24,.29,.05),"metal")
		"apple_press":
			b.box(Vector3(0,.09,0),Vector3(.65,.18,.65),"wood")
			b.cyl(Vector3(0,.4,0),Vector3(.46,.49,.46),"wood")
			b.cyl(Vector3(0,.65,0),Vector3(.50,.05,.50),"metal")
			b.rod(Vector3(-.29,.12,0),Vector3(-.29,1.1,0),.045,"metal")
			b.rod(Vector3(.29,.12,0),Vector3(.29,1.1,0),.045,"metal")
			b.box(Vector3(0,1.06,0),Vector3(.68,.09,.12),"metal")
			b.rod(Vector3(0,.68,0),Vector3(0,1.24,0),.045,"metal")
			b.rod(Vector3(-.22,1.23,0),Vector3(.22,1.23,0),.035,"metal")
		"hen_feeder":
			b.cyl(Vector3(0,.10,0),Vector3(.52,.13,.52),"metal")
			b.cyl(Vector3(0,.34,0),Vector3(.30,.42,.30),"orange")
			b.cone(Vector3(0,.59,0),Vector3(.39,.13,.39),"metal")
			b.rod(Vector3(0,.65,0),Vector3(0,.85,0),.018,"metal")
		"fence_spool":
			b.cyl(Vector3(0,.32,0),Vector3(.44,.45,.44),"metal",Vector3(0,0,1.5708))
			b.cyl(Vector3(-.24,.32,0),Vector3(.62,.06,.62),"wood",Vector3(0,0,1.5708))
			b.cyl(Vector3(.24,.32,0),Vector3(.62,.06,.62),"wood",Vector3(0,0,1.5708))
			b.rod(Vector3(.24,.32,0),Vector3(.45,.42,0),.035,"metal")
		"park_bench":
			b.box(Vector3(0,.43,0),Vector3(1.22,.09,.40),"wood")
			b.box(Vector3(0,.77,.23),Vector3(1.25,.19,.075),"wood")
			b.box(Vector3(0,.98,.25),Vector3(1.25,.16,.075),"wood")
			b.box(Vector3(-.46,.22,0),Vector3(.12,.42,.39),"metal")
			b.box(Vector3(.46,.22,0),Vector3(.12,.42,.39),"metal")
			b.rod(Vector3(-.46,.44,.19),Vector3(-.46,1.06,.27),.035,"metal")
			b.rod(Vector3(.46,.44,.19),Vector3(.46,1.06,.27),.035,"metal")
		"trail_bin":
			b.cyl(Vector3(0,.38,0),Vector3(.56,.68,.56),"wood")
			b.cyl(Vector3(0,.08,0),Vector3(.63,.1,.63),"metal")
			b.cyl(Vector3(0,.75,0),Vector3(.63,.08,.63),"metal")
			b.rod(Vector3(-.29,.14,0),Vector3(-.29,.83,0),.03,"metal")
			b.rod(Vector3(.29,.14,0),Vector3(.29,.83,0),.03,"metal")
			b.box(Vector3(0,.89,0),Vector3(.63,.08,.28),"metal")
		"fishing_bucket":
			b.cone(Vector3(0,.23,0),Vector3(.44,.38,.44),"blue",Vector3(3.14159,0,0))
			b.cyl(Vector3(0,.44,0),Vector3(.43,.06,.43),"metal")
			b.rod(Vector3(-.22,.42,0),Vector3(-.16,.64,0),.017,"metal")
			b.rod(Vector3(-.16,.64,0),Vector3(.16,.64,0),.017,"metal")
			b.rod(Vector3(.16,.64,0),Vector3(.22,.42,0),.017,"metal")
		"canoe_paddles":
			b.rod(Vector3(-.16,.13,0),Vector3(-.16,1.15,0),.025,"wood")
			b.rod(Vector3(.16,.13,0),Vector3(.16,1.15,0),.025,"wood")
			b.round_(Vector3(-.16,.21,0),Vector3(.18,.42,.05),"wood")
			b.round_(Vector3(.16,.21,0),Vector3(.18,.42,.05),"wood")
			b.box(Vector3(-.16,1.18,0),Vector3(.13,.06,.05),"wood")
			b.box(Vector3(.16,1.18,0),Vector3(.13,.06,.05),"wood")
		"woodcut_sawbuck":
			b.rod(Vector3(-.42,.05,-.35),Vector3(-.42,.92,.35),.063,"wood")
			b.rod(Vector3(-.42,.05,.35),Vector3(-.42,.92,-.35),.063,"wood")
			b.rod(Vector3(.42,.05,-.35),Vector3(.42,.92,.35),.063,"wood")
			b.rod(Vector3(.42,.05,.35),Vector3(.42,.92,-.35),.063,"wood")
			b.box(Vector3(0,.38,0),Vector3(.88,.13,.13),"wood")
			b.cyl(Vector3(0,.67,0),Vector3(.29,1.1,.29),"wood",Vector3(0,0,1.5708))
		"birdwatch_scope":
			b.rod(Vector3(-.37,.05,-.25),Vector3(0,1.03,0),.026,"metal")
			b.rod(Vector3(.37,.05,-.25),Vector3(0,1.03,0),.026,"metal")
			b.rod(Vector3(0,.05,.38),Vector3(0,1.03,0),.026,"metal")
			b.cyl(Vector3(0,1.17,0),Vector3(.16,.55,.16),"paint",Vector3(1.5708,0,0))
			b.cyl(Vector3(0,1.17,-.28),Vector3(.20,.08,.20),"rubber",Vector3(1.5708,0,0))
			b.cyl(Vector3(0,1.17,.29),Vector3(.11,.10,.11),"rubber",Vector3(1.5708,0,0))
		"trail_footbridge":
			b.box(Vector3(0,.16,0),Vector3(1.65,.18,.13),"wood")
			b.box(Vector3(0,.16,.41),Vector3(1.65,.18,.13),"wood")
			b.box(Vector3(0,.28,.20),Vector3(1.62,.08,.68),"wood")
			b.rod(Vector3(-.72,.34,-.13),Vector3(-.72,.84,-.13),.05,"wood")
			b.rod(Vector3(.72,.34,-.13),Vector3(.72,.84,-.13),.05,"wood")
			b.rod(Vector3(-.72,.84,-.13),Vector3(.72,.84,-.13),.05,"wood")
		"camp_lantern":
			b.cyl(Vector3(0,.07,0),Vector3(.24,.12,.24),"metal")
			b.cyl(Vector3(0,.26,0),Vector3(.16,.28,.16),"ice")
			b.cyl(Vector3(0,.43,0),Vector3(.26,.08,.26),"metal")
			b.rod(Vector3(-.10,.14,0),Vector3(-.10,.39,0),.018,"metal")
			b.rod(Vector3(.10,.14,0),Vector3(.10,.39,0),.018,"metal")
			b.ring(Vector3(0,.46,0),.10,.014,"metal")
		"folding_camp_table":
			b.box(Vector3(0,.69,0),Vector3(.82,.065,.63),"wood")
			b.rod(Vector3(-.35,.04,-.24),Vector3(-.26,.66,.23),.025,"metal")
			b.rod(Vector3(-.35,.04,.24),Vector3(-.26,.66,-.23),.025,"metal")
			b.rod(Vector3(.35,.04,-.24),Vector3(.26,.66,.23),.025,"metal")
			b.rod(Vector3(.35,.04,.24),Vector3(.26,.66,-.23),.025,"metal")
			b.rod(Vector3(-.3,.33,0),Vector3(.3,.33,0),.022,"metal")
		"climbing_crashpad":
			b.box(Vector3(-.31,.14,0),Vector3(.62,.25,.83),"cloth")
			b.box(Vector3(.31,.14,0),Vector3(.62,.25,.83),"orange")
			b.box(Vector3(0,.16,0),Vector3(.08,.22,.85),"rubber")
			b.rod(Vector3(-.49,.22,-.44),Vector3(-.15,.22,-.44),.025,"rope")
		"avalanche_probe_stand":
			b.box(Vector3(0,.07,0),Vector3(.56,.12,.42),"wood")
			b.rod(Vector3(-.2,.12,0),Vector3(-.1,1.35,.17),.016,"metal")
			b.rod(Vector3(0,.12,0),Vector3(.08,1.55,-.16),.016,"metal")
			b.rod(Vector3(.2,.12,0),Vector3(.29,1.31,.1),.016,"metal")
			b.box(Vector3(0,.42,0),Vector3(.55,.055,.18),"rubber")
		"rock_hammer_case":
			b.box(Vector3(0,.18,0),Vector3(.73,.31,.48),"metal")
			b.box(Vector3(0,.37,0),Vector3(.73,.065,.48),"blue")
			b.rod(Vector3(-.17,.41,0),Vector3(.17,.41,0),.025,"rubber")
			b.box(Vector3(-.23,.33,-.25),Vector3(.08,.10,.045),"metal")
			b.box(Vector3(.23,.33,-.25),Vector3(.08,.10,.045),"metal")
		"climber_helmet":
			b.round_(Vector3(0,.18,0),Vector3(.34,.27,.39),"orange")
			b.box(Vector3(0,.07,0),Vector3(.31,.045,.36),"rubber")
			b.rod(Vector3(-.14,.09,0),Vector3(-.10,.01,0),.012,"rope")
			b.rod(Vector3(.14,.09,0),Vector3(.10,.01,0),.012,"rope")
		"portable_steps":
			b.rod(Vector3(-.34,.04,-.45),Vector3(-.34,.94,.33),.045,"metal")
			b.rod(Vector3(.34,.04,-.45),Vector3(.34,.94,.33),.045,"metal")
			b.box(Vector3(0,.21,-.26),Vector3(.67,.07,.27),"metal")
			b.box(Vector3(0,.48,-.02),Vector3(.67,.07,.27),"metal")
			b.box(Vector3(0,.77,.23),Vector3(.67,.07,.27),"metal")
			b.rod(Vector3(-.34,.04,.36),Vector3(-.34,.98,.36),.04,"metal")
			b.rod(Vector3(.34,.04,.36),Vector3(.34,.98,.36),.04,"metal")
		"mountain_packframe":
			b.rod(Vector3(-.23,.06,0),Vector3(-.23,1.08,0),.025,"metal")
			b.rod(Vector3(.23,.06,0),Vector3(.23,1.08,0),.025,"metal")
			b.rod(Vector3(-.23,.14,0),Vector3(.23,.14,0),.025,"metal")
			b.rod(Vector3(-.23,1.03,0),Vector3(.23,1.03,0),.025,"metal")
			b.box(Vector3(0,.59,.12),Vector3(.46,.70,.24),"cloth")
			b.box(Vector3(0,.25,.24),Vector3(.46,.08,.24),"rubber")
		"rock_sampling_sieve":
			b.cyl(Vector3(0,.21,0),Vector3(.56,.14,.56),"metal")
			b.ring(Vector3(0,.26,0),.27,.027,"metal")
			b.box(Vector3(0,.16,0),Vector3(.39,.03,.39),"metal")
			b.rod(Vector3(-.31,.22,0),Vector3(-.55,.22,0),.029,"wood")
			b.rod(Vector3(.31,.22,0),Vector3(.55,.22,0),.029,"wood")
		"stone_cairn":
			b.round_(Vector3(0,.18,0),Vector3(.61,.31,.57),"stone")
			b.round_(Vector3(-.07,.42,.03),Vector3(.46,.26,.44),"stone")
			b.round_(Vector3(.07,.62,-.04),Vector3(.32,.21,.31),"stone")
			b.round_(Vector3(0,.78,0),Vector3(.22,.16,.22),"stone")
		"alpine_stove_case":
			b.box(Vector3(0,.14,0),Vector3(.55,.23,.47),"blue")
			b.cyl(Vector3(0,.33,0),Vector3(.35,.12,.35),"metal")
			b.cyl(Vector3(0,.41,0),Vector3(.24,.11,.24),"metal")
			b.rod(Vector3(-.27,.13,0),Vector3(-.27,.35,0),.02,"metal")
			b.rod(Vector3(.27,.13,0),Vector3(.27,.35,0),.02,"metal")
			b.rod(Vector3(-.27,.35,0),Vector3(.27,.35,0),.02,"metal")
		"ash_sampling_bucket":
			b.cyl(Vector3(0,.26,0),Vector3(.44,.48,.44),"metal")
			b.cyl(Vector3(0,.53,0),Vector3(.47,.06,.47),"metal")
			b.rod(Vector3(-.24,.48,0),Vector3(-.16,.73,0),.018,"metal")
			b.rod(Vector3(-.16,.73,0),Vector3(.16,.73,0),.018,"metal")
			b.rod(Vector3(.16,.73,0),Vector3(.24,.48,0),.018,"metal")
		"lava_monitor_case":
			b.box(Vector3(0,.24,0),Vector3(.67,.44,.51),"orange")
			b.box(Vector3(0,.49,0),Vector3(.70,.07,.54),"metal")
			b.box(Vector3(0,.26,-.27),Vector3(.37,.20,.045),"paint")
			b.rod(Vector3(-.2,.53,0),Vector3(.2,.53,0),.03,"rubber")
			b.rod(Vector3(.28,.48,.13),Vector3(.28,.90,.13),.019,"metal")
		"duct_elbow":
			b.cyl(Vector3(0,.30,0),Vector3(.44,.55,.44),"metal")
			b.cyl(Vector3(.27,.53,0),Vector3(.44,.49,.44),"metal",Vector3(0,0,1.5708))
			b.cyl(Vector3(.50,.53,0),Vector3(.52,.06,.52),"metal",Vector3(0,0,1.5708))
			b.cyl(Vector3(0,.06,0),Vector3(.52,.07,.52),"metal")
		"portable_fan":
			b.cyl(Vector3(0,.50,0),Vector3(.75,.26,.75),"metal",Vector3(1.5708,0,0))
			b.cyl(Vector3(0,.50,-.15),Vector3(.53,.07,.53),"paint",Vector3(1.5708,0,0))
			b.box(Vector3(0,.09,0),Vector3(.85,.14,.47),"metal")
			b.rod(Vector3(-.28,.13,0),Vector3(-.38,.46,0),.041,"metal")
			b.rod(Vector3(.28,.13,0),Vector3(.38,.46,0),.041,"metal")
		"fire_watch_cabinet":
			b.box(Vector3(0,.66,0),Vector3(.69,1.23,.46),"orange")
			b.box(Vector3(0,.67,-.25),Vector3(.62,1.12,.06),"metal")
			b.box(Vector3(.22,.67,-.31),Vector3(.07,.24,.055),"rubber")
			b.box(Vector3(0,.06,0),Vector3(.76,.12,.55),"metal")
		"radiator_stack":
			b.box(Vector3(0,.53,0),Vector3(.83,.91,.27),"metal")
			b.box(Vector3(0,.53,-.16),Vector3(.68,.74,.07),"paint")
			b.box(Vector3(0,.11,0),Vector3(.94,.14,.40),"metal")
			b.rod(Vector3(-.32,.93,0),Vector3(-.32,1.10,0),.04,"metal")
			b.rod(Vector3(.32,.08,0),Vector3(.32,.22,0),.04,"metal")
		"survey_battery_cart":
			b.box(Vector3(0,.38,0),Vector3(.79,.51,.48),"blue")
			b.box(Vector3(0,.66,0),Vector3(.83,.07,.51),"metal")
			b.cyl(Vector3(-.31,.16,0),Vector3(.32,.15,.32),"rubber",Vector3(0,0,1.5708))
			b.cyl(Vector3(.31,.16,0),Vector3(.32,.15,.32),"rubber",Vector3(0,0,1.5708))
			b.rod(Vector3(0,.62,.23),Vector3(0,1.01,.39),.035,"metal")
			b.rod(Vector3(-.18,1.01,.39),Vector3(.18,1.01,.39),.035,"rubber")
		"folding_sign":
			b.box(Vector3(0,.51,-.17),Vector3(.48,.96,.06),"orange",Vector3(-.28,0,0))
			b.box(Vector3(0,.51,.17),Vector3(.48,.96,.06),"orange",Vector3(.28,0,0))
			b.rod(Vector3(-.22,.87,0),Vector3(.22,.87,0),.025,"metal")
			b.box(Vector3(0,.60,-.33),Vector3(.28,.17,.03),"paint",Vector3(-.28,0,0))
		"hose_manifold":
			b.cyl(Vector3(0,.42,0),Vector3(.22,1.0,.22),"metal",Vector3(0,0,1.5708))
			b.cyl(Vector3(-.35,.61,0),Vector3(.20,.33,.2),"metal")
			b.cyl(Vector3(0,.61,0),Vector3(.20,.33,.2),"metal")
			b.cyl(Vector3(.35,.61,0),Vector3(.20,.33,.2),"metal")
			b.box(Vector3(0,.09,0),Vector3(1.13,.14,.49),"metal")
			b.rod(Vector3(-.37,.16,0),Vector3(-.37,.40,0),.044,"metal")
			b.rod(Vector3(.37,.16,0),Vector3(.37,.40,0),.044,"metal")
		"snowshoe_pair":
			b.round_(Vector3(-.18,.08,0),Vector3(.28,.10,.70),"blue")
			b.round_(Vector3(.18,.08,0),Vector3(.28,.10,.70),"blue")
			b.box(Vector3(-.18,.13,0),Vector3(.18,.10,.23),"rubber")
			b.box(Vector3(.18,.13,0),Vector3(.18,.10,.23),"rubber")
		"ski_goggles_case":
			b.round_(Vector3(0,.11,0),Vector3(.42,.20,.24),"cloth")
			b.round_(Vector3(0,.21,0),Vector3(.38,.09,.20),"orange")
			b.rod(Vector3(-.17,.10,0),Vector3(-.24,.11,0),.022,"rope")
			b.rod(Vector3(.17,.10,0),Vector3(.24,.11,0),.022,"rope")
		"wood_toboggan":
			b.box(Vector3(0,.13,0),Vector3(1.35,.07,.52),"wood")
			b.rod(Vector3(-.67,.17,-.26),Vector3(-.81,.33,-.26),.035,"wood")
			b.rod(Vector3(-.67,.17,.26),Vector3(-.81,.33,.26),.035,"wood")
			b.rod(Vector3(-.81,.33,-.26),Vector3(-.81,.33,.26),.035,"wood")
			b.box(Vector3(.38,.20,0),Vector3(.10,.06,.54),"wood")
			b.box(Vector3(-.31,.20,0),Vector3(.10,.06,.54),"wood")
		"lodge_wood_box":
			b.box(Vector3(0,.09,0),Vector3(.84,.15,.61),"wood")
			b.box(Vector3(-.38,.35,0),Vector3(.08,.52,.62),"wood")
			b.box(Vector3(.38,.35,0),Vector3(.08,.52,.62),"wood")
			b.box(Vector3(0,.23,-.27),Vector3(.84,.30,.08),"wood")
			b.box(Vector3(0,.36,.27),Vector3(.84,.48,.08),"wood")
			b.cyl(Vector3(0,.30,0),Vector3(.21,.68,.21),"wood",Vector3(0,0,1.5708))
			b.cyl(Vector3(0,.49,.10),Vector3(.24,.71,.24),"wood",Vector3(0,0,1.5708))
		"snow_groomer_track":
			b.box(Vector3(0,.09,0),Vector3(.85,.16,.70),"rubber")
			b.box(Vector3(0,.50,0),Vector3(.85,.16,.70),"rubber")
			b.cyl(Vector3(-.37,.30,0),Vector3(.45,.71,.45),"rubber",Vector3(1.5708,0,0))
			b.cyl(Vector3(.37,.30,0),Vector3(.45,.71,.45),"rubber",Vector3(1.5708,0,0))
			b.box(Vector3(0,.61,0),Vector3(.65,.055,.74),"metal")
		"ski_tuning_bench":
			b.box(Vector3(0,.82,0),Vector3(1.25,.12,.48),"wood")
			b.rod(Vector3(-.51,.05,-.18),Vector3(-.45,.77,-.18),.038,"metal")
			b.rod(Vector3(.51,.05,-.18),Vector3(.45,.77,-.18),.038,"metal")
			b.rod(Vector3(-.51,.05,.18),Vector3(-.45,.77,.18),.038,"metal")
			b.rod(Vector3(.51,.05,.18),Vector3(.45,.77,.18),.038,"metal")
			b.box(Vector3(-.35,.92,0),Vector3(.19,.11,.23),"rubber")
			b.box(Vector3(.35,.92,0),Vector3(.19,.11,.23),"rubber")
		"resort_map_board":
			b.box(Vector3(0,1.02,0),Vector3(1.05,.74,.08),"wood")
			b.box(Vector3(0,1.02,-.05),Vector3(.94,.62,.025),"blue")
			b.rod(Vector3(-.38,.04,0),Vector3(-.38,.65,0),.055,"wood")
			b.rod(Vector3(.38,.04,0),Vector3(.38,.65,0),.055,"wood")
			b.box(Vector3(-.38,.06,0),Vector3(.19,.12,.60),"wood")
			b.box(Vector3(.38,.06,0),Vector3(.19,.12,.60),"wood")
		"snow_cannon_shell":
			b.cyl(Vector3(0,.76,0),Vector3(.62,.88,.62),"blue",Vector3(1.32,0,0))
			b.cyl(Vector3(0,.86,-.42),Vector3(.72,.10,.72),"metal",Vector3(1.32,0,0))
			b.rod(Vector3(-.31,.15,0),Vector3(-.31,.76,0),.058,"metal")
			b.rod(Vector3(.31,.15,0),Vector3(.31,.76,0),.058,"metal")
			b.box(Vector3(0,.12,0),Vector3(.83,.20,.76),"metal")
		"ski_lift_sheave":
			b.cyl(Vector3(0,.43,0),Vector3(.79,.15,.79),"rubber",Vector3(1.5708,0,0))
			b.cyl(Vector3(0,.43,0),Vector3(.54,.19,.54),"metal",Vector3(1.5708,0,0))
			b.cyl(Vector3(0,.43,0),Vector3(.21,.23,.21),"metal",Vector3(1.5708,0,0))
			b.box(Vector3(0,.06,0),Vector3(.92,.12,.36),"wood")
		"expedition_flag_tripod":
			b.rod(Vector3(-.27,.02,-.21),Vector3(0,.46,0),.023,"metal")
			b.rod(Vector3(.27,.02,-.21),Vector3(0,.46,0),.023,"metal")
			b.rod(Vector3(0,.02,.28),Vector3(0,.46,0),.023,"metal")
			b.rod(Vector3(0,.44,0),Vector3(0,1.7,0),.020,"metal")
			b.box(Vector3(.25,1.51,0),Vector3(.48,.30,.035),"orange")
		"insulated_food_cache":
			b.box(Vector3(0,.36,0),Vector3(.71,.67,.61),"blue")
			b.box(Vector3(0,.73,0),Vector3(.76,.10,.66),"rubber")
			b.box(Vector3(0,.17,0),Vector3(.76,.10,.66),"metal")
			b.rod(Vector3(-.38,.43,-.1),Vector3(-.38,.43,.1),.024,"metal")
			b.rod(Vector3(.38,.43,-.1),Vector3(.38,.43,.1),.024,"metal")
		"mountaineer_crampons":
			b.box(Vector3(-.15,.095,0),Vector3(.20,.065,.42),"metal")
			b.box(Vector3(.15,.095,0),Vector3(.20,.065,.42),"metal")
			b.rod(Vector3(-.23,.12,-.16),Vector3(-.23,.02,-.16),.018,"metal")
			b.rod(Vector3(.23,.12,-.16),Vector3(.23,.02,-.16),.018,"metal")
			b.rod(Vector3(-.23,.12,.16),Vector3(-.23,.02,.16),.018,"metal")
			b.rod(Vector3(.23,.12,.16),Vector3(.23,.02,.16),.018,"metal")
			b.box(Vector3(-.15,.15,0),Vector3(.18,.075,.22),"rubber")
			b.box(Vector3(.15,.15,0),Vector3(.18,.075,.22),"rubber")
		"satellite_dish":
			b.round_(Vector3(0,.69,0),Vector3(.79,.15,.79),"metal",Vector3(.65,0,0))
			b.rod(Vector3(-.34,.04,0),Vector3(0,.57,0),.026,"metal")
			b.rod(Vector3(.34,.04,0),Vector3(0,.57,0),.026,"metal")
			b.rod(Vector3(0,.04,.37),Vector3(0,.57,0),.026,"metal")
			b.rod(Vector3(0,.74,-.08),Vector3(0,1.04,-.25),.025,"metal")
			b.box(Vector3(0,1.05,-.25),Vector3(.14,.13,.13),"blue")
		"portable_solar_panel":
			b.box(Vector3(0,.43,0),Vector3(.94,.72,.07),"blue",Vector3(-.65,0,0))
			b.box(Vector3(0,.43,-.045),Vector3(.89,.67,.04),"metal",Vector3(-.65,0,0))
			b.rod(Vector3(-.42,.08,-.28),Vector3(-.42,.75,.22),.025,"metal")
			b.rod(Vector3(.42,.08,-.28),Vector3(.42,.75,.22),.025,"metal")
			b.rod(Vector3(-.42,.75,.22),Vector3(-.42,.05,.44),.025,"metal")
			b.rod(Vector3(.42,.75,.22),Vector3(.42,.05,.44),.025,"metal")
		"ice_core_carrier":
			b.cyl(Vector3(0,.28,0),Vector3(.38,1.01,.38),"ice",Vector3(0,0,1.5708))
			b.cyl(Vector3(-.52,.28,0),Vector3(.45,.08,.45),"metal",Vector3(0,0,1.5708))
			b.cyl(Vector3(.52,.28,0),Vector3(.45,.08,.45),"metal",Vector3(0,0,1.5708))
			b.rod(Vector3(-.48,.55,0),Vector3(.48,.55,0),.035,"metal")
			b.rod(Vector3(-.48,.28,0),Vector3(-.48,.55,0),.035,"metal")
			b.rod(Vector3(.48,.28,0),Vector3(.48,.55,0),.035,"metal")
		"glacier_route_ladder":
			b.rod(Vector3(-.78,.09,-.22),Vector3(.78,.09,-.22),.033,"metal")
			b.rod(Vector3(-.78,.09,.22),Vector3(.78,.09,.22),.033,"metal")
			b.rod(Vector3(-.60,.09,-.22),Vector3(-.60,.09,.22),.025,"metal")
			b.rod(Vector3(-.30,.09,-.22),Vector3(-.30,.09,.22),.025,"metal")
			b.rod(Vector3(0,.09,-.22),Vector3(0,.09,.22),.025,"metal")
			b.rod(Vector3(.30,.09,-.22),Vector3(.30,.09,.22),.025,"metal")
			b.rod(Vector3(.60,.09,-.22),Vector3(.60,.09,.22),.025,"metal")
		"camp_windbreak":
			b.box(Vector3(0,.59,0),Vector3(1.24,1.08,.055),"cloth")
			b.rod(Vector3(-.60,.05,0),Vector3(-.60,1.17,0),.025,"metal")
			b.rod(Vector3(.60,.05,0),Vector3(.60,1.17,0),.025,"metal")
			b.rod(Vector3(-.60,.05,0),Vector3(-.60,.05,.38),.025,"metal")
			b.rod(Vector3(.60,.05,0),Vector3(.60,.05,.38),.025,"metal")
		"snow_anchor":
			b.box(Vector3(0,.33,0),Vector3(.31,.62,.055),"metal",Vector3(-.2,0,0))
			b.rod(Vector3(0,.03,.14),Vector3(0,.71,-.06),.023,"metal")
			b.ring(Vector3(0,.75,-.06),.09,.014,"metal")
			b.rod(Vector3(0,.75,-.06),Vector3(.35,.08,.27),.022,"rope")
	if b.parts.is_empty():return []
	var parts:=b.finish()
	var sum_mass:=0.0
	for part in parts:sum_mass+=part.mass
	for part in parts:part.mass=part.mass*float(Whimsy.MASS.get(id,ASSEMBLED_KG.get(id,0.0)))/sum_mass
	return parts
