extends "res://scripts/standalone_physical_lens.gd"
## Bowling supplies only actual physical subject geometry and lens intent;
## exact accepted native source rig policy remains in shared helper.
const FEATURE:=&"bowling_cinema_optics"
const PIN_RADIUS:=.45 # actual lathed pin extent sqrt(.158²+.41²).
const REQUEST_MM:Array[float]=[18.0,28.0,50.0]
const LABELS:Array[String]=["BOWLING_SKATE_CAM","BOWLING_FORMATION_WIDE","BOWLING_CHASE_WIDE","BOWLING_CINEMATIC_CHASE"]
func plan(cam:Camera3D,view:int,tire:RigidBody3D,radius:float,width:float,pins:Array[RigidBody3D],rack_focus:bool,strength:float)->Dictionary:
	if not is_instance_valid(cam) or not is_instance_valid(tire) or not tire.visible:return {"safe":false,"reason":"missing real subject"}
	var target:=tire.global_position
	var extent:=sqrt(radius*radius+width*width*.25)
	var subjects:Array[Dictionary]=[{"point":target,"radius":extent}]
	if view==2 and rack_focus:
		var rack_sum:=Vector3.ZERO;var rack_count:=0
		for pin in pins:
			if not is_instance_valid(pin) or not pin.visible:continue
			subjects.append({"point":pin.global_position,"radius":PIN_RADIUS})
			rack_sum+=pin.global_position;rack_count+=1
		if rack_count>0:target=rack_sum/float(rack_count)
	return plan_subjects(cam,view,subjects,target,strength,REQUEST_MM,LABELS,true)
func step(cam:Camera3D,dt:float,view:int,rolling:bool,enabled:bool,strength:float,stock_fov:float,tire:RigidBody3D,radius:float,width:float,pins:Array[RigidBody3D],rack_focus:bool)->String:
	if not eligible(cam,rolling,enabled,strength,stock_fov):return ""
	return apply_candidate(cam,dt,view,stock_fov,plan(cam,view,tire,radius,width,pins,rack_focus,strength))
