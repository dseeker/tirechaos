#!/usr/bin/env python3
"""Use exactly the existing Web build staging procedure, before native GL proof.
No WebAssembly export or deployment; no runtime source or source project changes."""
import importlib.util,hashlib,json,pathlib,shutil,sys
root=pathlib.Path(__file__).resolve().parents[1]
stage=pathlib.Path(sys.argv[1]).resolve();receipt=pathlib.Path(sys.argv[2])
assert not stage.exists() or not any(stage.iterdir())
spec=importlib.util.spec_from_file_location('actual_web_builder',root/'tools/build_web.py')
builder=importlib.util.module_from_spec(spec);spec.loader.exec_module(builder)
src=(root/'project.godot').read_bytes()
assert b'lights_and_shadows/use_physical_light_units=true' in src
builder.configure_stage(stage,reuse=False,world_preview=True)
expected=src.replace(b'config/features=PackedStringArray("4.8", "Forward Plus")',b'config/features=PackedStringArray("4.8", "GL Compatibility")').replace(b'renderer/rendering_method="forward_plus"',b'renderer/rendering_method="gl_compatibility"').replace(b'lights_and_shadows/use_physical_light_units=true',b'lights_and_shadows/use_physical_light_units=false').replace(b'textures/vram_compression/import_etc2_astc.web=true',b'textures/vram_compression/import_etc2_astc=true')
staged=(stage/'project.godot').read_bytes()
assert staged==expected and src==(root/'project.godot').read_bytes()
assert b'lights_and_shadows/use_physical_light_units=false' in staged
assert b'renderer/rendering_method="gl_compatibility"' in staged
assert (stage/'web/shell.html').read_text().count('const WORLD_PREVIEW_EXPORT = true;')==1
paths=['scripts/mountain_world.gd','scripts/experimental_features.gd','scripts/regional_landcover_art.gd','shaders/irish_meadow_brook_optical.gdshader','shaders/irish_meadow_pond_optical_web.gdshader','shaders/irish_meadow_water_optics.gdshaderinc','shaders/irish_meadow_water_turbidity.gdshaderinc','assets/terrain/highland_survey/wet_mud_albedo.jpg','assets/terrain/highland_survey/wet_mud_normal.jpg','assets/terrain/highland_survey/wet_mud_orm.jpg']
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
for p in paths:assert sha(root/p)==sha(stage/p),p
(stage/'tests').mkdir();fixture='irish_meadow_water_turbidity_qa.gd'
shutil.copy2(root/'tests'/fixture,stage/'tests'/fixture)
out={'source_project_sha256':hashlib.sha256(src).hexdigest(),'actual_exact_staged_project_sha256':hashlib.sha256(staged).hexdigest(),'physical_units':False,'renderer':'gl_compatibility','actual_builder_sha256':sha(root/'tools/build_web.py'),'source_shader_asset_parity':{p:sha(stage/p) for p in paths},'source_fixture_sha256':sha(stage/'tests'/fixture),'actual_browser':False}
receipt.write_text(json.dumps(out,indent=2));print(json.dumps(out,indent=2))
