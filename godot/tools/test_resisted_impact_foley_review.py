#!/usr/bin/env python3
"""Actual Godot registry, helper, existing audio counter and ledger toy fixture.
No game scene, physical hit injection, audible sound or gameplay acceptance.
"""
import argparse,os,shutil,subprocess,tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
GDSCRIPT=r'''
extends SceneTree
const Review=preload("res://scripts/resisted_impact_foley_review.gd")
var checks:=0
var bad:=0
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:bad+=1
func _initialize()->void:call_deferred("run")
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var saved_on:="--fixture-saved-on" in args
	var expected:="--fixture-expect-on" in args
	var spec:=ExperimentalFeatures.find(&"resisted_impact_foley")
	check(spec!=null and not spec.default_on and spec.support==ExperimentalFeatures.Support.ANY,"actual default-off typed registry definition")
	check(ExperimentalFeatures.defaults().size()==25 and ExperimentalFeatures.defaults()["resisted_impact_foley"]==false,"actual twenty-five stable settings and absent preference false")
	check(ExperimentalFeatures.validate({"resisted_impact_foley":"true"})["resisted_impact_foley"]==false,"actual invalid saved type fallback false")
	check(ExperimentalFeatures.requested(&"resisted_impact_foley",PackedStringArray(["--resisted-impact-foley-review"]),false),"actual explicit positive flag")
	check(not ExperimentalFeatures.requested(&"resisted_impact_foley",PackedStringArray(["--resisted-impact-foley-review","--no-resisted-impact-foley-review"]),false),"actual explicit negative wins")
	ExperimentalFeatures.begin_session({"resisted_impact_foley":saved_on})
	check(ExperimentalFeatures.runtime_requested(&"resisted_impact_foley")==expected,"actual session resolved flag and saved choice")
	ExperimentalFeatures.begin_session({"resisted_impact_foley":not saved_on})
	check(ExperimentalFeatures.runtime_requested(&"resisted_impact_foley")==expected,"actual startup latch cannot change live session")
	var foley:=DescentAudio.new()
	# Real source method/effect counter in headless mode, deliberately no
	# tree/asset import/playback. Substitute silent fixtures only for sample
	# lookup; not a claim about the existing field recordings' sound.
	for cue in ["wood","metal","stone"]:foley.effects[cue]=AudioStreamWAV.new()
	var ledger:=CareerHitLedger.new();ledger.reset(0);ledger.begin_launch()
	for mat in 3:
		var id:="toy-contact-"+str(mat)
		var before:=foley.audio_events
		check(ledger.hit(id,"RESISTED TARGET",5.565,2.003,2.0+mat),"actual unique accepted physical-ledger fixture "+id)
		var tap:=Review.play(foley,mat,mat,Vector3(1,2,3),5.565)
		check(foley.audio_events==before+(1 if expected else 0),"actual existing audio counter "+id)
		if expected:
			check(tap.cue==["wood","metal","stone"][mat] and tap.contact_type=="resisted_target" and tap.fracture==false and tap.audio_events_after==before+1 and is_equal_approx(tap.audio_power,3.339),"actual material-specific attenuated single cue "+id)
		else:check(tap.is_empty(),"actual disabled helper emits no cue "+id)
		check(not ledger.hit(id,"RESISTED TARGET",5.565,2.003,3.0+mat),"actual duplicate ledger rejects + no new audio request")
	var baseline_count:=foley.audio_events
	for values in [[3,0,Vector3.ZERO,5.0],[-1,0,Vector3.ZERO,5.0],[0,3,Vector3.ZERO,5.0],[0,0,Vector3.INF,5.0],[0,0,Vector3.ZERO,NAN],[0,0,Vector3.ZERO,1.19]]:
		check(Review.play(foley,values[0],values[1],values[2],values[3]).is_empty() and foley.audio_events==baseline_count,"invalid non-wildlife contact cannot request audio")
	foley.effects.erase("stone")
	check(Review.play(foley,2,2,Vector3.ZERO,5.0).is_empty() and foley.audio_events==baseline_count,"missing actual material sample cannot fake audio counter")
	check(ledger.hits.size()==3 and ledger.hits.values().all(func(h):return h.category=="RESISTED TARGET"),"actual source ledger remains unique and unfractured")
	foley.free()
	print("RESISTED FOLEY REVIEW FIXTURE ",checks-bad,"/",checks," failures=",bad," active=",expected)
	quit(int(bad>0))
'''
PROJECT='''config_version=5
[application]
config/name="Tiny actual resisted impact Foley QA"
[rendering]
renderer/rendering_method="gl_compatibility"
'''
def main():
    parser=argparse.ArgumentParser();parser.add_argument("--godot",default="godot");args=parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="tc-resisted-foley-") as folder:
        root=Path(folder);(root/"scripts").mkdir()
        for name in ("experimental_features.gd","resisted_impact_foley_review.gd","descent_audio.gd","route_ring_sound.gd","career_hit_ledger.gd"):
            shutil.copyfile(ROOT/"scripts"/name,root/"scripts"/name)
        # Exact audio source also has an unused wildlife ambient method
        # typed against MountainWorld. Supply only its inert type surface
        # in this tiny fixture; no actual animal/environment simulation.
        (root/"scripts/mountain_world_stub.gd").write_text("""class_name MountainWorld
extends Node3D
class ToyAnimal extends Node3D:
	var broken:=false
	var kind:=3
	var target_id:=""
class ToyBird extends Node3D:
	var struck:=false
	var bird_skeleton:Node3D
	var bird_id:=""
var biome:=0
var life_clock:=0.0
var wildlife:Array[ToyAnimal]=[]
var birds:Array[ToyBird]=[]
""")
        (root/"project.godot").write_text(PROJECT);(root/"fixture.gd").write_text(GDSCRIPT)
        env=dict(os.environ)
        for key in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_RUNTIME_DIR","XDG_CACHE_HOME"):
            d=root/key;d.mkdir(mode=0o700);env[key]=str(d)
        def run(*cmd):
            try:r=subprocess.run([args.godot,"--path",str(root),*cmd],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=60)
            except subprocess.TimeoutExpired as e:
                print(e.stdout or b"",flush=True)
                raise
            print(r.stdout,end="")
            assert r.returncode==0 and "SCRIPT ERROR:" not in r.stdout and "Parse Error" not in r.stdout,r
            return r.stdout
        run("--headless","--editor","--import","--quit")
        for arm,flags in (("absent",[]),("saved-off",["--fixture-saved-off"]),("saved-on",["--fixture-saved-on","--fixture-expect-on"]),
            ("explicit-positive",["--resisted-impact-foley-review","--fixture-expect-on"]),
            ("explicit-both-negative",["--resisted-impact-foley-review","--no-resisted-impact-foley-review","--fixture-saved-on"])):
            print("ACTUAL FIXTURE ARM",arm)
            log=run("--headless","--script","res://fixture.gd","--",*flags)
            assert "RESISTED FOLEY REVIEW FIXTURE 27/27 failures=0" in log,log
if __name__=="__main__":main()
