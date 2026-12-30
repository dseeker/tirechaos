#!/usr/bin/env python3
"""Stage exact production dust constructor into a minimal native QA project."""
import hashlib
import json
import pathlib
import sys
repo=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);raw=pathlib.Path(sys.argv[3])
path=repo/"godot/scripts/tire_terrain_fx.gd"
source=path.read_text()
a=source.index("func build_rolling_dust()->void:");b=source.index("\nfunc rolling_dust_snapshot()",a)
block=source[a:b]
digest=lambda b:hashlib.sha256(b).hexdigest()
assert digest(block.encode())=="80efc69a1d87f10127d86b008b6ed215ecee0d68ad29b9e7195e9b3011b2c0f6"
assert "const NATIVE_DUST:=42" in source and "const LOW_DUST:=22" in source
assert "if is_instance_valid(dust):dust.restart();dust.emitting=false" in source
assert "use_fixed_seed" not in block and "dust.seed" not in block
# Exact body from production, neither rewritten nor stubbed. Only these
# owner declarations are minimal QA dependencies; no game source modifications.
prefix="""extends Node3D
const NATIVE_DUST:=42
const LOW_DUST:=22
var dust:CPUParticles3D
var dust_material:ShaderMaterial
var low_cost:=false

"""
out.mkdir(parents=True,exist_ok=True)
(out/"shaders").mkdir(exist_ok=True)
(out/"dust_owner.gd").write_text(prefix+block)
shader=(repo/"godot/shaders/impact_dust.gdshader").read_bytes()
(out/"shaders/impact_dust.gdshader").write_bytes(shader)
qa=(repo/"godot/tests/tiny_native_dust_seed_replay_qa.gd").read_bytes()
(out/"proof.gd").write_bytes(qa)
config=b"""config_version=5
[application]
config/name="Tiny Native Dust Seed Replay"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
[rendering]
renderer/rendering_method="forward_plus"
anti_aliasing/quality/use_taa=true
anti_aliasing/quality/msaa_3d=1
"""
(out/"project.godot").write_bytes(config)
receipt={"scope":"actual exact production function body and shader; synthetic path only","production_source_sha256":digest(path.read_bytes()),"production_body_sha256":digest(block.encode()),"shader_sha256":digest(shader),"owner_script_sha256":digest((out/"dust_owner.gd").read_bytes()),"fixture_sha256":digest(qa),"project_sha256":digest(config)}
(raw/"staging-receipt.json").write_text(json.dumps(receipt,indent=2)+"\n")
print(json.dumps(receipt))
