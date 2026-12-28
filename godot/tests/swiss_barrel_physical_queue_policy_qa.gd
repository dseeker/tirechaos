extends SceneTree
# Pure deterministic policy test. No world, body, resource, thread or runtime
# shape mutation. Numeric fixture observations model validated main evidence.
const Policy=preload("res://tests/swiss_barrel_physical_queue_policy.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func errors()->Dictionary:return {"tensor":.000082,"momentum":.000168,"energy":.0000044}
func key(j:Dictionary)->String:return str(j.epoch)+":"+str(j.target)+":"+str(j.instance)
func observation(j:Dictionary,frame:int)->Dictionary:
	return {"epoch":j.epoch,"target":j.target,"instance":j.instance,"visual_revision":j.revision,"physical_revision":j.physical_revision,"resident":true,"source_matches":true,"result_token":j.result,"frozen":false,"sleeping":false,"finite_pose":true,"contact_observed":true,"contact_free_ticks":3,"last_contact_frame":frame-3,"geometry_validated":true,"inertia_preflight":errors()}
func after(j:Dictionary)->Dictionary:
	return {"epoch":j.epoch,"target":j.target,"instance":j.instance,"physical_revision":j.revision,"resident":true,"finite_pose":true,"mass_unchanged":true,"com_unchanged":true,"support_valid":true,"errors":errors()}
func post()->Dictionary:return {"pose_unchanged":true,"velocities_unchanged":true,"mass_unchanged":true,"com_unchanged":true,"support_valid":true,"errors":errors()}
func make_ready(p:RefCounted,id:int,frame:int,revision:=1,physical:=0)->Dictionary:
	p.request(p.stage_epoch,"target"+str(id),id,revision,physical,id*100+revision,frame)
	var w:Dictionary=p.take_worker(frame)
	p.worker_complete(w.id,w.epoch,id*1000+revision,true,5000,frame+1)
	return p.ready[-1]
func permit(p:RefCounted,j:Dictionary,frame:int)->Dictionary:
	return p.take_install(frame,4000,{key(j):observation(j,frame)})

func run()->void:
	var burst=Policy.new();var admitted:=0
	for i in range(1,33):
		admitted+=int(burst.request(1,"target"+str(i),i,1,0,i,0))
	check(admitted==8 and burst.pending.size()==8 and int(burst.counters.queue_full)==24 and burst.owned_tokens().snapshot.size()==8,"32 simultaneous dents: only8 queued,24 immediate visual fallback, bounded live tokens")
	check(not burst.request(1,"duplicate-token",99,1,0,1,0) and burst.owned_tokens().snapshot.size()==8,"duplicate snapshot ownership token rejected without displacing existing job")
	var first:Dictionary=burst.take_worker(1)
	check(not first.is_empty() and burst.take_worker(1).is_empty() and burst.owned_tokens().snapshot.size()==8,"one worker maximum; immutable input retained while running")
	check(burst.request(1,first.target,first.instance,2,0,999,1),"new actual revision coalesces running old revision")
	check(burst.pending.size()==8 and burst.worker.cancelled and burst.owned_tokens().snapshot.size()==9,"pending8+one cancelled in-flight remains bounded until worker returns")
	check(not burst.worker_complete(first.id,1,777,true,4000,2) and not burst.owned_tokens().snapshot.has(first.snapshot) and not burst.owned_tokens().result.has(777),"superseded worker completion drops old result and input, never installs")
	check(burst.take_worker(2).revision==1,"FIFO work preserved for other actual bodies")
	var q=Policy.new()
	for i in range(1,9):q.request(1,"target"+str(i),i,1,0,i,0)
	for i in 8:
		var job:Dictionary=q.take_worker(i)
		q.worker_complete(job.id,1,100+i,true,3000,i)
	check(q.ready.size()==4 and int(q.counters.ready_full)==4 and q.owned_tokens().result.size()==4 and q.owned_tokens().snapshot.is_empty(),"ready cap4: remaining4 visual fallback; no unbounded output ownership")
	check(q.take_install(119,5000,{}).is_empty() and q.ready.size()==4,"missing main observation cannot authorize a shape install")
	check(q.take_install(120,5000,{}).is_empty() and q.ready.is_empty() and q.owned_tokens().result.is_empty(),"expired ready output releases all tokens")

	var duplicate=Policy.new();duplicate.request(1,"a",1,1,0,1,0);duplicate.request(1,"b",2,1,0,2,0)
	var da:Dictionary=duplicate.take_worker(0);duplicate.worker_complete(da.id,1,99,true,3000,0)
	var db:Dictionary=duplicate.take_worker(1)
	check(not duplicate.worker_complete(db.id,1,99,true,3000,1) and duplicate.owned_tokens().result==[99],"duplicate worker result ownership token rejected; earlier result retained")
	var epoch=Policy.new();epoch.request(1,"old",1,1,0,10,0)
	var old:Dictionary=epoch.take_worker(0)
	check(epoch.reset_stage(2) and epoch.owned_tokens().snapshot.has(10),"stage switch invalidates old job but retains in-flight input until completion")
	epoch.request(2,"new",2,1,0,20,1)
	check(epoch.take_worker(1).is_empty(),"new stage cannot launch a second worker while old runs")
	check(not epoch.worker_complete(old.id,1,100,true,5000,2) and not epoch.owned_tokens().snapshot.has(10) and epoch.take_worker(2).epoch==2,"stale prior stage result discarded, new stage job proceeds")

	var failure=Policy.new();failure.request(1,"bad",1,1,0,1,0)
	var badjob:Dictionary=failure.take_worker(0)
	check(not failure.worker_complete(badjob.id,1,100,false,1000,1) and failure.owned_tokens().result.is_empty(),"failed worker geometry is visual-only fallback")
	failure.request(1,"slow",2,1,0,2,2)
	var slow:Dictionary=failure.take_worker(2)
	check(not failure.worker_complete(slow.id,1,101,true,15001,3) and failure.paused_until==123,"over-budget worker drops physical result and backs off one second")
	failure.request(1,"queued",3,1,0,3,4)
	check(failure.take_worker(122).is_empty(),"worker budget cooldown actually prevents new start")

	var gate=Policy.new();var j:=make_ready(gate,1,0)
	var s:=observation(j,2)
	check(gate.take_install(2,3499,{key(j):s}).is_empty(),"main install requires at least3.5ms measured frame headroom")
	s.contact_free_ticks=2;s.last_contact_frame=0
	check(gate.take_install(2,4000,{key(j):s}).is_empty() and gate.ready.size()==1,"actual recent contact waits, no mutation while tire/terrain touching")
	s=observation(j,3);s.visual_revision=2
	check(gate.take_install(3,4000,{key(j):s}).is_empty() and gate.ready.is_empty(),"stale visual revision rejected even when newest job was never accepted")
	j=make_ready(gate,2,4);s=observation(j,6);s.inertia_preflight.momentum=.0002
	check(gate.take_install(6,4000,{key(j):s}).is_empty(),"strict 0.02% threshold equality rejected")
	j=make_ready(gate,3,7);s=observation(j,9);s.geometry_validated=false
	check(gate.take_install(9,4000,{key(j):s}).is_empty(),"worker success alone cannot bypass main geometry validation")
	j=make_ready(gate,4,10);s=observation(j,12);s.resident=false
	check(gate.take_install(12,4000,{key(j):s}).is_empty(),"nonresident target result dropped to visual-only")
	j=make_ready(gate,5,13);s=observation(j,15);s.inertia_preflight.energy=NAN
	check(gate.take_install(15,4000,{key(j):s}).is_empty(),"nonfinite conservation preflight rejected")
	j=make_ready(gate,6,16);s=observation(j,18);s.frozen=true
	check(gate.take_install(18,4000,{key(j):s}).is_empty(),"frozen target never receives shape replacement")
	j=make_ready(gate,7,19);s=observation(j,21);s.sleeping=true
	check(gate.take_install(21,4000,{key(j):s}).is_empty(),"sleeping target never receives shape replacement")
	var ok=Policy.new();j=make_ready(ok,1,0);var ticket:=permit(ok,j,2)
	check(not ticket.is_empty() and ok.revalidate_before_mutation(ticket.id,2,observation(ticket,2)),"main thread same-frame verified permit")
	check(ok.complete_install(ticket.id,2,2100,post(),false,900) and ok.verifying.size()>0 and ok.owned_tokens().rollback==[900],"immediate actual gate pass retains prior-shape rollback handle until next solver check")
	j=make_ready(ok,2,2)
	check(permit(ok,j,3).is_empty(),"no new install while previous following-state verification pending")
	check(ok.confirm_following(ticket.id,3,after(ticket)) and ok.owned_tokens().rollback.is_empty() and int(ok.counters.installed_verified)==1,"actual next solver evidence releases rollback ownership and marks verified")
	check(permit(ok,j,5).is_empty(),"at most one install every four physics ticks")
	ticket=permit(ok,j,6);s=observation(ticket,6);s.contact_free_ticks=0
	check(not ok.revalidate_before_mutation(ticket.id,6,s) and ok.installing.is_empty() and not ok.held,"contact returns before mutation: abort safely without touching engine")

	var over=Policy.new();j=make_ready(over,1,0);ticket=permit(over,j,2);over.revalidate_before_mutation(ticket.id,2,observation(ticket,2))
	check(over.complete_install(ticket.id,2,2501,post(),false,901) and over.paused_until==122 and over.confirm_following(ticket.id,3,after(ticket)),"valid physical result over 2.5ms install budget verified but stops all new installs/worker work for120 ticks")
	over.request(1,"next",2,1,0,200,4)
	check(over.take_worker(121).is_empty(),"install budget overrun backoff blocks worker start")

	var rollback=Policy.new();j=make_ready(rollback,1,0);ticket=permit(rollback,j,2);rollback.revalidate_before_mutation(ticket.id,2,observation(ticket,2))
	var wrong:=post();wrong.errors.tensor=.001
	check(not rollback.complete_install(ticket.id,2,1900,wrong,true,902) and rollback.held and not rollback.fatal_held and rollback.owned_tokens().rollback.is_empty(),"failed immediate actual conservation with confirmed same-frame rollback holds stage visual-only")
	check(not rollback.request(1,"next",2,1,0,3,3) and rollback.reset_stage(2),"safe held stage refuses more work; new stage may explicitly reset")
	var fatal=Policy.new();j=make_ready(fatal,1,0);ticket=permit(fatal,j,2);fatal.revalidate_before_mutation(ticket.id,2,observation(ticket,2))
	check(not fatal.complete_install(ticket.id,3,1900,post(),false,903) and fatal.fatal_held and fatal.owned_tokens().rollback==[903],"late/unverified transaction fatal hold retains rollback handle")
	check(not fatal.resolve_held_rollback(ticket.id,false) and fatal.resolve_held_rollback(ticket.id,true) and not fatal.reset_stage(2),"adapter must confirm safe restoration/disposal; unverified prior solver does not auto-reenable")
	var following=Policy.new();j=make_ready(following,1,0);ticket=permit(following,j,2);following.revalidate_before_mutation(ticket.id,2,observation(ticket,2));following.complete_install(ticket.id,2,2100,post(),false,904)
	var after_bad:=after(ticket);after_bad.errors.momentum=.000201
	check(not following.confirm_following(ticket.id,3,after_bad) and following.fatal_held and following.owned_tokens().rollback==[904],"actual following solver failure holds all physical work, does not claim past solver step undone")
	check(following.resolve_held_rollback(ticket.id,true) and following.owned_tokens().rollback.is_empty() and following.held,"safe later release of fallback handle retains held status")
	var missed=Policy.new();j=make_ready(missed,1,0);ticket=permit(missed,j,2);missed.revalidate_before_mutation(ticket.id,2,observation(ticket,2));missed.complete_install(ticket.id,2,2100,post(),false,905)
	check(not missed.confirm_following(ticket.id,4,after(ticket)) and missed.fatal_held and missed.owned_tokens().rollback==[905],"missing exact following solver frame is fail-closed")
	print("BARREL_QUEUE_BOUNDS ",JSON.stringify({"pending_max":Policy.MAX_PENDING,"ready_max":Policy.MAX_READY,"workers":1,"install_interval_ticks":Policy.INSTALL_INTERVAL_TICKS,"worker_budget_usec":Policy.WORKER_BUDGET_USEC,"install_budget_usec":Policy.INSTALL_BUDGET_USEC,"headroom_usec":Policy.INSTALL_HEADROOM_USEC,"request_burst":32,"admitted":admitted,"visual_fallback":32-admitted,"ready_cap":q.snapshot()}))
	print("SWISS BARREL PHYSICAL QUEUE POLICY QA ",checks," assertions, ",bad," failures")
	quit(1 if bad>0 else 0)
