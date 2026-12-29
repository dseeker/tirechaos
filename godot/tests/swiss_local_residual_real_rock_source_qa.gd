extends "res://tests/swiss_local_residual_active_native_qa.gd"
## Single actual read-only headless stage; actual render mesh geometry and
## existing source light created explicitly, no native draw or active shader.
func run()->void:
 if DisplayServer.get_name()!="headless":quit(2);return
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
 if out.is_empty():quit(2);return
 var im:=Local.validated_image();assert(im!=null)
 var g:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(g)
 g.use_profile(fixture(),CareerProgress.Mode.CAREER,true);await frames(3);assert(g.select_release(4));await frames(3)
 var w:SwissTerrain=g.world;assert(w.survey_detail!=null and w.visual_material.shader.resource_path==Local.BASELINE and g.tire.freeze and g.state=="READY")
 g._lighting() # actual stage source light normally created only on visual renderer; no dummy rendering claim
 var q:=select_real_rock(g,w,im);var selected:Dictionary=q.selected
 # No post-hoc geographic selection: exact predeclared candidate set and
 # immutable max proxy criterion, raw all candidates even on genuine RED.
 var passed:bool=q.actual_candidates.size()==CANDIDATES.size() and not selected.is_empty()
 var r:={"scope":"actual existing live render triangle normals, source lighting construction and CPU cover approximation in headless; no native active shader or render claim","candidate_list_count":CANDIDATES.size(),"actual_selection":q,"actual_source_resource_sha":FileAccess.get_sha256(Local.DATA),"actual_native_render_claim":false,"actual_ready_position":LabTrace.vec(g.tire.position),"actual_target_count":target_source(g).count,"passed":passed}
 var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);f.store_string(JSON.stringify(r));f.close();print("SWISS REAL ROCK SOURCE QA candidate count ",q.actual_candidates.size()," pass ",passed);quit(0 if passed else 1)
