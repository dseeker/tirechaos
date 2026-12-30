extends SceneTree
# Actual PlayerSettings autoload, ConfigFile, existing Settings signals,
# startup-latched CPU image and representative exact full-detail mesh.
# New process per phase; no cache reset, fake platform or GPU claim.
const Art=preload("res://scripts/career_tire_art.gd")
const KEY:="tire_height_r8_review"
const ID:=&"tire_height_r8_review"
const SETTINGS_PATH:="user://tirechaos-settings.cfg"
const RED_SHA:="834b59b93cad7ff5a33a4353cd47d85e3d5a9cdb2efc7a3b99687e04f907a49a"
const SOURCE_SHA:="0d20abefcc2cda615234db5ce2bb0a3f4e1992d2f94a26f3f2933e9c8f5de6ba"
func _initialize()->void:call_deferred("run")
func raw_sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func red_sha(im:Image)->String:
	var bytes:=im.get_data()
	if im.get_format()==Image.FORMAT_R8:return raw_sha(bytes)
	assert(im.get_format()==Image.FORMAT_RGBA8 and bytes.size()==23592960)
	var r:=PackedByteArray();r.resize(5898240)
	for i in r.size():r[i]=bytes[4*i]
	return raw_sha(r)
func save_sha(path:String)->String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
func run()->void:
	var phase:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--r8-settings-qa-phase="):phase=arg.trim_prefix("--r8-settings-qa-phase=")
	var expectations:={"fresh-write-on":[false,false,false,true],"saved-on-cli-negative":[true,false,true,null],"saved-on-write-off":[true,true,false,false],"saved-off":[false,false,false,null],"saved-off-cli-positive":[false,true,true,null],"saved-off-cli-both":[false,false,true,null]}
	assert(expectations.has(phase))
	var e:Array=expectations[phase]
	var p:Variant=root.get_node("PlayerSettings")
	assert(is_instance_valid(p) and ExperimentalFeatures._latched)
	var spec:Variant=ExperimentalFeatures.find(ID)
	assert(spec!=null and not spec.default_on and spec.title=="Compact tire mesh source memory" and spec.detail.contains("restart game or reload this tab"))
	assert(not ExperimentalFeatures.defaults()[KEY] and not ExperimentalFeatures.validate({KEY:"true"})[KEY])
	var status:Dictionary=p.experimental_snapshot()[KEY]
	assert(status.available and status.persistent and status.saved==e[0] and status.session_requested==e[1] and status.runtime_effective==e[1] and status.cli_locked==e[2] and not status.pending_restart)
	assert(ExperimentalFeatures.runtime_requested(ID)==e[1] and Art._height_r8_review_requested()==e[1])
	var config_before:=ConfigFile.new()
	var result:=config_before.load(SETTINGS_PATH)
	if phase=="fresh-write-on":assert(result==ERR_FILE_NOT_FOUND)
	else:assert(result==OK and config_before.has_section_key("experimental",KEY) and config_before.get_value("experimental",KEY)==e[0])
	var before_settings:=save_sha(SETTINGS_PATH)
	var before_career:=save_sha(CareerProgress.SAVE_PATH)
	var before_ordinary:Dictionary=p.values.duplicate(true)
	var before_features:Dictionary=p.experimental_values.duplicate(true)
	assert(Art._height==null)
	var tex:=load(Art.TREAD_PATH) as Texture2D
	assert(tex!=null and tex.get_size()==Vector2(1536,3840))
	var original:=tex.get_image()
	assert(original.get_format()==Image.FORMAT_RGBA8 and not original.has_mipmaps() and raw_sha(original.get_data())==SOURCE_SHA and red_sha(original)==RED_SHA)
	original=null
	var mesh:=Art.build(Art.references()[0],640)
	var arrays:Array=mesh.surface_get_arrays(0)
	var mesh_sha:=raw_sha(var_to_bytes(arrays))
	var held:Image=Art._height
	assert(is_instance_valid(held) and held.get_size()==Vector2i(1536,3840) and not held.has_mipmaps())
	assert(held.get_format()==(Image.FORMAT_R8 if e[1] else Image.FORMAT_RGBA8) and held.get_data().size()==(5898240 if e[1] else 23592960) and red_sha(held)==RED_SHA)
	p.toggle_menu()
	p.experimental_button.pressed.emit()
	if not p.touch_experimental_tabs.is_empty():p.touch_experimental_tabs[2].pressed.emit()
	await process_frame
	var toggle:CheckButton=p.experimental_controls[KEY]
	var label:Label=p.experimental_details[KEY]
	assert(p.experimental_visible and toggle.is_visible_in_tree() and toggle.disabled==e[2] and toggle.button_pressed==(e[1] if e[2] else e[0]))
	var label_before:=label.text
	if e[2]:
		assert(label_before.contains("Locked") and not p.set_experimental_value(KEY,not bool(e[0])))
	elif e[3]!=null:
		# Actual CheckButton signal uses the existing public Settings handler.
		toggle.button_pressed=e[3]
		await process_frame
		var pending:Dictionary=p.experimental_snapshot()[KEY]
		assert(pending.saved==e[3] and pending.session_requested==e[1] and pending.runtime_effective==e[1] and pending.next_effective==e[3] and pending.pending_restart)
		assert(label.text.contains("RESTART REQUIRED") and p.experimental_status.text.contains("Restart game / reload tab"))
	else:assert(not label.text.contains("RESTART REQUIRED"))
	var expected_saved:bool=e[0] if e[3]==null else e[3]
	var after_status:Dictionary=p.experimental_snapshot()[KEY]
	assert(after_status.saved==expected_saved and after_status.runtime_effective==e[1])
	var config_after:=ConfigFile.new()
	assert(config_after.load(SETTINGS_PATH)==OK and config_after.get_value("experimental",KEY)==expected_saved)
	assert((save_sha(SETTINGS_PATH)==before_settings)==(e[3]==null))
	assert(p.values==before_ordinary and save_sha(CareerProgress.SAVE_PATH)==before_career)
	for key in before_features:
		if key!=KEY:assert(p.experimental_values[key]==before_features[key])
	assert(Art._height==held and Art._height_r8_review_requested()==e[1] and ExperimentalFeatures.runtime_requested(ID)==e[1])
	assert(raw_sha(var_to_bytes(mesh.surface_get_arrays(0)))==mesh_sha and Art.material(Art.references()[0]).get_shader_parameter("tread_atlas")==tex)
	var final_image:=tex.get_image()
	assert(final_image.get_format()==Image.FORMAT_RGBA8 and not final_image.has_mipmaps() and raw_sha(final_image.get_data())==SOURCE_SHA and red_sha(final_image)==RED_SHA)
	print("TIRE HEIGHT R8 SETTINGS QA ",JSON.stringify({"phase":phase,"saved_before":status.saved,"active":status.runtime_effective,"locked":status.cli_locked,"saved_after":after_status.saved,"pending":after_status.pending_restart,"cpu_bytes":held.get_data().size(),"source_rgba":SOURCE_SHA,"red":RED_SHA,"mesh_sha":mesh_sha,"cache_same":true,"ordinary_career_unchanged":true,"settings_bytes_changed":save_sha(SETTINGS_PATH)!=before_settings,"label_before":label_before,"label_after":label.text,"actual_checkbox_signal":e[3]!=null,"hardware_claim":false}))
	quit(0)
