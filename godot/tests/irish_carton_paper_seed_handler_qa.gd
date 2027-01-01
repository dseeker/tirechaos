extends "res://tests/irish_carton_paper_native_diagnostic_qa.gd"
# Tiny actual engine signal/property probe using the exact inherited QA
# handler. No render, actual career, production seed or gameplay claim.
func run()->void:
	node_added.connect(seed_visual_node)
	var terrain:=TireTerrainFX.new();root.add_child(terrain)
	terrain.build_rolling_dust()
	ck(is_instance_valid(terrain.dust) and terrain.dust.use_fixed_seed and terrain.dust.seed==0x5A4B21,"actual tire visual node seeded by inherited handler before emission")
	var burst:=ImpactSpectacle.new();root.add_child(burst)
	var p:=burst.emitter(6,Vector3.UP,.6,25.,Vector2(1.,2.),Vector3.DOWN)
	ck(p.use_fixed_seed and p.seed==0x5A4B21+100003 and not p.emitting,"actual impact visual node seeded before emission")
	p.emitting=true;p.restart()
	ck(p.seed==0x5A4B21+100003 and p.use_fixed_seed,"actual fixed seed survives emitter restart in diagnostic")
	var another:=burst.emitter(7,Vector3.UP,.6,25.,Vector2(1.,2.),Vector3.DOWN)
	ck(another.seed==0x5A4B21+100003+7919 and another.use_fixed_seed,"actual same visual owner distinct stable ordinal")
	ck(seed_rows.size()==3 and seed_violations==0 and seed_rows[0].treated and seed_rows[1].treated and seed_rows[2].treated,"actual three approved observations, none already emitting")
	var other:=Node3D.new();root.add_child(other)
	var unsupported:=CPUParticles3D.new();unsupported.emitting=false
	var old_seed:=unsupported.seed;var old_fixed:=unsupported.use_fixed_seed
	other.add_child(unsupported)
	ck(seed_violations==1 and not seed_rows[-1].treated and unsupported.seed==old_seed and unsupported.use_fixed_seed==old_fixed,"unclassified visual owner untouched and strict diagnostic rejects it")
	print("PAPER QA VISUAL SEED HANDLER ",checks," checks, ",failures," failures; diagnostic only, production RNG untouched")
	quit(int(failures!=0))
