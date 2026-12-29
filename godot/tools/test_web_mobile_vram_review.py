"""Synthetic source/staging/pack policy tests, not device/GPU evidence."""
import hashlib
from pathlib import Path
import tempfile
import unittest
import struct
import web_mobile_vram_review as review
import build_web

NAME="assets/terrain/example_albedo.jpg"
CTEX=".godot/imported/example-abc.etc2.ctex"
JPEG=b"synthetic-only JPG fixture"
DATA=b"synthetic ETC2 remap file bytes, not actual compressed texture"
PINS={NAME:hashlib.sha256(JPEG).hexdigest()}
PARAMS='[remap]\nimporter="texture"\n[params]\n'+"\n".join(f"{key}=0" for key in review.IMPORT_PARAMS)+"\n"
BASE_SHELL='''    const engine = new Engine(GODOT_CONFIG);
      notice.textContent = error instanceof Error ? error.message : String(error);
          await engine.startGame({...previewArgs, onProgress(current,total) {'''

def setup(root):
    root=Path(root)
    asset=root/NAME;asset.parent.mkdir(parents=True)
    asset.write_bytes(JPEG);(root/(NAME+".import")).write_text(PARAMS)
    (root/"export_presets.cfg").write_text("vram_texture_compression/for_desktop=true\nvram_texture_compression/for_mobile=true\n")
    (root/"web").mkdir();(root/"web/shell.html").write_text(BASE_SHELL)
    return root

def make_import(root):
    review.stage_review(root,pins=PINS)
    p=root/(NAME+".import")
    p.write_text(p.read_text()+f'path.etc2="res://{CTEX}"\n"vram_texture": true\n')
    c=root/CTEX;c.parent.mkdir(parents=True);c.write_bytes(DATA)
    return review.imported_witness(root,pins=PINS)

def write_pack(path,entries):
    """Minimal synthetic V4 standalone directory; never actual engine artifact."""
    base=64;offset=0;files=b"";rows=[]
    for name,payload in entries:
        raw=name.encode();rows.append(struct.pack("<I",len(raw))+raw+struct.pack("<QQ",offset,len(payload))+hashlib.md5(payload,usedforsecurity=False).digest()+struct.pack("<I",0))
        files+=payload;offset+=len(payload)
    directory=base+len(files)
    head=b"GDPC"+struct.pack("<IIIIIQQ",4,4,8,0,2,base,directory)
    path.write_bytes(head+b"\0"*(base-len(head))+files+struct.pack("<I",len(rows))+b"".join(rows))

class Review(unittest.TestCase):
    def test_flag_default_and_negative(self):
        for p,n,wanted in ((False,False,False),(True,False,True),(True,True,False),(False,True,False)):
            self.assertIs(review.enabled(p,n),wanted)
    def test_exact_nonalpha_allowlist_and_guard(self):
        self.assertEqual(len(review.TEXTURE_SHA256),9)
        self.assertTrue(all(name.endswith(".jpg") for name in review.TEXTURE_SHA256))
        self.assertFalse(set(review.TEXTURE_SHA256)&(set(build_web.EXACT_DATA_TEXTURES)|set(build_web.EXACT_ALPHA_SPRITES)))
        with tempfile.TemporaryDirectory() as d:
            root=setup(d);review.stage_review(root,pins=PINS)
            t=(root/(NAME+".import")).read_text()
            self.assertIn("compress/mode=2",t);self.assertIn("compress/normal_map=2",t)
            self.assertIn("compress/high_quality=false",t)
            self.assertIn("for_desktop=false",(root/"export_presets.cfg").read_text())
            shell=(root/"web/shell.html").read_text()
            self.assertEqual(shell.count(review.MARKER),1);self.assertIn("compressedTexImage2D",shell)
            self.assertIn("requireMobileETC2();",shell);self.assertIn(review.PREVIEW_FALLBACK,shell)
    def test_fail_changed_pin_and_protected_overlap(self):
        with tempfile.TemporaryDirectory() as d:
            root=setup(d)
            with self.assertRaises(RuntimeError):review.stage_review(root,exact_data=(NAME,),pins=PINS)
            (root/NAME).write_bytes(b"changed")
            with self.assertRaises(RuntimeError):review.stage_review(root,pins=PINS)
            self.assertNotIn(review.MARKER,(root/"web/shell.html").read_text())
    def test_default_sidecar_prior_lossy_and_protected_still_distinct(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/"color.jpg.import";p.write_text(PARAMS)
            build_web.adjust_import(p)
            t=p.read_text();self.assertIn("compress/mode=1",t);self.assertIn("process/size_limit=1024",t)
            self.assertNotIn("compress/mode=2",t)
    def test_actual_review_disabled_without_fresh_world_preview(self):
        with tempfile.TemporaryDirectory() as d:
            for reuse,world in [(False,False),(True,True)]:
                with self.assertRaises(RuntimeError):build_web.configure_stage(Path(d),reuse,world,True)
            (Path(d)/".tire-chaos-web-staging").write_text("mobile ETC2 review")
            with self.assertRaises(RuntimeError):build_web.configure_stage(Path(d),True,True,False)
    def test_verified_import_and_actual_pck_witness_schema(self):
        with tempfile.TemporaryDirectory() as d:
            root=setup(d);imported=make_import(root)
            self.assertTrue(imported["actual_import_remap_verified"])
            self.assertFalse(imported["actual_gpu_upload_verified"])
            pack=root/"synthetic.pck";remap=f'path.etc2="res://{CTEX}"\n'.encode()
            write_pack(pack,[(CTEX,DATA),(NAME+".import",remap)])
            actual=review.pck_witness(pack,imported)
            self.assertTrue(actual["actual_pck_etc2_verified"]);self.assertFalse(actual["actual_gpu_upload_verified"])
            write_pack(pack,[(CTEX,DATA+b"x"),(NAME+".import",remap)])
            with self.assertRaises(RuntimeError):review.pck_witness(pack,imported)
            write_pack(pack,[(CTEX,DATA),(CTEX.replace(".etc2.ctex",".s3tc.ctex"),DATA),(NAME+".import",remap)])
            with self.assertRaises(RuntimeError):review.pck_witness(pack,imported)
            write_pack(pack,[(CTEX,DATA),(NAME+".import",b"path=bad")])
            with self.assertRaises(RuntimeError):review.pck_witness(pack,imported)
    def test_import_remap_missing_and_source_mutation_fail(self):
        with tempfile.TemporaryDirectory() as d:
            root=setup(d);review.stage_review(root,pins=PINS)
            with self.assertRaises(RuntimeError):review.imported_witness(root,pins=PINS)
            (root/NAME).write_bytes(b"changed")
            with self.assertRaises(RuntimeError):review.imported_witness(root,pins=PINS)

if __name__=="__main__":unittest.main()
