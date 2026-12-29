#!/usr/bin/env python3
"""Actual Godot parser + toy viewport input dispatch test, not gameplay or render evidence."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
FIXTURES={
    'project.godot': """config_version=5
[application]
config/name="isolated observer syntax only"
[rendering]
renderer/rendering_method="gl_compatibility"
""",
    'stub_shadow.gd': """class_name WebStableGroundShadows
extends Node
var oriented_shape_bounds:=false
var active:Dictionary={}
var slots:Array=[]
func snapshot()->Dictionary:return {}
""",
    'stub_world.gd': """class_name MountainWorld
extends Node3D
var regional_upland_landscape:Node
var life_clock:=0.0
var ground_material:ShaderMaterial
var meadow_material:ShaderMaterial
var regional_drift_material:ShaderMaterial
func physical_bounds()->Array:return []
func surface_kind(_x:float,_z:float)->String:return ""
func height(_x:float,_z:float)->float:return 0.0
""",
    'stub_ecology.gd': """class_name RegionalGroundEcology
extends Node
func snapshot()->Dictionary:return {}
""",
    'input_fixture.gd': """extends SceneTree
const Observer=preload("res://observer.gd")
class ToyScene extends Node3D:
	var state:="READY"
	var run_id:=0
	var shots:=5
	var tick:=0
	var tire:RigidBody3D
	var world:MountainWorld
	var camera:Camera3D
	var delivered:Array[bool]=[]
	func _ready()->void:
		tire=RigidBody3D.new()
		tire.freeze=true
		add_child(tire)
		world=MountainWorld.new()
		add_child(world)
		camera=Camera3D.new()
		add_child(camera)
		camera.make_current()
	func _unhandled_input(event:InputEvent)->void:
		if event is InputEventKey and event.keycode==KEY_SPACE:
			delivered.append(event.pressed)
			if event.pressed and state=="READY":
				state="RUNNING"
				run_id+=1
				shots-=1
				tire.freeze=false
				tire.linear_velocity=Vector3(3.0,0.0,0.0)
class Owner extends Node:
	var observer:RefCounted
	func _input(event:InputEvent)->void:
		if is_instance_valid(observer) and observer.capture_launch_input(event):
			get_viewport().set_input_as_handled()
var scene:ToyScene
var input_owner:Owner
var obs:RefCounted
var checks:=0
var bad:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		bad+=1
		printerr("FAIL ",label)
func _initialize()->void:
	call_deferred("_run")
func key(pressed:bool)->InputEventKey:
	var e:=InputEventKey.new()
	e.keycode=KEY_SPACE
	e.physical_keycode=KEY_SPACE
	e.pressed=pressed
	return e
func reset(aligned:bool)->void:
	if is_instance_valid(scene):scene.free()
	scene=ToyScene.new()
	root.add_child(scene)
	current_scene=scene
	obs=Observer.new()
	obs.owner=input_owner
	obs.mode="images"
	obs.aligned_launch=aligned
	obs.alignment={"mode":"public_space_at_final_ready_draw","start_tick":56,"stride":8,"pre_roll":[]}
	input_owner.observer=obs
func _run()->void:
	input_owner=Owner.new()
	root.add_child(input_owner)
	reset(true)
	root.push_input(key(true),true)
	check(scene.state=="READY" and scene.tire.freeze and scene.delivered.is_empty(),"actual viewport press consumed and queued")
	root.push_input(key(false),true)
	check(scene.state=="READY" and scene.shots==5 and scene.delivered.is_empty(),"actual viewport release consumed and queued")
	check(obs.launch_press!=null and obs.launch_release!=null and obs.alignment.request_press.pressed and not obs.alignment.request_release.pressed,"exact original genuine key pair retained")
	obs.ready_count=60
	obs._deliver_aligned_launch(scene,Engine.get_process_frames(),Engine.get_physics_frames())
	check(not obs.failed and obs.alignment.has("launch"),"actual synchronous public input replay witness")
	check(scene.state=="RUNNING" and scene.run_id==1 and scene.shots==4 and not scene.tire.freeze and scene.tick==0,"actual toy public route launches once at tick zero")
	check(scene.delivered==[true,false],"actual toy unhandled input receives exact press release")
	check(obs.alignment.launch.before.state=="READY" and obs.alignment.launch.after.state=="RUNNING" and obs.alignment.launch.time_scale==1.0,"actual before/after launch witness")
	check(obs.launch_press==null and obs.launch_release==null,"queued key pair released after delivery")
	reset(false)
	root.push_input(key(true),true)
	check(scene.state=="RUNNING" and scene.run_id==1 and obs.alignment.get("launch")==null,"nonaligned public input unchanged")
	reset(true)
	root.push_input(key(true),true)
	obs.ready_count=60
	obs._deliver_aligned_launch(scene,Engine.get_process_frames(),Engine.get_physics_frames())
	check(obs.failed and scene.state=="READY" and scene.delivered.is_empty(),"missing actual release fails closed")
	reset(true)
	root.push_input(key(true),true)
	root.push_input(key(true),true)
	check(obs.failed and scene.state=="READY" and scene.delivered.is_empty(),"duplicate press fails closed")
	reset(true)
	obs.mode="inspection"
	obs._create_inspection()
	var original:=scene.camera.global_transform
	obs._before_inspection_draw()
	check(obs.inspection_viewport.find_world_3d()==root.find_world_3d(),"actual separate viewport shares exact world")
	check(root.get_camera_3d()==scene.camera and obs.inspection_viewport.get_camera_3d()==obs.inspection_camera,"actual independently current cameras")
	check(obs.inspection_viewport.size==Vector2i(960,540) and obs.inspection_camera.fov==55.0,"actual fixed inspection optics and viewport")
	check(obs._inspection_pose_matches(scene) and scene.camera.global_transform==original and scene.tire.freeze,"actual same-body same-frame camera witness without gameplay mutation")
	obs.detach()
	check(root.get_camera_3d()==scene.camera and scene.camera.global_transform==original and scene.tire.freeze,"actual detach leaves gameplay camera and tire unchanged")
	print("ALIGNED PUBLIC VIEWPORT FIXTURE ",checks-bad,"/",checks," failures=",bad)
	quit(int(bad>0))
""",
}

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--godot",default="godot")
    args=parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="tc-aligned-input-fixture-") as folder:
        root=Path(folder)
        for name,content in FIXTURES.items():(root/name).write_text(content)
        shutil.copyfile(ROOT/"scripts/web_temporal_review_qa.gd",root/"observer.gd")
        (root/"scripts").mkdir()
        shutil.copyfile(ROOT/"scripts/web_temporal_dust_control_qa.gd",root/"scripts/web_temporal_dust_control_qa.gd")
        env=dict(os.environ)
        for key in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_RUNTIME_DIR","XDG_CACHE_HOME"):
            area=root/key.lower();area.mkdir(mode=0o700);env[key]=str(area)
        for command in (
            ["--headless","--editor","--import","--quit"],
            ["--headless","--check-only","--script","res://observer.gd"],
            ["--headless","--script","res://input_fixture.gd"],
        ):
            result=subprocess.run([args.godot,"--path",str(root),*command],env=env,
                stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=60,check=False)
            print(result.stdout,end="")
            assert result.returncode==0 and "SCRIPT ERROR:" not in result.stdout and "Parse Error" not in result.stdout,result
        assert "ALIGNED PUBLIC VIEWPORT FIXTURE 16/16 failures=0" in result.stdout

if __name__=="__main__":
    main()
