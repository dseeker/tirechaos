class_name CareerIndividualTireSource
extends RefCounted
## Existing reviewed four-class assets become opt-in without replacing
## released stock geometry or card images. Legacy baseline flags still win.
const FLAGS={
	"motorcycle":"--tire-motorcycle-source-v1",
	"mini_car":"--tire-mini-car-source-v1",
	"luxury_car":"--tire-performance-car-source-v1",
	"heavy_truck":"--tire-heavy-truck-source-v1",
}
const MOTORCYCLE_TREAD="res://assets/career_tires/source_art/artec_motorcycle/observed_career_tread.png"
const CARD_ROOT="res://assets/career_tires/garage/individual_source/"
static func active(id:String)->bool:
	if not FLAGS.has(id):return false
	var args:=OS.get_cmdline_user_args()
	if id in ["mini_car","luxury_car"] and "--tire-road-photo-baseline" in args:return false
	if id=="heavy_truck" and "--tire-truck-photo-baseline" in args:return false
	return WorldPreviewProfile.enabled(FLAGS[id])
static func thumbnail_path(id:String,design_id:int)->String:
	if not active(id) or design_id<0 or design_id>2:return ""
	var path:=CARD_ROOT+"%s.png"%id if design_id==0 else CARD_ROOT+"livery/%s-%d.png"%[id,design_id]
	return path if ResourceLoader.exists(path) else ""

