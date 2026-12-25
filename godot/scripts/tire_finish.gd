class_name TireFinish
extends RefCounted
## PBR scan atlas and angular contact material transfer for one hero tire.
## Soil accumulates only on actual terrain-solver contacts, stays on the
## material as it rotates, and is recorded for replay. No physics mutation.
const SECTORS:=64
const COLOR_SCAN=preload("res://assets/tires/tire_scan_color.jpg")
const NORMAL_SCAN=preload("res://assets/tires/tire_scan_normal.png")
const ARM_SCAN=preload("res://assets/tires/tire_scan_arm.jpg")
var layers:=PackedFloat32Array() # dry soil, damp, snow per material sector
var image:Image
var texture:ImageTexture
var material:ShaderMaterial
var upload_clock:=0.0
var contacts_applied:=0
var peak_soil:=0.0
var peak_snow:=0.0
var last_trace_peak:=0.0
var wear_scale:=1.0

func configure(shader:ShaderMaterial,spec:Dictionary) -> void:
	material=shader
	layers.resize(SECTORS*3)
	layers.fill(0.0)
	image=Image.create(SECTORS,1,false,Image.FORMAT_RGBA8)
	image.fill(Color(0,0,0,1))
	texture=ImageTexture.create_from_image(image)
	upload_clock=0.0
	contacts_applied=0
	peak_soil=0.0
	peak_snow=0.0
	last_trace_peak=0.0
	material.set_shader_parameter("tire_scan_enabled",true)
	material.set_shader_parameter("tire_scan_color",COLOR_SCAN)
	material.set_shader_parameter("tire_scan_normal",NORMAL_SCAN)
	material.set_shader_parameter("tire_scan_arm",ARM_SCAN)
	material.set_shader_parameter("soil_sectors",texture)

func step_contact(tire:TireDeformableBody, grounded:bool,kind:String,ground_normal:Vector3,delta:float) -> void:
	if not is_instance_valid(tire) or not is_instance_valid(material): return
	# No deposition in air or from the walls/object hits. Choose an active
	# manifold facing the actual terrain normal.
	if grounded:
		var soil:=0.0
		var damp:=0.0
		var snow:=0.0
		match kind:
			"DIRT": soil=0.92; damp=0.72
			"GRASS": soil=0.17; damp=0.10
			"BASALT": soil=0.16
			"POWDER": snow=1.0
			"ICE": snow=0.12
			"WATER":
				# Water rinses existing material; never paint fresh mud.
				for i in layers.size(): layers[i]*=exp(-delta*1.6)
		for patch in tire.deformation.patches:
			if not patch.active or patch.impulse<=0.0 or patch.world_normal.dot(-ground_normal)<0.58: continue
			if Vector2(patch.local_point.x,patch.local_point.y).length_squared()<0.0001: continue
			var theta:=atan2(patch.local_point.y,patch.local_point.x)
			var sector:=floori(fposmod(theta/TAU,1.0)*SECTORS)
			var speed:=tire.linear_velocity.length()
			var dv:=patch.impulse/maxf(tire.mass,0.001)
			if speed<0.45 and dv<0.8: continue
			# Rate depends on true normal impulse and speed, stronger for a
			# landing. Contact band spreads across adjacent material sectors.
			var deposition:=clampf(delta*(1.8+speed*0.24)+maxf(0.0,dv-0.6)*0.024,0.0,0.42)
			for offset in range(-2,3):
				var i:=posmod(sector+offset,SECTORS)*3
				var amount:=deposition*exp(-0.55*offset*offset)
				layers[i]=minf(1.0,layers[i]+soil*amount)
				layers[i+1]=minf(layers[i],layers[i+1]+damp*amount)
				layers[i+2]=minf(1.0,layers[i+2]+snow*amount)
				peak_soil=maxf(peak_soil,layers[i])
				peak_snow=maxf(peak_snow,layers[i+2])
			if soil>0.0 or snow>0.0: contacts_applied+=1
	# Fine dirt persists across air time; wetness dries slowly, fast spin
	# gradually sheds loose snow. No artificial color pulse per frame.
	var spin:=tire.angular_velocity.length()
	for i in SECTORS:
		layers[i*3+1]*=exp(-delta*0.025)
		layers[i*3+2]*=exp(-delta*(0.035+minf(spin,40.0)*0.003))
	upload_clock+=delta
	if upload_clock>=0.066:
		upload_clock=0.0
		upload()

func upload() -> void:
	if image==null or texture==null: return
	for i in SECTORS:
		image.set_pixel(i,0,Color(layers[i*3],layers[i*3+1],layers[i*3+2],1.0))
	texture.update(image)

func snapshot() -> PackedByteArray:
	var bytes:=PackedByteArray()
	bytes.resize(SECTORS*4)
	for i in SECTORS:
		bytes[i*4]=roundi(clampf(layers[i*3],0,1)*255)
		bytes[i*4+1]=roundi(clampf(layers[i*3+1],0,1)*255)
		bytes[i*4+2]=roundi(clampf(layers[i*3+2],0,1)*255)
		bytes[i*4+3]=255
	return bytes

func apply_snapshot(bytes:PackedByteArray) -> void:
	if bytes.size()!=SECTORS*4 or texture==null: return
	# Replay displays the recorded material without modifying physical state.
	texture.update(Image.create_from_data(SECTORS,1,false,Image.FORMAT_RGBA8,bytes))

func trace_sample() -> Dictionary:
	var peak:=maxf(peak_soil,peak_snow)
	if contacts_applied>0 and (last_trace_peak==0.0 or peak>last_trace_peak+0.16):
		last_trace_peak=peak
		return {"soil_peak":peak_soil,"snow_peak":peak_snow,"contact_samples":contacts_applied}
	return {}
