class_name LabCamera
extends Camera3D

enum View { DIRECTOR, CHASE, OVERHEAD, FORMATION, SKATE }
var skate:=SkateCameraRig.new()
var formation:=preload("res://scripts/formation_drone.gd").new()
var view: View = View.DIRECTOR
var focal := Vector3(-3.0, 1.0, 0.0)
var initialized := false
var shot_age := 0.0
var impact_shot := 0.0

func cycle() -> void:
	skate.reset();formation.stop()
	view = (int(view) + 1) % 5 as View

func on_impact() -> void:
	if view == View.DIRECTOR:impact_shot = 2.2

func update_shot(delta: float, target: Vector3, active: bool,radius:float=.4,velocity:Vector3=Vector3.ZERO,long_course:bool=false,ground:Callable=Callable()) -> void:
	if view==View.FORMATION:
		skate.reset()
		impact_shot=0.0
		formation.step(self,target,velocity,radius,delta)
		focal=target
		initialized=true
		fov=lerpf(fov,58.0,1.0-exp(-delta*4.0))
		return
	formation.stop()
	shot_age += delta
	impact_shot = maxf(0.0, impact_shot-delta)
	if active and (view==View.SKATE or (view==View.DIRECTOR and impact_shot<=0.0)):
		if not skate.active and initialized:skate.resume(self)
		fov=SkateCameraRig.VERTICAL_FOV
		skate.step(self,target,velocity,delta,null,ground,SkateCameraRig.comfort(self),radius)
		focal=skate.focal;initialized=true
		return
	if skate.active:skate.reset()
	var offset := Vector3(-2.8, 2.5, 6.5)
	# Keep the preview in frame and away from the bottom-left control panel.
	var desired_focus := target if active else target+Vector3(1.0,-0.25,0.0)
	if view == View.OVERHEAD:
		offset = Vector3(0.0,32.0 if long_course else 17.0,0.1)
	elif view == View.CHASE:
		offset = Vector3(-4.2,2.4,4.2)
	elif impact_shot > 0.0:
		offset = Vector3(2.8,4.0,6.0)
	elif active:
		offset = Vector3(-3.5,2.8,6.5)
	if long_course and not active and view==View.DIRECTOR:
		desired_focus=target+Vector3(3.0,.2,0)
		offset=Vector3(-8.1,5.2,9.0)
	if long_course and view!=View.OVERHEAD:
		var heading:=Vector3(velocity.x,0,velocity.z).normalized()
		if heading.length_squared()<.01:heading=Vector3.RIGHT
		var side:=heading.cross(Vector3.UP).normalized()
		if active and view!=View.CHASE and impact_shot<=0.0:offset=-heading*5.7+Vector3.UP*3.6+side*7.5
		elif active and view==View.CHASE:offset=-heading*6.8+Vector3.UP*3.3+side*3.6
	var t := 1.0-exp(-delta*4.0)
	if not initialized:
		focal = desired_focus
		global_position = focal + offset
		initialized = true
	else:
		focal = focal.lerp(desired_focus,t)
		global_position = global_position.lerp(focal+offset,t)
	look_at(focal, Vector3.UP)
	fov = lerpf(fov, 60.0 if long_course else (58.0 if view == View.CHASE else 48.0), t)
