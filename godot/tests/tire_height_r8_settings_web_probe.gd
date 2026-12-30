extends Node
## QA-only temporary Web scene. Read-only actual startup/cache/settings/input
## witness. No signal emission, input injection, storage writes or state setter.
const Art=preload("res://scripts/career_tire_art.gd")
const KEY:="tire_height_r8_review"
const ID:=&"tire_height_r8_review"
const SOURCE_SHA:="0d20abefcc2cda615234db5ce2bb0a3f4e1992d2f94a26f3f2933e9c8f5de6ba"
const RED_SHA:="834b59b93cad7ff5a33a4353cd47d85e3d5a9cdb2efc7a3b99687e04f907a49a"
const SETTINGS_PATH:="user://tirechaos-settings.cfg"
var settings:Variant
var texture:Texture2D
var held:Image
var mesh:ArrayMesh
var mesh_sha:=""
var before_ordinary:Dictionary={}
var before_features:Dictionary={}
var before_career:=""
var before_settings:=""
var startup:Dictionary={}
var checks:Dictionary={}
var input_rows:Array=[]
var input_seq:=0
var seq:=0
var clock:=0.0
var last_revision:=-1
var last_saved:Variant=null
func digest(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func red_sha(im:Image)->String:
	var bytes:=im.get_data()
	if im.get_format()==Image.FORMAT_R8:return digest(bytes)
	assert(im.get_format()==Image.FORMAT_RGBA8 and bytes.size()==23592960)
	var r:=PackedByteArray();r.resize(5898240)
	for i in r.size():r[i]=bytes[4*i]
	return digest(r)
func file_hash(path:String)->String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	settings=get_node("/root/PlayerSettings")
	assert(OS.has_feature("web") and WebProfile.ipad_full_quality_active() and OS.is_userfs_persistent())
	assert(RenderingServer.get_current_rendering_method()=="gl_compatibility")
	assert(ExperimentalFeatures._latched and Art._height==null)
	startup=settings.experimental_snapshot()[KEY].duplicate(true)
	assert(startup.available and startup.persistent and not startup.default_on)
	assert(Art._height_r8_review_requested()==startup.runtime_effective)
	before_ordinary=settings.values.duplicate(true)
	before_features=settings.experimental_values.duplicate(true)
	before_career=file_hash(CareerProgress.SAVE_PATH)
	before_settings=file_hash(SETTINGS_PATH)
	texture=load(Art.TREAD_PATH) as Texture2D
	assert(texture.get_size()==Vector2(1536,3840))
	mesh=Art.build(Art.references()[0],640)
	mesh_sha=digest(var_to_bytes(mesh.surface_get_arrays(0)))
	held=Art._height
	assert(is_instance_valid(held))
	_verify_cache()
	_publish()
func _verify_cache()->void:
	var actual:bool=startup.runtime_effective
	assert(Art._height==held and Art._height_r8_review_requested()==actual and ExperimentalFeatures.runtime_requested(ID)==actual)
	assert(held.get_size()==Vector2i(1536,3840) and not held.has_mipmaps())
	assert(held.get_format()==(Image.FORMAT_R8 if actual else Image.FORMAT_RGBA8) and held.get_data().size()==(5898240 if actual else 23592960) and red_sha(held)==RED_SHA)
	assert(digest(var_to_bytes(mesh.surface_get_arrays(0)))==mesh_sha and Art.material(Art.references()[0]).get_shader_parameter("tread_atlas")==texture)
	var original:=texture.get_image()
	assert(original.get_format()==Image.FORMAT_RGBA8 and not original.has_mipmaps() and digest(original.get_data())==SOURCE_SHA and red_sha(original)==RED_SHA)
	assert(settings.values==before_ordinary and file_hash(CareerProgress.SAVE_PATH)==before_career)
	for key in before_features:
		if key!=KEY:assert(settings.experimental_values[key]==before_features[key])
	checks={"cache_same":true,"mesh_sha":mesh_sha,"cpu_bytes":held.get_data().size(),"source_rgba":SOURCE_SHA,"red":RED_SHA,"other_settings_career_unchanged":true}
func _input(e:InputEvent)->void:
	if e is InputEventMouseButton:
		input_seq+=1
		input_rows.append({"seq":input_seq,"frame":Engine.get_process_frames(),"button":int(e.button_index),"pressed":e.pressed,"xy":[e.position.x,e.position.y]})
		if input_rows.size()>64:input_rows.pop_front()
func _rect(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
func _control(c:Control,root:Window)->Dictionary:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return {}
	var r:=c.get_global_rect();var clip:=r.intersection(root.get_visible_rect())
	var p:Node=c.get_parent()
	while p is Control:
		var parent:=p as Control
		if parent.clip_contents or parent is ScrollContainer:clip=clip.intersection(parent.get_global_rect())
		p=p.get_parent()
	return {"name":String(c.name),"rect":_rect(r),"clip":_rect(clip),"disabled":c.disabled if c is BaseButton else false}
func _publish()->void:
	if not is_instance_valid(held):return
	var status:Dictionary=settings.experimental_snapshot()[KEY]
	if last_revision!=settings.experimental_revision or last_saved!=status.saved:
		_verify_cache();last_revision=settings.experimental_revision;last_saved=status.saved
	var root:=get_tree().root
	var t:=root.get_final_transform()
	var toggle:CheckButton=settings.experimental_controls[KEY]
	var tabs:Array=settings.touch_experimental_tabs
	var web:Variant=get_node("/root/WebStatus")
	var targets:Dictionary={"settings":_control(web.bar.get_child(0),root),"experimental":_control(settings.experimental_button,root),"surface_tab":_control(tabs[2],root) if tabs.size()==4 else {},"r8":_control(toggle,root),"scroll":_control(settings.experimental_scroll,root)}
	var config:=ConfigFile.new();var loaded:=config.load(SETTINGS_PATH)==OK
	var key_present:=loaded and config.has_section_key("experimental",KEY)
	var journal_raw:Variant=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem('tirechaos.experimental.features.v1');}catch(e){return null;}})()")
	var journal:Variant=JSON.parse_string(journal_raw) if journal_raw is String else null
	var journal_key:Variant=null;var journal_revision:Variant=null
	if journal is Dictionary and journal.get("values") is Dictionary:
		journal_key=journal.values.get(KEY,null);journal_revision=journal.get("revision",null)
	seq+=1
	var packet:Dictionary={"seq":seq,"frame":Engine.get_process_frames(),"actual_web":OS.has_feature("web"),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"full_quality":WebProfile.ipad_full_quality_active(),"quality_index":settings.values.quality,"quality_scale":root.scaling_3d_scale,"startup":startup,"status":status,"cache":checks,"settings_visible":settings.panel.visible,"experimental_visible":settings.experimental_visible,"category":settings.touch_experimental_category,"toggle_pressed":toggle.button_pressed,"toggle_label":settings.experimental_details[KEY].text,"status_label":settings.experimental_status.text,"scroll_y":settings.experimental_scroll.scroll_vertical,"targets":targets,"logical":_rect(root.get_visible_rect()),"transform":[t.x.x,t.x.y,t.y.x,t.y.y,t.origin.x,t.origin.y],"backing":[root.size.x,root.size.y],"input":input_rows,"persistence":settings.experimental_persistence_snapshot(),"config_key_present":key_present,"config_key":config.get_value("experimental",KEY) if key_present else null,"config_hash":file_hash(SETTINGS_PATH),"startup_config_hash":before_settings,"journal_key":journal_key,"journal_revision":journal_revision,"career_hash":before_career,"ordinary_values":before_ordinary,"hardware_claim":false}
	JavaScriptBridge.eval("window.__tcR8SettingsQA="+JSON.stringify(packet))
func _process(delta:float)->void:
	clock+=delta
	if clock>=.2:clock=0.;_publish()
